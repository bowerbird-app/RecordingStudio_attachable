# frozen_string_literal: true

require "test_helper"
require "active_job"
require "stringio"

unless defined?(ApplicationRecord)
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
  end
end

ApplicationRecord.define_singleton_method(:has_one_attached) { |*_args| } unless ApplicationRecord.respond_to?(:has_one_attached)

require_relative "../app/models/recording_studio_attachable/attachment"
require_relative "../app/jobs/recording_studio_attachable/measure_image_job"
require_relative "../app/jobs/recording_studio_attachable/preprocess_variants_job"
require_relative "support/oversized_png"

module RecordingStudioAttachable
  class ImageRequestPathTest < Minitest::Test
    def setup
      @previous_configuration = RecordingStudioAttachable.configuration
      RecordingStudioAttachable.instance_variable_set(:@configuration, Configuration.new)
      @configuration = RecordingStudioAttachable.configuration
    end

    def teardown
      RecordingStudioAttachable.instance_variable_set(:@configuration, @previous_configuration)
    end

    def test_image_size_with_metadata_does_not_download
      blob = sized_blob(width: 12, height: 9)

      assert_equal [12, 9], ImageSize.for(blob)
      assert_equal [], blob.service.calls
    end

    def test_header_bytes_are_a_ranged_read
      blob = sized_blob(width: nil, height: nil, analyzed: false, bytes: OversizedPng.bytes(20, 4))

      assert_equal [20, 4], ImageSize.for(blob)
      assert_equal [[blob.key, 0...ImageSize::HEADER_BYTES]], blob.service.chunks
      assert_equal [:download_chunk], blob.service.calls
    end

    def test_variants_allowed_and_url_helpers_do_not_download
      @configuration.direct_url_host = "images.featuredin.press"
      attachment = attachment_for(sized_blob(width: 80, height: 40))

      assert attachment.variants_allowed?
      assert_equal(
        "/attachments/1/preview/med",
        attachment.url_for_variant(:med, rails_url: "/attachments/1/preview/med")
      )
      assert_equal(
        "https://images.featuredin.press/variant-key",
        attachment.url_for_variant(:med, mode: :direct, rails_url: "/attachments/1/preview/med")
      )
      assert_equal(
        "https://images.featuredin.press/original-key",
        attachment.original_url(mode: :direct, rails_url: "/attachments/1/file")
      )
      assert_equal [], attachment.file.blob.service.calls
    end

    def test_variants_allowed_is_memoized
      blob = sized_blob(width: 80, height: 40)
      attachment = attachment_for(blob)

      2.times { assert attachment.variants_allowed? }

      assert_equal 1, blob.metadata_reads
    end

    def test_unknown_size_allows_variants_and_enqueues_measurement_once
      blob = sized_blob(width: nil, height: nil, analyzed: false)
      attachment = attachment_for(blob)
      enqueued = []

      MeasureImageJob.stub(:perform_later, ->(id) { enqueued << id }) do
        assert attachment.variants_allowed?
        assert attachment.variants_allowed?
      end

      assert_equal ["att-1"], enqueued
      assert_equal [], blob.service.calls
    end

    def test_an_analyzed_blob_without_dimensions_does_not_enqueue_or_download
      blob = sized_blob(width: nil, height: nil, analyzed: true)
      attachment = attachment_for(blob)
      enqueued = false

      MeasureImageJob.stub(:perform_later, ->(*) { enqueued = true }) do
        assert attachment.variants_allowed?
      end

      assert_not enqueued
      assert_equal [], blob.service.calls
    end

    def test_stored_dimensions_over_the_cap_block_variants_without_a_download
      blob = sized_blob(width: 50_000, height: 50_000)
      attachment = attachment_for(blob)
      enqueued = false

      MeasureImageJob.stub(:perform_later, ->(*) { enqueued = true }) do
        assert_not attachment.variants_allowed?
      end

      assert_not enqueued
      assert_equal [], blob.service.calls
    end

    def test_replacing_the_file_forgets_the_memoized_answer
      attachment = attachment_for(sized_blob(width: 50_000, height: 50_000))
      assert_not attachment.variants_allowed?

      attachment.define_singleton_method(:file_attachment) { nil }
      attachment.send(:remember_file_blob_before_save)
      replacement = file_for(sized_blob(width: 8, height: 8))
      attachment.define_singleton_method(:file) { replacement }

      assert attachment.variants_allowed?
    end

    private

    def attachment_for(blob)
      file = file_for(blob)
      Attachment.allocate.tap do |attachment|
        attachment.define_singleton_method(:id) { "att-1" }
        attachment.define_singleton_method(:file) { file }
        attachment.define_singleton_method(:image?) { true }
      end
    end

    def file_for(blob)
      variant_image = Object.new
      variant_image.define_singleton_method(:key) { "variant-key" }
      variant = Object.new
      variant.define_singleton_method(:image) { variant_image }

      Object.new.tap do |file|
        file.define_singleton_method(:attached?) { true }
        file.define_singleton_method(:variable?) { true }
        file.define_singleton_method(:blob) { blob }
        file.define_singleton_method(:variant) { |_transformations| variant }
      end
    end

    def sized_blob(width:, height:, analyzed: true, bytes: "unused")
      metadata = {}
      metadata["width"] = width if width
      metadata["height"] = height if height
      metadata["analyzed"] = true if analyzed
      RequestBlob.new(metadata: metadata, analyzed: analyzed, bytes: bytes)
    end

    class RequestBlob
      attr_reader :metadata_reads, :analyzed_reads, :service

      def initialize(metadata:, analyzed:, bytes:)
        @metadata = metadata
        @analyzed = analyzed
        @bytes = bytes
        @metadata_reads = 0
        @analyzed_reads = 0
        @service = GuardedService.new(bytes)
      end

      def content_type
        "image/png"
      end

      def key
        "original-key"
      end

      def analyzed?
        @analyzed_reads += 1
        @analyzed
      end

      def metadata
        @metadata_reads += 1
        @metadata
      end

      def download(*)
        service.download(*)
      end

      def open(*, &)
        service.open(*, &)
      end
    end

    class GuardedService
      attr_reader :calls, :chunks

      def initialize(bytes)
        @bytes = bytes
        @calls = []
        @chunks = []
      end

      def download(*)
        @calls << :download
        raise "download"
      end

      def open(*)
        @calls << :open
        raise "open"
      end

      def download_chunk(key, range)
        @calls << :download_chunk
        @chunks << [key, range]
        @bytes.byteslice(range) || +""
      end
    end
  end
end
