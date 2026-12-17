# frozen_string_literal: true

module RecordingStudioAttachable
  module Services
    class RecordAttachmentUpload < ApplicationService
      def initialize(parent_recording:, signed_blob_id:, actor: nil, impersonator: nil, name: nil, description: nil,
                     caption: nil, credit: nil, alt_text: nil, batch_id: nil, metadata: {}, slot: nil)
        @parent_recording = parent_recording
        @signed_blob_id = signed_blob_id
        @actor = actor
        @impersonator = impersonator
        @name = name
        @description = description
        @caption = caption
        @credit = credit
        @alt_text = alt_text
        @batch_id = batch_id
        @metadata = metadata
        @slot = slot
      end

      private

      attr_reader :parent_recording, :signed_blob_id, :actor, :impersonator, :name, :description,
                  :caption, :credit, :alt_text, :batch_id, :metadata, :slot

      def perform
        require_recording_studio!
        resolved_actor = resolve_actor(actor)
        declared, resolved = resolve_slot!(parent_recording, slot: slot)
        authorize!(action: :upload, actor: resolved_actor, recording: parent_recording, capability_options: declared)

        blob = signed_blob!(
          signed_blob_id,
          capability_options: resolved[:options],
          recording: parent_recording,
          actor: resolved_actor,
          slot: resolved[:slot]
        )
        RecordingStudioAttachable.configuration.before_save&.call(
          parent_recording: parent_recording,
          actor: resolved_actor,
          blob: blob
        )
        existing = resolved[:cardinality] == :one ? active_slot_recording(parent_recording, resolved[:slot]) : nil
        if existing
          return with_around_attach(parent_recording: parent_recording, actor: resolved_actor, blobs: [blob]) do
            replace_existing(existing, resolved_actor, resolved)
          end
        end

        root_recording = root_recording_for(parent_recording)
        incoming = RecordingStudioAttachable::StorageLimit::IncomingBytes.for(root_recording, [blob])
        event = with_around_attach(parent_recording: parent_recording, actor: resolved_actor, blobs: [blob]) do
          RecordingStudioAttachable::StorageLimit.with_storage_capacity!(root_recording, incoming) do
            record_new_attachment(blob, resolved_actor, root_recording, declared, resolved)
          end
        end

        success(event.recording)
      end

      def replace_existing(existing, resolved_actor, resolved)
        ReplaceAttachmentFile.call(
          attachment_recording: existing,
          signed_blob_id: signed_blob_id,
          actor: resolved_actor,
          impersonator: impersonator,
          name: name,
          description: description,
          slot: resolved[:slot],
          upload: true,
          metadata: metadata
        )
      end

      def record_new_attachment(blob, resolved_actor, root_recording, declared, resolved)
        attachment = build_attachment!(
          blob: blob,
          name: name,
          description: description,
          caption: caption,
          credit: credit,
          alt_text: alt_text,
          capability_options: resolved[:options],
          declared_options: declared,
          slot: resolved[:slot],
          root_recording: root_recording
        )
        RecordingStudio.record!(
          action: "attachment_uploaded",
          recordable: attachment,
          root_recording: root_recording,
          parent_recording: parent_recording,
          actor: resolved_actor,
          impersonator: impersonator,
          metadata: metadata_for(
            attachment: attachment,
            extra: metadata.merge(
              parent_recording_id: parent_recording.id,
              root_recording_id: root_recording.id,
              batch_id: batch_id,
              slot: resolved[:slot]
            )
          )
        )
      end
    end
  end
end
