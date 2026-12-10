# frozen_string_literal: true

require "test_helper"
require "i18n"
require "recording_studio_attachable/attachment_file_facts"
require_relative "../app/helpers/recording_studio_attachable/application_helper"

class AttachmentCollectionI18nTest < Minitest::Test
  def setup
    @previous_backend = I18n.backend
    @previous_available = I18n.available_locales
    @previous_locale = I18n.locale
    I18n.available_locales = Array(I18n.available_locales) | %i[en fr]
    I18n.backend = I18n::Backend::Simple.new
    gem_locale = File.expand_path("../config/locales/en.yml", __dir__)
    I18n.backend.load_translations(gem_locale)
    I18n.locale = :en
  end

  def teardown
    I18n.backend = @previous_backend
    I18n.available_locales = @previous_available
    I18n.locale = @previous_locale
  end

  def test_empty_messages_constants_stay_english_public_api
    assert_equal "No images yet.", RecordingStudioAttachable::AttachmentCollection::EMPTY_MESSAGES.fetch(:images)
    assert_equal "Nothing here yet.", RecordingStudioAttachable::AttachmentCollection::EMPTY_MESSAGES.fetch(:attachments)
  end

  def test_empty_message_method_returns_main_literal_english
    collection = RecordingStudioAttachable::AttachmentCollection.allocate
    collection.instance_variable_set(:@association, :images)
    collection.instance_variable_set(:@empty_message, nil)

    assert_equal "No images yet.", collection.empty_message

    I18n.backend.store_translations(
      :fr,
      {
        recording_studio: {
          attachable: {
            collection: {
              empty_messages: {
                images: "Pas encore d'images.",
                files: "Pas encore de fichiers.",
                attachments: "Rien pour l'instant."
              }
            }
          }
        }
      }
    )
    I18n.with_locale(:fr) do
      assert_equal "No images yet.", collection.empty_message
      assert_equal(
        "Pas encore d'images.",
        RecordingStudioAttachable::Copy.empty_message_for(:images, english: collection.empty_message)
      )
      assert_equal(
        "Pas encore de fichiers.",
        RecordingStudioAttachable::Copy.empty_message_for(:files, english: "No files yet.")
      )
      assert_equal(
        "Rien pour l'instant.",
        RecordingStudioAttachable::Copy.empty_message_for(:attachments, english: "Nothing here yet.")
      )
      assert_equal "Bring your own.", RecordingStudioAttachable::Copy.empty_message_for(:images, english: "Bring your own.")
    end
  end

  def test_remove_label_method_returns_main_literal_english
    collection = RecordingStudioAttachable::AttachmentCollection.allocate
    collection.instance_variable_set(:@remove_label, nil)
    assert_equal "Trash", collection.remove_label

    collection.instance_variable_set(:@remove_label, "Remove from here")
    assert_equal "Remove from here", collection.remove_label

    I18n.backend.store_translations(
      :fr,
      { recording_studio: { attachable: { collection: { trash: "Corbeille" } } } }
    )
    I18n.with_locale(:fr) do
      collection.instance_variable_set(:@remove_label, nil)
      assert_equal "Trash", collection.remove_label
      assert_equal "Corbeille", RecordingStudioAttachable::Copy.translate_remove_label(collection.remove_label)
      assert_equal "Remove from here", RecordingStudioAttachable::Copy.translate_remove_label("Remove from here")
      assert_equal "Custom", RecordingStudioAttachable::Copy.translate_remove_label("Custom")
    end
  end

  def test_display_labels_constant_left_as_is
    assert_equal(
      { list: "List", carousel: "Slides", grid: "Grid" },
      RecordingStudioAttachable::AttachmentCollectionDisplay::LABELS
    )
    assert_equal "Slides", RecordingStudioAttachable::AttachmentCollectionDisplay.label(:carousel)
  end

  def test_type_label_shown_in_file_facts_uses_the_mime_key
    assert_equal "JPEG", RecordingStudioAttachable::AttachmentFileFacts::TYPE_LABELS.fetch("image/jpeg")

    facts = file_facts("image/jpeg")
    tiff = file_facts("image/tiff")
    assert_equal "JPEG", facts.type_label
    assert_equal "TIFF", tiff.type_label

    I18n.backend.store_translations(
      :fr,
      { recording_studio: { attachable: { file_facts: { types: { "image/jpeg" => "JPEG-FR" } } } } }
    )
    I18n.with_locale(:fr) do
      assert_equal "JPEG-FR", facts.type_label
      assert_equal ["JPEG-FR"], facts.labels
      assert_equal "TIFF", tiff.type_label
    end
  end

  def test_listing_uses_the_parent_title
    listing = File.read(
      File.expand_path("../app/views/recording_studio_attachable/recording_attachments/index.html.erb", __dir__)
    )
    assert_includes listing, "parent_recordable.respond_to?(:title) && parent_recordable.title.present?"
    refute_includes listing, "Placement"
  end

  def test_collection_views_keep_main_structure_and_translate_at_value_sites
    editor = File.read(
      File.expand_path(
        "../app/views/recording_studio_attachable/attachment_collections/_editor.html.erb",
        __dir__
      )
    )
    grid = File.read(
      File.expand_path(
        "../app/views/recording_studio_attachable/attachment_collections/_grid.html.erb",
        __dir__
      )
    )
    facts = File.read(
      File.expand_path(
        "../app/views/recording_studio_attachable/attachment_collections/_file_facts.html.erb",
        __dir__
      )
    )

    assert_includes editor, "Copy.empty_message_for(collection.association, english: collection.empty_message)"
    refute_includes editor, "empty_message_overridden?"
    assert_includes editor, "Copy.translate_remove_label(collection.remove_label)"
    assert_includes grid, "Copy.translate_remove_label(collection.remove_label)"
    assert_includes grid, "Copy.image_name_fallback"
    refute_includes editor, "Copy.remove_label(placement:"
    refute_includes grid, "Copy.remove_label(placement:"
    assert_includes facts, "facts.labels.any?"
    assert_includes facts, "facts.labels.each"
    refute_includes facts, "display_labels"
    refute_includes facts, "content_type_key"
  end

  def test_file_updated_notice_uses_the_nested_flash_key
    I18n.backend.store_translations(
      :en,
      { recording_studio_attachable: { attachment_file_buttons: { updated: "LEGACY updated" } } }
    )
    I18n.backend.store_translations(
      :fr,
      { recording_studio: { attachable: { flashes: { file_updated: "Fichier mis à jour" } } } }
    )
    host = Class.new do
      include RecordingStudioAttachable::AttachmentFileButtonResponses
    end.new

    assert_equal "File updated", host.send(:attachment_file_updated_notice)
    I18n.with_locale(:fr) do
      assert_equal "Fichier mis à jour", host.send(:attachment_file_updated_notice)
    end
  end

  def test_picker_payload_carries_status_popup_and_upload_failure_copy
    helper = Object.new.extend(RecordingStudioAttachable::ApplicationHelper)
    I18n.backend.store_translations(
      :fr,
      {
        recording_studio: {
          attachable: {
            js: { upload_failed: "Échec de l'envoi" },
            providers: { popup_blocked: "Popup bloquée." }
          }
        }
      }
    )

    english = helper.attachable_picker_js_i18n
    assert_equal "Upload failed", english.fetch("js.upload_failed")
    assert_equal "The sign-in popup was blocked. Allow popups and try again.", english.fetch("providers.popup_blocked")
    assert_equal "This upload provider is not available on this page.", english.fetch("js.provider_unavailable")
    assert_equal "Authentication failed.", english.fetch("js.authentication_failed")
    assert_equal "Remote file", english.fetch("js.remote_file")
    assert_equal "Optimizing complete. Uploading %{name}…", english.fetch("js.optimizing_complete_uploading") # rubocop:disable Style/FormatStringToken

    upload = helper.attachable_upload_js_i18n
    refute upload.key?("js.importing")
    assert_equal "Importing from %{provider}", upload.fetch("js.importing_from") # rubocop:disable Style/FormatStringToken

    I18n.with_locale(:fr) do
      translated = helper.attachable_picker_js_i18n
      assert_equal "Échec de l'envoi", translated.fetch("js.upload_failed")
      assert_equal "Popup bloquée.", translated.fetch("providers.popup_blocked")
    end
  end

  # rubocop:disable Style/FormatStringToken -- I18n interpolation tokens match en.yml
  def test_script_payloads_use_whole_templates_and_a_locale_override
    helper = Object.new.extend(RecordingStudioAttachable::ApplicationHelper)
    I18n.backend.store_translations(
      :fr,
      {
        recording_studio: {
          attachable: {
            tiptap: {
              insert_image: "Insérer une image",
              image_size: "Taille %{size}",
              sizes: { small: "Petite" }
            },
            revision: {
              name_is_ready: "%{name} est prêt.",
              waiting: "En attente du remplacement…"
            },
            picker: {
              added: { one: "%{count} image ajoutée", other: "%{count} images ajoutées" },
              uploading_name: "Envoi : %{name}…"
            }
          }
        }
      }
    )

    tiptap = helper.attachable_tiptap_js_i18n
    assert_equal "Describe image", tiptap.fetch("tiptap.describe_image")
    assert_equal "Save alt text", tiptap.fetch("tiptap.save_alt_text")
    assert_equal "Align left", tiptap.fetch("tiptap.align_left")
    assert_equal "Align center", tiptap.fetch("tiptap.align_center")
    assert_equal "Align right", tiptap.fetch("tiptap.align_right")
    assert_equal "Alt", tiptap.fetch("tiptap.alt")
    assert_equal "Remove image", tiptap.fetch("tiptap.remove_image")
    assert_equal "Edit alt text", tiptap.fetch("tiptap.edit_alt_text")
    assert_equal "Insert image", tiptap.fetch("tiptap.insert_image")
    assert_equal "%{size} image size", tiptap.fetch("tiptap.image_size") # rubocop:disable Style/FormatStringToken
    assert_equal "Small", tiptap.fetch("tiptap.sizes.small")
    assert_equal "Medium", tiptap.fetch("tiptap.sizes.medium")
    assert_equal "Large", tiptap.fetch("tiptap.sizes.large")

    revision = helper.attachable_revision_js_i18n
    assert_equal "Uploading %{name}…", revision.fetch("revision.uploading_name") # rubocop:disable Style/FormatStringToken
    assert_equal "Uploading %{index} of %{total}", revision.fetch("revision.uploading_count") # rubocop:disable Style/FormatStringToken
    assert_equal "You can upload up to %{count} %{noun} at a time", revision.fetch("js.max_files_up_to") # rubocop:disable Style/FormatStringToken
    assert_equal "file", revision.fetch("js.file_noun.one")
    assert_equal "files", revision.fetch("js.file_noun.other")
    assert_equal "%{name} is ready.", revision.fetch("revision.name_is_ready") # rubocop:disable Style/FormatStringToken
    assert_equal "Upload failed", revision.fetch("js.upload_failed")
    assert_equal "Waiting for the replacement upload to finish…", revision.fetch("revision.waiting")
    assert_equal "Optimizing complete. Uploading %{name}…", revision.fetch("js.optimizing_complete_uploading") # rubocop:disable Style/FormatStringToken

    picker = helper.attachable_picker_js_i18n
    assert_equal "Added %{count} image", picker.fetch("picker.added.one") # rubocop:disable Style/FormatStringToken
    assert_equal "Added %{count} images", picker.fetch("picker.added.other") # rubocop:disable Style/FormatStringToken
    assert_equal "Uploading: %{name}…", picker.fetch("picker.uploading_name") # rubocop:disable Style/FormatStringToken
    assert_equal "Uploading %{index} of %{total}: %{name}…", picker.fetch("picker.uploading_of_name") # rubocop:disable Style/FormatStringToken
    assert_equal "%{name} uploaded", picker.fetch("picker.uploaded_name") # rubocop:disable Style/FormatStringToken
    assert_equal "Image", picker.fetch("picker.image_name")

    I18n.with_locale(:fr) do
      assert_equal "Insérer une image", helper.attachable_tiptap_js_i18n.fetch("tiptap.insert_image")
      assert_equal "Taille %{size}", helper.attachable_tiptap_js_i18n.fetch("tiptap.image_size") # rubocop:disable Style/FormatStringToken
      assert_equal "Petite", helper.attachable_tiptap_js_i18n.fetch("tiptap.sizes.small")
      assert_equal "%{name} est prêt.", helper.attachable_revision_js_i18n.fetch("revision.name_is_ready") # rubocop:disable Style/FormatStringToken
      assert_equal "En attente du remplacement…", helper.attachable_revision_js_i18n.fetch("revision.waiting")
      assert_equal "%{count} image ajoutée", helper.attachable_picker_js_i18n.fetch("picker.added.one") # rubocop:disable Style/FormatStringToken
      assert_equal "%{count} images ajoutées", helper.attachable_picker_js_i18n.fetch("picker.added.other") # rubocop:disable Style/FormatStringToken
      assert_equal "Envoi : %{name}…", helper.attachable_picker_js_i18n.fetch("picker.uploading_name") # rubocop:disable Style/FormatStringToken
    end
  end
  # rubocop:enable Style/FormatStringToken

  # rubocop:disable Style/FormatStringToken -- I18n interpolation tokens match en.yml
  def test_count_flashes_and_queue_size_follow_the_locale
    helper = Object.new.extend(RecordingStudioAttachable::ApplicationHelper)
    I18n.backend.store_translations(
      :fr,
      {
        recording_studio: {
          attachable: {
            flashes: {
              removed_count: { one: "%{count} pièce retirée.", other: "%{count} pièces retirées." },
              uploaded_count: { one: "%{count} pièce envoyée.", other: "%{count} pièces envoyées." },
              imported_count: { one: "%{count} pièce importée.", other: "%{count} pièces importées." }
            },
            js: { file_size: "%{size} Ko" }
          }
        }
      }
    )

    assert_equal "Removed 1 attachment.", RecordingStudioAttachable::Copy.t("flashes.removed_count", count: 1, default: "missing")
    assert_equal "Removed 3 attachments.", RecordingStudioAttachable::Copy.t("flashes.removed_count", count: 3, default: "missing")
    assert_equal "Uploaded 1 attachment.", RecordingStudioAttachable::Copy.t("flashes.uploaded_count", count: 1, default: "missing")
    assert_equal "Imported 2 attachments.", RecordingStudioAttachable::Copy.t("flashes.imported_count", count: 2, default: "missing")
    assert_equal "%{size} KB", helper.attachable_upload_js_i18n.fetch("js.file_size")

    I18n.with_locale(:fr) do
      assert_equal "1 pièce retirée.", RecordingStudioAttachable::Copy.t("flashes.removed_count", count: 1, default: "missing")
      assert_equal "2 pièces retirées.", RecordingStudioAttachable::Copy.t("flashes.removed_count", count: 2, default: "missing")
      assert_equal "1 pièce envoyée.", RecordingStudioAttachable::Copy.t("flashes.uploaded_count", count: 1, default: "missing")
      assert_equal "4 pièces importées.", RecordingStudioAttachable::Copy.t("flashes.imported_count", count: 4, default: "missing")
      assert_equal "%{size} Ko", helper.attachable_upload_js_i18n.fetch("js.file_size")
    end

    script = File.read(
      File.expand_path(
        "../app/javascript/controllers/recording_studio_attachable/upload_controller.js",
        __dir__
      )
    )
    assert_includes script, 'this.i18nFormat("js.file_size", "%{size} KB"'
    refute_includes script, "/ 1024)} KB"
  end
  # rubocop:enable Style/FormatStringToken

  private

  def file_facts(content_type)
    attachment = Object.new
    attachment.define_singleton_method(:content_type) { content_type }
    attachment.define_singleton_method(:respond_to?) { |name, *| name.to_sym == :content_type || super(name) }
    RecordingStudioAttachable::AttachmentFileFacts.new(attachment)
  end
end
