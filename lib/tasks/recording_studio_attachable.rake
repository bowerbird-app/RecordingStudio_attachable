# frozen_string_literal: true

namespace :recording_studio_attachable do
  desc "Analyze image blobs missing width or height, then enqueue PreprocessVariantsJob"
  task backfill_image_dimensions: :environment do
    RecordingStudioAttachable::BackfillImageDimensions.call
  end
end
