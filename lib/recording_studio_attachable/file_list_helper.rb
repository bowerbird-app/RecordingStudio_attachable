# frozen_string_literal: true

module RecordingStudioAttachable
  module FileListHelper
    def attachable_file_list(recording, **opts)
      render(RecordingStudioAttachable::FileListComponent.new(recording: recording, **opts))
    end
  end
end
