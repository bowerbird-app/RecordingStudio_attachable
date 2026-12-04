# frozen_string_literal: true

require "cgi"

module RecordingStudioAttachable
  # Browser cache for attachment previews.
  #
  # A ready variant stays a redirect to storage, so the preview action does not
  # download the file. The redirect is cacheable for one day, and the signed
  # storage URL stays valid through that day. The validator changes when the
  # day window changes, so a 304 cannot keep a signed URL after it expires.
  #
  # The signed URL itself is memoized for that UTC day so the redirect Location
  # does not change on every request. The cache entry ends before the signature.
  # A signature shorter than a day uses a shorter window.
  module PreviewCache
    PERIOD = 86_400

    module_function

    def stable_url(blob, variant:)
      now = Time.now
      lifetime = signed_url_lifetime(now)
      bucket = url_bucket(lifetime)
      slot = now.to_i / bucket
      expires_in = [((slot + 1) * bucket) - now.to_i, 1].max
      Rails.cache.fetch(storage_url_key(blob, variant, slot), expires_in: expires_in) { yield lifetime }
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

    def signed_url_lifetime(now = Time.now)
      window_end = ((now.to_i / PERIOD) * PERIOD) + PERIOD
      window_end + PERIOD - now.to_i
    end

    def versioned_url(url, attachment)
      token = version_token(attachment)
      return url if url.blank? || token.blank?
      return url if url.match?(/(?:\?|&)v=/)

      separator = url.include?("?") ? "&" : "?"
      "#{url}#{separator}v=#{CGI.escape(token.to_s)}"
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

    def url_bucket(lifetime)
      (lifetime.to_i - 1).clamp(1, PERIOD)
    end

    def storage_url_key(blob, variant, slot)
      token = blob.respond_to?(:key) ? blob.key.presence : nil
      ["recording_studio_attachable", "preview", token || identity(blob), variant.to_s, slot]
    end
    private_class_method :image_blob_for, :stored_blob?, :identity, :version_token, :original_blob, :detached?, :created_at,
                         :url_bucket, :storage_url_key
  end
end
