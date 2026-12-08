# frozen_string_literal: true

require_relative "preview_recording/ancestors"
require_relative "preview_recording/stored_variant"
require_relative "preview_recording/stored_variant/statement"

module RecordingStudioAttachable
  # Loads one attachment recording for a preview redirect.
  #
  # Ancestors come back in one query so trash visibility does not query once
  # per recording. Recordables on that chain load only when a host authorizer
  # or availability hook will read them. The stored variant is loaded after
  # authorization. Accessible loads its own ancestor chain for the role check.
  module PreviewRecording
    module_function

    def load(id)
      recording = RecordingStudio::Recording.find(id)
      raise ActiveRecord::RecordNotFound unless attachment?(recording)

      Ancestors.attach!(recording)
      recording
    end

    def attachment?(recording)
      recording.recordable_type == "RecordingStudioAttachable::Attachment"
    end

    def preload_stored_variant!(recording)
      StoredVariant.attach!(recording)
    end
    private_class_method :attachment?
  end
end
