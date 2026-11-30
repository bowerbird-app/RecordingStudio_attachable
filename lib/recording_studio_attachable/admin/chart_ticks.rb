# frozen_string_literal: true

module RecordingStudioAttachable
  module Admin
    module ChartTicks
      private

      def chart_attributes
        attributes = super
        return attributes unless byte_ticks?

        data = attributes.fetch(:data).merge("flat-pack--chart-compact-ticks-value" => true)
        attributes.merge(data: data)
      end

      def byte_ticks?
        @options.is_a?(Hash) && (@options[:byte_ticks] == true || @options["byte_ticks"] == true)
      end
    end
  end
end
