# frozen_string_literal: true

module RecordingStudioAttachable
  module SlotDeclaration
    def blob_attributes(blob, name, description, presentation)
      content_type = blob.content_type.to_s
      {
        name: name.presence || default_name_for(blob),
        description: description,
        caption: presentation[:caption],
        credit: presentation[:credit],
        alt_text: presentation[:alt_text],
        attachment_kind: RecordingStudioAttachable.configuration.attachment_kind_for(content_type),
        original_filename: blob.filename.to_s,
        content_type: content_type,
        byte_size: blob.byte_size
      }.merge(UploadRights.attachment_attributes(blob, **presentation.slice(:rights_confirmed_at, :rights_confirmed_by)))
    end

    def default_name_for(blob)
      blob.filename.base.to_s.presence || blob.filename.to_s
    end

    def validation_options_for(presentation)
      supplied = presentation.fetch(:validation_options, {})
      return supplied if supplied.key?(:slots) || supplied.key?(:reject_slot)
      return supplied.merge(slots: presentation[:slots]) if presentation.key?(:slots)

      supplied.merge(reject_slot: true)
    end

    def slot_must_match_declaration
      return reject_undeclared_slot if validation_options[:reject_slot]
      return unless validation_options.key?(:slots)

      require_declared_slot
    end

    def reject_undeclared_slot
      errors.add(:slot, "is not used on this recordable") if slot.present?
    end

    def require_declared_slot
      allowed = RecordingStudioAttachable::Slots.names({ slots: validation_options[:slots] })
      errors.add(:slot, "is required") if slot.blank?
      errors.add(:slot, "is not a declared slot") if slot.present? && !allowed.include?(slot.to_s)
    end

    def content_type_must_be_allowed
      return if content_type.blank?
      return if RecordingStudioAttachable.configuration.allowed_content_type?(
        content_type,
        allowed_content_types: validation_options[:allowed_content_types]
      )

      errors.add(:content_type, RecordingStudioAttachable::Copy.t("errors.content_type_not_allowed", default: "is not allowed"))
    end

    def attachment_kind_must_be_enabled
      return if attachment_kind.blank?
      return if RecordingStudioAttachable.configuration.attachment_kind_enabled?(
        attachment_kind,
        enabled_attachment_kinds: validation_options[:enabled_attachment_kinds]
      )

      errors.add(:attachment_kind, RecordingStudioAttachable::Copy.t("errors.attachment_kind_not_enabled", default: "is not enabled"))
    end
  end

  class Attachment < ApplicationRecord
    include AttachmentUrls
    extend SlotDeclaration
    include SlotDeclaration

    self.table_name = "recording_studio_attachable_attachments"

    attr_writer :validation_options

    has_one_attached :file

    if respond_to?(:recording_studio_recordable)
      recording_studio_recordable(
        label: "Attachment",
        plural_label: "Attachments",
        root: false
      )
    end

    validates :name, :attachment_kind, :original_filename, :content_type, :byte_size, presence: true
    validates :byte_size, numericality: { greater_than_or_equal_to: 0 }
    validate :content_type_must_be_allowed
    validate :attachment_kind_must_be_enabled
    validate :slot_must_match_declaration

    after_commit :enqueue_variant_preprocessing, on: :create

    scope :images, -> { where(attachment_kind: "image") }
    scope :files, -> { where(attachment_kind: "file") }

    class << self
      def build_from_blob(blob:, name: nil, description: nil, **presentation)
        attachment = new(**blob_attributes(blob, name, description, presentation))
        attachment.validation_options = validation_options_for(presentation)
        attachment.slot = presentation[:slot].presence
        assign_root_recording(attachment, presentation[:root_recording])
        attachment.file.attach(blob)
        attachment
      end

      private

      def assign_root_recording(attachment, root_recording)
        return unless root_recording.respond_to?(:id) && root_recording.id.present?

        attachment.root_recording_id = root_recording.id
      end
    end

    def image?
      attachment_kind == "image"
    end

    def previewable?
      return false unless file.attached? && image?

      file.variable? || file.blob.image?
    end

    def preview_target_named(name)
      return unless previewable? && variants_allowed?

      return variant_named(name) if file.variable?

      file
    rescue ArgumentError
      nil
    end

    def variant_named(name)
      transformations = RecordingStudioAttachable::ImageVariant.transformations(file.blob, name)
      raise ArgumentError, "Unknown image variant: #{name}" if transformations.blank?

      file.variant(transformations)
    end

    private

    def validation_options
      @validation_options ||= {}
    end
  end
end
