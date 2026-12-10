class Album < ApplicationRecord
  recording_studio_recordable(
    label: "Album",
    plural_label: "Albums",
    root: false,
    allowed_parent_types: ["Workspace"]
  )

  include RecordingStudio::Capabilities::Attachable.to(
    allowed_content_types: [ "image/*" ],
    max_file_size: 25.megabytes,
    max_file_count: 3,
    enabled_attachment_kinds: %i[ image ]
  )

  # The dummy album is mutable so the file-button demo can create the row.
  # Generic Recording Studio recordables are immutable snapshots.
  before_destroy :raise_album_destroy_immutable_error

  validates :title, presence: true

  def readonly?
    false
  end

  private

  def raise_immutable_error; end

  def raise_album_destroy_immutable_error
    raise ActiveRecord::ReadOnlyRecord, "Recordables are immutable; use revise to create a new snapshot."
  end
end
