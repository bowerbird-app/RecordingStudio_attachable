# frozen_string_literal: true

module RecordingStudioAttachable
  module Authorization
    module ScopedView
      def scope_viewable?(actor:, recording:, capability_options: nil)
        return false if recording.blank?
        return false unless visible_to?(recording, actor: actor, action: :view)
        return false unless role_allowed?(
          action: :view, actor: actor, recording: recording, capability_options: capability_options
        )

        owner_available?(action: :view, actor: actor, recording: recording)
      end

      def viewable_under_scope?(recording:, actor:, scope:, capability_options: nil)
        owner = owner_recording_for(recording)
        return false if owner.blank?
        return false unless descends_from?(owner, scope)
        return false unless attachable_enabled?(recording: owner, capability_options: capability_options)
        return false unless visible_until_scope?(recording, actor: actor, scope: scope)

        OwnerAvailability.allowed?(action: :view, actor: actor, recording: owner)
      end

      def descends_from?(recording, scope)
        return false if recording.blank? || scope.blank?

        walk_to_scope?(recording, scope, {})
      end

      private

      def visible_until_scope?(recording, actor:, scope:)
        return true unless TrashVisibility.hidden_until?(recording, scope)

        admin_on_parent?(actor, recording)
      end

      def walk_to_scope?(node, scope, seen)
        return false if node.nil?

        return true if same_recording?(node, scope)

        marker = recording_marker(node)
        return false if seen[marker]

        seen[marker] = true
        walk_to_scope?(node.respond_to?(:parent_recording) ? node.parent_recording : nil, scope, seen)
      end

      def same_recording?(left, right)
        return true if left.equal?(right)
        return false unless left.respond_to?(:id) && right.respond_to?(:id)

        left.id.present? && left.id == right.id
      end

      def recording_marker(recording)
        recording.respond_to?(:id) && recording.id.present? ? recording.id : recording.object_id
      end
    end
  end
end
