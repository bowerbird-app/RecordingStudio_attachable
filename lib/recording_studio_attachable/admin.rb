# frozen_string_literal: true

require "active_support/number_helper"
require "recording_studio_metrics/admin"

module RecordingStudioAttachable
  module Admin
    USAGE_SCREEN = "attachments_usage"
    STORAGE_USED = "attachments.storage_used"
    STORAGE_OVER_TIME = "attachments.storage_used_over_time"
    UPLOADS_OVER_TIME = "attachments.uploads_over_time"
    BY_KIND = "attachments.by_kind"
    BY_CONTENT_TYPE = "attachments.by_content_type"
    INTERVALS = %w[day week month].freeze

    module_function

    def install_chart_ticks!
      return unless defined?(::FlatPack)

      component = FlatPack::Chart::Component
      return if component.ancestors.include?(ChartTicks)

      component.prepend(ChartTicks)
    end

    def register!
      return unless defined?(::RecordingStudioAdmin)

      install_chart_ticks!
      require_relative "admin/section"
      require_relative "admin/usage_screen"
      require_relative "admin/widgets"
      RecordingStudioAdmin.register_section(Section)
      RecordingStudioAdmin.register_screen(UsageScreen)
      Widgets.definitions.each { |widget| RecordingStudioAdmin.register_widget(widget) }
    end

    def format_bytes(bytes)
      ActiveSupport::NumberHelper.number_to_human_size(bytes.to_i, precision: 2)
    end

    def storage_used(context)
      format_bytes(scalar(context, STORAGE_USED))
    end

    def storage_series(context)
      Series.line(context, STORAGE_OVER_TIME, "Storage")
    end

    def uploads_series(context)
      Series.line(context, UPLOADS_OVER_TIME, "New attachments")
    end

    def kind_series(context)
      Series.breakdown(context, BY_KIND, "Uploads", Series::KIND_LABELS)
    end

    def content_type_series(context)
      Series.breakdown(context, BY_CONTENT_TYPE, "Uploads", Series::CONTENT_LABELS)
    end

    def usage_path(context)
      return unless context.respond_to?(:admin_screen_path)

      context.admin_screen_path(USAGE_SCREEN)
    end

    def scalar(context, identifier)
      return 0 unless site_open?(context)

      RecordingStudioMetrics::Admin.scalar_value(
        identifier,
        admin_context: context,
        site_authorized: true,
        scope: :site,
        cache: false
      ).to_i
    end

    def site_open?(context)
      return false unless defined?(::RecordingStudioAdmin)

      RecordingStudioAdmin::BlastRadius.allowed_radius(context) == :site
    end
  end
end

require_relative "admin/series"
require_relative "admin/chart_options"
require_relative "admin/chart_ticks"
