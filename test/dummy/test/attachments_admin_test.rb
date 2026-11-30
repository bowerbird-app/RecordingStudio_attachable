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
    assert_includes pages, "flat-pack--chart-compact-ticks-value"
    assert_includes pages, "&quot;PDF&quot;"
    refute_includes pages, "secret-ledger"
    refute_includes pages, "Secret Ledger"
    refute_includes pages, @attachment.id.to_s
    refute_match(%r{active_storage|/blobs/}, pages)
  end

  test "registers the read-only attachments section" do
    section = RecordingStudioAdmin.section_for("attachments")
    screen = RecordingStudioAdmin.screen_for("attachments_usage")
    keys = %w[
      widgets.attachments.storage_used
      widgets.attachments.storage_over_time
      widgets.attachments.uploads_over_time
      widgets.attachments.by_kind
      widgets.attachments.by_content_type
    ]

    assert_equal RecordingStudioAttachable::Admin::Section, section
    assert_equal :site, section.blast_radius
    link_names = section.links.map { |link| link.name.to_s }
    assert_equal [ "usage" ], link_names
    assert_equal :secondary, section.links.first.style
    assert_equal %i[ compact compact compact compact ], section.widget_usages.map(&:view_variant)
    assert_equal RecordingStudioAttachable::Admin::UsageScreen, screen
    assert_equal :site, screen.blast_radius
    assert_operator screen, :<, RecordingStudioAdmin::Screen
    refute_operator screen, :<, RecordingStudioAdmin::Resource
    assert_nil screen.table_value
    assert_equal %i[ date_range group_by ], screen.filters.map(&:key)
    keys.each { |key| assert RecordingStudioAdmin.widget_for(key), key }
    assert_equal keys.last(3), screen.widget_keys
    assert_equal "1 KB", RecordingStudioAttachable::Admin.format_bytes(1024)
    assert_equal "1 GB", RecordingStudioAttachable::Admin.format_bytes(1024**3)
    assert_equal "1.5 GB", RecordingStudioAttachable::Admin.format_bytes((3 * (1024**3)) / 2)
    assert_equal "1.2 GB", RecordingStudioAttachable::Admin.format_bytes(1_288_490_188)
    assert_equal "1000 Bytes", RecordingStudioAttachable::Admin.format_bytes(1000)

    context = Object.new
    context.define_singleton_method(:access_recording) { nil }
    context.define_singleton_method(:current_actor) { nil }
    assert_equal false, RecordingStudioAttachable::Admin.site_open?(context)
    assert_equal 0, RecordingStudioAttachable::Admin.scalar(context, "attachments.storage_used")
    assert_equal [], RecordingStudioAttachable::Admin.storage_series(context).first[:data]
    assert_equal [], RecordingStudioAttachable::Admin.kind_series(context).first[:data]
  end

  test "usage chart follows the week grouping" do
    sign_in @actor
    tags = ApplicationController.helpers.javascript_importmap_tags
    assert_includes tags, "controllers/recording_studio_admin/screen_filters_controller"
    index = Rails.root.join("app/javascript/controllers/index.js").read
    assert_includes index, 'eagerLoadControllersFrom("controllers/recording_studio_admin", application)'
    assert_includes index, 'import "recording_studio_attachable/byte_chart"'
    assert_includes tags, "recording_studio_attachable/byte_chart"

    get "/admin/screens/attachments_usage/chart", params: { group_by: "day" }
    assert_response :success
    day_points = chart_points(response.body)

    get "/admin/screens/attachments_usage/chart", params: { group_by: "week" }
    assert_response :success
    week_points = chart_points(response.body)

    assert_operator day_points.size, :>, week_points.size
    assert_operator week_points.size, :>, 1
    options = chart_options(response.body)
    last_x = week_points.last.fetch("x")
    assert_includes response.body, "flat-pack--chart-compact-ticks-value"
    assert_equal true, options["byte_ticks"]
    assert_operator options.dig("xaxis", "max"), :>, Time.iso8601("#{last_x}T00:00:00Z").to_f * 1000
    assert_operator options.dig("grid", "padding", "right"), :>, 0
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

  test "chart options keep the series shape inside the card" do
    line = RecordingStudioAttachable::Admin::ChartOptions.compact_line
    bars = RecordingStudioAttachable::Admin::ChartOptions.bars(
      [ { name: "Uploads", data: [ { x: "Image", y: 4 }, { x: "File", y: 1 } ] } ]
    )
    storage = RecordingStudioAttachable::Admin::ChartOptions.storage(
      [ { name: "Storage", data: [ { x: "2026-11-30", y: 5_816_150 } ] } ],
      :week
    )

    compact = RecordingStudioAttachable::Admin::ChartOptions.compact_storage

    assert_equal true, line.dig(:chart, :sparkline, :enabled)
    assert_equal false, line.dig(:chart, :animations, :enabled)
    assert_equal true, compact[:byte_tooltip]
    assert_nil compact[:byte_ticks]
    assert_equal false, compact[:integer_ticks]
    assert_equal true, bars.dig(:chart, :sparkline, :enabled)
    assert_equal false, bars.dig(:xaxis, :labels, :show)
    assert_equal "category", bars.dig(:xaxis, :type)
    assert_equal false, bars.dig(:plotOptions, :bar, :horizontal)
    assert_equal "top", bars.dig(:plotOptions, :bar, :dataLabels, :position)
    assert_equal true, bars[:category_labels]
    assert_equal false, bars[:integer_ticks]
    assert_operator bars.dig(:yaxis, :max), :>, 4
    assert_equal true, storage[:byte_ticks]
    assert_operator storage.dig(:xaxis, :max), :>, Time.iso8601("2026-11-30T00:00:00Z").to_f * 1000
  end

  private

  def chart_points(body)
    series = JSON.parse(CGI.unescapeHTML(chart_attribute(body, "series")))
    series.first.fetch("data")
  end

  def chart_options(body)
    JSON.parse(CGI.unescapeHTML(chart_attribute(body, "options")))
  end

  def chart_attribute(body, name)
    match = body.match(/flat-pack--chart-#{name}-value="([^"]+)"/)
    refute_nil match, body[0, 500]
    match[1]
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
