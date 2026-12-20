# frozen_string_literal: true

module RecordingStudioAttachable
  module AttachmentFileButton
    DEFAULT_ADD_LABEL = "Add"
    DEFAULT_CHANGE_LABEL = "Change"
    UPLOAD_MODAL_EMBED = "upload_modal"

    module_function

    def redirect_params(return_to:)
      {
        redirect_mode: "return_to",
        return_to: return_to
      }.compact_blank
    end

    def return_to_from(redirect_params)
      return unless redirect_params[:redirect_mode] == "return_to"

      redirect_params[:return_to]
    end

    def locals(recording:, return_to:, target: nil, # rubocop:disable Metrics/ParameterLists
               add_label: DEFAULT_ADD_LABEL, change_label: DEFAULT_CHANGE_LABEL, presentation: nil, slot: nil)
      slot_name = RecordingStudioAttachable::Slots.normalize_name(slot)
      configuration_locals(recording, slot: slot_name).merge(
        recording: recording, attachment_recording: attachment_recording_for(recording, slot: slot_name),
        return_to: return_to, redirect_params: redirect_params(return_to:), turbo_frame_target: target,
        add_label: add_label, change_label: change_label, presentation: presentation_for(presentation), slot: slot_name
      )
    end

    # nil uses config.upload_presentation. Anything else must be :page or :modal.
    def presentation_for(value)
      configuration = RecordingStudioAttachable.configuration
      return configuration.upload_presentation if value.nil?

      configuration.normalize_upload_presentation(value)
    end

    def upload_modal_id(recording, slot: nil)
      id = "attachable-upload-modal-#{recording.id}"
      token = RecordingStudioAttachable::Slots.normalize_name(slot)
      token ? "#{id}-#{token}" : id
    end

    def upload_modal_frame_id(recording, slot: nil)
      "#{upload_modal_id(recording, slot: slot)}-frame"
    end

    def upload_modal_params(recording, return_to:, slot: nil)
      redirect_params(return_to:).merge(
        embed: UPLOAD_MODAL_EMBED,
        frame_id: upload_modal_frame_id(recording, slot: slot),
        slot: RecordingStudioAttachable::Slots.normalize_name(slot)
      ).compact_blank
    end

    LIMIT_NAMES = %i[
      allowed_content_types max_file_size image_processing_enabled image_processing_max_width
      image_processing_max_height image_processing_quality max_image_pixels max_image_longest_side
    ].freeze

    def configuration_locals(recording, slot: nil)
      LIMIT_NAMES.index_with { |name| configured_option(recording, name, slot: slot) }
    end

    def accept_attribute(allowed_content_types)
      Array(allowed_content_types).join(",")
    end

    def attachment_recording_for(recording, slot: nil)
      return unless recording.respond_to?(:attachments)
      return recording.attachment(slot: slot) if slot.present? && recording.respond_to?(:attachment)

      first_direct_attachment(recording)
    end

    def first_direct_attachment(recording)
      if recording.respond_to?(:recordings_query)
        RecordingStudioAttachable::Queries::ForRecording.new(
          recording: recording,
          scope: :direct
        ).first
      else
        recording.attachments(scope: :direct, per_page: 1).first
      end
    end

    def configured_option(recording, option_name, slot: nil)
      slot_limits(recording, slot).fetch(option_name) do
        RecordingStudioAttachable.configuration.public_send(option_name)
      end
    end

    def slot_limits(recording, slot)
      options = capability_options_for(recording)
      return options if slot.blank?

      RecordingStudioAttachable::Slots.resolve_write(options, slot: slot)[:options]
    end

    def capability_options_for(recording)
      owner_type = recording.recordable_type
      return {} unless defined?(RecordingStudio) && owner_type.present?

      RecordingStudio.capability_options(:attachable, for_type: owner_type) || {}
    end
  end
end
