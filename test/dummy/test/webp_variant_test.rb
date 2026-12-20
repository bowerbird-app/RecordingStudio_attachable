# frozen_string_literal: true

require "test_helper"
require "base64"
require "rake"
require "stringio"

class WebpVariantTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")
  STILL_GIF = Base64.decode64("R0lGODlhCAAGAIAAAEdwTP///yH/C05FVFNDQVBFMi4wAwEAAAAh+QQFAAAAACwAAAAACAAGAAACBoyPqct9BQA7")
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

  test "an animated gif preview is animated webp" do
    recording = attach_bytes("loop.gif", timed_gif(30, 18), "image/gif")

    get preview_path(recording, "med")

    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_includes response.headers["Content-Disposition"], "loop.webp"
    assert_operator webp_frames(response.body), :>, 1
    assert_equal [100, 200, 300], webp_delays(response.body)
    variant = recording.recordable.preview_target_named(:med).image.blob
    assert_equal "image/webp", variant.content_type
    assert_equal "loop.webp", variant.filename.to_s
  end

  test "a square animated gif preview is a square animated webp" do
    recording = attach_bytes("loop.gif", timed_gif(30, 18), "image/gif")

    get preview_path(recording, "square_small")

    assert_response :success
    assert_equal "image/webp", response.media_type
    image = Vips::Image.new_from_buffer(response.body, "", n: -1)
    page_height = image.get("page-height")
    assert_equal image.width, page_height
    assert_operator image.get("n-pages"), :>, 1
    assert_equal [100, 200, 300], image.get("delay")
    assert_equal 0, image.get("loop")

    portrait = attach_bytes("tall.gif", timed_gif(18, 30), "image/gif")
    get preview_path(portrait, "square_small")
    assert_response :success
    tall = Vips::Image.new_from_buffer(response.body, "", n: -1)
    assert_equal tall.width, tall.get("page-height")
    assert_operator tall.get("n-pages"), :>, 1
    assert_equal [100, 200, 300], tall.get("delay")
  end

  test "a transparent animated gif keeps its alpha in webp copies" do
    recording = attach_bytes("fade.gif", timed_gif(30, 18, transparent_frame: 1), "image/gif")

    get preview_path(recording, "med")
    assert_response :success
    assert_equal "image/webp", response.media_type
    assert webp_frame_alpha(response.body, 1) < 255

    get preview_path(recording, "square_small")
    assert_response :success
    assert_equal "image/webp", response.media_type
    assert webp_frame_alpha(response.body, 1) < 255
  end

  test "download still sends the original animated gif" do
    bytes = timed_gif(30, 18)
    recording = attach_bytes("loop.gif", bytes, "image/gif")

    get recording_studio_attachable.download_attachment_path(recording)

    assert_response :success
    assert_equal "image/gif", response.media_type
    assert_equal bytes, response.body
  end

  test "a stored animated webp preview redirects and the stored url uses that copy" do
    recording = attach_bytes("loop.gif", timed_gif(30, 18), "image/gif")
    recording.recordable.preview_target_named(:med).processed

    get preview_path(recording, "med")

    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_equal "image/webp", Marcel::MimeType.for(StringIO.new(response.body))
    assert_operator webp_frames(response.body), :>, 1

    ActiveStorage::Current.url_options = { protocol: "http://", host: "www.example.com" }
    url = RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: true)
    assert url.present?
    refute_includes url, "/preview/"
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

  test "a host format override still serves that format for an animated gif" do
    RecordingStudioAttachable.configuration.image_variants = {
      med: { format: :png }
    }
    recording = attach_bytes("loop.gif", timed_gif(30, 18), "image/gif")

    get preview_path(recording, "med")

    assert_response :success
    assert_equal "image/png", response.media_type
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

  def timed_gif(width, height, transparent_frame: nil)
    delays = [100, 200, 300]
    colors = [[220, 40, 40], [40, 180, 40], [40, 40, 220]]
    frames = delays.each_index.map do |index|
      frame = Vips::Image.black(width, height, bands: 3).new_from_image(colors[index]).copy(interpretation: :srgb)
      alpha = transparent_frame == index ? 0 : 255
      frame.bandjoin(Vips::Image.black(width, height).new_from_image(alpha))
    end
    joined = frames.reduce { |all, frame| all.join(frame, :vertical) }
    joined = joined.mutate do |mutable|
      mutable.set_type!(Vips::ARRAY_INT_TYPE, "delay", delays)
      mutable.set_type!(GObject::GINT_TYPE, "loop", 0)
      mutable.set_type!(GObject::GINT_TYPE, "page-height", height)
      mutable.set_type!(GObject::GINT_TYPE, "n-pages", delays.size)
    end
    joined.write_to_buffer(".gif")
  end

  def webp_frames(bytes)
    Vips::Image.new_from_buffer(bytes, "", n: -1).get("n-pages")
  end

  def webp_delays(bytes)
    Vips::Image.new_from_buffer(bytes, "", n: -1).get("delay")
  end

  def webp_frame_alpha(bytes, index)
    image = Vips::Image.new_from_buffer(bytes, "", n: -1)
    page_height = image.get("page-height")
    frame = image.crop(0, index * page_height, image.width, page_height)
    frame.getpoint(frame.width / 2, frame.height / 2).last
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
