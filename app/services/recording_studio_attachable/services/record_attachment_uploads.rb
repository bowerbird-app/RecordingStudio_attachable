# frozen_string_literal: true

require "securerandom"

module RecordingStudioAttachable
  module Services
    class RecordAttachmentUploads < ApplicationService
      class BatchFailure < StandardError; end

      def initialize(parent_recording:, attachments:, actor: nil, impersonator: nil, default_source: "direct_upload", slot: nil)
        @parent_recording = parent_recording
        @attachments = attachments
        @actor = actor
        @impersonator = impersonator
        @default_source = default_source
        @slot = slot
      end

      private

      attr_reader :parent_recording, :attachments, :actor, :impersonator, :default_source, :slot

      def perform
        _declared, resolved = resolve_slot!(parent_recording, slot: slot)
        enforce_one_file!(resolved, Array(attachments).size)
        validate_attachment_count!(resolved[:options])
        resolved_actor = resolve_actor(actor)
        staged = resolve_uploads(resolved)
        blobs = staged.map(&:last)
        root_recording = root_recording_for(parent_recording)
        incoming = RecordingStudioAttachable::StorageLimit::IncomingBytes.for(root_recording, blobs)

        batch_id = SecureRandom.uuid
        created = []
        failures = nil

        begin
          with_around_attach(parent_recording: parent_recording, actor: resolved_actor, blobs: blobs) do
            RecordingStudioAttachable::StorageLimit.with_storage_capacity!(root_recording, incoming) do
              transaction_wrapper do
                staged.each do |payload,|
                  result = RecordAttachmentUpload.call(
                    parent_recording: parent_recording,
                    signed_blob_id: payload.fetch(:signed_blob_id),
                    name: payload[:name],
                    description: payload[:description],
                    caption: payload[:caption],
                    credit: payload[:credit],
                    alt_text: payload[:alt_text],
                    actor: actor,
                    impersonator: impersonator,
                    batch_id: batch_id,
                    metadata: payload_metadata(payload),
                    slot: slot
                  )

                  if result.failure?
                    failures = [payload.merge(error: result.error)]
                    raise BatchFailure, result.error
                  end

                  created << result.value
                end
              end
            end
          end
        rescue BatchFailure
          return failure("One or more attachments failed to finalize", errors: failures)
        end

        success(created)
      end

      def resolve_uploads(resolved)
        resolved_actor = resolve_actor(actor)
        Array(attachments).map do |payload|
          blob = signed_blob!(
            payload.fetch(:signed_blob_id),
            capability_options: resolved[:options],
            recording: parent_recording,
            actor: resolved_actor,
            slot: resolved[:slot]
          )
          [payload, blob]
        end
      end

      def validate_attachment_count!(capability_options)
        max_file_count = configured_capability_option(capability_options, :max_file_count)
        return if max_file_count.blank? || Array(attachments).size <= max_file_count

        noun = max_file_count == 1 ? "file" : "files"
        raise ArgumentError, "You can upload up to #{max_file_count} #{noun} at a time"
      end

      def payload_metadata(payload)
        payload.fetch(:metadata, {}).to_h.merge(source: payload[:source].presence || default_source)
      end
    end
  end
end
