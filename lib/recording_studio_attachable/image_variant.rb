# frozen_string_literal: true

require "delegate"
require_relative "animated_gif"
require_relative "animated_square_crop"

module RecordingStudioAttachable
  # Named variant transformations for one blob.
  # Default copies are WebP. An animated GIF stays animated and is saved as WebP.
  # A host format other than WebP is left alone.
  module ImageVariant
    module_function

    def transformations(blob, name)
      configured = RecordingStudioAttachable.configuration.image_variant(name)
      return configured if configured.blank?
      return configured unless animated_webp?(blob, configured)

      configured.merge(loader: all_frames(configured[:loader]))
    end

    def variant(file, name)
      transformations = transformations(file.blob, name)
      raise ArgumentError, "Unknown image variant: #{name}" if transformations.blank?

      wrap(file.variant(transformations))
    end

    def wrap(variant)
      return variant unless variant.respond_to?(:blob) && variant.respond_to?(:variation)
      return variant unless AnimatedSquareCrop.apply?(variant.blob, variant.variation.transformations)

      BuiltCopy.new(variant)
    end

    def animated_webp?(blob, configured)
      webp?(configured) && AnimatedGif.animated?(blob)
    end

    def webp?(configured)
      configured[:format].to_s.downcase == "webp"
    end

    def all_frames(loader)
      options = loader.respond_to?(:to_h) ? loader.to_h.symbolize_keys : {}
      options.merge(n: -1)
    end

    class BuiltCopy < SimpleDelegator
      def processed
        Services::EnsureImageVariant.call(variant: __getobj__)
        __getobj__
      end
    end
  end
end
