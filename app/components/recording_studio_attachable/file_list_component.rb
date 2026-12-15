# frozen_string_literal: true

module RecordingStudioAttachable
  class FileListComponent < ViewComponent::Base
    ACTIONS = %i[open download remove].freeze
    VIEWS = %i[list grid].freeze

    renders_one :empty

    def initialize(recording:, kind: :all, view: :list, actions: ACTIONS, return_to: nil, per_page: nil, empty: nil) # rubocop:disable Metrics/ParameterLists
      super()
      @recording = recording
      @kind = kind
      @view = view.to_sym
      @requested_actions = Array(actions).map(&:to_sym) & ACTIONS
      @return_to = return_to.presence
      @per_page = per_page
      @empty_text = empty.presence
      raise ArgumentError, "view must be :list or :grid" unless VIEWS.include?(@view)
    end

    def render?
      visible_rows.any? || empty? || @empty_text.present?
    end

    def call
      return empty_output unless view_allowed? && visible_rows.any?

      helpers.prepare_stored_variant_urls(visible_rows, preview_variant)
      helpers.render(partial: partial_path, locals: partial_locals)
    end

    private

    def visible_rows
      return [] unless view_allowed?

      @visible_rows ||= load_rows
    end

    def load_rows
      options = { kind: @kind }
      options[:per_page] = @per_page unless @per_page.nil?
      @recording.attachments(**options).to_a
    end

    def view_allowed?
      return @view_allowed if defined?(@view_allowed)

      @view_allowed = allowed?(:view)
    end

    def visible_actions
      @requested_actions.select { |action| action == :open || allowed?(action) }
    end

    def allowed?(action)
      Authorization.allowed?(
        action: action,
        actor: actor,
        recording: @recording,
        capability_options: capability_options
      )
    end

    def actor
      helpers.current_attachable_actor
    end

    def capability_options
      owner_type = Authorization.owner_type_for(@recording)
      return {} unless defined?(RecordingStudio) && RecordingStudio.respond_to?(:capability_options) && owner_type.present?

      RecordingStudio.capability_options(:attachable, for_type: owner_type) || {}
    end

    def navigation_params
      return {} if @return_to.blank?

      { redirect_mode: "return_to", return_to: @return_to }
    end

    def preview_variant
      @view == :grid ? :med : :square_small
    end

    def partial_path
      "recording_studio_attachable/recording_attachments/#{@view}"
    end

    def partial_locals
      {
        attachments: visible_rows,
        navigation_params: navigation_params,
        routes: routes,
        actions: visible_actions,
        destroy_params: navigation_params
      }
    end

    def routes
      view = helpers
      return view.recording_studio_attachable if view.respond_to?(:recording_studio_attachable)
      if view.respond_to?(:main_app) && view.main_app.respond_to?(:recording_studio_attachable)
        return view.main_app.recording_studio_attachable
      end

      Engine.routes.url_helpers
    end

    def empty_output
      return empty if empty?
      return ERB::Util.html_escape(@empty_text) if @empty_text.present?

      nil
    end
  end
end
