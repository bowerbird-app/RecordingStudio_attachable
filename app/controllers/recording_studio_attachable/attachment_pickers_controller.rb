# frozen_string_literal: true

module RecordingStudioAttachable
  class AttachmentPickersController < ApplicationController
    def index
      @recording = find_recording
      capability_options = capability_options_for(@recording)

      authorize_attachment_action!(:view, @recording, capability_options: capability_options)

      attachment_query = RecordingStudioAttachable::Queries::ForRecording.new(
        recording: @recording,
        scope: params[:scope],
        kind: :images,
        include_trashed: false,
        search: params[:q],
        page: params[:page],
        per_page: params[:per_page]
      )

      attachments = attachment_query.call.to_a
      prepare_stored_variant_urls(attachments, :square_small)

      render json: {
        items: attachments.map { |recording| picker_item(recording) },
        pagination: {
          current_page: attachment_query.current_page,
          total_pages: attachment_query.total_pages,
          next_page: (attachment_query.next_page? ? attachment_query.current_page + 1 : nil)
        }
      }
    end

    private

    def picker_item(recording)
      attachment = attachment_json(recording)

      {
        id: attachment[:id],
        kind: "image",
        name: attachment[:name],
        label: attachment[:name],
        title: attachment[:name],
        content_type: attachment[:content_type],
        byte_size: attachment[:byte_size],
        thumbnail_url: attachment[:thumbnail_url],
        description: attachment[:description],
        payload: attachment
      }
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
        thumbnail_url: stored_attachment_variant_url(recording, :square_small) ||
          authorized_attachment_preview_or_file_path(recording, :square_small),
        insert_url: insert_url,
        variant_urls: authorized_attachment_inline_variant_urls(recording),
        alt: attachment.name,
        show_path: attachment_path(recording)
      }
    end
  end
end
