# frozen_string_literal: true

require "application_system_test_case"

class TiptapLazyAddonSystemTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    @user = User.find_by(email: "admin@admin.com") || User.create!(
      email: "admin@admin.com",
      password: "Password",
      password_confirmation: "Password",
      name: "Avery"
    )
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
    login_as @user, scope: :user
  end

  teardown do
    Current.actor = nil if defined?(Current)
  end

  test "a page without an editor requests no tiptap modules" do
    visit root_path
    assert_text "Workspace"

    names = settled_tiptap_requests
    assert_empty names, names.inspect
  end

  test "the editor loads one tiptap core and the attachment image tool inserts from the library" do
    visit edit_page_path(@page)

    assert_selector "button[data-tool='attachmentImage']", wait: 20
    click_on "Insert image"
    assert_text "No images found for this page yet."

    node_name = page.evaluate_script(<<~JS)
      (function() {
        var element = document.querySelector("[data-controller~='flat-pack--tiptap']")
        var controller = window.Stimulus.getControllerForElementAndIdentifier(element, "flat-pack--tiptap")
        var node = controller && controller._editor && controller._editor.schema.nodes.image
        return node ? node.name : null
      })()
    JS
    assert_equal "image", node_name

    names = settled_tiptap_requests
    cores = names.grep(%r{://esm\.sh/@tiptap/core@})
    versions = cores.map { |name| name[%r{@tiptap/core@([\d.]+)}, 1] }.uniq
    module_files = cores.grep(%r{/core\.mjs(?:\?|$)})
    assert_equal 1, versions.size, cores.inspect
    assert_equal 1, module_files.size, cores.inspect
  end

  private

  def settled_tiptap_requests
    previous = nil
    8.times do
      current = page.evaluate_script(<<~JS)
        performance.getEntriesByType("resource")
          .map((entry) => entry.name)
          .filter((name) => name.includes("@tiptap/"))
      JS
      return current if current == previous
      previous = current
      sleep 0.25
    end
    previous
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
