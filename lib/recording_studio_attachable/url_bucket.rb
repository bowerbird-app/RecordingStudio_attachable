# frozen_string_literal: true

require "active_support/core_ext/numeric/time"

module RecordingStudioAttachable
  # One UTC-day signature window for preview storage URLs and signed redirects.
  module UrlBucket
    Window = Struct.new(
      :bucket_start,
      :expires_at,
      :expires_in,
      :presigner_time,
      :response_cache_control,
      keyword_init: true
    )

    module_function

    def current
      bucket_start = Time.now.utc.beginning_of_day
      Window.new(
        bucket_start: bucket_start,
        expires_at: bucket_start + 48.hours,
        expires_in: 48.hours,
        presigner_time: bucket_start,
        response_cache_control: "private, max-age=86400"
      )
    end
  end
end
