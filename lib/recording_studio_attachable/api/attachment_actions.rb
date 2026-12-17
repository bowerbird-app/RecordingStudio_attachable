# frozen_string_literal: true

require_relative "attachment_contracts"

module RecordingStudioAttachable
  module Api
    module AttachmentActions # rubocop:disable Metrics/ModuleLength
      module_function

      ATTACHMENT_ONE_SCHEMA = AttachmentContracts::ATTACHMENT_ONE_SCHEMA
      ATTACHMENT_MANY_SCHEMA = AttachmentContracts::ATTACHMENT_MANY_SCHEMA
      CREATE_UPLOAD_TICKET_SCHEMA = AttachmentContracts::CREATE_UPLOAD_TICKET_SCHEMA
      CREATE_UPLOAD_SUMMARY = AttachmentCopy::Text::CREATE_UPLOAD_SUMMARY
      CREATE_UPLOAD_COPY = AttachmentCopy::Text::CREATE_UPLOAD
      CREATE_UPLOAD_OPENAPI = {
        title: "Upload",
        summary: CREATE_UPLOAD_SUMMARY,
        description: CREATE_UPLOAD_COPY,
        responses: {
          "200" => {
            description: "Direct-upload ticket. Returns signed_blob_id, upload.url, upload.headers, " \
                         "and expires_at. This step does not attach the file. Pass signed_blob_id to " \
                         "the action that owns this record's image or file.",
            content: {
              "application/json" => { schema: CREATE_UPLOAD_TICKET_SCHEMA }
            }
          }
        }
      }.freeze
      ATTACH_SUMMARY = AttachmentCopy::Text::ATTACH_SUMMARY
      ATTACH_COPY = AttachmentCopy::Text::ATTACH
      ATTACH_OPENAPI = {
        title: "Attach",
        summary: ATTACH_SUMMARY,
        description: ATTACH_COPY,
        responses: {
          "200" => {
            description: "One file returns id, kind, name, urls.file, and urls.signed_file_url. " \
                         "urls.file_url is the absolute session URL when a public host is known. " \
                         "A list returns attachments, an array of those objects.",
            content: {
              "application/json" => {
                schema: { oneOf: [ATTACHMENT_ONE_SCHEMA, ATTACHMENT_MANY_SCHEMA] }
              }
            }
          }
        }
      }.freeze
      IMPORT_ATTACHMENT_SUMMARY = AttachmentCopy::Text::IMPORT_SUMMARY
      IMPORT_ATTACHMENT_COPY = AttachmentCopy::Text::IMPORT
      LIST_ATTACHMENTS_SUMMARY = "List the files already on this record."
      LIST_ATTACHMENTS_COPY =
        "Returns the active files on this record. Pass slot when the record declares slots. " \
        "Each entry has id, kind, name, urls.file, and urls.signed_file_url. " \
        "A named slot limits the list to that slot."
      LIST_ATTACHMENTS_OPENAPI = {
        title: "List",
        summary: LIST_ATTACHMENTS_SUMMARY,
        description: LIST_ATTACHMENTS_COPY,
        responses: {
          "200" => {
            description: "The active files. Each entry has id, kind, name, urls.file, and urls.signed_file_url.",
            content: {
              "application/json" => { schema: ATTACHMENT_MANY_SCHEMA }
            }
          }
        }
      }.freeze
      IMPORT_ATTACHMENT_OPENAPI = {
        title: "Import",
        summary: IMPORT_ATTACHMENT_SUMMARY,
        description: IMPORT_ATTACHMENT_COPY,
        responses: {
          "200" => {
            description: "The new attachment. Returns id, kind, name, urls.file, and urls.signed_file_url. " \
                         "urls.file_url is the absolute session URL when a public host is known.",
            content: {
              "application/json" => { schema: ATTACHMENT_ONE_SCHEMA }
            }
          }
        }
      }.freeze

      def register!(api)
        register(api, :create_upload, CreateUpload, AttachmentContracts.create_upload, CREATE_UPLOAD_OPENAPI)
        register(api, :attach, Attach, AttachmentContracts.attach, ATTACH_OPENAPI)
        register(api, :import_attachment, ImportAttachment, AttachmentContracts.import_attachment, IMPORT_ATTACHMENT_OPENAPI)
        register(api, :list_attachments, ListAttachments, AttachmentContracts.list_attachments, LIST_ATTACHMENTS_OPENAPI)
      end

      class CreateUpload
        URL_NOT_ALLOWED =
          "create_upload does not take url. Call import_attachment for a public web link."

        def self.call(context)
          Errors.wrap do
            raise ArgumentError, URL_NOT_ALLOWED if context.params[:url].present?

            new(context).ticket
          end
        end

        def initialize(context)
          @context = context
          @params = context.params
        end

        def ticket
          check_file_object!
          UploadRights.require!(params[:rights_confirmed])
          sources = server_sources
          raise ArgumentError, "Send only one of data or file" if sources.many? || (sources.any? && direct_fields_present?)
          return file_ticket if sources == [:file]
          return inline_ticket if sources == [:data]

          DirectUpload.ticket(prepare)
        end

        private

        attr_reader :context, :params

        def server_sources
          %i[data file].select { |key| params[key].present? }
        end

        def inline_ticket
          RecordingStudioAttachable.inline_upload(
            recording: context.recording,
            actor: context.actor,
            data: params[:data],
            filename: params[:filename],
            rights_confirmed: params[:rights_confirmed],
            slot: params[:slot]
          )
        end

        def file_ticket
          PreparedUpload.fetch(
            recording: context.recording,
            actor: context.actor,
            file: params[:file],
            rights_confirmed: params[:rights_confirmed],
            client: context,
            slot: params[:slot]
          )
        end

        def prepare
          require_direct_fields!
          DirectUpload.prepare!(**prepare_attributes)
        end

        def prepare_attributes
          {
            recording: context.recording, actor: context.actor, filename: params[:filename],
            byte_size: params[:byte_size], checksum: params[:checksum], content_type: params[:content_type],
            rights: UploadRights.stamp(context.actor), slot: params[:slot]
          }
        end

        def check_file_object!
          return unless params[:file].present? && params[:data].blank? && !direct_fields_present?

          AttachedFile.assert_shape!(params[:file], client: context)
        end

        def require_direct_fields!
          return if direct_fields_present?

          raise ArgumentError, "Send filename, byte_size, checksum, and content_type for a direct upload, " \
                               "or send data and filename, or send file. For a public web link, call import_attachment."
        end

        def direct_fields_present?
          params[:filename].present? && !params[:byte_size].nil? &&
            params[:checksum].present? && params[:content_type].present?
        end
      end

      class Attach
        def self.call(context)
          Errors.wrap { new(context).call }
        end

        def initialize(context)
          @context = context
          @params = context.params
        end

        def call
          Errors.invalid!("signed_blob_id or attachments is required") if missing?
          Errors.invalid!("Send signed_blob_id or attachments, not both") if mixed?
          batch? ? many : one
        end

        private

        attr_reader :context, :params

        def missing?
          params[:signed_blob_id].blank? && !batch?
        end

        def mixed?
          params[:signed_blob_id].present? && batch?
        end

        def batch?
          params.key?(:attachments)
        end

        def one
          Payload.one(Errors.finish!(Services::RecordAttachmentUpload.call(**single_arguments)), actor: context.actor)
        end

        def many
          Payload.many(Errors.finish!(Services::RecordAttachmentUploads.call(**batch_arguments)), actor: context.actor)
        end

        def single_arguments
          shared.merge(signed_blob_id: params[:signed_blob_id], **presentation(params))
        end

        def batch_arguments
          shared.merge(attachments: items)
        end

        def shared
          { parent_recording: context.recording, actor: context.actor, slot: params[:slot] }
        end

        def items
          Array(params[:attachments]).map { |item| item_arguments(item) }
        end

        def item_arguments(item)
          Errors.invalid!("Each attachment needs signed_blob_id") unless item.is_a?(Hash)
          { signed_blob_id: item[:signed_blob_id], **presentation(item) }
        end

        def presentation(source)
          source.slice(:name, :description, :caption, :credit, :alt_text)
        end
      end

      class ImportAttachment
        def self.call(context)
          Errors.wrap { new(context).call }
        end

        def initialize(context)
          @context = context
          @params = context.params
          @fetched = nil
        end

        def call
          UploadRights.require!(params[:rights_confirmed])
          parsed_url
          authorize_upload!
          @fetched = fetch
          Payload.one(Errors.finish!(record), actor: context.actor)
        ensure
          SafeRemoteFetch.close_io(@fetched&.io)
        end

        private

        attr_reader :context, :params, :fetched

        def authorize_upload!
          Authorization.authorize!(action: :upload, actor: context.actor, recording: context.recording)
        end

        def fetch
          max_bytes = Limits.max_file_size(context.recording, slot: params[:slot])
          remote = remote_file
          ConnectionLease.release_for_network do
            SafeRemoteFetch.call(remote, max_bytes: max_bytes)
          end
        end

        def record
          Services::ImportAttachment.call(**import_arguments, rights: UploadRights.stamp(context.actor))
        end

        def import_arguments
          {
            parent_recording: context.recording, io: fetched.io, filename: filename, actor: context.actor,
            content_type: fetched.content_type.presence || "application/octet-stream",
            name: params[:name], description: params[:description], source: "api_import", slot: params[:slot]
          }
        end

        def remote_file
          RemoteFile.new(
            uri: parsed_url,
            filename: filename,
            content_type: "application/octet-stream",
            allowed_hosts: RecordingStudioAttachable.configuration.import_allowed_hosts,
            name: params[:name],
            description: params[:description]
          )
        end

        def parsed_url
          URI.parse(params[:url].to_s)
        rescue URI::InvalidURIError => e
          Errors.invalid!(e)
        end

        def filename
          File.basename(parsed_url.path.presence || "download")
        end
      end

      class ListAttachments
        def self.call(context)
          Errors.wrap { new(context).call }
        end

        def initialize(context)
          @context = context
          @params = context.params
        end

        def call
          Authorization.authorize!(action: :view, actor: context.actor, recording: context.recording)
          Payload.many(context.recording.attachments(**list_options), actor: context.actor)
        end

        def list_options
          options = { scope: :direct }
          options[:page] = params[:page] if params[:page].present?
          options[:per_page] = params[:per_page] if params[:per_page].present?
          options[:slot] = listed_slot if listed_slot_required?
          options
        end

        def listed_slot_required?
          params[:slot].present? || RecordingStudioAttachable::Slots.declared?(capability_options)
        end

        def listed_slot
          RecordingStudioAttachable::Slots.resolve_write(capability_options, slot: params[:slot])[:slot]
        end

        private

        attr_reader :context, :params

        def capability_options
          Limits.capability_options(context.recording)
        end
      end

      module Errors
        INPUT_ERRORS = [
          ArgumentError,
          RecordingStudioAttachable::StorageLimitError,
          RecordingStudioAttachable::StorageLimitUnknown,
          RecordingStudioAttachable::SafeRemoteFetch::Error,
          ActiveRecord::RecordInvalid,
          URI::InvalidURIError
        ].freeze

        module_function

        def wrap
          yield
        rescue *INPUT_ERRORS => e
          invalid!(e)
        rescue RecordingStudioAttachable::Authorization::NotAuthorizedError => e
          raise ::RecordingStudioApi::AuthorizationError, e.message
        rescue StandardError => e
          raise unless plan_limit?(e)

          invalid!(e)
        end

        def finish!(result)
          return result.value if result.success?
          raise ::RecordingStudioApi::AuthorizationError, result.error if denied?(result.error)

          invalid!(result.error, details: result.errors)
        end

        def invalid!(error, details: [])
          message = error.respond_to?(:message) ? error.message : error.to_s
          raise ::RecordingStudioApi::InvalidActionInputError.new(message, details: details)
        end

        def denied?(message)
          message.to_s.start_with?("Not authorized")
        end

        def plan_limit?(error)
          defined?(::RecordingStudioStripe::PlanLimitReached) && error.is_a?(::RecordingStudioStripe::PlanLimitReached)
        end
      end

      module Limits
        module_function

        def max_file_size(recording, slot: nil)
          DirectUpload.max_file_size_for(recording, slot: slot)
        end

        def option(recording, name)
          capability_options(recording).fetch(name) { configuration.public_send(name) }
        end

        def capability_options(recording)
          return {} unless defined?(RecordingStudio) && RecordingStudio.respond_to?(:capability_options)

          RecordingStudio.capability_options(:attachable, for_type: recording.recordable_type) || {}
        end

        def configuration
          RecordingStudioAttachable.configuration
        end
      end

      module Payload
        module_function

        def one(recording, actor:)
          payload = RecordingStudioAttachable.attachment_payload(recording, actor: actor)
          slot = recording.recordable.slot if recording.respond_to?(:recordable) && recording.recordable.respond_to?(:slot)
          slot.present? ? payload.merge(slot: slot) : payload
        end

        def many(recordings, actor:)
          { attachments: Array(recordings).map { |recording| one(recording, actor: actor) } }
        end
      end

      class << self
        private

        def register(api, name, handler, contract, openapi)
          return if ::RecordingStudioApi.capability_action(name, api: api)

          ::RecordingStudioApi.register_capability_action(
            name,
            capability: :attachable, scope: :member, http_verb: :post, version: "1.0.0",
            required_role: Api.role_for(name), handler: handler, serializer: method(:serialize),
            input_contract: contract, openapi: openapi, api: api,
            openapi_for: ->(type:, action:) { Api.openapi_for(type: type, action: action) }
          )
        end

        def serialize(result)
          result
        end
      end
    end
  end
end
