# frozen_string_literal: true

module RecordingStudioAttachable
  module PreviewRecording
    module StoredVariant
      # Column list and joins for the one-statement variant load.
      module Statement
        module_function

        def sql(attachment_id)
          quoted = RecordingStudioAttachable::Attachment.connection.quote(attachment_id)
          "SELECT #{columns} #{joins} WHERE attachments.id = #{quoted}"
        end

        def sql_for(ids)
          quoted_ids = ids.map { |id| quote(id) }.join(", ")
          "SELECT #{columns} #{joins} WHERE attachments.id IN (#{quoted_ids})"
        end

        def joins
          "FROM recording_studio_attachable_attachments attachments #{file_joins} #{image_joins}"
        end

        def file_joins
          type = quote(StoredVariant::FILE_TYPE)
          <<~SQL.squish
            LEFT OUTER JOIN active_storage_attachments file_attachments
              ON file_attachments.record_type = #{type}
             AND file_attachments.record_id = attachments.id AND file_attachments.name = 'file'
            LEFT OUTER JOIN active_storage_blobs blobs ON blobs.id = file_attachments.blob_id
            LEFT OUTER JOIN active_storage_variant_records variants ON variants.blob_id = blobs.id
          SQL
        end

        def image_joins
          type = quote(StoredVariant::IMAGE_TYPE)
          <<~SQL.squish
            LEFT OUTER JOIN active_storage_attachments image_attachments
              ON image_attachments.record_type = #{type}
             AND image_attachments.record_id = variants.id AND image_attachments.name = 'image'
            LEFT OUTER JOIN active_storage_blobs image_blobs ON image_blobs.id = image_attachments.blob_id
          SQL
        end

        def columns
          [
            list(RecordingStudioAttachable::Attachment, "attachments", "attachment"),
            list(ActiveStorage::Attachment, "file_attachments", "file_attachment"),
            list(ActiveStorage::Blob, "blobs", "blob"),
            list(ActiveStorage::VariantRecord, "variants", "variant"),
            list(ActiveStorage::Attachment, "image_attachments", "image_attachment"),
            list(ActiveStorage::Blob, "image_blobs", "image_blob")
          ].join(", ")
        end

        def list(klass, table, prefix)
          klass.column_names.map { |column| "#{table}.#{column} AS #{prefix}__#{column}" }.join(", ")
        end

        def quote(value)
          RecordingStudioAttachable::Attachment.connection.quote(value)
        end
        private_class_method :joins, :file_joins, :image_joins, :columns, :list, :quote
      end
    end
  end
end
