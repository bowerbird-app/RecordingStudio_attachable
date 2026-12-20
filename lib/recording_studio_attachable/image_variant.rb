# frozen_string_literal: true

require_relative "animated_gif"

module RecordingStudioAttachable
  # Named variant transformations for one blob.
  # Default copies are WebP. An animated GIF stays a GIF and keeps every frame.
  # A square crop cannot keep those frames, so that copy uses the same pixel
  # limit and the page crops it. A host format other than WebP is left alone.
  module ImageVariant
    module_function

    def transformations(blob, name)
      configured = RecordingStudioAttachable.configuration.image_variant(name)
      return configured if configured.blank?
      return configured unless animated_gif_copy?(blob, configured)

      animated_gif_transformations(configured)
    end

    def animated_gif_copy?(blob, configured)
      webp?(configured) && AnimatedGif.animated?(blob)
    end

    def webp?(configured)
      configured[:format].to_s.downcase == "webp"
    end

    def animated_gif_transformations(configured)
      result = configured.merge(format: :gif, loader: all_frames(configured[:loader]))
      fill = result.delete(:resize_to_fill)
      result[:resize_to_limit] = fill if fill
      result
    end

    def all_frames(loader)
      options = loader.respond_to?(:to_h) ? loader.to_h.symbolize_keys : {}
      options.merge(n: -1)
    end
  end
end
