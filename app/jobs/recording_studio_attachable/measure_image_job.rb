# frozen_string_literal: true

module RecordingStudioAttachable
  class MeasureImageJob < ActiveJob::Base
    queue_as :default

    def perform(attachment_id)
      attachment = Attachment.find_by(id: attachment_id)
      return if attachment.blank?
      return unless attachment.file.attached?

      blob = attachment.file.blob
      return unless ImageLimits.raster_image?(blob)
      return if ImageSize.from_metadata(blob)

      blob.analyze
    end
  end
end
