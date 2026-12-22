# frozen_string_literal: true

module RecordingStudioAttachable
  # Visible label for an image in the collection editor. Stored name and
  # original_filename stay untouched. A caption wins. A name someone typed
  # wins over the filename the upload assigned. Otherwise the label is "Image".
  module AttachmentImageTitle
    module_function

    def for(attachment)
      return file_title(attachment) unless image?(attachment)

      caption = text(read(attachment, :caption))
      return caption if caption

      name = text(read(attachment, :name))
      return name if name.present? && !default_filename?(attachment, name)

      fallback
    end

    def file_title(attachment)
      text(read(attachment, :name)) || text(read(attachment, :original_filename)) || fallback
    end

    def fallback
      Copy.t("collection.image_fallback_title", default: "Image")
    end

    def image?(attachment)
      return attachment.image? if attachment.respond_to?(:image?)

      kind = text(read(attachment, :attachment_kind))
      return kind == "image" if kind

      content_type(attachment).start_with?("image/")
    end

    def default_filename?(attachment, name)
      base = File.basename(read(attachment, :original_filename).to_s, ".*").strip
      base.present? && name == base
    end

    def content_type(attachment)
      read(attachment, :content_type).to_s.split(";").first.to_s.strip.downcase
    end

    def read(attachment, method_name)
      return unless attachment.respond_to?(method_name)

      attachment.public_send(method_name)
    end

    def text(value)
      value.to_s.strip.presence
    end
  end
end
