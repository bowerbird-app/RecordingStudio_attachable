# frozen_string_literal: true

require "stringio"
require_relative "animated_gif"

module RecordingStudioAttachable
  # Active Storage's square crop keeps only the first frame of an animation.
  # This crops every frame the same way and saves an animated WebP.
  module AnimatedSquareCrop
    module_function

    def apply?(blob, transformations)
      transformations[:resize_to_fill].present? &&
        transformations[:format].to_s.downcase == "webp" &&
        AnimatedGif.animated?(blob)
    end

    def store(blob, transformations)
      bytes = blob.open { |file| render(file.path, transformations[:resize_to_fill]) }
      digest = ActiveStorage::Variation.wrap(transformations).digest
      blob.variant_records.create_or_find_by!(variation_digest: digest) do |record|
        record.image.attach(
          io: StringIO.new(bytes),
          filename: "#{blob.filename.base}.webp",
          content_type: "image/webp"
        )
      end
    end

    def render(path, size)
      require "vips"
      image = Vips::Image.new_from_file(path, n: -1)
      frames = cropped_frames(image, size)
      joined = frames.one? ? frames.first : frames.reduce { |all, frame| all.join(frame, :vertical) }
      copy_animation(joined, image, frames.first.height, frames.size).write_to_buffer(".webp")
    end

    def cropped_frames(image, size)
      width, height = Array(size)
      pages = field(image, "n-pages", 1)
      page_height = field(image, "page-height", image.height)
      pages.times.map do |index|
        image.crop(0, index * page_height, image.width, page_height)
             .thumbnail_image(width, height: height, crop: :centre)
      end
    end

    def copy_animation(joined, source, page_height, pages)
      joined.mutate do |mutable|
        mutable.set_type!(Vips::ARRAY_INT_TYPE, "delay", source.get("delay")) if source.get_typeof("delay") != 0
        mutable.set_type!(GObject::GINT_TYPE, "loop", source.get("loop")) if source.get_typeof("loop") != 0
        mutable.set_type!(GObject::GINT_TYPE, "page-height", page_height)
        mutable.set_type!(GObject::GINT_TYPE, "n-pages", pages)
      end
    end

    def field(image, name, fallback)
      image.get_typeof(name).zero? ? fallback : image.get(name)
    end
  end
end
