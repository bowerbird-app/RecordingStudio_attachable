# frozen_string_literal: true

require "test_helper"

class AttachmentsMetricsTest < ActiveSupport::TestCase
  setup do
    @previous_actor = Current.actor
    configuration = RecordingStudioAdmin.configuration
    @previous_admin_root_resolver = RecordingStudioAccessible.configuration.admin_root_resolver
    @previous_access_resolver = configuration.access_recording_resolver
    @actor = create_user("metrics-staff-#{SecureRandom.hex(4)}@example.com")
    @denied = create_user("metrics-denied-#{SecureRandom.hex(4)}@example.com")
    workspace = Workspace.create!(name: "Metrics #{SecureRandom.hex(4)}")
    Current.actor = @actor
    @root = RecordingStudio.create_root_recording!(workspace, actor: @actor)
    grant_view!(@actor, @root, role: :admin)
    install_admin_resolver!(@root)
    RecordingStudioMetrics.registry.reset!
    RecordingStudioAttachable::Metrics.register!
  end

  teardown do
    Current.actor = @previous_actor
    configuration = RecordingStudioAdmin.configuration
    RecordingStudioAccessible.configuration.admin_root_resolver = @previous_admin_root_resolver
    configuration.access_recording_resolver = @previous_access_resolver
  end

  test "registers the attachments metrics on the operations API" do
    identifiers = RecordingStudioMetrics.for_resource(:attachments).map(&:identifier)

    assert_includes identifiers, "attachments.storage_used"
    assert_includes identifiers, "attachments.storage_used_over_time"
    assert_includes identifiers, "attachments.uploads_over_time"
    assert_includes identifiers, "attachments.by_kind"
    assert_includes identifiers, "attachments.by_content_type"

    assert_equal "Storage used", RecordingStudioMetrics.find("attachments.storage_used").title
    assert_equal "Storage used over time", RecordingStudioMetrics.find("attachments.storage_used_over_time").title
    assert_equal "Uploads over time", RecordingStudioMetrics.find("attachments.uploads_over_time").title
    assert_equal "Uploads by kind", RecordingStudioMetrics.find("attachments.by_kind").title
    assert_equal "Uploads by content type", RecordingStudioMetrics.find("attachments.by_content_type").title

    RecordingStudioMetrics.for_resource(:attachments).each do |definition|
      assert_equal [:operations], definition.exposed_apis
      assert_equal :site, definition.blast_radius
      tool = definition.identifier.sub(".", "-")
      assert_match(/\A[a-z][a-z0-9_]*-[a-z][a-z0-9_]*\z/, tool)
      assert_operator tool.size, :<=, 64
    end

    assert_equal :timeseries, RecordingStudioMetrics.find("attachments.uploads_over_time").result_type
    assert_equal :timeseries, RecordingStudioMetrics.find("attachments.storage_used_over_time").result_type
    assert_equal :scalar, RecordingStudioMetrics.find("attachments.storage_used").result_type
    assert_equal :breakdown, RecordingStudioMetrics.find("attachments.by_kind").result_type
    assert_equal :breakdown, RecordingStudioMetrics.find("attachments.by_content_type").result_type
    assert_equal %i[day week month year], RecordingStudioMetrics.find("attachments.uploads_over_time").intervals
    assert_equal %i[day week month year], RecordingStudioMetrics.find("attachments.storage_used_over_time").intervals
    assert_empty RecordingStudioMetrics.find("attachments.storage_used").intervals
    assert_empty RecordingStudioMetrics.find("attachments.by_kind").intervals
    assert_empty RecordingStudioMetrics.find("attachments.by_content_type").intervals
  end

  test "storage_used sums live current snapshots and ignores trash and revisions" do
    jpeg = import_file(@root, "hero.jpg", "image/jpeg", "jpeg-bytes")
    import_file(@root, "notes.txt", "text/plain", "plain-text-bytes")
    trashed = import_file(@root, "gone.jpg", "image/jpeg", "trashed-bytes")
    jpeg.revise_attachment_metadata(actor: @actor, caption: "Revised caption")
    trashed.remove_attachment(actor: @actor)

    live_ids = RecordingStudio::Recording.where(
      recordable_type: "RecordingStudioAttachable::Attachment",
      trashed_at: nil
    ).select(:recordable_id)
    expected = RecordingStudioAttachable::Attachment.where(id: live_ids).sum(:byte_size)
    raw_total = RecordingStudioAttachable::Attachment.sum(:byte_size)

    result = execute("attachments.storage_used")

    assert_equal expected, result.value
    assert_operator raw_total, :>, result.value
    assert_operator RecordingStudioAttachable::Attachment.where(id: jpeg.reload.recordable_id).count, :==, 1
    assert_operator RecordingStudioAttachable::Attachment.where(name: jpeg.recordable.name).count, :>=, 2
  end

  test "storage_used_over_time is the running total of live bytes" do
    early = travel_to(Time.utc(2026, 2, 10, 12)) do
      import_file(@root, "early.txt", "text/plain", "early-bytes")
    end
    march = travel_to(Time.utc(2026, 3, 10, 12)) do
      recording = import_file(@root, "march-total.txt", "text/plain", "march-bytes")
      recording.revise_attachment_metadata(actor: @actor, caption: "Revised caption")
      recording
    end
    april = travel_to(Time.utc(2026, 4, 2, 12)) do
      import_file(@root, "april-total.txt", "text/plain", "april-bytes")
    end
    trashed = travel_to(Time.utc(2026, 4, 2, 12)) do
      recording = import_file(@root, "gone-total.txt", "text/plain", "trashed-bytes")
      recording.remove_attachment(actor: @actor)
      recording
    end

    result = execute(
      "attachments.storage_used_over_time",
      interval: :month,
      start_at: Time.utc(2026, 3, 1),
      end_at: Time.utc(2026, 5, 1)
    )
    values = result.data.to_h { |row| [ row[:date], row[:value].to_i ] }
    baseline = bytes_created_before(Time.utc(2026, 3, 1))
    march_bytes = march.reload.recordable.byte_size
    april_bytes = april.recordable.byte_size

    assert_equal "running_total", result.metadata[:semantics]
    assert_operator baseline, :>=, early.recordable.byte_size
    assert_equal baseline + march_bytes, values["2026-03-01"]
    assert_equal april_bytes, values["2026-04-01"] - values["2026-03-01"]
    assert_operator trashed.reload.recordable.byte_size, :>, 0
    assert_equal bytes_created_before(Time.utc(2026, 5, 1)), values["2026-04-01"]
    assert_operator RecordingStudioAttachable::Attachment.where(original_filename: "march-total.txt").count, :>=, 2

    payload = RecordingStudioMetrics::Api::ExecuteHandler.call(
      build_api_context(
        @actor,
        name: "storage_used_over_time",
        interval: "month",
        from: "2026-03-01T00:00:00Z",
        to: "2026-05-01T00:00:00Z"
      )
    )

    assert_equal "attachments.storage_used_over_time", payload[:metric]
    api_values = payload[:data].to_h { |row| [ row[:date], row[:value].to_i ] }
    assert_equal values["2026-04-01"], api_values["2026-04-01"]
  end

  test "uploads_over_time counts created_at in the window" do
    travel_to Time.utc(2026, 3, 10, 12) do
      import_file(@root, "march.txt", "text/plain", "march-bytes")
    end
    travel_to Time.utc(2026, 4, 2, 12) do
      import_file(@root, "april.txt", "text/plain", "april-bytes")
    end

    result = execute(
      "attachments.uploads_over_time",
      interval: :month,
      start_at: Time.utc(2026, 3, 1),
      end_at: Time.utc(2026, 5, 1)
    )

    values = result.data.to_h { |row| [row[:date], row[:value]] }
    assert_operator values["2026-03-01"], :>=, 1
    assert_operator values["2026-04-01"], :>=, 1
    assert_equal "records_created_during_period", result.metadata[:semantics]
  end

  test "by_kind and by_content_type use the current live snapshot" do
    import_file(@root, "kind.jpg", "image/jpeg", "image-bytes")
    import_file(@root, "kind.txt", "text/plain", "text-bytes")
    trashed = import_file(@root, "kind-gone.pdf", "application/pdf", "pdf-bytes")
    trashed.remove_attachment(actor: @actor)

    kinds = execute("attachments.by_kind").data.to_h { |row| [row[:key].to_s, row[:value]] }
    types = execute("attachments.by_content_type").data.to_h { |row| [row[:key].to_s, row[:value]] }

    live_ids = RecordingStudio::Recording.where(
      recordable_type: "RecordingStudioAttachable::Attachment",
      trashed_at: nil
    ).select(:recordable_id)
    live = RecordingStudioAttachable::Attachment.where(id: live_ids)

    assert_equal live.where(attachment_kind: "image").count, kinds["image"]
    assert_equal live.where(attachment_kind: "file").count, kinds["file"]
    assert_equal live.where(content_type: "image/jpeg").count, types["image/jpeg"]
    assert_equal live.where(content_type: "text/plain").count, types["text/plain"]
    assert_nil types["application/pdf"]
  end

  test "execute handler returns the value when access allows" do
    payload = RecordingStudioMetrics::Api::ExecuteHandler.call(
      build_api_context(@actor, name: "storage_used")
    )

    assert_equal "attachments.storage_used", payload[:metric]
    assert_equal execute("attachments.storage_used").value, payload[:value]
  end

  test "execute handler accepts from to and interval only on uploads_over_time" do
    travel_to Time.utc(2026, 3, 10, 12) do
      import_file(@root, "from-to.txt", "text/plain", "from-to-bytes")
    end

    payload = RecordingStudioMetrics::Api::ExecuteHandler.call(
      build_api_context(
        @actor,
        name: "uploads_over_time",
        interval: "month",
        from: "2026-03-01T00:00:00Z",
        to: "2026-05-01T00:00:00Z"
      )
    )

    assert_equal "attachments.uploads_over_time", payload[:metric]
    values = payload[:data].to_h { |row| [row[:date], row[:value]] }
    assert_operator values["2026-03-01"], :>=, 1

    scalar = RecordingStudioMetrics::Api::ExecuteHandler.call(
      build_api_context(@actor, name: "storage_used")
    )
    assert_equal execute("attachments.storage_used").value, scalar[:value]
    refute scalar.key?(:data)
  end

  test "execute handler is 403 when access denies" do
    error = assert_raises(RecordingStudioApi::AuthorizationError) do
      RecordingStudioMetrics::Api::ExecuteHandler.call(
        build_api_context(@denied, name: "storage_used")
      )
    end

    assert_match(/not authorized/i, error.message)
  end

  test "staff can_view and a non-admin cannot" do
    assert RecordingStudioAttachable::Api::Access.can_view?(build_api_context(@actor))
    refute RecordingStudioAttachable::Api::Access.can_view?(build_api_context(@denied))
  end

  test "admin root resolver is the metrics root" do
    other = other_root
    with_admin_root(-> { other }) do
      refute RecordingStudioAttachable::Api::Access.can_view?(build_api_context(@actor))
    end

    grant_view!(@actor, other, role: :view)
    with_admin_root(-> { other }) do
      assert RecordingStudioAttachable::Api::Access.can_view?(build_api_context(@actor))
    end
  end

  test "access recording resolver is not the metrics admin root" do
    original_access = RecordingStudioAdmin.configuration.access_recording_resolver
    RecordingStudioAdmin.configuration.access_recording_resolver = ->(_context) { @root }
    with_admin_root(nil) do
      refute RecordingStudioAttachable::Api::Access.can_view?(build_api_context(@actor))
    end
  ensure
    RecordingStudioAdmin.configuration.access_recording_resolver = original_access
  end

  test "admin root resolver raising denies without an exception" do
    result = with_admin_root(-> { raise NoMethodError, "undefined method `controller'" }) do
      RecordingStudioAttachable::Api::Access.can_view?(build_api_context(@actor))
    end

    assert_equal false, result
  end

  test "admin root resolver returning nil denies" do
    result = with_admin_root(-> { nil }) do
      RecordingStudioAttachable::Api::Access.can_view?(build_api_context(@actor))
    end

    assert_equal false, result
  end

  test "discovery hides metrics from denied callers" do
    denied = RecordingStudioMetrics::Api::DiscoveryHandler.call(build_api_context(@denied))
    denied_ids = denied.fetch(:metrics).map { |row| row[:identifier] }
    refute_includes denied_ids, "attachments.storage_used"

    allowed = RecordingStudioMetrics::Api::DiscoveryHandler.call(build_api_context(@actor))
    allowed_ids = allowed.fetch(:metrics).map { |row| row[:identifier] }

    assert_includes allowed_ids, "attachments.storage_used"
  end

  private

  def execute(identifier, **params)
    RecordingStudioMetrics.execute(
      identifier,
      context: site_context,
      **params
    )
  end

  def site_context
    RecordingStudioMetrics::Context.new(
      actor: @actor,
      scope: :site,
      site_authorized: true,
      timezone: "UTC"
    )
  end

  def build_api_context(actor, name: "storage_used", interval: nil, from: nil, to: nil)
    grant = Struct.new(:actor).new(actor)
    params = {
      resource: "attachments",
      name: name,
      interval: interval,
      start: nil,
      start_at: nil,
      end: nil,
      end_at: nil,
      from: from,
      to: to,
      timezone: "UTC",
      filters: {}
    }
    context = Object.new
    context.define_singleton_method(:access_grant) { grant }
    context.define_singleton_method(:api_client) { actor }
    context.define_singleton_method(:access_recording) { nil }
    context.define_singleton_method(:root_recording) { nil }
    context.define_singleton_method(:api_key) { :operations }
    context.define_singleton_method(:params) { params }
    context
  end

  def install_admin_resolver!(recording)
    RecordingStudioAccessible.configuration.admin_root_resolver = -> { recording }
  end

  def with_admin_root(resolver)
    configuration = RecordingStudioAccessible.configuration
    original = configuration.admin_root_resolver
    configuration.admin_root_resolver = resolver
    yield
  ensure
    configuration.admin_root_resolver = original
  end

  def other_root
    workspace = Workspace.create!(name: "Metrics other #{SecureRandom.hex(4)}")
    RecordingStudio.create_root_recording!(workspace, actor: Current.actor)
  end

  def grant_view!(actor, recording, role: :view)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = if role.to_sym == :admin
      RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    else
      owner = create_user("metrics-owner-#{SecureRandom.hex(4)}@example.com")
      boot = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: owner)
      raise boot.error if boot.failure?

      RecordingStudioAccessible.grant_access(
        recording: recording,
        actor: actor,
        role: role,
        manager_actor: owner
      )
    end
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
      io: StringIO.new(bytes_for(content_type, body)),
      filename: filename,
      content_type: content_type,
      name: filename,
      actor: @actor,
      source: "metrics_test"
    )
  end

  def bytes_created_before(time)
    ids = RecordingStudio::Recording.where(
      recordable_type: "RecordingStudioAttachable::Attachment",
      trashed_at: nil,
      created_at: ...time
    ).select(:recordable_id)
    RecordingStudioAttachable::Attachment.where(id: ids).sum(:byte_size).to_i
  end

  def bytes_for(content_type, body)
    case content_type
    when "image/jpeg" then "\xFF\xD8\xFF".b
    when "application/pdf" then "%PDF-1.4\n"
    else body
    end
  end
end
