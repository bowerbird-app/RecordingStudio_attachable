# frozen_string_literal: true

require "test_helper"

class TiptapLazyAddonTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.find_by(email: "admin@admin.com") || User.create!(
      email: "admin@admin.com",
      password: "Password",
      password_confirmation: "Password",
      name: "Avery"
    )
    sign_in @user
    workspace = Workspace.find_or_create_by!(name: "Studio Workspace")
    Current.actor = @user
    @root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_workspace_access!(@root)
    @page = Page.create!(title: "Lazy editor #{SecureRandom.hex(4)}")
    RecordingStudio::Recording.unscoped.find_or_create_by!(
      root_recording_id: @root.id,
      parent_recording_id: @root.id,
      recordable: @page
    )
  end

  teardown do
    Current.actor = nil if defined?(Current)
  end

  test "an editor page asks for the image addon by import and a page without an editor does not preload tiptap" do
    get edit_page_path(@page)

    assert_response :success
    options = tiptap_options(response.body)
    addon = options.fetch("addons").find { |entry| entry.is_a?(Hash) && entry["name"] == "attachment_image" }
    assert_equal "recording_studio_attachable/tiptap/attachment_image_addon", addon.fetch("import")
    assert_equal "Insert image", addon.dig("options", "i18n", "tiptap.insert_image")
    assert_includes options.fetch("toolbar"), "attachmentImage"

    get root_path

    assert_response :success
    preloads = modulepreload_hrefs(response.body)
    assert_empty preloads.grep(/@tiptap|attachment_image_addon/)
    application = fetch_import(response.body, "application")
    assert_not_includes application, "recording_studio_attachable/tiptap/attachment_image_addon"
    assert_not_includes application, "@tiptap/"
  end

  private

  def tiptap_options(html)
    node = Nokogiri::HTML(html).at_css("[data-flat-pack--tiptap-options-value]")
    JSON.parse(node["data-flat-pack--tiptap-options-value"])
  end

  def modulepreload_hrefs(html)
    Nokogiri::HTML(html).css('link[rel="modulepreload"]').filter_map { |link| link["href"] }
  end

  def fetch_import(html, specifier)
    map = JSON.parse(Nokogiri::HTML(html).at_css('script[type="importmap"]').text)
    get map.fetch("imports").fetch(specifier)
    assert_response :success
    response.body
  end

  def grant_workspace_access!(root)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor: @user)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end
end
