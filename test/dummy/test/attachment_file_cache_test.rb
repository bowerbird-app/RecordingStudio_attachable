# frozen_string_literal: true

require "test_helper"
require "base64"
require "stringio"

class AttachmentFileCacheTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
  ).freeze

  setup do
    password = "Password123!"
    @owner = User.create!(
      email: "file-cache-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Owner"
    )
    sign_in @owner
    Current.actor = @owner
    @workspace = Workspace.create!(name: "File cache #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @owner)
    bootstrap!(@root, @owner)
    @attachment = attach_png
  end

  teardown do
    Current.actor = nil
    clear_public_reads!
  end

  test "an authorized file is a private day cache and revalidates with 304" do
    get file_path
    assert_response :success
    assert_equal PNG, response.body
    etag = response.headers["ETag"]
    modified = response.headers["Last-Modified"]
    assert etag.present?
    refute_match(/\AW\//, etag.to_s)
    assert modified.present?
    assert_private_day_cache

    get file_path, headers: { "If-None-Match" => etag, "If-Modified-Since" => modified }
    assert_response :not_modified
    assert_equal "", response.body
    assert_private_day_cache
  end

  test "a replaced file changes the etag" do
    get file_path
    first = response.headers["ETag"]

    replacement = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("next-bytes"),
      filename: "next.txt",
      content_type: "text/plain"
    )
    link = ActiveStorage::Attachment.find_by!(
      record_type: "RecordingStudioAttachable::Attachment",
      record_id: @attachment.recordable.id,
      name: "file"
    )
    link.update!(blob: replacement)

    get file_path
    assert_response :success
    refute_equal first, response.headers["ETag"]
  end

  test "an unauthorized conditional request is not a 304" do
    get file_path
    etag = response.headers["ETag"]
    sign_out @owner

    get file_path, headers: { "If-None-Match" => etag }
    refute_equal 304, response.status
    refute_equal 200, response.status
    assert_not_equal PNG, response.body
  end

  test "a publicly visible file uses a shared cache" do
    grant_public_reads!(true)

    get file_path
    assert_public_day_cache

    sign_out @owner
    get file_path
    assert_response :success
    assert_public_day_cache
  end

  private

  def file_path
    recording_studio_attachable.attachment_file_path(@attachment)
  end

  def assert_private_day_cache
    header = response.headers["Cache-Control"].to_s
    assert_includes header, "private"
    assert_includes header, "max-age=86400"
    refute_match(/\bpublic\b/, header)
  end

  def assert_public_day_cache
    header = response.headers["Cache-Control"].to_s
    assert_includes header, "public"
    assert_includes header, "max-age=86400"
    refute_match(/\bprivate\b/, header)
  end

  def attach_png
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(PNG),
      filename: "photo.png",
      content_type: "image/png"
    )
    attachment = RecordingStudioAttachable::Attachment.build_from_blob(
      blob: blob,
      name: "photo.png",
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

  def grant_public_reads!(published)
    Workspace.define_method(:attachable_available_for?) { |**| published }
    @previous_authorizer = RecordingStudioAttachable.configuration.authorize_with
    RecordingStudioAttachable.configuration.authorize_with = lambda do |action:, actor:, recording:, role:|
      if actor.blank?
        %i[view download].include?(action.to_sym)
      else
        RecordingStudioAccessible::Authorization.allowed?(actor: actor, recording: recording, role: role)
      end
    end
  end

  def clear_public_reads!
    RecordingStudioAttachable.configuration.authorize_with = @previous_authorizer if defined?(@previous_authorizer)
    return unless Workspace.method_defined?(:attachable_available_for?)

    Workspace.remove_method(:attachable_available_for?)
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
