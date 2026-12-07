# frozen_string_literal: true

require "test_helper"
require "active_support/testing/time_helpers"

class UrlBucketTest < Minitest::Test
  include ActiveSupport::Testing::TimeHelpers

  def teardown
    travel_back
  end

  def test_redirect_max_age_uses_the_margin_and_never_passes_expiry
    travel_to Time.utc(2026, 6, 15, 0, 0, 0) do
      assert_equal 172_800 - 60, RecordingStudioAttachable::PreviewCache.redirect_max_age
      assert_equal "private, max-age=86400", RecordingStudioAttachable::UrlBucket.current.response_cache_control
    end
  end

  def test_redirect_max_age_stays_at_one_day_near_the_end_of_the_utc_day
    travel_to Time.utc(2026, 6, 15, 23, 59, 30) do
      remaining = (Time.now.utc.beginning_of_day + 48.hours - Time.now).to_i
      max_age = RecordingStudioAttachable::PreviewCache.redirect_max_age

      assert_equal 86_400, max_age
      assert_operator max_age, :<=, remaining
      assert_operator remaining - 60, :<, 86_400
    end
  end

  def test_redirect_max_age_is_at_least_one_day_through_the_utc_day
    travel_to Time.utc(2026, 6, 15, 23, 59, 0) do
      remaining = (Time.now.utc.beginning_of_day + 48.hours - Time.now).to_i

      assert_equal remaining - 60, RecordingStudioAttachable::PreviewCache.redirect_max_age
      assert_operator RecordingStudioAttachable::PreviewCache.redirect_max_age, :>=, 86_400
    end
  end
end
