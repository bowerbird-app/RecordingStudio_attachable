# frozen_string_literal: true

require "test_helper"
require "base64"

module RecordingStudioAttachable
  class ImageVariantTest < Minitest::Test
    STILL = Base64.decode64("R0lGODlhCAAGAIAAAEdwTP///yH/C05FVFNDQVBFMi4wAwEAAAAh+QQFAAAAACwAAAAACAAGAAACBoyPqct9BQA7")
    ANIMATED = Base64.decode64("R0lGODlhCAAGAIAAAEdwTAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQFAAAAACwAAAAACAAGAAACBoyPqct9BQAh+QQFAAAAACwAAAAACAAGAIBHcEz///8CBoyPqct9BQA7")

    def setup
      @previous_configuration = RecordingStudioAttachable.configuration
      RecordingStudioAttachable.instance_variable_set(:@configuration, Configuration.new)
    end

    def teardown
      RecordingStudioAttachable.instance_variable_set(:@configuration, @previous_configuration)
    end

    def test_png_uses_the_webp_default
      blob = image_blob("image/png", UploadBlobBytes::PNG)

      assert_equal({ resize_to_limit: [960, 960], format: :webp }, ImageVariant.transformations(blob, :med))
      assert_equal({ resize_to_fill: [800, 800], format: :webp }, ImageVariant.transformations(blob, :square_large))
    end

    def test_still_gif_uses_the_webp_default
      blob = image_blob("image/gif", STILL)

      assert_equal({ resize_to_limit: [960, 960], format: :webp }, ImageVariant.transformations(blob, :med))
    end

    def test_animated_gif_keeps_gif_frames_and_turns_a_square_into_a_limit
      blob = image_blob("image/gif", ANIMATED)

      assert_equal(
        { resize_to_limit: [960, 960], format: :gif, loader: { n: -1 } },
        ImageVariant.transformations(blob, :med)
      )
      assert_equal(
        { format: :gif, resize_to_limit: [800, 800], loader: { n: -1 } },
        ImageVariant.transformations(blob, :square_large)
      )
    end

    def test_host_format_override_wins_for_an_animated_gif
      RecordingStudioAttachable.configuration.image_variants = {
        med: { format: :png }
      }
      blob = image_blob("image/gif", ANIMATED)

      assert_equal({ resize_to_limit: [960, 960], format: :png }, ImageVariant.transformations(blob, :med))
    end

    def image_blob(content_type, bytes)
      blob = Object.new
      blob.define_singleton_method(:content_type) { content_type }
      blob.define_singleton_method(:key) { "image-key" }
      blob.define_singleton_method(:service) do
        service = Object.new
        service.define_singleton_method(:download_chunk) { |_key, _range| bytes }
        service
      end
      blob
    end
  end
end
