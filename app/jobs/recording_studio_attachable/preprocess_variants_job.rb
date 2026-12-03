# frozen_string_literal: true

module RecordingStudioAttachable
  class PreprocessVariantsJob < ActiveJob::Base
    queue_as :default

    def perform(attachment_id)
      attachment = Attachment.find_by(id: attachment_id)
      return unless preprocessable?(attachment)

      RecordingStudioAttachable.configuration.preprocessed_variants.each do |variant_name|
        transformations = RecordingStudioAttachable.configuration.image_variant(variant_name)
        next if transformations.blank?

        Services::EnsureImageVariant.call(variant: attachment.file.variant(transformations))
      end
    end

    private

    def preprocessable?(attachment)
      return false if attachment.blank?
      return false unless attachment.file.attached?
      return false unless attachment.file.variable?
      return false if image_over_cap?(attachment)

      true
    end

    def image_over_cap?(attachment)
      file = attachment.file
      return false unless file.respond_to?(:blob)

      blob = file.blob
      return false if blob.blank?

      ImageLimits.over_cap?(blob)
    end
  end
end
