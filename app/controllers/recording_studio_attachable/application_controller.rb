# frozen_string_literal: true

require "uri"

module RecordingStudioAttachable
  class ApplicationController < (defined?(::ApplicationController) ? ::ApplicationController : ActionController::Base)
    PROVIDER_EVENT_STORAGE_KEY = "recording-studio-attachable:provider-event"
    OWNER_UNAVAILABLE_READS = {
      "attachments" => %w[show file download preview],
      "recording_attachments" => %w[index],
      "attachment_pickers" => %w[index]
    }.freeze

    include RecordingStudio::ControllerLayout

    protect_from_forgery with: :exception
    recording_studio_layout { RecordingStudioAttachable.configuration.layout }

    rescue_from RecordingStudioAttachable::Authorization::NotAuthorizedError, with: :handle_not_authorized
    rescue_from RecordingStudioAttachable::Authorization::OwnerUnavailableError, with: :handle_owner_unavailable
    rescue_from ActiveRecord::RecordNotFound, with: :handle_record_not_found

    helper_method :current_attachable_actor
    helper_method :embedded_upload_provider_request?
    helper_method :attachment_redirect_params
    helper_method :attachment_navigation_params
    helper_method :attachment_page_nav_anchor_url
    helper_method :authorized_attachment_file_path
    helper_method :authorized_attachment_preview_path
    helper_method :prepare_stored_variant_urls
    helper_method :stored_attachment_variant_url
    helper_method :provider_csrf_token

    def provider_csrf_token
      form_authenticity_token
    end

    private

    def current_attachable_actor
      return Current.actor if defined?(Current) && Current.respond_to?(:actor)
      return current_user if respond_to?(:current_user, true)

      nil
    end

    def current_attachable_impersonator
      return Current.impersonator if defined?(Current) && Current.respond_to?(:impersonator)

      nil
    end

    def find_recording(id = params[:recording_id])
      RecordingStudio::Recording.find(id)
    end

    def find_attachment_recording(id = params[:id])
      recording = RecordingStudio::Recording.find(id)
      raise ActiveRecord::RecordNotFound unless recording.recordable_type == "RecordingStudioAttachable::Attachment"

      recording
    end

    def authorize_attachment_action!(action, recording, capability_options: {})
      RecordingStudioAttachable::Authorization.authorize!(
        action: action,
        actor: current_attachable_actor,
        recording: recording,
        capability_options: capability_options
      )
    end

    def authorize_attachment_owner_action!(action, attachment_recording)
      unless RecordingStudioAttachable::Authorization.visible_to?(
        attachment_recording, actor: current_attachable_actor, action: action
      )
        raise RecordingStudioAttachable::Authorization::OwnerUnavailableError, "Not found"
      end

      authorize_attachment_action!(
        action,
        attachable_owner_recording(attachment_recording),
        capability_options: capability_options_for(attachment_recording)
      )
    end

    def handle_not_authorized(exception)
      respond_to do |format|
        format.html do
          redirect_back_or_to(main_app.root_path, alert: exception.message)
        end
        format.json { render json: { error: exception.message }, status: :forbidden }
      end
    end

    def handle_owner_unavailable(exception)
      return handle_not_authorized(exception) unless read_attachment_request?

      respond_to do |format|
        format.json { render json: { error: Copy.t("flashes.not_found", default: "Not found") }, status: :not_found }
        format.any { head :not_found }
      end
    end

    def read_attachment_request?
      OWNER_UNAVAILABLE_READS.fetch(controller_name, []).include?(action_name)
    end

    def handle_record_not_found
      respond_to do |format|
        format.html do
          redirect_back_or_to(
            main_app.root_path,
            alert: Copy.t("flashes.attachment_resource_not_found", default: "Attachment resource not found")
          )
        end
        format.json do
          render json: { error: Copy.t("flashes.not_found", default: "Not found") }, status: :not_found
        end
      end
    end

    def attachable_owner_recording(recording)
      RecordingStudioAttachable::Authorization.owner_recording_for(recording)
    end

    def capability_options_for(recording)
      owner_type = RecordingStudioAttachable::Authorization.owner_type_for(recording)
      return {} if owner_type.blank? || !defined?(RecordingStudio)

      RecordingStudio.capability_options(:attachable, for_type: owner_type) || {}
    end

    def image_too_large_message
      RecordingStudioAttachable::ImageLimits.refusal_message(
        max_image_pixels: @max_image_pixels,
        max_image_longest_side: @max_image_longest_side
      )
    end

    def configured_attachable_option(recording, option_name)
      capability_options_for(recording).fetch(option_name) do
        RecordingStudioAttachable.configuration.public_send(option_name)
      end
    end

    def configured_upload_providers(recording)
      RecordingStudioAttachable.configuration.upload_providers.select do |provider|
        provider.render?(view_context: view_context, recording: recording)
      end
    end

    def authorized_attachment_file_path(recording)
      rails_url = attachment_file_path(recording)
      attachment = recording.respond_to?(:recordable) ? recording.recordable : nil
      return rails_url unless attachment.respond_to?(:original_url)

      attachment.original_url(rails_url: rails_url)
    end

    def authorized_attachment_preview_path(recording, variant_name)
      attachment = recording&.recordable
      return if attachment.blank?
      return unless attachment.respond_to?(:preview_target_named)
      return if attachment.preview_target_named(variant_name).blank?

      rails_url = attachment_preview_file_path(recording, variant_name: variant_name)
      return PreviewCache.versioned_url(rails_url, attachment) unless attachment.respond_to?(:url_for_variant)

      attachment.url_for_variant(variant_name, rails_url: rails_url)
    end

    def prepare_stored_variant_urls(recordings, variant_name)
      PreviewPaths.prepare(recordings, variant_name, self)
    end

    def stored_attachment_variant_url(recording, variant_name)
      PreviewPaths.stored_url(recording, variant_name, self)
    end

    def authorized_attachment_inline_variant_urls(recording)
      {
        small: authorized_attachment_preview_or_file_path(recording, :small),
        medium: authorized_attachment_preview_or_file_path(recording, :med),
        large: authorized_attachment_preview_or_file_path(recording, :large)
      }
    end

    def authorized_attachment_preview_or_file_path(recording, variant_name)
      preview_path = authorized_attachment_preview_path(recording, variant_name)
      return preview_path if preview_path.present?
      return if image_variants_blocked?(recording)

      authorized_attachment_file_path(recording)
    end

    def image_variants_blocked?(recording)
      attachment = recording.respond_to?(:recordable) ? recording.recordable : nil
      attachment.respond_to?(:variants_allowed?) && !attachment.variants_allowed?
    end

    def attachment_redirect_params(fallback_return_to: nil)
      mode = params[:redirect_mode].to_s.presence
      return {} if mode.blank?

      return_to = params[:return_to].presence
      return_to = fallback_return_to if mode == "referer" && return_to.blank?

      {
        redirect_mode: mode,
        return_to: validated_local_redirect_target(return_to)
      }.compact_blank
    end

    def attachment_navigation_params(fallback_return_to: request.referer)
      attachment_redirect_params(fallback_return_to: fallback_return_to)
    end

    def attachment_page_nav_anchor_url(fallback:, fallback_return_to: request.referer)
      attachment_navigation_params(fallback_return_to: fallback_return_to)[:return_to].presence || fallback
    end

    def upload_provider_request_params
      {
        embed: (embedded_upload_provider_request? ? "modal" : nil),
        provider_key: current_upload_provider_key,
        provider_modal_id: current_upload_provider_modal_id
      }.compact
    end

    def upload_flow_params(fallback_return_to: nil)
      upload_provider_request_params.merge(attachment_redirect_params(fallback_return_to: fallback_return_to))
    end

    def resolved_attachment_redirect_path(recording)
      redirect_params = attachment_redirect_params

      case redirect_params[:redirect_mode]
      when "return_to", "referer"
        redirect_params[:return_to] || default_attachment_redirect_path(recording)
      else
        default_attachment_redirect_path(recording)
      end
    end

    def default_attachment_redirect_path(recording)
      return recording_studio_attachable.recording_attachments_path(recording) if respond_to?(:recording_studio_attachable, true)

      recording_attachments_path(recording)
    end

    def embedded_upload_provider_request?
      params[:embed].to_s == "modal"
    end

    def current_upload_provider_key
      params[:provider_key].presence
    end

    def current_upload_provider_modal_id
      params[:provider_modal_id].presence
    end

    def render_upload_provider_modal_event(type:, redirect_path: nil, reload_url: nil, provider_key: current_upload_provider_key,
                                           modal_id: current_upload_provider_modal_id, close_window: false, status: :ok)
      payload = {
        namespace: "recording-studio-attachable",
        type: type,
        providerKey: provider_key,
        modalId: modal_id,
        redirectPath: redirect_path,
        reloadUrl: reload_url
      }.compact
      payload_json = ERB::Util.json_escape(payload.to_json)

      render body: upload_provider_modal_event_page(payload_json:, close_window:),
             content_type: Mime[:html],
             layout: false,
             status: status
    end

    def upload_provider_modal_event_page(payload_json:, close_window:)
      close_window_script = close_window ? "window.close();" : ""

      <<~HTML
        <!DOCTYPE html>
        <html>
          <head>
            <meta charset="utf-8">
            <title>#{ERB::Util.html_escape(Copy.t('layout.title', default: 'Recording Studio Attachable'))}</title>
          </head>
          <body>
            <script>
              (() => {
                const payload = #{payload_json};
                const storageKey = "#{PROVIDER_EVENT_STORAGE_KEY}";
                const channelName = `${storageKey}:channel`;
                const targets = [];

                if (window.opener) targets.push(window.opener);
                if (window.parent && window.parent !== window) targets.push(window.parent);

                targets.forEach((target) => {
                  try {
                    target.postMessage(payload, window.location.origin);
                  } catch (_error) {
                  }
                });

                try {
                  window.localStorage.setItem(storageKey, JSON.stringify({ payload, sentAt: Date.now() }));
                } catch (_error) {
                }

                if (window.BroadcastChannel) {
                  try {
                    const channel = new window.BroadcastChannel(channelName);
                    channel.postMessage(payload);
                    channel.close();
                  } catch (_error) {
                  }
                }

                #{close_window_script}
              })();
            </script>
            <p>#{ERB::Util.html_escape(Copy.t('flashes.returning_to_upload', default: 'Returning to the upload page…'))}</p>
          </body>
        </html>
      HTML
    end

    def validated_local_redirect_target(target)
      return if target.blank?

      uri = URI.parse(target.to_s)
      return unless valid_local_redirect_uri?(uri)

      [uri.path, uri.query.presence && "?#{uri.query}", uri.fragment.presence && "##{uri.fragment}"].compact.join
    rescue URI::InvalidURIError
      nil
    end

    def valid_local_redirect_uri?(uri)
      return false unless uri.path&.start_with?("/")
      return false if uri.host.present? && !same_origin_redirect_uri?(uri)
      return false if uri.scheme.present? && !same_origin_redirect_uri?(uri)

      true
    end

    def same_origin_redirect_uri?(uri)
      base_uri = URI.parse(request.base_url)
      uri.scheme == base_uri.scheme && uri.host == base_uri.host && uri.port == base_uri.port
    rescue URI::InvalidURIError
      false
    end
  end
end
