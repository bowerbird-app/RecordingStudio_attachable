# frozen_string_literal: true

require "test_helper"
require "base64"
require "digest"
require "stringio"

class ImageLoadingPerformanceTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  setup do
    @previous_actor = Current.actor
    password = "Password123!"
    @owner = User.create!(
      email: "loading-owner-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Owner"
    )
    @stranger = User.create!(
      email: "loading-stranger-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Stranger"
    )
    sign_in @owner
    Current.actor = @owner
    workspace = Workspace.create!(name: "Loading #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @owner)
    bootstrap!(@root, @owner)
    @profile = @root.record(Profile, actor: @owner) { |profile| profile.title = "Loading profile" }
  end

  teardown do
    Current.actor = @previous_actor
  end

  test "collection editor defers modal and inactive display images" do
    images = 3.times.map { |index| attach_root_image("shot-#{index}.png") }

    get attachment_editor_path

    assert_response :success
    refute_match(%r{<img[^>]+src="[^"]*/attachments/#{images.first.id}/file"}, response.body)
    refute_match(%r{<img[^>]+src="[^"]*/preview/large"}, response.body)
    assert_includes response.body, "preview/large"
    assert_includes response.body, "deferred-image"
    assert_includes response.body, "/attachments/#{images.first.id}/download"
    assert_includes response.body, "data-deferred-src="
    images.each do |recording|
      assert_includes response.body, "/attachments/#{recording.id}/preview/"
    end
  end

  test "library gallery and list mark later thumbnails lazy and keep access checks" do
    10.times { |index| attach_root_image("gallery-#{index}.png") }

    get recording_studio_attachable.recording_attachments_path(@root, view: :grid, kind: :images)
    assert_response :success
    assert_includes response.body, 'loading="lazy"'
    assert_select "link[rel=stylesheet]"

    get recording_studio_attachable.recording_attachments_path(@root, view: :list, kind: :images)
    assert_response :success
    assert_includes response.body, 'loading="lazy"'

    sign_in @stranger
    Current.actor = @stranger
    get recording_studio_attachable.recording_attachments_path(@root, view: :grid, kind: :images)
    assert_response :redirect
  end

  test "attachment show hero stays eager" do
    recording = attach_root_image("hero.png")

    get recording_studio_attachable.attachment_path(recording)

    assert_response :success
    refute_includes response.body, 'loading="lazy"'
    assert_includes response.body, "/preview/large"
  end

  test "attachment slot lookup and the file button skip COUNT queries" do
    avatar = attach_profile_image(:avatar, "avatar.png")
    attach_profile_image(:gallery, "gallery.png")

    slot_queries = capture_sql { @profile.attachment(slot: :avatar) }
    assert_equal avatar.id, @profile.attachment(slot: :avatar).id
    assert_equal 0, count_queries(slot_queries)

    button_queries = capture_sql do
      RecordingStudioAttachable::AttachmentFileButton.attachment_recording_for(@profile, slot: :avatar)
    end
    assert_equal 0, count_queries(button_queries)

    unslotted_queries = capture_sql do
      RecordingStudioAttachable::AttachmentFileButton.attachment_recording_for(@root)
    end
    assert_equal 0, count_queries(unslotted_queries)

    listed = @profile.attachments(slot: :gallery).to_a
    assert_equal 1, listed.size
  end

  private

  def count_queries(sqls)
    sqls.count { |sql| sql.match?(/\bCOUNT\s*\(/i) }
  end

  def capture_sql
    sqls = []
    callback = lambda do |_name, _start, _finish, _id, payload|
      sqls << payload[:sql].to_s.gsub(/\s+/, " ")
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    sqls
  end

  def attach_root_image(filename)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(PNG),
      filename: filename,
      content_type: "image/png"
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

  def attach_profile_image(slot, filename)
    blob = RecordingStudioAttachable::DirectUpload.prepare!(
      recording: @profile,
      actor: @owner,
      filename: filename,
      byte_size: PNG.bytesize,
      checksum: Base64.strict_encode64(Digest::MD5.digest(PNG)),
      content_type: "image/png",
      slot: slot
    )
    blob.upload(StringIO.new(PNG))
    result = RecordingStudioAttachable::Services::RecordAttachmentUpload.call(
      parent_recording: @profile,
      signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(blob),
      actor: @owner,
      name: filename,
      slot: slot
    )
    raise result.error if result.failure?

    result.value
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
