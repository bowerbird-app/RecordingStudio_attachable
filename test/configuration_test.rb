# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < Minitest::Test
  class ViewContextWithRoutes
    attr_reader :main_app

    def initialize(main_app)
      @main_app = main_app
    end

    def method_missing(name, *args, **kwargs, &)
      return main_app.public_send(name, *args, **kwargs, &) if main_app.respond_to?(name)

      super
    end

    def respond_to_missing?(name, include_private = false)
      main_app.respond_to?(name, include_private) || super
    end
  end

  def setup
    @configuration = RecordingStudioAttachable::Configuration.new
  end

  def test_defaults_match_attachable_expectations
    assert_equal ["image/*", "application/pdf"], @configuration.allowed_content_types
    assert_equal 20, @configuration.max_file_count
    assert_equal 20, @configuration.pending_upload_limit
    assert_equal 2.megabytes, @configuration.inline_upload_max_bytes
    assert_equal 24.hours, @configuration.unattached_blob_ttl
    assert_equal 5.minutes, @configuration.direct_upload_expires_in
    assert_equal false, @configuration.purge_unattached_blobs
    assert_equal true, @configuration.warn_on_active_storage_routes
    assert_equal [], @configuration.import_allowed_hosts
    assert_nil @configuration.public_url_host
    assert_equal({}, @configuration.mcp_next_steps)
    assert_nil @configuration.storage_limit
    assert_not @configuration.image_processing_enabled
    assert_equal 2560, @configuration.image_processing_max_width
    assert_equal 2560, @configuration.image_processing_max_height
    assert_equal 0.82, @configuration.image_processing_quality
    assert_equal 40_000_000, @configuration.max_image_pixels
    assert_equal 12_000, @configuration.max_image_longest_side
    assert_equal(
      {
        square_small: { resize_to_fill: [128, 128], format: :webp },
        square_med: { resize_to_fill: [400, 400], format: :webp },
        square_large: { resize_to_fill: [800, 800], format: :webp },
        small: { resize_to_limit: [480, 480], format: :webp },
        med: { resize_to_limit: [960, 960], format: :webp },
        large: { resize_to_limit: [1600, 1600], format: :webp },
        xlarge: { resize_to_limit: [2400, 2400], format: :webp }
      },
      @configuration.image_variants
    )
    assert_equal :rails, @configuration.url_mode
    assert_nil @configuration.direct_url_host
    assert_equal %i[small med large], @configuration.preprocessed_variants
    assert_not @configuration.preprocessed_variants_explicit?
    assert_equal :direct, @configuration.default_listing_scope
    assert_equal :all, @configuration.default_kind_filter
    assert_nil @configuration.layout
    assert_empty @configuration.upload_providers
    assert_equal :view, @configuration.auth_role_for(:view)
    assert_equal :edit, @configuration.auth_role_for(:upload)
    assert_nil @configuration.before_save
    assert_nil @configuration.around_attach
    assert_nil @configuration.attachment_place_labels
    assert_equal [], @configuration.attachment_place_labels_for(Object.new)
  end

  def test_warn_on_active_storage_routes_accepts_false_without_changing_other_defaults
    assert_equal true, @configuration.warn_on_active_storage_routes

    @configuration.warn_on_active_storage_routes = false
    assert_equal false, @configuration.warn_on_active_storage_routes

    @configuration.merge!(warn_on_active_storage_routes: "false")
    assert_equal false, @configuration.warn_on_active_storage_routes

    @configuration.warn_on_active_storage_routes = "true"
    assert_equal true, @configuration.warn_on_active_storage_routes
    assert_equal true, @configuration.to_h.fetch(:warn_on_active_storage_routes)
  end

  def test_attachment_place_labels_use_the_host_proc
    @configuration.attachment_place_labels = ->(_recording) { ["Kiln shots", " ", nil] }

    assert_equal ["Kiln shots"], @configuration.attachment_place_labels_for(Object.new)
  end

  def test_url_mode_accepts_rails_and_direct
    @configuration.url_mode = "direct"
    assert_equal :direct, @configuration.url_mode

    @configuration.url_mode = :rails
    assert_equal :rails, @configuration.url_mode
  end

  def test_url_mode_rejects_unknown_values
    error = assert_raises(ArgumentError) { @configuration.url_mode = :cdn }

    assert_match(/url_mode must be :rails or :direct/, error.message)
  end

  def test_preprocessed_variants_keeps_known_variant_names_only
    @configuration.preprocessed_variants = %i[small mystery med xlarge]

    assert_equal %i[small med xlarge], @configuration.preprocessed_variants
    assert @configuration.preprocessed_variants_explicit?
  end

  def test_default_preprocessed_variants_include_host_added_custom_names
    @configuration.image_variants = {
      poster: { resize_to_limit: [1280, 720] },
      large: { resize_to_limit: [1800, 1800] }
    }

    assert_equal %i[small med large poster], @configuration.preprocessed_variants
    assert_includes @configuration.host_added_image_variant_names, :poster
    assert_not_includes @configuration.preprocessed_variants, :square_med
    assert_not_includes @configuration.preprocessed_variants, :xlarge
  end

  def test_default_preprocessed_variants_resolve_custom_names_added_later
    assert_equal %i[small med large], @configuration.preprocessed_variants

    @configuration.image_variants = { poster: { resize_to_limit: [1280, 720] } }

    assert_equal %i[small med large poster], @configuration.preprocessed_variants
  end

  def test_explicit_preprocessed_variants_override_wins_over_host_added_defaults
    @configuration.image_variants = { poster: { resize_to_limit: [1280, 720] } }
    @configuration.preprocessed_variants = %i[small poster]

    assert_equal %i[small poster], @configuration.preprocessed_variants
    assert_not_includes @configuration.preprocessed_variants, :med
    assert_not_includes @configuration.preprocessed_variants, :large
  end

  def test_resolve_url_mode_uses_config_default_or_override
    @configuration.url_mode = :rails

    assert_equal :rails, @configuration.resolve_url_mode
    assert_equal :direct, @configuration.resolve_url_mode(:direct)
  end

  def test_register_upload_provider_stores_provider_by_key
    provider = @configuration.register_upload_provider(
      :my_cloud,
      label: "My Cloud",
      url: "/imports/my_cloud",
      icon: "cloud"
    )

    assert_equal provider, @configuration.upload_provider(:my_cloud)
    assert_equal [:my_cloud], @configuration.upload_providers.map(&:key)
  end

  def test_register_upload_provider_replaces_existing_provider_with_same_key
    @configuration.register_upload_provider(:my_cloud, label: "Old", url: "/imports/old")

    provider = @configuration.register_upload_provider(:my_cloud, label: "New", url: "/imports/new")

    assert_equal [provider], @configuration.upload_providers
    assert_equal "New", @configuration.upload_provider(:my_cloud).label
  end

  def test_register_upload_provider_accepts_existing_provider_instances
    provider = RecordingStudioAttachable::UploadProvider.new(key: :my_cloud, label: "My Cloud", url: "/imports/my_cloud")

    returned = @configuration.register_upload_provider(provider)

    assert_same provider, returned
    assert_same provider, @configuration.upload_provider(:my_cloud)
  end

  def test_upload_providers_assignment_normalizes_hashes
    @configuration.upload_providers = [{ key: :my_cloud, label: "My Cloud", url: "/imports/my_cloud" }]

    provider = @configuration.upload_provider(:my_cloud)
    assert_instance_of RecordingStudioAttachable::UploadProvider, provider
    assert_equal "My Cloud", provider.label
  end

  def test_upload_provider_callables_can_use_route_helpers_without_full_view_context
    provider = @configuration.register_upload_provider(
      :my_cloud,
      label: "My Cloud",
      url: ->(route_helpers:, recording:) { route_helpers.recording_imports_path(recording_id: recording.id) }
    )
    route_helpers = Object.new
    route_helpers.define_singleton_method(:recording_imports_path) { |recording_id:| "/imports/#{recording_id}" }
    view_context = ViewContextWithRoutes.new(route_helpers)
    recording = Struct.new(:id).new("rec-1")

    assert_equal "/imports/rec-1", provider.button_options(view_context: view_context, recording: recording)[:href]
  end

  def test_upload_provider_callables_can_use_mounted_engine_routes_via_route_helpers
    provider = @configuration.register_upload_provider(
      :mounted_provider,
      label: "Mounted provider",
      url: ->(route_helpers:, recording:) { route_helpers.mounted_provider.recording_imports_path(recording) }
    )
    mounted_proxy = Object.new
    mounted_proxy.define_singleton_method(:recording_imports_path) { |record| "/mounted_provider/recordings/#{record.id}/imports" }
    route_helpers = Object.new
    route_helpers.define_singleton_method(:mounted_provider) { mounted_proxy }
    view_context = ViewContextWithRoutes.new(route_helpers)
    recording = Struct.new(:id).new("rec-1")

    assert_equal "/mounted_provider/recordings/rec-1/imports",
                 provider.button_options(view_context: view_context, recording: recording)[:href]
  end

  def test_merge_normalizes_auth_roles
    @configuration[:auth_roles] = { view: :viewer, upload: :editor }

    assert_equal :view, @configuration.auth_role_for(:view)
    assert_equal :edit, @configuration.auth_role_for(:upload)
  end

  def test_merge_updates_known_attributes_and_ignores_unknown_ones
    @configuration.merge!(
      max_file_size: 5.megabytes,
      max_file_count: 8,
      image_processing_enabled: true,
      image_processing_max_width: 1600,
      image_processing_max_height: 1200,
      image_processing_quality: 0.75,
      image_variants: {
        large: { resize_to_limit: [1800, 1800] },
        square_small: { resize_to_fill: [96, 96], format: :png },
        poster: { resize_to_limit: [1280, 720] }
      },
      default_listing_scope: :subtree,
      unknown_setting: true
    )

    assert_equal 5.megabytes, @configuration.max_file_size
    assert_equal 8, @configuration.max_file_count
    assert @configuration.image_processing_enabled
    assert_equal 1600, @configuration.image_processing_max_width
    assert_equal 1200, @configuration.image_processing_max_height
    assert_equal 0.75, @configuration.image_processing_quality
    assert_equal({ resize_to_limit: [1800, 1800], format: :webp }, @configuration.image_variant(:large))
    assert_equal({ resize_to_fill: [96, 96], format: :png }, @configuration.image_variant(:square_small))
    assert_equal({ resize_to_limit: [1280, 720] }, @configuration.image_variant(:poster))
    assert_equal %i[small med large poster], @configuration.preprocessed_variants
    assert_equal :subtree, @configuration.default_listing_scope
  end

  def test_merge_ignores_non_enumerable_inputs
    snapshot = @configuration.to_h

    @configuration.merge!(nil)

    assert_equal snapshot, @configuration.to_h
  end

  def test_allowed_content_type_supports_wildcards
    assert @configuration.allowed_content_type?("image/png")
    assert_not @configuration.allowed_content_type?("text/plain")
    assert_not @configuration.allowed_content_type?("image/svg+xml")
    assert @configuration.allowed_content_type?("image/svg+xml", allowed_content_types: ["image/svg+xml"])
  end

  def test_allowed_content_type_accepts_blank_overrides
    assert @configuration.allowed_content_type?("text/plain", allowed_content_types: [])
  end

  def test_attachment_kind_for_uses_classifier
    assert_equal "image", @configuration.attachment_kind_for("image/jpeg")
    assert_equal "file", @configuration.attachment_kind_for("application/pdf")
  end

  def test_attachment_kind_for_accepts_custom_classifier
    classifier = ->(_content_type) { :IMAGE }

    assert_equal "image", @configuration.attachment_kind_for("text/plain", classifier: classifier)
  end

  def test_attachment_kind_enabled_normalizes_values
    assert @configuration.attachment_kind_enabled?("IMAGE", enabled_attachment_kinds: ["image"])
    assert_not @configuration.attachment_kind_enabled?("audio", enabled_attachment_kinds: ["image"])
  end

  def test_attachment_kind_enabled_falls_back_to_global_configuration_when_override_is_nil
    @configuration.enabled_attachment_kinds = %i[file]

    assert @configuration.attachment_kind_enabled?("file", enabled_attachment_kinds: nil)
    assert_not @configuration.attachment_kind_enabled?("image", enabled_attachment_kinds: nil)
  end

  def test_upload_provider_returns_nil_for_missing_keys
    assert_nil @configuration.upload_provider(:missing)
  end

  def test_normalize_role_maps_aliases_and_custom_roles
    assert_equal :view, @configuration.normalize_role("Viewing")
    assert_equal :edit, @configuration.normalize_role(:editor)
    assert_equal :admin, @configuration.normalize_role(:admin)
  end

  def test_normalize_auth_roles_symbolizes_actions_and_roles
    roles = @configuration.normalize_auth_roles("view" => "viewer", upload: "Editor")

    assert_equal({ view: :view, upload: :edit }, roles)
  end

  def test_storage_limit_blank_values_are_stored_as_nil
    @configuration.storage_limit = :storage_bytes
    assert_equal :storage_bytes, @configuration.storage_limit

    @configuration.storage_limit = "  "
    assert_nil @configuration.storage_limit

    @configuration.merge!(storage_limit: "")
    assert_nil @configuration.storage_limit

    @configuration.merge!(storage_limit: "archive_bytes")
    assert_equal "archive_bytes", @configuration[:storage_limit]
    assert_equal "archive_bytes", @configuration.to_h[:storage_limit]
  end

  def test_before_save_accepts_a_callable_and_rejects_other_values
    assert_nil @configuration.before_save

    hook = ->(**) {}
    @configuration.before_save = hook
    assert_same hook, @configuration.before_save

    @configuration.before_save = nil
    assert_nil @configuration.before_save

    error = assert_raises(ArgumentError) { @configuration.before_save = Object.new }
    assert_includes error.message, "before_save"
  end

  def test_around_attach_accepts_a_callable_and_rejects_other_values
    assert_nil @configuration.around_attach

    hook = ->(**) {}
    @configuration.around_attach = hook
    assert_same hook, @configuration.around_attach

    @configuration.around_attach = nil
    assert_nil @configuration.around_attach

    error = assert_raises(ArgumentError) { @configuration.around_attach = Object.new }
    assert_includes error.message, "around_attach"
  end

  def test_to_h_reflects_current_values
    @configuration.layout = "application"
    @configuration.enabled_attachment_kinds = %i[file]

    assert_equal(
      {
        allowed_content_types: ["image/*", "application/pdf"],
        max_file_size: 25.megabytes,
        max_file_count: 20,
        pending_upload_limit: 20,
        inline_upload_max_bytes: 2.megabytes,
        unattached_blob_ttl: 24.hours,
        direct_upload_expires_in: 5.minutes,
        purge_unattached_blobs: false,
        warn_on_active_storage_routes: true,
        import_allowed_hosts: [],
        public_url_host: nil,
        mcp_next_steps: {},
        storage_limit: nil,
        image_processing_enabled: false,
        image_processing_max_width: 2560,
        image_processing_max_height: 2560,
        image_processing_quality: 0.82,
        max_image_pixels: 40_000_000,
        max_image_longest_side: 12_000,
        image_variants: {
          square_small: { resize_to_fill: [128, 128], format: :webp },
          square_med: { resize_to_fill: [400, 400], format: :webp },
          square_large: { resize_to_fill: [800, 800], format: :webp },
          small: { resize_to_limit: [480, 480], format: :webp },
          med: { resize_to_limit: [960, 960], format: :webp },
          large: { resize_to_limit: [1600, 1600], format: :webp },
          xlarge: { resize_to_limit: [2400, 2400], format: :webp }
        },
        url_mode: :rails,
        direct_url_host: nil,
        preprocessed_variants: %i[small med large],
        enabled_attachment_kinds: %i[file],
        default_listing_scope: :direct,
        default_kind_filter: :all,
        layout: "application",
        upload_presentation: :page,
        auth_roles: @configuration.auth_roles
      },
      @configuration.to_h
    )
  end

  def test_inline_upload_max_bytes_must_be_a_positive_integer
    @configuration.inline_upload_max_bytes = 1024
    assert_equal 1024, @configuration.inline_upload_max_bytes

    error = assert_raises(ArgumentError) { @configuration.inline_upload_max_bytes = 0 }
    assert_includes error.message, "greater than zero"
    error = assert_raises(ArgumentError) { @configuration.inline_upload_max_bytes = "nope" }
    assert_includes error.message, "positive integer"
  end

  def test_import_allowed_hosts_none_turns_imports_off
    @configuration.import_allowed_hosts = :none

    assert_equal :none, @configuration.import_allowed_hosts

    @configuration.import_allowed_hosts = []

    assert_equal [], @configuration.import_allowed_hosts
  end

  def test_public_url_host_and_mcp_next_step
    @configuration.public_url_host = " https://files.example.test "
    @configuration.mcp_next_step("ImageSection", " then call image_section_add ")

    assert_equal "https://files.example.test", @configuration.public_url_host
    assert_equal "then call image_section_add", @configuration.mcp_next_step_for("ImageSection")
    assert_nil @configuration.mcp_next_step_for("Other")
  end
end
