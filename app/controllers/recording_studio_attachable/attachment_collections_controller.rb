# frozen_string_literal: true

module RecordingStudioAttachable
  class AttachmentCollectionsController < ApplicationController
    def update
      recording = find_recording
      authorize_attachment_action!(:revise, recording, capability_options: capability_options_for(recording))
      result = revise_collection(recording)
      return render_slide_save(result) if stay_on_slide?
      return render_modal_save(result) if collection_modal_id

      redirect_to collection_destination(recording), **collection_flash(result)
    end

    private

    def revise_collection(recording)
      Services::ReviseAttachmentCollection.call(
        recording: recording,
        params: AttachmentCollection.permit(params),
        actor: current_attachable_actor,
        impersonator: current_attachable_impersonator
      )
    end

    def collection_destination(recording)
      AttachmentFileButton.return_to_from(attachment_redirect_params).presence || recording_attachments_path(recording)
    end

    def collection_flash(result)
      return { status: :see_other, notice: Copy.t("flashes.saved", default: "Saved.") } if result.success?

      { status: :see_other, alert: result.error }
    end

    def stay_on_slide?
      params[:stay] == "slide" && request.xhr? && request.format.json?
    end

    def collection_modal_id
      @collection_modal_id ||= FlatPackModal.id_from(params: params, headers: request.headers)
    end

    def render_modal_save(result)
      unless result.success?
        head :unprocessable_entity
        return
      end

      render body: turbo_stream.flat_pack_modal_close(
        collection_modal_id,
        toast: collection_modal_toast
      ), content_type: "text/vnd.turbo-stream.html"
    end

    def collection_modal_toast
      return unless collection_modal_toast?

      { text: Copy.t("flashes.saved", default: "Saved."), style: :success }
    end

    def collection_modal_toast?
      return true unless params.key?(:modal_toast)

      ActiveModel::Type::Boolean.new.cast(params[:modal_toast])
    end

    def render_slide_save(result)
      if result.success?
        render json: { saved: true }, status: :ok
        return
      end

      render json: {
        saved: false,
        error: result.error.presence || Copy.t("flashes.could_not_save", default: "Could not save.")
      }, status: :unprocessable_entity
    end
  end
end
