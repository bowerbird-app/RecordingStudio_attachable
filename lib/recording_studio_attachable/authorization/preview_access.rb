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

        Decision.new(public_preview?(hidden: hidden, actor: actor, owner: owner, capability_options: capability_options))
      end

      private

      def reader_visible?(hidden, actor, recording)
        !hidden || admin_on_parent?(actor, recording)
      end

      # Trash, the owner, and this actor's availability are already decided.
      # A nil actor means those checks were the anonymous decision, so the
      # cache is public. A hidden recording is private. Accessible denies a
      # nil actor before it walks, so a signed-in allow stays private unless
      # a host authorizer can allow an anonymous viewer. That role check is
      # the only second pass. Availability runs again only when the owner
      # hook can answer differently for no actor.
      def public_preview?(hidden:, actor:, owner:, capability_options:)
        return false if hidden
        return true if actor.nil?
        return false unless anonymous_role?(owner, capability_options)
        return true unless OwnerAvailability.hooked?(owner)

        owner_available?(action: :view, actor: nil, recording: owner)
      end

      def anonymous_role?(owner, capability_options)
        return false unless authorization_adapter(capability_options).respond_to?(:call)

        role_allowed?(action: :view, actor: nil, recording: owner, capability_options: capability_options)
      end
    end
  end
end
