# frozen_string_literal: true

require_relative "image_size"

module RecordingStudioAttachable
  # A GIF is animated when its header contains more than one image.
  # A truncated header counts as animated so a partial read cannot flatten it.
  module AnimatedGif
    module_function

    def animated?(blob)
      return false unless gif?(blob)

      scan(ImageSize.header_bytes(blob)) != :one
    end

    def gif?(blob)
      type = blob.content_type if blob.respond_to?(:content_type)
      type.to_s.downcase.split(";").first.to_s.strip == "image/gif"
    end

    def scan(bytes)
      return :unknown if bytes.nil? || bytes.bytesize < 13
      return :unknown unless bytes.start_with?("GIF87a", "GIF89a")

      GifFrames.new(bytes).scan
    end

    class GifFrames
      def initialize(bytes)
        @bytes = bytes
        @offset = 13
        @images = 0
      end

      def scan
        skip_global_color_table
        walk
        return :many if @images > 1
        return :one if @trailer

        :unknown
      end

      private

      def skip_global_color_table
        packed = @bytes.getbyte(10)
        return if packed.nil? || packed.nobits?(0x80)

        @offset += 3 * (2**((packed & 0x07) + 1))
      end

      def walk
        step(@bytes.getbyte(@offset)) while @offset < @bytes.bytesize
      end

      def step(block)
        @offset += 1
        if block == 0x3B
          @trailer = true
          return false
        end
        return count_image? if block == 0x2C
        return skip_extension if block == 0x21

        false
      end

      def count_image?
        @images += 1
        @images < 2 && skip_image
      end

      def skip_image
        return false if @offset + 9 > @bytes.bytesize

        packed = @bytes.getbyte(@offset + 8)
        @offset += 9
        return false unless skip_local_color_table?(packed)
        return false if @offset >= @bytes.bytesize

        @offset += 1
        skip_sub_blocks
      end

      def skip_local_color_table?(packed)
        return true if packed.nobits?(0x80)

        table = 3 * (2**((packed & 0x07) + 1))
        return false if @offset + table > @bytes.bytesize

        @offset += table
        true
      end

      def skip_extension
        return false if @offset >= @bytes.bytesize

        @offset += 1
        skip_sub_blocks
      end

      def skip_sub_blocks
        loop do
          return false if @offset >= @bytes.bytesize

          size = @bytes.getbyte(@offset)
          @offset += 1
          return true if size.zero?
          return false if @offset + size > @bytes.bytesize

          @offset += size
        end
      end
    end
    private_constant :GifFrames
  end
end
