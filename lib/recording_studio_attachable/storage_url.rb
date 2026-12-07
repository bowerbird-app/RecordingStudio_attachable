# frozen_string_literal: true

module RecordingStudioAttachable
  # Signed storage URL for one UTC day. S3 and R2 take the day start as the
  # presigner time. Disk gets a token that expires at the same instant.
  class StorageUrl
    S3_SERVICE_NAME = "ActiveStorage::Service::S3Service"
    DISK_SERVICE_NAME = "ActiveStorage::Service::DiskService"

    def self.for(blob, cache_control:)
      new(blob, cache_control).call
    end

    def initialize(blob, cache_control)
      @blob = blob
      @cache_control = cache_control
    end

    def call
      service = signing_service
      return @blob.url(disposition: :inline) if service.public?
      return s3_url if s3_service?(service)
      return DiskStorageUrl.new(@blob, service).to_s if disk_service?(service)

      @blob.url(disposition: :inline, expires_in: PreviewCache::SIGNATURE_LIFETIME)
    end

    private

    def signing_service
      service = @blob.service
      service = service.primary while service.respond_to?(:primary) && service.primary
      service
    end

    def s3_url
      options = {
        disposition: :inline,
        expires_in: PreviewCache::SIGNATURE_LIFETIME,
        time: PreviewCache.utc_day_start
      }
      options[:response_cache_control] = @cache_control if @cache_control.present?
      @blob.url(**options)
    end

    def s3_service?(service)
      service_named?(service, S3_SERVICE_NAME)
    end

    def disk_service?(service)
      service_named?(service, DISK_SERVICE_NAME)
    end

    def service_named?(service, class_name)
      service.class.ancestors.any? { |ancestor| ancestor.name == class_name }
    end
  end

  # Disk signs with expires_in measured from Time.now, so the token changes on
  # every request. The absolute expiry is what has to stay fixed for the day.
  class DiskStorageUrl
    def initialize(blob, service)
      @blob = blob
      @service = service
    end

    def to_s
      helpers = Rails.application.routes.url_helpers
      helpers.rails_disk_service_url(token, filename: filename, **url_options)
    end

    private

    def token
      ActiveStorage.verifier.generate(claims, expires_at: PreviewCache.signature_expires_at, purpose: :blob_key)
    end

    def claims
      {
        key: @blob.key,
        disposition: content_disposition,
        content_type: @blob.content_type_for_serving,
        service_name: @service.name
      }
    end

    def content_disposition
      ActionDispatch::Http::ContentDisposition.format(disposition: disposition, filename: filename.sanitized)
    end

    def disposition
      (@blob.forced_disposition_for_serving || :inline).to_s
    end

    def filename
      @blob.filename
    end

    def url_options
      options = ActiveStorage::Current.url_options
      return options if options.present?

      raise ArgumentError, missing_host_message
    end

    def missing_host_message
      "Cannot generate URL for #{filename} using Disk service, please set ActiveStorage::Current.url_options."
    end
  end
end
