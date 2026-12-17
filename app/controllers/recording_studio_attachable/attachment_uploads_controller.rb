# frozen_string_literal: true

module RecordingStudioAttachable
  class AttachmentUploadsController < ApplicationController # rubocop:disable Metrics/ClassLength
    def new
      @recording = find_recording
      capability_options = capability_options_for(@recording)
      resolved = RecordingStudioAttachable::Slots.resolve_write(capability_options, slot: params[:slot])
      @slot = resolved[:slot]
      @upload_redirect_params = attachment_redirect_params(fallback_return_to: request.referer)

      authorize_attachment_action!(:upload, @recording, capability_options: capability_options)
      assign_upload_limits(resolved)
      @upload_providers = configured_upload_providers(@recording)
      @create_path = recording_attachment_imports_path(@recording, @upload_redirect_params.merge(slot: @slot).compact)
      @upload_modal = upload_modal_request?
      @upload_frame_id = upload_modal_frame_id if @upload_modal
      render layout: false if @upload_modal
    rescue ArgumentError => e
      redirect_to recording_attachments_path(@recording), alert: e.message
    end

    def create
      @recording = find_recording
      capability_options = capability_options_for(@recording)

      authorize_attachment_action!(:upload, @recording, capability_options: capability_options)
      result = RecordingStudioAttachable::Services::RecordAttachmentUploads.call(
        parent_recording: @recording,
        actor: current_attachable_actor,
        impersonator: current_attachable_impersonator,
        attachments: attachment_payloads,
        slot: params[:slot]
      )

      respond_to do |format|
        format.html do
          if result.success?
            redirect_to resolved_attachment_redirect_path(@recording),
                        notice: Copy.t(
                          "flashes.uploaded_count",
                          count: result.value.size,
                          default: "Uploaded #{result.value.size} #{'attachment'.pluralize(result.value.size)}."
                        )
          else
            redirect_to recording_attachment_upload_path(@recording, attachment_redirect_params), alert: result.error
          end
        end
        format.json do
          if result.success?
            render json: {
              attachments: Array(result.value).map { |recording| attachment_json(recording) },
              redirect_path: resolved_attachment_redirect_path(@recording)
            }, status: :created
          else
            render json: { error: result.error, errors: result.errors }, status: :unprocessable_content
          end
        end
      end
    end

    private

    # The upload modal loads this action into a lazy turbo frame. That request
    # only needs the uploader, wrapped in the frame that asked for it.
    def assign_upload_limits(resolved)
      limits = resolved[:options]
      @allowed_content_types = limit_option(limits, :allowed_content_types)
      @max_file_size = limit_option(limits, :max_file_size)
      @max_file_count = resolved[:cardinality] == :one ? 1 : limit_option(limits, :max_file_count)
      @image_processing_enabled = limit_option(limits, :image_processing_enabled)
      @image_processing_max_width = limit_option(limits, :image_processing_max_width)
      @image_processing_max_height = limit_option(limits, :image_processing_max_height)
      @image_processing_quality = limit_option(limits, :image_processing_quality)
      @max_image_pixels = limit_option(limits, :max_image_pixels)
      @max_image_longest_side = limit_option(limits, :max_image_longest_side)
      @image_too_large_message = image_too_large_message
    end

    def limit_option(limits, name)
      limits.fetch(name) { RecordingStudioAttachable.configuration.public_send(name) }
    end

    def upload_modal_request?
      params[:embed].to_s == RecordingStudioAttachable::AttachmentFileButton::UPLOAD_MODAL_EMBED
    end

    def upload_modal_frame_id
      frame_id = params[:frame_id].to_s
      return frame_id if frame_id.match?(/\A[A-Za-z][\w-]{0,127}\z/)

      RecordingStudioAttachable::AttachmentFileButton.upload_modal_frame_id(@recording)
    end

    def attachment_payloads
      permitted = params.permit(
        attachments: %i[signed_blob_id name description],
        attachment_upload: { attachments: %i[signed_blob_id name description] }
      )
      attachments = permitted[:attachments].presence || permitted.dig(:attachment_upload, :attachments) || []

      Array(attachments).map do |attachment|
        attachment.to_h.symbolize_keys
      end
    end

    def attachment_json(recording)
      attachment = recording.recordable
      insert_url = authorized_attachment_file_path(recording)

      {
        id: recording.id,
        name: attachment.name,
        description: attachment.description,
        content_type: attachment.content_type,
        byte_size: attachment.byte_size,
        attachment_kind: attachment.attachment_kind,
        thumbnail_url: authorized_attachment_preview_or_file_path(recording, :square_small),
        insert_url: insert_url,
        variant_urls: authorized_attachment_inline_variant_urls(recording),
        alt: attachment.name,
        show_path: attachment_path(recording)
      }
    end
  end
end
