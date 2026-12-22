# frozen_string_literal: true

require "test_helper"
require "yaml"
require "i18n"

class LocalesTest < Minitest::Test
  # rubocop:disable Style/FormatStringToken -- I18n interpolation tokens match en.yml
  EXPECTED_KEYS = {
    "navigation.back" => "Back",
    "navigation.return_to_source" => "Return to source page",
    "layout.title" => "Recording Studio Attachable",
    "library.title" => "Library",
    "library.upload" => "Upload",
    "library.grid" => "Grid",
    "library.list" => "List",
    "library.view_mode" => "View mode",
    "library.search_placeholder" => "Search",
    "library.search_aria" => "Search attachments",
    "library.empty_title" => "Nothing uploaded yet",
    "library.empty_search_title" => "Nothing found",
    "library.empty_subtitle" => "Upload files to start building this library.",
    "library.loading_more_attachments" => "Loading more attachments...",
    "library.loading_more_rows" => "Loading more rows...",
    "attachments.download" => "Download",
    "attachments.download_aria" => "Download attachment",
    "attachments.trash" => "Trash",
    "attachments.trash_aria" => "Trash attachment",
    "attachments.preview_column" => "Preview",
    "attachments.name_column" => "Name",
    "attachments.actions_column" => "Actions",
    "attachments.preview_unavailable" => "Preview unavailable",
    "attachments.image_fallback" => "IMAGE",
    "attachments.file_fallback" => "FILE",
    "attachments.name" => "Name",
    "attachments.caption" => "Caption",
    "attachments.credit" => "Credit",
    "attachments.alt_text" => "Alt text",
    "attachments.description" => "Description",
    "attachments.save" => "Save",
    "upload.title" => "Upload",
    "upload.subtitle" => "Allowed file types: %{types} · Max size: %{size}",
    "upload.type_images" => "images",
    "upload.type_pdfs" => "PDFs",
    "upload.type_text_files" => "text files",
    "upload.progress" => "Progress",
    "upload.close" => "Close",
    "upload.remove" => "X",
    "collection.save" => "Save",
    "collection.saved" => "Saved",
    "collection.drag" => "Drag",
    "collection.images_aria" => "Images",
    "collection.edit_aria" => "Edit %{name}",
    "collection.view_aria" => "View %{name}",
    "collection.image_fallback_title" => "Image",
    "collection.image_fallback" => "IMAGE",
    "collection.image_name_fallback" => "image",
    "collection.file_fallback" => "FILE",
    "collection.trash" => "Trash",
    "collection.fields.caption" => "Caption",
    "collection.fields.credit" => "Credit",
    "collection.fields.alt_text" => "Alt text",
    "collection.fields.name" => "Name",
    "collection.fields.description" => "Description",
    "collection.empty_messages.images" => "No images yet.",
    "collection.empty_messages.files" => "No files yet.",
    "collection.empty_messages.attachments" => "Nothing here yet.",
    "collection.displays.list" => "List",
    "collection.displays.carousel" => "Slides",
    "collection.displays.grid" => "Grid",
    "collection.stale_form" => "This form is out of date. Reload the page and try again.",
    "collection.gone" => "One of these is gone. Reload the page and try again.",
    "picker.upload" => "Upload",
    "picker.upload_from_device" => "Upload from device",
    "picker.search_placeholder" => "Search",
    "picker.progress" => "Progress",
    "picker.clear" => "Clear",
    "picker.add_selected" => "Add selected",
    "picker.uploading_name" => "Uploading: %{name}…",
    "picker.uploading_of_name" => "Uploading %{index} of %{total}: %{name}…",
    "picker.uploaded_name" => "%{name} uploaded",
    "picker.image_name" => "Image",
    "picker.added.one" => "Added %{count} image",
    "picker.added.other" => "Added %{count} images",
    "revision.uploading" => "Uploading…",
    "revision.optimizing_complete_uploading" => "Optimizing complete. Uploading…",
    "revision.upload_ready" => "Upload ready.",
    "revision.waiting" => "Waiting for the replacement upload to finish…",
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
    "tiptap.sizes.large" => "Large",
    "flashes.attachment_removed" => "Attachment removed.",
    "flashes.attachment_restored" => "Attachment restored.",
    "flashes.saved" => "Saved.",
    "flashes.saved_short" => "Saved",
    "flashes.file_updated" => "File updated",
    "flashes.could_not_save" => "Could not save.",
    "flashes.attachment_resource_not_found" => "Attachment resource not found",
    "flashes.not_found" => "Not found",
    "errors.content_type_not_allowed" => "is not allowed",
    "errors.attachment_kind_not_enabled" => "is not enabled",
    "file_facts.types.image/jpeg" => "JPEG",
    "file_facts.types.image/png" => "PNG",
    "file_facts.types.application/pdf" => "PDF",
    "providers.connect" => "Connect %{provider}",
    "providers.search" => "Search",
    "providers.disconnect" => "Disconnect",
    "providers.import_selected" => "Import selected",
    "providers.back_to_upload" => "Back to upload page",
    "providers.empty" => "Nothing matched that search.",
    "providers.next_page" => "Next page",
    "providers.title" => "%{provider}",
    "providers.not_available" => "%{provider} isn't available right now",
    "providers.reconnect" => "Reconnect %{provider}"
  }.freeze
  # rubocop:enable Style/FormatStringToken

  def setup
    @previous_load_path = I18n.load_path.dup
    @previous_backend = I18n.backend
    @previous_locale = I18n.locale
    I18n.backend = I18n::Backend::Simple.new
    I18n.backend.load_translations(*Dir[File.join(engine_locales_dir, "*.yml")])
    I18n.locale = :en
  end

  def teardown
    I18n.backend = @previous_backend
    I18n.locale = @previous_locale
    assert_equal @previous_load_path, I18n.load_path,
                 "locales tests must not mutate I18n.load_path"
  end

  def test_engine_ships_only_english_locale_files
    files = Dir[File.join(engine_locales_dir, "*")].map { |path| File.basename(path) }

    assert_equal ["en.yml", "recording_studio_attachable.en.yml"], files.sort
  end

  def test_engine_exposes_english_locale_paths
    locale_path = File.expand_path(File.join(engine_locales_dir, "en.yml"))
    existent = RecordingStudioAttachable::Engine.paths["config/locales"].existent.map { |path| File.expand_path(path) }

    assert_includes existent, locale_path
  end

  def test_lib_sources_do_not_append_i18n_load_path
    lib_root = File.expand_path("../lib", __dir__)
    ruby_files = Dir[File.join(lib_root, "**", "*.rb")]

    refute_empty ruby_files, "expected lib/**/*.rb files to scan"

    ruby_files.each do |path|
      source = File.read(path)

      refute_includes source, "i18n.load_path", "#{path} must not touch i18n.load_path"
      refute_includes source, "I18n.load_path", "#{path} must not touch I18n.load_path"
    end
  end

  def test_english_attachable_keys_resolve_without_missing_translations
    I18n.with_locale(:en) do
      EXPECTED_KEYS.each do |key, english|
        full_key = "recording_studio.attachable.#{key}"
        translation = I18n.t(full_key, default: nil)

        assert_equal english, translation, "#{full_key} should resolve to #{english.inspect}"
        assert_equal english, I18n.t(full_key, raise: true)
      end

      assert_equal(
        "Allowed file types: images · Max size: 25 MB",
        I18n.t("recording_studio.attachable.upload.subtitle", types: "images", size: "25 MB")
      )
      assert_equal "Edit Hero", I18n.t("recording_studio.attachable.collection.edit_aria", name: "Hero")
      assert_equal(
        "Connect My Cloud",
        I18n.t("recording_studio.attachable.providers.connect", provider: "My Cloud")
      )
      assert_equal(
        "Small image size",
        I18n.t("recording_studio.attachable.tiptap.image_size", size: "Small")
      )
      assert_equal "Added 1 image", I18n.t("recording_studio.attachable.picker.added.one", count: 1)
      assert_equal "Added 2 images", I18n.t("recording_studio.attachable.picker.added.other", count: 2)
      assert_equal "Removed 1 attachment.", I18n.t("recording_studio.attachable.flashes.removed_count", count: 1)
      assert_equal "Removed 2 attachments.", I18n.t("recording_studio.attachable.flashes.removed_count", count: 2)
      assert_equal "Uploaded 1 attachment.", I18n.t("recording_studio.attachable.flashes.uploaded_count", count: 1)
      assert_equal "Uploaded 4 attachments.", I18n.t("recording_studio.attachable.flashes.uploaded_count", count: 4)
      assert_equal "Imported 1 attachment.", I18n.t("recording_studio.attachable.flashes.imported_count", count: 1)
      assert_equal "Imported 0 attachments.", I18n.t("recording_studio.attachable.flashes.imported_count", count: 0)
      assert_equal "200 KB", I18n.t("recording_studio.attachable.js.file_size", size: 200)
      assert_equal "Upload ready.", I18n.t("recording_studio.attachable.revision.upload_ready")
      assert_equal "Uploading…", I18n.t("recording_studio.attachable.revision.uploading")
      assert_equal(
        "Optimizing complete. Uploading…",
        I18n.t("recording_studio.attachable.revision.optimizing_complete_uploading")
      )
      assert_equal(
        "Uploading: photo.png…",
        I18n.t("recording_studio.attachable.picker.uploading_name", name: "photo.png")
      )
    end
  end

  def test_mime_type_locale_keys_resolve_without_default
    assert_equal "JPEG", I18n.t("recording_studio.attachable.file_facts.types.image/jpeg", raise: true)
    assert_equal "PNG", I18n.t("recording_studio.attachable.file_facts.types.image/png", raise: true)
    assert_equal "PDF", I18n.t("recording_studio.attachable.file_facts.types.application/pdf", raise: true)
  end

  def test_en_yml_nests_keys_under_recording_studio_attachable
    tree = locale_tree(File.join(engine_locales_dir, "en.yml"), "en")
           .fetch("recording_studio")
           .fetch("attachable")

    assert tree.key?("navigation")
    assert tree.key?("library")
    assert tree.key?("attachments")
    assert tree.key?("upload")
    assert tree.key?("collection")
    assert tree.key?("picker")
    assert tree.key?("providers")
    assert tree.key?("flashes")
    assert tree.key?("errors")
    assert tree.key?("file_facts")
    assert tree.key?("js")
    assert tree.key?("revision")
    assert tree.key?("tiptap")
  end

  def test_legacy_top_level_locale_file_is_unchanged_for_existing_callers
    tree = locale_tree(File.join(engine_locales_dir, "recording_studio_attachable.en.yml"), "en")
           .fetch("recording_studio_attachable")

    assert_equal "Saved", tree.dig("attachments", "updated")
    assert_equal "Used in 1 place", tree.dig("attachments", "used_in", "one")
    refute tree.key?("libraries")
    refute tree.key?("placements")
    refute tree.key?("attachment_file_buttons")
    assert_equal "File updated", I18n.t("recording_studio.attachable.flashes.file_updated")
  end

  def test_copy_legacy_t_prefers_legacy_override
    with_isolated_backend do
      I18n.backend.store_translations(
        :en,
        {
          "recording_studio_attachable" => { "attachments" => { "updated" => "LEGACY Saved" } },
          "recording_studio" => { "attachable" => { "attachments" => { "updated" => "NESTED Saved" } } }
        }
      )

      assert_equal "LEGACY Saved",
                   RecordingStudioAttachable::Copy.legacy_t(
                     "attachments.updated",
                     "attachments.updated",
                     default: "Saved"
                   )
    end
  end

  def test_copy_legacy_t_falls_back_to_nested_when_legacy_missing
    with_isolated_backend do
      I18n.backend.store_translations(
        :en,
        { "recording_studio" => { "attachable" => { "attachments" => { "updated" => "NESTED Saved" } } } }
      )

      assert_equal "NESTED Saved",
                   RecordingStudioAttachable::Copy.legacy_t(
                     "attachments.updated",
                     "attachments.updated",
                     default: "Saved"
                   )
    end
  end

  def test_gemspec_does_not_depend_on_internationalization
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))

    refute_includes gemspec, "recording_studio_internationalization"
  end

  def test_english_locale_leaves_have_a_caller
    unused = english_locale_leaves.reject { |key| locale_leaf_called?(key) }

    assert_empty unused, "English locale leaves with no caller: #{unused.join(', ')}"
  end

  private

  def engine_locales_dir
    File.expand_path("../config/locales", __dir__)
  end

  def locale_tree(path, locale)
    YAML.safe_load_file(path, aliases: true).fetch(locale)
  end

  def english_locale_leaves
    en = locale_tree(File.join(engine_locales_dir, "en.yml"), "en")
         .fetch("recording_studio").fetch("attachable")
    legacy = locale_tree(File.join(engine_locales_dir, "recording_studio_attachable.en.yml"), "en")
             .fetch("recording_studio_attachable")

    flatten_locale_leaves(en) + flatten_locale_leaves(legacy).map { |key| "legacy:#{key}" }
  end

  def flatten_locale_leaves(node, prefix = nil)
    case node
    when Hash
      node.flat_map do |key, value|
        child = prefix ? "#{prefix}.#{key}" : key.to_s
        flatten_locale_leaves(value, child)
      end
    else
      [prefix]
    end
  end

  def locale_leaf_called?(key)
    legacy = key.start_with?("legacy:")
    relative = key.delete_prefix("legacy:")
    called = legacy ? legacy_locale_keys : nested_locale_keys
    prefixes = legacy ? legacy_locale_prefixes : nested_locale_prefixes
    return true if called.include?(relative)
    return true if plural_locale_leaf?(relative, called)
    return true if prefixes.any? { |prefix| relative.start_with?("#{prefix}.") }

    false
  end

  def plural_locale_leaf?(key, called)
    return false unless key.end_with?(".one", ".other")

    called.include?(key.sub(/\.(one|other)\z/, ""))
  end

  def nested_locale_keys
    locale_key_index.fetch(:nested)
  end

  def legacy_locale_keys
    locale_key_index.fetch(:legacy)
  end

  def nested_locale_prefixes
    locale_key_index.fetch(:nested_prefixes)
  end

  def legacy_locale_prefixes
    locale_key_index.fetch(:legacy_prefixes)
  end

  def locale_key_index
    @locale_key_index ||= build_locale_key_index
  end

  def build_locale_key_index
    nested = []
    legacy = []
    nested_prefixes = []
    legacy_prefixes = []

    locale_caller_files.each do |path|
      source = File.read(path)
      javascript = path.end_with?(".js")
      nested.concat(source.scan(%r{recording_studio\.attachable\.([a-z0-9_./+-]+)}).flatten)
      legacy.concat(source.scan(/recording_studio_attachable\.([a-z0-9_.]+)/).flatten)
      nested.concat(source.scan(/Copy\.t\(\s*["']([^"']+)["']/).flatten)
      nested.concat(source.scan(/(?<![\w.])t\(\s*["']([^"']+)["']/).flatten)
      nested.concat(source.scan(/i18n(?:Text|Format)\(\s*(?:[\w.]+\s*,\s*)?["']([^"']+)["']/).flatten)
      nested.concat(source.scan(/["']([a-z0-9_.]+)["']\s*=>/).flatten)
      source.scan(/legacy_t\(\s*["']([^"']+)["']\s*,\s*["']([^"']+)["']/m).each do |legacy_key, nested_key|
        legacy << legacy_key
        nested << nested_key
      end
      nested.concat(source.scan(/["']([a-z0-9_.]+)["']/).flatten) if javascript
      source.scan(/["']((?:recording_studio\.attachable\.|recording_studio_attachable\.)?[a-z0-9_.]+)\.\#\{/).flatten.each do |prefix|
        if prefix.start_with?("recording_studio_attachable.")
          legacy_prefixes << prefix.delete_prefix("recording_studio_attachable.")
        else
          nested_prefixes << prefix.delete_prefix("recording_studio.attachable.")
        end
      end
    end

    {
      nested: nested.uniq,
      legacy: legacy.uniq,
      nested_prefixes: nested_prefixes.uniq,
      legacy_prefixes: legacy_prefixes.uniq
    }
  end

  def locale_caller_files
    roots = [
      File.expand_path("../app", __dir__),
      File.expand_path("../lib", __dir__),
      File.expand_path("dummy/app", __dir__),
      File.expand_path("dummy/lib", __dir__)
    ]
    roots.flat_map { |root| Dir[File.join(root, "**", "*.{rb,erb,js}")] }
  end

  def with_isolated_backend
    previous_backend = I18n.backend
    previous_load_path = I18n.load_path.dup
    I18n.backend = I18n::Backend::Simple.new
    yield
  ensure
    I18n.backend = previous_backend
    assert_equal previous_load_path, I18n.load_path,
                 "with_isolated_backend must not mutate I18n.load_path"
  end
end
