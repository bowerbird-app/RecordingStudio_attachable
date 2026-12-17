# frozen_string_literal: true

require "stringio"
require_relative "attached_file"
require_relative "inline_bytes"
require_relative "upload_rights"

module RecordingStudioAttachable
  # Bytes already in hand, stored as the same tagged unattached blob a direct
  # upload ticket would have produced after the client PUT.
  module PreparedUpload
    BAD_URL = "url must be a public https:// web address. For a file attached in ChatGPT, send file. " \
              "For a file you can send as bytes, send base64 data with filename."
    BAD_BASE64 = InlineBytes::BAD

    module_function

    def fetch(recording:, actor:, url: nil, filename: nil, file: nil, rights_confirmed: nil, client: nil, slot: nil) # rubocop:disable Metrics/ParameterLists
      raise ArgumentError, "Send url or file, not both" if url.present? && file.present?
      raise ArgumentError, "url or file is required" if url.blank? && file.blank?

      authorize!(recording, actor)
      AttachedFile.assert_shape!(file, client: client) if file.present?
      UploadRights.require!(rights_confirmed)
      DirectUpload.ensure_pending!(recording, actor)
      return fetch_url(recording, actor, url, filename, slot) if file.blank?

      fetch_attached(recording, actor, file, client: client, slot: slot)
    end

    def inline(recording:, actor:, data:, filename:, rights_confirmed: nil, slot: nil) # rubocop:disable Metrics/ParameterLists
      raise ArgumentError, "filename is required" if filename.blank?

      authorize!(recording, actor)
      UploadRights.require!(rights_confirmed)
      DirectUpload.ensure_pending!(recording, actor)
      ticket_for(recording, actor, StringIO.new(decoded(data, recording, slot)), filename, "application/octet-stream", slot)
    end

    def ticket_for(recording, actor, io, filename, declared_type, slot = nil) # rubocop:disable Metrics/ParameterLists
      blob = DirectUpload.prepare_from_io!(
        recording: recording, actor: actor, io: io, filename: filename, declared_type: declared_type,
        rights: UploadRights.stamp(actor), slot: slot
      )
      DirectUpload.ticket(blob)
    end

    def authorize!(recording, actor)
      raise ArgumentError, "Actor is required" if actor.blank?

      Authorization.authorize!(action: :upload, actor: actor, recording: recording)
      return unless Authorization::TrashVisibility.owner_trashed?(recording)

      raise Authorization::OwnerUnavailableError, denial(recording)
    end

    def denial(recording)
      type = recording.respond_to?(:recordable_type) ? recording.recordable_type : recording.class.name
      "Not authorized to upload attachments for #{type}"
    end

    def fetch_url(recording, actor, url, filename, slot)
      fetched = nil
      remote = remote_file(url, filename)
      cap = file_cap(recording, slot)
      fetched = ConnectionLease.release_for_network do
        SafeRemoteFetch.call(remote, max_bytes: cap)
      end
      ticket_for(recording, actor, fetched.io, remote.filename, fetched.content_type, slot)
    ensure
      SafeRemoteFetch.close_io(fetched&.io)
    end

    def fetch_attached(recording, actor, file, client: nil, slot: nil)
      AttachedFile.fetch(
        file, max_bytes: file_cap(recording, slot), remote_file: method(:remote_file), client: client
      ) do |io, name, declared|
        ticket_for(recording, actor, io, name, declared, slot)
      end
    end

    def remote_file(url, filename)
      uri = parse_url(url)
      RemoteFile.new(
        uri: uri,
        filename: chosen_filename(filename, uri),
        content_type: "application/octet-stream",
        allowed_hosts: configuration.import_allowed_hosts
      )
    end

    def parse_url(url)
      uri = URI.parse(url.to_s)
      return uri if uri.is_a?(URI::HTTPS) && !uri.host.to_s.strip.empty?

      raise ArgumentError, BAD_URL
    rescue URI::Error
      raise ArgumentError, BAD_URL
    end

    def chosen_filename(filename, uri)
      filename.to_s.strip.presence || File.basename(uri.path.presence || "download")
    end

    def decoded(data, recording, slot = nil)
      InlineBytes.decode(data, cap: inline_cap(recording, slot), inline_max: configuration.inline_upload_max_bytes)
    end

    def file_cap(recording, slot = nil)
      DirectUpload.max_file_size_for(recording, slot: slot)
    end

    def inline_cap(recording, slot = nil)
      file_max = file_cap(recording, slot)
      configured = configuration.inline_upload_max_bytes
      file_max.blank? ? configured : [configured, file_max].min
    end

    def configuration
      RecordingStudioAttachable.configuration
    end
    private_class_method :ticket_for, :authorize!, :denial, :fetch_url, :fetch_attached,
                         :remote_file, :parse_url, :chosen_filename, :decoded, :file_cap, :inline_cap, :configuration
  end
end
