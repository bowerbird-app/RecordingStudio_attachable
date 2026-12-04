# frozen_string_literal: true

module RecordingStudioAttachable
  # Loads one attachment recording for a preview redirect.
  #
  # The parent chain is attached in memory so trash visibility does not query
  # once per ancestor. The attachment, blob, and variant record are preloaded
  # after authorization.
  module PreviewRecording
    STORAGE = {
      recordable: {
        file_attachment: {
          blob: { variant_records: { image_attachment: :blob } }
        }
      }
    }.freeze

    module_function

    def load(id)
      recording = RecordingStudio::Recording.find(id)
      raise ActiveRecord::RecordNotFound unless attachment?(recording)

      preload_parents!(recording)
      recording
    end

    def attachment?(recording)
      recording.recordable_type == "RecordingStudioAttachable::Attachment"
    end

    def preload_stored_variant!(recording)
      return unless recording.is_a?(ActiveRecord::Base)

      ActiveRecord::Associations::Preloader.new(records: [recording], associations: STORAGE).call
    end

    def preload_parents!(recording)
      return unless recording.respond_to?(:association)

      parent = recording.parent_recording
      return if parent.nil?

      mark_root!(parent)
      assign_ancestors!(parent)
    end

    def assign_ancestors!(parent)
      return if parent.parent_recording_id.blank?

      ids = RecordingStudio::Tree.ancestor_ids(parent.parent_recording_id)
      mark_root!(link_ancestors!(parent, ids, ancestor_rows(ids)))
    end

    def link_ancestors!(node, ids, rows)
      ids.each do |ancestor_id|
        ancestor = rows[ancestor_id.to_s]
        break unless ancestor

        assign_parent!(node, ancestor)
        node = ancestor
      end
      node
    end

    def ancestor_rows(ids)
      RecordingStudio::Recording.unscoped.where(id: ids).index_by { |row| row.id.to_s }
    end

    def assign_parent!(recording, parent)
      association = recording.association(:parent_recording)
      association.target = parent
      association.loaded!
    end

    def mark_root!(recording)
      return unless recording.parent_recording_id.nil?

      association = recording.association(:parent_recording)
      association.target = nil
      association.loaded!
    end
    private_class_method :attachment?, :preload_parents!, :assign_ancestors!, :link_ancestors!, :ancestor_rows,
                         :assign_parent!, :mark_root!
  end
end
