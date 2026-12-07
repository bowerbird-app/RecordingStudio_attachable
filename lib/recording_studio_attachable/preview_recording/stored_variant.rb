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

      def attach_all!(recordings)
        pending = Array(recordings).select { |recording| needs_variant_load?(recording) }
        return if pending.empty?

        ids = pending.filter_map { |recording| recording.recordable_id.presence }.uniq
        return if ids.empty?

        rows = RecordingStudioAttachable::Attachment.connection.select_all(Statement.sql_for(ids)).to_a
        assign_rows!(pending, rows)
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

      def needs_variant_load?(recording)
        return false unless recording.is_a?(ActiveRecord::Base)
        return false if recording.recordable_id.blank?
        return true unless recording.association(:recordable).loaded?

        !variants_loaded?(recording.recordable)
      end

      def variants_loaded?(attachment)
        return false unless attachment.is_a?(RecordingStudioAttachable::Attachment)
        return false unless attachment.association(:file_attachment).loaded?

        file = attachment.file_attachment
        return true if file.nil?
        return false unless file.association(:blob).loaded?
        return true if file.blob.nil?

        file.blob.association(:variant_records).loaded?
      end

      def assign_rows!(recordings, rows)
        grouped = rows.group_by { |row| row["attachment__id"].to_s }
        recordings.each do |recording|
          attachment_rows = grouped[recording.recordable_id.to_s]
          next if attachment_rows.blank?

          assign_recordable!(recording, build(attachment_rows))
        end
      end

      private_class_method :assign_recordable!, :build, :assign_file!, :assign_variants!, :variant_from, :assign!,
                           :model, :slice, :needs_variant_load?, :variants_loaded?, :assign_rows!
    end
  end
end
