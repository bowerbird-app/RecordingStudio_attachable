# frozen_string_literal: true

module RecordingStudioAttachable
  class Error < StandardError; end
  class ConfigurationError < Error; end
  class DependencyUnavailableError < Error; end
  class StorageLimitUnknown < Error; end
  class StorageLimitError < Error; end
  class ReconnectRequired < Error; end

  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def storage_bytes_for(root_recording)
      StorageLimit.bytes_for(root_recording)
    end

    def register_upload_provider(key = nil, **options)
      configuration.register_upload_provider(key, **options)
    end

    def configure
      yield(configuration) if block_given?
    end

    def attachment_payload(recording, actor:, url_mode: nil, rails_url: nil)
      AttachmentPayload.build(recording, actor: actor, url_mode: url_mode, rails_url: rails_url)
    end

    def direct_urls_available?
      configuration.direct_url_host.present?
    end

    # Storage URL for one already-processed variant, or nil.
    # authorized: must be true. See StoredVariantUrls.
    def stored_variant_url(recording, variant_name, authorized:)
      stored_variant_urls([recording], variant_name, authorized: authorized)[recording]
    end

    # One query for the list. Values are nil unless authorized is true and that
    # variant is already processed. Presigned results are bearer links.
    def stored_variant_urls(recordings, variant_name, authorized:)
      StoredVariantUrls.for(recordings, variant_name, authorized: authorized)
    end

    def fetch_upload(recording:, actor:, url:, filename: nil, rights_confirmed: nil, slot: nil) # rubocop:disable Metrics/ParameterLists
      PreparedUpload.fetch(
        recording: recording, actor: actor, url: url, filename: filename, rights_confirmed: rights_confirmed, slot: slot
      )
    end

    def inline_upload(recording:, actor:, data:, filename:, rights_confirmed: nil, slot: nil) # rubocop:disable Metrics/ParameterLists
      PreparedUpload.inline(
        recording: recording, actor: actor, data: data, filename: filename, rights_confirmed: rights_confirmed, slot: slot
      )
    end
  end
end

require "active_support/core_ext/numeric/bytes"
require "recording_studio"

require "recording_studio_attachable/version"
require "recording_studio_attachable/copy"
require "recording_studio_attachable/configuration"
require "recording_studio_attachable/image_limits"
require "recording_studio_attachable/image_size"
require "recording_studio_attachable/image_variant"
require "recording_studio_attachable/animated_square_crop"
require "recording_studio_attachable/backfill_image_dimensions"
require "recording_studio_attachable/backfill_image_variants"
require "recording_studio_attachable/direct_url"
require "recording_studio_attachable/attachment_file_changes"
require "recording_studio_attachable/attachment_urls"
require "recording_studio_attachable/url_bucket"
require "recording_studio_attachable/preview_cache"
require "recording_studio_attachable/storage_url"
require "recording_studio_attachable/preview_recording"
require "recording_studio_attachable/attachment_payload"
require "recording_studio_attachable/attachment_file_button"
require "recording_studio_attachable/attachment_file_facts"
require "recording_studio_attachable/attachment_image_title"
require "recording_studio_attachable/attachment_collection"
require "recording_studio_attachable/flat_pack_modal"
require "recording_studio_attachable/attachment_file_button_responses"
require "recording_studio_attachable/upload_provider"
require "recording_studio_attachable/provider_connect"
require "recording_studio_attachable/json_body"
require "recording_studio_attachable/adapter"
require "recording_studio_attachable/adapter/selection"
require "recording_studio_attachable/adapter/client_picker"
require "recording_studio_attachable/remote_file"
require "recording_studio_attachable/safe_remote_fetch"
require "recording_studio_attachable/connection_lease"
require "recording_studio_attachable/authorization"
require "recording_studio_attachable/current_actor"
require "recording_studio_attachable/file_list_helper"
require "recording_studio_attachable/stored_variant_urls"
require "recording_studio_attachable/preview_paths"
require "recording_studio_attachable/slots"
require "recording_studio_attachable/direct_upload"
require "recording_studio_attachable/upload_rights"
require "recording_studio_attachable/prepared_upload"
require "recording_studio_attachable/active_storage_routes"
require "recording_studio_attachable/api"
require "recording_studio_attachable/mcp_copy"
require "recording_studio_attachable/storage_release"
require "recording_studio_attachable/destroy_attachment_children"
require "recording_studio_attachable/storage_limit"
require "recording_studio_attachable/services/base_service"
require "recording_studio_attachable/engine"
require "recording_studio/capabilities/attachable"

ActiveSupport.on_load(:active_record) do
  RecordingStudioAttachable::ImageLimits.block_untrusted_loaders!
end

ActiveSupport.on_load(:view_component) do
  include RecordingStudioAttachable::FileListHelper
end

ActiveSupport.run_load_hooks(:recording_studio_attachable, RecordingStudioAttachable)
