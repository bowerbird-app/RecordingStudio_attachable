# frozen_string_literal: true

module RecordingStudioAttachable
  module PreviewRecording
    # Host authorizers and availability hooks read ancestor recordables.
    # Accessible's allowed? cannot take the chain this gem already loaded.
    module RecordableReaders
      module_function

      def needed?(rows)
        owner = rows.first
        callable?(RecordingStudioAttachable.configuration.authorize_with) ||
          hook?(owner) ||
          callable?(capability_authorizer(owner))
      end

      def callable?(authorizer)
        authorizer.respond_to?(:call)
      end

      def hook?(recording)
        klass = recordable_class(recording)
        klass.is_a?(Module) && klass.public_method_defined?(:attachable_available_for?)
      end

      def recordable_class(recording)
        return unless recording.respond_to?(:recordable_type)

        recording.recordable_type.to_s.safe_constantize
      end

      def capability_authorizer(recording)
        return unless defined?(RecordingStudio)
        return unless RecordingStudio.respond_to?(:capability_options)
        return unless recording.respond_to?(:recordable_type)

        options = RecordingStudio.capability_options(:attachable, for_type: recording.recordable_type)
        options.to_h[:authorize_with]
      end
      private_class_method :callable?, :hook?, :recordable_class, :capability_authorizer
    end

    # One statement for the parent chain, nearest parent first.
    module Ancestors
      TABLE = "recording_studio_recordings"

      module_function

      def attach!(recording)
        return unless recording.respond_to?(:association)
        return if recording.parent_recording_id.blank?

        rows = chain(recording.parent_recording_id)
        link!(recording, rows)
        stitch_roots!(recording, rows)
        preload_recordables!(rows)
      end

      def chain(parent_id)
        raw = RecordingStudio::Recording.connection.select_all(sql(parent_id)).to_a
        raise_walk!(raw)
        instantiate(raw)
      end

      def link!(recording, rows)
        node = recording
        rows.each do |ancestor|
          assign_parent!(node, ancestor)
          node = ancestor
        end
        mark_root!(node)
      end

      def stitch_roots!(recording, rows)
        indexed = rows.index_by { |row| row.id.to_s }
        indexed[recording.id.to_s] = recording
        root = indexed[recording.root_recording_id.to_s]
        return if root.nil?

        indexed.each_value { |row| assign_root!(row, root) }
      end

      def preload_recordables!(rows)
        return if rows.empty?
        return unless RecordableReaders.needed?(rows)

        ActiveRecord::Associations::Preloader.new(records: rows, associations: :recordable).call
      end

      def assign_parent!(recording, parent)
        association = recording.association(:parent_recording)
        association.target = parent
        association.loaded!
      end

      def assign_root!(recording, root)
        return unless recording.root_recording_id.to_s == root.id.to_s

        association = recording.association(:root_recording)
        association.target = root
        association.loaded!
      end

      def mark_root!(recording)
        return unless recording.parent_recording_id.nil?

        association = recording.association(:parent_recording)
        association.target = nil
        association.loaded!
      end

      def instantiate(raw)
        columns = RecordingStudio::Recording.column_names
        raw.map { |row| RecordingStudio::Recording.instantiate(row.to_h.slice(*columns)) }
      end

      def raise_walk!(raw)
        failed = raw.find { |row| flagged?(row, "cycle") || flagged?(row, "depth_capped") }
        return unless failed

        raise RecordingStudio::TreeWalkError, walk_message(failed)
      end

      def flagged?(row, name)
        value = row[name]
        value == true || value.to_i == 1
      end

      def walk_message(row)
        recording_id = row.fetch("id")
        return "Recording tree contains a cycle at recording #{recording_id}" if flagged?(row, "cycle")

        "Recording tree walk exceeded the depth cap of #{RecordingStudio::Tree::MAX_WALK_DEPTH} at recording #{recording_id}"
      end

      def sql(parent_id)
        quoted = RecordingStudio::Recording.connection.quote(parent_id)
        <<~SQL.squish
          WITH RECURSIVE ancestors AS (
            #{seed_sql(quoted)}
            UNION ALL
            #{step_sql}
          )
          SELECT * FROM ancestors ORDER BY depth ASC
        SQL
      end

      def seed_sql(quoted_id)
        <<~SQL.squish
          SELECT recording.*, 0 AS depth, ARRAY[recording.id]::uuid[] AS path,
                 0 AS cycle, 0 AS depth_capped
          FROM #{TABLE} recording
          WHERE recording.id = #{quoted_id}
        SQL
      end

      def step_sql
        cap = RecordingStudio::Tree::MAX_WALK_DEPTH
        <<~SQL.squish
          SELECT parent.*, ancestors.depth + 1, ancestors.path || parent.id,
                 CASE WHEN parent.id = ANY (ancestors.path) THEN 1 ELSE 0 END,
                 CASE WHEN ancestors.depth + 1 >= #{cap} THEN 1 ELSE 0 END
          FROM #{TABLE} parent
          INNER JOIN ancestors ON parent.id = ancestors.parent_recording_id
          WHERE ancestors.cycle = 0 AND ancestors.depth_capped = 0
        SQL
      end
      private_class_method :chain, :link!, :stitch_roots!, :preload_recordables!, :assign_parent!, :assign_root!,
                           :mark_root!, :instantiate, :raise_walk!, :flagged?, :walk_message, :sql, :seed_sql, :step_sql
    end
  end
end
