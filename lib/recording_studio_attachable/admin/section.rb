# frozen_string_literal: true

module RecordingStudioAttachable
  module Admin
    class Section < RecordingStudioAdmin::Section
      key "attachments"
      icon :chart_bar
      title "Attachments"
      subtitle "How much space live files use."
      blast_radius :site

      link :usage,
           text: "Usage",
           url: ->(context) { context.admin_screen_path(USAGE_SCREEN) },
           style: :secondary

      widget "widgets.attachments.storage_used", view_variant: :compact
      widget "widgets.attachments.storage_over_time", view_variant: :compact
      widget "widgets.attachments.uploads_over_time", view_variant: :compact
      widget "widgets.attachments.by_kind", view_variant: :compact
    end
  end
end
