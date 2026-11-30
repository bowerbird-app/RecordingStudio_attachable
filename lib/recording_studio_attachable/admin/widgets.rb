# frozen_string_literal: true

module RecordingStudioAttachable
  module Admin
    module Widgets
      COMPACT_LINE = {
        chart: {
          sparkline: { enabled: false },
          toolbar: { show: false },
          animations: { enabled: false }
        },
        xaxis: { labels: { show: false } },
        yaxis: { show: false, min: 0 },
        tooltip: { enabled: true }
      }.freeze

      LABELED_BAR = {
        chart: { sparkline: { enabled: false }, toolbar: { show: false } },
        legend: { show: false },
        dataLabels: { enabled: false },
        tooltip: { enabled: true }
      }.freeze

      module_function

      def definitions
        [STORAGE_USED, STORAGE_OVER_TIME, UPLOADS_OVER_TIME, BY_KIND, BY_CONTENT_TYPE]
      end

      STORAGE_USED = RecordingStudioAdmin::Widget.new(
        "widgets.attachments.storage_used",
        blast_radius: :site
      ) do
        type :number
        title "Storage used"
        info "Live files, right now."
        value { |context| Admin.storage_used(context) }
        hide_change
        hide_period
        link_to { |context| Admin.usage_path(context) }
      end

      STORAGE_OVER_TIME = RecordingStudioAdmin::Widget.new(
        "widgets.attachments.storage_over_time",
        blast_radius: :site
      ) do
        type :chart
        title "Total storage over time"
        info "Running total of bytes still in use."
        chart_type :line
        hide_change
        series { |context| Admin.storage_series(context) }
        chart_options { COMPACT_LINE }
        link_to { |context| Admin.usage_path(context) }
      end

      UPLOADS_OVER_TIME = RecordingStudioAdmin::Widget.new(
        "widgets.attachments.uploads_over_time",
        blast_radius: :site
      ) do
        type :chart
        title "New attachments over time"
        info "Files added in each period."
        chart_type :line
        hide_change
        series { |context| Admin.uploads_series(context) }
        chart_options { COMPACT_LINE }
        link_to { |context| Admin.usage_path(context) }
      end

      BY_KIND = RecordingStudioAdmin::Widget.new(
        "widgets.attachments.by_kind",
        blast_radius: :site
      ) do
        type :chart
        title "Uploads by kind"
        info "Live files by image or file."
        chart_type :bar
        hide_change
        series { |context| Admin.kind_series(context) }
        chart_options { LABELED_BAR }
        link_to { |context| Admin.usage_path(context) }
      end

      BY_CONTENT_TYPE = RecordingStudioAdmin::Widget.new(
        "widgets.attachments.by_content_type",
        blast_radius: :site
      ) do
        type :chart
        title "Uploads by content type"
        info "Live files by content type."
        chart_type :bar
        hide_change
        series { |context| Admin.content_type_series(context) }
        chart_options { LABELED_BAR }
        link_to { |context| Admin.usage_path(context) }
      end
    end
  end
end
