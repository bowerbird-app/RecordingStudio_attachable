# frozen_string_literal: true

module RecordingStudioAttachable
  # Measures image blobs that have no stored width or height, then enqueues
  # variant preprocessing for the attachment that holds each one.
  class BackfillImageDimensions
    def self.call
      new.call
    end

    def call
      image_blobs.find_each do |blob|
        next unless ImageLimits.raster_image?(blob)
        next if dimensions_stored?(blob)

        blob.analyze
        enqueue_preprocessing(blob)
      end
    end

    private

    def image_blobs
      ActiveStorage::Blob.where("content_type LIKE ?", "image/%")
    end

    def dimensions_stored?(blob)
      meta = blob.metadata if blob.respond_to?(:metadata)
      return false unless meta.respond_to?(:[])

      ImageHeader.pair(meta["width"] || meta[:width], meta["height"] || meta[:height])
    end

    def enqueue_preprocessing(blob)
      ActiveStorage::Attachment.where(
        blob_id: blob.id,
        record_type: Attachment.name,
        name: "file"
      ).find_each do |link|
        PreprocessVariantsJob.perform_later(link.record_id)
      end
    end
  end
end
