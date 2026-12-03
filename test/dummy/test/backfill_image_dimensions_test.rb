# frozen_string_literal: true

require "test_helper"
require "base64"
require "rake"
require "stringio"

class BackfillImageDimensionsTest < ActiveJob::TestCase
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  test "the rake task analyzes image blobs missing a dimension and enqueues preprocessing" do
    missing = image_blob
    missing.update!(metadata: {})
    half = image_blob
    half.update!(metadata: { "width" => 8 })
    measured = image_blob
    measured.update!(metadata: { "width" => 3, "height" => 4, "marker" => "stay" })
    svg = image_blob("drawing.svg", "<svg></svg>", "image/svg+xml")
    svg.update!(metadata: {})

    missing_owner = hold(missing)
    half_owner = hold(half)
    measured_owner = hold(measured)
    clear_enqueued_jobs

    task = rake_task
    task.reenable
    task.execute

    assert missing.reload.metadata["width"].to_i.positive?
    assert missing.metadata["height"].to_i.positive?
    assert half.reload.metadata["height"].to_i.positive?
    assert_equal 3, measured.reload.metadata["width"]
    assert_equal 4, measured.metadata["height"]
    assert_equal "stay", measured.metadata["marker"]
    assert_equal({}, svg.reload.metadata)
    ids = enqueued_jobs.filter_map { |job| job[:args] if job[:job] == RecordingStudioAttachable::PreprocessVariantsJob }
    assert_includes ids, [missing_owner.id]
    assert_includes ids, [half_owner.id]
    assert_not_includes ids, [measured_owner.id]
  end

  private

  def image_blob(filename = "photo.png", bytes = PNG, content_type = "image/png")
    ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(bytes),
      filename: filename,
      content_type: content_type
    )
  end

  def hold(blob)
    attachment = RecordingStudioAttachable::Attachment.create!(
      name: "Photo #{SecureRandom.hex(4)}",
      attachment_kind: "image",
      original_filename: blob.filename.to_s,
      content_type: blob.content_type,
      byte_size: blob.byte_size
    )
    ActiveStorage::Attachment.create!(name: "file", record: attachment, blob: blob)
    attachment
  end

  def rake_task
    name = "recording_studio_attachable:backfill_image_dimensions"
    RecordingStudioAttachable::Engine.load_tasks unless Rake::Task.task_defined?(name)
    Rake::Task[name]
  end
end
