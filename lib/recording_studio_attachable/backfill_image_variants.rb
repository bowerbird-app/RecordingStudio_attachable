# frozen_string_literal: true

module RecordingStudioAttachable
  # Enqueues PreprocessVariantsJob for every stored image attachment so the
  # current named copies, including WebP, are built. Safe to run again.
  class BackfillImageVariants
    def self.call
      new.call
    end

    def call
      image_attachments.find_each do |attachment|
        PreprocessVariantsJob.perform_later(attachment.id)
      end
    end

    private

    def image_attachments
      Attachment.joins(:file_attachment).where(attachment_kind: "image")
    end
  end
end
