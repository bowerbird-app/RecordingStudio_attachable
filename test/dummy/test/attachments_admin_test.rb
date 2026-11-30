# frozen_string_literal: true

require "test_helper"

class AttachmentsAdminTest < ActionDispatch::IntegrationTest
  setup do
    @previous_actor = Current.actor
    configuration = RecordingStudioAdmin.configuration
    @previous_admin_root_resolver = RecordingStudioAccessible.configuration.admin_root_resolver
    @previous_access_resolver = configuration.access_recording_resolver
    @actor = create_user("admin-staff-#{SecureRandom.hex(4)}@example.com")
    @outsider = create_user("admin-outsider-#{SecureRandom.hex(4)}@example.com")
    workspace = Workspace.create!(name: "Admin #{SecureRandom.hex(4)}")
    Current.actor = @actor
    @root = RecordingStudio.create_root_recording!(workspace, actor: @actor)
    grant_admin!(@actor, @root)
    install_admin_resolver!(@root)
    @attachment = import_file(@root, "secret-ledger.pdf", "application/pdf", "%PDF-1.4\nsecret-ledger")
  end

  teardown do
    Current.actor = @previous_actor
    RecordingStudioAccessible.configuration.admin_root_resolver = @previous_admin_root_resolver
    RecordingStudioAdmin.configuration.access_recording_resolver = @previous_access_resolver
  end

  test "site admin sees totals and charts without a file" do
    sign_in @actor
    pages = rendered_admin

    assert_includes pages, "Attachments"
    assert_includes pages, "Usage"
    assert_includes pages, "Storage used"
    assert_includes pages, "Total storage over time"
    assert_includes pages, "New attachments over time"
    assert_includes pages, "Uploads by kind"
    assert_includes pages, "Uploads by content type"
    assert_match(/\d+(?:\.\d+)? (?:Bytes|KB|MB|GB|TB)/, pages)
    refute_includes pages, "secret-ledger"
    refute_includes pages, "Secret Ledger"
    refute_includes pages, @attachment.id.to_s
    refute_match(%r{active_storage|/blobs/}, pages)
  end

  test "usage chart follows the week grouping" do
    sign_in @actor
    tags = ApplicationController.helpers.javascript_importmap_tags
    assert_includes tags, "controllers/recording_studio_admin/screen_filters_controller"
    index = Rails.root.join("app/javascript/controllers/index.js").read
    assert_includes index, 'eagerLoadControllersFrom("controllers/recording_studio_admin", application)'

    get "/admin/screens/attachments_usage/chart", params: { group_by: "day" }
    assert_response :success
    day_points = chart_points(response.body)

    get "/admin/screens/attachments_usage/chart", params: { group_by: "week" }
    assert_response :success
    week_points = chart_points(response.body)

    assert_operator day_points.size, :>, week_points.size
    assert_operator week_points.size, :>, 1
    refute_includes response.body, "secret-ledger"
    refute_includes response.body, "Secret Ledger"
  end

  test "a signed-in user without admin access is denied" do
    sign_in @outsider

    get "/admin/sections/attachments"
    assert_response :forbidden

    get "/admin/screens/attachments_usage"
    assert_response :forbidden
  end

  private

  def chart_points(body)
    match = body.match(/flat-pack--chart-series-value="([^"]+)"/)
    refute_nil match, body[0, 500]
    series = JSON.parse(CGI.unescapeHTML(match[1]))
    series.first.fetch("data")
  end

  def rendered_admin
    [ "/admin/sections/attachments", "/admin/screens/attachments_usage" ].flat_map do |path|
      page = get_page(path)
      [ page, *frame_pages(page) ]
    end.join("\n")
  end

  def get_page(path)
    get path
    assert_response :success, path
    response.body
  end

  def frame_pages(page)
    page.scan(/\b(?:src|href)="([^"]*\/admin\/[^"]*)"/).flatten.uniq.filter_map do |source|
      next if source.include?("secret-ledger")

      get source
      response.body if response.successful?
    end
  end

  def install_admin_resolver!(recording)
    RecordingStudioAccessible.configuration.admin_root_resolver = -> { recording }
  end

  def grant_admin!(actor, recording)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end

  def create_user(email)
    User.create!(
      email: email,
      password: "Password123!",
      password_confirmation: "Password123!",
      name: email.split("@").first
    )
  end

  def import_file(root, filename, content_type, body)
    root.import_attachment(
      io: StringIO.new(body),
      filename: filename,
      content_type: content_type,
      name: "Secret Ledger",
      actor: @actor,
      source: "admin_test"
    )
  end
end
