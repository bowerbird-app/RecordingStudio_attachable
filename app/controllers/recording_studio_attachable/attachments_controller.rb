# frozen_string_literal: true

module RecordingStudioAttachable
  class AttachmentsController < ApplicationController
    include AttachmentFileButtonResponses

    skip_before_action :authenticate_user!, only: %i[file download preview], raise: false

    def show
      @attachment_recording = find_attachment_recording
      authorize_attachment_owner_action!(:view, @attachment_recording)

      @attachment = @attachment_recording.recordable
      limits = replacement_limits(@attachment_recording, @attachment)
      @replace_allowed_content_types = limits.fetch(:allowed_content_types)
      @replace_max_file_size = limits.fetch(:max_file_size)
      @image_processing_enabled = limits.fetch(:image_processing_enabled)
      @image_processing_max_width = limits.fetch(:image_processing_max_width)
      @image_processing_max_height = limits.fetch(:image_processing_max_height)
      @image_processing_quality = limits.fetch(:image_processing_quality)
      @max_image_pixels = limits.fetch(:max_image_pixels)
      @max_image_longest_side = limits.fetch(:max_image_longest_side)
      @image_too_large_message = image_too_large_message
      @place_labels = RecordingStudioAttachable.configuration.attachment_place_labels_for(@attachment_recording)
    end

    def update
      @attachment_recording = find_attachment_recording
      authorize_attachment_owner_action!(:revise, @attachment_recording)

      result = if attachment_params[:signed_blob_id].present?
                 RecordingStudioAttachable::Services::ReplaceAttachmentFile.call(
                   attachment_recording: @attachment_recording,
                   actor: current_attachable_actor,
                   impersonator: current_attachable_impersonator,
                   signed_blob_id: attachment_params[:signed_blob_id],
                   name: attachment_params[:name],
                   description: attachment_params[:description],
                   slot: params[:slot]
                 )
               else
                 RecordingStudioAttachable::Services::ReviseAttachmentMetadata.call(
                   attachment_recording: @attachment_recording,
                   actor: current_attachable_actor,
                   impersonator: current_attachable_impersonator,
                   name: attachment_params[:name],
                   description: attachment_params[:description],
                   caption: attachment_params[:caption],
                   credit: attachment_params[:credit],
                   alt_text: attachment_params[:alt_text]
                 )
               end

      redirect_params = attachment_navigation_params
      file_replacement = attachment_params[:signed_blob_id].present?
      parent_return_to = AttachmentFileButton.return_to_from(redirect_params)

      if result.success?
        redirect_to success_path_for(result.value, file_replacement, parent_return_to, redirect_params),
                    status: :see_other,
                    notice: success_notice_for(file_replacement, parent_return_to)
      else
        redirect_to failure_path_for(@attachment_recording, file_replacement, parent_return_to, redirect_params),
                    status: :see_other,
                    alert: result.error
      end
    end

    def download
      @attachment_recording = find_attachment_recording
      authorize_attachment_owner_action!(:download, @attachment_recording)

      send_attachment_data(@attachment_recording, disposition: :attachment)
    end

    def file
      @attachment_recording = find_attachment_recording
      authorize_attachment_owner_action!(:view, @attachment_recording)
      return if file_fresh?

      send_attachment_data(@attachment_recording, disposition: :inline)
    end

    def preview
      @attachment_recording = PreviewRecording.load(params[:id])
      @preview_public = permit_preview!(@attachment_recording)
      PreviewRecording.preload_stored_variant!(@attachment_recording)

      attachment = @attachment_recording.recordable
      blob = stored_variant_blob(attachment)
      if blob.present?
        serve_ready_preview(blob)
        return
      end

      preview_target = attachment.preview_target_named(params[:variant_name])
      if preview_target.blank?
        no_store
        head :not_found
        return
      end

      send_preview_data(attachment, preview_target)
    end

    private

    def replacement_limits(recording, attachment)
      names = %i[
        allowed_content_types max_file_size image_processing_enabled image_processing_max_width
        image_processing_max_height image_processing_quality max_image_pixels max_image_longest_side
      ]
      slot = attachment.respond_to?(:slot) ? attachment.slot.presence : nil
      return names.index_with { |name| configured_attachable_option(recording, name) } if slot.blank?

      limits = RecordingStudioAttachable::Slots.resolve_write(capability_options_for(recording), slot: slot)[:options]
      names.index_with { |name| limits.fetch(name) { RecordingStudioAttachable.configuration.public_send(name) } }
    end

    def attachment_params
      params.expect(attachment: %i[name description caption credit alt_text signed_blob_id])
    end

    def send_attachment_data(attachment_recording, disposition:)
      attachment = attachment_recording.recordable
      send_blob(attachment.file, filename: attachment.original_filename, type: attachment.content_type, disposition: disposition)
    end

    def serve_ready_preview(blob)
      return if preview_fresh?(blob, signed_url: true)

      redirect_to ready_variant_storage_url(blob), allow_other_host: true
    end

    def ready_variant_storage_url(blob)
      ActiveStorage::Current.url_options = { protocol: request.protocol, host: request.host, port: request.port }
      PreviewCache.stable_url(blob)
    end

    def file_fresh?
      blob = PreviewCache.blob_for(@attachment_recording.recordable.file)
      return false if blob.blank?

      fresh_when(
        strong_etag: PreviewCache.validator(blob, signed_url: false),
        last_modified: PreviewCache.last_modified(blob, signed_url: false),
        public: preview_public?,
        cache_control: { max_age: PreviewCache::PERIOD },
        template: false
      )
      performed?
    end

    def preview_fresh?(blob, signed_url:)
      fresh_when(
        strong_etag: PreviewCache.validator(blob, signed_url: signed_url),
        last_modified: PreviewCache.last_modified(blob, signed_url: signed_url),
        public: preview_public?,
        cache_control: { max_age: preview_cache_max_age(signed_url) }
      )
      performed?
    end

    def preview_cache_max_age(signed_url)
      return PreviewCache.redirect_max_age if signed_url

      PreviewCache::PERIOD
    end

    def permit_preview!(recording)
      RecordingStudioAttachable::Authorization.authorize_preview!(
        recording: recording,
        actor: current_attachable_actor,
        capability_options: capability_options_for(recording)
      ).public_cache
    end

    def preview_public?
      return @preview_public if defined?(@preview_public)

      @preview_public = PreviewCache.publicly_visible?(@attachment_recording)
    end

    def stored_variant_blob(attachment)
      original = variable_original_blob(attachment)
      return if original.blank?

      record = stored_variant_record(original)
      return if record.blank?

      ready_stored_blob(record.image)
    end

    def variable_original_blob(attachment)
      file = attachment.file if attachment.respond_to?(:file)
      return unless variable_file?(file)

      original = file.blob
      original if original.respond_to?(:variant_records)
    end

    def variable_file?(file)
      file.respond_to?(:attached?) && file.attached? &&
        file.respond_to?(:variable?) && file.variable? &&
        file.respond_to?(:blob)
    end

    def stored_variant_record(original)
      transformations = ImageVariant.transformations(original, params[:variant_name])
      return if transformations.blank?
      return unless original.respond_to?(:variant)

      digest = original.variant(transformations).variation.digest
      records = original.variant_records
      if records.respond_to?(:loaded?) && records.loaded?
        records.find { |record| record.variation_digest == digest }
      else
        records.find_by(variation_digest: digest)
      end
    end

    def ready_stored_blob(image)
      return unless image.respond_to?(:attached?) && image.attached?

      stored = image.blob
      return if stored.blank?

      stored
    end

    def send_preview_data(attachment, preview_target)
      body = if attachment.file.variable?
               Services::EnsureImageVariant.call(variant: preview_target)
             else
               attachment.file
             end
      if body.blank?
        no_store
        head :not_found
        return
      end

      blob = PreviewCache.blob_for(body)
      return if blob && preview_fresh?(blob, signed_url: false)

      send_blob(
        body,
        filename: preview_filename(attachment, body),
        type: preview_content_type(attachment, body),
        disposition: :inline
      )
    end

    def preview_content_type(attachment, body)
      type = body.image.blob.content_type if body.respond_to?(:image) && body.image&.blob
      type.presence || attachment.content_type
    end

    def preview_filename(attachment, body)
      blob = body.image.blob if body.respond_to?(:image) && body.image&.blob
      name = blob.filename.to_s if blob.respond_to?(:filename)
      name.presence || attachment.original_filename
    end

    def send_blob(blob, filename:, type:, disposition:)
      response.headers["Content-Type"] = type.to_s
      response.headers["Content-Disposition"] = file_disposition(filename, disposition, type)
      response.headers["Content-Security-Policy"] = "sandbox"
      response.headers["X-Content-Type-Options"] = "nosniff"
      self.response_body = StreamedFile.new(blob)
    end

    def file_disposition(filename, disposition, type)
      ActionDispatch::Http::ContentDisposition.format(
        disposition: DirectUpload.delivery_disposition(disposition, type).to_s,
        filename: filename
      )
    end
  end

  class StreamedFile
    def initialize(blob)
      @blob = blob
    end

    def each(&)
      @blob.download(&)
    end

    def body
      chunks = []
      each { |chunk| chunks << chunk.to_s }
      chunks.join
    end
  end
end
