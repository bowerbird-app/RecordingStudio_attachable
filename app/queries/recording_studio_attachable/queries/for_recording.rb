# frozen_string_literal: true

module RecordingStudioAttachable
  module Queries
    class ForRecording # rubocop:disable Metrics/ClassLength
      DEFAULT_PER_PAGE = 24
      MAX_PER_PAGE = 100
      SCOPES = %i[direct subtree].freeze
      KIND_FILTERS = {
        all: nil,
        images: "image",
        files: "file"
      }.freeze

      class << self
        def normalize_scope(scope)
          candidate = scope.presence&.to_sym
          return candidate if SCOPES.include?(candidate)

          RecordingStudioAttachable.configuration.default_listing_scope.to_sym
        end

        def normalize_kind(kind)
          candidate = kind.presence&.to_sym
          return candidate if KIND_FILTERS.key?(candidate)

          RecordingStudioAttachable.configuration.default_kind_filter.to_sym
        end

        def normalize_search(search)
          search.to_s.strip.presence
        end

        def normalize_page(page)
          candidate = page.to_i
          candidate.positive? ? candidate : 1
        end

        def normalize_per_page(per_page)
          candidate = per_page.to_i
          candidate = DEFAULT_PER_PAGE unless candidate.positive?
          [candidate, MAX_PER_PAGE].min
        end
      end

      attr_reader :current_page, :per_page, :search, :total_count

      def initialize(recording:, **options)
        @recording = recording
        assign_filters(options)
        assign_pagination(options)
        @total_count = 0
      end

      def call
        relation = base_relation
        @total_count = relation.count
        @current_page = [current_page, total_pages].min

        ordered(relation)
          .limit(per_page)
          .offset((current_page - 1) * per_page)
          .includes(recordable_includes)
      end

      def unpaged
        base_relation.includes(recordable_includes)
      end

      # One matching recording, same filters and newest-first order as +call+,
      # without a COUNT. Used by +attachment(slot:)+ and the file button.
      def first
        ordered(base_relation).limit(1).includes(recordable_includes).first
      end

      def total_pages
        return 1 if total_count.zero?

        (total_count.to_f / per_page).ceil
      end

      def next_page?
        current_page < total_pages
      end

      def previous_page?
        current_page > 1
      end

      private

      attr_reader :recording, :scope, :kind, :include_trashed, :include_files, :slot

      def assign_filters(options)
        @scope = self.class.normalize_scope(options[:scope])
        @kind = self.class.normalize_kind(options[:kind])
        @include_trashed = options.fetch(:include_trashed, false)
        @include_files = options.fetch(:include_files, true)
        @slot = options[:slot].presence&.to_s
        @search = self.class.normalize_search(options[:search])
      end

      def assign_pagination(options)
        @current_page = self.class.normalize_page(options[:page])
        @per_page = self.class.normalize_per_page(options[:per_page])
      end

      def base_relation
        relation = recording.recordings_query(
          include_children: true,
          type: "RecordingStudioAttachable::Attachment",
          parent_id: direct_scope? ? recording.id : nil,
          recordable_filters: recordable_filters
        )
        relation = relation.where(trashed_at: nil) unless include_trashed
        relation = relation.where(recordable_id: matching_attachment_ids) if search.present?
        relation
      end

      def direct_scope?
        scope != :subtree
      end

      def recordable_includes = (include_files ? { recordable: [{ file_attachment: :blob }] } : :recordable)

      def recordable_filters
        filters = {}
        kind_value = KIND_FILTERS.fetch(kind, nil)
        filters[:attachment_kind] = kind_value if kind_value.present?
        filters[:slot] = slot if slot.present?
        filters
      end

      def matching_attachment_ids
        pattern = "%#{ActiveRecord::Base.sanitize_sql_like(search.downcase)}%"
        RecordingStudioAttachable::Attachment.where("LOWER(name) LIKE ?", pattern).select(:id)
      end

      def ordered(relation)
        relation.order(created_at: :desc, id: :desc)
      end
    end
  end
end
