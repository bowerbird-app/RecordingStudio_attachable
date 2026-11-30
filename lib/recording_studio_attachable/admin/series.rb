# frozen_string_literal: true

module RecordingStudioAttachable
  module Admin
    module Series
      module_function

      def line(context, identifier, name)
        return empty(name) unless Admin.site_open?(context)

        RecordingStudioMetrics::Admin.chart_series(
          identifier,
          admin_context: context,
          name: name,
          **options(context)
        ).map { |entry| integer_points(entry, name) }
      end

      def breakdown(context, identifier, name)
        return empty(name) unless Admin.site_open?(context)

        [{ name: name, data: points(context, identifier) }]
      end

      def points(context, identifier)
        result = RecordingStudioMetrics::Admin.execute(
          identifier,
          admin_context: context,
          site_authorized: true,
          scope: :site,
          cache: false
        )
        Array(result.data).filter_map { |row| point(row) }
      end

      def point(row)
        key = row[:key]
        return if key.blank?

        { x: key.to_s, y: row[:value].to_i }
      end

      def integer_points(entry, name)
        points = Array(entry[:data]).map { |point| { x: point[:x], y: point[:y].to_i } }
        { name: entry[:name] || name, data: points }
      end

      def options(context)
        built = { interval: interval(context), cache: false, site_authorized: true, scope: :site }
        start_at, end_at = bounds(context)
        built[:start_at] = start_at if start_at
        built[:end_at] = end_at if end_at
        built
      end

      def bounds(context)
        range = filter(context, :date_range)
        return [nil, nil] unless range.respond_to?(:start_date)

        [time_bound(range.start_date, :beginning_of_day), time_bound(range.end_date, :end_of_day)]
      end

      def time_bound(date, edge)
        return if date.blank?

        date.in_time_zone("UTC").public_send(edge)
      end

      def interval(context)
        value = filter(context, :group_by).to_s
        return value.to_sym if Admin::INTERVALS.include?(value)

        :day
      end

      def filter(context, key)
        return unless context.respond_to?(:filter_value)

        context.filter_value(key)
      end

      def empty(name)
        [{ name: name, data: [] }]
      end
    end
  end
end
