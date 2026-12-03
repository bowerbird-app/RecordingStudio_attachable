# frozen_string_literal: true

module RecordingStudioAttachable
  # Enqueues variant preprocessing when an existing attachment's file changes.
  module AttachmentFileChanges
    extend ActiveSupport::Concern

    included do
      before_save :remember_file_blob_before_save
      after_commit :enqueue_variant_preprocessing_when_file_changes, on: :update
      after_commit :forget_file_blob_before_save, on: %i[create update]
      after_rollback :forget_file_blob_before_save
    end

    private

    def remember_file_blob_before_save
      return if @file_blob_before_save_captured

      @file_blob_before_save_captured = true
      @file_blob_id_before_save = file_attachment&.blob_id
      @variant_preprocessing_enqueued = false
      @variants_allowed_known = false
      @image_measurement_enqueued = false
    end

    def enqueue_variant_preprocessing_when_file_changes
      blob_id = file_attachment&.blob_id
      return if @variant_preprocessing_enqueued || blob_id.blank? || blob_id == @file_blob_id_before_save

      enqueue_variant_preprocessing
    end

    def forget_file_blob_before_save
      @file_blob_before_save_captured = false
      @file_blob_id_before_save = nil
    end
  end
end
