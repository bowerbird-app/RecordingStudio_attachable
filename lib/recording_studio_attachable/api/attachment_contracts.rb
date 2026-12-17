# frozen_string_literal: true

require_relative "attachment_copy"

module RecordingStudioAttachable
  module Api
    module AttachmentContracts
      ATTACHMENT_ONE_SCHEMA = AttachmentCopy::Schemas::ONE
      ATTACHMENT_MANY_SCHEMA = AttachmentCopy::Schemas::MANY
      CREATE_UPLOAD_TICKET_SCHEMA = AttachmentCopy::Schemas::TICKET

      module_function

      def create_upload
        { reject_unknown: false, fields: AttachmentCopy::Fields.create_upload.merge(AttachmentCopy::Fields::SLOT) }
      end

      def attach
        { reject_unknown: false, fields: AttachmentCopy::Fields::ATTACH.merge(AttachmentCopy::Fields::SLOT) }
      end

      def import_attachment
        { reject_unknown: false, fields: AttachmentCopy::Fields::IMPORT.merge(AttachmentCopy::Fields::SLOT) }
      end

      def list_attachments
        { reject_unknown: false, fields: AttachmentCopy::Fields::LIST }
      end
    end
  end
end
