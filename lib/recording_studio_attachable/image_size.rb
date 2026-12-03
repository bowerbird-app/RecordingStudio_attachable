# frozen_string_literal: true

require_relative "image_header"

module RecordingStudioAttachable
  # Width and height for a blob. Analyzed metadata is enough, so the file is
  # not read. Otherwise PNG, GIF, and JPEG sizes come from a ranged header
  # read. Vips is the fallback for a format this header reader does not know,
  # and it reads the header with sequential access.
  module ImageSize
    HEADER_BYTES = 1_048_576

    module_function

    def for(blob)
      from_metadata(blob) || from_container(blob) || from_vips(blob)
    end

    def from_metadata(blob)
      meta = analyzed_metadata(blob)
      return unless meta

      ImageHeader.pair(meta["width"] || meta[:width], meta["height"] || meta[:height])
    end

    def analyzed_metadata(blob)
      return unless blob.respond_to?(:metadata)
      return if blob.respond_to?(:analyzed?) && !blob.analyzed?

      meta = blob.metadata
      meta if meta.respond_to?(:[])
    end

    def from_vips(blob)
      library = vips_library
      return unless library && blob.respond_to?(:open)

      blob.open { |file| vips_size(library, file) }
    rescue *vips_read_errors
      nil
    end

    def from_container(blob)
      ImageHeader.dimensions(header_bytes(blob))
    end

    def vips_size(library, file)
      return unless file.respond_to?(:path) && file.path.present?

      image = library::Image.new_from_file(file.path, access: :sequential)
      ImageHeader.pair(image.width, image.height)
    end

    def header_bytes(blob)
      return unless blob.respond_to?(:service) && blob.respond_to?(:key)

      service = blob.service
      key = blob.key
      return unless service.respond_to?(:download_chunk) && key.present?

      service.download_chunk(key, 0...HEADER_BYTES)
    end

    def vips_library
      require "vips"
      Vips
    rescue LoadError
      nil
    end

    def vips_read_errors
      errors = [LoadError]
      errors << Vips::Error if defined?(Vips::Error)
      errors
    end
  end
end
