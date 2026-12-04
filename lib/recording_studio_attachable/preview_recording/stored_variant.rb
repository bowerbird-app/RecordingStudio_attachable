# frozen_string_literal: true

module RecordingStudioAttachable
  module PreviewRecording
    # The attachment, original blob, and variant images in one statement.
    module StoredVariant
      FILE_TYPE = "RecordingStudioAttachable::Attachment"
      IMAGE_TYPE = "ActiveStorage::VariantRecord"

      module_function

      def attach!(recording)
        return unless recording.is_a?(ActiveRecord::Base)
        return if recording.recordable_id.blank?

        rows = RecordingStudioAttachable::Attachment.connection.select_all(Statement.sql(recording.recordable_id)).to_a
        return if rows.empty?

        assign_recordable!(recording, build(rows))
      end

      def assign_recordable!(recording, attachment)
        association = recording.association(:recordable)
        association.target = attachment
        association.loaded!
      end

      def build(rows)
        attachment = model(RecordingStudioAttachable::Attachment, rows.first, "attachment")
        file_attachment = model(ActiveStorage::Attachment, rows.first, "file_attachment")
        blob = model(ActiveStorage::Blob, rows.first, "blob")
        assign_file!(attachment, file_attachment, blob)
        assign_variants!(blob, rows)
        attachment
      end

      def assign_file!(attachment, file_attachment, blob)
        assign!(attachment, :file_attachment, file_attachment)
        assign!(attachment, :file_blob, blob)
        assign!(file_attachment, :blob, blob) if file_attachment && blob
      end

      def assign_variants!(blob, rows)
        return unless blob

        variants = rows.filter_map { |row| variant_from(row) }.uniq(&:id)
        assign!(blob, :variant_records, variants)
      end

      def variant_from(row)
        variant = model(ActiveStorage::VariantRecord, row, "variant")
        return unless variant

        image_attachment = model(ActiveStorage::Attachment, row, "image_attachment")
        image_blob = model(ActiveStorage::Blob, row, "image_blob")
        assign!(variant, :image_attachment, image_attachment)
        assign!(variant, :image_blob, image_blob)
        assign!(image_attachment, :blob, image_blob) if image_attachment && image_blob
        variant
      end

      def assign!(record, name, target)
        return unless record.respond_to?(:association)

        association = record.association(name)
        association.target = target
        association.loaded!
      end

      def model(klass, row, prefix)
        attributes = slice(row, prefix)
        return if attributes["id"].blank?

        klass.instantiate(attributes.slice(*klass.column_names))
      end

      def slice(row, prefix)
        marker = "#{prefix}__"
        row.each_with_object({}) do |(key, value), attributes|
          next unless key.start_with?(marker)

          attributes[key.delete_prefix(marker)] = value
        end
      end

      private_class_method :assign_recordable!, :build, :assign_file!, :assign_variants!, :variant_from, :assign!,
                           :model, :slice
    end
  end
end
