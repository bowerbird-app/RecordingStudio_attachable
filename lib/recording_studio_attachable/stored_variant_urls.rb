# frozen_string_literal: true

module RecordingStudioAttachable
  # Storage URLs for variants that are already processed. In :direct mode with
  # direct_url_host set, PreviewCache.stable_url returns the unsigned host URL.
  #
  # Pass authorized: true only after the viewer is allowed to view the
  # attachment. Any other value returns nil and does not sign. An unprocessed
  # variant also returns nil so the caller can keep the preview route.
  # The whole list is loaded in one query.
  module StoredVariantUrls
    module_function

    def for(recordings, variant_name, authorized:)
      list = Array(recordings)
      return list.index_with { nil } unless authorized == true

      PreviewRecording::StoredVariant.attach_all!(list)
      list.index_with { |recording| url_for(recording, variant_name) }
    end

    def url_for(recording, variant_name)
      blob = processed_blob(recording, variant_name)
      return if blob.blank?

      PreviewCache.stable_url(blob)
    end

    def processed_blob(recording, variant_name)
      original = original_blob(recording)
      return if original.blank?

      record = matching_variant(original, variant_name)
      image_blob(record)
    end

    def original_blob(recording)
      attachment = attachment_for(recording)
      return if attachment.blank?

      file = attachment.file if attachment.respond_to?(:file)
      variable_blob(file)
    end

    def attachment_for(recording)
      return unless recording.respond_to?(:recordable)

      attachment = recording.recordable
      attachment if attachment.is_a?(Attachment)
    end

    def variable_blob(file)
      return unless file.respond_to?(:attached?) && file.attached?
      return unless file.respond_to?(:variable?) && file.variable?
      return unless file.respond_to?(:blob)

      file.blob
    end

    def matching_variant(blob, variant_name)
      records = loaded_variants(blob)
      return if records.nil?

      digest = variation_digest(blob, variant_name)
      return if digest.blank?

      records.find { |record| record.variation_digest == digest }
    end

    def loaded_variants(blob)
      return unless blob.respond_to?(:variant_records)

      records = blob.variant_records
      return unless records.respond_to?(:loaded?) && records.loaded?

      records
    end

    def variation_digest(blob, variant_name)
      transformations = ImageVariant.transformations(blob, variant_name)
      return if transformations.blank?
      return unless blob.respond_to?(:variant)

      blob.variant(transformations).variation.digest
    end

    def image_blob(record)
      return if record.blank?
      return unless record.respond_to?(:image)

      image = record.image
      return unless image.respond_to?(:attached?) && image.attached?
      return unless image.respond_to?(:blob)

      image.blob.presence
    end

    private_class_method :url_for, :processed_blob, :original_blob, :attachment_for, :variable_blob,
                         :matching_variant, :loaded_variants, :variation_digest, :image_blob
  end
end
