# frozen_string_literal: true

require "test_helper"
require "rake"
require "active_job"

require_relative "../app/jobs/recording_studio_attachable/preprocess_variants_job"

module RecordingStudioAttachable
  class BackfillImageDimensionsTest < Minitest::Test
    def test_call_analyzes_images_missing_a_dimension_and_enqueues_preprocessing
      measured = blob_double(id: "measured", content_type: "image/png", metadata: { "width" => 8, "height" => 8 })
      missing = blob_double(id: "missing", content_type: "image/png", metadata: {})
      half = blob_double(id: "half", content_type: "image/png", metadata: { "width" => 8 })
      svg = blob_double(id: "svg", content_type: "image/svg+xml", metadata: {})
      analyzed = []
      [missing, half].each do |blob|
        blob.define_singleton_method(:analyze) { analyzed << id }
      end
      measured.define_singleton_method(:analyze) { raise "measured" }
      svg.define_singleton_method(:analyze) { raise "svg" }

      relation = EachDouble.new([measured, missing, half, svg])
      enqueued = []
      owners = { "missing" => "att-missing", "half" => "att-half" }

      with_storage_doubles do |blobs, links|
        blobs.stub(:where, lambda { |sql, pattern|
          assert_equal "content_type LIKE ?", sql
          assert_equal "image/%", pattern
          relation
        }) do
          links.stub(:where, lambda { |attrs|
            assert_equal "RecordingStudioAttachable::Attachment", attrs[:record_type]
            assert_equal "file", attrs[:name]
            EachDouble.new([LinkDouble.new(owners.fetch(attrs[:blob_id]))])
          }) do
            PreprocessVariantsJob.stub(:perform_later, ->(id) { enqueued << id }) do
              BackfillImageDimensions.call
            end
          end
        end
      end

      assert_equal %w[missing half], analyzed
      assert_equal %w[att-missing att-half], enqueued
    end

    def test_rake_task_runs_the_backfill
      previous = Rake.application
      Rake.application = Rake::Application.new
      load File.expand_path("../lib/tasks/recording_studio_attachable.rake", __dir__)
      called = false

      BackfillImageDimensions.stub(:call, -> { called = true }) do
        Rake::Task["recording_studio_attachable:backfill_image_dimensions"].execute
      end

      assert called
    ensure
      Rake.application = previous
    end

    class EachDouble
      def initialize(rows)
        @rows = rows
      end

      def find_each(&)
        @rows.each(&)
      end
    end

    class LinkDouble
      def initialize(record_id)
        @record_id = record_id
      end

      attr_reader :record_id
    end

    def with_storage_doubles
      blob_owner = nil
      link_owner = nil
      blob_owner = storage_constant(:Blob)
      link_owner = storage_constant(:Attachment)
      yield blob_owner[:constant], link_owner[:constant]
    ensure
      ActiveStorage.send(:remove_const, :Blob) if blob_owner&.dig(:defined)
      ActiveStorage.send(:remove_const, :Attachment) if link_owner&.dig(:defined)
    end

    def storage_constant(name)
      if ActiveStorage.const_defined?(name, false)
        { constant: ActiveStorage.const_get(name), defined: false }
      else
        { constant: ActiveStorage.const_set(name, Class.new { def self.where(*); end }), defined: true }
      end
    end

    def blob_double(id:, content_type:, metadata:)
      blob = Object.new
      blob.define_singleton_method(:id) { id }
      blob.define_singleton_method(:content_type) { content_type }
      blob.define_singleton_method(:metadata) { metadata }
      blob
    end
  end
end
