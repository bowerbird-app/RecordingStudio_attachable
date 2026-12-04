# frozen_string_literal: true

module RecordingStudioAttachable
  module Authorization
    # Signed-in preview permission and the anonymous cache flag, from one trash walk.
    module PreviewAccess
      Decision = Struct.new(:public_cache)

      def authorize_preview!(recording:, actor:, capability_options: nil)
        hidden = TrashVisibility.hidden?(recording)
        raise OwnerUnavailableError, "Not found" unless reader_visible?(hidden, actor, recording)

        owner = owner_recording_for(recording)
        assert_attachable_enabled!(recording: owner, capability_options: capability_options)
        message = denial_message(:view, owner)
        unless role_allowed?(action: :view, actor: actor, recording: owner, capability_options: capability_options)
          raise NotAuthorizedError, message
        end
        raise OwnerUnavailableError, message unless owner_available?(action: :view, actor: actor, recording: owner)

        Decision.new(anonymous_preview?(hidden, owner, capability_options))
      end

      private

      def reader_visible?(hidden, actor, recording)
        !hidden || admin_on_parent?(actor, recording)
      end

      def anonymous_preview?(hidden, owner, capability_options)
        return false if hidden
        return false unless attachable_enabled?(recording: owner, capability_options: capability_options)
        return false unless role_allowed?(
          action: :view, actor: nil, recording: owner, capability_options: capability_options
        )

        owner_available?(action: :view, actor: nil, recording: owner)
      end
    end
  end
end
