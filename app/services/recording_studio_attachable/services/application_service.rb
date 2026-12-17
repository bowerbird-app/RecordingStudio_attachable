# frozen_string_literal: true

module RecordingStudioAttachable
  module Services
    module AroundAttachHook
      private

      # Runs config.around_attach around the attachment write, or just yields.
      # A batch keeps one outer call; nested calls yield. A raise purges the
      # blobs (a second purge of a missing blob is safe) and is re-raised.
      def with_around_attach(parent_recording:, actor:, blobs:, &attachment_write)
        blobs = Array(blobs)
        return attachment_write.call if around_attach_depth.positive?

        self.around_attach_depth = 1
        begin
          hook = RecordingStudioAttachable.configuration.around_attach
          if hook
            hook.call(parent_recording: parent_recording, actor: actor, blobs: blobs, &attachment_write)
          else
            attachment_write.call
          end
        rescue StandardError
          RecordingStudioAttachable::StorageLimit.discard_unattached!(blobs)
          raise
        ensure
          self.around_attach_depth = 0
        end
      end

      def around_attach_depth
        around_attach_state[:recording_studio_attachable_around_attach_depth].to_i
      end

      def around_attach_depth=(depth)
        around_attach_state[:recording_studio_attachable_around_attach_depth] = depth
      end

      def around_attach_state
        defined?(ActiveSupport::IsolatedExecutionState) ? ActiveSupport::IsolatedExecutionState : Thread.current
      end
    end

    module SlotGuard
      private

      def resolve_slot!(recording, slot:)
        options = capability_options_for(recording)
        [options, RecordingStudioAttachable::Slots.resolve_write(options, slot: slot)]
      end

      def slot_validation_options(capability_options, slot = nil)
        options = capability_options.to_h.symbolize_keys
        return { slots: options[:slots] } if options.key?(:slots)
        return { reject_slot: true } if slot.present?

        {}
      end

      def active_slot_recording(parent, slot)
        RecordingStudioAttachable::Queries::ForRecording.new(
          recording: parent, scope: :direct, slot: slot, per_page: 1
        ).call.first
      end

      def enforce_one_file!(resolved, count)
        return unless resolved[:cardinality] == :one && count > 1

        raise ArgumentError, "This slot accepts one file at a time"
      end

      def validate_blob!(blob, capability_options: {})
        config = RecordingStudioAttachable.configuration
        validation_options = capability_validation_options(capability_options)
        allowed_content_types = validation_options[:allowed_content_types] || config.allowed_content_types
        refuse_type!(blob, config, allowed_content_types)
        refuse_size!(blob, capability_options)
        RecordingStudioAttachable::ImageLimits.refuse!(blob, capability_options: capability_options)
      end

      def refuse_type!(blob, config, allowed_content_types)
        return if config.allowed_content_type?(blob.content_type, allowed_content_types: allowed_content_types)

        raise ArgumentError,
              "Blob content type #{blob.content_type.inspect} is not allowed. Allowed types: #{allowed_content_types.join(', ')}"
      end

      def refuse_size!(blob, capability_options)
        max_file_size = configured_capability_option(capability_options, :max_file_size)
        return if max_file_size.blank? || blob.byte_size <= max_file_size

        raise ArgumentError, "Blob exceeds maximum file size"
      end

      def capability_validation_options(capability_options)
        capability_options.to_h.slice(:allowed_content_types, :enabled_attachment_kinds)
      end
    end

    class ApplicationService < BaseService
      include AroundAttachHook
      include SlotGuard

      private

      def require_recording_studio!
        return if defined?(RecordingStudio)

        raise RecordingStudioAttachable::DependencyUnavailableError, "RecordingStudio must be loaded to use RecordingStudioAttachable"
      end

      def resolve_actor(explicit_actor)
        explicit_actor || (defined?(Current) && Current.respond_to?(:actor) ? Current.actor : nil)
      end

      def capability_options_for(recording)
        owner_type = RecordingStudioAttachable::Authorization.owner_type_for(recording)
        return {} unless defined?(RecordingStudio) && RecordingStudio.respond_to?(:capability_options) && owner_type.present?

        RecordingStudio.capability_options(:attachable, for_type: owner_type) || {}
      end

      def configured_capability_option(capability_options, option_name)
        capability_options.fetch(option_name) { RecordingStudioAttachable.configuration.public_send(option_name) }
      end

      def authorize!(action:, actor:, recording:, capability_options: capability_options_for(recording))
        RecordingStudioAttachable::Authorization.authorize!(
          action: action,
          actor: actor,
          recording: recording,
          capability_options: capability_options
        )
      end

      def root_recording_for(recording)
        return recording unless recording.respond_to?(:root_recording)

        recording.root_recording || recording
      end

      def owner_recording_for(recording)
        RecordingStudioAttachable::Authorization.owner_recording_for(recording)
      end

      def attachment_recording!(recording)
        return recording if recording&.recordable_type == "RecordingStudioAttachable::Attachment"

        raise ArgumentError, "Recording is not an attachment"
      end

      def attachment_owner_recording!(recording)
        attachment = attachment_recording!(recording)
        return attachment.parent_recording if attachment.parent_recording.present?

        raise ArgumentError, "Attachment recording must belong to a parent recording"
      end

      def metadata_for(attachment:, extra: {})
        {
          attachment_recording_id: extra[:attachment_recording_id],
          parent_recording_id: extra[:parent_recording_id],
          root_recording_id: extra[:root_recording_id],
          attachment_recordable_id: attachment.id,
          previous_attachment_recordable_id: extra[:previous_attachment_recordable_id],
          attachment_kind: attachment.attachment_kind,
          name: attachment.name,
          original_filename: attachment.original_filename,
          content_type: attachment.content_type,
          byte_size: attachment.byte_size,
          batch_id: extra[:batch_id],
          source: extra[:source] || "direct_upload"
        }.compact
      end

      def signed_blob!(signed_blob_id, capability_options:, recording:, actor:, slot: nil)
        blob = DirectUpload.accept!(signed_blob_id, recording: recording, actor: actor, slot: slot)
        validate_blob!(blob, capability_options: capability_options)
        DirectUpload.sniff!(blob, capability_options)
        blob
      end

      def create_imported_blob!(io:, filename:, content_type:, service_name: nil, metadata: nil)
        stored_type = DirectUpload.import_content_type(io, filename: filename, declared: content_type)
        ActiveStorage::Blob.create_and_upload!(**{
          io: io, filename: filename, content_type: stored_type, identify: false,
          service_name: service_name, metadata: metadata
        }.compact)
      end

      def build_attachment!(blob:, name:, description:, capability_options:, root_recording:, slot: nil,
                            declared_options: nil, **presentation)
        source = declared_options || capability_options
        RecordingStudioAttachable::Attachment.build_from_blob(
          blob:, name:, description:, root_recording:, slot:,
          caption: presentation[:caption], credit: presentation[:credit], alt_text: presentation[:alt_text],
          validation_options: capability_validation_options(capability_options).merge(slot_validation_options(source, slot))
        )
      end

      def transaction_wrapper(&)
        if defined?(RecordingStudio::Recording) && RecordingStudio::Recording.respond_to?(:transaction)
          RecordingStudio::Recording.transaction(&)
        else
          yield
        end
      end
    end
  end
end
