# frozen_string_literal: true

require "test_helper"
require "active_support/testing/time_helpers"

class PreviewCacheTest < Minitest::Test
  include ActiveSupport::Testing::TimeHelpers

  def setup
    @calls = []
  end

  def teardown
    travel_back
  end

  def test_s3_url_is_identical_across_a_utc_day_and_changes_the_next_day
    blob = signing_blob(s3_service)
    first = nil

    travel_to Time.utc(2026, 6, 15, 3, 0, 0) do
      first = RecordingStudioAttachable::PreviewCache.stable_url(blob, cache_control: "private, max-age=86400")
      travel 6.hours
      second = RecordingStudioAttachable::PreviewCache.stable_url(blob, cache_control: "private, max-age=86400")

      assert_equal first, second
      assert_equal 2, @calls.size
      @calls.each do |options|
        assert_equal :inline, options[:disposition]
        assert_equal RecordingStudioAttachable::PreviewCache::SIGNATURE_LIFETIME, options[:expires_in]
        assert_equal Time.utc(2026, 6, 15), options[:time]
        assert_equal "private, max-age=86400", options[:response_cache_control]
      end
    end

    travel_to Time.utc(2026, 6, 16, 3, 0, 0) do
      third = RecordingStudioAttachable::PreviewCache.stable_url(blob, cache_control: "private, max-age=86400")
      refute_equal first, third
      assert_equal Time.utc(2026, 6, 16), @calls.last[:time]
    end
  end

  def test_a_non_s3_service_does_not_receive_presigner_options
    blob = signing_blob(plain_service)

    travel_to Time.utc(2026, 6, 15, 12, 0, 0) do
      RecordingStudioAttachable::PreviewCache.stable_url(blob, cache_control: "private, max-age=86400")
      travel 2.hours
      RecordingStudioAttachable::PreviewCache.stable_url(blob, cache_control: "public, max-age=86400")
    end

    assert_equal 2, @calls.size
    @calls.each do |options|
      assert_equal({ disposition: :inline, expires_in: RecordingStudioAttachable::PreviewCache::SIGNATURE_LIFETIME }, options)
    end
  end

  def test_a_public_service_is_not_presigned
    service = service_with_class("ActiveStorage::Service::S3Service")
    service.define_singleton_method(:public?) { true }
    blob = signing_blob(service)

    RecordingStudioAttachable::PreviewCache.stable_url(blob, cache_control: "public, max-age=86400")

    assert_equal [{ disposition: :inline }], @calls
  end

  def test_a_mirror_signs_with_the_primary_service
    primary = service_with_class("ActiveStorage::Service::S3Service")
    mirror = Object.new
    mirror.define_singleton_method(:public?) { false }
    mirror.define_singleton_method(:primary) { primary }
    blob = signing_blob(mirror)

    travel_to Time.utc(2026, 6, 15, 1, 0, 0) do
      RecordingStudioAttachable::PreviewCache.stable_url(blob, cache_control: "private, max-age=86400")
    end

    assert_equal Time.utc(2026, 6, 15), @calls.last[:time]
    assert_equal "private, max-age=86400", @calls.last[:response_cache_control]
  end

  def test_signature_expires_at_is_forty_eight_hours_after_utc_midnight
    travel_to Time.utc(2026, 6, 15, 23, 59, 0) do
      expires_at = RecordingStudioAttachable::PreviewCache.signature_expires_at
      assert_equal Time.utc(2026, 6, 17), expires_at
      assert_operator expires_at - Time.now, :>=, 24.hours
    end
  end

  def test_storage_cache_control_is_private_unless_the_preview_is_public
    assert_equal "private, max-age=86400", RecordingStudioAttachable::PreviewCache.storage_cache_control(false)
    assert_equal "public, max-age=86400", RecordingStudioAttachable::PreviewCache.storage_cache_control(true)
  end

  private

  def signing_blob(service)
    calls = @calls
    blob = Object.new
    blob.define_singleton_method(:service) { service }
    blob.define_singleton_method(:url) do |**options|
      calls << options
      stamp = options[:time]&.utc&.iso8601
      "https://files.example/#{stamp}?life=#{options[:expires_in]}&cache=#{options[:response_cache_control]}"
    end
    blob
  end

  def s3_service
    service_with_class("ActiveStorage::Service::S3Service")
  end

  def plain_service
    service_with_class("ActiveStorage::Service::GCSService")
  end

  def service_with_class(class_name)
    service_class = Class.new
    service_class.define_singleton_method(:name) { class_name }
    service = service_class.new
    service.define_singleton_method(:public?) { false }
    service
  end
end
