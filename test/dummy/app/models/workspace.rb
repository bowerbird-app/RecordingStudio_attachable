class Workspace < ApplicationRecord
  recording_studio_recordable(
    label: "Workspace",
    plural_label: "Workspaces",
    root: true
  )
  RecordingStudio.enable_capability(:accessible, on: self) if defined?(RecordingStudio)

  if defined?(RecordingStudioAdmin::AllowsAdminSections)
    include RecordingStudioAdmin::AllowsAdminSections

    recording_studio_admin_sections do
      section :attachments
    end
  end

  include RecordingStudio::Capabilities::Attachable.to(
    allowed_content_types: [ "image/*", "application/pdf", "text/plain" ],
    max_file_size: 25.megabytes,
    enabled_attachment_kinds: %i[ image file ]
  )
end
