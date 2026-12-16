# frozen_string_literal: true

module RecordingStudioAttachable
  module FlatPackModal
    ID = /\A[A-Za-z][\w:-]*\z/

    class << self
      def id_from(params:, headers:)
        permitted(params[:modal_id].presence || id_from_frame(headers["Turbo-Frame"]))
      end

      def id_from_frame(frame)
        value = frame.to_s
        return if value.blank? || value == "_top"
        return unless value.end_with?("-screen")

        value.delete_suffix("-screen")
      end

      def permitted(value)
        id = value.to_s
        return if id.blank?
        return unless id.match?(ID)

        id
      end
    end
  end
end
