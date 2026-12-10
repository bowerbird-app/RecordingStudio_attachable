class AttachmentChromesController < ApplicationController
  recording_studio_layout { nil }

  def show
    @page = Page.first!
    @page_recording = RecordingStudio::Recording.unscoped.find_by!(recordable: @page)
    @album_recording = ensure_album_recording(@page_recording.root_recording)
    @album_attachments = @album_recording.attachments(scope: :direct, per_page: 20).to_a
    @return_to = attachment_chromes_path
  end

  private

  def ensure_album_recording(root)
    album = Album.find_or_create_by!(title: "Batch")
    RecordingStudio::Recording.unscoped.find_or_create_by!(
      root_recording_id: root.id,
      recordable: album
    ) do |recording|
      recording.parent_recording_id = root.id
    end
  end
end
