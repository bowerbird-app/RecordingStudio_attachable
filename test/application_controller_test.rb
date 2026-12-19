# frozen_string_literal: true

require "test_helper"
require_relative "../app/controllers/recording_studio_attachable/application_controller"

class ApplicationControllerTest < Minitest::Test
  class LayoutProbeController < RecordingStudioAttachable::ApplicationController; end
  FakeRecording = Struct.new(:id, :recordable_type, :parent_recording, keyword_init: true)

  def setup
    @original_layout = RecordingStudioAttachable.configuration.layout
    @controller = LayoutProbeController.new
    @request = ActionDispatch::TestRequest.create
    @response = ActionDispatch::TestResponse.create
    @request.env["action_dispatch.request.flash_hash"] = ActionDispatch::Flash::FlashHash.new
    @controller.set_request!(@request)
    @controller.set_response!(@response)
    stub_recording_lookup!
  end

  def teardown
    RecordingStudioAttachable.configuration.layout = @original_layout
  end

  def test_current_attachable_actor_prefers_current_actor
    current = ensure_current_class
    current.define_singleton_method(:actor) { :current_actor }

    assert_equal :current_actor, @controller.send(:current_attachable_actor)
  end

  def test_current_attachable_actor_falls_back_to_current_user
    current = Object.send(:remove_const, :Current) if defined?(Current)
    @controller.extend(Module.new do
      private

      def current_user
        :user
      end
    end)

    assert_equal :user, @controller.send(:current_attachable_actor)
  ensure
    Object.const_set(:Current, current) if current
  end

  def test_current_attachable_impersonator_returns_nil_when_current_does_not_define_it
    original_current = Object.send(:remove_const, :Current) if defined?(Current)
    Object.const_set(:Current, Class.new)

    assert_nil @controller.send(:current_attachable_impersonator)
  ensure
    Object.send(:remove_const, :Current) if defined?(Current)
    Object.const_set(:Current, original_current) if original_current
  end

  def test_current_attachable_impersonator_prefers_current_impersonator
    current = ensure_current_class
    current.define_singleton_method(:impersonator) { :delegate }

    assert_equal :delegate, @controller.send(:current_attachable_impersonator)
  ensure
    current.singleton_class.send(:remove_method, :impersonator) if current.respond_to?(:impersonator)
  end

  def test_find_recording_delegates_to_recording_lookup
    record = FakeRecording.new(id: "rec-1", recordable_type: "Workspace")

    RecordingStudio::Recording.define_singleton_method(:find) { |_id| record }

    RecordingStudio::Recording.stub(:find, record) do
      assert_equal record, @controller.send(:find_recording, "rec-1")
    end
  end

  def test_find_attachment_recording_returns_attachment_recordings
    record = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")

    RecordingStudio::Recording.define_singleton_method(:find) { |_id| record }

    RecordingStudio::Recording.stub(:find, record) do
      assert_equal record, @controller.send(:find_attachment_recording, "att-1")
    end
  end

  def test_find_attachment_recording_raises_for_non_attachment_recordings
    record = FakeRecording.new(id: "rec-1", recordable_type: "Workspace")

    RecordingStudio::Recording.define_singleton_method(:find) { |_id| record }

    RecordingStudio::Recording.stub(:find, record) do
      assert_raises(ActiveRecord::RecordNotFound) do
        @controller.send(:find_attachment_recording, "rec-1")
      end
    end
  end

  def test_authorize_attachment_action_passes_current_actor_to_authorization
    recording = FakeRecording.new(id: "rec-1", recordable_type: "Workspace")
    captured_kwargs = nil

    @controller.stub(:current_attachable_actor, :actor) do
      RecordingStudioAttachable::Authorization.stub(:authorize!, lambda { |**kwargs|
        captured_kwargs = kwargs
      }) do
        @controller.send(:authorize_attachment_action!, :view, recording, capability_options: { max_file_count: 2 })
      end
    end

    assert_equal :view, captured_kwargs[:action]
    assert_equal :actor, captured_kwargs[:actor]
    assert_equal recording, captured_kwargs[:recording]
    assert_equal({ max_file_count: 2 }, captured_kwargs[:capability_options])
  end

  def test_authorize_attachment_owner_action_uses_owner_recording_and_capability_options
    owner = FakeRecording.new(id: "owner-1", recordable_type: "Workspace")
    attachment = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
    captured = nil

    @controller.stub(:attachable_owner_recording, owner) do
      @controller.stub(:capability_options_for, { allowed_content_types: ["image/*"] }) do
        @controller.stub(:authorize_attachment_action!, lambda { |action, recording, capability_options:|
          captured = [action, recording, capability_options]
        }) do
          @controller.send(:authorize_attachment_owner_action!, :remove, attachment)
        end
      end
    end

    assert_equal [:remove, owner, { allowed_content_types: ["image/*"] }], captured
  end

  def test_capability_options_for_returns_empty_hash_without_owner_type
    recording = FakeRecording.new(id: "rec-1", recordable_type: nil)

    RecordingStudioAttachable::Authorization.stub(:owner_type_for, nil) do
      assert_equal({}, @controller.send(:capability_options_for, recording))
    end
  end

  def test_capability_options_for_delegates_to_recording_studio
    recording = FakeRecording.new(id: "rec-1", recordable_type: "Workspace")
    singleton = RecordingStudio.singleton_class
    had_method = singleton.method_defined?(:capability_options)
    original = RecordingStudio.method(:capability_options) if had_method
    singleton.send(:remove_method, :capability_options) if had_method
    RecordingStudio.define_singleton_method(:capability_options) { |_name, _for_type: nil, **| { max_file_size: 10.megabytes } }

    RecordingStudioAttachable::Authorization.stub(:owner_type_for, "Workspace") do
      RecordingStudio.stub(:capability_options, { max_file_size: 10.megabytes }) do
        assert_equal({ max_file_size: 10.megabytes }, @controller.send(:capability_options_for, recording))
      end
    end
  ensure
    singleton = RecordingStudio.singleton_class
    singleton.send(:remove_method, :capability_options) if singleton.method_defined?(:capability_options)
    RecordingStudio.define_singleton_method(:capability_options) { |*args, **kwargs| original.call(*args, **kwargs) } if had_method
  end

  def test_configured_attachable_option_falls_back_to_global_configuration
    recording = FakeRecording.new(id: "rec-1", recordable_type: "Workspace")

    @controller.stub(:capability_options_for, {}) do
      assert_nil @controller.send(:configured_attachable_option, recording, :layout)
    end
  end

  def test_authorized_attachment_file_path_uses_engine_route
    recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
    @controller.define_singleton_method(:attachment_file_path) { |value| "/attachments/#{value.id}/file" }

    assert_equal "/attachments/att-1/file", @controller.send(:authorized_attachment_file_path, recording)
  end

  def test_authorized_attachment_preview_path_uses_engine_preview_route
    attachment = Object.new
    attachment.define_singleton_method(:preview_target_named) { |_variant_name| :preview }
    recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
    recording.define_singleton_method(:recordable) { attachment }
    @controller.define_singleton_method(:attachment_preview_file_path) do |value, variant_name:|
      "/attachments/#{value.id}/preview/#{variant_name}"
    end

    assert_equal "/attachments/att-1/preview/large", @controller.send(:authorized_attachment_preview_path, recording, :large)
  end

  def test_inline_variant_urls_skip_the_original_when_variants_are_blocked
    attachment = Object.new
    attachment.define_singleton_method(:preview_target_named) { |_variant_name| nil }
    attachment.define_singleton_method(:variants_allowed?) { false }
    recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
    recording.define_singleton_method(:recordable) { attachment }
    @controller.define_singleton_method(:attachment_file_path) { |value| "/attachments/#{value.id}/file" }

    urls = @controller.send(:authorized_attachment_inline_variant_urls, recording)

    assert_nil urls[:small]
    assert_nil urls[:medium]
    assert_nil urls[:large]
    assert_nil @controller.send(:authorized_attachment_preview_or_file_path, recording, :square_small)
  end

  def test_inline_variant_urls_keep_the_original_when_a_preview_is_unavailable
    attachment = Object.new
    attachment.define_singleton_method(:preview_target_named) { |_variant_name| nil }
    attachment.define_singleton_method(:variants_allowed?) { true }
    recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
    recording.define_singleton_method(:recordable) { attachment }
    @controller.define_singleton_method(:attachment_file_path) { |value| "/attachments/#{value.id}/file" }

    assert_equal "/attachments/att-1/file", @controller.send(:authorized_attachment_inline_variant_urls, recording)[:large]
  end

  def test_prepare_stored_variant_urls_forwards_scope
    captured = nil
    scope = FakeRecording.new(id: "scope-1", recordable_type: "Workspace")

    RecordingStudioAttachable::PreviewPaths.stub(:prepare, lambda { |*args, **kwargs|
      captured = [args, kwargs]
    }) do
      @controller.send(:prepare_stored_variant_urls, [], :med, scope: scope)
    end

    assert_equal [[], :med, @controller], captured.first
    assert_equal scope, captured.last[:scope]
  end

  def test_attachment_page_nav_anchor_url_ignores_referer_without_redirect_params
    @request.env["HTTP_REFERER"] = "http://test.host/recordings/rec-1/attachments/upload"

    assert_equal "/fallback", @controller.send(:attachment_page_nav_anchor_url, fallback: "/fallback")
  end

  def test_attachment_page_nav_anchor_url_uses_safe_referer_when_redirect_mode_is_referer
    @request.env["HTTP_REFERER"] = "http://test.host/pages/page-1#hero-image"
    @controller.params = ActionController::Parameters.new(redirect_mode: "referer")

    assert_equal "/pages/page-1#hero-image", @controller.send(:attachment_page_nav_anchor_url, fallback: "/fallback")
  end

  private

  def ensure_current_class
    return Current if defined?(Current)

    Object.const_set(:Current, Class.new)
  end

  def stub_recording_lookup!
    studio = defined?(RecordingStudio) ? RecordingStudio : Object.const_set(:RecordingStudio, Module.new)
    return if defined?(RecordingStudio::Recording)

    studio.const_set(:Recording, Class.new)
  end
end
