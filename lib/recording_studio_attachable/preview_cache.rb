# frozen_string_literal: true

require "cgi"

module RecordingStudioAttachable
  # Browser cache for attachment previews and original files.
  #
  # A ready variant stays a redirect to storage. In :rails mode the signed
  # storage URL is the same for the whole UTC day, so the browser can reuse it.
  # The signature is dated at the start of that day and expires 48 hours later,
  # which keeps it valid for at least 24 hours after it is issued. S3
  # (including R2) takes that date as the presigner time. Disk gets a signed
  # token with the same absolute expiry. Nothing is stored in Rails.cache.
  #
  # When url_mode is :direct and direct_url_host is set, stable_url returns
  # DirectUrl.build(blob.key) instead of a signed storage URL.
  #
  # The redirect is cacheable until the signed URL expires. max-age is the
  # time left in that window, minus a short margin, and at least one day while
  # that still fits. The validator changes when the UTC day changes, so a 304
  # cannot keep a signed URL after that window.
  module PreviewCache
    PERIOD = 86_400
    REDIRECT_SAFETY_MARGIN = 60

    module_function

    # Cache-Control max-age for a ready preview redirect. The signed Location
    # expires at the start of the UTC day plus 48 hours. S3 response-cache
    # control stays on UrlBucket and is not this value.
    def redirect_max_age
      remaining = (UrlBucket.current.expires_at - Time.now).to_i
      return 0 if remaining <= 0

      with_margin = [remaining - REDIRECT_SAFETY_MARGIN, 0].max
      floor = [PERIOD, remaining].min
      [with_margin, floor].max.clamp(0, remaining)
    end

    def stable_url(blob)
      return DirectUrl.build(blob.key) if direct_stable_url?(blob)

      StorageUrl.for(blob)
    end

    def publicly_visible?(recording)
      return false unless recording.respond_to?(:recordable_type)
      if recording.recordable_type.to_s == "RecordingStudioAttachable::Attachment" &&
         !recording.respond_to?(:parent_recording)
        return false
      end
      return false unless Authorization.visible_to?(recording, actor: nil, action: :view)

      owner = Authorization.owner_recording_for(recording)
      Authorization.allowed?(action: :view, actor: nil, recording: owner)
    end

    def validator(blob, signed_url:)
      token = identity(blob)
      return token unless signed_url

      "#{token}-#{Time.now.to_i / PERIOD}"
    end

    def last_modified(blob, signed_url:)
      created = created_at(blob)
      return created unless signed_url

      window_start = Time.at((Time.now.to_i / PERIOD) * PERIOD).utc
      [created, window_start].compact.max
    end

    def versioned_url(url, attachment)
      token = version_token(attachment)
      return url if url.blank? || token.blank?
      return url if url.match?(/(?:\?|&)v=/)

      separator = url.include?("?") ? "&" : "?"
      "#{url}#{separator}v=#{CGI.escape(token.to_s)}"
    end

    def direct_stable_url?(blob)
      configuration = RecordingStudioAttachable.configuration
      configuration.url_mode == :direct &&
        configuration.direct_url_host.present? &&
        blob.respond_to?(:key) &&
        blob.key.present?
    end

    def blob_for(body)
      return if body.blank?

      image_blob = image_blob_for(body)
      return image_blob if image_blob.present?
      return body.blob if body.respond_to?(:blob) && body.blob.present?
      return body if stored_blob?(body)

      nil
    end

    def image_blob_for(body)
      return unless body.respond_to?(:image)

      image = body.image
      return unless image.respond_to?(:blob)

      image.blob
    end

    def stored_blob?(body)
      return false unless body.respond_to?(:service)
      return true if body.respond_to?(:checksum) && body.checksum.present?

      body.respond_to?(:key) && body.key.present?
    end

    def identity(blob)
      if blob.respond_to?(:checksum)
        checksum = blob.checksum
        return checksum if checksum.present?
      end
      return blob.key if blob.respond_to?(:key) && blob.key.present?

      blob.object_id.to_s
    end

    def version_token(attachment)
      blob = original_blob(attachment)
      return if blob.blank?
      return unless blob.respond_to?(:checksum)

      blob.checksum.presence
    end

    def original_blob(attachment)
      return unless attachment.respond_to?(:file)

      file = attachment.file
      return if file.blank? || detached?(file)
      return unless file.respond_to?(:blob)

      file.blob
    end

    def detached?(file)
      file.respond_to?(:attached?) && !file.attached?
    end

    def created_at(blob)
      return unless blob.respond_to?(:created_at)

      value = blob.created_at
      value if value.respond_to?(:httpdate)
    end
    private_class_method :direct_stable_url?, :image_blob_for, :stored_blob?, :identity, :version_token,
                         :original_blob, :detached?, :created_at
  end
end
