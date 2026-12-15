# frozen_string_literal: true

require "test_helper"
require "base64"
require "stringio"
require "view_component/test_helpers"

class FileListHostProbe < ViewComponent::Base
  def initialize(recording:, **opts)
    @recording = recording
    @opts = opts
  end

  def call
    attachable_file_list(@recording, **@opts)
  end
end

class FileListComponentTest < ActionDispatch::IntegrationTest
  include ViewComponent::TestHelpers

  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  setup do
    @previous_actor = Current.actor
    password = "Password123!"
    @owner = User.create!(
      email: "files-owner-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Owner"
    )
    @viewer = User.create!(
      email: "files-viewer-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Viewer"
    )
    @stranger = User.create!(
      email: "files-stranger-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Stranger"
    )
    sign_in @owner
    Current.actor = @owner
    workspace = Workspace.create!(name: "Files #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @owner)
    bootstrap!(@root, @owner)
    grant!(@viewer, :view)
    page_recording = @root.record(Page, actor: @owner) { |page| page.title = "Files page" }
    @page = page_recording.recordable
    @beacon = "Beacon #{SecureRandom.hex(4)}"
    @second = "Second #{SecureRandom.hex(4)}"
    @notes = "Notes #{SecureRandom.hex(4)}"
    @image = attach!(@beacon, "image/png", PNG)
    @extra = attach!(@second, "image/png", PNG)
    @pdf = attach!(@notes, "application/pdf", "%PDF-1.4\n")
    @original_roles = RecordingStudioAttachable.configuration.auth_roles.dup
  end

  teardown do
    Current.actor = @previous_actor
    RecordingStudioAttachable.configuration.auth_roles = @original_roles if @original_roles
    Thread.current[:file_list_hide_trash] = nil
  end

  test "a manager sees rows and mounted open download and remove links" do
    get page_path(@page)

    assert_response :success
    assert_includes response.body, @beacon
    assert_includes response.body, @second
    assert_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}"
    assert_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}/download"
    assert_match(%r{action="/recording_studio_attachable/attachments/#{@image.id}\?[^"]*return_to=}, response.body)
    assert_includes response.body, "redirect_mode=return_to"
  end

  test "a viewer sees rows and download and does not see remove" do
    sign_in @viewer
    get page_path(@page)

    assert_response :success
    assert_includes response.body, @beacon
    assert_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}/download"
    assert_no_match(%r{action="/recording_studio_attachable/attachments/#{@image.id}\?}, response.body)
  end

  test "download is hidden when the viewer is not allowed to download" do
    RecordingStudioAttachable.configuration.auth_roles = @original_roles.merge(download: :admin)
    sign_in @viewer
    get page_path(@page)

    assert_response :success
    assert_includes response.body, @beacon
    assert_not_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}/download"

    sign_in @owner
    get page_path(@page)

    assert_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}/download"
  end

  test "a denied viewer sees nothing unless empty copy is given" do
    sign_in @stranger
    get page_path(@page)

    assert_response :success
    assert_not_includes response.body, @beacon
    assert_not_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}"

    Current.actor = @stranger
    render_inline(RecordingStudioAttachable::FileListComponent.new(recording: @root, empty: "No files for you"))

    assert_includes rendered_content, "No files for you"
    assert_not_includes rendered_content, @beacon

    render_inline(RecordingStudioAttachable::FileListComponent.new(recording: @root))

    assert_equal "", rendered_content.to_s.strip
  end

  test "another component renders the list without including attachable helpers" do
    refute_includes FileListHostProbe.included_modules, RecordingStudioAttachable::ApplicationHelper
    Current.actor = @owner
    render_inline(FileListHostProbe.new(recording: @root, per_page: 1, return_to: page_path(@page)))

    assert_includes rendered_content, "/recording_studio_attachable/attachments/"
    assert_includes rendered_content, "return_to="
    shown = [@beacon, @second, @notes].count { |name| rendered_content.include?(name) }
    assert_equal 1, shown
  end

  test "kind and per_page limit the rows" do
    Current.actor = @owner
    render_inline(RecordingStudioAttachable::FileListComponent.new(recording: @root, kind: :files, per_page: 8))

    assert_includes rendered_content, @notes
    assert_not_includes rendered_content, @beacon

    render_inline(RecordingStudioAttachable::FileListComponent.new(recording: @root, kind: :images, per_page: 1))

    names = [@beacon, @second].select { |name| rendered_content.include?(name) }
    assert_equal 1, names.size
  end

  test "the grid view links to the file from the host page" do
    get page_path(@page, file_view: :grid)

    assert_response :success
    assert_includes response.body, "lg:grid-cols-5"
    assert_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}"
    assert_not_includes response.body, "/recording_studio_attachable/attachments/#{@image.id}/download"
  end

  test "thumbnail preload queries variant rows once for the page" do
    sqls = []
    callback = lambda do |_name, _start, _finish, _id, payload|
      sql = payload[:sql].to_s
      sqls << sql if sql.include?("active_storage_variant_records")
    end

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      get page_path(@page)
    end

    assert_response :success
    assert_equal 1, sqls.size
    assert_includes sqls.first, " IN ("
  end

  test "remove destroys the recording when trashable is absent" do
    recordable_id = @image.recordable_id
    hide_trash do
      delete recording_studio_attachable.destroy_attachment_path(
        @image,
        redirect_mode: "return_to",
        return_to: page_path(@page)
      )
    end

    assert_response :redirect
    assert_equal "/pages/#{@page.id}", URI.parse(response.location).path
    assert_nil RecordingStudio::Recording.unscoped.find_by(id: @image.id)
    assert RecordingStudioAttachable::Attachment.where(id: recordable_id).exists?
  end

  private

  def attach!(filename, content_type, bytes)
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

  def bootstrap!(recording, actor)
    authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = authorizer
  end

  def grant!(actor, role)
    authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.grant_access(
      recording: @root,
      actor: actor,
      role: role,
      manager_actor: @owner
    )
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = authorizer
  end

  def hide_trash
    unless RecordingStudio::Recording.ancestors.include?(FileListHideTrash)
      RecordingStudio::Recording.prepend(FileListHideTrash)
    end
    Thread.current[:file_list_hide_trash] = true
    yield
  ensure
    Thread.current[:file_list_hide_trash] = nil
  end
end

module FileListHideTrash
  def respond_to?(method_name, include_all = false)
    return false if Thread.current[:file_list_hide_trash] && method_name.to_sym == :recording_studio_trashable_trash!

    super
  end
end
