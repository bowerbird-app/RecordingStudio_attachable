# frozen_string_literal: true

require "test_helper"
require "active_support/testing/time_helpers"

class PreviewCacheTest < Minitest::Test
  include ActiveSupport::Testing::TimeHelpers

  def setup
    @calls = []
    @previous_mode = RecordingStudioAttachable.configuration.url_mode
    @previous_host = RecordingStudioAttachable.configuration.direct_url_host
  end

  def teardown
    travel_back
    RecordingStudioAttachable.configuration.url_mode = @previous_mode
    RecordingStudioAttachable.configuration.direct_url_host = @previous_host
  end

  def test_s3_url_is_identical_across_a_utc_day_and_changes_the_next_day
    blob = signing_blob(s3_service)
    first = nil

    travel_to Time.utc(2026, 6, 15, 3, 0, 0) do
      first = RecordingStudioAttachable::PreviewCache.stable_url(blob)
      travel 6.hours
      second = RecordingStudioAttachable::PreviewCache.stable_url(blob)

      assert_equal first, second
      assert_equal 2, @calls.size
      @calls.each do |options|
        assert_equal :inline, options[:disposition]
        assert_equal 48.hours, options[:expires_in]
        assert_equal Time.now.utc.beginning_of_day, options[:time]
        assert_equal Time.utc(2026, 6, 15), options[:time]
        assert_equal "private, max-age=86400", options[:response_cache_control]
      end
    end

    travel_to Time.utc(2026, 6, 16, 3, 0, 0) do
      third = RecordingStudioAttachable::PreviewCache.stable_url(blob)
      refute_equal first, third
      assert_equal Time.utc(2026, 6, 16), @calls.last[:time]
    end
  end

  def test_a_non_s3_service_does_not_receive_presigner_options
    blob = signing_blob(plain_service)

    travel_to Time.utc(2026, 6, 15, 12, 0, 0) do
      RecordingStudioAttachable::PreviewCache.stable_url(blob)
      travel 2.hours
      RecordingStudioAttachable::PreviewCache.stable_url(blob)
    end

    assert_equal 2, @calls.size
    @calls.each do |options|
      assert_equal({ disposition: :inline, expires_in: 48.hours }, options)
    end
  end

  def test_a_public_service_is_not_presigned
    service = service_with_class("ActiveStorage::Service::S3Service")
    service.define_singleton_method(:public?) { true }
    blob = signing_blob(service)

    RecordingStudioAttachable::PreviewCache.stable_url(blob)

    assert_equal [{ disposition: :inline }], @calls
  end

  def test_a_mirror_signs_with_the_primary_service
    primary = service_with_class("ActiveStorage::Service::S3Service")
    mirror = Object.new
    mirror.define_singleton_method(:public?) { false }
    mirror.define_singleton_method(:primary) { primary }
    blob = signing_blob(mirror)

    travel_to Time.utc(2026, 6, 15, 1, 0, 0) do
      RecordingStudioAttachable::PreviewCache.stable_url(blob)
    end

    assert_equal Time.utc(2026, 6, 15), @calls.last[:time]
    assert_equal "private, max-age=86400", @calls.last[:response_cache_control]
  end

  def test_direct_mode_with_host_returns_the_unsigned_host_url
    RecordingStudioAttachable.configuration.url_mode = :direct
    RecordingStudioAttachable.configuration.direct_url_host = "images.example.test"
    blob = signing_blob(plain_service)
    blob.define_singleton_method(:key) { "variant-key" }

    url = RecordingStudioAttachable::PreviewCache.stable_url(blob)

    assert_equal "https://images.example.test/variant-key", url
    assert_empty @calls
  end

  def test_direct_mode_without_host_falls_back_to_the_storage_url
    RecordingStudioAttachable.configuration.url_mode = :direct
    RecordingStudioAttachable.configuration.direct_url_host = nil
    blob = signing_blob(plain_service)
    blob.define_singleton_method(:key) { "variant-key" }

    url = RecordingStudioAttachable::PreviewCache.stable_url(blob)

    assert_equal "https://files.example/?life=172800&cache=", url
    assert_equal 1, @calls.size
  end

  def test_rails_mode_falls_back_to_the_storage_url_even_when_a_host_is_set
    RecordingStudioAttachable.configuration.url_mode = :rails
    RecordingStudioAttachable.configuration.direct_url_host = "images.example.test"
    blob = signing_blob(plain_service)
    blob.define_singleton_method(:key) { "variant-key" }

    url = RecordingStudioAttachable::PreviewCache.stable_url(blob)

    assert_equal "https://files.example/?life=172800&cache=", url
    assert_equal 1, @calls.size
  end

  def test_direct_mode_without_a_blob_key_falls_back_to_the_storage_url
    RecordingStudioAttachable.configuration.url_mode = :direct
    RecordingStudioAttachable.configuration.direct_url_host = "images.example.test"
    blob = signing_blob(plain_service)

    url = RecordingStudioAttachable::PreviewCache.stable_url(blob)

    assert_equal "https://files.example/?life=172800&cache=", url
    assert_equal 1, @calls.size
  end

  def test_url_bucket_pins_the_shared_utc_day_window
    travel_to Time.utc(2026, 6, 15, 23, 59, 0) do
      bucket = RecordingStudioAttachable::UrlBucket.current
      bucket_start = Time.now.utc.beginning_of_day

      assert_equal bucket_start, bucket.bucket_start
      assert_equal Time.utc(2026, 6, 15), bucket.bucket_start
      assert_same bucket.bucket_start, bucket.presigner_time
      assert_equal bucket_start + 48.hours, bucket.expires_at
      assert_equal 48.hours, bucket.expires_in
      assert_equal "private, max-age=86400", bucket.response_cache_control
      assert_operator bucket.expires_at - Time.now, :>=, 24.hours
    end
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
