# frozen_string_literal: true

require "test_helper"

class AttachmentImageTitleTest < Minitest::Test
  Snapshot = Struct.new(
    :name, :caption, :original_filename, :content_type, :attachment_kind, :image,
    keyword_init: true
  ) do
    def image?
      return image unless image.nil?

      content_type.to_s.start_with?("image/")
    end
  end

  def test_caption_wins_for_an_image
    attachment = image(name: "fe1d0da3b61d39e2a8e4d11bd37c5e79", caption: "Morning light")

    assert_equal "Morning light", RecordingStudioAttachable::AttachmentImageTitle.for(attachment)
  end

  def test_a_typed_name_wins_over_the_uploaded_filename
    attachment = image(
      name: "Pier",
      original_filename: "fe1d0da3b61d39e2a8e4d11bd37c5e79.jpg"
    )

    assert_equal "Pier", RecordingStudioAttachable::AttachmentImageTitle.for(attachment)
  end

  def test_a_filename_base_or_a_blank_name_falls_back_for_an_image
    hash = "fe1d0da3b61d39e2a8e4d11bd37c5e79"
    stored = image(name: hash, original_filename: "#{hash}.jpg")
    blank = image(name: "  ", original_filename: "#{hash}.jpg")

    assert_equal "Image", RecordingStudioAttachable::AttachmentImageTitle.for(stored)
    assert_equal "Image", RecordingStudioAttachable::AttachmentImageTitle.for(blank)
  end

  def test_other_files_keep_their_name_and_fall_back_to_the_filename
    named = file(name: "field-notes", original_filename: "field-notes.pdf")
    unnamed = file(name: "", original_filename: "field-notes.pdf")

    assert_equal "field-notes", RecordingStudioAttachable::AttachmentImageTitle.for(named)
    assert_equal "field-notes.pdf", RecordingStudioAttachable::AttachmentImageTitle.for(unnamed)
  end

  private

  def image(**attributes)
    Snapshot.new(
      content_type: "image/jpeg",
      attachment_kind: "image",
      original_filename: "photo.jpg",
      **attributes
    )
  end

  def file(**attributes)
    Snapshot.new(
      content_type: "application/pdf",
      attachment_kind: "file",
      image: false,
      **attributes
    )
  end
end
