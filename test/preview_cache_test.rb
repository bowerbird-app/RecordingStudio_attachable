# frozen_string_literal: true

require "test_helper"
require "active_support/testing/time_helpers"

class PreviewCacheTest < Minitest::Test
  include ActiveSupport::Testing::TimeHelpers

  Blob = Struct.new(:key)

  def setup
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  def teardown
    travel_back
    Rails.cache = @previous_cache
  end

  def test_stable_url_repeats_inside_the_utc_day_and_changes_the_next_day
    blob = Blob.new("blob-key")
    calls = 0
    first = nil

    travel_to Time.utc(2026, 6, 15, 3, 0, 0) do
      first = RecordingStudioAttachable::PreviewCache.stable_url(blob, variant: :med) do |lifetime|
        calls += 1
        "https://files.example/med?life=#{lifetime}&t=#{Time.now.to_f}"
      end

      travel 6.hours
      second = RecordingStudioAttachable::PreviewCache.stable_url(blob, variant: :med) do
        calls += 1
        "fresh"
      end

      assert_equal first, second
      assert_equal 1, calls

      other_variant = RecordingStudioAttachable::PreviewCache.stable_url(blob, variant: :large) { "large" }
      other_blob = RecordingStudioAttachable::PreviewCache.stable_url(Blob.new("other-key"), variant: :med) { "other" }
      refute_equal first, other_variant
      refute_equal first, other_blob
    end

    travel_to Time.utc(2026, 6, 16, 3, 0, 0) do
      third = RecordingStudioAttachable::PreviewCache.stable_url(blob, variant: :med) do |lifetime|
        "https://files.example/med?life=#{lifetime}&t=#{Time.now.to_f}"
      end
      refute_equal first, third
    end
  end

  def test_a_short_signature_uses_a_shorter_window_that_ends_first
    bucket = 29
    start = Time.at((Time.utc(2026, 6, 15, 12).to_i / bucket) * bucket).utc
    calls = 0
    blob = Blob.new("short-key")

    RecordingStudioAttachable::PreviewCache.stub(:signed_url_lifetime, 30) do
      travel_to start do
        first = RecordingStudioAttachable::PreviewCache.stable_url(blob, variant: "med") do |lifetime|
          calls += 1
          assert_equal 30, lifetime
          "signed"
        end

        travel (bucket - 1).seconds
        second = RecordingStudioAttachable::PreviewCache.stable_url(blob, variant: "med") do
          calls += 1
          "again"
        end
        assert_equal first, second
        assert_equal 1, calls

        travel 1.second
        third = RecordingStudioAttachable::PreviewCache.stable_url(blob, variant: "med") do |lifetime|
          calls += 1
          "rotated-#{lifetime}"
        end
        refute_equal first, third
        assert_equal 2, calls
      end
    end
  end
end
