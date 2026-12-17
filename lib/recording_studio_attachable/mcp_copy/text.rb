# frozen_string_literal: true

module RecordingStudioAttachable
  module McpCopy
    module UploadSentences
      TICKET_LINES = [
        "This call adds nothing to the record. The parent record must already exist.",
        "Returns signed_blob_id, upload.url, upload.headers, and expires_at.",
        "The signed id expires after 5 minutes by default and is bound to this record and this caller."
      ].freeze

      module_function

      def for(names)
        upload = names[:create_upload]
        sentences = []
        sentences << "Call #{names[:import_attachment]} when the file is already at an HTTPS URL." if names[:import_attachment]
        sentences << put_sentence(upload) if upload
        sentences << without_put(upload) if upload
        sentences.concat(TICKET_LINES)
      end

      def put_sentence(upload)
        "Call #{upload} and PUT the bytes to upload.url with upload.headers."
      end

      def without_put(upload)
        "If you cannot PUT the bytes, call #{upload} with file or data and filename. " \
          "For a file the user attached in ChatGPT, use file. " \
          "For clients that can send bytes, use data plus filename. " \
          "#{FileField::ATTACH_FAIL_URL_FALLBACK} " \
          "Send rights_confirmed true only after the user answers yes to: " \
          "#{RecordingStudioAttachable::UploadRights::QUESTION} " \
          "file and data store the bytes and return signed_blob_id. " \
          "#{upload} does not take url."
      end
      private_class_method :put_sentence, :without_put
    end

    module Text # rubocop:disable Metrics/ModuleLength
      module_function

      def type_description(type)
        "#{type.to_s.demodulize} records can take file uploads. Call describe for the upload tools."
      end

      def for(action, names:, limits:, next_step: nil, identity_create_upload: false)
        body = case action
               when :create_upload then upload_text(names, limits, identity_create_upload: identity_create_upload)
               when :attach then attach_text(names, limits)
               when :import_attachment then import_text(names, limits)
               when :list_attachments then list_text(names, limits)
               else raise ArgumentError, "Unknown Attachable MCP action #{action.inspect}"
               end
        return body if next_step.blank?

        "#{body} #{next_step}"
      end

      INTRO = "An attachment is an uploaded file linked to a record, such as a PDF, an image, or a document."
      PASS_SIGNED_BLOB =
        "Pass the returned signed_blob_id to the tool that owns this record's image or file."
      IDENTITY_PASS_SIGNED_BLOB =
        "#{PASS_SIGNED_BLOB} For a workspace logo, that tool is workspace_set_image.".freeze

      def upload_text(names, limits, identity_create_upload: false)
        sentences = [INTRO, *upload_ticket(names[:create_upload], identity_create_upload)]
        sentences.concat(UploadSentences.for(names))
        sentences << "The signed_blob_id is accepted once, and only while the blob is still unattached."
        sentences << "#{limits} Unattached uploads for this caller on this root record stop at 20 by default."
        sentences.join(" ")
      end

      def upload_ticket(upload, identity_create_upload)
        return [] if upload.blank?

        [
          "Call #{upload} to get a ticket for file bytes, a ChatGPT file, or base64 data. This does not attach the file.",
          identity_create_upload ? IDENTITY_PASS_SIGNED_BLOB : PASS_SIGNED_BLOB
        ]
      end

      def attach_text(names, limits)
        sentences = [INTRO, *attach_routes(names)]
        sentences << "Send one signed_blob_id, or send attachments to link several files in one call. Do not send both."
        sentences << Api::AttachmentCopy::Text::ITEM_NOTE
        sentences << "The parent record must already exist."
        sentences << create_upload_first(names[:create_upload])
        sentences.concat(attach_results(limits))
        sentences.compact.join(" ")
      end

      def create_upload_first(upload)
        return if upload.blank?

        "Call #{upload} first. PUT the bytes, or pass file or data on that call when you cannot PUT, before you send signed_blob_id."
      end

      def attach_routes(names)
        upload = names[:create_upload]
        attach = names[:attach]
        import = names[:import_attachment]
        sentences = []
        sentences << "Call #{attach} after #{upload}, once the bytes are stored." if attach && upload
        sentences << "Call #{attach} once the bytes are stored." if attach && upload.blank?
        sentences << "Call #{import} when the file is already at an HTTPS URL and you do not have the bytes." if import
        sentences
      end

      def attach_results(limits)
        [
          "One signed_blob_id returns id, kind, name, urls.file, and urls.signed_file_url.",
          "attachments returns a list named attachments, and each entry has those same fields.",
          Api::AttachmentCopy::Text::SIGNED_FILE_URL,
          limits
        ]
      end

      def import_text(names, limits)
        sentences = [INTRO]
        sentences.concat(import_routes(names))
        sentences << "Send rights_confirmed true only after the user answers yes to: " \
                     "#{RecordingStudioAttachable::UploadRights::QUESTION}"
        sentences << "This downloads the file and links it to the record. There is no upload step and no signed_blob_id."
        sentences << Api::AttachmentCopy::Text::IMPORT_ITEM_NOTE
        sentences.concat(import_limits(limits))
        sentences.join(" ")
      end

      def import_routes(names)
        upload = names[:create_upload]
        attach = names[:attach]
        import = names[:import_attachment]
        sentences = []
        sentences << "Call #{import} when the file is already at an HTTPS URL." if import
        sentences << import_bytes_sentence(upload, attach) if upload
        sentences
      end

      def import_bytes_sentence(upload, attach)
        return "Call #{upload} and then #{attach} when you have the bytes." if attach

        "Call #{upload} when you have the bytes."
      end

      def list_text(names, limits)
        list = names[:list_attachments]
        sentences = []
        sentences << "Call #{list} to list the files already on this record." if list
        sentences << "Pass slot when the record declares slots, such as avatar or gallery."
        sentences << "A one-file slot has one active file. Uploading again replaces that file and keeps its history."
        sentences << "The list is the active files. Each entry has id, kind, name, urls.file, and urls.signed_file_url."
        sentences << limits
        sentences.compact.join(" ")
      end

      def import_limits(limits)
        [
          "The parent record must already exist.",
          "Public HTTPS hosts are allowed. The host app can limit which hosts imports may use, or turn imports off.",
          "Returns id, kind, name, urls.file, and urls.signed_file_url. " \
          "#{Api::AttachmentCopy::Text::SIGNED_FILE_URL} " \
          "url must be HTTPS on port 443. Private addresses are refused.",
          limits
        ]
      end
      private_class_method :upload_text, :upload_ticket, :attach_text, :import_text, :list_text, :create_upload_first,
                           :attach_routes, :attach_results, :import_routes, :import_bytes_sentence, :import_limits
    end
  end
end
