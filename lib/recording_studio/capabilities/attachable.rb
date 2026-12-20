# frozen_string_literal: true

module RecordingStudio
  module Capabilities
    module Attachable
      def self.to(**options)
        RecordingStudioAttachable::Slots.validate_declaration!(options[:slots]) if options.key?(:slots)
        RecordingStudio::Capabilities.include_for(:attachable, **options)
      end

      module RecordingMethods
        include RecordingStudio::Capability if defined?(RecordingStudio::Capability)

        def attachments(**options)
          assert_attachable_capability!
          RecordingStudioAttachable::Queries::ForRecording.new(
            recording: self,
            **normalize_attachment_slot(options)
          ).call
        end

        def attachment(slot:)
          assert_attachable_capability!
          resolved = RecordingStudioAttachable::Slots.resolve_write(attachable_capability_options, slot: slot)
          RecordingStudioAttachable::Queries::ForRecording.new(
            recording: self,
            scope: :direct,
            slot: resolved[:slot]
          ).first
        end

        def images(scope: nil, include_trashed: false, search: nil, page: nil, per_page: nil, include_files: true, slot: nil) # rubocop:disable Metrics/ParameterLists
          attachments(**attachment_filters(scope:, kind: :images, include_trashed:, search:, page:, per_page:, include_files:, slot:))
        end

        def files(scope: nil, include_trashed: false, search: nil, page: nil, per_page: nil, include_files: true, slot: nil) # rubocop:disable Metrics/ParameterLists
          attachments(**attachment_filters(scope:, kind: :files, include_trashed:, search:, page:, per_page:, include_files:, slot:))
        end

        def has_attachments?(scope: nil, kind: nil, include_trashed: false, include_files: true, slot: nil)
          attachments(**attachment_filters(scope:, kind:, include_trashed:, include_files:, slot:)).exists?
        end

        def record_attachment_upload(**options)
          assert_attachable_capability!
          RecordingStudioAttachable::Services::RecordAttachmentUpload.call(parent_recording: self, **options).value
        end

        def record_attachment_uploads(**options)
          assert_attachable_capability!
          RecordingStudioAttachable::Services::RecordAttachmentUploads.call(
            parent_recording: self,
            **normalize_attachment_uploads_options(options)
          ).value
        end

        def import_attachment(**options)
          assert_attachable_capability!
          RecordingStudioAttachable::Services::ImportAttachment.call(parent_recording: self, **options).value
        end

        def import_attachments(**options)
          assert_attachable_capability!
          RecordingStudioAttachable::Services::ImportAttachments.call(parent_recording: self, **options).value
        end

        def revise_attachment_metadata(**options)
          assert_attachment_recording!
          RecordingStudioAttachable::Services::ReviseAttachmentMetadata.call(attachment_recording: self, **options).value
        end

        def replace_attachment_file(**options)
          assert_attachment_recording!
          RecordingStudioAttachable::Services::ReplaceAttachmentFile.call(attachment_recording: self, **options).value
        end

        def remove_attachment(**options)
          assert_attachment_recording!
          RecordingStudioAttachable::Services::RemoveAttachment.call(attachment_recording: self, **options).value
        end

        def remove_attachments(**options)
          assert_attachable_capability!
          RecordingStudioAttachable::Services::RemoveAttachments.call(parent_recording: self, **options).value
        end

        def restore_attachment(**options)
          assert_attachment_recording!
          RecordingStudioAttachable::Services::RestoreAttachment.call(attachment_recording: self, **options).value
        end

        private

        def assert_attachable_capability!
          return unless respond_to?(:assert_capability!, true)

          assert_capability!(:attachable, for_type: attachable_owner_type)
        end

        def assert_attachment_recording!
          raise ArgumentError, "Recording is not an attachment" unless recordable_type == "RecordingStudioAttachable::Attachment"
        end

        def attachable_owner_type
          recordable_type == "RecordingStudioAttachable::Attachment" ? parent_recording&.recordable_type : recordable_type
        end

        def normalize_attachment_uploads_options(options)
          return options unless options.key?(:signed_blob_ids)

          signed_blob_ids = options.delete(:signed_blob_ids)
          return options if options.key?(:attachments)

          options.merge(
            attachments: Array(signed_blob_ids).compact_blank.map { |signed_blob_id| { signed_blob_id: signed_blob_id } }
          )
        end

        def attachment_filters(**filters)
          filters.delete(:slot) if filters[:slot].blank?
          filters.compact
        end

        def normalize_attachment_slot(options)
          return options unless options.key?(:slot)
          return options.except(:slot) if options[:slot].blank?

          resolved = RecordingStudioAttachable::Slots.resolve_read(attachable_capability_options, slot: options[:slot])
          options.merge(slot: resolved[:slot])
        end

        def attachable_capability_options
          type = respond_to?(:recordable_type) ? recordable_type : nil
          return {} if type.blank? || !defined?(RecordingStudio) || !RecordingStudio.respond_to?(:capability_options)

          (RecordingStudio.capability_options(:attachable, for_type: type) || {}).to_h
        end
      end
    end
  end
end
