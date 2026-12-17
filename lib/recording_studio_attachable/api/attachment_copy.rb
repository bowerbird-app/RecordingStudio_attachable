# frozen_string_literal: true

require_relative "../mcp_copy/file_field"

module RecordingStudioAttachable
  module Api
    module AttachmentCopy
      module Schemas
        ONE = {
          type: "object",
          properties: {
            id: { type: "string", description: "The new attachment recording id." },
            kind: {
              type: "string",
              description: "image when the content type starts with image/, and file otherwise."
            },
            name: { type: "string", description: "The attachment name." },
            urls: {
              type: "object",
              description: "Delivery location for the original file.",
              properties: {
                file: {
                  type: "string",
                  description: "Delivery URL for the original file. The default rails mode returns the " \
                               "engine file path. Direct mode returns the blob direct URL."
                },
                signed_file_url: {
                  type: "string",
                  description: "Absolute storage URL for the original bytes. Signed for the current UTC day: " \
                               "the window starts at that day's UTC midnight and lasts 48 hours, so a URL " \
                               "issued during the day stays valid at least until the next UTC midnight. " \
                               "GET it with no session cookie."
                }
              }
            },
            slot: {
              type: "string",
              description: "Slot name when this file is in a named slot. Omitted when the record has no slots."
            }
          }
        }.freeze
        MANY = {
          type: "object",
          properties: {
            attachments: {
              type: "array",
              description: "One object per file attached in this call. Each object has id, kind, name, urls.file, " \
                           "and urls.signed_file_url.",
              items: ONE
            }
          }
        }.freeze
        TICKET = {
          type: "object",
          properties: {
            signed_blob_id: {
              type: "string",
              description: "Signed id to send when you link the file, after the PUT. Bound to this record and the actor " \
                           "that prepared the upload."
            },
            upload: {
              type: "object",
              description: "Where to PUT the file bytes.",
              properties: {
                url: { type: "string", description: "URL that receives the PUT of the file bytes." },
                headers: { type: "object", description: "Headers to send with that PUT." }
              }
            },
            expires_at: {
              type: "string",
              format: "date-time",
              description: "ISO 8601 time when the signed id stops working."
            }
          }
        }.freeze
      end

      module Fields # rubocop:disable Metrics/ModuleLength
        RECORD_LIMIT_NOTE =
          "It must match this record type's allowed content types and size and count limits, " \
          "as shown in the action description."
        ATTACHMENTS_LEAD =
          "List of files to attach in one call. Each item has signed_blob_id from its own " \
          "upload, plus optional name, description, caption, credit, and alt_text. " \
          "Send this or signed_blob_id, not both. "
        CREATE_UPLOAD = {
          filename: {
            type: :string, required: false, allow_blank: true,
            description: "File name to store, such as cover.jpg. Send it with data. A direct upload needs it too. " \
                         "Optional when you send file."
          },
          byte_size: {
            type: :integer, required: false,
            description: "The file size in bytes. Required for a direct upload. Omit it when you send data or file. " \
                         "Use zero or more. #{RECORD_LIMIT_NOTE}".freeze
          },
          checksum: {
            type: :string, required: false, allow_blank: true,
            description: "MD5 checksum of the file bytes, Base64-encoded, as Active Storage expects. " \
                         "Required for a direct upload. Omit it when you send data or file."
          },
          content_type: {
            type: :string, required: false, allow_blank: true,
            description: "The file's content type. Required for a direct upload. Omit it when you send data or file. " \
                         "#{RECORD_LIMIT_NOTE} " \
                         "image/* does not include image/svg+xml unless that exact type is named in the allow list.".freeze
          },
          data: {
            type: :string, required: false, allow_blank: true,
            description: "Base64 file bytes, or a base64 data URI. Send this with filename when the client can send the bytes."
          }
        }.freeze

        def self.create_upload
          shared = RecordingStudioAttachable::McpCopy.upload_source_fields
          file = RecordingStudioAttachable::McpCopy.upload_file_field
          CREATE_UPLOAD.merge(filename: with_source_description(:filename, shared),
                              data: with_source_description(:data, shared),
                              file: { type: :hash, required: false, allow_blank: true,
                                      description: file.fetch("description"), properties: file.fetch("properties") },
                              **rights_confirmed_contract)
        end

        def self.with_source_description(name, shared)
          CREATE_UPLOAD.fetch(name).merge(description: shared.fetch(name.to_s).fetch("description"))
        end

        def self.rights_confirmed_contract
          field = RecordingStudioAttachable::McpCopy.rights_confirmed_field
          {
            rights_confirmed: {
              type: :boolean, required: false,
              description: field.fetch("description")
            }
          }
        end
        private_class_method :with_source_description, :rights_confirmed_contract
        ATTACH = {
          signed_blob_id: {
            type: :string, required: false, allow_blank: true,
            description: "Signed id from the upload you prepared, after you PUT the file bytes to upload.url. " \
                         "It is bound to this record and the actor that prepared the upload. " \
                         "Send this or attachments, not both."
          },
          name: {
            type: :string, required: false, allow_blank: true,
            description: "Optional display name. When omitted, the name is the uploaded file name without its extension."
          },
          description: {
            type: :string, required: false, allow_blank: true,
            description: "Optional longer text stored on the attachment. Omit it to store none."
          },
          caption: {
            type: :string, required: false, allow_blank: true,
            description: "Optional caption stored on the attachment. Omit it to store none."
          },
          credit: {
            type: :string, required: false, allow_blank: true,
            description: "Optional credit line stored on the attachment. Omit it to store none."
          },
          alt_text: {
            type: :string, required: false, allow_blank: true,
            description: "Optional alt text stored on the attachment. Omit it to store none."
          },
          attachments: {
            type: :array, required: false,
            description: "#{ATTACHMENTS_LEAD}#{RECORD_LIMIT_NOTE}".freeze
          }
        }.freeze
        SLOT = {
          slot: {
            type: :string, required: false, allow_blank: true,
            description: "Slot name when this record declares slots, such as avatar or gallery. " \
                         "Send it on upload, attach, import, and list. Required when slots are declared. " \
                         "Rejected when this record has no slots. A one-file slot replaces the current file."
          }
        }.freeze
        LIST = {
          **SLOT,
          page: {
            type: :integer, required: false,
            description: "Page of active files to return. The first page is 1."
          },
          per_page: {
            type: :integer, required: false,
            description: "How many files to return on this page. The library default is 24 and the cap is 100."
          }
        }.freeze
        IMPORT = {
          url: {
            type: :string, required: true, allow_blank: false,
            description: "Public HTTPS URL of the file to download. The port must be 443 and the address must be public. " \
                         "Public HTTPS hosts are allowed. The host app can limit which hosts imports may use, or turn imports off."
          },
          rights_confirmed: {
            type: :boolean, required: false,
            description: RecordingStudioAttachable::UploadRights::FIELD_DESCRIPTION
          },
          name: {
            type: :string, required: false, allow_blank: true,
            description: "Optional display name. When omitted, the name is the file name from the URL, " \
                         "without its extension."
          },
          description: {
            type: :string, required: false, allow_blank: true,
            description: "Optional longer text stored on the attachment. Omit it to store none."
          }
        }.freeze
      end

      module Text
        LIMITS =
          "Allowed types default to image/* and application/pdf. " \
          "image/* does not include image/svg+xml unless that type is named in the allow list. " \
          "The default size cap is 25 MB. " \
          "A batch can include up to 20 files. " \
          "A parent record can set a tighter type list, size cap, or batch cap. " \
          "An image over 40,000,000 pixels, or over 12,000 pixels on the longest side, is refused."
        SIGNED_FILE_URL =
          "urls.signed_file_url is an absolute storage URL for the original bytes. " \
          "It is signed for the current UTC day: the window starts at that day's UTC midnight and lasts 48 hours, " \
          "so a URL issued during the day stays valid at least until the next UTC midnight. " \
          "GET it with no session cookie."
        ONE_RESULT =
          "id is the new attachment recording id. " \
          "kind is image when the content type starts with image/, and file otherwise. " \
          "name is the attachment name. " \
          "urls.file is the delivery URL for the original file. " \
          "The default rails mode returns the engine file path. " \
          "urls.file_url is that path as an absolute URL when a public host is known. " \
          "Direct mode returns the blob direct URL and does not add urls.file_url. " \
          "#{SIGNED_FILE_URL}".freeze
        ITEM_NOTE =
          "This links the file to the parent as a child attachment. " \
          "On an image section it appears as a gallery image. " \
          "On a file section it appears as a listed file. " \
          "On a parent that holds one attachment, such as a cover, the host's rules decide whether a new file " \
          "replaces the existing one or is refused."
        IMPORT_ITEM_NOTE =
          "This links the file to the parent as a child attachment. " \
          "On an image section it appears as a gallery image. " \
          "On a file section it appears as a listed file. " \
          "On a parent that holds one attachment, the host's rules decide whether a new file " \
          "replaces the existing one or is refused."
        CREATE_UPLOAD_SUMMARY =
          "Get a ticket to upload file bytes. This does not attach the file. " \
          "Pass signed_blob_id to the action that owns this record's image or file."
        CREATE_UPLOAD =
          "An attachment is an uploaded file linked to a record, such as a PDF, an image, or a document. " \
          "Use create_upload to get a ticket for file bytes, then PUT those bytes. " \
          "Pass the returned signed_blob_id to the action that owns this record's image or file. " \
          "Use import_attachment when the file is already at a public web link and you want it attached in that call. " \
          "create_upload does not take url. " \
          "For a direct upload, call create_upload, PUT the bytes to upload.url with upload.headers, " \
          "then pass signed_blob_id to the action that owns this record's image or file. " \
          "When you cannot PUT the bytes, send file or data on create_upload. " \
          "For a file the user attached in ChatGPT, use file. " \
          "For clients that can send bytes, use data plus filename. " \
          "#{RecordingStudioAttachable::McpCopy::FileField::ATTACH_FAIL_URL_FALLBACK} " \
          "Send rights_confirmed true only after the user answers yes to: " \
          "#{RecordingStudioAttachable::UploadRights::QUESTION} " \
          "Never put a local path in data. " \
          "file and data store the bytes and return signed_blob_id. You do not PUT those bytes. " \
          "This call adds nothing to the record. The parent record must already exist. " \
          "If the host app sets a storage limit, the file must fit in the space left. " \
          "Returns signed_blob_id, upload.url, upload.headers, and expires_at. " \
          "signed_blob_id is the id the next image or file action accepts. upload.url is where you PUT the file bytes. " \
          "upload.headers are the headers for that PUT. " \
          "expires_at is the ISO 8601 time when the signed id stops working. " \
          "The signed id uses the attachable_upload purpose. " \
          "It expires after 5 minutes by default. " \
          "It is bound to this record and the caller that called create_upload. " \
          "The signed_blob_id is accepted once, and only while the blob is still unattached. " \
          "The stored bytes are checked and must match content_type. " \
          "#{LIMITS} " \
          "Unattached uploads for this caller on this root record stop at 20 by default.".freeze
        ATTACH_SUMMARY = "Link an uploaded file to this record as an attachment."
        ATTACH =
          "An attachment is an uploaded file linked to a record, such as a PDF, an image, or a document. " \
          "Use the attach action after the create_upload action, once the bytes are stored. " \
          "Use the import_attachment action when the file is already at an HTTPS URL and you do not have the bytes. " \
          "Send one signed_blob_id, or send attachments to link several files in one call. Do not send both. " \
          "#{ITEM_NOTE} The parent record must already exist. " \
          "Call create_upload first. PUT the bytes, or pass file or data on that call when you cannot PUT, " \
          "before you send signed_blob_id. For a public web link, call import_attachment. " \
          "If the host app sets a storage limit, the file must fit in the space left. " \
          "One signed_blob_id returns id, kind, name, urls.file, and urls.signed_file_url. " \
          "attachments returns a list named attachments, and each entry has those same fields. " \
          "#{ONE_RESULT} #{LIMITS}".freeze
        IMPORT_SUMMARY = "Download a public HTTPS file and attach it in one call."
        IMPORT =
          "An attachment is an uploaded file linked to a record, such as a PDF, an image, or a document. " \
          "Use the import_attachment action when the file is already at an HTTPS URL. " \
          "Send rights_confirmed true only after the user answers yes to: " \
          "#{RecordingStudioAttachable::UploadRights::QUESTION} " \
          "Use the create_upload action and then the attach action when you have the bytes. " \
          "This downloads the file and links it to the record. There is no separate upload step and no " \
          "signed_blob_id. #{IMPORT_ITEM_NOTE} The parent record must already exist. " \
          "If the host app sets a storage limit, the file must fit in the space left. " \
          "Public HTTPS hosts are allowed. The host app can limit which hosts imports may use, or turn imports off. " \
          "Returns id, kind, name, urls.file, and urls.signed_file_url. #{ONE_RESULT} " \
          "url must be HTTPS on port 443. Private addresses are refused. #{LIMITS}".freeze
      end
    end
  end
end
