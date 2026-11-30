# frozen_string_literal: true

module RecordingStudioAttachable
  module Admin
    module ChartOptions
      STEPS = { day: 1.day, week: 1.week, month: 1.month }.freeze
      COMPACT_LINE = {
        chart: {
          sparkline: { enabled: true },
          toolbar: { show: false },
          animations: { enabled: false }
        },
        stroke: { width: 2, curve: "smooth" },
        markers: { size: 0 },
        grid: { padding: { top: 6, right: 8, bottom: 6, left: 4 } },
        xaxis: {
          labels: { show: false },
          axisBorder: { show: false },
          axisTicks: { show: false }
        },
        yaxis: { show: false, min: 0 },
        tooltip: { enabled: true }
      }.freeze
      BAR_CHART = {
        chart: {
          sparkline: { enabled: true },
          toolbar: { show: false },
          animations: { enabled: false },
          parentHeightOffset: 0
        },
        plotOptions: {
          bar: { horizontal: false, columnWidth: "42%", borderRadius: 2, dataLabels: { position: "top" } }
        },
        grid: { show: false, padding: { top: 18, right: 10, bottom: 0, left: 10 } },
        legend: { show: false },
        dataLabels: {
          enabled: true,
          offsetY: -20,
          style: { fontSize: "12px", fontWeight: 600, colors: ["#1c1917"] }
        },
        xaxis: {
          type: "category",
          labels: { show: false },
          axisBorder: { show: false },
          axisTicks: { show: false }
        },
        yaxis: { show: false, min: 0, labels: { show: false, padding: 0 } },
        integer_ticks: false,
        category_labels: true,
        tooltip: { enabled: true }
      }.freeze

      module_function

      def compact_line
        COMPACT_LINE
      end

      def compact_storage
        COMPACT_LINE.merge(byte_tooltip: true, integer_ticks: false)
      end

      def storage(series, interval)
        points = Array(series.dig(0, :data))
        {
          byte_ticks: true,
          chart: { animations: { enabled: false }, toolbar: { show: false } },
          grid: { padding: { top: 8, right: 28, left: 8 } },
          stroke: { width: 2, curve: "smooth" },
          markers: { size: 0 },
          xaxis: domain(points, interval)
        }
      end

      def bars(series)
        peak = Array(series.dig(0, :data)).map { |point| point[:y].to_i }.max.to_i
        BAR_CHART.deep_merge(yaxis: { max: bar_max(peak) })
      end

      def domain(points, interval)
        last = points.last
        return {} if last.nil? || last[:x].blank?

        ending = Time.iso8601("#{last[:x]}T00:00:00Z") + STEPS.fetch(interval.to_sym, 1.day)
        { type: "datetime", max: (ending.to_f * 1000).round }
      end

      def bar_max(peak)
        [peak + 1, (peak * 2.8).ceil].max
      end
    end
  end
end
