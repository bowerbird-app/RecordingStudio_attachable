# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.50.0] - 2026-12-31

### Changed

- Development and dummy pins move to Recording Studio `v7.17.0` (`~> 7.17`), Flatpack `v0.5.42` (`~> 0.5`), Accessible `v0.71.0` (`~> 0.71`), Admin `v2.35.0` (`~> 2.35`), API `v1.34.0` (`~> 1.34`), Cache `v0.11.0` (`~> 0.11`), Icons `v0.6.0` (`~> 0.6`), Logs `v0.10.0` (`~> 0.10`), MCP `v0.58.0` (`~> 0.58`), Metrics `v0.12.0` (`~> 0.12`), Moveable `v6.2.0` (`~> 6.2`), Oauth `v0.30.0` (`~> 0.30`), Site Settings `v0.7.1` (`~> 0.7`), and Trashable `v1.4.0` (`~> 1.4`). The dummy also pins Google Drive `v0.8.0` (`~> 0.8`), Dropbox `v0.8.0` (`~> 0.8`), and Orderable `v0.13.0` (`~> 0.13`). Admin `2.35.0` needs Orderable, so the root Gemfile now pins Orderable `v0.13.0` as a development dependency. Gemspec runtime ranges stay the same, so host runtime floors do not change. These pins are development and test dependencies.
- Dummy API boot sets `config.root_type` to `Workspace` and the operations API `root_type` to `AdminRoot`, and drops `api_management_authorization_required`.
- Security: lockfile-only dependency updates (root: debug 1.11.0 → 1.13.3, nokogiri 1.19.7 → 1.20.0, puma 8.1.2 → 8.2.1, rdoc 8.1.0 → 8.2.0, redis-client 0.31.0 → 0.32.0, simplecov 0.22.0 → 1.3.3; dummy: bootsnap 1.19.0 → 1.27.1, debug 1.11.0 → 1.13.3, kamal 2.9.0 → 2.13.0, nokogiri 1.19.7 → 1.20.0, puma 8.1.2 → 8.2.1, rdoc 8.1.0 → 8.2.0, redis-client 0.31.0 → 0.32.0).

### Upgrade Notes

- Bump to 0.50.0. Previous is 0.49.2. No migration. No breaking changes in this gem's runtime API.
- Hosts that pin these companion gems in development or CI should move to the tags above. Gemspec floors stay the same.
- Hosts on Recording Studio API `>= 1.26` need `config.root_type` and must drop `api_management_authorization_required`.

## [0.49.2] - 2026-12-23

### Changed

- `PreviewCache.stable_url` returns `DirectUrl.build(blob.key)` when `url_mode` is `:direct`, `direct_url_host` is set, and the blob has a key. `stored_variant_urls`, `stored_variant_url`, `stored_attachment_variant_url`, and the `attachments#preview` redirect then use `https://<direct_url_host>/<blob_key>`. `:direct` without a host, or `:rails`, still uses the day-bucketed `StorageUrl`.
- `AttachmentPayload.signed_file_url` stays `StorageUrl.for(blob)`, including in `:direct` mode.

### Upgrade Notes

- Bump to 0.49.2. Previous is 0.49.1. No migration. No breaking changes for hosts that keep `url_mode` at `:rails`.
- Hosts with `url_mode = :direct` and `direct_url_host` set should expect stored variant URLs and ready preview redirects to use the unsigned host URL. API `urls.signed_file_url` is still the signed storage URL.

## [0.49.1] - 2026-12-21

### Fixed

- Image cards in the collection editor no longer print the stored filename above the type, dimensions, and file size. A file that is not an image still shows its name there.
- The inline upload button status reads "Uploading…", "Optimizing complete. Uploading…", or "Upload ready." The file name stays off that line.
- The upload queue uses the name without its extension, and a long name truncates instead of stretching the row.
- An enlarged preview and a Grid edit modal use the caption as the title when there is one. A name someone typed still shows. A name that is only the uploaded filename shows as "Image".

### Upgrade Notes

- Bump to 0.49.1. Previous is 0.49.0. No migration. No breaking changes. Stored `name` and `original_filename` are unchanged, and downloads still use `original_filename`.
- Hosts that overrode `revision.uploading_name` or `revision.name_is_ready` should move that copy to `revision.uploading` and `revision.upload_ready`. Those lines no longer accept `%{name}`. The optimizing line for this button is `revision.optimizing_complete_uploading`.

## [0.49.0] - 2026-12-20

### Changed

- The seven default resized variants are WebP: `small`, `med`, `large`, `xlarge`, `square_small`, `square_med`, and `square_large`. The uploaded original stays in its uploaded format. A still GIF becomes WebP. An animated GIF becomes animated WebP and keeps its frames, timing, and loop. A square copy crops every frame the same way.
- A host can still set another format on a variant through `config.image_variants`. A size-only override keeps WebP.

### Added

- `bin/rails recording_studio_attachable:backfill_image_variants` enqueues `PreprocessVariantsJob` for every stored image attachment. The job builds `config.preprocessed_variants` as WebP, including animated WebP for an animated GIF. Run it after upgrading. Copies already built for the old transformations stay in storage. A missing copy is also built on the first preview request.

### Upgrade Notes

- Bump to 0.49.0. Previous is 0.48.0. No migration.
- Preview responses for the default variants use `image/webp`, including an animated GIF. The download route still sends the original file.
- Run `bin/rails recording_studio_attachable:backfill_image_variants` so stored images get the new copies before the next page view. The task enqueues jobs. It does not rewrite originals.
- A host that set `config.image_variants` with only a size keeps the new WebP default. Set `format:` on that variant to choose another format.

## [0.48.0] - 2026-12-20

### Added

- Collection editor modals wait to load the enlarged preview until the modal opens. The preview uses the `:large` variant. A Download action still opens the original file.
- Hidden List, Slides, and Grid modes in the collection editor leave their preview images unloaded until that mode is shown.
- Gallery and list thumbnails below the fold use `loading="lazy"`. Known blob width and height are set on the image when metadata already has them. The attachment page hero stays eager.
- `Queries::ForRecording#first` returns one matching attachment with the same filters and newest-first order as the paged query, and without a `COUNT`. `recording.attachment(slot:)` and the file button use that path.

### Upgrade Notes

- Bump to 0.48.0. Previous is 0.47.0. No migration. No breaking changes.
- Hosts that scrape collection editor HTML for the original file `src` should read the deferred `:large` preview and the Download link instead. Access checks and preview endpoints are unchanged.

## [0.47.0] - 2026-12-19

### Added

- `prepare_stored_variant_urls(recordings, variant_name, scope: nil)` and `RecordingStudioAttachable::PreviewPaths.prepare(recordings, variant_name, context, scope: nil)` take an optional parent recording. When `scope:` is present, the viewer is authorized once for that parent. Each child attachment still has to descend from the scope, keep attachable enabled on its owner, pass trash checks up to the scope, and pass `attachable_available_for?` on the child owner. The scope itself does not need `:attachable`. Direct file, attachment, and preview endpoints are unchanged.

### Upgrade Notes

- Bump to 0.47.0. Previous is 0.46.2. No migration. No breaking changes.
- Pass `scope:` only when every child owner shares that parent's permission boundary. Omit it to keep the per-owner check.

## [0.46.2] - 2026-12-18

### Added

- Collection saves from a FlatPack modal can skip the success toast. Pass `modal_toast: false` to `attachment_collection_editor` (or send `modal_toast=0` on the form). The close stream still runs. Omit the option and the save still toasts "Saved."
- A successful modal save responds with `Content-Type: text/vnd.turbo-stream.html` and an unescaped `<turbo-stream action="flat_pack_modal_close">` body. Hosts that post with `data-turbo-stream` can close the modal. This does not raise the `flat_pack` floor.

### Upgrade Notes

- Bump to 0.46.2. Previous is 0.46.1. No migration. No breaking changes. No new environment variable.
- Presskits and other hosts that want a silent close pass `modal_toast: false` next to `modal_id:`. Existing callers that omit it keep the toast.

## [0.46.1] - 2026-12-17

### Fixed

- The attachment page Trash button in the top nav uses the medium button size.

### Upgrade Notes

- Bump to 0.46.1. Previous is 0.46.0. No migration. No breaking changes. No new environment variable.

## [0.46.0] - 2026-12-17

### Added

- Named attachment slots. `RecordingStudio::Capabilities::Attachable.to(slots:)` declares a place such as `avatar`, `background`, or `gallery`. Each slot inherits the parent limits and can override `allowed_content_types`, `max_file_size`, `max_file_count`, image dimension limits, and `enabled_attachment_kinds`. `cardinality` is `:many` when omitted, or `:one`.
- A `:one` slot keeps one active file. Uploading or importing again replaces that file in place and keeps the revision history and the slot. A batch of more than one file into a `:one` slot is refused. A trashed file does not occupy the slot. Restoring a trashed file into a `:one` slot that already has an active file is refused.
- `recording.attachments`, `images`, `files`, and `has_attachments?` take `slot:`. `recording.attachment(slot:)` returns the active file in that slot, or nil. A blank slot on a read does not filter.
- Uploads, imports, removal, and file replacement take `slot:`. The direct-upload blob stores the slot and the attach step checks it again.
- The file button, upload modal, and library take `slot:`. Modal ids include the slot, so two single-file buttons on one page stay separate.
- API and MCP `create_upload`, `attach`, `import_attachment`, and `list_attachments` take an optional `slot`. `list_attachments` returns the active files. Hosts that allowlist `capability_actions` add `list_attachments` when they want that action.

### Upgrade Notes

- Bump to 0.46.0. Previous is 0.45.1. Run `bin/rails recording_studio_attachable:install:migrations` and migrate. That adds a nullable `slot` string on `recording_studio_attachable_attachments`, plus an index. Existing rows stay `slot: nil`.
- A recordable with no `slots:` is unchanged. Sending a slot to one is refused. A recordable with `slots:` requires a declared slot on every upload, import, attach, and list. Omitting `slot` does not fall back to the looser parent limits.
- `max_file_count` is still the cap for one upload or import batch, not a lifetime total. `:one` is the rule that the slot has one active file.
- `render_attachment_file_button` takes `slot:`. Leave it unset for an untyped parent. Pass a different turbo frame `target:` for each button on the same page.
- Add `list_attachments` to a type's `capability_actions` to expose the list action. Types that do not list it stay as they are. Upload and import still require `rights_confirmed: true`. `image/*` still does not include `image/svg+xml` unless that type is named.

## [0.45.1] - 2026-12-16

### Added

- A successful collection save from a FlatPack modal returns `turbo_stream.flat_pack_modal_close` with a success toast. The editor reads `modal_id` from the form, or from the navigable turbo frame `{modal_id}-screen`. Pass `modal_id:` to `attachment_collection_editor` when the save is retargeted to `_top`. Saves outside a modal still redirect. A failed save inside a modal does not close it.

### Upgrade Notes

- Bump to 0.45.1. Previous is 0.45.0. No migration. No new environment variable.
- Hosts that already ship FlatPack `flat_pack_modal_close` (Presskits on FlatPack 0.5) pick this up. Pass `modal_id:` when the collection editor sits in a modal whose save does not keep the `{modal_id}-screen` turbo frame.
- This gem still requires `flat_pack >= 0.2.22`. `flat_pack_modal_close` is on FlatPack 0.5. A host on 0.2.22 that never sends `modal_id` is unchanged.

## [0.45.0] - 2026-12-14

### Added

- `RecordingStudioAttachable::FileListComponent` lists a recording's files for a host view or another component. `attachable_file_list(recording, **opts)` renders it. The helper is on every view and on `ViewComponent::Base`. Links use the mounted engine routes (`attachment_path`, `download_attachment_path`, `destroy_attachment_path`).
- `kind:` is passed to `recording.attachments`. `per_page:` limits the page. `view: :list` is the Flatpack table. `view: :grid` is the same card grid as the library. `actions:` chooses open, download, and remove. `return_to:` is sent on the open link and the remove form.
- The component calls `prepare_stored_variant_urls` once for the rows. Thumbnails use `stored_attachment_variant_url`, then `authorized_attachment_preview_path`.
- View uses `Authorization` for `:view`. Download is shown only when `:download` is allowed. Remove is shown only when `:remove` is allowed. A denied viewer gets no rows. Pass `empty:` or the `empty` slot for that case. Grants stay on Accessible.

### Upgrade Notes

- Bump to 0.45.0. Previous released version is 0.43.3. Open PR #113 claims 0.44.0 and has not shipped, so this release skips 0.44.0. No migration. No new environment variable.
- Call `attachable_file_list(recording)` from a host page or from another component. Links use the mounted engine routes. Remove posts to the existing destroy route and `Services::RemoveAttachment`. That trashes the file when Trashable is present and destroys the recording otherwise. Trashable is only needed for restore.
- The library pages still render `_list` and `_grid`. They pick up engine-scoped route calls and keep the same buttons.

## [0.43.3] - 2026-12-10

### Fixed

- Request-path remote imports no longer hold an Active Record connection while `SafeRemoteFetch` waits on the network. The flow is authorize through Accessible, `connection_pool.release_connection`, fetch, then persist. Rails 8.1 leases a sticky connection for the whole request, so `with_connection` would keep it. `release_connection` is the supported way to return it during I/O. If a transaction is already open, the connection stays checked out.
- Authorization now runs before the remote fetch, so not-authorized errors come before URL/host errors.
- `create_upload` with `file` and `fetch_upload` use the same release around `SafeRemoteFetch`.

### Upgrade Notes

- Bump to 0.43.3. Previous is 0.43.2. No migration. No new environment variable.
- Hosts with a small pool and Puma threads that call `import_attachment` (including MCP) pick this up automatically. SafeRemoteFetch timeouts and SSRF guards are unchanged.

## [0.43.2] - 2026-12-10

### Fixed

- `SafeRemoteFetch` passes `p_addr = nil` to `Net::HTTP.start` so `HTTPS_PROXY` / `HTTP_PROXY` / `ALL_PROXY` cannot intercept the connection. The request still uses the pinned public IP.
- Host names that are unusual IP literals are parsed as addresses before DNS. Decimal, hex, octal, and short IPv4 forms, plus IPv6 bracket and IPv4-mapped hosts, are refused when they are loopback or otherwise private.
- IPv4-compatible IPv6 hosts (`::/96`, including `[::127.0.0.1]` and `[::10.0.0.1]`) are refused.

### Upgrade Notes

- Bump to 0.43.2. Previous is 0.43.1. No migration. No new environment variable.
- Hosts with `import_allowed_hosts = []` (any public HTTPS host) pick this up automatically. Environment HTTP proxies are ignored for these downloads. Unusual loopback URL forms such as `https://2130706433/` and `https://[::ffff:127.0.0.1]/` are refused. IPv4-compatible IPv6 hosts such as `https://[::127.0.0.1]/` are refused.

## [0.43.1] - 2026-12-10

### Fixed

- The image collection list keeps the preview beside Caption, Credit, and Alt text when the host stylesheet has `sm:flex-row` and `w-auto` but not `sm:w-52`. The preview wrapper is `w-auto sm:w-52 sm:max-w-52`.

### Upgrade Notes

- Bump to 0.43.1. Previous is 0.43.0. No migration. No new environment variable.
- Hosts that render the gem editor pick this up from the template. A copied `_editor.html.erb` should change that list preview wrapper from `w-full` to `w-auto`. Leave `sm:w-52` and `sm:max-w-52`. No Tailwind rebuild is required when `w-auto` is already compiled.
- Below `sm` the row stays stacked. The preview is a flex item with `width: auto`, so it still stretches across the card.
- Dummy lock resolves addressable 2.10.0. The previous lock was 2.9.2. This gem does not depend on addressable.

## [0.43.0] - 2026-12-07

### Added

- `RecordingStudioAttachable.stored_variant_urls(recordings, variant_name, authorized:)` and `stored_variant_url` return the day-bucketed storage URL for variants that are already processed. `authorized:` must be exactly `true`. Anything else returns nil and does not sign. An unprocessed variant returns nil so the caller keeps the preview route. One query loads the list.

### Changed

- Grid, list, show, collection, and picker thumbnail images use that URL when the viewer may view the attachment and the size is already processed. They keep `authorized_attachment_preview_path` otherwise. Inline and picker `variant_urls` stay on the preview path.
- A ready preview redirect's `Cache-Control` max-age is the seconds left until the signed URL expires (`bucket_start + 48.hours`), minus 60 seconds, and at least 86400 while that still fits. It stays `private` unless an anonymous viewer may view the attachment. The S3 `response_cache_control` parameter and `attachments#file` stay `max-age=86400`.
- A ready preview skips the ancestor recordable preload unless a host `authorize_with` or `attachable_available_for?` will read those rows.
- A preview decides public versus private cache from the authorization it already ran. It repeats only the anonymous role check, and only when a host `authorize_with` can allow a viewer with no actor. Availability runs again only when `attachable_available_for?` can answer differently for that viewer.

### Upgrade Notes

- Bump to 0.43.0. Previous is 0.42.3. No migration. No new environment variable.
- Presigned storage URLs are bearer links. They last until the start of the current UTC day plus 48 hours. Anyone with the URL can fetch the bytes until then. Pass `authorized: true` only after the viewer is allowed to view the attachment. Do not store the URL in saved content. `authorized_attachment_inline_variant_urls` still returns preview paths.
- `authorized_attachment_preview_path` is still the preview route. Picture tags prefer `stored_attachment_variant_url` and fall back to that path. Downstream callers such as presskits `cover_image.rb` and `direct_images.rb` can call `stored_variant_url` after they check access.
- A browser may cache the preview 302 for longer than 24 hours early in the UTC day, and never past the signed `Location`. The file response is unchanged.
- Accessible still walks ancestors on `Authorization.allowed?`. That method does not accept a preloaded chain.

## [0.42.3] - 2026-12-07

### Added

- `attachment_payload` adds `urls.signed_file_url` after the viewer can see the file. The value is `RecordingStudioAttachable::StorageUrl.for(blob)`: an absolute, session-free storage URL for the original bytes. MCP widgets that cannot send a cookie should fetch this URL, not `urls.file_url`. `urls.file` and `urls.file_url` are unchanged. `attachments#file` still requires a session.
- The signed URL uses the same UTC-day window as previews (`UrlBucket.current`): the window starts at that day's UTC midnight, `expires_in` is 48 hours, and the URL stays valid at least until the next UTC midnight.

### Upgrade Notes

- Bump to 0.42.3. Previous is 0.42.2. No migration. No new environment variable.
- Clients that render a file in a cookieless widget should read `urls.signed_file_url`. Keep using `urls.file` or `urls.file_url` for in-app session fetches.
- Dummy and gem locks resolve `websocket-driver` 0.9.2 (CVE-2026-144293, CVE-2026-144294).

## [0.42.2] - 2026-12-07

### Added

- `recording.attachments`, `recording.images`, and `recording.files` take `include_files:` (default `true`). Pass `false` to preload only the attachment recordable. `name` and `original_filename` stay on that row, and the file and blob stay unloaded. `Queries::ForRecording#call` and `#unpaged` take the same keyword.

### Upgrade Notes

- Bump to 0.42.2. Previous is 0.42.1. No migration. No new environment variable.
- Existing callers keep the file and blob preload. Pass `include_files: false` when a list only reads `name` and `original_filename`.

## [0.42.1] - 2026-12-07

### Changed

- MCP `create_upload` copy tells the caller to pass the returned `signed_blob_id` to the tool that owns the record's image or file. It no longer says to call `attach` next. Identity `create_upload` (`workspace_create_upload`) names `workspace_set_image` as the example. OpenAPI `create_upload` summary and description use the same next step, without naming a tool that may be off that API.

### Upgrade Notes

- Bump to 0.42.1. Previous is 0.42.0. No migration. No new environment variable.
- MCP and OpenAPI clients that followed "then call attach" after `create_upload` should pass `signed_blob_id` to the image or file tool for that record. Identity uploads use `workspace_set_image`.

## [0.42.0] - 2026-12-07

### Changed

- A ready preview's storage URL is signed for the UTC day. The same image returns a byte-identical `Location` until the next UTC midnight, with no `Rails.cache` entry. `UrlBucket.current` is the shared window: `bucket_start = Time.now.utc.beginning_of_day`, presigner `time` is `bucket_start`, `expires_in` is `48.hours`, and `signed_id` `expires_at` is `bucket_start + 48.hours`. S3 and R2 send `response_cache_control` `private, max-age=86400`. Disk uses a signed token that expires at that same instant. The URL stays valid for at least 24 hours after it is issued.
- Redrawn Active Storage redirect links (`signed_redirect`, including `rails_blob_path` and `rails_representation_path`) use `signed_id(expires_at:)` at that same bucket end. They no longer default to `ActiveStorage.urls_expire_in`. A caller can still pass `expires_in:` or `expires_at:`.
- `attachments#file` sends a strong ETag from the blob checksum, `Last-Modified`, and `Cache-Control: private, max-age=86400` after authorization. The cache is `public` only when an anonymous viewer may view the attachment. A conditional request is a 304. The file is streamed when it is stale.

### Upgrade Notes

- Bump to 0.42.0. Previous is 0.41.0. No migration. No new environment variable.
- The `Rails.cache` memo of preview `Location`s is gone. Redis, `:null_store`, and any other cache store no longer affect that URL. Hosts do not need a cache for a stable preview redirect.
- Signed storage URLs, Disk tokens, and the redrawn blob and representation links expire at the start of the current UTC day plus 48 hours. `config.active_storage.urls_expire_in` is not the default for those links. Pass `expires_in:` or `expires_at:` on the route helper when a link needs a different lifetime. Direct upload URLs are unchanged.
- `PreviewCache.stable_url` signs the blob from `UrlBucket.current`. It no longer takes `variant:`, `cache_control:`, or a block.
- Services other than S3, R2, and Disk still get a 48-hour `expires_in`. Their URLs can change between requests when the service stamps the signature with the current time.
- Browsers may keep an authorized `attachments#file` response for 24 hours and revalidate with `If-None-Match`. Authorization still runs before a 304.

## [0.41.0] - 2026-12-04

### Changed

- The MCP tool for Identity `create_upload` is `workspace_create_upload`. Other Attachable types keep `<type>_create_upload`. Identity `attach` and `import_attachment` stay `identity_attach` and `identity_import_attachment`. The API action is still `create_upload`. Identity's API `public_name` is unchanged.

### Upgrade Notes

- Bump to 0.41.0. Previous is 0.40.13. No migration. No new environment variable.
- MCP clients that called `identity_create_upload` must call `workspace_create_upload`. `include_tools(*RecordingStudioAttachable::McpCopy.tool_names(api: :public))` picks up the new name. Dummy `Workspace` tools are unchanged.

## [0.40.13] - 2026-12-04

### Changed

- A ready preview loads the parent chain in one query and the stored variant in one query. The extra ancestor lookup added in 0.40.12 is gone. Authorization for that viewer still runs before a 304 or a redirect. `Cache-Control`, the ETag, and the stable `Location` are unchanged.

### Upgrade Notes

- Bump to 0.40.13. Previous is 0.40.12. No migration. No new environment variable.
- Publish state, embargo, and audience checks still run in those gems on each request. This gem does not cache authorization across requests.

## [0.40.12] - 2026-12-04

### Changed

- A ready preview redirect no longer asks storage whether the variant object exists. The variant record is enough. Authorization and anonymous visibility run once, the parent chain and the stored variant are preloaded, and a conditional request returns 304 after that authorization and before the storage URL is signed.

### Upgrade Notes

- Bump to 0.40.12. Previous is 0.40.11. No migration. No new environment variable.
- A preview no longer rebuilds a size when the variant record is present and the object is missing. `PreprocessVariantsJob` still rebuilds that size. No other host change.

## [0.40.11] - 2026-12-04

### Changed

- A ready preview redirects to the same storage URL for the rest of the UTC day. That URL is kept in `Rails.cache` (blob, variant, and the day), and the entry expires before the signature does. A shorter signature uses a shorter window.

### Upgrade Notes

- Bump to 0.40.11. Previous is 0.40.10. No migration. No new environment variable.
- Stable redirect locations need a Rails cache store. `:null_store` still mints a new storage URL on each request. No other host change.

## [0.40.10] - 2026-12-04

### Changed

- A preview of a stored size stays a redirect to that file. The redirect is cacheable for 24 hours (`max-age=86400`) with an ETag and Last-Modified, so a conditional request in that window is a 304. Authorization still runs first. The signed storage URL lasts at least that long, and the validator changes when that window ends so a 304 cannot reuse an expired URL.
- `Cache-Control` is `private` unless an anonymous viewer is allowed to view the attachment. That uses the same rules as every other read: the role check, `attachable_available_for?`, and trash visibility. A private image never gets `public`.
- A preview that has to build the size first sends the same cache headers once the file exists. A missing size or an empty result is `no-store`.
- Rails preview URLs from `authorized_attachment_preview_path`, `attachment_preview_url`, and `url_for_variant` add `?v=` with the original blob checksum. Replacing the file changes the query. Direct storage URLs are unchanged. Responses do not use `immutable`.

### Upgrade Notes

- Bump to 0.40.10. Previous is 0.40.9. No migration. No new environment variable.
- No host change is required. A ready preview is still a redirect, and it still does not download the stored file.
- Pages that build preview URLs with `url_for_variant`, `authorized_attachment_preview_path`, or `attachment_preview_url` get `?v=` and bust the browser cache when the file changes. Presskits does this in `DirectImages.variant_url_for`. A host that concatenates `attachment_preview_file_path` itself does not get `?v=`; those URLs can stay stale for up to 24 hours.
- `url_mode :direct` still serves the blob key from storage. This cache applies to the Rails preview response, including the rails fallback while a direct variant is not ready.
- The dummy app now requires `image_processing` 2.0.3 or newer (`GHSA-jm85-wxjw-3vv5`, `GHSA-v99p-m5vm-fqqc`) and lists `ruby-vips` itself with `require: false`. Active Storage loads it when a variant is built. This gem does not depend on `image_processing`. A host that bundles `image_processing` 1.x for Active Storage variants should move to 2.0.3 or newer.

## [0.40.9] - 2026-12-03

### Fixed

- Editing an attachment no longer downloads the original to decide whether variants are allowed. `variants_allowed?` reads stored width and height, and it remembers the answer on that attachment. When those dimensions are missing, variants stay allowed and `MeasureImageJob` analyzes the blob.
- `ImageSize` reads analyzed width and height before anything else. A PNG, GIF, or JPEG header is a ranged read of the first megabyte (`download_chunk`), not a download of the whole file.
- A preview of a named size that is already stored redirects to that file before any variant check. Authorization still runs first.

### Added

- `bin/rails recording_studio_attachable:backfill_image_dimensions` analyzes image blobs that have no width or height, then enqueues `PreprocessVariantsJob` for the attachment that holds the file.

### Upgrade Notes

- Bump to 0.40.9. Previous is 0.40.8. No migration. No new environment variable.
- Upload, `PreprocessVariantsJob`, and building a missing variant still apply the full pixel cap. Those paths may read the file.
- No host change is required. Run `bin/rails recording_studio_attachable:backfill_image_dimensions` when stored images are missing width or height. The task reads those files while it measures them.

## [0.40.8] - 2026-12-03

### Changed

- The TipTap image addon loads when an editor opens. The install generator pins `recording_studio_attachable/tiptap/attachment_image_addon` with `preload: false` and does not add an import to `application.js`.
- An editor addon hash passes `import: "recording_studio_attachable/tiptap/attachment_image_addon"` with `name: :attachment_image`.
- Development and dummy pins move to Flatpack `v0.2.22`. The gem requires `flat_pack >= 0.2.22`.

### Upgrade Notes

- Bump to 0.40.8. Previous is 0.40.7. No migration.
- Delete `import "recording_studio_attachable/tiptap/attachment_image_addon"` from `app/javascript/application.js` if that line is there.
- Require Flatpack `0.2.22` or newer. A host that copied Flatpack's TipTap pins should re-sync them to v0.2.22's `?deps=` pins.
- Pass `import:` on the `attachment_image` addon, and pin that module with `preload: false`. No blobs are touched.

## [0.40.7] - 2026-12-03

### Changed

- A preview of a named size that is already stored redirects to that file's storage URL. Authorization still runs first. A size that is not stored yet is still built and sent by the app.
- Replacing an image's file enqueues `PreprocessVariantsJob` once. Creating an attachment still enqueues it once.

### Upgrade Notes

- Bump to 0.40.7. Previous is 0.40.6. No migration.
- A ready preview is a redirect to storage, the same way a blob redirect is. Clients that expected the image bytes on that response should follow the redirect. A size that is not ready yet is unchanged.

## [0.40.6] - 2026-12-02

### Fixed

- A preview request builds a named image size the first time that size is asked for.
- A size is ready only when its record and its file are both stored. A record whose file is missing is removed and that size is built again.
- Two requests that build the same new size both receive the image, and one record remains.
- A failed build removes that record, writes a log line, and raises. The original file is not sent instead.
- The preview response uses the built file's content type.

### Upgrade Notes

- Bump to 0.40.6. Previous is 0.40.5. No migration.
- No host change. The next preview of a size repairs a record whose file is missing. Blob rows and stored files are not deleted or moved.

## [0.40.5] - 2026-12-01

### Removed

- English locale leaves that no screen reads: `layout.error`, `picker.select_images`, `picker.select_one_or_more`, `picker.selected`, `picker.untitled_image`, `picker.uploading`, `picker.uploading_of`, `providers.disconnect_failed`, `type_labels`, and the nested `attachment_lifecycle` copies.
- The image picker script payload drops those picker keys, and it no longer repeats `picker.unable_to_load_library`. That line stays on the picker error slot. Upload status still uses `picker.uploading_name`, `picker.uploading_of_name`, `picker.uploaded_name`, and `picker.added`.
- Remove and restore still read `recording_studio_attachable.attachment_lifecycle`, then `flashes.attachment_removed` and `flashes.attachment_restored`.

### Upgrade Notes

- Bump to 0.40.5. Previous is 0.40.4. No migration.
- Delete a host override for any key in the list above. The screen never asked for it. Attachment labels still come from `recording_studio_recordable`.

## [0.40.4] - 2026-12-01

### Fixed

- Bulk remove, upload, and import flashes use one/other keys: `flashes.removed_count`, `flashes.uploaded_count`, and `flashes.imported_count`. One file says "attachment". Any other count says "attachments".
- The empty library title is "Nothing uploaded yet".
- The upload queue file size uses `js.file_size` (`%{size} KB`) from `attachable_upload_js_i18n`.

### Upgrade Notes

- Bump to 0.40.4. Previous is 0.40.3. No migration.
- A host that overrode one of those three flash keys as a single string should switch to `one` and `other`. The controllers already pass `count:`.
- A host that copied `library.empty_title` should use the corrected spelling.
- Queue sizes follow `js.file_size`. English stays `%{size} KB`.

## [0.40.3] - 2026-12-01

### Changed

- The TipTap image addon reads `attachable_tiptap_js_i18n` from addon options. Toolbar and image controls follow `recording_studio.attachable.tiptap`.
- Replacement uploads read `attachable_revision_js_i18n`. The file button partial passes that payload.
- Image picker status lines that named a count or a file use whole templates: `picker.added.one`, `picker.added.other`, `picker.uploading_name`, `picker.uploading_of_name`, and `picker.uploaded_name`.

### Upgrade Notes

- Bump to 0.40.3. Previous is 0.40.2. No migration. English copy is unchanged.
- Pass `options: { i18n: attachable_tiptap_js_i18n }` on the `attachment_image` addon. Without it the editor chrome stays English.
- Image size tooltips use `tiptap.image_size` (`%{size} image size`) and `tiptap.sizes.*`. Added-image status uses `picker.added.one` and `picker.added.other`. A ready replacement uses `revision.name_is_ready` (`%{name} is ready.`).

## [0.40.2] - 2026-12-01

### Changed

- Collection editor empty states use `recording_studio.attachable.collection.empty_messages.*`. A custom `empty_message:` still shows as given.
- Stale-form and gone flashes use `collection.stale_form` and `collection.gone`.
- File-type labels in file facts use `file_facts.types.*`.
- The provider popup document title uses `layout.title`.
- The image picker reads status text from `attachable_picker_js_i18n`, including a blocked sign-in popup and a failed upload.
- The file-updated notice uses `flashes.file_updated`. The upload script payload no longer includes `js.importing`.

### Upgrade Notes

- Bump to 0.40.2. Previous is 0.40.1. No migration. English copy is unchanged.
- Hosts that mount the image picker pass `attachable_picker_js_i18n` on the controller element so those strings can be translated. See the README example.
- `AttachmentFileFacts#type_label` follows the locale. `AttachmentCollection#empty_message` stays the English default or the caller's message. The editor translates the default at render.

## [0.40.1] - 2026-11-30

### Changed

- Remote file browser rows are a plain list. File rows are Flatpack checkboxes named `file_ids[]`, each with its own id. Folder rows stay links to `open_url`. The bordered card around each row is gone.
- Development and dummy pins move to Flatpack `v0.2.10`. The gem requires `flat_pack >= 0.2.10`.

### Upgrade Notes

- Bump to 0.40.1. Previous is 0.40.0. No migration. Import still posts `file_ids[]`.
- Require Flatpack `0.2.10` or newer. File rows use that checkbox: the focus ring is outset and shows on focus-visible, and the content type sits under the filename.

## [0.40.0] - 2026-11-26

### Changed

- `create_upload` returns only a direct-upload ticket (`signed_blob_id`, `upload.url`, `upload.headers`, `expires_at`) from direct fields, `file`, or `data`. OpenAPI for that action is the ticket schema again, not a `oneOf`.
- `import_attachment` is the only API or MCP action that attaches a file from a public web link. It still returns `attachment_payload` (`id`, `kind`, `name`, `urls.file`).

### Removed

- `url` on API and MCP `create_upload`. The param is gone from the input contract and OpenAPI. A leftover `url` raises invalid input that tells the caller to use `import_attachment`.

### Upgrade Notes

- Bump to 0.40.0. Previous is 0.39.1. No migration. This is a breaking contract change.
- Clients that sent `url` to `create_upload` must call `import_attachment` instead.

## [0.39.1] - 2026-11-25

### Fixed

- MCP/API `file` field copy and `create_upload` tool/OpenAPI descriptions tell the client: if attaching the file fails for any reason, including a ChatGPT `UNREGISTERED_FILE_REFERENCE` error, ask the user for a public web link (URL) to the image or file and upload it using the `url` field instead. Rights-confirmation question text is unchanged.

### Upgrade Notes

- None required.

## [0.39.0] - 2026-11-25

### Added

- MCP/API uploads require `rights_confirmed: true` on `create_upload` (direct fields, `url`, `data`, and `file`), `import_attachment`, and the Ruby entry points `RecordingStudioAttachable.fetch_upload`, `inline_upload`, and `PreparedUpload`. Missing, false, or any other value is invalid input: `Upload refused: you must confirm you have the right to upload this image or file.` The shared `McpCopy.rights_confirmed_field` description tells the client to ask the user `Do you confirm you have the right to upload this image or file?` and to send true only if they say yes. Confirmation is stored on blob metadata (`rights_confirmed`, `rights_confirmed_at`, `rights_confirmed_by`) and copied onto the Attachment (`rights_confirmed_at`, `rights_confirmed_by`) when that blob is attached. Metadata revisions copy those columns. Browser Stimulus direct uploads are unchanged and leave the columns null.
- When a `file` object has a blank `download_url`, ChatGPT clients (`clientInfo` name containing `openai` or `chatgpt`) get this invalid-input message: `ChatGPT didn't send the attached file. This is a known ChatGPT problem with attached files. For now, add images or files by giving a web link (URL) instead.` Attachable's action context does not currently expose MCP `clientInfo`, so the same message is used whenever `file` arrives without `download_url`, unless a client name is present and is not ChatGPT. Other errors are unchanged. `download_url` is still never logged, stored, or returned.

### Upgrade Notes

- Bump to 0.39.0. Previous is 0.38.0. This is a breaking contract change.
- Run `rails generate recording_studio_attachable:migrations` and `rails db:migrate`. The new columns are `rights_confirmed_at` and `rights_confirmed_by` on `recording_studio_attachable_attachments`.
- MCP and API clients must send `rights_confirmed: true` on every upload and import. Browser uploads do not send this field.

## [0.38.0] - 2026-11-24

### Added

- `create_upload` accepts an optional `file` object for a file the user attached in ChatGPT: `download_url`, `file_id`, and optional `mime_type` and `file_name`. The server fetches `download_url` through `PreparedUpload.fetch` and `SafeRemoteFetch`, the same guards as `url`. `mime_type` is a hint. The bytes decide the stored type. `file_name` becomes the filename, or `upload` when it is blank. Send only one of a direct upload, `url`, `data`, or `file`. `url` and `data` still work.
- `RecordingStudioAttachable::McpCopy.upload_file_field` returns the JSON Schema object for `file`. `FILE_PARAMS` is `["file"]`. `FILE_PARAMS_KEY` is `openai/fileParams`. Attachable's `create_upload` input schema uses `upload_file_field`.

### Upgrade Notes

- Bump to 0.38.0. Previous is 0.37.1. No migration.
- For a file the user attached in ChatGPT, send `file`. For a public web image, send `url`. For clients that can send bytes, send `data` plus `filename`. A non-base64 `data` value, including a sandbox path, is invalid input and names those choices.
- Hosts with a non-empty `import_allowed_hosts` must add `files.oaiusercontent.com`. An empty list still allows any public HTTPS host. `:none` still turns fetches off.
- `download_url` is a short-lived bearer URL. It is filtered from logs. It is not stored on the blob and it is not returned in errors. A failed file fetch says `The attached file could not be downloaded` and the reason, without the URL.
- Recording Studio MCP 0.48 does not store per-tool `_meta`. `<type>_create_upload` will emit `openai/fileParams` once that gem supports per-tool `_meta`. This release does not change the MCP gem.

## [0.37.1] - 2026-11-24

### Fixed

- `create_upload` rejects a `url` that is not an absolute https address with a host before any download. A local path, a file URL, an http URL, or an address with no host returns a clear invalid-input error that tells the caller to send base64 `data` and `filename` instead.
- An inline upload that is too large states the file size and the limit that applies. That limit is the lower of the inline cap and the record's file size cap.
- A `create_upload` call with no source says to send direct-upload fields, or `url`, or `data` and `filename`.

### Added

- `RecordingStudioAttachable::McpCopy.upload_source_fields` returns JSON Schema properties for `url`, `data`, and `filename`. The `data` text includes the current inline size limit. Attachable's own `create_upload` schema uses the same words.

### Upgrade Notes

- Bump to 0.37.1. Previous is 0.37.0. No migration.
- Host tools that describe an upload can call `RecordingStudioAttachable::McpCopy.upload_source_fields` and merge those properties into their schema. Copying the old field sentences by hand will drift from the inline limit and from the local-file guidance.
- Callers that matched the old inline error `Inline upload exceeds inline_upload_max_bytes` should match the new sentence. It names the file size and the limit.

## [0.37.0] - 2026-11-24

### Added

- `RecordingStudioAttachable.fetch_upload(recording:, actor:, url:, filename: nil)` downloads an HTTPS URL through `SafeRemoteFetch` and returns the same direct-upload ticket as `create_upload`, including `signed_blob_id`. The bytes are already stored. Pass that id to `attach`, `RecordAttachmentUpload`, or `ReplaceAttachmentFile`.
- `RecordingStudioAttachable.inline_upload(recording:, actor:, data:, filename:)` does the same for raw base64 or a base64 data URI. `config.inline_upload_max_bytes` defaults to 2 MB decoded and never exceeds the record's `max_file_size`.
- `create_upload` accepts optional `url` or `data` plus `filename` on the API and on `<type>_create_upload`. Clients that cannot PUT to `upload.url` use one of those. Send `url` or `data`, not both. A direct upload still sends `filename`, `byte_size`, `checksum`, and `content_type`.

### Upgrade Notes

- Bump to 0.37.0. Previous is 0.36.0. No migration.
- Set `config.inline_upload_max_bytes` to lower the inline base64 cap. The default is 2 MB.
- Call `fetch_upload` or `inline_upload` from a host tool that needs a `signed_blob_id` without a client PUT. Existing `signed_blob_id` attach and replace flows stay the same.
- `<type>_create_upload` now tells clients without a PUT to send `url` or `data`. `import_attachment` still downloads and attaches in one call. Its description no longer says "such as a cover".

## [0.36.0] - 2026-11-24

### Changed

- An empty `config.import_allowed_hosts` allows any public HTTPS host. A non-empty list still allows only those hosts. `config.import_allowed_hosts = :none` turns imports off. Blocked names now include hosts ending in `.internal`, `.local`, and `.localhost`, plus the documentation, discard, Teredo, and reserved ranges already refused as private addresses.
- URL and provider imports store the type detected from the bytes and the filename when the declared type is generic (`application/octet-stream`, `binary/octet-stream`, or blank) or disagrees with the bytes. The allow list then runs. `image/*` still excludes `image/svg+xml` unless that type is named.
- MCP registration creates `<type>_create_upload`, `<type>_attach`, and `<type>_import_attachment` only when an API registration supports that action. Tool text names only those tools. `config.mcp_next_step(type, text)` appends one host-supplied next step.
- Attachment payloads add `urls.file_url` in rails mode when a public host is known. `config.public_url_host` supplies it, then the app's `default_url_options`. `urls.file` is unchanged. Direct mode does not add the key.
- File, download, and preview reads return 404 when the attachment, or an ancestor below the root, is trashed, unless the actor has admin on the parent. Those reads use the same authorization as every other attachment read: the role check, then `attachable_available_for?`.

### Upgrade Notes

- Bump to 0.36.0. Previous is 0.35.1. No migration.
- Empty `import_allowed_hosts` no longer refuses every host. Set `import_allowed_hosts = :none` to turn imports off, or set an explicit host list to keep an allowlist.
- `include_tools` should keep passing `McpCopy.tool_names(api:)`. Tools for unsupported capability actions are no longer registered, and their names no longer appear in tool text. Call `config.mcp_next_step(type, text)` when a kit needs a next step such as `then call image_section_add`.
- Read `urls.file_url` when a client needs an absolute file URL. `urls.file` stays a path in rails mode.
- Set `config.public_url_host` when the app's `default_url_options` has no host.

## [0.35.1] - 2026-11-24

### Fixed

- `McpCopy.tool_names` registers any Attachable type that showed up after `register!`. A host `include_tools(*McpCopy.tool_names(api: :public))` no longer fails boot with `includes unknown tool` for that type.

### Upgrade Notes

- Bump to 0.35.1. Previous is 0.35.0. No migration. No change to `include_tools`.
- Dev pins move to `recording_studio_mcp` tag `v0.48.0` (`>= 0.45.1, < 0.49`). That tag needs `recording_studio_api` `v1.22.0`. 0.45.1 still works. MCP stays out of the gemspec.

## [0.35.0] - 2026-11-24

### Changed

- MCP upload tools are registered once per Attachable recordable type. `create_upload` becomes `<type>_create_upload`, `attach` becomes `<type>_attach`, and `import_attachment` becomes `<type>_import_attachment`. The token is the same one Recording Studio MCP already uses for that type's other tools. `Workspace` is `workspace_create_upload`. Each tool takes `id` and does not take `type`. A tool refuses a record of another type. A type without Attachable gets none of these tools. REST action names and routes are unchanged.

### Upgrade Notes

- Bump to 0.35.0. Previous is 0.34.6. No migration.
- Replace MCP calls. `create_upload` becomes `<type>_create_upload`. `attach` becomes `<type>_attach`. `import_attachment` becomes `<type>_import_attachment`. Drop the `type` argument and keep `id`.
- Pass the API to `McpCopy.tool_names`. `include_tools(*RecordingStudioAttachable::McpCopy.tool_names(api: :public))` lists tools for types that API registers and actions that registration supports. `tool_names` without `api:` still lists every Attachable type. Update any `include_tools` list, guide, or skill that still names `create_upload`, `attach`, or `import_attachment` as MCP tools.
- `recording_studio_mcp` stays `>= 0.45.1, < 0.46`. This gem reads the type token through `RecordingStudioMcp.tool_name`. No MCP release is required.

## [0.34.6] - 2026-11-24

### Changed

- `attach` and `import_attachment` descriptions now say that on a parent holding one attachment (such as a cover), the host's rules decide whether a new file replaces the existing one or is refused. They no longer say the call only sets a cover when none is set yet.

### Upgrade Notes

- Bump to 0.34.6. Previous is 0.34.5. No migration.

## [0.34.5] - 2026-11-23

### Fixed

- `create_upload`, `attach`, and `import_attachment` share one `type` field description: "Public type of the parent record. Call describe if you do not know it."

### Upgrade Notes

- Bump to `0.34.5`. Previous is `0.34.4`. This gem adds no migration of its own.

## [0.34.4] - 2026-11-23

### Fixed

- `attach` and `import_attachment` descriptions now match the write: a child attachment on the parent, a gallery image on an image section, a listed file on a file section, and a cover only when that parent has none yet. They no longer say the file stays off any list on the record.

### Upgrade Notes

- Bump to `0.34.4`. Previous is `0.34.3`. This gem adds no migration of its own.

## [0.34.3] - 2026-11-23

### Changed

- Dummy `net-ssh` is `7.3.10`.

### Fixed

- A fake, expired, or tampered `signed_blob_id` on attach returns `signed_blob_id is invalid or expired. Call create_upload first and use the signed_blob_id it returns.` instead of a digest or verifier error. The browser attach flow shows that same message.
- Uploaded bytes that fail the Active Storage checksum return `The uploaded bytes do not match the checksum. Call create_upload and PUT the exact file again.`
- `create_upload`, `attach`, and `import_attachment` descriptions use plain words. They no longer name `config.*` settings. Import copy says the host app must allow remote hosts, and the empty default still refuses every host.
- Import refusal copy says the host app must configure which remote hosts imports may download from. Built-in blocked hosts (localhost and cloud metadata endpoints) have their own refusal message.

### Upgrade Notes

- Bump to `0.34.3`. Previous is `0.34.2`. This gem adds no migration of its own.

## [0.34.2] - 2026-11-21

### Added

- Named MCP tools `create_upload`, `attach`, and `import_attachment` via `RecordingStudioAttachable::McpCopy`. Recording Studio MCP 0.44 no longer lists capability actions as sidebar tools unless they are registered. The engine calls `McpCopy.register!` on `to_prepare` when MCP is loaded. Named tools omit `type` on `RecordingStudioMcp.register_tool`. Recording Studio MCP 0.45.1 looks up typeless registered actions and keeps `inputSchema`. Callers still send `type` and `id`. Auth is still Accessible `required_role`.

### Upgrade Notes

- Bump to `0.34.2`. This gem adds no migration of its own.
- Hosts that mount MCP and use the named upload tools need `recording_studio_mcp` `>= 0.45.1, < 0.46` (CI tested with GitHub tag `v0.45.1`). MCP 0.45.1 needs `recording_studio_api` `>= 1.21.3`. This gem cannot list MCP in the gemspec: MCP depends on Oauth, Oauth depends on Site Settings, and Site Settings depends on Attachable.
- Hosts that mount MCP splat `*RecordingStudioAttachable::McpCopy.tool_names` into `register_server` `include_tools` on the same named APIs they passed to `RecordingStudioAttachable::Api.register!` (default `:public`; `:operations` only when the host passed it). Do not call `McpCopy.register!` from the host; the engine already does. Do not include `capability_action` for these three writes. Metric tools stay on Metrics (`attachments-*`).

## [0.34.1] - 2026-11-21

### Changed

- Dummy Brakeman is `8.1.1`. `.ruby-version` at the gem root and in `test/dummy` is `3.3.14` so Brakeman 8.1.1 does not flag CVE-2026-132825 against Ruby 3.3.6. CI still uses ruby `'3.3'`.

### Upgrade notes

- Bump to `0.34.1`. Previous is `0.34.0`. This gem adds no migration of its own.
- Run dummy `bin/brakeman` on Brakeman `8.1.1`. Point `.ruby-version` at `3.3.14`. Do not change the CI ruby line.

## [0.34.0] - 2026-11-19

### Changed

- Development and dummy pins move to Recording Studio `v7.8.0`, Flatpack `v0.2.0`, Accessible `v0.58.0`, API `v1.21.2`, Icons `v0.5.0`, Logs `v0.9.0`, Moveable `v6.1.0`, Trashable `v1.3.0`, and Metrics `v0.10.0`.
- Dummy pins move to Cache `v0.8.0`, Orderable `v0.12.0`, and Admin `v2.20.0`. Google Drive stays `v0.7.0`. Dropbox stays `v0.6.3`. Oauth stays `v0.25.1`. Site Settings stays `v0.6.0`.

### Upgrade Notes

- Bump to `0.34.0`. This gem adds no migration of its own.
- Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not.
- flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.

## [0.33.2] - 2026-11-19

### Changed

- Development and dummy pins move to Recording Studio `v7.7.2`, Flatpack `v0.1.380`, Accessible `v0.55.0`, API `v1.19.0`, Icons `v0.4.2`, Logs `v0.8.2`, Moveable `v6.0.3`, Trashable `v1.2.3`, and Metrics `v0.9.2`.
- Dummy pins move to Cache `v0.7.1`, Orderable `v0.11.1`, Admin `v2.19.1`, Dropbox `v0.6.3`, and Oauth `v0.25.1`. Google Drive stays `v0.7.0`. Site Settings stays `v0.6.0`.
- `view_component` is `~> 4.19` (lock resolves 4.24.0). `puma` is `~> 8.1` (lock resolves 8.1.2). `connection_pool` moves to 3.0.3, `websocket-driver` to 0.9.0, and `websocket-extensions` to 0.2.0 with those locks.

### Upgrade Notes

- Bump to `0.33.2`. This gem adds no migration of its own.
- Hosts MUST run the Recording Studio 7.4, 7.5, and 7.7 migrations.
- API 1.17+ needs `config/recording_studio_api.yml` and `owner_type` / `owner_id` on `recording_studio_api_api_clients`.

## [0.33.1] - 2026-11-18

### Fixed

- Static `content_type`, `byte_size`, and `attachments` field text no longer names `application/pdf`, 25 MB, or 20 files. Each field says the value must match this record type's allowed content types and size and count limits, as shown in the action description. Upload checks are unchanged. The per-record OpenAPI request body from 0.33.0 is unchanged.

### Upgrade Notes

- none

## [0.33.0] - 2026-11-18

### Added

- `RecordingStudioAttachable.attachment_payload(recording, actor:, url_mode: nil, rails_url: nil)` returns the `attach` and `import_attachment` hash (`id`, `kind`, `name`, `urls.file`). `urls.file` is nil when `actor` cannot view the attachment.
- `RecordingStudioAttachable.direct_urls_available?` is true when `config.direct_url_host` is set.

### Changed

- OpenAPI `content_type`, `byte_size`, and the limits paragraph for `create_upload`, `attach`, and `import_attachment` use that recordable type's Attachable options. A type with none of those options keeps the global default text. Upload enforcement is unchanged.
- `attach` and `import_attachment` build their JSON with `attachment_payload`.
- When `url_mode` is `:direct` and `direct_url_host` is blank, those API actions return 422 `configuration_error`. `original_url` and `DirectUrl.build` still raise `RecordingStudioAttachable::ConfigurationError`.

### Upgrade Notes

- Bump to `0.33.0`. There is no migration.
- Build client payloads with `RecordingStudioAttachable.attachment_payload(recording, actor: viewer)`. Pass the attachment recording and the viewer.
- Before `original_url(mode: :direct)`, call `RecordingStudioAttachable.direct_urls_available?`. Rescue `RecordingStudioAttachable::Error` around a direct URL call. `ArgumentError` does not catch a missing `direct_url_host`.
- OpenAPI for a type with its own allow list, size, batch cap, or kinds now states those rules. `override_openapi` still replaces title, summary, and description for one type.

## [0.32.1] - 2026-11-17

### Fixed

- Public MCP docs print an action's OpenAPI summary and then its description. `create_upload`, `attach`, and `import_attachment` used the same paragraph for both, so the note appeared twice. The summary is now one line. The description is the note, once.
- `attach` and `import_attachment` describe every input, including where the value comes from. `signed_blob_id` comes from `create_upload`. `attachments` is a list of those objects. `url` is a public HTTPS URL on `config.import_allowed_hosts`.
- Each action states the fields it returns. `create_upload` returns `signed_blob_id`, `upload.url`, `upload.headers`, and `expires_at`. `import_attachment` and a single `attach` return `id`, `kind`, `name`, and `urls.file`. A batch `attach` returns `attachments`, a list of those objects.
- The generic note no longer names another product's tools. On a record that lists files or images, `attach` and `import_attachment` still only link an attachment. They do not add a listed item. A host that needs different wording for one recordable type uses `override_openapi`.

### Upgrade Notes

- none

## [0.32.0] - 2026-11-17

### Added

- An owner recordable can define `attachable_available_for?(actor:, action:, recording:)`. After the role check passes, Attachable calls that public method. The action is allowed only when the result is exactly `true`. Recordables that do not define it are unchanged.

### Changed

- When that method refuses a read (show, file, download, preview, the attachment listing, or the picker), the response is 404. Role refusals and write actions keep their current responses.

### Upgrade Notes

- Bump to `0.32.0`. There is no migration.
- Define `attachable_available_for?` on an owner recordable when that owner's state should block its attachments. Return exactly `true` to allow the action.
- `url_mode :direct` URLs are built from the blob key and served by storage, so this check does not run. Use `:rails` when the check has to gate the bytes.

## [0.31.0] - 2026-11-16

### Changed

- Requires `recording_studio_api >= 1.1.0, < 2.0`. Development and dummy pins use tag `v1.1.0`.
- Development and dummy pins use Recording Studio `v7.1.0`. API 1.x requires `recording_studio >= 7.1.0`. This gem's floor stays `>= 7.0, < 8.0`.
- Dummy pins that cannot resolve on API 1.1 move to Oauth `v0.24.0` and Site Settings `v0.6.0`. Google Drive stays `v0.6.1`. Dropbox stays `v0.5.1`.

### Upgrade Notes

- Bump to `0.31.0`. There is no migration.
- Host apps need `recording_studio_api >= 1.1.0, < 2.0`. That release needs Recording Studio `>= 7.1.0, < 8.0`, Accessible `>= 0.44.0, < 1.0`, Logs `>= 0.8.0, < 1.0`, Moveable `>= 5.0, < 6.0`, and Trashable `>= 0.17.0, < 2.0`.
- API 1.0 removed `RecordingStudioApi::Hooks` and `RecordingStudioApi::Services::BaseService`. This gem does not call them. A host that still does should move lifecycle hooks to `RecordingStudio.configuration.hooks` and services to `RecordingStudio::Services::BaseService`.

## [0.30.0] - 2026-11-16

### Added

- `config.warn_on_active_storage_routes` (default true). Boot logs a warning when Rails draws the anonymous `direct_uploads` route. Set the flag to false to silence the log. The flag does not change routes.
- Install generator `--restrict-active-storage-routes`. It sets `config.active_storage.draw_routes = false` and `ActiveStorage.draw_routes = false` in the application class, and calls `RecordingStudioAttachable::ActiveStorageRoutes.draw`. That draws the signed blob redirect, the representation redirect, and Disk show and update when the current service is Disk. Direct uploads and the proxy routes stay undrawn. The flag is off unless you pass it.

### Upgrade Notes

- Bump to `0.30.0`. There is no migration. Existing hosts keep Rails' Active Storage routes. Existing blobs stay where they are.
- The boot warning is new. Silence it with `config.warn_on_active_storage_routes = false`, or opt in with `--restrict-active-storage-routes` and the README section "Restrict the Active Storage routes".
- A host that already sets `draw_routes = false` should not call `ActiveStorageRoutes.draw` again.
- A Disk host that opts in needs Disk show and update. An S3 host does not.
- Set `config.active_storage.urls_expire_in`. A variation key is reusable across blobs. Keep the signature on the redrawn routes.
- `PurgeUnattachedBlobsJob` still deletes only blobs this gem tagged. Schedule a separate purge for old unattached blobs that lack that tag. This gem does not delete them.

## [0.29.0] - 2026-11-15

### Added

- `max_image_pixels` (default 40,000,000) and `max_image_longest_side` (default 12,000). An image over either cap is refused when it is attached or imported. Nothing is saved, and the unattached blob is discarded. The uploader, the file button, and the image picker read the image's own dimensions first and show the limit before a direct upload starts.
- An image that is already stored and is over the cap stays stored. Variant work skips it. A preview returns 404 and does not send the original file. Direct delivery does not queue that work again.
- An unknown preview name returns 404.
- On libvips 8.13 or newer, untrusted image loaders are blocked.

### Upgrade Notes

- Bump to `0.29.0`. There is no migration.
- Set `max_image_pixels` and `max_image_longest_side` in the initializer when the defaults are wrong. Leave `image_processing_max_width` and `image_processing_max_height` as the browser resize. They are a different setting.
- Reload the JavaScript. The caps and the warning are rendered onto the upload page.
- An image already stored that is over the new cap remains. It will not gain new variants, and its preview will not fall back to the original file. The original can still be downloaded.

## [0.28.0] - 2026-11-15

### Changed

- Requires Recording Studio `>= 7.0, < 8.0`. Development and dummy pins use tag `v7.0.0`.
- Requires `recording_studio_api >= 0.24.0, < 1.0` and `recording_studio_metrics >= 0.9.0, < 1.0`.
- Dummy pins that cannot resolve on core 7 move to Accessible `v0.44.0`, Trashable `v0.17.0`, Moveable `v5.0.0`, Logs `v0.8.0`, Admin `v2.16.0`, API `v0.24.0`, Metrics `v0.9.0`, Oauth `v0.21.9`, Google Drive `v0.6.1`, and Dropbox `v0.5.1`. Flatpack stays `v0.1.376`.
- The dummy app creates roots with `RecordingStudio.create_root_recording!(recordable, actor:)`. Lookups stay on `root_recording_for`. Writes stay behind `config.authorize_write`.
- The dummy app adds `recording_studio_events.root_recording_id`.
- Site-wide attachment metrics use `RecordingStudioAccessible.admin_root`. Set `RecordingStudioAccessible.configuration.admin_root_resolver`. `RecordingStudioAdmin.configuration.site_admin_recording_resolver` is not read.

### Upgrade Notes

- Bump to `0.28.0`.
- Host apps need Recording Studio 7 (`>= 7.0, < 8.0`), API `>= 0.24.0, < 1.0`, and Metrics `>= 0.9.0, < 1.0`.
- Run the Recording Studio 7 migration that adds `recording_studio_events.root_recording_id`.
- Create a root with `RecordingStudio.create_root_recording!(recordable, actor:)`. `root_recording_for` only finds an existing root.
- Keep `config.authorize_write`. Do not set `allow_unauthorized_writes`.
- Point `RecordingStudioAccessible.configuration.admin_root_resolver` at the kept admin root. Attachment metrics no longer read `site_admin_recording_resolver`.

## [0.27.0] - 2026-11-14

### Changed

- The upload dropzone is `FlatPack::FileInput`. `max_files` is the per-selection cap. Provider buttons render in the `actions` slot and stay generic. Choosing or dropping files emits `flat-pack:file-input:change`. Attachable still direct-uploads those files and still shows progress, retry, and image preprocessing.
- The attachment file button is `FlatPack::FileInput` with `variant: :button` and `max_files: 1`. The same locals, form, Turbo frame target, and auto-submit remain.
- The dropzone passes `show_file_list: false`. Only Attachable's queue lists files. `flat-pack:file-input:change` still carries `{ files }`.
- A failed picker load shows the `error` slot (`Unable to load images`). The next search or scroll tries again.
- Requires `flat_pack >= 0.1.376`. Development and dummy pins use tag `v0.1.376`.

### Upgrade Notes

- Bump to `0.27.0`. No migration.
- Host apps need Flatpack `>= 0.1.376`. Reload JavaScript. Do not rebuild Tailwind.
- `attachable:uploaded` is unchanged (`event.detail.attachments`, `event.detail.redirectPath`). `render_attachment_file_button` and the `attachment_file_buttons/button` partial take the same locals. The direct upload URL comes from `attachable_routes`, so a host does not define `recording_direct_uploads_path`.
- Size checks stay in Attachable so image preprocessing can shrink a file before the size limit applies. Flatpack does not upload and does not rewrite `input.files`.

## [0.26.0] - 2026-11-14

### Changed

- The attachment image picker renders `FlatPack::Picker` inside the existing modal (`modal: false`, `variant: :flush`). Search, the image grid, empty state, selection, and page append come from Flatpack. Upload, progress, preprocessing, storage errors, and provider buttons stay in Attachable. Provider buttons stay generic: they come from registered upload providers and render in the picker toolbar.
- `GET` `recordings/:id/attachments/picker` returns Flatpack's remote shape: `{ items, pagination: { current_page, total_pages, next_page } }`. `next_page` is the next page number, or `null` when there is no next page. Each item is an image. `payload` is the attachment object hosts already receive on `recording-studio-attachable--attachment-image-picker:selected`.
- Requires `flat_pack >= 0.1.371`. Development and dummy pins use tag `v0.1.371`.

### Upgrade Notes

- Bump to `0.26.0`. No migration.
- Host apps need Flatpack `>= 0.1.371`. Reload JavaScript and kit CSS. Do not rebuild Tailwind.
- Pass `picker_url:` when rendering `recording_studio_attachable/attachment_image_pickers/modal`. That URL is the picker's remote search endpoint.
- The selected event is unchanged: `event.detail.attachment` is the item `payload` (`id`, `name`, `description`, `content_type`, `byte_size`, `attachment_kind`, `thumbnail_url`, `insert_url`, `variant_urls`, `alt`, `show_path`). `recording-studio-inline-picker` still opens the modal.

## [0.25.0] - 2026-11-14

### Added

- `config.around_attach` wraps the attachment write after the bytes are stored. Call it as `call(parent_recording:, actor:, blobs:)` and yield to attach. Raise to reject. Unset, the write runs as before. A batch calls the hook once with every blob. On a raise, Attachable purges those blobs. Purging a blob that is already gone is safe.

### Changed

- Development and dummy pins use the current Recording Studio release tags: Recording Studio `v6.7.1`, Flatpack `v0.1.356`, Metrics `v0.8.0`, Cache `v0.6.3`, Logs `v0.7.4`, Trashable `v0.14.0`, Accessible `v0.31.0`, Orderable `v0.6.0`, Admin `v2.13.0`, API `v0.23.0`, Site Settings `v0.5.6`, Oauth `v0.21.7`, Dropbox `v0.5.0`, Google Drive `v0.6.0`, Moveable `v4.1.1`, and Icons `v0.2.1`.
- Remove `test/support/widen_recording_studio_requirement.rb`. These release tags resolve without widening `recording_studio`.
- The dummy app sets `config.authorize_write` so Recording Studio 6.5 writes are allowed when an actor is present. Dummy migrations add Trashable `purge_at`, API request-log arrival columns, and Logs `period_start`. The first admin on a new root uses `bootstrap_owner_access!`.

### Upgrade Notes

- Bump to `0.25.0`. No migration.
- Set `config.around_attach` when a host must lock or check a quota around the attachment write only. Yield to attach. Raise to reject and purge the blobs. Leave it unset to keep the current write.

## [0.24.0] - 2026-11-14

### Fixed

- Destroying a `RecordingStudio::Recording` that has `RecordingStudioAttachable::Attachment` children now succeeds, including trashed children and `RecordingStudioApi` `destroy_resource!`. A `before_destroy` callback registered once through `extend_model(:recording)` hard-destroys those children before core's `dependent: :restrict_with_error` check.

### Changed

- Requires `recording_studio >= 6.7.1` (reload-safe `extend_model`). Development and dummy pins use tag `v6.7.1`.
- `Recording#destroy!` does not destroy the recordable, and Attachment snapshots raise on `destroy!` because they are immutable. After the attachment children are gone, each snapshot that no remaining recording references has its file released and its row deleted. The blob is purged when nothing else still points at it. A snapshot another recording still uses is kept, file included. The destroy emits `destroy_children.recording_studio_attachable` and does not write an attachment event.

### Upgrade Notes

- Bump to `0.24.0`. No migration.
- Host apps need Recording Studio `>= 6.7.1`.
- Destroying a parent recording now removes its attachment children and unreferenced attachment files.

## [0.23.0] - 2026-11-13

### Added

- `RecordingStudioAttachable::Api.override_openapi(type:, action:, title:, summary:, description:)` overrides OpenAPI title, summary, and description for one recordable type on `create_upload`, `attach`, and `import_attachment`. Other types keep the generic Attachable copy. `CREATE_UPLOAD_COPY` and the shared Upload, Attach, and Import strings are unchanged. Each Attachable capability action passes `openapi_for:` so Recording Studio API OpenAPI paths and the MCP catalog use that merged copy.
- `import_attachment` OpenAPI 200 documents `Payload.one`: `id`, `kind`, `name`, `urls.file`.
- `create_upload` OpenAPI 200 documents the DirectUpload ticket: `signed_blob_id`, `upload.url`, `upload.headers`, `expires_at`. The create_upload input contract now has field descriptions.
- `config.before_save` runs after the blob is accepted in `RecordAttachmentUpload`, so import and batch attach go through the same check. Raise `ArgumentError` to refuse. Unset, nothing changes.

### Upgrade Notes

- Bump to `0.23.0`. No migration.
- Call `RecordingStudioAttachable::Api.override_openapi` when a type needs its own title, summary, or description. Leave it unset to keep the generic copy. Requires `recording_studio_api ~> 0.23` (`>= 0.23.0`). The dummy app pins API `v0.23.0`, Oauth `v0.21.7`, Google Drive `v0.6.0`, and Dropbox `v0.5.0`.
- Set `config.before_save` only when a type must refuse a write that Attachable would otherwise accept. The callable receives `parent_recording:`, `actor:`, and `blob:`.

## [0.22.4] - 2026-11-13

### Changed

- OpenAPI summary and description for Upload, Attach, and Import now start with what an attachment is, then the step. Import also points press kit Files or Images to Add File or Add Image. Titles stay Upload, Attach, and Import.

### Upgrade Notes

- Bump to `0.22.4`. Docs-only. No behavior change.

## [0.22.3] - 2026-11-12

### Changed

- OpenAPI summary and description for Upload, Attach, and Import now tell an AI agent which step each action is, when to use it, and that the parent record must already exist. MCP describe shows the summary. Titles stay Upload, Attach, and Import.
- Upload names step 2 as Attach, or Add File or Add Image for a press kit Files or Images section. Attach names step 1 as Upload, then PUT, then send the signed_blob_id. Import copy is unchanged.

### Upgrade Notes

- Bump to `0.22.3`. Docs-only. No behavior change.

## [0.22.2] - 2026-11-12

### Changed

- OpenAPI copy for `create_upload`, `attach`, and `import_attachment` now uses a type-neutral title (`Upload`, `Attach`, `Import`), a distinct summary, and a description for each step. Upload prepares a direct-upload ticket and adds nothing yet. Attach links already-uploaded blobs and names RecordingStudio Attachable. Import fetches a file from a URL.

### Upgrade Notes

- Bump to `0.22.2`. Docs-only. No behavior change.

## [0.22.1] - 2026-11-05

### Changed

- Stop tracking SimpleCov output under `test/coverage/` and `test/dummy/coverage/`. Ignore any `coverage/` directory.
- Remove leftover gem-template docs in `docs/gem_template/` and the `bin/rename_gem` script.
- Remove the stray `test/dummy/.github/workflows/ci.yml` workflow.
- Remove unused dummy `hello_controller.js`.
- README Metrics range now matches the gemspec: `recording_studio_metrics >= 0.3.0, < 1.0`.
- Document `authorize_provider_upload!` and `DirectUpload.prepare!`. Unit tests cover `DirectUpload.prepare!`. Dummy My Cloud bootstrap requests cover `authorize_provider_upload!` allow and reject. Behavior is unchanged.
- Development pins Recording Studio `v6.3.0`, Flatpack `v0.1.341`, and Metrics `v0.7.2`. The dummy app pins Trashable `v0.12.2`, Admin `v2.5.1`, Cache `v0.6.2`, Site Settings `v0.5.4`, and Accessible `v0.18.1`. Dummy Metrics, Logs, and API stay on the previous tags because newer ones do not resolve together.
- Dummy lockfile uses Addressable 2.9.2 and Rack 3.2.8.

### Upgrade Notes

- Bump to `0.22.1`. No migration. No behavior change.

## [0.22.0] - 2026-10-27

### Changed

- Requires `recording_studio >= 6.1.0` (git tag `v6.1.0`) and `flat_pack >= 0.1.315` (development pin commit `1fcbafe94f8eb118f0a22182f63f5110fcc97a56`, `FlatPack::VERSION` `0.1.319`). `view_component` resolves to `4.19.0` (`>= 4.14, < 5` from Flatpack).
- Mounted screens use the Recording Studio 6.1 layout. `RecordingStudioAttachable.configuration.layout` defaults to `nil`. `nil` follows `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`.
- Engine and dummy views set `content_for :title` / `:subtitle`, `flat_pack_page_nav`, and `register_page_nav`. Page headings render once, from the layout. Download and trash on the attachment page sit in the top nav. The library upload action does too.
- The gem no longer ships `layouts/recording_studio_attachable/blank`.
- Library grid cards, the attachment preview, and the empty library use `FlatPack::Card` media and `FlatPack::EmptyState`. The description field uses `FlatPack::TextArea`.
- Dummy Tailwind `@source` for engine views is five `../` segments, from `test/dummy/app/assets/tailwind/application.css` to the repo root.

### Upgrade Notes

- Bump to `0.22.0`. Pin `recording_studio` to tag `v6.1.0` and `flat_pack` to ref `1fcbafe94f8eb118f0a22182f63f5110fcc97a56` (or tag `v0.1.315` or newer). Lock `view_component` at `4.19.0`.
- Remove `config.layout = :blank` and `config.layout = :blank_upload`. Leave `config.layout` unset, or set a layout name, `false`, or a callable invoked as `call(controller:)`. A symbol raises `ArgumentError`.
- Remove `include RecordingStudio::UsesDefaultLayout`, `layout "recording_studio/default_layout"`, and `recording_studio_page_nav`. This gem calls `recording_studio_layout { RecordingStudioAttachable.configuration.layout }` on its base controller.
- Move the visible page heading to `content_for :title` (and `content_for :subtitle` when the page has one) if you override these views. Put back and close on `flat_pack_page_nav`. Put page actions on `register_page_nav`, or `recording_studio_page_nav_right` when the control is a form.
- If a sibling gemspec still requires `recording_studio` below 6, load `test/support/widen_recording_studio_requirement.rb` before Bundler evaluates gemspecs. The dummy app does this. Trashable `v0.12.0` already allows Recording Studio 6.1.0.
- No migration. Upload checks, Accessible authorization, signed blobs, import host allowlists, and Trashable removal are unchanged.

## [0.21.1] - 2026-10-23

### Changed

- The dummy app now wires the Google Drive v0.4.0 and Dropbox v0.3.0 upload add-ons with Oauth v0.15.1.
- The dummy User is a mutable Devise actor rather than a recordable, which fixes sign-out.
- The dummy bumps bcrypt, devise, msgpack, and brakeman.

No gem code changed.

## [0.21.0] - 2026-10-23

### Added

- `ActiveSupport.run_load_hooks(:recording_studio_attachable, RecordingStudioAttachable)`.
- Keyed `register_adapter_routes(key, &block)`. A second registration for the same key raises.
- Provider contract on `register_upload_provider`: `connect`, `reconnect_error`, `launcher_module`, `allowed_payload_keys`, plus the existing `strategy` / `launcher` / `bootstrap_url` / `import_url` / `remote_importer`. `connect` and `remote_importer` are called with keyword arguments only.
- Generic `RecordingStudioAttachable::Services::ImportRemoteFiles` and `RecordingStudioAttachable::ReconnectRequired`.
- `RecordingStudioAttachable::ProviderController` for provider gems.
- Generic connect JSON `{ provider_key, launcher, import_url, needs_auth, reconnect, connect: { url, method, fields, fallback_url } }`.
- Partials `providers/_connect_form` and `providers/_remote_file_browser`, and `recording_studio.attachable.providers.*` copy with `%{provider}`. The remote file browser lists `kind: :file|:folder` entries, folder `open_url` rows, and `current_path` / `parent_url` breadcrumbs.
- JS helpers from `provider_launchers.js`: `loadScript`, `createBootstrapCache`, `providerNeedsAuth`, `openProviderAuth`, `csrfToken`, pinned as `recording_studio_attachable/provider_launchers`. `providerNeedsAuth` is `Boolean(bootstrap.needs_auth)` only; `connect` is the recipe, not the auth signal.

### Changed

- The flat `bootstrap.authenticity_token` alias is deprecated and kept for one release. Prefer `connect.fields.authenticity_token`.

### Removed

- Both in-tree engines (Google Drive and Dropbox). `config.google_drive`, `config.dropbox`, and the session OAuth helpers (`Adapter::OauthClient`, `Adapter::OauthHttp`, `Adapter::Session`, `SessionAccessToken`, `ClientPicker.import_from_session`) are removed. Without the add-on gem, `config.google_drive` raises `NoMethodError`.

### Upgrade Notes

- Bump to `0.21.0`. No migration in this gem.
- Both in-tree engines (Google Drive and Dropbox) are gone. `config.google_drive`, `config.dropbox`, and the session OAuth helpers are removed. `config.google_drive` raises `NoMethodError` without the add-on gem. Hosts add `recording_studio_google_drive >= 0.4.0` / `recording_studio_dropbox >= 0.3.0`, which own config, routes, and OAuth.
- Provider gems mount through `register_adapter_routes` and `register_upload_provider`. Attachable no longer names a vendor in config, routes, JS, or locales.
- `connect` and `remote_importer` are now called with all keywords. `remote_importer` callables must accept `parent_recording:`, `attachments:`, `actor:`, `impersonator:`, `context:` (or `**`). `connect` must accept `recording:`, `context:` (or `**`). Positional or partial-keyword lambdas that worked on 0.20.x now raise `ArgumentError`.

## [0.20.2] - 2026-10-22

### Changed

- Require `recording_studio_metrics` `>= 0.3.0, < 1.0` (CI tested with 0.5.0). No code change.

### Upgrade Notes

- Bump to `0.20.2`. No migration.
- Pin `recording_studio_metrics` to `>= 0.3.0, < 1.0` (CI tested with 0.5.0). Dummy and Gemfile pins stay put.

## [0.20.1] - 2026-10-20

### Changed

- Require `recording_studio_metrics` `>= 0.3.0, < 0.6` so hosts can use Metrics 0.4 and 0.5. `RecordingStudioAttachable::Metrics.register!` is unchanged.

### Upgrade Notes

- Bump to `0.20.1`. No migration.
- Pin `recording_studio_metrics` to `>= 0.3.0, < 0.6`. Latest Metrics is `v0.5.0`. The dummy app stays on Metrics `v0.3.1` because `recording_studio_api` `v0.11.4` and `recording_studio_trashable` `v0.11.1` still require Metrics `< 0.4`.

## [0.20.0] - 2026-10-16

### Added

- Recording Studio API actions `create_upload`, `attach`, and `import_attachment` on the `:attachable` capability. `RecordingStudioAttachable::Api.register!(apis: [:public, :operations])` registers them on each named API when `RecordingStudioApi` is loaded. A host still lists the action names in `capability_actions` for each parent type.
- `create_upload` checks the parent's content types and max file size, the pending-upload cap, and storage capacity, and returns a direct-upload ticket (`signed_blob_id`, `upload.url`, `upload.headers`, `expires_at`).
- `attach` records one signed blob or a list through `RecordAttachmentUpload` / `RecordAttachmentUploads`, including caption, credit, and alt text. The signed id is purpose `:attachable_upload`, bound to the parent recording and actor, and refused once the blob is attached. The bytes are sniffed and must match the declared type.
- `import_attachment` fetches an HTTPS URL with `SafeRemoteFetch` and records it through `ImportAttachment`. `config.import_allowed_hosts` is the host allowlist (default empty). The declared type is kept and checked against the sniffed bytes.
- `PurgeUnattachedBlobsJob` deletes unattached blobs this gem tagged, older than `config.unattached_blob_ttl` (default 24 hours), when `config.purge_unattached_blobs` is true.
- Browser uploads use the recording direct-upload route. File responses stream, force a download outside PNG, JPEG, GIF, WebP, and PDF, and send a sandbox content security policy. `image/svg+xml` is excluded from `image/*` unless the allow list names it.
- `config.direct_upload_expires_in` (default 5 minutes) and `config.pending_upload_limit` (default 20).
- Safe remote fetch blocks `2002::/16` and every IPv4-mapped IPv6 address. A cross-host redirect drops the caller's headers.

### Upgrade Notes

- Bump to `0.20.0`. No migration.
- Install `recording_studio_api` and call `RecordingStudioAttachable::Api.register!` (pass named admin APIs when those clients should upload too). Add `create_upload`, `attach`, and `import_attachment` to `capability_actions` on each parent type. Include `RecordingStudioApi::ApiClient` in Accessible `access_actor_types`.
- Set `config.import_allowed_hosts` before calling `import_attachment`. An empty list rejects every URL.
- Set `config.purge_unattached_blobs = true` and schedule `RecordingStudioAttachable::PurgeUnattachedBlobsJob`. The job only deletes blobs this gem tagged.
- Point browser direct uploads at `recording_direct_uploads_path(recording)`. A signed id from `/rails/active_storage/direct_uploads` will not attach.
- `image/*` no longer allows `image/svg+xml`. Add that type explicitly to allow it. Imported files must declare the type Marcel sniffs from the bytes.
- `config.direct_upload_expires_in` replaces Active Storage's service URL expiry for these tickets. `config.pending_upload_limit` caps waiting uploads per actor and root.
- Browser uploads to S3 need a bucket CORS rule that allows `PUT` and the headers `Content-Type`, `Content-MD5`, and `Content-Disposition`. Other clients do not.
- Google Drive and Dropbox tokens live in the Rails session. Use the encrypted cookie store (the Rails default) or another encrypted server-side store.
- `signed_blob_id` and `checksum` are filtered from request logs. This gem does not log the upload URL.

## [0.19.0] - 2026-10-16

### Changed

- Require `recording_studio_metrics` `>= 0.3.0, < 0.4` (GitHub tag `v0.3.1`).
  `RecordingStudioAttachable::Metrics.register!` is unchanged: it still
  registers `:attachments` with `api_authorize` via
  `RecordingStudioAttachable::Api::Access.can_view?`. The host still calls
  `RecordingStudioMetrics::Api.register!(api: :operations)`.

### Added

- README and install notes name the RecordingStudio MCP `0.17.0` tools
  (`attachments-storage_used`, `attachments-uploads_over_time`,
  `attachments-by_kind`, `attachments-by_content_type`). `from`, `to`, and
  `interval` apply only to `attachments.uploads_over_time`.

### Upgrade Notes

- Bump to `0.19.0`. No migration.
- Pin `recording_studio_metrics` to `>= 0.3.0, < 0.4` (tag `v0.3.1`).
- RecordingStudio MCP `0.17.0` advertises one tool per exposed metric. No
  extra register call in this gem.

## [0.18.0] - 2026-10-13

### Removed

- Image libraries and placements. `Library`, `Placement`, `ImageLibrary`, `LibraryPlacement`, `library_for`, placement routes, and `association: :placements` now belong in the Recording Studio library gem. Attachable no longer knows about them.
- Gem migrations for `recording_studio_attachable_libraries` and `recording_studio_attachable_placements`.

### Changed

- The collection editor still edits direct images, files, and attachments (List, Slides, Grid). A caller can pass `items:` whose member recording is not the file, plus `remove_label:`, `remove_path:`, and `orderable_message:`. The signed save token stores those options, and the default update action reads them back.
- The migrations generator stamps each copied file one second after the previous file.
- Attachment show warns before trash only when `config.attachment_place_labels` returns labels. The default is none.
- The image picker's load error says "Unable to load images".

### Upgrade Notes

- Bump to `0.18.0`. No data migration. Recording Studio is not in production.
- Stop calling `library_for`, `ImageLibrary.to`, `LibraryPlacement.to`, `recording_library_path`, and `recording_placements_path`. Install the library gem for that behavior.
- Drop `Library` and `Placement` from `recordable_types`. Do not copy the removed migrations.
- `config.placement_place_label`, `config.placement_picker_libraries`, and `config.library_label` are gone. Set `config.attachment_place_labels` if the attachment page should warn that a file is in use.
- Collection editor `items:`, `remove_label:`, `remove_path:`, and `orderable_message:` travel in the signed save token. The default update URL uses them. A string `remove_path:` may include `%{member_id}` and `%{attachment_id}`. A callable is snapshotted for the members in `items:`.

## [0.17.0] - 2026-10-12

### Added

- Opt-in modal presentation for the standard upload page. `config.upload_presentation = :page | :modal` (default `:page`). `presentation:` on `render_attachment_file_button` and `AttachmentFileButton.locals`. `upload_button: { presentation:, label:, target: }` on `attachment_collection_editor`.
- In modal mode the Add button opens a FlatPack modal. A lazy turbo frame loads `attachments/upload?embed=upload_modal` without a layout. Change (replacing one file) stays the inline file button.
- `upload_modal_controller.js` sets the frame source on open. After upload it reloads the `target:` turbo frame, or the current page when no frame is named.
- `upload_controller.js` `successBehavior` (`redirect` or `event`). `event` dispatches a bubbling `attachable:uploaded` event, clears the queue, and closes the enclosing FlatPack modal.
- Unit, integration, and system tests. The dummy app's test group adds `capybara` and `selenium-webdriver`.

### Changed

- The upload page body moved into `attachment_uploads/_uploader.html.erb`. The page and the modal share it, including multi-file choose, drag and drop, and per-file progress.
- `upload_controller.js` looks up provider frames and modals inside its own element, so a page and a modal uploader can share one document. `provider-import-complete` messages for another uploader's modal are ignored. The CSRF token falls back to a value rendered on the uploader when the page has no `csrf-token` meta tag.
- In modal mode the uploader does not navigate the whole page after upload, and it leaves out `modal_page` providers.

### Upgrade Notes

- Bump to `0.17.0`. No migration. The default stays `:page`, so existing screens are unchanged.
- Hosts that open the uploader in a modal need Turbo on the page. Pass `target:` as a turbo frame id to refresh a list in place.
- Google Drive's picker inside the upload modal still needs a manual check. `modal_page` providers are omitted so a provider modal is not opened inside this one.

## [0.16.0] - 2026-10-12

### Added

- Cloud upload adapters: Google Drive and Dropbox are self-contained adapters on the existing upload-provider registry. Each has an explicit `enabled` switch and is registered only when enabled and fully configured.
- Dropbox adapter: OAuth 2.0 with PKCE, Chooser, server-side resolve via `files/get_metadata` and `files/download`. Copy into Active Storage only.
- Shared `RecordingStudioAttachable::SafeRemoteFetch` for adapter downloads: HTTPS only, per-adapter hosts, drop `Authorization` (case-insensitive) on cross-host redirects, pin the validated IP, block private/loopback/CGNAT/multicast addresses, refuse oversize before a full download, stream to a Tempfile with a byte cap, connect/read timeouts plus an overall deadline.
- Adapters register their own config objects. Hosts set `config.google_drive.*` and `config.dropbox.*` as before for Drive.

### Changed

- Google Drive no longer has special cases in core configuration, routes, requires, or Stimulus controllers. It mounts and registers itself through the adapter hooks.
- Google Drive downloads use the shared fetch. Cross-host redirects no longer reuse the Bearer token. File ids in Drive API paths are URL-encoded. Adapter launcher modules load through the string-argument `javascript_tag(..., nonce: true)` form so `import "..."` is not HTML-escaped.
- Drive and Dropbox share core adapter helpers (`SessionAccessToken`, client-picker registration, selection normalizing, JSON parse, OAuth form posts, import-selected-files).
- `SafeRemoteFetch` treats `max_file_size` `nil` as no byte cap. Deadlines and connect/read timeouts still apply.
- Drive and Dropbox bootstrap JSON returns `403` when the actor cannot upload (was `422` on Drive). Disabled adapters still return `422`. Connected Drive bootstrap includes `expires_at` so the browser can drop a near-expiry picker token.

### Fixed

- OAuth popup completion pages emit the postMessage payload as a JavaScript object literal so the script can run and close the window.
- Dropbox Chooser (`Dropbox.choose`) and OAuth popups run inside a user click. Bootstrap and `dropins.js` preload on connect/hover. After Drive OAuth, the Picker opens on its own (`setVisible` does not need a click). Dropbox does not auto-open Chooser after connect; the same Dropbox button opens `choose()` on the next click. Neither adapter adds a second Choose from… button.
- After OAuth completes, the cached picker bootstrap is dropped and fetched again so the same page opens the Chooser or Picker instead of a second sign-in. Drive also refetches when the picker `access_token` is within 30 seconds of expiry. A `403` or `422` bootstrap disables the provider button instead of leaving an uncaught rejection. Turbo-cached reconnect rebinds prefetch listeners.
- Dropbox import URLs use `recording_studio_attachable.recording_attachment_imports_path` so host pages that render the gallery modal do not 500.
- Disconnected bootstrap returns a local `connect_url` and does not write OAuth state, so parallel Dropbox and Drive prefetch cannot clobber a cookie session. State is created on the connect click.
- Dropbox Chooser selections send the real filename. Import infers MIME type from that name instead of `application/octet-stream`, which the shared imports endpoint rejected for image libraries.

### Upgrade Notes

- Bump to `0.16.0`. No migration.
- Google Drive stays off by default. Hosts that already set `config.google_drive.enabled = true` plus OAuth and Picker credentials keep the Drive button. `config.google_drive.*` is unchanged.
- Dropbox is off until you set `config.dropbox.enabled = true` and credentials. Create a Dropbox app with redirect URI `/recording_studio_attachable/dropbox/oauth/callback` and scopes `files.metadata.read` and `files.content.read`. Add this host to Chooser/Saver domains in the Dropbox app.
- Adapter OAuth tokens stay in the Rails session. Hosts that enable both Drive and Dropbox should use a server-side session store (Redis, cache, or Active Record) so the browser’s 4 KB cookie limit is not hit.
- Custom `register_upload_provider` callers are unchanged. Optional `allowed_payload_keys` strips remote import payloads; omit it to keep the previous pass-through.

## [0.15.0] - 2026-10-12

### Added

- English Rails I18n keys for non-view copy under `recording_studio.attachable` (controller flashes, validation messages, collection empty/remove labels, field labels at render, file-fact type labels, Google Drive user-facing errors, and JS string blobs).
- Host English override coverage: test-only fixture `test/dummy/test/locales/attachable_host_override.en.yml` loaded via `I18n.backend.load_translations` (no `I18n.load_path` mutation) plus a real-page assert.
- Always-loaded boot-order guard `test/dummy/config/locales/recording_studio_attachable_host.en.yml` for a rarely shown flash key, with a render assert on the not-found redirect.
- Locale regression: every `lib/**/*.rb` file must not mention `i18n.load_path` / `I18n.load_path`.
- Render-level asserts for library empty title and upload page English.

### Changed

- Controller flashes, validation messages, Google Drive user-facing errors, and JS string blobs resolve through `Copy.t` / `Copy.legacy_t` with English `default:`.
- Public model/helper return values stay main's literal English (`Placement#title`, `AttachmentFileFacts#type_label`, collection `empty_message` / `remove_label`, STALE_FORM / GONE raises). Views keep main's conditional structure and swap only gem literals (or value expressions) to `t`/`Copy` with English `default:` — no new presence checks or branches.
- Validation `errors.add` for former English-string types passes the translated string as the String type (ActiveModel 8.1 ignores `message:` for Strings). In non-English locales, `errors.details` carries the translated string for those former String types.
- JS upload, picker, and collection-display controllers read copy from a data-attribute JSON blob with English fallbacks in JS (picker keeps the pre-existing `Select one or more` wording).

### Upgrade Notes

- Bump to `0.15.0`. No migration.
- English hosts need no change. Copy new `recording_studio.attachable.flashes.*`, `errors.*`, `collection.*`, `file_facts.*`, `google_drive.*`, `js.*`, and related keys into host locale files when translating.
- Hosts override by defining the same nested keys in their own `config/locales`. Public constants and public English-returning methods stay byte-identical to main; translate only at render.
- `AttachmentCollectionDisplay::LABELS` stays English at the constant (public API); views already translate display pills via nested keys.
- Metrics DSL titles stay English (captured at registration).

## [0.14.1] - 2026-10-09

### Fixed

- Site-wide attachment metrics resolve the admin root through `site_admin_recording_resolver` when that callable is set, and through `access_recording_resolver` otherwise.
- When resolving that admin root raises, `RecordingStudioAttachable::Api::Access.can_view?` denies access. Metrics discovery stays up.

### Upgrade Notes

- Bump to `0.14.1`. No migration.
- A host that sets `site_admin_recording_resolver` now uses it for attachment metrics. `access_recording_resolver` is only the fallback.
- A resolver error is treated as no access. The view check is still Recording Studio Accessible on the resolved admin root.

## [0.14.0] - 2026-10-09

### Added

- Site-wide attachment metrics register with Recording Studio Metrics for the
  operations API. `RecordingStudioAttachable::Metrics.register!` registers an
  `:attachments` resource (`blast_radius: :site`) with RecordingStudioMetrics.
  Metrics: `attachments.storage_used` (sum of `byte_size` on live current
  snapshots), `attachments.uploads_over_time`, `attachments.by_kind`
  (`attachment_kind`), and `attachments.by_content_type`. Counts and sums go
  through `RecordingStudio::Recording` (`recordable_type` + `trashed_at: nil`)
  joined to the current `recordable_id`, so revisions and the raw attachment
  table are not double-counted.
- `api_authorize` uses `RecordingStudioAttachable::Api::Access.can_view?`
  (AdminRoot `:view` via Recording Studio Accessible). The gem only registers
  metrics. The host calls `RecordingStudioMetrics::Api.register!(api: :operations)`.

### Upgrade Notes

- Bump to `0.14.0` and add `recording_studio_metrics` `~> 0.2` (GitHub tag
  `v0.2.0`).
- In the host, call `RecordingStudioMetrics::Api.register!(api: :operations)`
  after configuring the operations API. This gem does not register API
  endpoints.
- No migration. No logging or table changes.

## [0.13.0] - 2026-10-09

### Added

- English Rails I18n keys for static interface copy in the gem's own views,
  partials, layout, and Google Drive import screen (`config/locales/en.yml`
  under `recording_studio.attachable`)

### Changed

- Hard-coded buttons, labels, headings, empty states, aria-labels, placeholders,
  and hints in gem views resolve through `t("recording_studio.attachable.*")`
  (English output unchanged)

### Upgrade Notes

- No migration or host code change is required for English.
- Existing top-level keys in `config/locales/recording_studio_attachable.en.yml`
  (`recording_studio_attachable.*`) and their callers are unchanged.
- To translate or override the new defaults, add keys under
  `recording_studio.attachable` in the host's locale files.
- There is no dependency on `recording_studio_internationalization`.

## [0.12.0] - 2026-10-09

### Added
- Host-mounted image libraries. `RecordingStudioAttachable::Library` is a first-class child under a parent that enables `ImageLibrary.to` (a root, or a brand / client / project). Access follows Accessible. People upload and edit photos. They do not create, title, rename, or browse libraries.
- `library_for(parent)` find-or-creates one library per parent (`key: "default"`). Extra libraries in the same parent use a host key, for example `library_for(parent, key: :campaign)`, idempotent per parent and key. The label comes from i18n or `config.library_label`.
- Mount the existing listing with `library_path_for(library)` or `library_path_for(parent, key: :campaign)` / `recording_library_path`. There is no Attachable-owned libraries index or nav entry.
- `RecordingStudioAttachable::Placement` points a host page at a photo in any live library in the same workspace and reuses Orderable for position. Caption, credit, and alt stay on the photo. Cross-workspace and non-library photos are refused.
- The add-from-library picker uses the libraries the host passes in `placement_picker_libraries`. The switcher shows only when that list has more than one. The default list is the default library for the nearest `ImageLibrary` parent.
- Trashing a library with in-use photos shows the same in-use warning with rolled-up counts. Permanently deleting a library or a photo removes its placements. Removing a placement never deletes the photo. Trashed photos stay pointed at and are skipped when resolving.
- Dummy app: the host mounts Images and Campaign in its own nav. The Gallery places a photo from each.
- Placements reuse `attachment_collection_editor`. Pass `association: :placements` and the resolved placements. The host page keeps Add from library, Upload, list reorder, and Remove from here. Caption, credit, and alt use the same Flatpack fields as a direct image editor. Saving writes those on the library photo.

### Changed
- Collection editor list, slides, and grid match the main markup for both direct images and placements. The drag handle is icon-only. Order is a hidden input. Grid tiles are the original preview buttons.

### Upgrade Notes
- Bump to `0.12.0` and run `rails generate recording_studio_attachable:migrations` then `db:migrate`. That adds `recording_studio_attachable_libraries` (`key`) and `recording_studio_attachable_placements`.
- Add `RecordingStudioAttachable::Library` and `RecordingStudioAttachable::Placement` to `config.recordable_types`.
- Enable `include RecordingStudio::Capabilities::ImageLibrary.to` on each parent that should hold libraries (the root, or a brand / client / project). Enable `include RecordingStudio::Capabilities::LibraryPlacement.to` on host types that should hold library photos.
- Reorder needs Recording Studio Orderable on the placement parent (`allows: ["RecordingStudioAttachable::Placement"]`).
- Provision libraries in host code with `library_for`. Mount each one in the host nav. Do not send people to a libraries index.
- Pass picker libraries with `config.placement_picker_libraries`. One library means no switcher.
- Presskits and other hosts that still attach files under a section should move to placements in a follow-up. Existing direct attachments are unchanged.
- See [docs/image-library.md](docs/image-library.md).

## [0.11.0] - 2026-10-09

### Changed
- Image modals use Flatpack `scroll: :page`. The edit modal and the original-file modal grow with the picture. You scroll the overlay to see the rest. The picture is no longer capped at 70vh.
- Requires Flatpack `>= 0.1.213`. The root Gemfile and the dummy app pin tag `v0.1.213`.

### Upgrade Notes
- Update Flatpack to `0.1.213` or newer. Rebuild host Tailwind so `sm:my-auto` is generated, and reload Flatpack CSS and JavaScript.
- Upload and library-picker modals stay a fixed height. They hold an iframe or a scrolling library, and they still scroll inside the card.
- No migration.

## [0.10.0] - 2026-10-08

### Added
- `attachment_collection_editor` accepts `:grid` in `displays`. Grid tiles the pictures at their own proportions. Click a tile to edit that image in a modal. Save writes that image and leaves the modal open. Omit `:grid` to keep the list and slides as they are.
- The dummy Edit images press kit is twenty shots of the Kiln canister, mixing portrait, square, and landscape frames.

### Upgrade Notes
- Pass `displays: [:list, :carousel, :grid]` when the host should offer Grid. The switch label is Grid. `displays: [:grid]` is the grid alone, with no switch.
- Grid uses the natural preview even when `preview:` is `:square`. List and Slides still follow `preview:`.
- A grid save does not reload the page and does not open the list. The list save still reloads. A grid save leaves order out, so it does not reorder.
- No migration.

## [0.9.0] - 2026-10-08

### Added
- `config.url_mode` (`:rails` default, or `:direct`) chooses how attachment delivery URLs are built. Studio UI helpers keep the authorized Rails path unless the host sets `:direct`.
- `config.direct_url_host` for public custom-domain links (for example `images.featuredin.press`). Direct URLs are `https://<direct_url_host>/<blob key>` with no expiry and no presigning.
- `Attachment#original_url(mode:, rails_url:)` and `Attachment#url_for_variant(variant_name, mode:, rails_url:)` with a per-call `mode:` override.
- `config.preprocessed_variants` and `PreprocessVariantsJob`, enqueued after an attachment commit, so common sizes exist before direct delivery asks for them.
- Host-added custom names in `config.image_variants` (for example `:poster`) are kept alongside the gem defaults. The default preprocessed set is `%i[small med large]` plus those host-added names, resolved at read time. Assigning `preprocessed_variants` is an exact override.

### Changed
- Direct mode for a resize always uses the processed variant's own Active Storage blob key (the `variant_record` image key), never the original blob key.
- When direct mode would return a URL for an unprocessed variant, the gem falls back to the authorized Rails preview path and enqueues preprocessing. That keeps correct dimensions (unlike falling back to the original's direct URL) and still lets the next request use a public variant key once processing finishes.
- `config.image_variants=` accepts host-added custom variant names. Previously unknown keys were ignored.

### Upgrade Notes
- Default `url_mode` is `:rails`. Existing hosts keep today's authorized engine paths with no config change.
- To serve public R2/custom-domain links, set both `config.url_mode = :direct` and `config.direct_url_host = "images.example.com"`. Calling `:direct` without a host raises `RecordingStudioAttachable::ConfigurationError`.
- Ensure Active Storage `track_variants` stays enabled (Rails 8.1 defaults do). Direct variant URLs read the variant_record image blob key.
- Default preprocessing is `small`/`med`/`large` plus any custom names you add under `image_variants`. Other gem defaults such as `square_med` or `xlarge` stay on-demand unless you list them in `preprocessed_variants`. Set `preprocessed_variants` when you want an exact list. Unknown override names are ignored. Non-image and unvariable files skip the job safely.
- Pass `rails_url:` when calling `original_url` / `url_for_variant` in `:rails` mode, or when `:direct` may need a fallback for an unprocessed variant. Engine helpers already pass the authorized path.

```ruby
RecordingStudioAttachable.configure do |config|
  config.url_mode = :direct
  config.direct_url_host = "images.featuredin.press"
  config.image_variants = { poster: { resize_to_limit: [1280, 720] } }
  # Optional exact override:
  # config.preprocessed_variants = %i[small med large poster]
end

attachment.url_for_variant(:med, mode: :direct, rails_url: preview_path)
attachment.original_url(mode: :rails, rails_url: file_path)
```

## [0.8.0] - 2026-10-07

### Added
- `attachment_collection_editor` can offer a list, slides, or both. Slides uses a Flatpack carousel. `items_per_view` chooses how many cards show at once. The picture sits flush with the card edges and stays tall enough for the previous and next controls. The fields span the card. Image thumbs sit under the carousel. The tray has no border and no fill. The list keeps one Save for every row. Each slide has its own fields and its own Save, and that save writes that image.

```erb
<%= attachment_collection_editor(
      recording,
      association: :images,
      fields: [:caption, :credit, :alt_text],
      displays: [:list, :carousel],
      default_display: :list
    ) %>
```

### Changed
- Requires Flatpack `>= 0.1.205`. The root Gemfile and the dummy app pin tag `v0.1.205`.
- Save on the image editor starts as the default button and is only as wide as its label. It turns primary when a caption, credit, alt text, name, or order differs from the saved values, and returns to default when those fields match again.
- Dummy and blank layouts load `flat_pack/application` so Flatpack button colours paint.
- On Slides, typing in a field stays in that field. Arrow keys and the space bar do not move the carousel.
- On Slides, an image thumb sits under the carousel for each card and uses that card's preview. The carousel tray has no border and no background. The dot indicators stay off.
- On Slides, each card shows the file name, type, pixel size, and file size above the fields when those are known. The list does not.
- Saving a slide stays on that slide. The page does not reload, and the list does not open. The list copy of that image picks up the saved text. A list save still reloads.
- The dummy Edit images screen seeds a four-shot Kiln canister press kit. Colour-block stand-ins are removed when seeds run.

### Upgrade Notes
- Update Flatpack to `0.1.205` or newer. Pill calls that leave out `style:` stay on the pill tokens. A CSS string in Tabs `style:` raises. Importmap apps that already eager-load Flatpack controllers pick up `flat-pack--unsaved-changes` with that gem.
- On Slides, the carousel tray no longer draws a border or a fill, and image thumbs appear under the cards.
- Save on `attachment_collection_editor` is no longer primary on arrival. Flatpack switches it to primary after a field changes.
- Omit `displays` to keep the list, with no switch. No migration.
- Pass `displays: [:list, :carousel]` when the host should offer both. `default_display` picks the one that opens and must be in that list. Leave it out and the first entry opens.
- Pass `displays: [:carousel]` for slides only.
- The display is not part of the signed save token. Refreshing returns to `default_display`.
- On Slides, the Flatpack carousel moves between cards. Each slide has its own copy of the fields and its own Save. Saving a slide does not reload the page and does not open the list. The list keeps one Save for every row, and that save still reloads. The picture moves between the list thumbnail and the slide. A slide save leaves order out, so it does not reorder. Reorder from List, then use the list Save. On a slide, Trash is the icon at the right of the fields. The file name, type, pixel size, and file size sit above the fields when they are known. The picture is flush with the card, the fields span the card, and a gap separates one card from the next. Image thumbs under the tray jump to a card. The tray has no border and no fill. Expand opens the original.
- Pass `side_preview: true` to peek the next card. Omit it to keep each card full width. It is not in the signed save token.
- Pass `items_per_view:` to choose how many cards show. A whole number applies at every width. A hash can set `mobile:`, `tablet:`, and `desktop:` separately. Omit it to keep one card. It is not in the signed save token.

## [0.7.3] - 2026-10-06

### Added
- Dummy `amazon` Active Storage service can point at Cloudflare R2 via optional `DUMMY_AWS_ENDPOINT`, with `force_path_style: true` and checksums `when_required`. Unset endpoint still uses AWS S3.

## [0.7.0] - 2026-10-02

### Added
- `attachment_collection_editor` edits the direct images, files, or attachments on a parent in one save. Caption, credit, and alt text are nullable text columns on the attachment snapshot. `:name` edits the existing name. There is no title column. Clicking a preview opens the original file in a modal.
- `preview:` chooses the row image. The default `:square` uses the `square_med` crop. `:natural` uses the `med` variant and keeps the file's proportions. The modal still opens the original file. `preview:` is not part of the signed save token. An unknown value raises.

```erb
<%= attachment_collection_editor(
      recording,
      association: :images,
      fields: [:caption, :credit, :alt_text],
      sortable: true,
      return_to: page_path(page)
    ) %>
```

### Upgrade Notes
- Run `rails generate recording_studio_attachable:migrations` and migrate. Attachment rows gain nullable `caption`, `credit`, and `alt_text`. No backfill. Do not look for a title column.
- Mount `attachment_collection_editor` where a host edits many images. Pass `:name` to edit the existing name, or `:description` for the existing description.
- `sortable: true` needs Orderable on that parent (`recording_studio_orderable_reorder!`). This gem does not depend on `recording_studio_orderable`. Without that method, the helper raises.
- Trash from the editor returns to `return_to` when the link sends `redirect_mode=return_to`. Other trash links stay on the library.
- Trash in the editor sits under the fields. It is a danger button labeled Trash, with a trash icon. The attachment page and the library list still use an icon button. Each trash control submits its own delete form.
- Pass `preview: :natural` when a row should show the file's proportions. Omit `preview` to keep the square crop. No migration.
- Detail save and file replace keep the new columns. A name-only save does not clear them. Existing `attachment[name]` / `attachment[description]` forms stay valid.

## [0.6.1] - 2026-10-01

### Added
- README: host Active Storage notes for AWS S3 and Cloudflare R2 (S3-compatible `storage.yml`, CORS); no Attachable-specific storage backend.

### Changed
- FlatPack `Button` call sites (including link-strategy `UploadProvider#button_options`) use `href:` instead of the obsolete `url:` kwarg from FlatPack 0.1.135. UploadProvider’s domain `url:` constructor stays unchanged.

## [0.6.0] - 2026-10-01

Optional storage cap for one root recording. Uploads stay unchanged until a host sets `config.storage_limit`.

### Added
- `config.storage_limit` names a Stripe quantity limit for retained bytes on one root. A blank value does not check capacity. This gem does not depend on `recording_studio_stripe`.
- `RecordingStudioAttachable.storage_bytes_for(root)` sums distinct original file blobs stamped with that root. Variant files are not included.
- Migration adds `root_recording_id` on attachment rows and backfills it from live recordings and events.

### Changed
- Trash and restore leave retained files in place, so usage stays the same. `Recording#destroy!` detaches those file rows and purges a blob that no other attachment still references.
- `StorageLimitUnknown` and `StorageLimitError` inherit `RecordingStudioAttachable::Error`. Services re-raise them.

### Upgrade Notes
- Run `rails generate recording_studio_attachable:migrations` and `rails db:migrate` so attachment rows gain `root_recording_id`.
- Leave `config.storage_limit` unset to keep the previous upload path.
- Set `config.storage_limit` to the host's Stripe quantity limit name when a root should refuse a write that does not fit. The product stores the cap as `limit_<name>`.

## [0.5.1] - 2026-09-02

Cloud Agent Builds fetch Cursor skills at install. A warm snapshot skips apt and still fetches the pack.

### Added
- `.cursor/install.sh`, `.cursor/start.sh`, `.cursor/environment.json`, and `.cursor/fetch-skills.sh`. Install provisions a cold image. Warm snapshot skips apt, ruby-build, db:prepare, and tailwind when Ruby, bundle, and Postgres are already usable. A skippable provision failure does not fail the Build. Fetch-skills always runs last. `.cursor/start.sh` starts PostgreSQL on each boot.

### Upgrade Notes
- No host or schema changes. Rebuild the Cloud Agent environment with Draft off so Build loads the pack.

## [0.5.0] - 2026-08-28

### Added
- `render_attachment_file_button(recording, return_to:, target: nil)` — Flatpack secondary Add/Change button with hidden file pick, direct upload, and auto-submit. Does **not** wrap a Turbo frame; optional `target:` sets `data-turbo-frame`
- `attachment_preview_url(recording, variant: :square_med)` so hosts can set Flatpack Avatar `src` for the parent's first file
- On file replace/import success with `redirect_mode=return_to`, responds with **303 See Other** to `return_to` (flash "File updated"); failures redirect to `return_to` with alert

### Changed
- Requires Flatpack `>= 0.1.135` (dummy pins `v0.1.135`)
- Host owns Turbo frames and Avatar composition; Attachable only supplies the file button + preview URL

### Removed
- `render_attachment_image_slot`
- `render_parent_attachment` and aliases
- Attachable-owned `turbo_frame_tag` wrappers and `turbo_stream.replace` of chrome partials
- Chrome identity hidden fields (`attachment_chrome[...]`)
- `GET /recordings/:recording_id/parent_attachment` product endpoint

### Upgrade Notes
- Replace any previous parent-slot helpers with host-owned frames, for example:

```erb
<%= turbo_frame_tag "profile-photo" do %>
  <%= render FlatPack::Avatar::Component.new(src: attachment_preview_url(@recording), size: :xl, shape: :circle) %>
  <%= render_attachment_file_button(@recording, return_to: user_path(@user)) %>
<% end %>
```

- Optional `target:` on the button sets `data-turbo-frame` when the form is outside the frame or should target `"_top"`
- Keep `attachments#show` for gallery/library metadata editing only

## [0.4.0] - 2026-08-21

### Changed
- `RecordingStudio::Capabilities::Attachable.to` is now a thin wrapper around `RecordingStudio::Capabilities.include_for(:attachable, **options)`
- Runtime dependency is now RecordingStudio `~> 4.2` (tested with `4.2.0`)
- Dummy and development bundles pin RecordingStudio `v4.2.0`
- Dummy sign-in layout no longer uses a squished `mt-28` / `fixed inset-0` shell

### Upgrade Notes
- Host apps already using `include RecordingStudio::Capabilities::Attachable.to(...)` do not need to change that verb.
- This gem now requires RecordingStudio `~> 4.2`. Stay on `0.3.x` if you are still on RecordingStudio `4.1`.
- Installing the gem still does not enable `:attachable`. Opt each parent recordable in with `.to`. Parent rules stay on `recording_studio_recordable`.
- `register_capability` still runs at engine boot. Do not call it from `.to`.

## [0.3.0] - 2026-08-20

### Changed
- Runtime dependency is now RecordingStudio `~> 4.1` (tested with `4.1.0`)
- Dummy and development bundles pin RecordingStudio `v4.1.0` and Recording Studio Accessible `v0.6.0`
- Dummy app installs the RecordingStudio 4 harden / unique-root indexes
- Dummy workspace enables `:accessible` and seeds admin access through `RecordingStudioAccessible.grant_access`
- Dummy app no longer bundles Recording Studio Trashable while that addon still requires RecordingStudio 3

### Upgrade Notes
- Host apps must move to RecordingStudio `~> 4.1` with this gem. Stay on `0.2.x` if you are still on RecordingStudio 3.
- Run `bin/rails generate recording_studio:migrations` and `bin/rails db:migrate` so the 4.0 harden / unique-root indexes are installed. Resolve duplicate root recordings before the unique index is created.
- Follow RecordingStudio 4.0 upgrade notes for implicit recording order (use `.recent` or an explicit `order:`) and append-only events.
- Prefer `config.require_actor = true` (and optionally `authorize_write` / `max_metadata_bytes`) in production hosts.
- Do not enable `:attachable` on a shared root. Enable it on domain children beneath that shared root, the same way Accessible 0.6 treats shared roots.
- If you use Recording Studio Accessible 0.6+, configure `config.access_actor_types` and create grants with `RecordingStudioAccessible.grant_access`.
- Restore still uses Trashable hooks when that addon is present. Trashable itself still requires RecordingStudio 3, so keep restore optional until a 4.x Trashable release exists.

## [0.2.0] - 2026-06-05

### Breaking
- Upgraded RecordingStudio support to `3.0.0`, including declaration-based recordable hierarchy requirements and capability-derived attachment parent allowances.

### Changed
- Bumped the dummy app FlatPack dependency from `0.1.41` to `0.1.49`
- Refreshed the root documentation to match the current gem setup, query API, and repository links

### Added
- Added a FlatPack TipTap attachment-image addon, reusable image picker endpoint, and dummy app integration for inserting recording-scoped images inline in rich text editors

## [0.1.1] - 2026-04-28

### Changed
- Bumped the dummy app FlatPack dependency from `0.1.2` to `0.1.33` and pinned it by tag in `test/dummy/Gemfile`

## [0.1.0] - 2025-12-04

### Added
- Initial release
- Rails mountable engine structure
- PostgreSQL with UUID primary keys support
- TailwindCSS v4 integration
- GitHub Codespaces devcontainer configuration
- Docker Compose setup with PostgreSQL and Redis
- Install generator for host applications
- Comprehensive README and documentation
- Basic test suite with Minitest

[Unreleased]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.47.0...HEAD
[0.47.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.46.2...v0.47.0
[0.46.2]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.46.1...v0.46.2
[0.46.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.46.0...v0.46.1
[0.46.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.45.1...v0.46.0
[0.45.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.45.0...v0.45.1
[0.45.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.43.3...v0.45.0
[0.43.3]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.43.2...v0.43.3
[0.43.2]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.43.1...v0.43.2
[0.43.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.43.0...v0.43.1
[0.43.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.42.3...v0.43.0
[0.42.3]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.42.2...v0.42.3
[0.42.2]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.42.1...v0.42.2
[0.42.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.42.0...v0.42.1
[0.42.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.41.0...v0.42.0
[0.41.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.13...v0.41.0
[0.40.13]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.12...v0.40.13
[0.40.12]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.11...v0.40.12
[0.40.11]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.10...v0.40.11
[0.40.10]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.9...v0.40.10
[0.40.9]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.8...v0.40.9
[0.40.8]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.7...v0.40.8
[0.40.7]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.6...v0.40.7
[0.40.6]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.5...v0.40.6
[0.40.5]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.4...v0.40.5
[0.40.4]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.3...v0.40.4
[0.40.3]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.2...v0.40.3
[0.40.2]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.1...v0.40.2
[0.40.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.40.0...v0.40.1
[0.40.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.39.1...v0.40.0
[0.39.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.39.0...v0.39.1
[0.39.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.38.0...v0.39.0
[0.38.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.37.1...v0.38.0
[0.37.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.37.0...v0.37.1
[0.37.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.36.0...v0.37.0
[0.36.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.35.1...v0.36.0
[0.35.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.35.0...v0.35.1
[0.35.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.34.6...v0.35.0
[0.34.6]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.34.5...v0.34.6
[0.34.5]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.34.4...v0.34.5
[0.34.4]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.34.3...v0.34.4
[0.34.3]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.34.2...v0.34.3
[0.34.2]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.34.1...v0.34.2
[0.34.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.34.0...v0.34.1
[0.34.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.33.2...v0.34.0
[0.33.2]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.33.1...v0.33.2
[0.33.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.33.0...v0.33.1
[0.33.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.32.1...v0.33.0
[0.32.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.32.0...v0.32.1
[0.32.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.31.0...v0.32.0
[0.31.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.30.0...v0.31.0
[0.30.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.29.0...v0.30.0
[0.29.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.28.0...v0.29.0
[0.28.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.27.0...v0.28.0
[0.27.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.26.0...v0.27.0
[0.26.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.25.0...v0.26.0
[0.25.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.24.0...v0.25.0
[0.24.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.23.0...v0.24.0
[0.23.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.22.4...v0.23.0
[0.22.4]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.22.3...v0.22.4
[0.22.3]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.22.2...v0.22.3
[0.22.2]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.22.1...v0.22.2
[0.22.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.22.0...v0.22.1
[0.22.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.21.1...v0.22.0
[0.16.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.15.0...v0.16.0
[0.15.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.14.1...v0.15.0
[0.11.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.9.1...v0.10.0
[0.9.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.7.3...v0.8.0
[0.7.3]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.7.2...v0.7.3
[0.7.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.6.1...v0.7.0
[0.6.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.5.1...v0.6.0
[0.5.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.1.1...v0.2.0
[0.1.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/releases/tag/v0.1.1
[0.1.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/releases/tag/v0.1.0
[0.14.1]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.14.0...v0.14.1
[0.14.0]: https://github.com/bowerbird-app/RecordingStudio_attachable/compare/v0.13.0...v0.14.0
