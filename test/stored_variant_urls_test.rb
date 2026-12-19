# frozen_string_literal: true

require "test_helper"

class StoredVariantUrlsTest < Minitest::Test
  def test_returns_nil_unless_the_caller_authorizes
    recording = Object.new
    called = false
    loader = RecordingStudioAttachable::PreviewRecording::StoredVariant

    loader.stub(:attach_all!, ->(*) { called = true }) do
      urls = RecordingStudioAttachable.stored_variant_urls([recording], :med, authorized: false)

      assert_equal({ recording => nil }, urls)
      assert_nil RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: nil)
      assert_nil RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: false)
      refute called
    end
  end

  def test_readme_states_the_signature_nil_fallback_and_bearer_warning
    readme = File.read(File.expand_path("../README.md", __dir__))
    section = readme[readme.index("### Stored variant URLs")..]

    assert_includes section, "RecordingStudioAttachable.stored_variant_urls(recordings, variant_name, authorized:)"
    assert_includes section, "RecordingStudioAttachable.stored_variant_url(recording, variant_name, authorized:)"
    assert_includes section, "returns nil"
    assert_includes section, "bearer links"
    assert_includes section, "scope: press_kit_recording"
    assert_includes section, "share the parent's permission boundary"
  end

  def test_a_non_attachment_is_nil_even_when_the_caller_authorizes
    recording = Object.new

    assert_nil RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: true)
  end
end
