# frozen_string_literal: true

require_relative "attachment_file_buttons_helper"
require_relative "attachment_collections_helper"
require_relative "providers_helper"

module RecordingStudioAttachable
  # rubocop:disable Metrics/ModuleLength -- helpers include JS i18n payloads for upload/picker
  module ApplicationHelper
    include AttachmentFileButtonsHelper
    include AttachmentCollectionsHelper
    include ProvidersHelper
    include FileListHelper

    def current_attachable_actor
      RecordingStudioAttachable::CurrentActor.for(self)
    end

    def authorized_attachment_preview_path(recording, variant_name)
      attachment = recording&.recordable
      return if attachment.blank?
      return unless attachment.respond_to?(:preview_target_named)
      return if attachment.preview_target_named(variant_name).blank?

      rails_url = attachable_routes.attachment_preview_file_path(recording, variant_name: variant_name)
      return PreviewCache.versioned_url(rails_url, attachment) unless attachment.respond_to?(:url_for_variant)

      attachment.url_for_variant(variant_name, rails_url: rails_url)
    end

    def prepare_stored_variant_urls(recordings, variant_name, scope: nil)
      PreviewPaths.prepare(recordings, variant_name, self, scope: scope)
    end

    def stored_attachment_variant_url(recording, variant_name)
      PreviewPaths.stored_url(recording, variant_name, self)
    end

    def authorized_attachment_file_path(recording)
      rails_url = attachable_routes.attachment_file_path(recording)
      attachment = recording.respond_to?(:recordable) ? recording.recordable : nil
      return rails_url unless attachment.respond_to?(:original_url)

      attachment.original_url(rails_url: rails_url)
    end

    def attachable_attachment_path(attachment_recording, **options)
      attachable_routes.attachment_path(attachment_recording, **options)
    end

    def attachable_attachment_imports_path(recording, **options)
      attachable_routes.recording_attachment_imports_path(recording, **options)
    end

    def attachable_recording_attachment_upload_path(recording, **options)
      attachable_routes.recording_attachment_upload_path(recording, **options)
    end

    def attachable_upload_type_labels(content_types)
      Array(content_types).map { |content_type| attachable_upload_type_label(content_type) }
    end

    def upload_provider_launcher_modules(providers)
      Array(providers).select(&:client_picker?).filter_map(&:launcher_module).uniq
    end

    def attachable_js_i18n(english_by_key)
      english_by_key.each_with_object({}) do |(key, english), payload|
        payload[key] = RecordingStudioAttachable::Copy.t(key, default: english)
      end
    end

    # rubocop:disable Metrics/MethodLength, Style/FormatStringToken -- I18n/JS tokens match en.yml %{name} form
    def attachable_upload_js_i18n
      attachable_js_i18n(
        "js.provider_unavailable" => "This upload provider is not available on this page.",
        "js.could_not_open_picker" => "Could not open the provider picker.",
        "js.finalization_failed" => "Finalization failed",
        "js.remote_file" => "Remote file",
        "js.file_exceeds_max_size" => "File exceeds the maximum allowed size",
        "js.type_not_allowed" => "%{type} is not allowed. Allowed types: %{types}",
        "js.unknown_type" => "Unknown type",
        "js.could_not_prepare_file" => "Could not prepare file for upload",
        "js.max_files_up_to" => "You can upload up to %{count} %{noun} at a time",
        "js.file_noun.one" => "file",
        "js.file_noun.other" => "files",
        "js.importing_from" => "Importing from %{provider}",
        "js.authentication_failed" => "Authentication failed.",
        "js.could_not_load_bootstrap" => "Could not load provider bootstrap data.",
        "js.optimizing_before_upload" => "Optimizing image before upload…",
        "js.uploading_name" => "Uploading %{name}",
        "js.remove_from_queue" => "Remove from upload queue",
        "js.remove_name_from_queue" => "Remove %{name} from upload queue",
        "js.retry" => "Retry",
        "js.progress" => "Progress",
        "js.cloud_import" => "Cloud import",
        "js.file_size" => "%{size} KB",
        "js.file_badge" => "FILE",
        "js.cloud" => "Cloud",
        "js.import_queued" => "Import queued",
        "js.creating_attachment" => "Creating attachment",
        "js.import_complete" => "Import complete",
        "js.import_failed" => "Import failed",
        "js.ready_to_import" => "Ready to import"
      )
    end

    def attachable_picker_js_i18n
      attachable_js_i18n(
        "picker.unable_to_add_image" => "Unable to add image",
        "picker.upload_completed_without_attachment" => "Upload completed without an attachment payload",
        "js.provider_unavailable" => "This upload provider is not available on this page.",
        "js.could_not_open_picker" => "Could not open the provider picker.",
        "js.remote_file" => "Remote file",
        "js.authentication_failed" => "Authentication failed.",
        "js.could_not_load_bootstrap" => "Could not load provider bootstrap data.",
        "js.optimizing_complete_uploading" => "Optimizing complete. Uploading %{name}…",
        "js.progress" => "Progress",
        "js.uploading_name" => "Uploading %{name}",
        "js.upload_failed" => "Upload failed",
        "providers.popup_blocked" => "The sign-in popup was blocked. Allow popups and try again.",
        "picker.uploading_name" => "Uploading: %{name}…",
        "picker.uploading_of_name" => "Uploading %{index} of %{total}: %{name}…",
        "picker.uploaded_name" => "%{name} uploaded",
        "picker.image_name" => "Image",
        "picker.added.one" => "Added %{count} image",
        "picker.added.other" => "Added %{count} images"
      )
    end

    def attachable_revision_js_i18n
      attachable_js_i18n(
        "js.optimizing_complete_uploading" => "Optimizing complete. Uploading %{name}…",
        "revision.uploading_name" => "Uploading %{name}…",
        "revision.name_is_ready" => "%{name} is ready.",
        "js.upload_failed" => "Upload failed",
        "revision.waiting" => "Waiting for the replacement upload to finish…"
      )
    end

    def attachable_tiptap_js_i18n
      attachable_js_i18n(
        "tiptap.describe_image" => "Describe image",
        "tiptap.save_alt_text" => "Save alt text",
        "tiptap.align_left" => "Align left",
        "tiptap.align_center" => "Align center",
        "tiptap.align_right" => "Align right",
        "tiptap.alt" => "Alt",
        "tiptap.remove_image" => "Remove image",
        "tiptap.edit_alt_text" => "Edit alt text",
        "tiptap.insert_image" => "Insert image",
        "tiptap.image_size" => "%{size} image size",
        "tiptap.sizes.small" => "Small",
        "tiptap.sizes.medium" => "Medium",
        "tiptap.sizes.large" => "Large"
      )
    end
    # rubocop:enable Metrics/MethodLength, Style/FormatStringToken

    def attachable_collection_js_i18n
      attachable_js_i18n(
        "collection.saved" => "Saved",
        "flashes.could_not_save" => "Could not save."
      )
    end

    def attachable_download_attachment_path(recording)
      attachable_routes.download_attachment_path(recording)
    end

    def attachable_enlarged_preview_path(recording)
      stored_attachment_variant_url(recording, :large).presence ||
        authorized_attachment_preview_path(recording, :large)
    end

    def attachable_blob_dimensions(attachment)
      blob = attachment_blob_for_dimensions(attachment)
      return if blob.blank?

      RecordingStudioAttachable::ImageSize.from_metadata(blob)
    end

    def attachable_image_loading(index, eager_count:)
      index.to_i < eager_count ? nil : "lazy"
    end

    def attachable_preview_image_tag(src, alt:, css_class:, attachment: nil, loading: nil, deferred: false, data: {}) # rubocop:disable Metrics/ParameterLists
      return if src.blank?

      options = attachable_image_tag_options(alt:, css_class:, attachment:, data:)
      return deferred_preview_image_tag(src, options, data) if deferred

      options[:loading] = loading if loading.present?
      image_tag(src, **options)
    end

    def attachable_deferred_modal_image_tag(src, modal_id:, alt:, css_class:, attachment: nil)
      return if src.blank?

      tag.img(**attachable_image_tag_options(alt:, css_class:, attachment:, data: deferred_modal_image_data(src, modal_id)))
    end

    private

    def deferred_modal_image_data(src, modal_id)
      {
        controller: "recording-studio-attachable--deferred-image",
        recording_studio_attachable__deferred_image_src_value: src,
        recording_studio_attachable__deferred_image_modal_id_value: modal_id,
        deferred_modal_image: true
      }
    end

    def deferred_preview_image_tag(src, options, data)
      options[:data] = data.merge(deferred_src: src)
      tag.img(**options)
    end

    def attachable_image_tag_options(alt:, css_class:, attachment:, data:)
      dimensions = attachable_blob_dimensions(attachment)
      {
        alt: alt,
        class: css_class,
        width: dimensions&.first,
        height: dimensions&.last,
        data: data
      }.compact
    end

    def attachment_blob_for_dimensions(attachment)
      return unless attachment.respond_to?(:file)

      file = attachment.file
      return unless file.respond_to?(:blob)

      file.blob
    end

    def attachable_upload_type_label(content_type)
      case content_type
      when "image/*" then t("recording_studio.attachable.upload.type_images")
      when "application/pdf" then t("recording_studio.attachable.upload.type_pdfs")
      when "text/plain" then t("recording_studio.attachable.upload.type_text_files")
      else content_type
      end
    end

    def attachable_routes
      if respond_to?(:recording_studio_attachable, true)
        recording_studio_attachable
      else
        RecordingStudioAttachable::Engine.routes.url_helpers
      end
    end
  end
  # rubocop:enable Metrics/ModuleLength
end
