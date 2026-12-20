# frozen_string_literal: true

require "test_helper"
require "base64"

module RecordingStudioAttachable
  class AnimatedGifTest < Minitest::Test
    STILL = Base64.decode64("R0lGODlhCAAGAIAAAEdwTP///yH/C05FVFNDQVBFMi4wAwEAAAAh+QQFAAAAACwAAAAACAAGAAACBoyPqct9BQA7")
    ANIMATED = Base64.decode64("R0lGODlhCAAGAIAAAEdwTAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQFAAAAACwAAAAACAAGAAACBoyPqct9BQAh+QQFAAAAACwAAAAACAAGAIBHcEz///8CBoyPqct9BQA7")

    def test_still_gif_with_a_netscape_block_is_not_animated
      assert_equal :one, AnimatedGif.scan(STILL)
    end

    def test_gif_with_two_images_is_animated
      assert_equal :many, AnimatedGif.scan(ANIMATED)
    end

    def test_truncated_gif_is_unknown
      assert_equal :unknown, AnimatedGif.scan(ANIMATED.byteslice(0, 20))
    end

    def test_png_bytes_are_not_a_gif
      assert_equal :unknown, AnimatedGif.scan(UploadBlobBytes::PNG)
    end

    def test_animated_blob_reads_the_header
      blob = gif_blob(ANIMATED)

      assert AnimatedGif.animated?(blob)
      assert_equal 1, blob.reads
    end

    def test_still_gif_blob_is_not_animated
      blob = gif_blob(STILL)

      assert_not AnimatedGif.animated?(blob)
    end

    def test_png_blob_is_not_read
      blob = gif_blob(UploadBlobBytes::PNG, content_type: "image/png")

      assert_not AnimatedGif.animated?(blob)
      assert_equal 0, blob.reads
    end

    def gif_blob(bytes, content_type: "image/gif")
      blob = Object.new
      blob.define_singleton_method(:content_type) { content_type }
      blob.define_singleton_method(:key) { "gif-key" }
      blob.define_singleton_method(:reads) { @reads.to_i }
      blob.define_singleton_method(:service) do
        service = Object.new
        owner = blob
        service.define_singleton_method(:download_chunk) do |_key, _range|
          owner.instance_variable_set(:@reads, owner.reads + 1)
          bytes
        end
        service
      end
      blob
    end
  end
end
