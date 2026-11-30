# frozen_string_literal: true

require "test_helper"

class MyCloudProviderTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.find_by(email: "admin@admin.com")
    if @user.blank?
      @user = User.new(
        email: "admin@admin.com",
        password: "Password",
        password_confirmation: "Password",
        name: "Avery"
      )
      @user.save!
    end
    sign_in @user
    @workspace = Workspace.first || Workspace.find_or_create_by!(name: "Studio Workspace")
    Current.actor = @user
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @user)
    grant_workspace_access!(@root)
    MyCloud.reset!
  end

  teardown do
    Current.actor = nil if defined?(Current)
    MyCloud.reset!
  end

  test "my_cloud is registered and mounts under the attachable engine" do
    provider = RecordingStudioAttachable.configuration.upload_provider(:my_cloud)
    assert_equal "My Cloud", provider.label
    assert_equal :client_picker, provider.strategy
    assert Rails.application.routes.recognize_path(
      "/recording_studio_attachable/my_cloud/recordings/#{@root.id}/bootstrap",
      method: :get
    )
  end

  test "bootstrap json allows an actor who can upload" do
    get "/recording_studio_attachable/my_cloud/recordings/#{@root.id}/bootstrap.json"

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal "my_cloud", payload.fetch("provider_key")
  end

  test "bootstrap json rejects an actor who cannot upload" do
    outsider = User.create!(
      email: "outsider-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      name: "Outsider"
    )
    sign_in outsider

    get "/recording_studio_attachable/my_cloud/recordings/#{@root.id}/bootstrap.json"

    assert_response :forbidden
    payload = JSON.parse(response.body)
    assert_includes payload.fetch("error"), "upload"
  end

  test "bootstrap json rejects a missing recording" do
    get "/recording_studio_attachable/my_cloud/recordings/#{SecureRandom.uuid}/bootstrap.json"

    assert_response :not_found
    payload = JSON.parse(response.body)
    assert_includes payload.fetch("error"), "Not found"
  end

  test "browse page uses the generic remote file browser" do
    MyCloud.connect!(@user)
    imports_path = "/recording_studio_attachable/my_cloud/recordings/#{@root.id}/imports"
    get imports_path
    assert_response :success
    assert_includes response.body, "Cloud brief.png"
    assert_includes response.body, "Import selected"
    assert_select "form[action=?]", imports_path
    assert_select "ul.flat-pack-list.flat-pack-list-divided"
    assert_select "input[type=checkbox][name=?][value=?][id=?]", "file_ids[]", "file-1", "remote_file_0_file-1"
    assert_select "label[for=?]", "remote_file_0_file-1", text: "Cloud brief.png"
    assert_select "#remote_file_0_file-1_help_text", text: "image/png"
    assert_select "ul.flat-pack-list a[href*=?]", "path=folder-1" do |links|
      assert_includes links.first.text, "Briefs"
    end
    checkbox_ids = css_select("input[type=checkbox][name='file_ids[]']").map { |node| node["id"] }
    assert_equal checkbox_ids.uniq, checkbox_ids
    assert checkbox_ids.all?(&:present?)
    refute_includes response.body, "rounded-lg border border-(--surface-border-color)"
    refute_includes response.body, 'name="file_ids[]" id="file_ids_"'
  end

  test "browse page renders folder rows and breadcrumbs" do
    MyCloud.connect!(@user)
    imports_path = "/recording_studio_attachable/my_cloud/recordings/#{@root.id}/imports"

    get imports_path
    assert_response :success
    assert_includes response.body, "Briefs"
    assert_includes response.body, "path=folder-1"
    assert_select "nav[aria-label=?] a", "Folder", count: 0
    refute_includes response.body, "Nested brief.png"

    get imports_path, params: { path: "folder-1" }
    assert_response :success
    assert_includes response.body, "Nested brief.png"
    assert_select "nav[aria-label=?] a[href=?]", "Folder", imports_path
    assert_select "nav[aria-label=?] span", "Folder", text: "folder-1"
    assert_select "input[type=checkbox][name=?][value=?][id=?]", "file_ids[]", "file-2", "remote_file_0_file-2"
    assert_select "label[for=?]", "remote_file_0_file-2", text: "Nested brief.png"
    assert_select "input[type=hidden][name=?][value=?]", "path", "folder-1"
    refute_includes response.body, "Cloud brief.png"
    refute_includes response.body, "rounded-lg border border-(--surface-border-color)"
  end

  test "connect then import copies a remote file" do
    post "/recording_studio_attachable/my_cloud/recordings/#{@root.id}/connect"
    assert_response :redirect

    post "/recording_studio_attachable/my_cloud/recordings/#{@root.id}/imports",
         params: { file_ids: ["file-1"] }
    assert_response :redirect
    follow_redirect!
    assert_response :success
  end

  test "remote import reconnect maps through the shared imports endpoint" do
    MyCloud.connect!(@user)
    MyCloud.force_reconnect!

    post recording_studio_attachable.recording_attachment_imports_path(@root),
         params: {
           attachment_import: {
             provider_key: "my_cloud",
             attachments: [{ provider_payload: { id: "file-1" } }]
           }
         },
         as: :json

    assert_response :unprocessable_entity
    payload = JSON.parse(response.body)
    assert_includes payload.fetch("error"), "Reconnect"
    assert payload.dig("errors", "url").present?
  end

  private

  def grant_workspace_access!(root)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor: @user)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end
end
