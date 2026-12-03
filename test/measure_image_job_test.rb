# frozen_string_literal: true

require "test_helper"
require "active_job"

unless defined?(ApplicationRecord)
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
  end
end

ApplicationRecord.define_singleton_method(:has_one_attached) { |*_args| } unless ApplicationRecord.respond_to?(:has_one_attached)

require_relative "../app/models/recording_studio_attachable/attachment"
require_relative "../app/jobs/recording_studio_attachable/measure_image_job"

module RecordingStudioAttachable
  class MeasureImageJobTest < Minitest::Test
    def test_perform_analyzes_a_raster_image_without_stored_dimensions
      analyzed = false
      blob = blob_double(metadata: {}, analyzed: false)
      blob.define_singleton_method(:analyze) { analyzed = true }
      attachment = attachment_double(blob)

      Attachment.stub(:find_by, attachment) do
        MeasureImageJob.new.perform("att-1")
      end

      assert analyzed
    end

    def test_perform_leaves_a_blob_that_already_has_dimensions
      blob = blob_double(metadata: { "width" => 8, "height" => 8, "analyzed" => true }, analyzed: true)
      blob.define_singleton_method(:analyze) { raise "analyzed" }
      attachment = attachment_double(blob)

      Attachment.stub(:find_by, attachment) do
        assert_nil MeasureImageJob.new.perform("att-1")
      end
    end

    def test_perform_is_a_no_op_when_the_attachment_is_missing
      Attachment.stub(:find_by, nil) do
        assert_nil MeasureImageJob.new.perform("missing")
      end
    end

    private

    def attachment_double(blob)
      file = Object.new
      file.define_singleton_method(:attached?) { true }
      file.define_singleton_method(:blob) { blob }
      attachment = Object.new
      attachment.define_singleton_method(:file) { file }
      attachment
    end

    def blob_double(metadata:, analyzed:)
      blob = Object.new
      blob.define_singleton_method(:content_type) { "image/png" }
      blob.define_singleton_method(:metadata) { metadata }
      blob.define_singleton_method(:analyzed?) { analyzed }
      blob
    end
  end
end
