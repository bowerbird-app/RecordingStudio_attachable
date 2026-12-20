# frozen_string_literal: true

require "test_helper"
require "base64"
require "rake"
require "stringio"

class WebpVariantTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")
  STILL_GIF = Base64.decode64("R0lGODlhCAAGAIAAAEdwTP///yH/C05FVFNDQVBFMi4wAwEAAAAh+QQFAAAAACwAAAAACAAGAAACBoyPqct9BQA7")
  ANIMATED_GIF = Base64.decode64("R0lGODlhCAAGAIAAAEdwTAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQFAAAAACwAAAAACAAGAAACBoyPqct9BQAh+QQFAAAAACwAAAAACAAGAIBHcEz///8CBoyPqct9BQA7")
  ALPHA_PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAgAAAAGCAYAAAD+Bd/7AAAACXBIWXMAAAPoAAAD6AG1e1JrAAAAtGVYSWZJSSoACAAAAAYAEgEDAAEAAAABAAAAGgEFAAEAAABWAAAAGwEFAAEAAABeAAAAKAEDAAEAAAACAAAAEwIDAAEAAAABAAAAaYcEAAEAAABmAAAAAAAAADhjAADoAwAAOGMAAOgDAAAGAACQBwAEAAAAMDIxMAGRBwAEAAAAAQIDAACgBwAEAAAAMDEwMAGgAwABAAAA//8AAAKgBAABAAAACAAAAAOgBAABAAAABgAAAAAAAADbOK7BAAAAEUlEQVR4nGNgYGAIIIAHvwIAt5EPAZnHtEUAAAAASUVORK5CYII=")

  setup do
    skip "libvips is not available" unless vips_available?

    @previous_variants = RecordingStudioAttachable.configuration.image_variants
    password = "Password123!"
    @owner = User.create!(
      email: "webp-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Webp"
    )
    sign_in @owner
    Current.actor = @owner
    @workspace = Workspace.create!(name: "Webp #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @owner)
    bootstrap!(@root, @owner)
  end

  teardown do
    Current.actor = nil
    RecordingStudioAttachable.configuration.image_variants = @previous_variants if @previous_variants
  end

  test "a png preview is webp and keeps transparency" do
    recording = attach_bytes("mark.png", ALPHA_PNG, "image/png")

    get preview_path(recording, "square_large")

    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_includes response.headers["Content-Disposition"], "mark.webp"
    image = Vips::Image.new_from_buffer(response.body, "")
    assert image.has_alpha?
    assert_operator image.getpoint(0, 0).last, :<, 255
    variant = recording.recordable.preview_target_named(:square_large).image.blob
    assert_equal "image/webp", variant.content_type
    assert_equal "mark.webp", variant.filename.to_s
  end

  test "download still sends the original png" do
    recording = attach_bytes("mark.png", ALPHA_PNG, "image/png")

    get recording_studio_attachable.download_attachment_path(recording)

    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal ALPHA_PNG, response.body
    assert_includes response.headers["Content-Disposition"], "mark.png"
    assert_equal "image/png", recording.recordable.file.blob.content_type
  end

  test "a jpeg preview is webp" do
    jpeg = Vips::Image.new_from_buffer(PNG, "").write_to_buffer(".jpg")
    recording = attach_bytes("photo.jpg", jpeg, "image/jpeg")

    get preview_path(recording, "med")

    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_equal "image/jpeg", recording.recordable.file.blob.content_type
  end

  test "a still gif preview is webp" do
    recording = attach_bytes("still.gif", STILL_GIF, "image/gif")

    get preview_path(recording, "med")

    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_equal "image/webp", recording.recordable.preview_target_named(:med).image.blob.content_type
  end

  test "an animated gif preview stays an animated gif" do
    recording = attach_bytes("loop.gif", ANIMATED_GIF, "image/gif")

    get preview_path(recording, "med")

    assert_response :success
    assert_equal "image/gif", response.media_type
    assert_operator gif_frames(response.body), :>, 1

    get preview_path(recording, "square_large")

    assert_response :success
    assert_equal "image/gif", response.media_type
    assert_operator gif_frames(response.body), :>, 1
  end

  test "a stored webp preview redirects and the stored url uses that copy" do
    recording = attach_bytes("photo.png", PNG, "image/png")
    recording.recordable.preview_target_named(:med).processed

    get preview_path(recording, "med")

    assert_response :redirect
    assert_no_match(%r{/preview/}, response.location.to_s)
    follow_redirect!
    assert_response :success
    assert_equal "image/webp", Marcel::MimeType.for(StringIO.new(response.body))

    ActiveStorage::Current.url_options = { protocol: "http://", host: "www.example.com" }
    url = RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: true)
    assert url.present?
    refute_includes url, "/preview/"
  end

  test "a host format override still serves that format" do
    RecordingStudioAttachable.configuration.image_variants = {
      square_large: { format: :png }
    }
    jpeg = Vips::Image.new_from_buffer(PNG, "").write_to_buffer(".jpg")
    recording = attach_bytes("photo.jpg", jpeg, "image/jpeg")

    get preview_path(recording, "square_large")

    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal "image/png", recording.recordable.preview_target_named(:square_large).image.blob.content_type
  end

  test "the backfill task builds webp copies for an image stored before the format change" do
    recording = attach_bytes("photo.png", PNG, "image/png")
    attachment = recording.recordable
    old = { resize_to_limit: [960, 960] }
    attachment.file.variant(old).processed
    old_blob = attachment.file.variant(old).image.blob
    assert_equal "image/png", old_blob.content_type

    task = rake_task
    task.reenable
    perform_enqueued_jobs { task.execute }

    attachment.reload
    webp = attachment.preview_target_named(:med).image.blob
    assert_equal "image/webp", webp.content_type
    assert webp.service.exist?(webp.key)
    assert_equal "image/png", attachment.file.blob.content_type
    assert old_blob.service.exist?(old_blob.key)
  end

  private

  def vips_available?
    require "vips"
    Vips::Image.new_from_buffer(PNG, "")
    true
  rescue LoadError, Vips::Error
    false
  end

  def attach_bytes(filename, bytes, content_type)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(bytes),
      filename: filename,
      content_type: content_type
    )
    attachment = RecordingStudioAttachable::Attachment.build_from_blob(
      blob: blob,
      name: filename,
      root_recording: @root
    )
    RecordingStudio.record!(
      action: "attachment_uploaded",
      recordable: attachment,
      root_recording: @root,
      parent_recording: @root,
      actor: @owner
    ).recording
  end

  def preview_path(recording, variant_name)
    recording_studio_attachable.attachment_preview_file_path(recording, variant_name: variant_name)
  end

  def gif_frames(bytes)
    image = Vips::Image.new_from_buffer(bytes, "", n: -1)
    image.get("n-pages")
  rescue Vips::Error
    1
  end

  def rake_task
    name = "recording_studio_attachable:backfill_image_variants"
    RecordingStudioAttachable::Engine.load_tasks unless Rake::Task.task_defined?(name)
    Rake::Task[name]
  end

  def bootstrap!(recording, actor)
    authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = authorizer
  end
end
