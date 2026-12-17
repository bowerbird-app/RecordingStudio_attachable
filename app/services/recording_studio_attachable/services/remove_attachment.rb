# frozen_string_literal: true

module RecordingStudioAttachable
  module Services
    class RemoveAttachment < ApplicationService
      def initialize(attachment_recording:, actor: nil, impersonator: nil, metadata: {}, slot: nil)
        @attachment_recording = attachment_recording
        @actor = actor
        @impersonator = impersonator
        @metadata = metadata
        @slot = slot
      end

      private

      attr_reader :attachment_recording, :actor, :impersonator, :metadata, :slot

      def perform
        require_recording_studio!
        owner_recording = attachment_owner_recording!(attachment_recording)
        declared, resolved = resolve_slot!(owner_recording, slot: slot)
        assert_removable_slot!(declared, resolved)
        resolved_actor = resolve_actor(actor)
        authorize!(action: :remove, actor: resolved_actor, recording: owner_recording, capability_options: declared)

        if attachment_recording.respond_to?(:recording_studio_trashable_trash!)
          attachment_recording.log_event!(
            action: "attachment_removed",
            actor: resolved_actor,
            impersonator: impersonator,
            metadata: metadata_for(
              attachment: attachment_recording.recordable,
              extra: metadata.merge(
                attachment_recording_id: attachment_recording.id,
                parent_recording_id: attachment_recording.parent_recording_id,
                root_recording_id: root_recording_for(attachment_recording).id,
                source: "trash"
              )
            )
          )
          attachment_recording.recording_studio_trashable_trash!(actor: resolved_actor, impersonator: impersonator)
        else
          attachment_recording.destroy!
        end

        success(attachment_recording)
      end

      def assert_removable_slot!(declared, resolved)
        current = attachment_recording.recordable
        current_slot = current.respond_to?(:slot) ? current.slot.to_s.presence : nil
        return if current_slot == resolved[:slot]

        return unless RecordingStudioAttachable::Slots.declared?(declared) || current_slot.present?

        raise ArgumentError, "slot does not match this file"
      end
    end
  end
end
