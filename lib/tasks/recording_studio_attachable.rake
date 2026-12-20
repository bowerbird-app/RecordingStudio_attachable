# frozen_string_literal: true

namespace :recording_studio_attachable do
  desc "Analyze image blobs missing width or height, then enqueue PreprocessVariantsJob"
  task backfill_image_dimensions: :environment do
    RecordingStudioAttachable::BackfillImageDimensions.call
  end

  desc "Enqueue PreprocessVariantsJob for stored image attachments so current copies, including WebP, are built"
  task backfill_image_variants: :environment do
    RecordingStudioAttachable::BackfillImageVariants.call
  end
end
