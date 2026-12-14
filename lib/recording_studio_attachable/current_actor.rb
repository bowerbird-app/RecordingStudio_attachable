# frozen_string_literal: true

module RecordingStudioAttachable
  module CurrentActor
    module_function

    def for(context)
      return Current.actor if defined?(Current) && Current.respond_to?(:actor)
      return context.send(:current_user) if context.respond_to?(:current_user, true)

      nil
    end
  end
end
