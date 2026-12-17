# frozen_string_literal: true

class Profile < ApplicationRecord
  recording_studio_recordable(
    label: "Profile",
    plural_label: "Profiles",
    root: false,
    allowed_parent_types: ["Workspace"]
  )

  include RecordingStudio::Capabilities::Attachable.to(
    allowed_content_types: ["image/*", "application/pdf"],
    max_file_size: 25.megabytes,
    max_file_count: 20,
    enabled_attachment_kinds: %i[image file],
    slots: {
      avatar: {
        cardinality: :one,
        allowed_content_types: %w[image/png image/jpeg image/webp],
        max_file_size: 5.megabytes
      },
      background: {
        cardinality: :one,
        allowed_content_types: %w[image/png image/jpeg image/webp],
        max_file_size: 10.megabytes
      },
      gallery: {
        cardinality: :many,
        max_file_count: 10
      }
    }
  )

  validates :title, presence: true

  def readonly?
    false
  end
end
