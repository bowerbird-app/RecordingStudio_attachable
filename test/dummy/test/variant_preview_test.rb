# frozen_string_literal: true

require "test_helper"
require "base64"
require "stringio"

class VariantPreviewTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  uses_transaction :test_two_concurrent_previews_both_return_one_square

  setup do
    skip "libvips is not available" unless vips_available?

    @previous_variants = RecordingStudioAttachable.configuration.image_variants
    password = "Password123!"
    @owner = User.create!(
      email: "preview-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Preview"
    )
    sign_in @owner
    Current.actor = @owner
    @workspace = Workspace.create!(name: "Preview #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @owner)
    bootstrap!(@root, @owner)
  end

  teardown do
    Current.actor = nil
    RecordingStudioAttachable.configuration.image_variants = @previous_variants if @previous_variants
  end

  test "a square that was never built is built and served" do
    recording = attach_png("photo.png")

    get preview_path(recording)
    assert_response :success
    assert_square response.body
    assert_equal "image/webp", response.media_type
    assert_equal "sandbox", response.headers["Content-Security-Policy"]
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert_predicate variant_file(recording), :present?
    assert variant_file(recording).service.exist?(variant_file(recording).key)
    assert_equal 1, variant_count(recording)

    first_id = variant_file(recording).id
    get preview_path(recording)
    assert_redirected_to_stored_variant(recording)
    assert_equal first_id, variant_file(recording).id
    assert_square response.body
  end

  test "direct mode redirects a stored square to the host url and rails mode stays signed" do
    configuration = RecordingStudioAttachable.configuration
    previous_mode = configuration.url_mode
    previous_host = configuration.direct_url_host
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    blob = variant_file(recording)

    configuration.url_mode = :direct
    configuration.direct_url_host = "images.example.test"
    get preview_path(recording)
    assert_response :redirect
    assert_equal "https://images.example.test/#{blob.key}", response.location
    assert_private_day_cache
    etag = response.headers["ETag"]
    modified = response.headers["Last-Modified"]
    get preview_path(recording), headers: {
      "If-None-Match" => etag,
      "If-Modified-Since" => modified
    }
    assert_response :not_modified
    assert_private_day_cache

    configuration.direct_url_host = nil
    get preview_path(recording)
    assert_response :redirect
    refute_equal "https://images.example.test/#{blob.key}", response.location
    assert_match(%r{/rails/active_storage/disk/}, response.location)

    configuration.url_mode = :rails
    configuration.direct_url_host = "images.example.test"
    get preview_path(recording)
    assert_response :redirect
    refute_equal "https://images.example.test/#{blob.key}", response.location
    assert_match(%r{/rails/active_storage/disk/}, response.location)
  ensure
    configuration.url_mode = previous_mode
    configuration.direct_url_host = previous_host
  end

  test "a stored square redirects without downloading the original" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    service = recording.recordable.file.blob.service
    calls = []
    guard_service(service, calls) do
      get preview_path(recording)
    end

    assert_empty calls
    assert_response :redirect
    assert_no_match(%r{/preview/}, response.location.to_s)
  end

  test "a square whose file is already stored redirects to storage without building another" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    existing_id = variant_file(recording).id

    get preview_path(recording)

    assert_redirected_to_stored_variant(recording)
    assert_equal existing_id, variant_file(recording).id
    assert_equal 1, variant_count(recording)
    assert_square response.body
  end

  test "a square row whose file is missing still redirects and does not rebuild" do
    recording = attach_png("photo.png")
    original = recording.recordable.file.blob
    variant = recording.recordable.preview_target_named(:square_large)
    variant.processed
    stale = variant.image.blob
    stale.service.delete(stale.key)
    assert_not stale.service.exist?(stale.key)

    calls = []
    count_storage_existence(recording) do |existence|
      get preview_path(recording)
      calls.concat(existence)
    end

    assert_empty calls
    assert_response :redirect
    assert_equal stale.id, variant_file(recording).id
    assert_equal 1, variant_count(recording)
    assert original.service.exist?(original.key)
  end

  test "a ready signed-in redirect stays within a small query ceiling" do
    parent = nest_pages(8)
    recording = attach_png("photo.png")
    recording.update_columns(parent_recording_id: parent.id)
    recording.recordable.preview_target_named(:square_large).processed

    queries = capture_queries { get preview_path(recording) }

    assert_response :redirect
    assert_private_day_cache
    assert_operator queries.length, :<=, 6, queries.join("\n---\n")
    refute queries.any? { |sql| sql.include?("FROM \"pages\"") || sql.include?("FROM \"workspaces\"") }
    assert_equal 1, queries.count { |sql| sql.include?("SELECT recording.*, 0 AS depth") }
    assert_equal 1, queries.count { |sql| sql.include?("ancestor_cycle") }
    id_lookups = queries.count { |sql| sql.match?(/FROM "recording_studio_recordings" WHERE "recording_studio_recordings"\."id" = /) }
    assert_operator id_lookups, :<=, 2
  end

  test "a press kit shaped ready preview stays in single digit queries" do
    parent = nest_pages(4)
    recording = attach_png("photo.png")
    recording.update_columns(parent_recording_id: parent.id, root_recording_id: @root.id)
    recording.recordable.preview_target_named(:square_large).processed
    register_kit_audience!

    queries = nil
    existence = nil
    with_press_kit_preview do
      count_storage_existence(recording) do |calls|
        queries = capture_queries { get preview_path(recording) }
        existence = calls
      end
    end

    assert_empty existence
    assert_response :redirect
    assert_public_day_cache
    assert_operator queries.length, :<=, 8, queries.join("\n---\n")
    assert_equal 1, queries.count { |sql| sql.include?("SELECT recording.*, 0 AS depth") }
    assert_equal 1, queries.count { |sql| sql.include?("attachment__id") }
    assert queries.any? { |sql| sql.include?("recording_studio_access_rules") || sql.include?("recordable_type") }
    refute queries.any? { |sql| sql.include?("id\" IN") && sql.include?("WITH RECURSIVE") }
  end

  test "a press kit shaped preview still denies a viewer the authorizer rejects" do
    parent = nest_pages(4)
    Page.where(title: "Level 1").update_all(title: "Draft")
    recording = attach_png("photo.png")
    recording.update_columns(parent_recording_id: parent.id, root_recording_id: @root.id)
    recording.recordable.preview_target_named(:square_large).processed

    with_press_kit_preview do
      get preview_path(recording), headers: { "If-None-Match" => 'W/"another-viewer"' }
    end

    assert_not_equal 304, response.status
    assert_no_match(%r{/rails/active_storage/}, response.location.to_s)
  end

  test "a ready redirect does not ask storage if the variant exists" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed

    calls = []
    count_storage_existence(recording) do |existence|
      get preview_path(recording)
      calls.concat(existence)
    end

    assert_empty calls
    assert_response :redirect
    assert_private_day_cache
  end

  test "a conditional request from someone without access is not a 304" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed

    get preview_path(recording)
    assert_response :redirect
    etag = response.headers["ETag"]
    assert etag.present?

    outsider = User.create!(
      email: "outsider-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      name: "Outsider"
    )
    sign_in outsider
    get preview_path(recording), headers: { "If-None-Match" => etag }

    assert_not_equal 304, response.status
    assert_no_match(%r{/rails/active_storage/}, response.location.to_s)
  end

  test "preprocessing rebuilds a size whose file is missing" do
    recording = attach_png("photo.png")
    attachment = recording.recordable
    transformations = RecordingStudioAttachable::ImageVariant.transformations(attachment.file.blob, :small)
    variant = attachment.file.variant(transformations).processed
    stale = variant.image.blob
    stale.service.delete(stale.key)

    RecordingStudioAttachable::PreprocessVariantsJob.perform_now(attachment.id)

    rebuilt = attachment.reload.file.variant(transformations).image.blob
    assert rebuilt.service.exist?(rebuilt.key)
    assert_not_equal stale.id, rebuilt.id
    assert attachment.file.blob.service.exist?(attachment.file.blob.key)
  end

  test "a jpeg square saved as png is served as png" do
    RecordingStudioAttachable.configuration.image_variants = {
      square_large: { format: :png }
    }
    jpeg = Vips::Image.new_from_buffer(PNG, "").write_to_buffer(".jpg")
    recording = attach_bytes("photo.jpg", jpeg, "image/jpeg")

    get preview_path(recording)

    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal "image/png", variant_file(recording).content_type
    assert_square response.body
  end

  test "two concurrent previews both return one square" do
    recording = attach_png("photo.png")
    service = recording.recordable.file.blob.service
    original_upload = service.method(:upload)
    service.define_singleton_method(:upload) do |key, io, **kwargs|
      sleep 0.4
      original_upload.call(key, io, **kwargs)
    end

    path = preview_path(recording)
    sessions = Array.new(2) { signed_session }
    threads = sessions.map do |session|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          session.get(path)
          [ session.response.status, session.response.body ]
        end
      end
    end
    results = threads.map(&:value)

    assert_equal [ 200, 200 ], results.map(&:first)
    results.each { |(_, body)| assert_square body }
    assert_equal 1, variant_count(recording)
    assert variant_file(recording).service.exist?(variant_file(recording).key)
  ensure
    service&.singleton_class&.remove_method(:upload) if service&.singleton_class&.method_defined?(:upload, false)
    discard_committed_tree!
  end

  test "a failed build is logged, leaves no square row, and does not serve the original" do
    recording = attach_png("photo.png")
    original = recording.recordable.file.blob
    original_bytes = original.download
    service = original.service
    service.define_singleton_method(:upload) do |*_args, **_kwargs|
      raise IOError, "variant upload failed"
    end
    logged = []
    logger = Rails.logger
    original_error = logger.method(:error)
    logger.define_singleton_method(:error) do |message = nil, &block|
      logged << (message || block&.call).to_s
      block ? original_error.call(message, &block) : original_error.call(message)
    end

    error = assert_raises(IOError) { get preview_path(recording) }

    assert_equal "variant upload failed", error.message
    assert_equal 0, variant_count(recording)
    assert_equal original_bytes, original.download
    assert logged.any? { |line| line.include?("variant upload failed") }
  ensure
    service&.singleton_class&.remove_method(:upload) if service&.singleton_class&.method_defined?(:upload, false)
    logger&.singleton_class&.remove_method(:error) if logger&.singleton_class&.method_defined?(:error, false)
  end

  test "a signed out preview is refused and an unknown name is not found" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    sign_out @owner

    get "#{preview_path(recording)}?v=anything"
    assert_not_equal 200, response.status
    assert_no_match(%r{/rails/active_storage/}, response.location.to_s)
    assert_not_square response.body
    refute_day_cache

    sign_in @owner
    get recording_studio_attachable.attachment_preview_file_path(recording, variant_name: "no-such-size")
    assert_response :not_found
    assert_equal "no-store", response.headers["Cache-Control"]
  end

  test "a ready preview repeats the same storage location inside a day" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    service = recording.recordable.file.blob.service
    assert_equal "ActiveStorage::Service::DiskService", service.class.name
    first = nil

    travel_to Time.utc(2026, 6, 15, 12, 0, 0) do
      downloads = []
      guard_service(service, downloads) do
        get preview_path(recording)
        assert_response :redirect
        assert_private_day_cache
        first = response.location
        assert_match(%r{/rails/active_storage/disk/}, first)

        travel 2.minutes
        get preview_path(recording)
        assert_response :redirect
        assert_equal first, response.location
        assert_private_day_cache
        assert_empty downloads
      end

      follow_redirect!
      assert_response :success
    end

    travel_to Time.utc(2026, 6, 16, 12, 0, 0) do
      get preview_path(recording)
      assert_response :redirect
      assert_private_day_cache
      assert_not_equal first, response.location
    end
  end

  test "a disk preview issued near the end of the utc day still opens a day later" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    location = nil

    travel_to Time.utc(2026, 6, 15, 23, 40, 0) do
      get preview_path(recording)
      assert_response :redirect
      location = response.location
    end

    travel_to Time.utc(2026, 6, 16, 23, 40, 0) do
      get location
      assert_response :success
    end

    travel_to Time.utc(2026, 6, 17, 0, 1, 0) do
      get location
      assert_response :not_found
    end
  end

  test "a stored square is a private day cache and revalidates with 304" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    service = recording.recordable.file.blob.service

    travel_to Time.zone.parse("2026-06-15 12:00:00") do
      calls = []
      guard_service(service, calls) do
        get preview_path(recording)
        assert_empty calls
        assert_response :redirect
        assert_private_day_cache
        etag = response.headers["ETag"]
        modified = response.headers["Last-Modified"]
        assert etag.present?
        assert modified.present?

        get preview_path(recording), headers: {
          "If-None-Match" => etag,
          "If-Modified-Since" => modified
        }
        assert_response :not_modified
        assert_private_day_cache
        assert_empty calls
      end

      get "#{preview_path(recording)}?v=#{CGI.escape(recording.recordable.file.blob.checksum)}"
      assert_response :redirect
      assert_private_day_cache
    end
  end

  test "a publicly visible square uses a shared cache" do
    recording = attach_png("photo.png")
    recording.recordable.preview_target_named(:square_large).processed
    grant_public_reads!(true)

    get preview_path(recording)
    assert_public_day_cache

    sign_out @owner
    get preview_path(recording)
    assert_public_day_cache
  ensure
    clear_public_reads!
  end

  test "a square built on request carries the same cache headers" do
    recording = attach_png("photo.png")

    travel_to Time.zone.parse("2026-06-15 12:00:00") do
      get preview_path(recording)
      assert_response :success
      assert_square response.body
      assert_private_day_cache

      get preview_path(recording)
      assert_response :redirect
      assert_private_day_cache
      etag = response.headers["ETag"]
      modified = response.headers["Last-Modified"]

      get preview_path(recording), headers: {
        "If-None-Match" => etag,
        "If-Modified-Since" => modified
      }
      assert_response :not_modified
      assert_private_day_cache
      assert_equal "", response.body
    end
  end

  test "the attachment page preview url changes when the file changes" do
    recording = attach_png("photo.png")
    checksum = recording.recordable.file.blob.checksum

    get recording_studio_attachable.attachment_path(recording)
    assert_response :success
    assert_includes response.body, "v=#{CGI.escape(checksum)}"

    replacement = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(other_png),
      filename: "next.png",
      content_type: "image/png"
    )
    link = ActiveStorage::Attachment.find_by!(
      record_type: "RecordingStudioAttachable::Attachment",
      record_id: recording.recordable.id,
      name: "file"
    )
    link.update!(blob: replacement)

    get recording_studio_attachable.attachment_path(recording)
    assert_response :success
    refute_includes response.body, "v=#{CGI.escape(checksum)}"
    assert_includes response.body, "v=#{CGI.escape(replacement.checksum)}"
  end

  private

  def vips_available?
    require "vips"
    Vips::Image.new_from_buffer(PNG, "")
    true
  rescue LoadError, Vips::Error
    false
  end

  def guard_service(service, calls)
    originals = %i[download open download_chunk].to_h do |name|
      original = service.method(name)
      service.define_singleton_method(name) do |*|
        calls << name
        raise "storage #{name}"
      end
      [name, original]
    end
    yield
  ensure
    originals&.each do |name, original|
      service.define_singleton_method(name) { |*args, **kwargs, &block| original.call(*args, **kwargs, &block) }
    end
  end

  def capture_queries
    queries = []
    callback = lambda do |_name, _started, _finished, _id, payload|
      next if payload[:name].to_s == "SCHEMA" || payload[:cached]

      queries << payload[:sql].to_s.gsub(/\s+/, " ")
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    queries
  end

  def count_storage_existence(recording)
    service = recording.recordable.file.blob.service
    calls = []
    original = service.method(:exist?)
    service.define_singleton_method(:exist?) do |key, *args, **kwargs|
      calls << key
      original.call(key, *args, **kwargs)
    end
    yield calls
  ensure
    if original
      service.define_singleton_method(:exist?) do |*args, **kwargs, &block|
        original.call(*args, **kwargs, &block)
      end
    end
  end

  def with_press_kit_preview
    already_trashed = defined?(::RecordingStudioTrashable)
    Object.const_set(:RecordingStudioTrashable, Module.new) unless already_trashed
    previous = RecordingStudioAttachable.configuration.authorize_with
    RecordingStudioAttachable.configuration.authorize_with = press_kit_authorizer
    yield
  ensure
    RecordingStudioAttachable.configuration.authorize_with = previous if defined?(previous)
    Object.send(:remove_const, :RecordingStudioTrashable) unless already_trashed
  end

  def press_kit_authorizer
    lambda do |action:, actor:, recording:, role:|
      next false unless %i[view download].include?(action.to_sym)

      kit = press_kit_recording(recording)
      next false if kit.blank? || kit.trashed_at.present?
      next false unless page_child?(kit, "Page")
      next false if page_child?(kit, "RecordingStudioEmbargo::Embargo")

      RecordingStudioAccessible.authorized_action?(actor: actor, action: KIT_AUDIENCE, recording: kit)
    end
  end

  def press_kit_recording(recording)
    current = recording
    6.times do
      return if current.blank?
      return current if current.recordable.is_a?(Page) && current.recordable.title == "Level 1"

      current = current.parent_recording
    end
  end

  def page_child?(recording, recordable_type)
    RecordingStudio::Recording.unscoped.where(
      parent_recording_id: recording.id,
      recordable_type: recordable_type
    ).exists?
  end

  def register_kit_audience!
    return if RecordingStudioAccessible.configuration.action_audiences.configured?(KIT_AUDIENCE)

    RecordingStudioAccessible.configuration.action_audiences[KIT_AUDIENCE] = {
      allowed: %i[public signed_in granted],
      default: :public,
      granted_roles: %i[view download edit admin],
      granted_override: false,
      manage_role: :edit
    }
  end

  KIT_AUDIENCE = :"attachable.preview_host_shape"

  def nest_pages(depth)
    pages = Array.new(depth) do |index|
      @root.record(Page, actor: @owner) { |page| page.title = "Level #{index}" }
    end
    cursor = @root
    pages.each do |page_recording|
      page_recording.update_columns(parent_recording_id: cursor.id)
      cursor = page_recording
    end
    cursor
  end

  def preview_path(recording)
    recording_studio_attachable.attachment_preview_file_path(recording, variant_name: "square_large")
  end

  def assert_private_day_cache
    header = response.headers["Cache-Control"].to_s
    assert_includes header, "private"
    if response.redirect? || response.status == 304
      assert_redirect_max_age(header)
    else
      assert_includes header, "max-age=86400"
    end
    refute_match(/\bpublic\b/, header)
    refute_includes header, "immutable"
  end

  def assert_public_day_cache
    header = response.headers["Cache-Control"].to_s
    assert_includes header, "public"
    assert_redirect_max_age(header)
    refute_match(/\bprivate\b/, header)
    refute_includes header, "immutable"
  end

  def assert_redirect_max_age(header)
    max_age = header[/max-age=(\d+)/, 1].to_i
    expected = RecordingStudioAttachable::PreviewCache.redirect_max_age
    remaining = (Time.now.utc.beginning_of_day + 48.hours - Time.now).to_i

    assert_in_delta expected, max_age, 2
    assert_operator max_age, :<=, remaining + 2
    assert_operator max_age, :>=, [86_400, remaining].min
  end

  def refute_day_cache
    header = response.headers["Cache-Control"].to_s
    max_age = header[/max-age=(\d+)/, 1]
    assert max_age.nil? || max_age.to_i < 86_400
    refute_match(/\bpublic\b/, header)
  end

  def other_png
    Vips::Image.new_from_buffer(PNG, "").invert.write_to_buffer(".png")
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

  def assert_redirected_to_stored_variant(recording)
    assert_response :redirect
    assert_no_match(%r{/preview/}, response.location.to_s)
    blob = variant_file(recording)
    assert blob.service.exist?(blob.key)

    follow_redirect!
    assert_response :success
    assert_equal blob.download, response.body
  end

  def attach_png(filename)
    attach_bytes(filename, PNG, "image/png")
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

  def variant_file(recording)
    recording.recordable.reload.preview_target_named(:square_large).image&.blob
  end

  def variant_count(recording)
    blob = recording.recordable.reload.file.blob
    digest = recording.recordable.preview_target_named(:square_large).variation.digest
    blob.variant_records.where(variation_digest: digest).count
  end

  def assert_square(bytes)
    image = decoded_image(bytes)
    width, height = RecordingStudioAttachable.configuration.image_variant(:square_large).fetch(:resize_to_fill)
    assert_equal width, image.width
    assert_equal height, image.height
  end

  def assert_not_square(bytes)
    image = decoded_image(bytes)
    width, height = RecordingStudioAttachable.configuration.image_variant(:square_large).fetch(:resize_to_fill)
    assert_not_equal [ width, height ], [ image.width, image.height ]
  rescue Vips::Error
    nil
  end

  def decoded_image(bytes)
    Vips::Image.new_from_buffer(bytes, "")
  end

  def signed_session
    session = ActionDispatch::Integration::Session.new(Rails.application)
    session.post("/users/sign_in", params: {
      user: { email: @owner.email, password: "Password123!" }
    })
    session
  end

  def discard_committed_tree!
    return if @root.blank?

    root_id = @root.id
    connection = ActiveRecord::Base.connection
    connection.execute("DELETE FROM recording_studio_events WHERE root_recording_id = #{connection.quote(root_id)}")
    connection.execute("DELETE FROM recording_studio_device_sessions WHERE root_recording_id = #{connection.quote(root_id)}")
    if @owner&.id
      connection.execute(
        "DELETE FROM recording_studio_device_sessions WHERE actor_id = #{connection.quote(@owner.id)}"
      )
    end

    pairs = RecordingStudio::Recording.unscoped.where(root_recording_id: root_id).or(
      RecordingStudio::Recording.unscoped.where(id: root_id)
    ).pluck(:recordable_type, :recordable_id)
    RecordingStudio::Recording.unscoped.where(root_recording_id: root_id).where.not(id: root_id).delete_all
    RecordingStudio::Recording.unscoped.where(id: root_id).delete_all
    pairs.each do |type, recordable_id|
      next if type.blank? || recordable_id.blank? || type == "Workspace"

      type.safe_constantize&.where(id: recordable_id)&.delete_all
    end
    Workspace.where(id: @workspace.id).delete_all if @workspace&.id
    User.where(id: @owner.id).delete_all if @owner&.id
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
