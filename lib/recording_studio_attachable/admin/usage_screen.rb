# frozen_string_literal: true

module RecordingStudioAttachable
  module Admin
    class UsageScreen < RecordingStudioAdmin::Screen
      key USAGE_SCREEN
      icon :chart_bar
      title "Usage"
      subtitle "Storage and new files over time."
      blast_radius :site

      query { RecordingStudio::Recording.none }

      filter_presentation :inline
      filter :date_range, field: :created_at, default: :last_4_weeks
      filter :group_by, values: %i[day week month], default: :day

      summary do
        hide_metric
        hide_change
        hide_period
        value { 0 }
      end

      chart do
        title "Total storage over time"
        type :line
        series { |context| Admin.storage_series(context) }
        options { |context| ChartOptions.storage(Admin.storage_series(context), Series.interval(context)) }
      end

      widget "widgets.attachments.uploads_over_time"
      widget "widgets.attachments.by_kind"
      widget "widgets.attachments.by_content_type"
    end
  end
end
