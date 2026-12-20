# frozen_string_literal: true

require "test_helper"
require "rake"
require "active_job"

unless defined?(ApplicationRecord)
  class ApplicationRecord < ActiveRecord::Base
    self.abstract_class = true
  end
end

ApplicationRecord.define_singleton_method(:has_one_attached) { |*_args| } unless ApplicationRecord.respond_to?(:has_one_attached)

require_relative "../app/models/recording_studio_attachable/attachment"
require_relative "../app/jobs/recording_studio_attachable/preprocess_variants_job"

module RecordingStudioAttachable
  class BackfillImageVariantsTest < Minitest::Test
    def test_call_enqueues_preprocessing_for_each_image_attachment
      relation = EachDouble.new([RowDouble.new("att-1"), RowDouble.new("att-2")])
      joined = Object.new
      joined.define_singleton_method(:where) do |attrs|
        raise "kind" unless attrs == { attachment_kind: "image" }

        relation
      end
      enqueued = []

      Attachment.stub(:joins, lambda { |name|
        raise "join" unless name == :file_attachment

        joined
      }) do
        PreprocessVariantsJob.stub(:perform_later, ->(id) { enqueued << id }) do
          BackfillImageVariants.call
        end
      end

      assert_equal %w[att-1 att-2], enqueued
    end

    def test_rake_task_runs_the_backfill
      previous = Rake.application
      Rake.application = Rake::Application.new
      load File.expand_path("../lib/tasks/recording_studio_attachable.rake", __dir__)
      called = false

      BackfillImageVariants.stub(:call, -> { called = true }) do
        Rake::Task["recording_studio_attachable:backfill_image_variants"].execute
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

    class RowDouble
      def initialize(id)
        @id = id
      end

      attr_reader :id
    end
  end
end
