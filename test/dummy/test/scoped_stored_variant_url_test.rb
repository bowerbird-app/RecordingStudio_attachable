# frozen_string_literal: true

require "test_helper"
require "base64"
require "stringio"

class ScopedStoredVariantUrlTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  setup do
    skip "libvips is not available" unless vips_available?

    password = "Password123!"
    @owner = User.create!(
      email: "scoped-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Scoped"
    )
    @viewer = User.create!(
      email: "scoped-viewer-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Viewer"
    )
    @outsider = User.create!(
      email: "scoped-outsider-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Outsider"
    )
    sign_in @owner
    Current.actor = @owner
    @workspace = Workspace.create!(name: "Scoped #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @owner)
    bootstrap!(@root, @owner)
    grant!(@root, @viewer, :view)
    @page_a = record_page(@root, "Cover")
    @page_b = record_page(@root, "Quotes")
    @image_a = processed_image("cover.png", @page_a)
    @image_b = processed_image("quote.png", @page_b)
    RecordingStudioAttachable::StoredVariantUrlCache.reset
  end

  teardown do
    Current.actor = nil
    RecordingStudioAttachable::StoredVariantUrlCache.reset
    remove_hooks
    RecordingStudioAttachable.configuration.authorize_with = @previous_adapter if defined?(@previous_adapter)
  end

  test "an allowed scope authorizes once and fills stored urls for each child owner" do
    calls = count_accessible_calls do
      prepare([@image_a, @image_b], scope: @root)
    end

    assert_equal 1, calls
    assert_equal signed_url(@image_a), stored_url(@image_a)
    assert_equal signed_url(@image_b), stored_url(@image_b)

    follow_up = count_accessible_calls do
      assert_equal signed_url(@image_a), stored_url(@image_a)
      assert_equal signed_url(@image_b), stored_url(@image_b)
    end
    assert_equal 0, follow_up
  end

  test "the helper passes scope through and later stored url reads hit the cache" do
    helper = helper_for(@owner)
    ActiveStorage::Current.url_options = storage_url_options
    calls = count_accessible_calls do
      helper.prepare_stored_variant_urls([@image_a, @image_b], :med, scope: @root)
    end

    assert_equal 1, calls
    ActiveStorage::Current.url_options = storage_url_options
    follow_up = count_accessible_calls do
      assert helper.stored_attachment_variant_url(@image_a, :med).present?
      assert helper.stored_attachment_variant_url(@image_b, :med).present?
    end
    assert_equal 0, follow_up
  end

  test "a denied actor gets nil for every child after one scope check" do
    calls = count_accessible_calls do
      prepare([@image_a, @image_b], actor: @outsider, scope: @root)
    end

    assert_equal 1, calls
    assert_nil stored_url(@image_a, actor: @outsider)
    assert_nil stored_url(@image_b, actor: @outsider)
  end

  test "an unavailable scope returns nil for every child after one check" do
    with_hook(Workspace, ->(**) { false }) do
      calls = count_accessible_calls do
        prepare([@image_a, @image_b], scope: @root)
      end

      assert_equal 1, calls
      assert_nil stored_url(@image_a)
      assert_nil stored_url(@image_b)
    end
  end

  test "an attachment outside the scope is denied" do
    other_workspace = Workspace.create!(name: "Other #{SecureRandom.hex(4)}")
    other_root = RecordingStudio.create_root_recording!(other_workspace, actor: @owner)
    bootstrap!(other_root, @owner)
    other_page = record_page(other_root, "Elsewhere")
    outsider_image = processed_image("other.png", other_page, other_root)
    RecordingStudioAttachable::StoredVariantUrlCache.reset

    prepare([@image_a, outsider_image], scope: @root)

    assert stored_url(@image_a).present?
    assert_nil stored_url(outsider_image)
  end

  test "a trashed child attachment is denied for a viewer and kept for an admin" do
    @image_a.update!(trashed_at: Time.current)
    RecordingStudioAttachable::StoredVariantUrlCache.reset

    prepare([@image_a, @image_b], actor: @viewer, scope: @root)
    assert_nil stored_url(@image_a, actor: @viewer)
    assert stored_url(@image_b, actor: @viewer).present?

    RecordingStudioAttachable::StoredVariantUrlCache.reset
    prepare([@image_a], actor: @owner, scope: @root)
    assert stored_url(@image_a, actor: @owner).present?
  end

  test "a trashed intermediate section is denied for a viewer" do
    thread = @root.record(ChatThread, actor: @owner) { |record| record.title = "Images" }
    nested_page = record_page(@root, "Gallery")
    nest_under(nested_page, thread)
    nested_image = processed_image("gallery.png", nested_page)
    thread.update!(trashed_at: Time.current)
    RecordingStudioAttachable::StoredVariantUrlCache.reset

    prepare([nested_image, @image_b], actor: @viewer, scope: @root)

    assert_nil stored_url(nested_image, actor: @viewer)
    assert stored_url(@image_b, actor: @viewer).present?
  end

  test "a child owner whose availability hook returns false is denied" do
    with_hook(Page, ->(recording:, **) { recording != @page_a }) do
      prepare([@image_a, @image_b], scope: @root)

      assert_nil stored_url(@image_a)
      assert stored_url(@image_b).present?
    end
  end

  test "a child owner without attachable enabled is denied" do
    with_capability_enabled(->(capability, for_type:) {
      next false if capability.to_sym == :attachable && for_type.to_s == "Page"

      @original_capability.call(capability, for_type: for_type)
    }) do
      prepare([@image_a, @image_b], scope: @root)

      assert_nil stored_url(@image_a)
      assert_nil stored_url(@image_b)
    end
  end

  test "a scope without attachable still signs urls for attachable children" do
    thread = @root.record(ChatThread, actor: @owner) { |record| record.title = "Kit" }
    nested_page = record_page(@root, "Press")
    nest_under(nested_page, thread)
    nested_image = processed_image("press.png", nested_page)
    RecordingStudioAttachable::StoredVariantUrlCache.reset

    with_capability_enabled(->(capability, for_type:) {
      next false if capability.to_sym == :attachable && for_type.to_s == "ChatThread"

      @original_capability.call(capability, for_type: for_type)
    }) do
      calls = count_accessible_calls do
        prepare([nested_image], scope: thread)
      end

      assert_equal 1, calls
      assert_equal signed_url(nested_image), stored_url(nested_image)
    end
  end

  test "scope nil keeps the per owner authorization path" do
    calls = count_accessible_calls do
      prepare([@image_a, @image_b])
    end

    assert_equal 2, calls
    assert_equal signed_url(@image_a), stored_url(@image_a)
    assert_equal signed_url(@image_b), stored_url(@image_b)

    RecordingStudioAttachable::StoredVariantUrlCache.reset
    prepare([@image_a], actor: @outsider)
    assert_nil stored_url(@image_a, actor: @outsider)
  end

  private

  def vips_available?
    require "vips"
    Vips::Image.new_from_buffer(PNG, "")
    true
  rescue LoadError, Vips::Error
    false
  end

  def prepare(recordings, actor: @owner, scope: nil)
    ActiveStorage::Current.url_options = storage_url_options
    RecordingStudioAttachable::PreviewPaths.prepare(recordings, :med, viewer_context(actor), scope: scope)
  end

  def stored_url(recording, actor: @owner)
    ActiveStorage::Current.url_options = storage_url_options
    RecordingStudioAttachable::PreviewPaths.stored_url(recording, :med, viewer_context(actor))
  end

  def signed_url(recording)
    ActiveStorage::Current.url_options = storage_url_options
    RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: true)
  end

  def storage_url_options
    { protocol: "http://", host: "www.example.com", port: 80 }
  end

  def viewer_context(actor)
    context = Object.new
    context.define_singleton_method(:current_attachable_actor) { actor }
    context.define_singleton_method(:capability_options_for) { |_recording| {} }
    context
  end

  def helper_for(actor)
    helper = Object.new
    helper.extend(RecordingStudioAttachable::ApplicationHelper)
    helper.define_singleton_method(:current_attachable_actor) { actor }
    helper.define_singleton_method(:capability_options_for) { |_recording| {} }
    helper
  end

  def count_accessible_calls
    calls = 0
    original = RecordingStudioAccessible::Authorization.method(:allowed?)
    RecordingStudioAccessible::Authorization.define_singleton_method(:allowed?) do |**kwargs|
      calls += 1
      original.call(**kwargs)
    end
    yield
    calls
  ensure
    RecordingStudioAccessible::Authorization.define_singleton_method(:allowed?, original) if original
  end

  def record_page(parent, title)
    parent.record(Page, actor: @owner) { |page| page.title = title }
  end

  def nest_under(recording, parent)
    recording.update_columns(parent_recording_id: parent.id)
    recording.reload
  end

  def processed_image(filename, parent, root = @root)
    recording = attach_png(filename, parent, root)
    recording.recordable.preview_target_named(:med).processed
    recording
  end

  def attach_png(filename, parent, root = @root)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(PNG),
      filename: filename,
      content_type: "image/png"
    )
    attachment = RecordingStudioAttachable::Attachment.build_from_blob(
      blob: blob,
      name: filename,
      root_recording: root
    )
    RecordingStudio.record!(
      action: "attachment_uploaded",
      recordable: attachment,
      root_recording: root,
      parent_recording: parent,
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

  def grant!(recording, actor, role)
    authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.grant_access(
      recording: recording,
      actor: actor,
      role: role,
      manager_actor: @owner
    )
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = authorizer
  end

  def with_hook(klass, callable)
    klass.define_method(:attachable_available_for?) do |actor:, action:, recording:|
      callable.call(actor: actor, action: action, recording: recording)
    end
    yield
  ensure
    klass.remove_method(:attachable_available_for?) if klass.method_defined?(:attachable_available_for?)
  end

  def remove_hooks
    [Workspace, Page].each do |klass|
      klass.remove_method(:attachable_available_for?) if klass.method_defined?(:attachable_available_for?)
    end
  end

  def with_capability_enabled(callable)
    configuration = RecordingStudio.configuration
    @original_capability = configuration.method(:capability_enabled?)
    configuration.define_singleton_method(:capability_enabled?) do |capability, **kwargs|
      for_type = kwargs[:for_type]
      callable.call(capability, for_type: for_type)
    end
    yield
  ensure
    configuration.define_singleton_method(:capability_enabled?, @original_capability) if @original_capability
    @original_capability = nil
  end
end
