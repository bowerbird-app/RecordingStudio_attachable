# Recording Studio Attachable

Optional Recording Studio addon gem for uploading and managing images/files as child recordings beneath a recording.

## Highlights

- `include RecordingStudio::Capabilities::Attachable.to(...)` opt-in API for parent recordables
- addon-owned `RecordingStudioAttachable::Attachment` recordable with `has_one_attached :file`
- child recording identity with append-only recordable revisions
- FlatPack-based grid/list library, search, bulk remove, upload, and picker UI slice
- Stimulus + Active Storage direct upload flow
- Accessible-backed authorization and Trashable-aware removal when available

## Requirements

- Ruby 3.3+
- Rails 8.1+
- Active Storage installed in the host app
- Recording Studio 7 (`>= 7.0, < 8.0`) installed in the host app (CI tested with GitHub tag `v7.17.0`). Hosts MUST run the Recording Studio 7.4, 7.5, and 7.7 migrations.
- Flatpack 0.2.22 or newer (`FlatPack::VERSION` 0.5.42 at tag `v0.5.42`)
- RecordingStudio Accessible installed for the default authorization adapter
- RecordingStudio Trashable installed if you want restore support for removed attachments
- RecordingStudio Metrics `>= 0.9.0, < 1.0` (CI tested with GitHub tag `v0.12.0`) for operations-API storage and upload metrics
- RecordingStudio API `>= 1.1.0, < 2.0` (CI tested with GitHub tag `v1.34.0`)
- RecordingStudio MCP `~> 0.58` (CI tested with GitHub tag `v0.58.0`) when the host mounts MCP. The engine registers one upload tool set per Attachable type. Hosts still list those names on `include_tools`.
- Optional cloud import: a separate provider gem that registers with `register_upload_provider`. Attachable does not depend on provider gems at runtime.

## Quick start

1. Add the gem to your host app.
2. Ensure Active Storage and RecordingStudio Accessible are installed.
3. Run `rails generate recording_studio_attachable:install`.
4. Run `rails generate recording_studio_attachable:migrations`. Each copied file is stamped one second after the previous file.
5. Run `rails db:migrate`.
6. Declare each host-app domain recordable with `recording_studio_recordable(...)`.
7. Opt parent recordables into `include RecordingStudio::Capabilities::Attachable.to(...)`. Installing the gem does not enable `:attachable`.

## Host app setup

### 1. Add the gem

```ruby
# Gemfile
gem "recording_studio_attachable"
```

### 2. Declare host-app recordable hierarchy

```ruby
class Workspace < ApplicationRecord
  recording_studio_recordable label: "Workspace", root: true
end

class Page < ApplicationRecord
  recording_studio_recordable(
    label: "Page",
    root: false,
    allowed_parent_types: ["Workspace"]
  )
end
```

Recording Studio requires every configured host-app recordable to declare whether it can be a root and, for non-root domain recordables, which parent types are allowed.

Do not enable `:attachable` on a shared root (`shared: true`). Attachments are capability-owned children, so enable the capability on domain recordables beneath that shared root instead.

`RecordingStudioAttachable::Attachment` is owned by this addon. The addon declares it as `root: false` and registers it as a child recordable of the `:attachable` capability, so host apps should not add host-specific `allowed_parent_types:` to the attachment model.

### 3. Opt parent recordables into attachable

Installing this gem does not enable `:attachable`. Include `.to` on each parent recordable that should accept attachments. Parent rules stay on `recording_studio_recordable`.

```ruby
class Workspace < ApplicationRecord
  recording_studio_recordable label: "Workspace", root: true

  include RecordingStudio::Capabilities::Attachable.to(
    allowed_content_types: ["image/*", "application/pdf", "text/plain"],
    max_file_size: 25.megabytes,
    max_file_count: 20,
    enabled_attachment_kinds: %i[image file]
  )
end

class Page < ApplicationRecord
  recording_studio_recordable(
    label: "Page",
    root: false,
    allowed_parent_types: ["Workspace"]
  )

  include RecordingStudio::Capabilities::Attachable.to(
    allowed_content_types: ["image/*"],
    max_file_size: 25.megabytes,
    enabled_attachment_kinds: %i[image]
  )
end
```

`recording.attachments`, `recording.images`, and `recording.files` list those children. They preload each attachment, its file, and the blob. Pass `include_files: false` when the caller only reads `name` and `original_filename` (both columns on the attachment). The file and blob stay unloaded. The default is `true`, so existing lists still preload the file.

```ruby
parent_recording.images(per_page: 24, include_files: false)
```

`RecordingStudioAttachable::Queries::ForRecording` takes the same keyword on the paged list (`call`) and on `unpaged`.

### 4. Mount the engine

The install generator adds the mount for you. The default mount path is:

```ruby
mount RecordingStudioAttachable::Engine, at: "/recording_studio_attachable"
```

### 5. Wire direct uploads

Browser uploads POST to this engine's recording direct-upload route (`recordings/:id/attachments/direct_uploads`), not `/rails/active_storage/direct_uploads`. That route checks the upload role, content type, size, pending-upload cap, and storage capacity, then returns a signed id bound to that recording and actor.

The install generator also wires the Active Storage importmap pin, starts Active Storage in `app/javascript/application.js`, and eager-loads the engine Stimulus controllers from `app/javascript/controllers/index.js`.

If your app customizes those entrypoints, make sure all three of these remain true:

- `@rails/activestorage` is pinned in `config/importmap.rb`
- `ActiveStorage.start()` is called in `app/javascript/application.js`
- `controllers/recording_studio_attachable` is eager-loaded from the Stimulus controller index

### Restrict the Active Storage routes

Rails draws `POST /rails/active_storage/direct_uploads` unless the host turns that route file off. The route has no login. The caller picks the content type, creates a blob, and receives a signed id. Attachable does not use that route. Browser and API uploads go to the recording direct-upload route, which checks the actor.

The redrawn blob and representation links expire at the start of the UTC day plus 48 hours. The link is the same for that whole UTC day, and a link issued late in the day stays valid for at least 24 hours. Pass `expires_in:` or `expires_at:` on the route helper when a caller needs a different lifetime. `config.active_storage.urls_expire_in` still applies to Active Storage URLs this gem does not sign, including direct upload URLs. The representation redirect accepts the id plus a variation key. The key is a digest of the transform. The same key works on every blob. It is not a secret. The redirect runs the transform in the web process, including an image Attachable would refuse on attach because of `max_image_pixels`.

Pass `--restrict-active-storage-routes` to the install generator, or make the same three edits by hand.

1. Set `config.active_storage.draw_routes = false`.
2. Set `ActiveStorage.draw_routes = false` in the same class body. Devise reloads routes from `before_eager_load`. Active Storage copies the config later, in `after_initialize`. The module attribute is what that reload reads. Do not copy it from an initializer `before` edge. That edge reshuffles boot.
3. Call `RecordingStudioAttachable::ActiveStorageRoutes.draw(self)` inside `routes.draw`. That draws the signed blob redirect, the representation redirect, and Disk show and update when `config/storage.yml` says the current service is Disk. It does not draw direct uploads or the proxy routes.

Keep the Rails signature on the blob redirect and the disk token. You can also require a login. The signature still has to be there. An S3 host does not need the Disk routes. A Disk host does. Without Disk show and update, the browser PUT has nowhere to go.

```ruby
config.active_storage.draw_routes = false
config.active_storage.urls_expire_in = 5.minutes

ActiveStorage.draw_routes = false
```

```ruby
Rails.application.routes.draw do
  RecordingStudioAttachable::ActiveStorageRoutes.draw(self)
end
```

`config.warn_on_active_storage_routes` defaults to true. Boot logs a warning when `direct_uploads` is still drawn. Set it to false to silence the log. The warning does not change the route set.

`PurgeUnattachedBlobsJob` deletes unattached blobs this gem tagged. Blobs created on Rails' route are not tagged, so that job leaves them. Schedule a separate purge for old unattached blobs that lack the `recording_studio_attachable` tag. This gem does not delete those rows.

Existing hosts keep Rails' routes. The generator flag is off unless you pass it. A host that already sets `draw_routes = false` should not call `ActiveStorageRoutes.draw` a second time.

## Configuration

The generator creates `config/initializers/recording_studio_attachable.rb` with these defaults:

```ruby
RecordingStudioAttachable.configure do |config|
  config.allowed_content_types = ["image/*", "application/pdf"]
  # Boot warning when Rails draws the anonymous direct_uploads route.
  # config.warn_on_active_storage_routes = false
  config.max_file_size = 25.megabytes
  # Maximum number of files accepted in a single upload or import request.
  config.max_file_count = 20
  # Empty allows any public HTTPS host. A list allows only those hosts. :none turns imports off.
  # config.import_allowed_hosts = ["cdn.example.com"]
  # Decoded cap for inline base64 uploads. The record's max_file_size still applies when it is lower.
  # config.inline_upload_max_bytes = 2.megabytes
  # Absolute urls.file_url uses this host, then the app's default_url_options.
  # urls.signed_file_url is StorageUrl.for(blob) and does not use this host.
  # config.public_url_host = "https://files.example.com"
  # Optional. Runs after a blob is accepted in RecordAttachmentUpload, so import
  # and batch attach use the same check. Raise ArgumentError to refuse.
  # config.before_save = ->(parent_recording:, actor:, blob:) { }
  # Optional. Wraps only the attachment write, after the bytes are already stored.
  # Assign an object whose call(parent_recording:, actor:, blobs:) yields to attach.
  # Raise to reject: nothing is attached, and those blobs are purged.
  # A batch calls this once with every blob in the batch.
  # module AttachmentQuota
  #   def self.call(parent_recording:, actor:, blobs:)
  #     yield
  #   end
  # end
  # config.around_attach = AttachmentQuota
  config.enabled_attachment_kinds = %i[image file]
  config.default_listing_scope = :direct
  config.default_kind_filter = :all

  # Optional browser-side image preprocessing before direct upload. JPEG, PNG,
  # and WebP files are resized down to fit these bounds before uploading.
  # GIF, SVG, HEIC/HEIF, and unsupported image types upload unchanged.
  # config.image_processing_enabled = true
  # config.image_processing_max_width = 2560
  # config.image_processing_max_height = 2560
  # config.image_processing_quality = 0.82

  # Pixel caps. An image over either one is refused before a variant is built.
  # image_processing_max_width and image_processing_max_height resize in the
  # browser. A normal 24 megapixel photo fits these caps. An image already
  # stored stays stored and gets no new variants.
  # config.max_image_pixels = 40_000_000
  # config.max_image_longest_side = 12_000

  # Optional server-side image delivery variants. The gem keeps the original
  # upload and generates delivery variants on demand, storing them in the same
  # Active Storage service as the source blob.
  # config.image_variants = {
  #   square_small: { resize_to_fill: [128, 128], format: :webp },
  #   square_med: { resize_to_fill: [400, 400], format: :webp },
  #   square_large: { resize_to_fill: [800, 800], format: :webp },
  #   small: { resize_to_limit: [480, 480], format: :webp },
  #   med: { resize_to_limit: [960, 960], format: :webp },
  #   large: { resize_to_limit: [1600, 1600], format: :webp },
  #   xlarge: { resize_to_limit: [2400, 2400], format: :webp }
  # }

  # Delivery URL mode. :rails (default) keeps authorized engine paths.
  # :direct builds public https://<direct_url_host>/<blob key> links for a
  # custom domain in front of the same object store (for example Cloudflare R2).
  # This is separate from default_listing_scope: :direct (listing children).
  # config.url_mode = :rails
  # config.direct_url_host = "images.featuredin.press"
  #
  # After create, and when the file is replaced, preprocess small/med/large
  # plus any host-added custom image_variants names (for example :poster).
  # Set preprocessed_variants to override that list exactly.
  # config.image_variants = { poster: { resize_to_limit: [1280, 720] } }
  # config.preprocessed_variants = %i[small med large poster]

  # config.layout = "application"
  config.auth_roles = {
    view: :view,
    upload: :edit,
    revise: :edit,
    remove: :admin,
    restore: :admin,
    download: :view
  }
end
```

`max_file_size` is the largest single file. `storage_limit` is optional. It names a quantity limit for the total retained bytes on one root recording. Leave it unset, or set it to a blank value, and uploads do not ask Stripe for capacity.

```ruby
config.storage_limit = :storage_bytes
```

Configure the limit on the host's Stripe initializer. This gem does not depend on `recording_studio_stripe`.

```ruby
RecordingStudioStripe.configure do |config|
  config.subscription_types = { "studio" => { "label" => "Studio" } }
  config.limits = {
    "storage_bytes" => {
      "label" => "Storage",
      "aggregation" => "quantity",
      "subscription_type" => "studio"
    }
  }
end
```

The product stores the cap in Stripe metadata as `limit_<name>`. For the example above that key is `limit_storage_bytes`. Attachable registers the usage provider. The provider calls `RecordingStudioAttachable.storage_bytes_for(root)` and returns that integer. The total does not reset each billing period.

`storage_bytes_for` sums distinct original file blobs on attachment rows stamped with that root. The same blob counts once under one root. It counts again, in full, under every other root that still has it. Variant files are not included. Rows whose recording and events were already gone before the backfill stay uncounted. The total is an ActiveRecord query on the host connection.

### Operations API metrics

The gem registers site-wide `:attachments` metrics with RecordingStudio Metrics (`expose: { api: [:operations] }`). Values come from live `RecordingStudio::Recording` rows (`recordable_type` Attachment, `trashed_at: nil`) joined to the current recordable snapshot, not the raw attachment table.

| Identifier | MCP tool | Meaning |
| --- | --- | --- |
| `attachments.storage_used` | `attachments-storage_used` | Sum of `byte_size` on live current snapshots |
| `attachments.uploads_over_time` | `attachments-uploads_over_time` | Uploads over time |
| `attachments.by_kind` | `attachments-by_kind` | Breakdown by `attachment_kind` |
| `attachments.by_content_type` | `attachments-by_content_type` | Breakdown by `content_type` |

`attachments.uploads_over_time` takes `from`, `to`, and `interval` (`day`, `week`, `month`, `year`). The scalar and breakdown metrics do not take a window.

`api_authorize` is `RecordingStudioAttachable::Api::Access.can_view?`: `:view` on `RecordingStudioAccessible.admin_root`. Set `RecordingStudioAccessible.configuration.admin_root_resolver` to that kept root. The host calls `RecordingStudioMetrics::Api.register!(api: :operations)`. This gem does not register those metric endpoints. RecordingStudio MCP `0.17.0` builds one read-only tool per exposed metric from that registry.

### Attachment API

The upload, attach, and import actions are capability actions on the parent recording. They are registered when `RecordingStudioApi` is loaded. A host turns them on per recordable type.

1. Add `recording_studio_api` to the host app. Include `RecordingStudioApi::ApiClient` in Accessible `access_actor_types` so a provisioned client can hold the upload role.
2. Call `RecordingStudioAttachable::Api.register!`. The default API is `:public`. Pass the named admin APIs you also want:

```ruby
RecordingStudioAttachable::Api.register!(apis: [:public, :operations])
```

Configure a named API before you pass it. `register!` reads `config.auth_role_for(:upload)` at that moment. `import_attachment` uses `config.auth_roles[:import]` when that key exists, and `:upload` otherwise.

The engine calls `RecordingStudioAttachable::McpCopy.register!` for each Attachable recordable type. It registers a tool only when an API registration supports that capability action. Pass that server's API to `tool_names`. Without `api:`, `tool_names` lists those supported tools. `register!` and `tool_names` stay safe to call again after a type appears.

```ruby
RecordingStudioMcp.register_server(:public, api: :public) do
  include_tools(*RecordingStudioAttachable::McpCopy.tool_names(api: :public))
end
```

Each Attachable type gets the tools its API registration supports among `<type>_create_upload`, `<type>_attach`, `<type>_import_attachment`, and `<type>_list_attachments`. The token is the same one Recording Studio MCP already uses for that type's other tools, such as `show_<token>`. `Workspace` is `workspace_create_upload`. Identity `create_upload` is also `workspace_create_upload`; Identity `attach` and `import_attachment` stay `identity_attach` and `identity_import_attachment`. Identity's API `public_name` does not change. Send `id`. Do not send `type`. The tool refuses a record of another type. A type without Attachable gets none of these tools. There is no typeless `create_upload`, `attach`, or `import_attachment` tool. Include generic `list` and `show` (or another typed tool) and `register_type` for each parent. An operations server needs `allow_sensitive: true` when that named API marks the writes sensitive. Call `<type>_create_upload`, PUT the bytes, then pass the returned `signed_blob_id` to the tool that owns the record's image or file. Do not assume `<type>_attach` is on that API. Identity `create_upload` (`workspace_create_upload`) is one case: pass the upload to `workspace_set_image`. MCP and API upload and import calls must send `rights_confirmed: true` after the user answers yes to `Do you confirm you have the right to upload this image or file?`. Browser uploads do not send that field. A caller that cannot PUT can send `file` or `data` and `filename` on `<type>_create_upload`. Those store the bytes and return `signed_blob_id`. For a file the user attached in ChatGPT, use `file`. For clients that can send bytes, use `data` plus `filename`. Use `<type>_import_attachment` for a public web link. That call attaches the file and returns `id`, `kind`, `name`, and `urls.file`. `create_upload` does not take `url`. Public HTTPS hosts are allowed for imports. Set `config.import_allowed_hosts` to a list to limit hosts, or to `:none` to turn imports off. Do not include `capability_action` for these writes. Do not include the Metrics `attachments-*` tools from this gem; Metrics still owns those. `describe`, `tools/list`, and the docs groups list these tools on that type.

3. Allow the actions on each parent type. Registration alone does not expose them.

```ruby
RecordingStudioApi.register_recordable_type_api(
  "Workspace",
  operations: %i[index show],
  capability_actions: %i[create_upload attach import_attachment list_attachments]
)
```

A press kit gem does the same on its image and file sections:

```ruby
RecordingStudioApi.register_recordable_type_api(
  "RecordingStudioPresskits::Images",
  operations: %i[index show],
  capability_actions: %i[update_image reorder_images remove_image create_upload attach import_attachment list_attachments]
)

RecordingStudioApi.register_recordable_type_api(
  "RecordingStudioPresskits::Files",
  operations: %i[index show],
  capability_actions: %i[update_file reorder_files remove_file create_upload attach import_attachment list_attachments]
)
```

A type that leaves those names off `capability_actions` does not show the actions in OpenAPI. Calling one returns the Recording Studio API's unsupported-action response.

`list_attachments` returns the active files on the record. Pass `slot` when the record declares slots. A one-file slot has one active file, and a new upload replaces it. The upload, attach, and import actions are different steps. `create_upload` prepares a direct upload and returns an upload URL plus a `signed_blob_id`. It adds nothing to the record yet. Pass that `signed_blob_id` to the tool or action that owns the record's image or file. `attach` links already-uploaded blobs to the record and comes from RecordingStudio Attachable, but a public MCP may omit it. `import_attachment` fetches a file from a public web link and attaches it. The parent record must already exist. OpenAPI titles are type-neutral (`Upload`, `Attach`, `Import`). Each action has a short summary and a longer description for API developers. MCP tool text is separate, in `RecordingStudioAttachable::McpCopy`, and names only the tools that type has. `config.mcp_next_step(type, text)` appends one host-supplied next step, such as `then call image_section_add`. Core does not name that tool. The API description says what the action does, when to call it, each input and where the value comes from, the fields it returns, and the limits. `content_type`, `byte_size`, and the limits paragraph come from that recordable type's Attachable options (`allowed_content_types`, `max_file_size`, `max_file_count`, and `enabled_attachment_kinds`). A missing option uses the global config. A type with none of those options keeps the global default text (`image/*` and `application/pdf`, 25 MB, 20 files per batch). `image/*` does not include `image/svg+xml` unless that type is named. The text does not name another product's tools. `attach` and `import_attachment` link a file to the parent as a child attachment. On an image section that is a gallery image. On a file section that is a listed file. On a parent that holds one attachment, the host's rules decide whether a new file replaces the existing one or is refused.

A host gem can set title, summary, and description for one recordable type without changing other types or the generic summary and description strings (`CREATE_UPLOAD_SUMMARY`, `CREATE_UPLOAD_COPY`, `ATTACH_SUMMARY`, `ATTACH_COPY`, `IMPORT_ATTACHMENT_SUMMARY`, `IMPORT_ATTACHMENT_COPY`):

```ruby
RecordingStudioAttachable::Api.override_openapi(
  type: "RecordingStudioPresskits::PressKit",
  action: :import_attachment,
  title: "Press Kit - Import Attachment",
  summary: "Import an image onto this press kit from a web link.",
  description: "..."
)
```

`RecordingStudioAttachable::Api.openapi_for(type:, action:)` returns the merged hash for that type. Attachable registers that method as `openapi_for:` on each capability action, so Recording Studio API OpenAPI and the MCP catalog use the per-type copy. Leave the hook unset to keep the generic copy. Requires `recording_studio_api >= 1.1.0, < 2.0`.

`import_attachment` 200 and a single `attach` 200 use `RecordingStudioAttachable.attachment_payload`. The hash is `id`, `kind`, `name`, and `urls`. `urls.file` is always present when the viewer can see the file. `urls.file_url` is added in rails mode when a public host is known. `urls.signed_file_url` is added when that viewer can see the file and the blob is attached. Those responses do not include `signed_blob_id`, `signed_id`, or `upload`. `create_upload` 200 is the DirectUpload ticket: `signed_blob_id`, `upload.url`, `upload.headers`, `expires_at`.

```ruby
RecordingStudioAttachable.attachment_payload(attachment_recording, actor: viewer)
RecordingStudioAttachable.attachment_payload(attachment_recording, actor: viewer, url_mode: :direct)
```

`recording` is the attachment recording. `actor` is the viewer. `urls.file` follows `config.url_mode`, or `url_mode:` when you pass it. The value is nil when that viewer cannot view the attachment, including when the attachment or an ancestor below the root is trashed and the viewer is not an admin. In rails mode, `urls.file_url` is the same path as an absolute URL. The host comes from `config.public_url_host`, then the app's `default_url_options`. The key is omitted when no host is known. Direct mode leaves the payload as it is and does not add `urls.file_url`. `urls.signed_file_url` is `RecordingStudioAttachable::StorageUrl.for(blob)`: an absolute storage URL for the original bytes. MCP widgets and other cookieless clients should GET this URL. It does not use a session cookie. `urls.file` and `urls.file_url` still go through `attachments#file`, which requires a session. The signature is bucketed to the current UTC day (`UrlBucket.current`): the window starts at that day's UTC midnight, `expires_in` is 48 hours, and a URL issued during the day stays valid at least until the next UTC midnight. Disk, S3, and R2 share that window. The key is omitted when the viewer cannot see the file, or when there is no attached blob. Omit `rails_url:` and the helper uses the engine file route. Pass `rails_url:` when you already have that path. `attach` and `import_attachment` call this method. Do not build the hash by hand.

`create_upload` takes `rights_confirmed` (must be `true`) plus `filename`, `byte_size`, `checksum`, and `content_type`. The checksum is the base64 MD5 of the bytes. The response is `signed_blob_id`, `upload` (`url` and `headers`), and `expires_at`. PUT the bytes to `upload.url` with `upload.headers`. The signed id uses the `:attachable_upload` purpose and expires after `config.direct_upload_expires_in` (default 5 minutes). It is bound to the parent recording and the actor that asked for it. `attach` accepts it once, and only while the blob is still unattached. The file bytes are sniffed and must match the declared content type.

Browser and API `create_upload` both call `RecordingStudioAttachable::DirectUpload.prepare!(recording:, actor:, filename:, byte_size:, checksum:, content_type:)`. That method creates the Active Storage blob before the client PUT. It requires an actor. It refuses a content type the parent does not allow, a negative size, a file over `max_file_size`, and a pending queue at `config.pending_upload_limit`. A storage-limit refusal drops the blob.

A caller that cannot PUT uses `RecordingStudioAttachable.fetch_upload(recording:, actor:, url:, filename: nil, rights_confirmed:)` or `RecordingStudioAttachable.inline_upload(recording:, actor:, data:, filename:, rights_confirmed:)`. `rights_confirmed` must be `true`. Both authorize with the upload action (`:edit` through Accessible, plus `visible_to?` and owner availability) and return the same ticket. `fetch_upload` is the Ruby ticket helper. API and MCP `create_upload` do not take `url`. Call `import_attachment` for a public web link. `fetch_upload` downloads the HTTPS URL with `SafeRemoteFetch`, so `import_allowed_hosts`, port 443, private-address blocks, size, and content-type sniffing match import. `url` must be an absolute `https` address with a host. A local path, a `file` URL, an `http` URL, or an address with no host is rejected before any download. `inline_upload` accepts raw base64 or a base64 data URI. `config.inline_upload_max_bytes` defaults to 2 MB decoded and is never applied above the record's `max_file_size`. The blob is tagged like a direct upload, so pending cleanup and `accept!` treat it the same way. Storage capacity is checked again when the signed id is attached. The API and `<type>_create_upload` also accept an optional `file` object (`download_url`, `file_id`, and optional `mime_type` and `file_name`). `PreparedUpload.fetch` downloads `file.download_url` through the same `SafeRemoteFetch` path as `url`: HTTPS on port 443, public addresses, `import_allowed_hosts`, the size cap, and content-type sniffing. `mime_type` is only a hint. The bytes decide the stored type. `file_name` is the stored name, or `upload` when it is missing. `download_url` is a short-lived bearer address. It is not logged, stored on the blob, or returned in errors. Send only one of a direct upload, `data`, or `file`. A leftover `url` on `create_upload` is invalid input. A direct upload still sends `filename`, `byte_size`, `checksum`, and `content_type`. For a file the user attached in ChatGPT, use `file`. For a public web image, call `import_attachment`. For clients that can send bytes, use `data` plus `filename`. Do not put a local path in `data`. A non-empty `import_allowed_hosts` must include `files.oaiusercontent.com` or ChatGPT file fetches are refused.

Host gems that define their own upload tool can reuse those three field descriptions.

```ruby
RecordingStudioAttachable::McpCopy.upload_source_fields
```

The hash has JSON Schema properties for `url`, `data`, and `filename`. Merge it into a host tool's input schema when that tool still needs those fields. Attachable `create_upload` does not take `url`. The `data` description includes the current inline size limit. `url` describes a public https web address for `import_attachment`. `RecordingStudioAttachable::McpCopy.rights_confirmed_field` is the required boolean. Its description tells the client to ask the user `Do you confirm you have the right to upload this image or file?` and to send true only if they say yes. `RecordingStudioAttachable::McpCopy.upload_file_field` is the JSON Schema object for `file`. When `file` has no `download_url`, ChatGPT clients get a specific invalid-input message that tells them to send a web link instead. Attachable's action context does not currently expose MCP `clientInfo`, so that message is used for a `file` object without `download_url` unless a client name is present and is not ChatGPT. `RecordingStudioAttachable::McpCopy::FILE_PARAMS` is `["file"]`, and `FILE_PARAMS_KEY` is `openai/fileParams`. Recording Studio MCP 0.48 does not store per-tool `_meta`, so `<type>_create_upload` does not emit that marker yet.

`config.pending_upload_limit` (default 20) caps unattached uploads this gem issued for that actor on that root. `image/*` does not allow `image/svg+xml`. Name `image/svg+xml` in the allow list when a host wants SVG. File responses stream the bytes. PNG, JPEG, GIF, WebP, and PDF can be inline. Anything else is downloaded. Responses send `Content-Security-Policy: sandbox` and `X-Content-Type-Options: nosniff`.

Request logs filter `signed_blob_id`, `checksum`, `data`, and `download_url`. This gem does not write the upload URL into a log line. The Recording Studio API request log stores allowlisted request params, not the response body.

The disk service builds that URL from the current request host. This gem includes `ActiveStorage::SetCurrent` on `RecordingStudioApi::ApiController` and `RecordingStudioMcp::McpController` so the host is set. An S3 service returns a presigned URL and does not use the app host.

`attach` takes one file (`signed_blob_id`, and optional `name`, `description`, `caption`, `credit`, `alt_text`) or `attachments` as a list of those objects. The response is the new child attachment (`id`, `kind`, `name`, `urls.file`, `urls.signed_file_url`) or `{ attachments: [...] }` for a list. `kind` is `image` when the content type starts with `image/`, and `file` otherwise. `urls.file` is the delivery URL for the original file. The default `rails` mode returns the engine file path. `urls.file_url` is that path as an absolute URL when a public host is known. `direct` mode returns the blob direct URL and does not add `urls.file_url`. `urls.signed_file_url` is the session-free storage URL described above. `file`, `download`, and `preview` use the same authorization as other attachment reads: the role check, then `attachable_available_for?`. A trashed attachment, or an attachment under a trashed ancestor below the root, returns 404 unless the user has admin on the parent. The default batch cap is `config.max_file_count` (20).

`import_attachment` takes `url`, required `rights_confirmed: true`, and optional `name` and `description`. An empty `config.import_allowed_hosts` allows any public HTTPS host. A non-empty list allows only those hosts. `config.import_allowed_hosts = :none` turns imports off. Localhost, names ending in `.internal`, `.local`, or `.localhost`, and cloud metadata endpoints are blocked even when listed. Private, loopback, link-local, and other non-public addresses are rejected, including unusual IPv4 literals (decimal, hex, octal, short form), IPv6 bracket, IPv4-mapped, and IPv4-compatible hosts, and a public name that resolves to a private address. `SafeRemoteFetch` pins the public IP and does not use an environment HTTP proxy (`HTTPS_PROXY` and similar). The request authorizes through Accessible, returns the Active Record connection to the pool, fetches, then records. The fetch does not run inside a transaction. The stored type comes from the downloaded bytes and the filename when the response type is generic or disagrees with the bytes. `image/*` still excludes `image/svg+xml` unless that type is named.

A fake, expired, or tampered `signed_blob_id` on attach (API, MCP, and the browser attach flow) returns `signed_blob_id is invalid or expired. Prepare an upload first and use the signed_blob_id it returns.` Uploaded bytes that fail the Active Storage checksum return `The uploaded bytes do not match the checksum. Prepare an upload and PUT the exact file again.`

Validation failures are `422` `invalid_input`. A caller without the upload role is `403`.

Browser clients that PUT straight to S3 need a CORS rule on the bucket. Allow `PUT` from the app origin, and allow the headers `Content-Type`, `Content-MD5`, and `Content-Disposition`. A server or other non-browser client sends those headers itself and does not need the CORS rule.

`create_upload` leaves an Active Storage blob before the client finishes the PUT. `PurgeUnattachedBlobsJob` deletes unattached blobs this gem tagged, older than `config.unattached_blob_ttl` (default 24 hours). It does nothing until `config.purge_unattached_blobs` is true. Other gems' unattached blobs stay. Schedule the job at least that often. With Solid Queue:

```yaml
# config/recurring.yml
purge_unattached_attachment_blobs:
  class: RecordingStudioAttachable::PurgeUnattachedBlobsJob
  schedule: every day at 3am
```

Or enqueue it from the host's own scheduler:

```ruby
RecordingStudioAttachable::PurgeUnattachedBlobsJob.perform_later
```

Trash and restore leave the file attached, so the total stays the same. Permanent deletion is `Recording#destroy!`. `RemoveAttachment` uses that when the recording has no Trashable hook. Trashable purge uses that after the recording is already trashed. Destroy detaches the file rows for the current attachment and earlier snapshots on that recording, then purges a blob that no other attachment still references. The total drops when those file rows are gone.

Destroying any recording also hard-destroys its attachment child recordings, including trashed ones, before Recording Studio's `child_recordings` restrict check. `Recording#destroy!` does not destroy the recordable (`delegated_type` is a `belongs_to` with no `dependent` option). Attachment snapshots are immutable, so `destroy!` on the snapshot raises. After the child recordings are gone, each snapshot that no remaining recording references has its file released and the row deleted. The blob is purged when no remaining file points at it. A snapshot another recording still uses is kept, file included. One notification, `destroy_children.recording_studio_attachable`, reports the parent recording id and how many attachment children were destroyed. No attachment event is written.

When browser-side image preprocessing is enabled, the gem's built-in direct-upload surfaces resize oversized JPEG, PNG, and WebP files before `DirectUpload` sends them to Active Storage. That includes the main upload page, the bundled attachment-image picker, and attachment file replacements on the revision screen. This is a best-effort optimization layer, not a security boundary: server-side content-type and byte-size validation still runs on the final uploaded blob. GIF, SVG, HEIC/HEIF, and other unsupported image types are uploaded unchanged.

For delivery, the engine uses a stable set of named image variants: `square_small`, `square_med`, `square_large`, `small`, `med`, `large`, and `xlarge`. Those copies are WebP. The uploaded original stays in its uploaded format, and the download route sends that original. A still GIF becomes WebP. An animated GIF becomes animated WebP and keeps its frames, timing, and loop. A square copy crops every frame the same way. Host apps can override the transformation sizes or the format through `config.image_variants` while keeping those public names stable across engine views and integrations. A size-only override keeps WebP.

After an image attachment is committed, and again when that attachment's file is replaced, `PreprocessVariantsJob` processes `config.preprocessed_variants` so those sizes exist before a browser asks for them. Creating an attachment enqueues the job once. Replacing the file enqueues it once. The default is `small`, `med`, and `large`, plus every host-added custom name in `config.image_variants` (for example `:poster`). Other gem defaults such as `square_med` or `xlarge` are not auto-included. Assigning `preprocessed_variants` replaces that default with an exact list. The job skips non-image and unvariable files, and it skips an image over the pixel cap. That cap check may read the file. The same check runs when a missing named size is built.

Whether variants are allowed on a request reads stored width and height only. It does not download the file, and the answer is remembered on that attachment. When width or height is missing, variants stay allowed and `MeasureImageJob` analyzes the blob. A PNG, GIF, or JPEG size that is not in metadata comes from a ranged read of the first megabyte.

Images already stored without width or height can be measured with:

```
bin/rails recording_studio_attachable:backfill_image_dimensions
```

The task analyzes each image blob that is missing width or height, then enqueues `PreprocessVariantsJob` for the attachment that holds the file. It reads those files while it measures them.

Images stored before the default copies became WebP can be given those copies with:

```
bin/rails recording_studio_attachable:backfill_image_variants
```

The task enqueues `PreprocessVariantsJob` for every stored image attachment. The job builds `config.preprocessed_variants`, which defaults to `small`, `med`, and `large`. It does not change the original file. A copy that already matches the current transformations is left alone. Other named copies, such as `square_large`, are built on the first preview request. Older copies from the previous transformations stay in storage.

A preview request in `:rails` mode redirects to the stored file when that named size already has a variant record. Authorization still runs first. The parent chain loads in one query, and the stored variant loads in one query after that. The redirect does not download the original, and it does not ask storage whether the object is there: the variant record is the proof. The redirect target is the storage URL, the same kind of URL a blob redirect uses. A named size with no variant record is built and sent by the app. A failed build removes the record, logs the error, and raises. The original file stays where it is. Blob rows and stored files are not deleted or moved. `PreprocessVariantsJob` still rebuilds a size whose file is missing.

### URL modes

`config.url_mode` chooses how delivery URLs are built:

| Mode | Behaviour |
| --- | --- |
| `:rails` (default) | Authorized engine paths (`attachments/:id/file`, `attachments/:id/preview/:variant_name`). Unchanged from earlier releases. |
| `:direct` | Public `https://<direct_url_host>/<blob key>` links. No expiry, no presigning. Requires `config.direct_url_host`. |

Per-call override on the attachment:

```ruby
attachment.original_url(mode: :direct, rails_url: file_path)
attachment.url_for_variant(:med, mode: :direct, rails_url: preview_path)
```

`rails_url:` is required in `:rails` mode. In `:direct` mode it is the fallback when a named variant is not processed yet. The gem returns that authorized Rails preview path and enqueues preprocessing, rather than pointing at the original's direct URL (which would be the wrong size). For a processed resize, direct mode always uses the variant record's image blob key, never the original blob key. Studio image tags use `PreviewCache.stable_url` when the viewer may view the attachment and that size is already processed. In `:rails` mode that is a day-bucketed storage URL. In `:direct` mode with `direct_url_host` set, it is `https://<direct_url_host>/<variant blob key>`. Otherwise they keep the Rails preview path. Saved editor URLs stay on the preview path.

`RecordingStudioAttachable.direct_urls_available?` is true when `config.direct_url_host` is present. Call it before `original_url(mode: :direct)`, `url_for_variant(name, mode: :direct)`, or `attachment_payload(..., url_mode: :direct)`. A missing host raises `RecordingStudioAttachable::ConfigurationError`. That class inherits `RecordingStudioAttachable::Error`. Rescue `RecordingStudioAttachable::Error`, or use the predicate. `ArgumentError` does not cover a missing host. API `attach` and `import_attachment` turn that error into HTTP 422 with code `configuration_error` and the same message. A direct Ruby call still raises.

### Stored variant URLs

```ruby
RecordingStudioAttachable.stored_variant_urls(recordings, variant_name, authorized:)
# => { recording => "https://..." or nil }

RecordingStudioAttachable.stored_variant_url(recording, variant_name, authorized:)
# => "https://..." or nil

RecordingStudioAttachable.stored_variant_urls(recordings, :med, authorized: true)
```

`recordings` is one attachment recording or a list. `variant_name` is a configured image variant (`:med`, `:square_small`, and the rest of `image_variants`). `authorized:` must be exactly `true`. Any other value returns nil for every recording and does not sign.

A processed variant returns the same URL the preview redirect uses (`PreviewCache.stable_url`). In `:rails` mode that is a day-bucketed storage URL through `UrlBucket` and `StorageUrl`. Disk, S3, and R2 share that helper. In `:direct` mode with `direct_url_host` set, the URL is `DirectUrl.build` for the variant blob key. `:direct` without a host still uses `StorageUrl`. An unprocessed variant, a file that is not a variable image, or an unknown name returns nil. Fall back to the preview route (`authorized_attachment_preview_path`).

The list is one query: the attachment, the file, the blob, the variant records, and the variant image blobs. Recordings that already have those associations loaded are not queried again. Call it once for a grid, list, picker, or collection. `prepare_stored_variant_urls` is the view wrapper that does that, then `stored_attachment_variant_url` reads the memo. Studio templates use those two and keep `authorized_attachment_preview_path` when the memo is nil.

```ruby
prepare_stored_variant_urls(recordings, :med)
prepare_stored_variant_urls(recordings, :med, scope: press_kit_recording)
```

`scope:` is optional. Omit it and each distinct child owner is authorized on its own. That is the existing path.

Pass a parent recording when a host or addon renders one parent with many child owners. A press kit with a cover, image sections, quotes, and podcasts is one example. The viewer is then authorized once for that parent. Each attachment still has to sit under the parent. A child owner still needs `:attachable`. Trash on the attachment or on a section under the parent still hides the file from a viewer who is not an admin. A child `attachable_available_for?` hook can still deny that child. The parent itself does not need `:attachable`.

Pass `scope:` only when the child owners share the parent's permission boundary. After `prepare_stored_variant_urls`, `stored_attachment_variant_url` reads the memo and does not authorize again. Direct file, attachment, and preview endpoints ignore `scope:` and keep their own checks.

These URLs are bearer links. In `:rails` mode the signature lasts until the start of the current UTC day plus 48 hours, and the same URL is returned for the rest of that UTC day. In `:direct` mode with `direct_url_host` set, the URL is the unsigned host URL and does not expire. Anyone who has the URL can fetch the bytes. Storage does not check the viewer again. Pass `authorized: true` only after this viewer is allowed to view the attachment, the same check as the preview route: `Authorization.allowed?` for `:view`, including trash, the role, and `attachable_available_for?`. The studio views run that check. They do not sign when there is no request actor.

Do not store the result. `authorized_attachment_inline_variant_urls` and the picker `variant_urls` (`small`, `medium`, `large`, and TipTap `src` / `smallSrc` / `mediumSrc` / `largeSrc` / `originalSrc`) stay on the preview path so a saved document does not keep an expiring bearer link. The picker thumbnail, and the grid, list, show, and collection pictures, use the storage URL when this method returns one.

Disk needs `ActiveStorage::Current.url_options` when the result is a signed storage URL. A normal request sets that. When `config.url_mode` is `:direct` and `config.direct_url_host` is set, this method returns the unsigned host URL and does not need those Disk options.

### Attachment image picker

The gem ships with a reusable image picker for browser-driven surfaces such as inline editors, chat composers, and custom attachment chips. Render `FlatPack::Modal` and, inside it, `FlatPack::Picker` (`modal: false`, `variant: :flush`) from `recording_studio_attachable/attachment_image_pickers/modal`. Pass `picker_url:` as `recording_attachment_picker_path(recording)`.

That endpoint always returns images for the parent recording, in Flatpack's remote shape:

```json
{ "items": [], "pagination": { "current_page": 1, "total_pages": 1, "next_page": null } }
```

`next_page` is the next page number, or `null`. A new search replaces the list. The next page is appended. Each item is an image card. `payload` is the attachment object.

The bundled `recording-studio-attachable--attachment-image-picker` Stimulus controller keeps direct upload, progress, preprocessing, storage errors, and registered provider buttons. Provider buttons render in the picker toolbar. A failed remote load shows the picker `error` slot. The next search or scroll tries again. Choosing images still dispatches `recording-studio-attachable--attachment-image-picker:selected`. `event.detail.attachment` is that item's `payload`. `recording-studio-inline-picker` still opens the modal and inserts the image into the editor.

Pass `attachable_picker_js_i18n` on the controller element. Status text, a blocked sign-in popup, and a failed upload then follow `recording_studio.attachable` keys. Without that attribute the controller uses its English fallbacks. Count and filename status lines are whole templates (`picker.added.one`, `picker.added.other`, `picker.uploading_name`, `picker.uploading_of_name`, `picker.uploaded_name`) so a locale can change word order.

English copy ships in `config/locales`. A host adds other locales in its own app. The gem does not depend on `recording_studio_internationalization`. `LocalesTest` fails when an English leaf has no caller in `app/`, `lib/`, or the dummy host. A plural parent and an interpolated prefix such as `file_facts.types` count as callers. Script strings are the keys in `attachable_picker_js_i18n`, `attachable_upload_js_i18n`, `attachable_revision_js_i18n`, and `attachable_tiptap_js_i18n`, read with `i18nText` or `i18nFormat`.

The file button partial passes `attachable_revision_js_i18n` on the replacement-upload controller. A ready file uses `revision.name_is_ready` (`%{name} is ready.`).

The TipTap image addon loads when an editor opens. Pin `recording_studio_attachable/tiptap/attachment_image_addon` with `preload: false`. Do not import that file from `application.js`. Delete that import if it is already there. Pass `import:` on the addon hash. `name: :attachment_image` matches `registerTiptapAddon`.

The addon reads `attachable_tiptap_js_i18n` from its options. The toolbar and the image controls then follow `recording_studio.attachable.tiptap`. Image size tooltips use `tiptap.image_size` (`%{size} image size`) with `tiptap.sizes.small`, `tiptap.sizes.medium`, and `tiptap.sizes.large`. Without that hash the addon stays English. A custom `options.label` still replaces Insert image.

A host that copied Flatpack's TipTap pins into `config/importmap.rb` should replace those lines with the pins from Flatpack v0.5.42. Those pins append `?deps=` so esm.sh builds each extension against Flatpack's TipTap version.

```erb
addons: [{ name: :attachment_image, import: "recording_studio_attachable/tiptap/attachment_image_addon", options: { i18n: attachable_tiptap_js_i18n } }]
```

```erb
<div
  data-controller="chat-demo recording-studio-attachable--attachment-image-picker"
  data-action="recording-studio-attachable--attachment-image-picker:selected->chat-demo#attachmentSelected"
  data-recording-studio-attachable--attachment-image-picker-upload-url-value="<%= recording_studio_attachable.recording_attachments_path(@recording) %>"
  data-recording-studio-attachable--attachment-image-picker-direct-upload-url-value="<%= recording_studio_attachable.recording_direct_uploads_path(@recording) %>"
  data-recording-studio-attachable--attachment-image-picker-i18n-value="<%= ERB::Util.html_escape(attachable_picker_js_i18n.to_json) %>">
  <%= render "recording_studio_attachable/attachment_image_pickers/modal",
    modal_id: "chat-images",
    modal_title: "Add images",
    recording: @recording,
    picker_url: recording_studio_attachable.recording_attachment_picker_path(@recording),
    empty_state_text: "No images yet." %>
</div>
```

```js
async attachmentSelected(event) {
  const { attachment } = event.detail || {}
  if (!attachment) return

  await this.persistAttachment(attachment.id)
  this.renderAttachmentChip({
    id: attachment.id,
    name: attachment.name,
    thumbnailUrl: attachment.thumbnail_url,
    fileUrl: attachment.insert_url,
    showPath: attachment.show_path
  })
}
```

The selection payload includes `id`, `name`, `thumbnail_url`, `insert_url`, `variant_urls`, `alt`, and `show_path`. If you are integrating with the FlatPack rich-text editor, the same controller can also listen for the toolbar event and insert the chosen image directly into Tiptap. For non-editor flows, prefer the event-driven integration so your app stays responsible for what happens after selection.

### Upload provider addons

Addon gems can register extra upload sources for the upload page without replacing the core direct-upload flow. The button registration API is the discovery layer, and providers can now choose one of three launch strategies:

- `:link` for normal navigation
- `:modal_page` for a provider-owned page rendered inside the shared upload-page modal
- `:client_picker` for browser-native or SDK-driven pickers launched directly from the upload page

The public import services remain the provider integration layer.

```ruby
RecordingStudioAttachable.configure do |config|
  config.register_upload_provider(
    :my_cloud,
    label: "My Cloud",
    icon: "cloud",
    strategy: :client_picker,
    launcher: "my_cloud",
    launcher_module: "my_cloud/picker_launcher",
    bootstrap_url: ->(route_helpers:, recording:) do
      route_helpers.my_cloud.recording_bootstrap_path(recording, format: :json)
    end,
    import_url: ->(route_helpers:, recording:) do
      route_helpers.my_cloud.recording_imports_path(recording, format: :json)
    end,
    allowed_payload_keys: %w[id],
    remote_importer: lambda do |parent_recording:, attachments:, actor: nil, impersonator: nil, **|
      RecordingStudioAttachable::Services::ImportRemoteFiles.call(
        parent_recording: parent_recording,
        provider_key: :my_cloud,
        actor: actor,
        impersonator: impersonator,
        payloads: attachments.map { |payload|
          {
            download: -> { { io: downloaded_io, filename: "file.bin", content_type: "application/octet-stream" } },
            filename: payload.dig(:provider_payload, "id"),
            metadata: { external_id: payload.dig(:provider_payload, "id") }
          }
        }
      )
    end,
    connect: ->(recording:, context:) {
      {
        url: "/my_cloud/connect",
        method: "post",
        fields: { authenticity_token: context.provider_csrf_token },
        fallback_url: "/my_cloud/connect"
      }
    },
    reconnect_error: ->(error) { error.is_a?(RecordingStudioAttachable::ReconnectRequired) }
  )
end
```

Each provider registration supports:

- `key`: stable provider identifier
- `label`: button text shown on the upload page
- `strategy`: `:link`, `:modal_page`, or `:client_picker`
- `url`: string or callable for `:link`
- `bootstrap_url`: JSON bootstrap endpoint for `:client_picker`
- `import_url`: shared import endpoint for `:client_picker`
- `launcher`: browser launcher name for `:client_picker`
- `launcher_module`: importmap module the upload page pins when the provider is shown
- `allowed_payload_keys`: keys kept from browser `provider_payload`
- `remote_importer`: callable hook that materializes queued remote selections into attachments through the shared Attachable result contract. It is called with keyword arguments only: `parent_recording:`, `attachments:`, `actor:`, `impersonator:`, and `context:`.
- `connect`: callable receiving keyword arguments only (`recording:`, `context:`) and returning `{ url, method, fields, fallback_url }`
- `reconnect_error`: callable `(error) -> bool` mapped by the shared import path, in addition to `RecordingStudioAttachable::ReconnectRequired`
- `modal_title`: optional modal heading for `:modal_page`
- `icon`, `style`, `size`, `target`: FlatPack button options
- `visible`: optional callable receiving `view_context:` and `recording:`

The `remote_importer` hook is the public cloud-provider API. It receives keyword arguments only:

- `parent_recording:`
- `attachments:`: normalized remote selections from the shared upload queue
- `actor:`
- `impersonator:`
- `context:`: the request/controller context for session-backed provider auth

It must return the same `RecordingStudioAttachable::Services::BaseService::Result` shape used by the gem's other service APIs.

For `:modal_page`, the upload page opens the provider URL inside a shared FlatPack modal. The engine appends `embed=modal`, `provider_key`, and `provider_modal_id` to the provider URL so addon-owned screens can adapt their layout and communicate back to the upload page.

For modal-page providers, the shared browser contract is:

- the upload page opens the provider URL in an iframe modal
- addon screens can complete auth in a popup and post a `provider-auth-complete` message back to the upload page
- addon screens can post a `provider-import-complete` message with a `redirectPath` when the import succeeds

For `:client_picker`, the upload page stays in place and calls a registered browser launcher. Prefetch loads picker config only. A click opens connect (generic `{ url, method, fields, fallback_url }`) or the vendor picker. After auth completes, the cached bootstrap is dropped and fetched again. Selections post to `recording_attachment_imports_path(recording)`. A `403` or `422` bootstrap disables the provider button after a click; prefetch failures stay quiet.

Client-picker launchers are registered in JavaScript:

```js
import { registerUploadProviderLauncher } from "recording_studio_attachable/provider_launchers"

registerUploadProviderLauncher("my_cloud", {
  forget(bootstrapUrl) {
    // drop the cached bootstrap so relaunch after auth sees a connected session
  },
  prefetch({ controller, bootstrapUrl }) {
    return controller.fetchProviderBootstrap(bootstrapUrl)
  },
  async launch({ controller, providerKey, bootstrapUrl, gesture }) {
    const bootstrap = await controller.fetchProviderBootstrap(bootstrapUrl)
    // open auth popup or vendor picker inside the click when gesture is true
    controller.addProviderSelections(providerKey, [{ id: "file-1" }])
  }
})
```

The upload page then posts the whole batch to `recording_attachment_imports_path(recording)`. Recording Studio Attachable owns the queue UI, retries, response handling, and redirect behavior; the provider only implements `remote_importer`.

In your provider controller or service, hand the gem an IO object plus the declared content type. The declared type is stored, the bytes are sniffed, and a mismatch is rejected. The gem then enforces attachable validations and creates the child recording:

```ruby
result = RecordingStudioAttachable::Services::ImportAttachment.call(
  parent_recording: recording,
  io: downloaded_file,
  filename: remote_file.name,
  content_type: remote_file.mime_type,
  actor: Current.actor,
  impersonator: Current.impersonator,
  name: remote_file.title,
  description: "Imported from My Cloud",
  source: "my_cloud",
  metadata: {
    provider: "my_cloud",
    external_id: remote_file.id,
    external_url: remote_file.url
  }
)

if result.success?
  attachment_recording = result.value
else
  Rails.logger.warn(result.error)
end
```

If your provider flow is browser-driven and you want an HTTP handoff endpoint instead of calling the service directly, the engine now exposes `recording_attachment_imports_path(recording)`. Post either uploaded files or signed blob ids to that endpoint and the engine will route the batch through the correct import/finalize service for you. This endpoint uses the host app's current actor and stamps provider provenance from the registered `provider_key`.

Multipart file imports:

```ruby
post recording_studio_attachable.recording_attachment_imports_path(recording), params: {
  attachment_import: {
    provider_key: "my_cloud",
    attachments: [
      {
        file: downloaded_file,
        name: remote_file.title,
        description: "Imported from My Cloud"
      }
    ]
  }
}
```

Signed blob finalization with provider metadata. The blob comes from this gem's direct-upload route:

```ruby
post recording_studio_attachable.recording_attachment_imports_path(recording), params: {
  attachment_import: {
    provider_key: "my_cloud",
    attachments: [
      {
        signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(blob),
        name: remote_file.title,
        metadata: {
          external_id: remote_file.id,
          external_url: remote_file.url
        }
      }
    ]
  }
}, as: :json
```

For batched provider imports, use `RecordingStudioAttachable::Services::ImportAttachments.call(...)` with an `attachments:` array of hashes using the same keys.

If you are working in trusted internal app code and only want the created recording, the attachable recording also exposes convenience methods:

- `recording.import_attachment(...)`
- `recording.import_attachments(...)`

### Cloud upload adapters

Provider gems are optional. This gem has no runtime dependency on them. Hosts that still need Google Drive or Dropbox add `recording_studio_google_drive >= 0.4.0` / `recording_studio_dropbox >= 0.3.0`. Core owns the upload-provider registry, keyed adapter routes, `ProviderController`, generic connect JSON, the shared `attachments/imports` endpoint, `ImportRemoteFiles`, and a shared HTTPS fetch.

A provider gem mounts with:

```ruby
ActiveSupport.on_load(:recording_studio_attachable) do
  RecordingStudioAttachable.register_adapter_routes(:my_cloud) do
    mount MyCloud::Engine, at: "/my_cloud", as: :my_cloud
  end
end
```

Provider controllers inherit `RecordingStudioAttachable::ProviderController` and set `self.upload_provider_key = :my_cloud`. Call `authorize_provider_upload!` on connect, browse, and import actions. That helper loads the parent recording and authorizes the `:upload` action with that recording's attachable capability options. A caller without upload access cannot start a provider flow. Pin the gem's launcher, and import helpers from `recording_studio_attachable/provider_launchers` (`loadScript`, `createBootstrapCache`, `providerNeedsAuth`, `openProviderAuth`, `csrfToken`).

Bootstrap JSON is provider-neutral:

```json
{
  "provider_key": "my_cloud",
  "launcher": "my_cloud",
  "import_url": "/my_cloud/imports",
  "needs_auth": true,
  "reconnect": false,
  "connect": {
    "url": "/my_cloud/connect",
    "method": "post",
    "fields": { "authenticity_token": "..." },
    "fallback_url": "/my_cloud/connect"
  }
}
```

The `providers/_remote_file_browser` partial takes:

- `provider_label`, `recording`
- `reconnect`, `show_connect`, `auto_submit`, `connect_url`, `connect_method`, `connect_fields`
- `entries` or `files`: `kind: :file|:folder`; folders need `open_url`; files need `id`, `name`, `content_type`
- `current_path`, `parent_url`, `path` (hidden on the search and import forms)
- `query`, `search_url`, `import_url`, `disconnect_url`, `next_page_url`
- `flow_params`

File and folder rows are one plain list. A file row is a checkbox named `file_ids[]` (the id is unique per row because the name repeats). A folder row is a link to `open_url`.

Files are always **copied** into Active Storage. There are no linked attachments.

#### Adding another provider

1. Ship an isolated engine in the provider gem (controllers inherit `ProviderController`).
2. Register routes with `RecordingStudioAttachable.register_adapter_routes(:your_key) { mount Your::Engine, at: "/your_key", as: :your_key }`. A second registration for the same key raises.
3. Call `register_upload_provider` with the contract above (`strategy: :client_picker`, `remote_importer`, `connect`, `allowed_payload_keys`).
4. Hand `ImportRemoteFiles` payloads `{ download: -> { io:, filename:, content_type: }, filename:, content_type:, byte_size:, name:, description:, metadata: { external_id:, external_url: } }`, or resolve a `RecordingStudioAttachable::RemoteFile` and fetch with `SafeRemoteFetch.call(..., max_bytes: configuration.max_file_size)` for URL fetches.
5. Register a launcher with `registerUploadProviderLauncher("your_key", …)`. Pin that module from the provider gem. The upload page imports it only when the provider is shown.

Do not add a second registry. Do not special-case the new provider in core config, routes, or JS.

Each import payload supports:

- `io`: readable IO object for the provider file
- `filename`: original filename to store in Active Storage
- `content_type`: declared MIME type. The stored type comes from the bytes and the filename when this value is generic or disagrees with the bytes, then the allow list runs
- `name`, `description`: optional attachment metadata overrides
- `actor`, `impersonator`: optional audit actors
- `source`: metadata source label stored on the recording event, defaults to `provider_import`; use this only in trusted direct service calls
- `metadata`: extra event metadata merged into the attachment upload event

The HTTP endpoint accepts a single `attachment_import` envelope plus either:

- `file`: a multipart uploaded file that the engine should import into Active Storage
- `signed_blob_id`: a signed id from this gem's direct-upload route (`purpose: :attachable_upload`), bound to this recording and actor

The HTTP endpoint does not accept caller-controlled `source` or `service_name` values. Provider provenance is derived from the registered `provider_key`.

### Per-recordable overrides

Capability options passed to `RecordingStudio::Capabilities::Attachable.to(...)` override the global defaults for that recordable type.

The most important per-recordable options are:

- `allowed_content_types`
- `max_file_size`
- `max_file_count` for a single upload or import batch, not the total lifetime attachment count on a recording
- `enabled_attachment_kinds`
- `auth_roles`
- `authorize_with`
- `slots` for named places on that recordable

### Slots

`slots:` is a hash of slot name to limits. A slot inherits the options on `Attachable.to` and the global config. A key on the slot replaces the inherited value. `cardinality` defaults to `:many`. `:one` keeps a single active file: a later upload or import replaces that file and keeps the recording id, the revision history, and the slot. A batch of more than one file into a `:one` slot is refused. `:many` adds another active file. `max_file_count` is still the cap for one batch, not the number of files the slot may hold over time.

```ruby
include RecordingStudio::Capabilities::Attachable.to(
  allowed_content_types: ["image/*", "application/pdf"],
  max_file_size: 25.megabytes,
  slots: {
    avatar: {
      cardinality: :one,
      allowed_content_types: %w[image/png image/jpeg image/webp],
      max_file_size: 5.megabytes
    },
    background: {
      cardinality: :one,
      allowed_content_types: %w[image/png image/jpeg image/webp],
      max_file_size: 10.megabytes
    },
    gallery: { cardinality: :many, max_file_count: 10 }
  }
)
```

Slot names are letters, digits, `_`, and `-`, and they start with a letter. A blank name or a cardinality other than `:one` or `:many` is refused when the recordable is declared.

A parent with `slots:` requires a declared slot on upload, import, attach, and list. Omitting `slot` is refused, so a caller cannot skip a tighter type or size limit. A parent without `slots:` rejects any slot. Existing untyped attachments stay `slot: nil`.

```ruby
recording.attachment(slot: :avatar)          # the active file, or nil; one lookup, no COUNT
recording.attachments(slot: :gallery)        # active files in that slot
recording.images(slot: :gallery)
recording.files(slot: :gallery)
recording.has_attachments?(slot: :avatar)
```

A blank `slot:` on those reads does not filter. `attachment` always names a slot.

Trash does not occupy a `:one` slot, so a new upload creates a new attachment. Restoring a trashed file into a `:one` slot that already has an active file is refused until that file is removed.

The file button takes the same name. Give each button its own turbo frame so a replace refreshes that slot:

```erb
<%= turbo_frame_tag "profile-avatar" do %>
  <%= render_attachment_file_button(@recording, return_to: profile_path, target: "profile-avatar", presentation: :modal, slot: :avatar) %>
<% end %>
```

The upload modal id is `attachable-upload-modal-<recording id>` and, when a slot is set, `-<slot>`. Direct upload, import, removal, and the library accept `slot` as a query parameter. The direct-upload blob stores the slot, and attach checks it again.

API and MCP `create_upload`, `attach`, `import_attachment`, and `list_attachments` take `slot`. Send it when the record declares slots. `list_attachments` returns the active files, limited to that slot when slots are declared. A response includes `slot` only when the file has one.

## Helpers and queries

The engine exposes a small set of route helpers that host apps typically use directly:

- `recording_attachments_path(recording, scope: :direct, kind: :all)` for the library page
- `recording_attachment_upload_path(recording)` for the dedicated upload screen
- `recording_attachment_picker_path(recording)` for the image-picker JSON endpoint
- `recording_attachment_imports_path(recording)` for browser-driven multipart or signed-blob import handoff
- `attachment_path(attachment_recording)` for the attachment detail page
- `download_attachment_path(attachment_recording)` for authorized file downloads

### File list

`attachable_file_list` renders `RecordingStudioAttachable::FileListComponent` from a host view or from another component. The helper is already on the view and on `ViewComponent::Base`. Links use the mounted engine routes.

```erb
<%= attachable_file_list(@recording, return_to: page_path(@page)) %>

<%= attachable_file_list(
      @recording,
      kind: :images,
      view: :grid,
      actions: %i[open download],
      per_page: 12,
      return_to: page_path(@page),
      empty: "Nothing here yet"
    ) %>
```

`kind:` is passed to `recording.attachments`. Leave `per_page:` unset and the list uses the library default of 24. `view:` is `:list` (Flatpack table) or `:grid` (the library card grid). `actions:` defaults to open, download, and remove. Open links to the file. Download and remove are shown only when `RecordingStudioAttachable::Authorization` allows `:download` and `:remove` for `current_attachable_actor`. A viewer who cannot `:view` the recording gets no rows. Pass `empty:` or the `empty` slot for that case.

Links come from the mounted engine (`recording_studio_attachable`) when that helper exists, and from `RecordingStudioAttachable::Engine.routes.url_helpers` otherwise. Remove posts to the existing destroy route. `Services::RemoveAttachment` trashes the file when Trashable is on that recording and destroys the recording otherwise. Trashable is only needed for restore.

The component calls `prepare_stored_variant_urls` once for the page of rows. Each thumbnail uses `stored_attachment_variant_url` and falls back to `authorized_attachment_preview_path`.

The library pages still render `_list` and `_grid`. Those partials and the component share that markup.

For parent-recording lookups outside the UI, use `RecordingStudioAttachable::Queries::WithAttachments` to filter a `RecordingStudio::Recording` scope down to records that currently have attachments:

```ruby
recordings_with_images = RecordingStudioAttachable::Queries::WithAttachments.new(
  scope: RecordingStudio::Recording.all,
  recordable_type: "Page",
  kind: :images
).call

Page.where(id: recordings_with_images.select(:recordable_id))
```

The query accepts `scope:`, `kind:`, `recordable_type:`, and `include_trashed:`. `kind:` accepts `:image`, `:images`, `:file`, `:files`, or `:all`.

## Delivery

Attachment previews, editor insert URLs, and downloads default to engine-owned endpoints so each request stays behind the gem's authorization checks. With `config.url_mode = :rails` (the default), host apps should link to the engine paths returned by the gem instead of generating raw Active Storage blob URLs.

With `config.url_mode = :direct` and `config.direct_url_host` set, helpers and `Attachment#original_url` / `#url_for_variant` return public custom-domain URLs for blob keys. Stored variant URLs and a ready `attachments#preview` redirect use the same host URL for the variant blob key. Downloads and other engine actions that stream bytes still use the authorized Rails endpoints. `urls.signed_file_url` stays a signed storage URL.

A ready preview redirects to the stored file and does not download it. The parent chain is one query and the stored variant is one query, after authorization. Ancestor recordables load with that chain only when a host `authorize_with` or `attachable_available_for?` will read them. Accessible still loads its own ancestors for the role check. `RecordingStudioAccessible::Authorization.allowed?` takes `actor:`, `recording:`, and `role:` only, so this gem cannot pass the chain it already loaded. In `:rails` mode the signed storage URL is the same for the whole UTC day, so a reload receives the same `Location` and the browser can cache it. In `:direct` mode with `direct_url_host` set, that `Location` is `https://<direct_url_host>/<variant blob key>`. Nothing is stored in `Rails.cache`. The signature window is `UrlBucket.current`: `bucket_start = Time.now.utc.beginning_of_day` (00:00 UTC), presigner time (`X-Amz-Date`) is `bucket_start`, `expires_in` is `48.hours` from that start, and the signed id expires at `bucket_start + 48.hours`. A URL issued late in the day stays valid for at least 24 hours. S3 and R2 (the S3 service) pass that time plus `response_cache_control` `private, max-age=86400`. Disk uses a signed disk token that expires at the same instant. Redrawn Active Storage links use the same `expires_at`. Other services still receive a 48-hour `expires_in`; their URLs can change between requests when the signer stamps the current time. The redirect `Cache-Control` max-age is the seconds left until that expiry, minus 60 seconds, and at least 86400 while 86400 still fits. It never exceeds the remaining lifetime of the `Location`. The header is `private` unless an anonymous viewer may view the attachment, in which case it is `public`. The S3 `response_cache_control` parameter stays `private, max-age=86400`, so the `Location` string stays the same for the UTC day. The check is the same read authorization as the preview itself: the role, `attachable_available_for?`, and trash visibility. Visibility and authorization run once per request. The response also sends an ETag and Last-Modified. A conditional request in the same window is a 304, and that check runs after authorization and before the storage URL is signed. A size that is not stored yet is built and sent with `max-age=86400`. A missing size is `no-store`.

`attachments#file` sends the original inline after the same view authorization. The response has a strong ETag from the blob checksum, Last-Modified, and the same private or public `max-age=86400`. A conditional request is a 304 and does not stream the file. An unauthorized request is refused before that check.

`authorized_attachment_preview_path`, `attachment_preview_url`, and `url_for_variant` (rails mode, and the rails fallback in direct mode) append `?v=` with the original blob checksum. Replacing the file changes that query. Direct blob-key URLs do not get `?v=`. The preview response does not use `immutable`.

Hosts that already call those helpers pick up `?v=` by bumping the gem. Presskits builds variant URLs through `url_for_variant` in `DirectImages.variant_url_for`. A page that builds the path with `attachment_preview_file_path` alone does not get `?v=`, so a replaced image can stay in the browser for up to 24 hours. Direct-mode `<img>` tags still point at storage; this cache is on the Rails preview response.

### Layouts

Leave `config.layout` unset. Pages then use `RecordingStudio.configuration.layout`, and if that is also unset, `"recording_studio/default_layout"`.

Set `config.layout` when this gem should use a different shell:

```ruby
RecordingStudioAttachable.configure do |config|
  config.layout = "application"
  # config.layout = false
  # config.layout = ->(controller:) { controller.params[:embed] == "modal" ? false : "application" }
end
```

`false` renders no layout. A callable is invoked as `call(controller:)` and must return a layout name, `nil`, or `false`. A symbol such as `:blank` raises `ArgumentError`.

Gem views set `content_for :title` and `:subtitle`, call `flat_pack_page_nav` for back and close, and `register_page_nav` for page actions. They do not draw the page shell.

## Authorization and lifecycle behavior

By default, attachable delegates authorization checks to `RecordingStudioAccessible::Authorization.allowed?` using the configured role map.

Default roles:

- `view`: `:view`
- `upload`: `:edit`
- `revise`: `:edit`
- `remove`: `:admin`
- `restore`: `:admin`
- `download`: `:view`

### Owner availability

The role check runs first. `authorize_with` still answers that question. Accessible answers it when no adapter is set.

After the role check passes, Attachable looks at the owner recording from `Authorization.owner_recording_for`. The owner's recordable can define a public instance method:

```ruby
def attachable_available_for?(actor:, action:, recording:)
  true
end
```

`recording` is the owner recording. `action` is `:view`, `:download`, `:upload`, `:revise`, `:remove`, or `:restore`.

The action is allowed only when the method returns exactly `true`. `false`, `nil`, and any other object refuse it. A private or protected method refuses the action and is not called. A raised `StandardError` refuses the action. The log line names the exception class.

A recordable that does not define the method is unchanged.

On show, file, download, preview, the attachment listing, and the picker, a refusal from this method is a 404. Role refusals keep their current responses. Write actions keep their current responses.

`url_mode :direct` builds `https://<direct_url_host>/<blob key>`. Storage serves that URL and does not call this method. Use `:rails` when this check has to run before the bytes are sent.

Removal is Trashable-aware:

- if the child attachment recording responds to Trashable hooks, remove uses trash/restore operations
- otherwise the attachment recording is destroyed outright

## UI expectations

The engine ships with:

- an attachment listing page with scope and kind filters plus grid/list view toggles
- name search, pagination, and bulk remove from the attachment listing page
- an upload page with a Flatpack file dropzone, direct uploads, previews, progress, and server-side batch validation
- an attachment detail page for gallery/library metadata editing and download/trash actions
- an attachment file button for single-file parents (`max_file_count: 1`) that stays on the parent page via `return_to`

Host owns Turbo frames and Avatar. Attachable supplies the file button and a preview URL helper:

```erb
<%= turbo_frame_tag "page-avatar-attachment" do %>
  <div class="inline-flex items-end gap-3">
    <%= render FlatPack::Avatar::Component.new(
      src: attachment_preview_url(@recording),
      size: :"2xl",
      shape: :circle
    ) %>
    <%= render_attachment_file_button(@recording, return_to: page_path(@page)) %>
  </div>
<% end %>

<%= turbo_frame_tag "page-file-button" do %>
  <%= render_attachment_file_button(@recording, return_to: page_path(@page)) %>
<% end %>
```

Optional `target:` sets `data-turbo-frame` on the form (host frame id, or `"_top"`). Default inherits the enclosing frame. Optional `presentation:` is `:page` or `:modal`. Leave it out and the button uses `config.upload_presentation`.

Replace never navigates to the attachment details screen. Keep `attachments#show` for gallery/library cases where the attachment itself is the record.

### Upload in a modal

The upload page renders `FlatPack::FileInput` as the dropzone with `show_file_list: false`, so only Attachable's queue lists files. `max_files` caps one selection. Registered provider buttons render in the `actions` slot. `flat-pack:file-input:change` hands `{ files }` to Attachable, which direct-uploads them and keeps progress, retry, and image preprocessing. The single-file button is the same component with `variant: :button`.

Each queued file's size uses `js.file_size` (`%{size} KB`) from `attachable_upload_js_i18n`.

The standard upload page can open in a FlatPack modal instead of navigating away. The full page stays the default.

```ruby
# config/initializers/recording_studio_attachable.rb
config.upload_presentation = :modal # default :page
```

Override it per button or per collection editor:

```erb
<%= render_attachment_file_button(@recording, return_to: page_path(@page), presentation: :modal) %>

<%= attachment_collection_editor(
      @section,
      association: :images,
      fields: [:caption, :credit, :alt_text],
      upload_button: { presentation: :modal, label: "Add images", target: "section-images" }
    ) %>
```

`AttachmentFileButton.locals(..., presentation: :modal)` takes the same option when a host renders the button partial itself.

- Only Add uses the modal. Change (replacing one file on a single-file parent) stays the inline file button.
- The modal body is a lazy turbo frame. The first open loads `attachments/upload?embed=upload_modal&frame_id=...` without a layout, page nav, or title. The page and the modal render `attachment_uploads/_uploader`. Hosts need Turbo (`@hotwired/turbo-rails`) on the page.
- After a successful upload the uploader dispatches a bubbling `attachable:uploaded` event (`event.detail.attachments`, `event.detail.redirectPath`) instead of redirecting. It clears its queue and closes the modal. The button then reloads `target:` when that id is a turbo frame on the page. Otherwise it re-visits the current page with Turbo, or reloads it when Turbo is missing.
- The standalone page still redirects to `return_to` after upload.
- Providers with `strategy: :modal_page` are left out of the modal, because that modal page cannot open inside the upload modal. Link providers open at the top level (`data-turbo-frame="_top"`). Client pickers stay on the uploader.
- `upload_button:` takes `true` or a hash with `presentation:`, `label:`, and `target:`. Leave it out and the editor renders no Add button. The collection button always adds.

Wrap the editor in a turbo frame and pass that frame's id as `target:` when the list should refresh in place:

```erb
<%= turbo_frame_tag "section-images" do %>
  <%= attachment_collection_editor(
        @section,
        association: :images,
        fields: [:caption, :credit, :alt_text],
        upload_button: { presentation: :modal, target: "section-images" }
      ) %>
<% end %>
```

### Edit many images

`attachment_collection_editor` edits the direct images, files, or attachments on a parent and saves the rows that changed. Caption, credit, and alt use the same Flatpack fields. Nothing is written onto the blob. `:name` edits the existing name. There is no title column.

```ruby
attachment_collection_editor(
  @section,
  association: :images,
  fields: [:caption, :credit, :alt_text],
  displays: [:list, :carousel, :grid],
  default_display: :list,
  sortable: true
)
```

When the editor sits in a FlatPack modal, pass `modal_id:` (or render the editor inside the navigable `{modal_id}-screen` turbo frame). A successful list Save then returns `turbo_stream.flat_pack_modal_close` with a success toast. Pass `modal_toast: false` to close without a toast; that writes `modal_toast=0` next to `modal_id` on the form. That helper ships in FlatPack 0.5. A save with no modal id still redirects. A failed save inside a modal does not close it.

Leave `displays` out and the helper renders the list only, with no switch. That is the same screen as before. `displays` is the set, in switch order. `:list` is the rows side by side with their fields. `:carousel` slides the cards in the Flatpack carousel. `:grid` tiles the pictures and keeps each file's proportions. The switch labels are List, Slides, and Grid.

Each image sits in a card. On Slides, the picture moves into that card and the fields stay with the slide. Above those fields, an image card shows the type, the pixel size, and the file size when those are known. It does not show the stored filename. A file that is not an image still shows its name on that line. The tray around the cards has no border and no fill. Image thumbs sit under the carousel, one per card, and use the same preview. A gap separates one card from the next. The picture sits flush with the card edges, and the fields span the card beneath it. The next card peeks in when `side_preview` is on.

`default_display` must be one of `displays`. Leave it out and the first entry opens. `displays: [:carousel]` is slides only, with no switch. `displays: [:grid]` is the grid only, with no switch. An unknown display raises. A default that is not in the set raises.

The switch does not reload the page. List, Slides, and Grid keep separate copies of the fields. The list has one Save, and that save writes every row that changed, then the page reloads on the list. Each slide has its own Save, and that save writes that image without reloading the page. The slide you are on stays on screen, and its Save returns to the default button. Grid works the same way inside the edit modal: Save writes that image, the modal stays open, and the list and slide copies of that image pick up the saved text. Text typed on another slide or in another grid modal stays there. The picture moves between the list thumbnail and the slide. The grid tile is its own picture. Refreshing returns to `default_display`. The choice is not in the signed save token.

`sortable: true` reuses Orderable on that parent (`recording_studio_orderable_reorder!`) and splices this association into the parent's existing child order. This gem does not depend on `recording_studio_orderable`. Without that method, the helper raises. Omit `sortable` to keep newest-first and skip reorder. The drag handle and Order field show on List. A slide form and a grid form leave order out, so saving one image from Slides or Grid does not reorder the set. Reorder from List, then use the list Save.

Pass `items:` to edit a linked sheet instead of the parent's own files. Each entry is a recording, or an object that responds to `member` and `attachment_recording` when the row is not the file. Reorder writes the member ids. Caption, credit, alt text, name, and description still revise the file. `remove_label:` replaces Trash. `remove_path:` is a path string or a callable. A string may include `%{member_id}` and `%{attachment_id}`. A callable is `->(row, redirect_params) { ... }` and is snapshotted for the current members. `orderable_message:` replaces the error raised when a sortable parent does not list every member.

The signed save token stores `items:`, `remove_label:`, `remove_path:`, and `orderable_message:`. The default collection update URL reads them back, so the save does not need those options again. On save, each member is loaded from the signed id or GlobalID and must still belong to this parent. The file must still be an attachment, and its id must still match the signed id. A member from another parent, a swapped id, or a tampered token is rejected. `displays`, `default_display`, `side_preview`, `items_per_view`, and `preview` stay out of that token.

On Grid, each tile is the natural preview, even when `preview:` is `:square`. A short picture can leave space under it when the neighbor in that row is taller. Click a tile to edit that image. The modal waits to load the `:large` preview until it opens, then shows that preview with the fields. A tall picture grows the card, and you scroll the overlay to reach the fields. Download fetches the original file. Save sits on the left. Trash is the icon on the right. Close the modal without saving and the text is still there the next time you open it. List and Slides open the same `:large` preview when you click a picture.

Click a preview to open the enlarged image in a modal. The title is the caption when there is one. Otherwise it is a name someone typed. A name that is only the uploaded filename shows as "Image". The Grid edit modal uses the same title. Downloads still use the stored filename. That modal is as tall as the preview, and you scroll the overlay when the picture is taller than the screen. Hidden List, Slides, and Grid modes leave their pictures unloaded until you switch to that mode. Gallery and list thumbnails below the fold load lazily. On the list, Trash sits under the fields as a red button. On a slide, Trash is the icon at the right of the fields, and Save sits on the left of that row. Slides uses the Flatpack carousel: its previous and next controls move between cards, its expand control opens the enlarged preview, and a thumb under the tray jumps to that card. The dot indicators stay off. One image hides the previous and next controls. The thumb stays. Every slide keeps its own form, including the ones off to the side.

Save starts as the default button and is only as wide as its label. Change a caption, credit, alt text, name, or order and it turns primary. Put the fields back and it returns to default. That switch is Flatpack's unsaved-changes behavior on the save form. The host layout needs `flat_pack/application` so the primary colour paints. On Slides, typing in a field stays there: the space bar and arrow keys do not move the carousel.

`side_preview: true` peeks the next card on the right of the current slide. Omit it, or pass `false`, to keep each card full width. It is not in the signed save token.

`items_per_view` chooses how many cards are on screen. Omit it and one card shows at every width. Pass a whole number to use that count on mobile, tablet, and desktop. Pass `mobile:`, `tablet:`, and `desktop:` when the count should change with the width. Tablet starts at 768px and desktop at 1024px. A missing width stays at one. Zero, a fraction, and an unknown width raise. It is not in the signed save token.

`preview:` chooses the picture in the list and on Slides. The default `:square` uses the `square_med` crop. `preview: :natural` uses the `med` variant and keeps the file's proportions. On the list the picture stays about 208px wide beside the fields. On Slides the picture bleeds to the card edges. It stays tall enough for the previous and next controls, and it is capped in height. The fields span the width under it. Clicking those previews opens the enlarged `:large` preview, with Download for the original file. Grid ignores `preview:` and always uses the natural `med` preview. `preview:` is not in the signed save token. An unknown value raises.

FlatPack is the default UI system for the engine and the dummy app (Gemfile tag `v0.5.42`, `FlatPack::VERSION` 0.5.42; gem requires `>= 0.2.22`).

## Development

The dummy app in `test/dummy` mounts both Recording Studio and this engine so you can validate upload/listing flows inside a realistic shell.

Dummy credentials (`test/dummy/config/credentials.yml.enc`) are encrypted with the shared RecordingStudio_* development master key. Set `RAILS_MASTER_KEY` or put that key in `test/dummy/config/master.key` (gitignored). Keep the encrypted file; do not generate a per-repo dummy key.

### Dummy app notes

- the dummy app is a validation shell, not a production template
- CI installs the dummy app bundle and runs dummy-app migrations before the root checks
- the dummy app pins RecordingStudio `v7.17.0`, Recording Studio Accessible `v0.71.0`, Recording Studio Orderable `v0.13.0`, Recording Studio API `v1.34.0`, Oauth `v0.30.0`, Google Drive `v0.8.0`, Dropbox `v0.8.0`, Site Settings `v0.7.1`, Trashable `v1.4.0`, Moveable `v6.2.0`, Logs `v0.10.0`, Admin `v2.35.0`, Cache `v0.11.0`, Icons `v0.6.0`, MCP `v0.58.0`, and Metrics `v0.12.0`
- make sure engine, Active Storage, and Recording Studio tables are migrated in the dummy app before validating upload flows locally
- `bin/rails db:seed` attaches a twenty-shot Kiln canister press kit to the workspace. The shots mix portrait, square, and landscape frames. Edit images uses those files. Seeds also remove the colour-block stand-ins `window.jpg`, `dock.jpg`, and `pier.jpg` when they are still on the workspace.
- set `DUMMY_ACTIVE_STORAGE_SERVICE=amazon` plus `DUMMY_AWS_ACCESS_KEY_ID`, `DUMMY_AWS_SECRET_ACCESS_KEY`, `DUMMY_AWS_REGION`, and `DUMMY_AWS_BUCKET` to exercise S3-backed uploads in the dummy app; `DUMMY_AWS_BUCKET` may be either the plain bucket name or a bucket ARN
- optional `DUMMY_AWS_ENDPOINT` for Cloudflare R2 (or another S3-compatible API URL). When it is unset, the dummy `amazon` service keeps talking to AWS S3. When it is set, the dummy also uses `force_path_style: true` and checksum calculation/validation `when_required` (R2-safe).
- **Object storage (host Active Storage, not Attachable config):** this gem does not hard-code AWS S3 or Cloudflare R2. File blobs, direct uploads, and previews use whatever service the **host app** selects via `config.active_storage.service` and `config/storage.yml`. Attachable has no separate storage backend setting.
- **AWS S3:** configure Active Storage’s `S3` service in the host `storage.yml` (same shape as the dummy `amazon` entry). The dummy env vars above map to that block only.
- **Cloudflare R2 (S3-compatible):** use the same Active Storage `service: S3` entry with R2 API credentials and bucket name. Hosts typically also set `endpoint` to the account R2 S3 API URL (for example `https://<account_id>.r2.cloudflarestorage.com`), `region: auto`, and often `force_path_style: true`. Allow the app origin in the bucket **CORS** policy (`PUT`, `GET`, and headers direct upload and previews need) so browser uploads and image variants work. The dummy `amazon` service reads `DUMMY_AWS_*`, including optional `DUMMY_AWS_ENDPOINT`; when that endpoint is set it also uses `force_path_style` and checksums `when_required`. Host apps still configure `endpoint` / `force_path_style` in their own `storage.yml` when they point production or a custom env at R2.

  ```yaml
  # Host app config/storage.yml (example — not shipped by this gem)
  cloudflare_r2:
    service: S3
    access_key_id: <%= Rails.application.credentials.dig(:r2, :access_key_id) %>
    secret_access_key: <%= Rails.application.credentials.dig(:r2, :secret_access_key) %>
    region: auto
    bucket: your-bucket
    endpoint: https://<account_id>.r2.cloudflarestorage.com
    force_path_style: true
  ```

### CI-aligned validation

Run the same sequence CI uses when you touch dummy-app boot, assets, or migrations:

```bash
cd test/dummy
bundle install
bundle exec rake db:migrate RAILS_ENV=test

cd ../..
bundle exec rubocop
bundle exec rake test

cd test/dummy
bundle exec rails test
```

### Standard root validation

If your change does not affect the dummy app boot path, the standard root validation command is:

```bash
bundle exec rake test
```

## Cloud Agent boot

Cloud Agent Builds run `.cursor/install.sh`, then `.cursor/fetch-skills.sh`.
The install hook provisions a cold image. On a warm snapshot it skips apt,
ruby-build, db:prepare, and tailwind when Ruby, bundle, and Postgres are
already usable. If `RAILS_MASTER_KEY` is set, it writes gitignored
`test/dummy/config/master.key`. Fetch-skills always runs last. `.cursor/start.sh` starts
PostgreSQL on each boot. Rebuild with Draft off to load a new pack. See
[Cursor skills in Cloud Agents](docs/cursor-skills.md).
