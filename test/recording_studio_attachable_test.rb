# frozen_string_literal: true

require "test_helper"

class RecordingStudioAttachableTest < Minitest::Test
  def test_version_matches_the_current_release
    assert_equal "0.50.0", RecordingStudioAttachable::VERSION
    changelog = File.read(File.expand_path("../CHANGELOG.md", __dir__))
    assert_includes changelog, "## [0.50.0]"
    assert changelog.index("## [0.50.0]") < changelog.index("## [0.49.2]")
    notes_0500 = changelog[changelog.index("## [0.50.0]")...changelog.index("## [0.49.2]")]
    assert_includes notes_0500, "v7.17.0"
    assert_includes notes_0500, "v0.5.42"
    assert_includes notes_0500, "v0.58.0"
    assert_includes notes_0500, "Security: lockfile-only dependency updates"
    assert_includes notes_0500, "Bump to 0.50.0. Previous is 0.49.2."
    assert_includes notes_0500, "No migration."
    assert_includes changelog, "## [0.49.2]"
    assert changelog.index("## [0.49.2]") < changelog.index("## [0.49.1]")
    notes_0492 = changelog[changelog.index("## [0.49.2]")...changelog.index("## [0.49.1]")]
    assert_includes notes_0492, "PreviewCache.stable_url"
    assert_includes notes_0492, "DirectUrl.build"
    assert_includes notes_0492, "signed_file_url"
    assert_includes notes_0492, "Bump to 0.49.2. Previous is 0.49.1."
    assert_includes notes_0492, "No migration."
    assert_includes notes_0492, "No breaking changes"
    assert_includes changelog, "## [0.49.1]"
    assert changelog.index("## [0.49.1]") < changelog.index("## [0.49.0]")
    notes_0491 = changelog[changelog.index("## [0.49.1]")...changelog.index("## [0.49.0]")]
    assert_includes notes_0491, "original_filename"
    assert_includes notes_0491, "revision.upload_ready"
    assert_includes notes_0491, "Bump to 0.49.1. Previous is 0.49.0."
    assert_includes notes_0491, "No migration."
    assert_includes notes_0491, "No breaking changes."
    assert_includes changelog, "## [0.49.0]"
    assert changelog.index("## [0.49.0]") < changelog.index("## [0.48.0]")
    notes_0490 = changelog[changelog.index("## [0.49.0]")...changelog.index("## [0.48.0]")]
    assert_includes notes_0490, "WebP"
    assert_includes notes_0490, "backfill_image_variants"
    assert_includes notes_0490, "Bump to 0.49.0. Previous is 0.48.0."
    assert_includes notes_0490, "No migration."
    assert_includes changelog, "## [0.48.0]"
    assert changelog.index("## [0.48.0]") < changelog.index("## [0.47.0]")
    notes_0480 = changelog[changelog.index("## [0.48.0]")...changelog.index("## [0.47.0]")]
    assert_includes notes_0480, "loading=\"lazy\""
    assert_includes notes_0480, "COUNT"
    assert_includes notes_0480, "Bump to 0.48.0. Previous is 0.47.0."
    assert_includes notes_0480, "No migration."
    assert_includes notes_0480, "No breaking changes."
    assert_includes changelog, "## [0.47.0]"
    assert changelog.index("## [0.47.0]") < changelog.index("## [0.46.2]")
    notes_0470 = changelog[changelog.index("## [0.47.0]")...changelog.index("## [0.46.2]")]
    assert_includes notes_0470, "scope:"
    assert_includes notes_0470, "Bump to 0.47.0. Previous is 0.46.2."
    assert_includes notes_0470, "No migration."
    assert_includes notes_0470, "No breaking changes."
    assert_includes changelog, "## [0.46.2]"
    assert changelog.index("## [0.46.2]") < changelog.index("## [0.46.1]")
    notes_0462 = changelog[changelog.index("## [0.46.2]")...changelog.index("## [0.46.1]")]
    assert_includes notes_0462, "modal_toast"
    assert_includes notes_0462, "text/vnd.turbo-stream.html"
    assert_includes notes_0462, "Bump to 0.46.2. Previous is 0.46.1."
    assert_includes notes_0462, "No migration."
    assert_includes notes_0462, "No breaking changes."
    assert_includes changelog, "## [0.46.1]"
    assert changelog.index("## [0.46.1]") < changelog.index("## [0.46.0]")
    notes_0461 = changelog[changelog.index("## [0.46.1]")...changelog.index("## [0.46.0]")]
    assert_includes notes_0461, "Trash"
    assert_includes notes_0461, "medium button size"
    assert_includes notes_0461, "Bump to 0.46.1. Previous is 0.46.0."
    assert_includes notes_0461, "No migration."
    assert_includes notes_0461, "No breaking changes."
    assert_includes changelog, "## [0.46.0]"
    assert changelog.index("## [0.46.0]") < changelog.index("## [0.45.1]")
    notes_0460 = changelog[changelog.index("## [0.46.0]")...changelog.index("## [0.45.1]")]
    assert_includes notes_0460, "slots"
    assert_includes notes_0460, "recording_studio_attachable:install:migrations"
    assert_includes changelog, "## [0.45.1]"
    assert changelog.index("## [0.45.1]") < changelog.index("## [0.45.0]")
    notes_0451 = changelog[changelog.index("## [0.45.1]")...changelog.index("## [0.45.0]")]
    assert_includes notes_0451, "flat_pack_modal_close"
    assert_includes notes_0451, "modal_id"
    assert_includes notes_0451, "Bump to 0.45.1. Previous is 0.45.0."
    assert_includes notes_0451, "No migration."
    assert_includes changelog, "## [0.45.0]"
    assert changelog.index("## [0.45.0]") < changelog.index("## [0.43.3]")
    notes_0450 = changelog[changelog.index("## [0.45.0]")...changelog.index("## [0.43.3]")]
    assert_includes notes_0450, "FileListComponent"
    assert_includes notes_0450, "attachable_file_list"
    assert_includes notes_0450, "Trashable is only needed for restore"
    assert_includes notes_0450, "Bump to 0.45.0. Previous released version is 0.43.3."
    assert_includes notes_0450, "No migration."
    dummy_lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    root_ruby = File.read(File.expand_path("../.ruby-version", __dir__))
    dummy_ruby = File.read(File.expand_path("dummy/.ruby-version", __dir__))

    assert_includes changelog, "## [0.43.3]"
    assert changelog.index("## [0.43.3]") < changelog.index("## [0.43.2]")
    assert_includes changelog, "compare/v0.43.2...v0.43.3"
    notes_0433 = changelog[changelog.index("## [0.43.3]")...changelog.index("## [0.43.2]")]
    assert_includes notes_0433, "release_connection"
    assert_includes notes_0433, "SafeRemoteFetch"
    assert_includes notes_0433, "Accessible"
    assert_includes notes_0433, "not-authorized"
    assert_includes notes_0433, "Bump to 0.43.3. Previous is 0.43.2. No migration."
    assert_includes notes_0433, "No new environment variable."
    assert_includes changelog, "## [0.43.2]"
    assert changelog.index("## [0.43.2]") < changelog.index("## [0.43.1]")
    assert_includes changelog, "compare/v0.43.1...v0.43.2"
    notes_0432 = changelog[changelog.index("## [0.43.2]")...changelog.index("## [0.43.1]")]
    assert_includes notes_0432, "p_addr"
    assert_includes notes_0432, "HTTPS_PROXY"
    assert_includes notes_0432, "IPv4-mapped"
    assert_includes notes_0432, "IPv4-compatible"
    assert_includes notes_0432, "Bump to 0.43.2. Previous is 0.43.1. No migration."
    assert_includes notes_0432, "No new environment variable."
    assert_includes changelog, "## [0.43.1]"
    assert changelog.index("## [0.43.1]") < changelog.index("## [0.43.0]")
    assert_includes changelog, "compare/v0.43.0...v0.43.1"
    notes_0431 = changelog[changelog.index("## [0.43.1]")...changelog.index("## [0.43.0]")]
    assert_includes notes_0431, "w-auto"
    assert_includes notes_0431, "sm:w-52"
    assert_includes notes_0431, "Caption"
    assert_includes notes_0431, "Bump to 0.43.1. Previous is 0.43.0. No migration."
    assert_includes notes_0431, "No new environment variable."
    assert_includes notes_0431, "addressable 2.10.0"
    assert_includes changelog, "## [0.43.0]"
    assert changelog.index("## [0.43.0]") < changelog.index("## [0.42.3]")
    assert_includes changelog, "compare/v0.42.3...v0.43.0"
    notes_0430 = changelog[changelog.index("## [0.43.0]")...changelog.index("## [0.42.3]")]
    assert_includes notes_0430, "stored_variant_urls"
    assert_includes notes_0430, "authorized:"
    assert_includes notes_0430, "bearer"
    assert_includes notes_0430, "Bump to 0.43.0. Previous is 0.42.3. No migration."
    assert_includes notes_0430, "No new environment variable."
    assert_includes changelog, "## [0.42.3]"
    assert changelog.index("## [0.42.3]") < changelog.index("## [0.42.2]")
    assert_includes changelog, "compare/v0.42.2...v0.42.3"
    notes_0423 = changelog[changelog.index("## [0.42.3]")...changelog.index("## [0.42.2]")]
    assert_includes notes_0423, "signed_file_url"
    assert_includes notes_0423, "StorageUrl.for"
    assert_includes notes_0423, "UTC"
    assert_includes notes_0423, "48"
    assert_includes notes_0423, "Bump to 0.42.3. Previous is 0.42.2. No migration."
    assert_includes notes_0423, "No new environment variable."
    assert_includes changelog, "## [0.42.2]"
    assert changelog.index("## [0.42.2]") < changelog.index("## [0.42.1]")
    assert_includes changelog, "compare/v0.42.1...v0.42.2"
    notes_0422 = changelog[changelog.index("## [0.42.2]")...changelog.index("## [0.42.1]")]
    assert_includes notes_0422, "include_files:"
    assert_includes notes_0422, "original_filename"
    assert_includes notes_0422, "Bump to 0.42.2. Previous is 0.42.1. No migration."
    assert_includes notes_0422, "No new environment variable."
    assert_includes changelog, "## [0.42.1]"
    assert changelog.index("## [0.42.1]") < changelog.index("## [0.42.0]")
    assert_includes changelog, "compare/v0.42.0...v0.42.1"
    notes_0421 = changelog[changelog.index("## [0.42.1]")...changelog.index("## [0.42.0]")]
    assert_includes notes_0421, "signed_blob_id"
    assert_includes notes_0421, "workspace_set_image"
    assert_includes notes_0421, "then call attach"
    assert_includes notes_0421, "Bump to 0.42.1. Previous is 0.42.0. No migration."
    assert_includes notes_0421, "No new environment variable."
    assert_includes changelog, "## [0.42.0]"
    assert changelog.index("## [0.42.0]") < changelog.index("## [0.41.0]")
    assert_includes changelog, "compare/v0.41.0...v0.42.0"
    notes_042 = changelog[changelog.index("## [0.42.0]")...changelog.index("## [0.41.0]")]
    assert_includes notes_042, "Rails.cache"
    assert_includes notes_042, "48"
    assert_includes notes_042, "attachments#file"
    assert_includes notes_042, "Bump to 0.42.0. Previous is 0.41.0. No migration."
    assert_includes notes_042, "No new environment variable."
    assert_includes changelog, "## [0.41.0]"
    assert changelog.index("## [0.41.0]") < changelog.index("## [0.40.13]")
    assert_includes changelog, "compare/v0.40.13...v0.41.0"
    notes_041 = changelog[changelog.index("## [0.41.0]")...changelog.index("## [0.40.13]")]
    assert_includes notes_041, "identity_create_upload"
    assert_includes notes_041, "workspace_create_upload"
    assert_includes notes_041, "Bump to 0.41.0. Previous is 0.40.13. No migration."
    assert_includes notes_041, "No new environment variable."
    assert_includes changelog, "## [0.40.13]"
    assert changelog.index("## [0.40.13]") < changelog.index("## [0.40.12]")
    assert_includes changelog, "compare/v0.40.12...v0.40.13"
    notes_0413 = changelog[changelog.index("## [0.40.13]")...changelog.index("## [0.40.12]")]
    assert_includes notes_0413, "one query"
    assert_includes notes_0413, "304"
    assert_includes notes_0413, "Bump to 0.40.13. Previous is 0.40.12. No migration."
    assert_includes notes_0413, "No new environment variable."
    assert_includes notes_0413, "does not cache authorization across requests"
    assert_includes changelog, "## [0.40.12]"
    assert changelog.index("## [0.40.12]") < changelog.index("## [0.40.11]")
    assert_includes changelog, "compare/v0.40.11...v0.40.12"
    notes_0412 = changelog[changelog.index("## [0.40.12]")...changelog.index("## [0.40.11]")]
    assert_includes notes_0412, "variant record"
    assert_includes notes_0412, "304"
    assert_includes notes_0412, "Bump to 0.40.12. Previous is 0.40.11. No migration."
    assert_includes notes_0412, "No new environment variable."
    assert_includes changelog, "## [0.40.11]"
    assert changelog.index("## [0.40.11]") < changelog.index("## [0.40.10]")
    assert_includes changelog, "compare/v0.40.10...v0.40.11"
    notes_0411 = changelog[changelog.index("## [0.40.11]")...changelog.index("## [0.40.10]")]
    assert_includes notes_0411, "Rails.cache"
    assert_includes notes_0411, "Bump to 0.40.11. Previous is 0.40.10. No migration."
    assert_includes notes_0411, "No new environment variable."
    assert_includes changelog, "## [0.40.10]"
    assert changelog.index("## [0.40.10]") < changelog.index("## [0.40.9]")
    assert_includes changelog, "compare/v0.40.9...v0.40.10"
    notes_0410 = changelog[changelog.index("## [0.40.10]")...changelog.index("## [0.40.9]")]
    assert_includes notes_0410, "max-age=86400"
    assert_includes notes_0410, "private"
    assert_includes notes_0410, "?v="
    assert_includes notes_0410, "Bump to 0.40.10. Previous is 0.40.9. No migration."
    assert_includes notes_0410, "No new environment variable."
    assert_includes changelog, "## [0.40.9]"
    assert changelog.index("## [0.40.9]") < changelog.index("## [0.40.8]")
    assert_includes changelog, "compare/v0.40.8...v0.40.9"
    notes_0409 = changelog[changelog.index("## [0.40.9]")...changelog.index("## [0.40.8]")]
    assert_includes notes_0409, "MeasureImageJob"
    assert_includes notes_0409, "download_chunk"
    assert_includes notes_0409, "backfill_image_dimensions"
    assert_includes notes_0409, "Bump to 0.40.9. Previous is 0.40.8. No migration."
    assert_includes notes_0409, "No new environment variable."
    assert_includes changelog, "## [0.40.8]"
    assert changelog.index("## [0.40.8]") < changelog.index("## [0.40.7]")
    assert_includes changelog, "compare/v0.40.7...v0.40.8"
    notes_0408 = changelog[changelog.index("## [0.40.8]")...changelog.index("## [0.40.7]")]
    assert_includes notes_0408, "preload: false"
    assert_includes notes_0408, "import:"
    assert_includes notes_0408, "Bump to 0.40.8. Previous is 0.40.7. No migration."
    assert_includes notes_0408, "application.js"
    assert_includes notes_0408, "v0.2.22"
    assert_includes changelog, "## [0.40.7]"
    assert changelog.index("## [0.40.7]") < changelog.index("## [0.40.6]")
    assert_includes changelog, "compare/v0.40.6...v0.40.7"
    notes_0407 = changelog[changelog.index("## [0.40.7]")...changelog.index("## [0.40.6]")]
    assert_includes notes_0407, "storage URL"
    assert_includes notes_0407, "PreprocessVariantsJob"
    assert_includes notes_0407, "Bump to 0.40.7. Previous is 0.40.6. No migration."
    assert_includes notes_0407, "follow the redirect"
    assert_includes changelog, "## [0.40.6]"
    assert changelog.index("## [0.40.6]") < changelog.index("## [0.40.5]")
    assert_includes changelog, "compare/v0.40.5...v0.40.6"
    notes_0406 = changelog[changelog.index("## [0.40.6]")...changelog.index("## [0.40.5]")]
    assert_includes notes_0406, "named image size"
    assert_includes notes_0406, "content type"
    assert_includes notes_0406, "Bump to 0.40.6. Previous is 0.40.5. No migration."
    assert_includes notes_0406, "Blob rows and stored files are not deleted or moved."
    assert_includes changelog, "## [0.40.5]"
    assert changelog.index("## [0.40.5]") < changelog.index("## [0.40.4]")
    assert_includes changelog, "compare/v0.40.4...v0.40.5"
    notes_0405 = changelog[changelog.index("## [0.40.5]")...changelog.index("## [0.40.4]")]
    assert_includes notes_0405, "picker.uploading_name"
    assert_includes notes_0405, "recording_studio_recordable"
    assert_includes notes_0405, "Bump to 0.40.5. Previous is 0.40.4. No migration."
    assert_includes changelog, "## [0.40.4]"
    assert changelog.index("## [0.40.4]") < changelog.index("## [0.40.3]")
    assert_includes changelog, "compare/v0.40.3...v0.40.4"
    notes_0404 = changelog[changelog.index("## [0.40.4]")...changelog.index("## [0.40.3]")]
    assert_includes notes_0404, "flashes.removed_count"
    assert_includes notes_0404, "js.file_size"
    assert_includes notes_0404, "Nothing uploaded yet"
    assert_includes notes_0404, "Bump to 0.40.4. Previous is 0.40.3. No migration."
    assert_includes changelog, "## [0.40.3]"
    assert changelog.index("## [0.40.3]") < changelog.index("## [0.40.2]")
    assert_includes changelog, "compare/v0.40.2...v0.40.3"
    notes_0403 = changelog[changelog.index("## [0.40.3]")...changelog.index("## [0.40.2]")]
    assert_includes notes_0403, "attachable_tiptap_js_i18n"
    assert_includes notes_0403, "attachable_revision_js_i18n"
    assert_includes notes_0403, "picker.added.one"
    assert_includes notes_0403, "Bump to 0.40.3. Previous is 0.40.2. No migration."
    assert_includes changelog, "## [0.40.2]"
    assert changelog.index("## [0.40.2]") < changelog.index("## [0.40.1]")
    assert_includes changelog, "compare/v0.40.1...v0.40.2"
    notes_0402 = changelog[changelog.index("## [0.40.2]")...changelog.index("## [0.40.1]")]
    assert_includes notes_0402, "collection.empty_messages"
    assert_includes notes_0402, "flashes.file_updated"
    assert_includes notes_0402, "Bump to 0.40.2. Previous is 0.40.1. No migration."
    assert_includes changelog, "## [0.40.1]"
    assert changelog.index("## [0.40.1]") < changelog.index("## [0.40.0]")
    assert_includes changelog, "compare/v0.40.0...v0.40.1"
    notes_0401 = changelog[changelog.index("## [0.40.1]")...changelog.index("## [0.40.0]")]
    assert_includes notes_0401, "file_ids[]"
    assert_includes notes_0401, "open_url"
    assert_includes notes_0401, "Bump to 0.40.1. Previous is 0.40.0. No migration."
    assert_includes notes_0401, "flat_pack >= 0.2.10"
    assert_includes notes_0401, "Require Flatpack `0.2.10` or newer."
    assert_includes changelog, "## [0.40.0]"
    assert changelog.index("## [0.40.0]") < changelog.index("## [0.39.1]")
    assert_includes changelog, "compare/v0.39.1...v0.40.0"
    notes_0400 = changelog[changelog.index("## [0.40.0]")...changelog.index("## [0.39.1]")]
    assert_includes notes_0400, "leftover `url`"
    assert_includes notes_0400, "import_attachment"
    assert_includes notes_0400, "Bump to 0.40.0. Previous is 0.39.1."
    assert_includes changelog, "## [0.39.1]"
    assert changelog.index("## [0.39.1]") < changelog.index("## [0.39.0]")
    assert_includes changelog, "compare/v0.39.0...v0.39.1"
    notes_0391 = changelog[changelog.index("## [0.39.1]")...changelog.index("## [0.39.0]")]
    assert_includes notes_0391, "UNREGISTERED_FILE_REFERENCE"
    assert_includes notes_0391, "None required."
    assert_includes changelog, "## [0.39.0]"
    assert changelog.index("## [0.39.0]") < changelog.index("## [0.38.0]")
    assert_includes changelog, "compare/v0.38.0...v0.39.0"
    notes_0390 = changelog[changelog.index("## [0.39.0]")...changelog.index("## [0.38.0]")]
    assert_includes notes_0390, "rights_confirmed"
    assert_includes notes_0390, "rights_confirmed_at"
    assert_includes notes_0390, "ChatGPT didn't send the attached file"
    assert_includes notes_0390, "Bump to 0.39.0. Previous is 0.38.0."
    assert_includes changelog, "## [0.38.0]"
    assert changelog.index("## [0.38.0]") < changelog.index("## [0.37.1]")
    assert_includes changelog, "compare/v0.37.1...v0.38.0"
    notes_0380 = changelog[changelog.index("## [0.38.0]")...changelog.index("## [0.37.1]")]
    assert_includes notes_0380, "upload_file_field"
    assert_includes notes_0380, "files.oaiusercontent.com"
    assert_includes notes_0380, "openai/fileParams"
    assert_includes notes_0380, "Bump to 0.38.0. Previous is 0.37.1. No migration."
    assert_includes changelog, "## [0.37.1]"
    assert changelog.index("## [0.37.1]") < changelog.index("## [0.37.0]")
    assert_includes changelog, "compare/v0.37.0...v0.37.1"
    notes_0371 = changelog[changelog.index("## [0.37.1]")...changelog.index("## [0.37.0]")]
    assert_includes notes_0371, "upload_source_fields"
    assert_includes notes_0371, "Bump to 0.37.1. Previous is 0.37.0. No migration."
    assert_includes changelog, "## [0.37.0]"
    assert changelog.index("## [0.37.0]") < changelog.index("## [0.36.0]")
    assert_includes changelog, "compare/v0.36.0...v0.37.0"
    notes_0370 = changelog[changelog.index("## [0.37.0]")...changelog.index("## [0.36.0]")]
    assert_includes notes_0370, "inline_upload_max_bytes"
    assert_includes notes_0370, "fetch_upload"
    assert_includes notes_0370, "inline_upload"
    assert_includes notes_0370, "Bump to 0.37.0. Previous is 0.36.0. No migration."
    assert_includes changelog, "## [0.36.0]"
    assert changelog.index("## [0.36.0]") < changelog.index("## [0.35.1]")
    assert_includes changelog, "## [0.35.1]"
    assert changelog.index("## [0.35.1]") < changelog.index("## [0.35.0]")
    assert_includes changelog, "compare/v0.35.1...v0.36.0"
    notes_0360 = changelog[changelog.index("## [0.36.0]")...changelog.index("## [0.35.1]")]
    assert_includes notes_0360, "import_allowed_hosts = :none"
    assert_includes notes_0360, "urls.file_url"
    assert_includes notes_0360, "mcp_next_step"
    assert_includes changelog, "## [0.35.0]"
    assert changelog.index("## [0.35.0]") < changelog.index("## [0.34.6]")
    assert_includes changelog, "## [0.34.6]"
    assert changelog.index("## [0.34.6]") < changelog.index("## [0.34.5]")
    assert_includes changelog, "## [0.34.5]"
    assert changelog.index("## [0.34.5]") < changelog.index("## [0.34.4]")
    assert changelog.index("## [0.34.4]") < changelog.index("## [0.34.3]")
    assert changelog.index("## [0.34.3]") < changelog.index("## [0.34.2]")
    assert changelog.index("## [0.34.2]") < changelog.index("## [0.34.1]")
    assert changelog.index("## [0.34.1]") < changelog.index("## [0.34.0]")
    notes = changelog[changelog.index("## [0.34.1]")...changelog.index("## [0.34.0]")]
    assert_includes notes, "8.1.1"
    assert_includes notes, "3.3.14"
    assert_includes notes, "CVE-2026-132825"
    assert_includes notes, "Previous is `0.34.0`"
    assert_includes changelog, "compare/v0.35.0...v0.35.1"
    assert_includes changelog, "compare/v0.34.6...v0.35.0"
    notes_0351 = changelog[changelog.index("## [0.35.1]")...changelog.index("## [0.35.0]")]
    assert_includes notes_0351, "includes unknown tool"
    assert_includes notes_0351, "Bump to 0.35.1. Previous is 0.35.0. No migration. No change to `include_tools`."
    assert_includes changelog, "compare/v0.34.5...v0.34.6"
    notes_0350 = changelog[changelog.index("## [0.35.0]")...changelog.index("## [0.34.6]")]
    assert_includes notes_0350, "`create_upload` becomes `<type>_create_upload`"
    assert_includes notes_0350, "`attach` becomes `<type>_attach`"
    assert_includes notes_0350, "`import_attachment` becomes `<type>_import_attachment`"
    assert_includes notes_0350, "Update any `include_tools` list, guide, or skill"
    assert_includes changelog, "compare/v0.34.4...v0.34.5"
    notes_0346 = changelog[changelog.index("## [0.34.6]")...changelog.index("## [0.34.5]")]
    assert_includes notes_0346, "the host's rules decide whether a new file replaces the existing one or is refused"
    assert_includes notes_0346, "Bump to 0.34.6. Previous is 0.34.5. No migration."
    notes_0345 = changelog[changelog.index("## [0.34.5]")...changelog.index("## [0.34.4]")]
    assert_includes notes_0345, "Public type of the parent record. Call describe if you do not know it."
    assert_includes notes_0345, "Previous is `0.34.4`"
    assert_includes changelog, "compare/v0.34.3...v0.34.4"
    assert_includes changelog, "compare/v0.34.2...v0.34.3"
    assert_includes changelog, "compare/v0.34.1...v0.34.2"
    assert_includes changelog, "compare/v0.34.0...v0.34.1"
    assert_includes dummy_gemfile, 'gem "brakeman", "8.1.1"'
    assert_includes dummy_lock, "brakeman (8.1.1)"
    assert_equal "3.3.14\n", root_ruby
    assert_equal "3.3.14\n", dummy_ruby
  end

  def test_recording_studio_dependency_is_7
    spec = Gem.loaded_specs.fetch("recording_studio")
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    root_lock = File.read(File.expand_path("../Gemfile.lock", __dir__))
    dummy_lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))
    pin = 'gem "recording_studio", "~> 7.17", github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"'

    assert spec.version >= Gem::Version.new("7.0"),
           "expected recording_studio >= 7.0, got #{spec.version}"
    assert spec.version < Gem::Version.new("8.0"),
           "expected recording_studio < 8.0, got #{spec.version}"
    assert_includes gemspec, 'spec.add_dependency "recording_studio", ">= 7.0", "< 8.0"'
    assert_includes root_gemfile, pin
    assert_includes dummy_gemfile, pin
    assert_includes root_lock, "recording_studio (7.17.0)"
    assert_includes dummy_lock, "recording_studio (7.17.0)"
  end

  def test_flat_pack_dependency_is_0_2_22_or_newer
    spec = Gem.loaded_specs.fetch("flat_pack")
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    root_lock = File.read(File.expand_path("../Gemfile.lock", __dir__))
    dummy_lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))
    pin = 'gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"'

    assert spec.version >= Gem::Version.new("0.2.22"),
           "expected flat_pack >= 0.2.22, got #{spec.version}"
    assert_includes gemspec, 'spec.add_dependency "flat_pack", ">= 0.2.22"'
    assert_includes root_gemfile, pin
    assert_includes dummy_gemfile, pin
    assert_includes root_lock, "flat_pack (0.5.42)"
    assert_includes dummy_lock, "flat_pack (0.5.42)"
  end

  def test_api_dependency_is_1_1
    spec = Gem.loaded_specs.fetch("recording_studio_api")
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))

    assert spec.version >= Gem::Version.new("1.1.0"),
           "expected recording_studio_api >= 1.1.0, got #{spec.version}"
    assert spec.version < Gem::Version.new("2.0.0"),
           "expected recording_studio_api < 2.0, got #{spec.version}"
    assert_includes gemspec, 'spec.add_dependency "recording_studio_api", ">= 1.1.0", "< 2.0"'
    pin = 'gem "recording_studio_api", "~> 1.34", github: "bowerbird-app/RecordingStudio_api", tag: "v1.34.0"'
    assert_includes root_gemfile, pin
    assert_includes dummy_gemfile, pin
  end

  def test_mcp_dependency_covers_0_48_0
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    root_lock = File.read(File.expand_path("../Gemfile.lock", __dir__))
    dummy_lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))
    pin = 'gem "recording_studio_mcp", "~> 0.58", github: "bowerbird-app/RecordingStudio_MCP", tag: "v0.58.0"'

    refute_includes gemspec, 'spec.add_dependency "recording_studio_mcp"'
    assert_includes gemspec, "recording_studio_mcp cannot be a runtime dependency"
    assert_includes root_gemfile, pin
    assert_includes dummy_gemfile, pin
    assert_includes root_lock, "recording_studio_mcp (0.58.0)"
    assert_includes dummy_lock, "recording_studio_mcp (0.58.0)"
    dummy_initializer = File.read(File.expand_path("dummy/config/initializers/recording_studio_mcp.rb", __dir__))
    assert_includes dummy_initializer, "RecordingStudioAttachable::McpCopy.tool_names(api: :public)"
    assert_includes dummy_initializer, "RecordingStudioAttachable::McpCopy.tool_names(api: :operations)"
  end

  def test_metrics_dependency_is_0_9_through_pre_1
    spec = Gem.loaded_specs.fetch("recording_studio_metrics")
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))

    assert spec.version >= Gem::Version.new("0.9.0"),
           "expected recording_studio_metrics >= 0.9.0, got #{spec.version}"
    assert spec.version < Gem::Version.new("1.0.0"),
           "expected recording_studio_metrics < 1.0, got #{spec.version}"
    assert_includes gemspec, 'spec.add_dependency "recording_studio_metrics", ">= 0.9.0", "< 1.0"'
    pin = 'gem "recording_studio_metrics", "~> 0.12", github: "bowerbird-app/RecordingStudio_metrics", tag: "v0.12.0"'
    assert_includes root_gemfile, pin
    assert_includes dummy_gemfile, pin
  end

  def test_provider_gems_are_not_runtime_dependencies
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))

    refute_includes gemspec, "register_upload_provider"
    refute_includes gemspec, "recording_studio_oauth"
    refute_includes gemspec, "recording_studio_google_drive"
    refute_includes gemspec, "recording_studio_dropbox"
    assert_includes dummy_gemfile, 'gem "recording_studio_google_drive"'
    assert_includes dummy_gemfile, "bowerbird-app/RecordingStudio_GoogleDrive\",\n    tag: \"v0.8.0\""
    assert_includes dummy_gemfile, 'gem "recording_studio_dropbox"'
    assert_includes dummy_gemfile, "bowerbird-app/RecordingStudio_Dropbox\",\n    tag: \"v0.8.0\""
    assert_includes dummy_gemfile, 'gem "recording_studio_oauth", "~> 0.30", github: "bowerbird-app/RecordingStudio_Oauth", tag: "v0.30.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_site_settings", "~> 0.7", github: "bowerbird-app/RecordingStudio_site_settings", tag: "v0.7.1"'
    assert_includes dummy_gemfile, 'gem "recording_studio_accessible", "~> 0.71", github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.71.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_trashable", "~> 1.4", github: "bowerbird-app/RecordingStudio_trashable", tag: "v1.4.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_admin", "~> 2.35", github: "bowerbird-app/RecordingStudio_admin", tag: "v2.35.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_moveable", "~> 6.2", github: "bowerbird-app/RecordingStudio_moveable", tag: "v6.2.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_logs", "~> 0.10", github: "bowerbird-app/RecordingStudio_logs", tag: "v0.10.0"'
    assert_includes root_gemfile, 'gem "view_component", "~> 4.19"'
    assert_includes dummy_gemfile, 'gem "view_component", "~> 4.19"'
    assert_includes root_gemfile, 'gem "puma", "~> 8.1"'
    assert_includes dummy_gemfile, 'gem "puma", "~> 8.1"'
    initializer = File.read(File.expand_path("dummy/config/initializers/recording_studio.rb", __dir__))
    assert_includes initializer, "config.authorize_write = ->(actor:, **) { actor.present? }"
    refute_includes initializer, "allow_unauthorized_writes"
    admin_initializer = File.read(File.expand_path("dummy/config/initializers/recording_studio_admin.rb", __dir__))
    assert_includes admin_initializer, "config.admin_root_resolver = workspace_root"
    refute_includes admin_initializer, "site_admin_recording_resolver"
    migration = File.read(File.expand_path("dummy/db/migrate/20261114090000_add_root_recording_id_to_recording_studio_events.rb", __dir__))
    assert_includes migration, "add_column :recording_studio_events, :root_recording_id, :uuid"
    refute_includes root_gemfile, "widen_recording_studio_requirement"
    refute_includes dummy_gemfile, "widen_recording_studio_requirement"
    refute File.exist?(File.expand_path("support/widen_recording_studio_requirement.rb", __dir__))
    api_config = File.read(File.expand_path("dummy/config/recording_studio_api.yml", __dir__))
    owner_migration = File.read(File.expand_path("dummy/db/migrate/20261119090000_add_owner_to_recording_studio_api_api_clients.rb", __dir__))
    schema = File.read(File.expand_path("dummy/db/schema.rb", __dir__))
    assert_includes api_config, "timeout: 5"
    assert_includes owner_migration, "add_column :recording_studio_api_api_clients, :owner_type, :string"
    assert_includes owner_migration, "add_column :recording_studio_api_api_clients, :owner_id, :uuid"
    assert_includes schema, 't.string "owner_type"'
    assert_includes schema, 't.uuid "owner_id"'
    assert_includes schema, 'name: "index_rs_api_clients_on_owner"'
  end

  def test_root_suite_does_not_register_host_provider_gems
    assert_nil RecordingStudioAttachable.configuration.upload_provider(:my_cloud)
  end

  def test_engine_exists
    assert_kind_of Class, RecordingStudioAttachable::Engine
  end

  def test_configuration_is_memoized
    first = RecordingStudioAttachable.configuration
    second = RecordingStudioAttachable.configuration

    assert_same first, second
  end

  def test_register_upload_provider_delegates_to_configuration
    original_configuration = RecordingStudioAttachable.instance_variable_get(:@configuration)
    configuration = Object.new
    captured = nil
    configuration.define_singleton_method(:register_upload_provider) do |*args, **kwargs|
      captured = [args, kwargs]
      :provider
    end
    RecordingStudioAttachable.instance_variable_set(:@configuration, configuration)

    result = RecordingStudioAttachable.register_upload_provider(:my_cloud, label: "My Cloud")

    assert_equal :provider, result
    assert_equal [[:my_cloud], { label: "My Cloud" }], captured
  ensure
    RecordingStudioAttachable.instance_variable_set(:@configuration, original_configuration)
  end

  def test_configure_without_a_block_leaves_configuration_unchanged
    configuration = RecordingStudioAttachable.configuration

    assert_nil RecordingStudioAttachable.configure
    assert_same configuration, RecordingStudioAttachable.configuration
  end

  def test_upload_view_uses_flatpack_components
    view_source = %w[new _uploader].map do |name|
      File.read(File.expand_path("../app/views/recording_studio_attachable/attachment_uploads/#{name}.html.erb", __dir__))
    end.join("\n")
    upload_controller_source = File.read(
      File.expand_path("../app/javascript/controllers/recording_studio_attachable/upload_controller.js", __dir__)
    )

    assert_includes view_source, "flat_pack_page_nav("
    assert_includes view_source, "anchor_href: attachment_page_nav_anchor_url(fallback: recording_attachments_path(@recording))"
    assert_includes view_source, "content_for :title, t(\"recording_studio.attachable.upload.title\")"
    assert_includes view_source, "FlatPack::Button::Component"
    assert_includes view_source, "recording_direct_uploads_path"
    assert_includes view_source, "image-processing-max-height-value"
    assert_includes view_source, "image-processing-quality-value"
    assert_includes view_source, "remove-button-template-value"
    assert_includes view_source, 't("recording_studio.attachable.upload.remove")'
    assert_includes view_source, "style: :ghost"
    assert_includes view_source, "size: :md"
    assert_includes view_source, 'content_for :title, t("recording_studio.attachable.upload.title")'
    assert_includes view_source, 't("recording_studio.attachable.upload.subtitle"'
    assert_includes view_source, "FlatPack::FileInput::Component.new("
    assert_includes view_source, "show_file_list: false"
    assert_includes view_source, "max_files:"
    assert_includes view_source, "file_input.actions do"
    assert_includes view_source, "flat-pack:file-input:change->recording-studio-attachable--upload#filesSelected"
    assert_includes upload_controller_source, "event.detail?.files"
    assert_not_includes upload_controller_source, "bindDropzoneEvents"
    assert_not_includes view_source, "upload#browse"
    assert_not_includes view_source, 'data-recording-studio-attachable--upload-target="dropzone"'
    assert_not_includes view_source, 'data-recording-studio-attachable--upload-target="input"'
    assert_includes view_source, "FlatPack::Modal::Component.new("
    assert_includes view_source, "data-provider-modal-frame"
    assert_includes upload_controller_source, "addProviderSelections(providerKey, selections)"
    assert_includes upload_controller_source, "attachment_import"
    assert_includes upload_controller_source, "provider_payload"
    assert_includes upload_controller_source, "finalizableEntries()"
    assert_includes upload_controller_source, "scheduleRemoteAttachStage(entry)"
    assert_includes upload_controller_source, 'entry.status = entry.providerPayload ? "importing" : "finalizing"'
    assert_includes upload_controller_source, "remoteStatusLabel(entry)"
    assert_includes upload_controller_source, '"js.importing_from"'
    # rubocop:disable Style/FormatStringToken -- asserts JS I18n %{provider} token byte-identical to main
    assert_includes upload_controller_source, "Importing from %{provider}"
    # rubocop:enable Style/FormatStringToken
    assert_includes upload_controller_source, 'this.i18nText("js.creating_attachment", "Creating attachment")'
    assert_includes upload_controller_source, "indeterminateProgressTemplate(entry)"
    assert_includes upload_controller_source, "progressTemplateHtml({"
    assert_includes upload_controller_source, "remoteProgressValue(entry)"
    assert_includes upload_controller_source, "progressTemplateTarget.content.firstElementChild"
    assert_includes upload_controller_source, "labelNode.textContent = label"
    assert_includes upload_controller_source, "fillNode.style.width = `${percentage}%`"
    assert_includes view_source, 'data-recording-studio-attachable--upload-target="progressTemplate"'
    assert_includes view_source, 'label: t("recording_studio.attachable.upload.progress")'
    picker_controller_source = File.read(
      File.expand_path("../app/javascript/controllers/recording_studio_attachable/attachment_image_picker_controller.js", __dir__)
    )
    page_edit_view_source = File.read(File.expand_path("dummy/app/views/pages/edit.html.erb", __dir__))
    picker_modal_partial_source = File.read(
      File.expand_path("../app/views/recording_studio_attachable/attachment_image_pickers/_modal.html.erb", __dir__)
    )
    assert_includes upload_controller_source, 'import { preprocessImageFile, shouldPreprocessImageFile } from "controllers/recording_studio_attachable/image_preprocessing"'
    assert_includes upload_controller_source, 'entry.status = "processing"'
    assert_includes upload_controller_source, "await this.preprocessEntryFile(entry)"
    assert_includes upload_controller_source, "const validationError = this.validationError(entry.file)"
    assert_includes upload_controller_source, "initialStatusFor(file)"
    assert_includes upload_controller_source, "deferSizeValidationUntilAfterProcessing(file)"
    assert_includes upload_controller_source, "shouldPreprocessImageFile(file, this.imageProcessingOptions())"
    assert_includes upload_controller_source, "maxBytes: this.maxFileSizeValue"
    assert_includes upload_controller_source, "removeButtonTemplate: String"
    assert_includes upload_controller_source, "const remove = this.removeButtonTemplateValue"
    assert_includes upload_controller_source, 'data-entry-content class="flex items-start gap-4"'
    assert_includes upload_controller_source, "currentContent.replaceWith(nextContent)"
    assert_includes upload_controller_source, 'window.addEventListener("message", this.handleProviderMessage)'
    assert_includes upload_controller_source, 'window.addEventListener("storage", this.handleProviderStorage)'
    assert_includes upload_controller_source, 'payload.type === "provider-auth-complete"'
    assert_includes upload_controller_source, 'payload.type === "provider-import-complete"'
    assert_includes upload_controller_source, "event.key !== PROVIDER_EVENT_STORAGE_KEY"
    assert_not_includes upload_controller_source, "node.outerHTML = this.entryTemplate(entry)"
    assert_not_includes upload_controller_source, '<progress class="w-full"'
    assert_not_includes upload_controller_source, "ensureRemoteProgressStyles()"
    assert_not_includes upload_controller_source, "recording-studio-attachable-remote-progress"
    assert_not_includes view_source, '<button type="button" data-action="recording-studio-attachable--upload#browse"'
    assert_not_includes view_source, 'text: "Attach files"'
    assert_not_includes view_source, 'text: "Cancel"'
    assert_not_includes upload_controller_source, "finalizeButton"
    assert_not_includes upload_controller_source, "submitProviderImport(importUrl, fileIds)"
    assert_not_includes view_source, "FlatPack::Card::Component"
    assert_not_includes view_source, 'title: "Drop files here"'
    assert_not_includes view_source, "Multiple uploads, previews, and direct-upload progress are handled in-page."
    assert_not_includes view_source, "Drag files anywhere into this zone or browse from disk."
    assert_not_includes view_source, "Upload rules"
    assert_not_includes view_source, 'title: "Queue"'
    assert_includes picker_controller_source, "uploadQueue"
    assert_includes picker_controller_source, "progressTemplate"
    assert_includes picker_controller_source, "this.uploadEntries = files.map((file) => this.buildUploadEntry(file))"
    assert_includes picker_controller_source, "this.uploadEntries = Array.from(selections || []).map((selection) => this.buildProviderUploadEntry(selection))"
    assert_includes picker_controller_source, "this.startProviderUploadSimulation()"
    assert_includes picker_controller_source, "buildProviderUploadEntry(selection)"
    assert_includes picker_controller_source, "progress: 12"
    assert_includes picker_controller_source, "scheduleProviderUploadStep(entry, [32, 56, 78, 90]"
    assert_includes picker_controller_source, "clearProviderUploadTimers()"
    assert_includes picker_controller_source, "directUploadBlob(file, entry = null) {"
    assert_includes picker_controller_source, "bindUploadProgress(request, entry)"
    assert_includes picker_controller_source, "hideLabel = false"
    assert_includes picker_controller_source, 'labelNode.classList.toggle("hidden", hideLabel)'
    assert_not_includes picker_controller_source, "Optimizing image before upload…"
    assert_not_includes picker_controller_source, "uploadStatusLabel(entry)"
    assert_includes page_edit_view_source, 'render "recording_studio_attachable/attachment_image_pickers/modal"'
    assert_includes picker_modal_partial_source, 'data-recording-studio-attachable--attachment-image-picker-target="progressTemplate"'
    assert_includes picker_modal_partial_source, 'data-recording-studio-attachable--attachment-image-picker-target="uploadQueue"'
    assert_includes picker_modal_partial_source, 'javascript_tag(%(import #{module_path.to_json}), type: "module", nonce: true)'
    assert_not_includes picker_modal_partial_source, "javascript_tag(nonce: true, type: \"module\") {"
  end

  def test_attachment_show_view_uses_flatpack_breadcrumb_above_title
    view_path = File.expand_path("../app/views/recording_studio_attachable/attachments/show.html.erb", __dir__)
    view_source = File.read(view_path)
    controller_path = File.expand_path("../app/controllers/recording_studio_attachable/application_controller.rb", __dir__)
    controller_source = File.read(controller_path)
    model_path = File.expand_path("../app/models/recording_studio_attachable/attachment.rb", __dir__)
    model_source = File.read(model_path)
    configuration_path = File.expand_path("../lib/recording_studio_attachable/configuration.rb", __dir__)
    configuration_source = File.read(configuration_path)
    theme_variables_path = File.expand_path("../test/dummy/app/assets/tailwind/flat_pack_variables.css", __dir__)
    File.read(theme_variables_path)

    assert_includes view_source, 'class="flex flex-col gap-6"'
    assert_includes view_source, "flat_pack_page_nav("
    assert_includes view_source, 'back_tooltip: t("recording_studio.attachable.navigation.back")'
    assert_includes view_source, "anchor_href: attachment_page_nav_anchor_url(fallback: main_app.root_path)"
    assert_includes view_source, 'anchor_tooltip: t("recording_studio.attachable.navigation.return_to_source")'
    assert_includes view_source, "content_for :title, @attachment.name"
    assert_includes view_source, "register_page_nav("
    assert_not_includes view_source, "FlatPack::PageTitle::Component"
    assert_includes configuration_source, "DEFAULT_IMAGE_VARIANTS = {"
    assert_includes configuration_source, "square_small: { resize_to_fill: [128, 128], format: :webp }"
    assert_includes configuration_source, "square_med: { resize_to_fill: [400, 400], format: :webp }"
    assert_includes configuration_source, "square_large: { resize_to_fill: [800, 800], format: :webp }"
    assert_includes configuration_source, "small: { resize_to_limit: [480, 480], format: :webp }"
    assert_includes configuration_source, "med: { resize_to_limit: [960, 960], format: :webp }"
    assert_includes configuration_source, "large: { resize_to_limit: [1600, 1600], format: :webp }"
    assert_includes configuration_source, "xlarge: { resize_to_limit: [2400, 2400], format: :webp }"
    assert_includes model_source, "def variant_named(name)"
    assert_includes model_source, "def preview_target_named(name)"
    assert_includes model_source, "RecordingStudioAttachable::ImageVariant.variant(file, name)"
    assert_includes model_source, "return variant_named(name) if file.variable?"
    assert_includes controller_source, "helper_method :authorized_attachment_preview_path"
    assert_includes controller_source, "def authorized_attachment_preview_path(recording, variant_name)"
    assert_includes controller_source, "attachment_preview_file_path(recording, variant_name: variant_name)"
    assert_includes controller_source, "helper_method :authorized_attachment_file_path"
    assert_includes view_source, 't("recording_studio.attachable.attachments.trash")'
    assert_includes view_source, 't("recording_studio.attachable.attachments.download")'
    assert_includes view_source, 't("recording_studio.attachable.attachments.save")'
    assert_includes view_source, 'class="grid gap-6 lg:grid-cols-2 lg:items-start"'
    assert_includes view_source, 'id="edit-attachment" class="space-y-4 lg:col-start-2"'
    assert_includes view_source, "authorized_attachment_preview_path(@attachment_recording, :large)"
    assert_includes view_source, 'data-controller="recording-studio-attachable--image-fallback"'
    assert_includes view_source, 'data-recording-studio-attachable--image-fallback-target="skeleton"'
    assert_includes view_source, 'FlatPack::Skeleton::Component.new(variant: :rectangle, shimmer: true, width: "100%", height: "100%", class: "h-full w-full rounded-none")'
    assert_includes view_source, "attachable_preview_image_tag preview_path, alt: @attachment.name"
    assert_includes view_source, "FlatPack::Card::Component.new(padding: :none)"
    assert_includes view_source, 'card.media aspect_ratio: "1/1", padding: :none, class: "relative bg-(--surface-muted-background-color)"'
    assert_includes view_source, 'icon: "exclamation-triangle"'
    assert_includes view_source, "FlatPack::TextArea::Component.new("
    assert_includes view_source, 'name: "attachment[description]"'
    assert_not_includes view_source, "FlatPack::Card::Component.new(style: :outlined, html_options: { id: \"edit-attachment\" })"
    assert_not_includes view_source, 'title: "Edit attachment"'
    assert_not_includes view_source, 'subtitle: "Update the attachment metadata."'
    assert_not_includes view_source, "Replace file (optional)"
    assert_not_includes view_source, 'text: "Save revision"'
    assert_not_includes view_source, "overflow-hidden rounded-lg border border-[var(--surface-border-color)] bg-[var(--surface-muted-background-color)]"
    assert_not_includes view_source, "rounded-2xl border border-(--surface-border-color) bg-(--surface-muted-background-color)"
    assert_not_includes view_source, "FlatPack::Badge::Component"
    assert_not_includes view_source, 'title: "Attachment details"'
    assert_not_includes view_source, 'title: "Revise attachment"'
  end

  def test_image_fallback_controller_toggles_preview_state
    controller_path = File.expand_path("../app/javascript/controllers/recording_studio_attachable/image_fallback_controller.js", __dir__)
    controller_source = File.read(controller_path)

    assert_includes controller_source, 'static targets = ["image", "fallback", "skeleton"]'
    assert_includes controller_source, "connect() {"
    assert_includes controller_source, "this.imageTarget.complete === false"
    assert_includes controller_source, 'this.imageTarget.getAttribute("src")'
    assert_includes controller_source, 'this.skeletonTarget.classList.add("hidden")'
    assert_includes controller_source, 'this.imageTarget.classList.remove("opacity-0")'
    assert_includes controller_source, 'this.imageTarget.classList.add("hidden")'
    assert_includes controller_source, 'this.fallbackTarget.classList.remove("hidden")'
    assert_includes controller_source, 'this.fallbackTarget.classList.add("flex")'
  end

  def test_image_preprocessing_utility_only_resizes_supported_raster_types
    utility_path = File.expand_path("../app/javascript/controllers/recording_studio_attachable/image_preprocessing.js", __dir__)
    utility_source = File.read(utility_path)

    assert_includes utility_source, 'const PROCESSABLE_CONTENT_TYPES = ["image/jpeg", "image/png", "image/webp"]'
    assert_includes utility_source, "export function shouldPreprocessImageFile(file, options = {}) {"
    assert_includes utility_source, "maxBytes: positiveInteger(options.maxBytes)"
    assert_includes utility_source, "const shouldOptimizeForSize = normalizedOptions.maxBytes && file.size > normalizedOptions.maxBytes"
    assert_includes utility_source, "return bestBlob"
    assert_includes utility_source, "canvas.toBlob(resolve, contentType, encoderQuality)"
    assert_includes utility_source, "new File([processedBlob], file.name"
    assert_not_includes utility_source, '"image/gif"'
    assert_not_includes utility_source, '"image/svg+xml"'
  end

  def test_live_search_controller_debounces_search_form_submission
    controller_path = File.expand_path("../app/javascript/controllers/recording_studio_attachable/live_search_controller.js", __dir__)
    controller_source = File.read(controller_path)

    assert_includes controller_source, "delay: { type: Number, default: 250 }"
    assert_includes controller_source, "if (event.target instanceof HTMLInputElement === false) return"
    assert_includes controller_source, 'if (event.target.type === "hidden") return'
    assert_includes controller_source, "this.element.requestSubmit()"
    assert_includes controller_source, "window.setTimeout(() => {"
    assert_includes controller_source, "window.clearTimeout(this.timeoutId)"
  end

  def test_collection_display_controller_switches_layout_without_leaving_the_page
    controller_path = File.expand_path("../app/javascript/controllers/recording_studio_attachable/collection_display_controller.js", __dir__)
    controller_source = File.read(controller_path)

    assert_includes controller_source, 'static targets = ["carousel", "list", "pill", "slideForm", "grid", "gridForm", "card", "slideMedia", "preview", "previewHome"]'
    assert_includes controller_source, "loadVisibleDisplayImages"
    assert_includes controller_source, "data-deferred-src"
    assert_includes controller_source, "loadCarouselThumbs"
    assert_includes controller_source, "if (form.parentElement !== slide) slide.appendChild(form)"
    assert_includes controller_source, 'slide.style.paddingRight = showGap ? "1rem" : ""'
    assert_includes controller_source, "if (preview.parentElement !== destination) destination.appendChild(preview)"
    assert_includes controller_source, "media.hidden = home ? !slides : false"
    assert_includes controller_source, "home.hidden = slides"
    assert_includes controller_source, 'if (this.hasListTarget) this.listTarget.hidden = this.displayValue !== "list"'
    assert_includes controller_source, 'if (this.hasGridTarget) this.gridTarget.hidden = this.displayValue !== "grid"'
    assert_includes controller_source, "viewport.style.height = `${height + indicatorRoom}px`"
    assert_includes controller_source, 'if (this.displayValue !== "carousel") return'
    assert_includes controller_source, "carousel:change"
    assert_includes controller_source, "flatPackCarousel"
    assert_includes controller_source, "event.stopPropagation()"
    assert_includes controller_source, 'if (tag !== "INPUT" && tag !== "TEXTAREA" && tag !== "SELECT") return'
    assert_includes controller_source, "event.preventDefault()"
    assert_includes controller_source, 'display !== "list" && display !== "carousel" && display !== "grid"'
    assert_includes controller_source, 'body.append("stay", "slide")'
    assert_includes controller_source, 'Accept: "application/json"'
    assert_includes controller_source, '"X-Requested-With": "XMLHttpRequest"'
    assert_includes controller_source, "changes.captureBaseline()"
    assert_includes controller_source, "listForm.userEdited === false"
    assert_includes controller_source, "siblingForms"
    assert_includes controller_source, "changes.userEdited === false"
    assert_includes controller_source, 'this.i18nText("collection.saved", "Saved")'
    refute_includes controller_source, "row.hidden = slides"
    assert_includes controller_source, "this.carouselTarget.hidden = !slides"
    refute_includes controller_source, "element.hidden = slides"
    refute_includes controller_source, "location"
    refute_includes controller_source, "requestSubmit"
  end

  def test_collection_order_controller_tells_the_form_when_order_changes
    controller_path = File.expand_path(
      "../app/javascript/controllers/recording_studio_attachable/collection_order_controller.js", __dir__
    )
    controller_source = File.read(controller_path)

    assert_includes controller_source, "if (input.value === next) return"
    assert_includes controller_source, 'input.dispatchEvent(new Event("input", { bubbles: true }))'
  end

  def test_view_mode_controller_syncs_pills_and_hidden_field_from_url_state
    controller_path = File.expand_path("../app/javascript/controllers/recording_studio_attachable/view_mode_controller.js", __dir__)
    controller_source = File.read(controller_path)

    assert_includes controller_source, 'static targets = ["pill", "viewInput"]'
    assert_includes controller_source, "this.viewInputTarget.value = viewMode"
    assert_includes controller_source, "const searchParams = new URLSearchParams(window.location.search)"
    assert_includes controller_source, "pill.dataset.viewMode === viewMode"
    assert_includes controller_source, "this.toggleClasses(pill, this.activeClassesValue, isActive)"
    assert_includes controller_source, "this.toggleClasses(pill, this.inactiveClassesValue, !isActive)"
    assert_includes controller_source, 'pill.setAttribute("aria-current", "page")'
    assert_includes controller_source, 'pill.removeAttribute("aria-current")'
  end

  def test_listing_view_keeps_upload_media_cards_pagination_controls_and_search_ui
    view_path = File.expand_path("../app/views/recording_studio_attachable/recording_attachments/index.html.erb", __dir__)
    view_source = File.read(view_path)
    attachments_page_source = File.read(
      File.expand_path("../app/views/recording_studio_attachable/recording_attachments/_attachments_page.html.erb", __dir__)
    )
    grid_partial_source = File.read(
      File.expand_path("../app/views/recording_studio_attachable/recording_attachments/_grid.html.erb", __dir__)
    )
    list_partial_source = File.read(
      File.expand_path("../app/views/recording_studio_attachable/recording_attachments/_list.html.erb", __dir__)
    )

    assert_includes view_source, "flat_pack_page_nav("
    assert_includes view_source, "anchor_href: attachment_page_nav_anchor_url(fallback: main_app.root_path)"
    assert_includes view_source, 'content_for :title, t("recording_studio.attachable.library.title")'
    assert_includes view_source, "view: @view_mode"
    assert_includes view_source, "FlatPack::Button::Pill::Component.new("
    assert_includes view_source, "href: recording_attachments_path(@recording, navigation_params.merge(listing_params.merge(view: :grid)))"
    assert_includes view_source, "href: recording_attachments_path(@recording, navigation_params.merge(listing_params.merge(view: :list)))"
    assert_includes view_source, 'data-controller="recording-studio-attachable--view-mode"'
    assert_includes view_source, 'data-action="popstate@window->recording-studio-attachable--view-mode#syncFromLocation turbo:frame-load@document->recording-studio-attachable--view-mode#syncFromLocation turbo:load@document->recording-studio-attachable--view-mode#syncFromLocation"'
    assert_includes view_source, 'turbo_frame: "recording-attachments-results"'
    assert_includes view_source, 'action: "click->recording-studio-attachable--view-mode#select"'
    assert_includes view_source, 'recording_studio_attachable__view_mode_target: "pill"'
    assert_includes view_source, 'view_mode: "grid"'
    assert_includes view_source, 'view_mode: "list"'
    assert_includes view_source, '<%= hidden_field_tag :view, @view_mode, data: { recording_studio_attachable__view_mode_target: "viewInput" } %>'
    assert_includes view_source, "FlatPack::Search::Component.new("
    assert_includes view_source, 'placeholder: t("recording_studio.attachable.library.search_placeholder")'
    assert_includes view_source, 'icon: "magnifying-glass"'
    assert_includes view_source, "FlatPack::EmptyState::Component.new("
    assert_includes attachments_page_source, "view_mode = local_assigns.fetch(:view_mode)"
    assert_includes attachments_page_source, "list_view = view_mode == :list"
    assert_includes attachments_page_source, "if list_view"
    assert_includes view_source, "navigation_params: navigation_params,"
    assert_includes view_source, 'turbo_frame_tag "recording-attachments-results"'
    assert_includes attachments_page_source, "loading_variant: list_view ? :inline : :cards"
    assert_includes attachments_page_source, "view: view_mode"
    assert_includes grid_partial_source, 'FlatPack::Grid::Component.new(cols: 2, class: "items-stretch gap-6 lg:grid-cols-5", data: { pagination_content: true })'
    assert_includes grid_partial_source, 'card.media aspect_ratio: "4/3", padding: :none, class: "relative bg-(--surface-muted-background-color)"'
    assert_includes grid_partial_source, "clickable: show_open"
    assert_includes grid_partial_source, "href: show_open ? routes.attachment_path(attachment_recording, navigation_params) : nil"
    assert_not_includes grid_partial_source, "card.body do"
    assert_includes grid_partial_source, 'class: "absolute inset-0 h-full w-full object-cover opacity-0 transition-opacity duration-200"'
    assert_includes grid_partial_source, 'data-recording-studio-attachable--image-fallback-target="skeleton"'
    assert_includes grid_partial_source, 'FlatPack::Skeleton::Component.new(variant: :rectangle, shimmer: true, width: "100%", height: "100%")'
    assert_includes grid_partial_source, "load->recording-studio-attachable--image-fallback#showImage"
    assert_includes grid_partial_source, "error->recording-studio-attachable--image-fallback#showFallback"
    assert_includes grid_partial_source, 'data-recording-studio-attachable--image-fallback-target="fallback"'
    assert_includes grid_partial_source, 't("recording_studio.attachable.attachments.preview_unavailable")'
    assert_includes grid_partial_source, 't("recording_studio.attachable.attachments.image_fallback")'
    assert_includes grid_partial_source, "FlatPack::EmptyState::Component.new("
    assert_includes grid_partial_source, 'icon: "exclamation-triangle"'
    assert_includes grid_partial_source, 'icon: "document-text"'
    assert_includes grid_partial_source, 'class: "h-full w-full px-2! py-2!"'
    assert_includes grid_partial_source, 't("recording_studio.attachable.attachments.file_fallback")'
    assert_includes grid_partial_source, "preview_path = authorized_attachment_preview_path(attachment_recording, :med)"
    assert_includes grid_partial_source, "attachable_preview_image_tag preview_path"
    assert_includes grid_partial_source, "loading: attachable_image_loading(index, eager_count: 6)"
    assert_includes grid_partial_source, "attachment_path(attachment_recording, navigation_params)"
    assert_not_includes grid_partial_source, "authorized_attachment_file_path(attachment_recording)"
    assert_not_includes grid_partial_source, '<h2 class="text-base font-semibold"><%= attachment.name %></h2>'
    assert_includes list_partial_source, "FlatPack::Table::Component.new("
    assert_includes list_partial_source, "data: attachments"
    assert_includes list_partial_source, "tbody_data: { pagination_content: true }"
    assert_includes list_partial_source, "preview_column = lambda do |attachment_recording|"
    assert_includes list_partial_source, "name_column = lambda do |attachment_recording|"
    assert_includes list_partial_source, "actions_column = lambda do |attachment_recording|"
    assert_includes list_partial_source, 't("recording_studio.attachable.attachments.preview_column")'
    assert_includes list_partial_source, 't("recording_studio.attachable.attachments.name_column")'
    assert_includes list_partial_source, 't("recording_studio.attachable.attachments.actions_column")'
    assert_not_includes list_partial_source, "FlatPack::Card::Component"
    assert_not_includes list_partial_source, "card.body do"
    assert_not_includes list_partial_source, ">Kind<"
    assert_not_includes list_partial_source, ">Type<"
    assert_not_includes list_partial_source, ">Size<"
    assert_includes list_partial_source, 'class: "block max-w-[12rem] truncate font-medium sm:max-w-[18rem]"'
    assert_includes list_partial_source, 'number_to_human_size(attachment.byte_size, strip_insignificant_zeros: true).downcase.delete(" ")'
    assert_includes list_partial_source, "tag.div(\"\#{display_content_type} \#{display_size}\", class: \"text-xs text-(--surface-muted-content-color)\")"
    assert_includes list_partial_source, 'data: { turbo_frame: "_top" }'
    assert_operator list_partial_source.scan("attachment_path(attachment_recording, navigation_params)").length, :>=, 2
    assert_includes list_partial_source, "preview_path = authorized_attachment_preview_path(attachment_recording, :square_small)"
    assert_includes list_partial_source, "image_tag(preview_path"
    assert_includes list_partial_source, 't("recording_studio.attachable.attachments.download")'
    assert_includes list_partial_source, 'icon: "arrow-down-tray"'
    assert_includes list_partial_source, "icon_only: true"
    assert_includes list_partial_source, 't("recording_studio.attachable.attachments.download_aria")'
    assert_includes list_partial_source, 't("recording_studio.attachable.attachments.trash")'
    assert_includes list_partial_source, "destroy_attachment_path(attachment_recording)"
    assert_includes list_partial_source, 'icon: "trash", icon_only: true'
    assert_includes list_partial_source, 't("recording_studio.attachable.attachments.trash_aria")'
    assert_includes list_partial_source, 'type: "submit"'
    assert_not_includes list_partial_source, "<table class="
    assert_not_includes list_partial_source, 'text: "View"'
    assert_not_includes list_partial_source, "<%= attachment.original_filename %>"
    assert_not_includes view_source, "No matching attachments"
    assert_not_includes view_source, "Try another image name."
    assert_includes view_source, 't("recording_studio.attachable.library.empty_title")'
    assert_not_includes view_source, 'text: "Previous"'
    assert_not_includes view_source, 'text: "Next"'
    assert_not_includes view_source, "FlatPack::Carousel::Component"
    assert_not_includes view_source, "variant: :h4"
    assert_not_includes view_source,
                        "<div class=\"space-y-1\">\n                <h2 class=\"text-base font-semibold\"><%= attachment.name %></h2>"
    assert_not_includes view_source, 'attachment.description.presence || "No description yet"'
    assert_not_includes view_source, "No description yet"
    assert_not_includes view_source, 'attachment.image? ? "Preview unavailable" : attachment.original_filename'
    assert_not_includes view_source, "Scope:"
    assert_not_includes view_source, "Kind:"
    assert_not_includes view_source, "Search by attachment name"
    assert_not_includes view_source, "Bulk remove selected"
    assert_not_includes view_source, "attachment_ids[]"
    assert_not_includes view_source, '<div class="grid gap-6 md:grid-cols-2 xl:grid-cols-3">'
    assert_includes attachments_page_source, "view_mode = local_assigns.fetch(:view_mode)"
    assert_includes attachments_page_source, "if list_view"
    assert_includes attachments_page_source, 'render "grid", attachments: attachments'
    assert_includes attachments_page_source, 'render "list", attachments: attachments'
    assert_includes attachments_page_source, "FlatPack::PaginationInfinite::Component.new("
    assert_includes attachments_page_source, "append_only: true"
    assert_includes attachments_page_source, "loading_variant: list_view ? :inline : :cards"
    assert_includes attachments_page_source, 'loading_text: view_mode == :grid ? t("recording_studio.attachable.library.loading_more_attachments") : t("recording_studio.attachable.library.loading_more_rows")'
    assert_not_includes view_source, 'data-controller="flat-pack--tabs"'
    assert_not_includes view_source, 'href: "#recording-attachments-grid-panel"'
    assert_not_includes view_source, 'href: "#recording-attachments-list-panel"'
    assert_not_includes view_source, "<% card.body do %>\n                <%= render FlatPack::PageTitle::Component.new("
    assert_no_match(/FlatPack::Badge::Component\.new\([^\n]+style:\s*:secondary/, view_source)
  end

  def test_list_infinite_pagination_uses_inline_loading_to_avoid_standalone_table_gap
    attachments_page_path = File.expand_path(
      "../app/views/recording_studio_attachable/recording_attachments/_attachments_page.html.erb", __dir__
    )
    attachments_page_source = File.read(attachments_page_path)

    assert_includes attachments_page_source, "list_view = view_mode == :list"
    assert_includes attachments_page_source, "loading_variant: list_view ? :inline : :cards"
    assert_not_includes attachments_page_source, "loading_variant: view_mode == :grid ? :cards : :table"
  end

  def test_attachment_show_view_hides_edit_controls_and_internal_ids
    view_path = File.expand_path("../app/views/recording_studio_attachable/attachments/show.html.erb", __dir__)
    view_source = File.read(view_path)

    assert_includes view_source, "preview_path = authorized_attachment_preview_path(@attachment_recording, :large)"
    assert_includes view_source, "attachable_preview_image_tag preview_path"
    refute_includes view_source, 'loading: "lazy"'
    assert_includes view_source, 'data-controller="recording-studio-attachable--image-fallback"'
    assert_includes view_source, 'class="absolute inset-0 flex items-stretch justify-stretch"'
    assert_includes view_source, 'data-recording-studio-attachable--image-fallback-target="skeleton"'
    assert_includes view_source, "variant: :rectangle"
    assert_includes view_source, "shimmer: true"
    assert_includes view_source, 'class: "h-full w-full rounded-none"'
    assert_not_includes view_source, "--skeleton-background-color:"
    assert_includes view_source, 'class: "absolute inset-0 h-full w-full object-cover opacity-0 transition-opacity duration-200"'
    assert_includes view_source, "load->recording-studio-attachable--image-fallback#showImage"
    assert_includes view_source, "error->recording-studio-attachable--image-fallback#showFallback"
    assert_includes view_source, 'data-recording-studio-attachable--image-fallback-target="fallback"'
    assert_includes view_source, 't("recording_studio.attachable.attachments.preview_unavailable")'
    assert_includes view_source, 't("recording_studio.attachable.attachments.trash")'
    assert_includes view_source, "destroy_attachment_path(@attachment_recording, slot: @attachment.slot)"
    assert_includes view_source, 'type: "submit"'
    assert_includes view_source, 't("recording_studio.attachable.attachments.save")'
    assert_not_includes view_source, 'text: "Save revision"'
    assert_not_includes view_source, 'file_field_tag "attachment[signed_blob_id]"'
    assert_not_includes view_source, 'title: "Edit attachment"'
    assert_not_includes view_source, 'subtitle: "Update the attachment metadata."'
    assert_not_includes view_source, "FlatPack::Badge::Component"
    assert_not_includes view_source, 'controller: "recording-studio-attachable--attachment-revision-upload"'
    assert_not_includes view_source, 'hidden_field_tag "attachment[signed_blob_id]"'
    assert_not_includes view_source, 'file_field_tag "attachment[file]"'
    assert_includes view_source, 't("recording_studio.attachable.attachments.download")'
    assert_not_includes view_source, "Recording id"
    assert_not_includes view_source, "Parent recording id"
  end

  def test_provider_hooks_are_wired_through_the_main_engine
    library_source = File.read(File.expand_path("../lib/recording_studio_attachable.rb", __dir__))
    adapter_source = File.read(File.expand_path("../lib/recording_studio_attachable/adapter.rb", __dir__))
    engine_source = File.read(File.expand_path("../lib/recording_studio_attachable/engine.rb", __dir__))
    initializer_template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_attachable/install/templates/recording_studio_attachable_initializer.rb",
        __dir__
      )
    )
    launcher_source = File.read(
      File.expand_path("../app/javascript/controllers/recording_studio_attachable/provider_launchers.js", __dir__)
    )
    connect_form = File.read(
      File.expand_path("../app/views/recording_studio_attachable/providers/_connect_form.html.erb", __dir__)
    )
    browser = File.read(
      File.expand_path("../app/views/recording_studio_attachable/providers/_remote_file_browser.html.erb", __dir__)
    )
    provider_controller = File.read(
      File.expand_path("../app/controllers/recording_studio_attachable/provider_controller.rb", __dir__)
    )
    upload_view = File.read(
      File.expand_path("../app/views/recording_studio_attachable/attachment_uploads/_uploader.html.erb", __dir__)
    )
    generator = File.read(
      File.expand_path("../lib/generators/recording_studio_attachable/install/install_generator.rb", __dir__)
    )

    assert_includes library_source, "ActiveSupport.run_load_hooks(:recording_studio_attachable, RecordingStudioAttachable)"
    refute_includes library_source, "Dir["
    assert_includes adapter_source, "def register_adapter_routes(key, &block)"
    assert_includes adapter_source, "adapter routes already registered"
    assert_includes engine_source, "recording_studio_attachable.adapter_routes"
    assert_includes initializer_template, ":my_cloud"
    assert_includes initializer_template, "register_adapter_routes(:my_cloud)"
    assert_includes initializer_template, "RecordingStudioAttachable::ProviderController"
    assert_includes initializer_template, "Services::ImportRemoteFiles.call"
    assert_includes launcher_source, "export function loadScript"
    assert_includes launcher_source, "export function createBootstrapCache"
    assert_includes launcher_source, "export function providerNeedsAuth"
    assert_includes launcher_source, "export function openProviderAuth"
    assert_includes launcher_source, "export function csrfToken"
    assert_includes connect_form, 't("recording_studio.attachable.providers.connect_help"'
    assert_includes browser, 'render "recording_studio_attachable/providers/connect_form"'
    assert_includes browser, "FlatPack::List::Component.new(style: :plain, divider: true)"
    assert_includes browser, "FlatPack::List::Item.new(href: open_url, style: :plain, title: folder_name)"
    assert_includes browser, 'name: "file_ids[]"'
    assert_includes browser, "help_text: file_type&.to_s"
    assert_includes browser, "id: checkbox_id"
    assert_not_includes browser, "check_box_tag"
    assert_not_includes browser, "leading:"
    assert_not_includes browser, "rounded-lg border border-(--surface-border-color)"
    assert_includes provider_controller, "class_attribute :upload_provider_key"
    assert_includes upload_view, "upload_provider_launcher_modules"
    assert_includes upload_view, 'javascript_tag(%(import #{module_path.to_json}), type: "module", nonce: true)'
    assert_includes generator, 'pin "recording_studio_attachable/provider_launchers"'
  end

  def test_attachment_file_button_uses_file_only_replace_controls
    button_source = File.read(
      File.expand_path("../app/views/recording_studio_attachable/attachment_file_buttons/_button.html.erb", __dir__)
    )
    helper_source = File.read(
      File.expand_path("../app/helpers/recording_studio_attachable/attachment_file_buttons_helper.rb", __dir__)
    )

    assert_includes helper_source, "def render_attachment_file_button(recording, return_to:, target: nil, presentation: nil, slot: nil)"
    assert_includes helper_source, "def attachment_preview_url(recording, variant: :square_med, slot: nil)"
    assert_includes button_source, "recording-studio-attachable--attachment-revision-upload"
    assert_includes button_source, 'class: "inline-flex min-w-0 max-w-full flex-wrap items-center gap-2"'
    assert_includes button_source, "min-w-0 max-w-full text-sm"
    assert_includes button_source, "flat-pack:file-input:change->recording-studio-attachable--attachment-revision-upload#fileSelected"
    assert_includes button_source, "FlatPack::FileInput::Component.new("
    assert_includes button_source, "variant: :button"
    assert_includes button_source, "text: pick_button_text"
    assert_includes button_source, "style: :secondary"
    assert_includes button_source, "max_files: 1"
    assert_not_includes button_source, 'icon: "camera"'
    assert_not_includes button_source, "icon_only: true"
    assert_not_includes button_source, "attachment-revision-upload#browse"
    assert_not_includes button_source, "FlatPack::Button::Component.new("
    assert_includes button_source, "attachable_routes.recording_direct_uploads_path(recording, slot: slot)"
    assert_includes button_source, "attachable_attachment_path(attachment_recording"
    assert_includes button_source, "form_method = attachment_recording.present? ? :patch : :post"
    assert_includes button_source, "attachable_attachment_imports_path"
    assert_no_match(/turbo_frame_tag/, button_source)
    assert_not_includes button_source, "FlatPack::EmptyState::Component.new("
    assert_not_includes button_source, "href: attachment_path("
    assert_not_includes button_source, "FlatPack::TextInput::Component"
    assert_not_includes button_source, 'text: "Save"'
  end

  def test_attachment_revision_upload_controller_uploads_the_selected_file_and_auto_submits
    controller_path = File.expand_path(
      "../app/javascript/controllers/recording_studio_attachable/attachment_revision_upload_controller.js", __dir__
    )
    controller_source = File.read(controller_path)

    assert_includes controller_source, "autoSubmit: { type: Boolean, default: false }"
    assert_includes controller_source, "signedBlobFieldName"
    assert_includes controller_source, "const [file] = event.detail?.files || []"
    assert_includes controller_source, "this.releaseSourceFile(event)"
    assert_includes controller_source, 'input.value = ""'
    assert_not_includes controller_source, "browse()"
    assert_not_includes controller_source, "fileInputTarget"
    assert_includes controller_source, "if (this.autoSubmitValue) {"
    assert_includes controller_source, "this.element.requestSubmit()"
    assert_includes controller_source, 'i18nText("revision.uploading", "Uploading…")'
    assert_includes controller_source, 'i18nText("revision.optimizing_complete_uploading", "Optimizing complete. Uploading…")'
    assert_includes controller_source, 'i18nText("revision.upload_ready", "Upload ready.")'
    refute_includes controller_source, "uploadFile.name"
    refute_includes controller_source, "%{name}" # rubocop:disable Style/FormatStringToken
  end

  def test_upload_queue_prefers_the_extensionless_name_and_truncates_it
    controller_source = File.read(
      File.expand_path("../app/javascript/controllers/recording_studio_attachable/upload_controller.js", __dir__)
    )
    entry_name = controller_source[/entryName\(entry\) \{\n    return .+\n  \}/]

    assert_includes entry_name, "entry.name || entry.file?.name"
    refute_includes entry_name, "entry.file?.name || entry.name"
    assert_includes controller_source, '<p class="truncate font-medium">${this.escapeHtml(this.entryName(entry))}</p>'
    assert_includes controller_source, '<div class="min-w-0">'
  end
end
