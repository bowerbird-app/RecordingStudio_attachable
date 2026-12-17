# frozen_string_literal: true

module RecordingStudioAttachable
  module Services
    class ImportAttachmentPayloads < ApplicationService # rubocop:disable Metrics/ClassLength
      class BatchFailure < StandardError
        attr_reader :result_errors

        def initialize(message, result_errors = [])
          super(message)
          @result_errors = result_errors
        end
      end

      def initialize(parent_recording:, attachments:, actor: nil, impersonator: nil, context: nil, slot: nil)
        @parent_recording = parent_recording
        @attachments = attachments
        @actor = actor
        @impersonator = impersonator
        @context = context
        @slot = slot
      end

      private

      attr_reader :parent_recording, :attachments, :actor, :impersonator, :context, :slot

      def perform
        _declared, resolved = resolve_slot!(parent_recording, slot: slot)
        enforce_one_file!(resolved, Array(attachments).size)
        validate_attachment_count!(resolved[:options])

        created = []
        failures = nil

        RecordingStudioAttachable::StorageLimit.tracking_discards do
          begin
            transaction_wrapper do
              import_io_payloads!(created)
              finalize_blob_payloads!(created)
              import_remote_payloads!(created)
            end
          rescue BatchFailure => e
            purge_created_attachments(created)
            return failure(e.message, errors: e.result_errors.presence || failures || [])
          end

          success(created)
        end
      rescue BatchFailure => e
        purge_created_attachments(created)
        failure(e.message, errors: e.result_errors.presence || failures || [])
      end

      def import_io_payloads!(created)
        io_payloads = attachments.select { |payload| payload[:io].present? }
        return if io_payloads.empty?

        result = RecordingStudioAttachable::Services::ImportAttachments.call(
          parent_recording: parent_recording,
          actor: actor,
          impersonator: impersonator,
          attachments: io_payloads,
          source: source_for(io_payloads.first, fallback: "provider_import"),
          slot: slot
        )

        handle_result!(result, fallback_error: "One or more attachments failed to import")
        created.concat(Array(result.value))
      end

      def finalize_blob_payloads!(created)
        blob_payloads = attachments.select { |payload| payload[:signed_blob_id].present? }
        return if blob_payloads.empty?

        result = RecordingStudioAttachable::Services::RecordAttachmentUploads.call(
          parent_recording: parent_recording,
          actor: actor,
          impersonator: impersonator,
          attachments: blob_payloads,
          default_source: source_for(blob_payloads.first, fallback: "direct_upload"),
          slot: slot
        )

        handle_result!(result, fallback_error: "One or more attachments failed to finalize")
        created.concat(Array(result.value))
      end

      def import_remote_payloads!(created)
        remote_payloads_by_provider.each do |provider, payloads|
          result = provider.import_remote_attachments(
            parent_recording: parent_recording,
            attachments: payloads,
            actor: actor,
            impersonator: impersonator,
            context: context
          )

          handle_result!(result, fallback_error: "One or more remote attachments failed to import")
          created.concat(Array(result.value))
        end
      end

      def remote_payloads_by_provider
        attachments.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |payload, grouped|
          next if payload[:provider_payload].blank?

          provider = RecordingStudioAttachable.configuration.upload_provider(payload[:provider_key])
          raise ArgumentError, "Unknown upload provider" if provider.blank?

          grouped[provider] << payload
        end
      end

      def validate_attachment_count!(capability_options)
        max_file_count = configured_capability_option(capability_options, :max_file_count)
        return if max_file_count.blank? || attachments.size <= max_file_count

        noun = max_file_count == 1 ? "file" : "files"
        raise ArgumentError, "You can upload up to #{max_file_count} #{noun} at a time"
      end

      def handle_result!(result, fallback_error:)
        return if result.success?

        raise BatchFailure.new(result.error.presence || fallback_error, result.errors)
      end

      def source_for(payload, fallback:)
        payload[:source].presence || payload[:provider_key].presence || fallback
      end

      def purge_created_attachments(created)
        blobs = Array(created).filter_map do |recording|
          attachment = recording&.recordable
          next unless attachment.respond_to?(:file)

          attachment.file&.blob
        end
        RecordingStudioAttachable::StorageLimit.discard_unattached!(blobs)
      end
    end
  end
end
