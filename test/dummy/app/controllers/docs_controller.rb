class DocsController < ApplicationController
  before_action :set_doc_examples

  def setup; end

  def configuration; end

  def methods_reference; end

  def plugins; end

  def picker; end

  def resizing
    @square_preview = square_preview_example
  end

  def url_modes
    configuration = RecordingStudioAttachable.configuration
    @direct_url_host = configuration.direct_url_host
    @url_mode = configuration.url_mode
    @preprocessed_variants = configuration.preprocessed_variants
    @preprocessed_variants_explicit = configuration.preprocessed_variants_explicit?
    @host_added_variants = configuration.host_added_image_variant_names
    @attachment_recording = first_press_kit_attachment_recording
    @url_mode_rows = build_url_mode_rows(@attachment_recording)
  end

  def gem_views; end

  def query; end

  def recordables
    @recordable_types = configured_recordable_types.map do |recordable_type|
      {
        name: recordable_type,
        recordings_count: RecordingStudio::Recording.unscoped.where(recordable_type: recordable_type).count,
        recordables_count: recordable_records_count(recordable_type)
      }
    end
  end

  private

  def square_preview_example
    recording = RecordingStudio::Recording.unscoped
      .where(recordable_type: "RecordingStudioAttachable::Attachment")
      .includes(:recordable)
      .order(created_at: :desc)
      .limit(20)
      .find { |item| item.recordable.respond_to?(:image?) && item.recordable.image? && item.recordable.variants_allowed? }
    return if recording.blank?

    {
      path: recording_studio_attachable.attachment_preview_file_path(recording, variant_name: :square_large),
      name: recording.recordable.name
    }
  end

  def first_press_kit_attachment_recording
    RecordingStudio::Recording.unscoped
      .where(recordable_type: "RecordingStudioAttachable::Attachment")
      .includes(:recordable)
      .order(:created_at)
      .find { |recording| recording.recordable&.original_filename.to_s.start_with?("kiln-canister") }
  end

  def build_url_mode_rows(attachment_recording)
    return [] if attachment_recording.blank?

    attachment = attachment_recording.recordable
    return [] unless attachment&.file&.attached?

    # Process the default preprocessed set (small/med/large + host-added names
    # such as :poster). Leave :xlarge unprocessed on purpose — it is a gem
    # default outside that set, so the Rails-path fallback still shows.
    RecordingStudioAttachable.configuration.preprocessed_variants.each do |variant_name|
      attachment.variant_named(variant_name).processed
    end

    original_key = attachment.file.blob.key
    engine = recording_studio_attachable
    rows = [
      {
        label: "original",
        original_key: original_key,
        variant_key: original_key,
        url: attachment.original_url(
          mode: :direct,
          rails_url: engine.attachment_file_path(attachment_recording)
        ),
        note: "Direct original uses the source blob key"
      }
    ]

    demo_variant_names = (
      RecordingStudioAttachable.configuration.preprocessed_variants + %i[xlarge]
    ).uniq

    demo_variant_names.each do |variant_name|
      rails_url = engine.attachment_preview_file_path(attachment_recording, variant_name: variant_name)
      processed = attachment.variant_processed?(variant_name)
      variant_image = processed ? attachment.variant_named(variant_name).image : nil
      variant_key = variant_image.respond_to?(:key) ? variant_image.key : nil
      url = attachment.url_for_variant(variant_name, mode: :direct, rails_url: rails_url)

      rows << {
        label: variant_name.to_s,
        original_key: original_key,
        variant_key: variant_key,
        url: url,
        note: if processed
                "Direct URL uses the variant blob key (not the original)"
              else
                "Unprocessed: falls back to the authorized Rails preview path"
              end
      }
    end

    rows
  end

  def configured_recordable_types
    return [] unless defined?(RecordingStudio) && RecordingStudio.respond_to?(:configuration)

    Array(RecordingStudio.configuration.recordable_types).uniq
  end

  def recordable_records_count(recordable_type)
    model = recordable_type.safe_constantize
    return 0 unless model.is_a?(Class) && model < ActiveRecord::Base

    model.unscoped.count
  rescue StandardError
    0
  end

  def set_doc_examples
    @setup_prerequisites = [
      "Ruby 3.3+ and Rails 8.1+ in the host app.",
      "Recording Studio 4.2.0+ installed in the host app.",
      "RecordingStudio Accessible installed for the default authorization adapter.",
      "RecordingStudio Trashable installed if you want restore support for removed attachments."
    ]

    @setup_steps = [
      {
        title: "Add the gem to the host app",
        body: "Bundle the gem first so the install and migration generators are available in the host app.",
        code_title: "Gemfile",
        code: <<~RUBY
          gem "recording_studio_attachable"
        RUBY
      },
      {
        title: "Install Active Storage before uploads",
        body: "The gem stores files with Active Storage. Editors upload through this gem's recording route. Install the Active Storage tables before the first upload. Rails' anonymous direct-upload route is separate, and this dummy app leaves it undrawn.",
        code_title: "Set up Active Storage",
        code: <<~BASH
          bin/rails active_storage:install
          bin/rails db:migrate
        BASH
      },
      {
        title: "Run the attachable generators",
        body: "The install generator mounts the engine, creates the initializer, pins @rails/activestorage, starts Active Storage in application.js, and eager-loads the gem Stimulus controllers.",
        code_title: "Install and migrate the gem",
        code: <<~BASH
          bin/rails generate recording_studio_attachable:install
          bin/rails generate recording_studio_attachable:migrations
          bin/rails db:migrate
        BASH
      },
      {
        title: "Declare host-app recordable hierarchy",
        body: "Recording Studio 4 requires each configured domain recordable to declare whether it can be a root " \
              "and which parent types are valid for non-root children. Do not enable attachable on a shared root.",
        code_title: "app/models/workspace.rb and app/models/page.rb",
        code: <<~RUBY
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
        RUBY
      },
      {
        title: "Opt parent models into the attachable capability",
        body: "Include the capability on any recordable model that should expose the attachment library and upload flow. " \
              "The addon declares RecordingStudioAttachable::Attachment as a non-root child recordable and derives its " \
              "allowed parents from this capability, so host apps should not add host-specific allowed_parent_types to it.",
        code_title: "app/models/workspace.rb",
        code: <<~RUBY
          class Workspace < ApplicationRecord
            recording_studio_recordable label: "Workspace", root: true

            include RecordingStudio::Capabilities::Attachable.to(
              allowed_content_types: ["image/*", "application/pdf", "text/plain"],
              max_file_size: 25.megabytes,
              # Maximum files allowed in one upload or import batch.
              max_file_count: 20,
              enabled_attachment_kinds: %i[image file]
            )
          end
        RUBY
      }
    ]

    @active_storage_checks = [
      "@rails/activestorage is pinned in config/importmap.rb.",
      "ActiveStorage.start() runs in app/javascript/application.js.",
      "controllers/recording_studio_attachable is eager-loaded from app/javascript/controllers/index.js.",
      "A storage service is configured for each environment before testing uploads."
    ]

    @setup_next_steps = [
        "Review the generated recording_studio_attachable initializer if you need a host layout instead of Recording Studio's default layout.",
      "Visit the upload flow in the dummy app to confirm direct uploads and authorization behave as expected.",
      "Make sure Active Storage, Recording Studio, and this gem's migrations are all applied before debugging missing attachments."
    ]

    @config_example = <<~RUBY
      RecordingStudioAttachable.configure do |config|
        config.allowed_content_types = ["image/*", "application/pdf"]
        config.max_file_size = 25.megabytes
        # Maximum files allowed in one upload or import batch.
        config.max_file_count = 20
        config.enabled_attachment_kinds = %i[image file]
        config.default_listing_scope = :direct
        config.default_kind_filter = :all

        # Optional browser-side image preprocessing before direct upload.
        # JPEG, PNG, and WebP images are resized to fit these bounds.
        # GIF, SVG, HEIC/HEIF, and unsupported image types upload unchanged.
        # config.image_processing_enabled = true
        # config.image_processing_max_width = 2560
        # config.image_processing_max_height = 2560
        # config.image_processing_quality = 0.82

        # Pixel caps. An image over either one is refused before a variant is built.
        # image_processing_max_width and image_processing_max_height resize in the browser.
        # config.max_image_pixels = 40_000_000
        # config.max_image_longest_side = 12_000

        # Optional server-side image delivery variants. The original blob is kept
        # as uploaded, and generated variants are stored in the same Active Storage
        # service as the source blob.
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
        # :direct builds public https://<direct_url_host>/<blob key> links.
        # Separate from default_listing_scope: :direct (listing children).
        # config.url_mode = :rails
        # config.direct_url_host = "images.featuredin.press"
        #
        # After commit, preprocess small/med/large plus any host-added custom
        # image_variants names. Set preprocessed_variants to override exactly.
        # config.image_variants = { poster: { resize_to_limit: [1280, 720] } }
        # config.preprocessed_variants = %i[small med large poster]

        # Leave layout unset so pages use RecordingStudio.configuration.layout, then
        # "recording_studio/default_layout". Set a layout name, false, or a callable
        # that takes controller: to override this surface only.
        # config.layout = "application"

        # Map attachable actions to the roles your authorization adapter understands.
        config.auth_roles = {
          view: :view,
          upload: :edit,
          revise: :edit,
          remove: :admin,
          restore: :admin,
          download: :view
        }

        # Empty allows any public HTTPS host. A list allows only those hosts.
        # :none turns imports off.
        # config.import_allowed_hosts = ["cdn.example.com"]
        # config.public_url_host = "https://files.example.com"
        # PurgeUnattachedBlobsJob deletes unattached blobs older than this.
        # config.unattached_blob_ttl = 24.hours
      end
    RUBY

    @method_examples = [
      {
        title: "Library path",
        subtitle: "recording_attachments_path(recording)",
        code: <<~RUBY
          # Use the parent recording to open the listing page provided by the gem.
          recording_attachments_path(@recording, scope: :direct, kind: :all)
        RUBY
      },
      {
        title: "Upload path",
        subtitle: "recording_attachment_upload_path(recording)",
        code: <<~RUBY
          # Send editors to the dedicated direct-upload page for the parent recording.
          recording_attachment_upload_path(@recording)
        RUBY
      },
      {
        title: "Picker path",
        subtitle: "recording_attachment_picker_path(recording)",
        code: <<~RUBY
          # Load the image-only picker JSON payload for browser-driven surfaces
          # such as chat composers, editors, or custom attachment chips.
          recording_attachment_picker_path(@recording, scope: :subtree)
        RUBY
      },
      {
        title: "Import handoff path",
        subtitle: "recording_attachment_imports_path(recording)",
        code: <<~RUBY
          # Post multipart uploads, signed blob ids, or provider queue payloads
          # through the shared import/finalize endpoint.
          recording_attachment_imports_path(@recording)
        RUBY
      },
      {
        title: "Show a specific attachment revision",
        subtitle: "attachment_path(attachment_recording)",
        code: <<~RUBY
          # Use the child attachment recording when linking to the detail page.
          attachment_path(@attachment_recording)
        RUBY
      },
      {
        title: "Download a file through the engine",
        subtitle: "download_attachment_path(attachment_recording)",
        code: <<~RUBY
          # Keep attachment delivery behind the engine's authorization checks.
          download_attachment_path(@attachment_recording)
        RUBY
      }
    ]

    @plugin_summary = [
      "Third-party addons register upload sources with config.register_upload_provider(...) so the upload page can discover them without replacing the built-in direct uploader.",
      "Providers that need cloud imports should register a remote_importer hook so the shared upload queue can hand normalized remote selections back to addon code without giving up control of the browser flow.",
      "Provider code should usually call the import services directly; the engine-owned recording_attachment_imports_path(recording) endpoint is for browser handoff flows that already run inside the host app.",
      "The gem owns authorization, Active Storage validation, attachment-recording creation, and provider provenance once the provider hands over a file IO or signed blob id.",
      "The dummy My Cloud addon demonstrates the same provider registration and import flow that third-party addons can implement in their own engines or services."
    ]

    @plugin_api_examples = [
      {
        title: "Register a provider button",
        subtitle: "config.register_upload_provider(...)",
        language: :ruby,
        code: <<~RUBY
          RecordingStudioAttachable.configure do |config|
            config.register_upload_provider(
              :my_cloud,
              label: "My Cloud",
              icon: "cloud",
              strategy: :client_picker,
              launcher: "my_cloud",
              bootstrap_url: ->(route_helpers:, recording:) do
                route_helpers.my_cloud.recording_bootstrap_path(recording, format: :json)
              end,
              remote_importer: lambda do |parent_recording:, attachments:, actor: nil, impersonator: nil, **|
                RecordingStudioAttachable::Services::ImportRemoteFiles.call(
                  parent_recording: parent_recording,
                  provider_key: :my_cloud,
                  actor: actor,
                  impersonator: impersonator,
                  payloads: attachments.map { |payload| payload.fetch(:provider_payload) }
                )
              end
            )
          end
        RUBY
      },
      {
        title: "Import a provider file directly",
        subtitle: "RecordingStudioAttachable::Services::ImportAttachment.call",
        language: :ruby,
        code: <<~RUBY
          result = RecordingStudioAttachable::Services::ImportAttachment.call(
            parent_recording: recording,
            io: downloaded_file,
            filename: remote_file.name,
            content_type: remote_file.mime_type,
            actor: Current.actor,
            impersonator: Current.impersonator,
            name: remote_file.title,
            # The declared content type is kept. Attach sniffs the bytes and
            # rejects a mismatch.
            source: "my_cloud",
            metadata: { external_id: remote_file.id }
          )
        RUBY
      },
      {
        title: "Register the remote importer hook",
        subtitle: "provider.import_remote_attachments(...) via remote_importer:",
        language: :ruby,
        code: <<~RUBY
          remote_importer = lambda do |parent_recording:, attachments:, actor: nil, impersonator: nil, **|
            RecordingStudioAttachable::Services::ImportRemoteFiles.call(
              parent_recording: parent_recording,
              provider_key: :my_cloud,
              actor: actor,
              impersonator: impersonator,
              payloads: attachments.map { |payload| payload.fetch(:provider_payload) }
            )
          end
        RUBY
      }
    ]

    @plugin_api_points = [
      "Upload discovery: config.register_upload_provider(key, label:, strategy:, bootstrap_url:, launcher:, remote_importer:, icon:, visible:, target:). Prefer route_helpers: in callables instead of reaching into the full view context.",
      "remote_importer is the public cloud-provider hook. It receives parent_recording:, attachments:, actor:, impersonator:, and context:, then returns the standard service result object.",
      "Direct import services: RecordingStudioAttachable::Services::ImportAttachment.call and ImportAttachments.call.",
      "Convenience recording helpers exist for trusted internal app code, but addon gems should prefer the explicit service result APIs.",
      "Browser handoff endpoint: recording_attachment_imports_path(recording) for multipart file uploads, signed_blob_id finalization, and shared-queue remote selections inside the host app session.",
      "Provider provenance for the HTTP endpoint comes from provider_key; callers can add metadata, but they do not choose source or storage service.",
      "max_file_count is enforced per upload/import batch. If you need a total-per-recording quota, add that policy in host app code."
    ]

    @plugin_payload_fields = [
      "file: multipart upload when the provider callback already has a local file in hand.",
      "signed_blob_id: finalize an existing Active Storage blob without re-uploading it.",
      "provider_payload: opaque provider-specific selection data handed back to remote_importer from the shared upload queue.",
      "io, filename, content_type: the direct service-level import contract for provider integrations.",
      "name and description: optional attachment metadata overrides.",
      "metadata: extra provider details such as external ids or URLs.",
      "source: a trusted direct-service option. The HTTP endpoint stamps source from provider_key. The declared content type is sniffed before the file is attached."
    ]

    @picker_summary = [
      "The picker is an image-only library. recording_attachment_picker_path(recording) returns Flatpack Picker JSON: items, plus pagination.current_page, total_pages, and next_page.",
      "next_page is the next page number, or null. A new search replaces the list. The next page is appended. The modal renders FlatPack::Picker with remote search. Upload and provider buttons sit in the toolbar. The empty slot is the empty state. A failed load shows the error slot, and the next search or scroll tries again.",
      "Every selection dispatches a recording-studio-attachable--attachment-image-picker:selected event with event.detail.attachment so host-app code can persist or render the chosen attachment.",
      "event.detail.attachment is the item payload. New uploads dispatch that same attachment object."
    ]

    @picker_payload_fields = [
      "id: the attachment recording id to persist on host-app records or form payloads.",
      "name, description, content_type, byte_size, attachment_kind: display metadata for cards, previews, and audit UI.",
      "thumbnail_url: square preview for gallery cards and compact chip UIs.",
      "insert_url and variant_urls: original and size-specific URLs for inline image rendering.",
      "alt and show_path: host-app accessible text and a stable detail link for the attachment."
    ]

    @picker_usage_examples = [
      {
        title: "Expose the picker endpoint for a parent recording",
        subtitle: "Controller setup for a host-app screen",
        language: :ruby,
        code: <<~RUBY
          class PagesController < ApplicationController
            def edit
              @page = Page.find(params[:id])
              @page_recording = RecordingStudio::Recording.unscoped.find_by!(recordable: @page)

              @page_attachment_picker_path =
                recording_studio_attachable.recording_attachment_picker_path(@page_recording)
              @page_attachment_create_path =
                recording_studio_attachable.recording_attachment_imports_path(@page_recording)
            end
          end
        RUBY
      },
      {
        title: "Listen for selected attachments in app UI",
        subtitle: "Event-driven integration for chat, chips, or custom forms",
        language: :erb,
        code: <<~ERB
          <div
            data-controller="chat-demo recording-studio-attachable--attachment-image-picker"
            data-action="recording-studio-attachable--attachment-image-picker:selected->chat-demo#attachmentSelected"
            data-recording-studio-attachable--attachment-image-picker-upload-url-value="<%= @chat_attachment_create_path %>"
            data-recording-studio-attachable--attachment-image-picker-direct-upload-url-value="<%= recording_studio_attachable.recording_direct_uploads_path(@recording) %>"
            data-recording-studio-attachable--attachment-image-picker-i18n-value="<%= ERB::Util.html_escape(attachable_picker_js_i18n.to_json) %>">
            <%= render "recording_studio_attachable/attachment_image_pickers/modal",
              picker_url: @chat_attachment_picker_path,
              modal_id: "chat-images",
              modal_title: "Add images",
              recording: @recording,
              empty_state_text: "No images yet." %>
          </div>
        ERB
      },
      {
        title: "Read the returned attachment payload",
        subtitle: "Stimulus consumer contract",
        language: :js,
        code: <<~JAVASCRIPT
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
        JAVASCRIPT
      },
      {
        title: "Reuse the picker from the inline editor toolbar",
        subtitle: "The bundled controller can also insert selected images into Tiptap",
        language: :erb,
        code: <<~ERB
          <div
            data-controller="recording-studio-attachable--attachment-image-picker"
            data-action="recording-studio-inline-picker->recording-studio-attachable--attachment-image-picker#openPickerFromToolbar"
            data-recording-studio-attachable--attachment-image-picker-upload-url-value="<%= @page_attachment_create_path %>"
            data-recording-studio-attachable--attachment-image-picker-i18n-value="<%= ERB::Util.html_escape(attachable_picker_js_i18n.to_json) %>"
            data-recording-studio-attachable--attachment-image-picker-modal-id-value="page-image-picker-modal">
            <%= render "recording_studio_attachable/attachment_image_pickers/modal",
              picker_url: @page_attachment_picker_path,
              modal_id: "page-image-picker-modal",
              modal_title: "Insert image",
              recording: @page_recording,
              empty_state_text: "No images yet." %>
          </div>
        ERB
      }
    ]

    @picker_integration_notes = [
      "Use the event contract when your app owns what happens after selection, such as attaching images to a draft message, form field, or custom chip list.",
      "Use the toolbar hook when you want the bundled controller to insert the chosen image into the FlatPack rich-text editor automatically.",
      "Pass scope: :subtree when a screen should browse images owned anywhere below a root recording, such as a workspace-level chat demo.",
      "Keep the picker and your host-app action separate: the picker chooses or uploads an attachment, while your app decides whether to insert, persist, preview, or send it.",
      "Pass import: \"recording_studio_attachable/tiptap/attachment_image_addon\" and options: { i18n: attachable_tiptap_js_i18n } on the attachment_image addon. The module loads when the editor opens. The editor chrome follows the locale."
    ]

    @resizing_config_example = <<~RUBY
      RecordingStudioAttachable.configure do |config|
        config.image_processing_enabled = true
        config.image_processing_max_width = 2560
        config.image_processing_max_height = 2560
        config.image_processing_quality = 0.82
      end
    RUBY

    @variant_config_example = <<~RUBY
      RecordingStudioAttachable.configure do |config|
        config.image_variants = {
          square_small: { resize_to_fill: [128, 128], format: :webp },
          square_med: { resize_to_fill: [400, 400], format: :webp },
          square_large: { resize_to_fill: [800, 800], format: :webp },
          small: { resize_to_limit: [480, 480], format: :webp },
          med: { resize_to_limit: [960, 960], format: :webp },
          large: { resize_to_limit: [1600, 1600], format: :webp },
          xlarge: { resize_to_limit: [2400, 2400], format: :webp }
        }

        # Host-added custom names (for example :poster) join the default
        # preprocessed set automatically. Other gem defaults such as :xlarge
        # stay on-demand unless you list them in preprocessed_variants.
        config.image_variants = {
          poster: { resize_to_limit: [1280, 720] }
        }
        # Optional exact override:
        # config.preprocessed_variants = %i[small med large poster]
      end
    RUBY

    @url_mode_config_example = <<~RUBY
      RecordingStudioAttachable.configure do |config|
        # :rails (default) keeps authorized engine paths for file and preview.
        # :direct builds public https://<direct_url_host>/<blob key> links for a
        # custom domain in front of the same object store (for example R2).
        config.url_mode = :direct
        config.direct_url_host = "images.featuredin.press"
        config.image_variants = {
          poster: { resize_to_limit: [1280, 720] }
        }

        # Per-call override when a host needs one-off direct or rails URLs:
        # attachment.url_for_variant(:med, mode: :direct, rails_url: preview_path)
        # attachment.original_url(mode: :rails, rails_url: file_path)
        #
        # Direct mode never returns a URL for an unprocessed variant. It falls
        # back to the authorized Rails preview path and enqueues preprocessing,
        # so the size stays correct until the variant blob key exists.
      end
    RUBY

    @gem_views = [
      {
        title: "Library",
        path: "recording_studio_attachable/recording_attachments/index.html.erb",
        description: "Browse the attachment library and manage uploads with bulk remove actions. Thumbnails below the fold load lazily.",
        example: "Use it to review uploaded images, PDFs, and other attached files for a recording.",
        icon: :"squares-2x2"
      },
      {
        title: "Upload",
        path: "recording_studio_attachable/attachment_uploads/new.html.erb",
        description: "Upload images and files with the direct-upload queue and finalize flow.",
        example: "Use it when editors need to drag in screenshots, photos, or documents from the host app.",
        icon: :upload
      },
      {
        title: "Attachment picker modal",
        path: "recording_studio_attachable/attachment_image_pickers/_modal.html.erb",
        description: "Open the reusable FlatPack modal that powers image picking, search, direct uploads, and selection from inline editor or custom host-app flows.",
        example: "Use it when a host-app screen needs the bundled image picker inside a modal instead of sending editors to the full library page.",
        icon: :plus
      },
      {
        title: "Attachment file button",
        path: "recording_studio_attachable/attachment_file_buttons/_button.html.erb",
        description: "Embed a Flatpack Add/Change file button for single-file parents. Host owns Turbo frames and Avatar.",
        example: "Use render_attachment_file_button(recording, return_to:) and attachment_preview_url(recording) on parents with max_file_count: 1.",
        icon: :user
      },
      {
        title: "Attachment details",
        path: "recording_studio_attachable/attachments/show.html.erb",
        description: "Show a single attachment with preview context, download/trash actions, and metadata editing for gallery/library cases.",
        example: "Use it when the attachment itself is the record and editors need to rename it or update the description.",
        icon: :eye
      },
      {
        title: "Default layout",
        path: "recording_studio/default_layout",
        description: "Gem pages render in Recording Studio's default layout unless config.layout overrides it.",
        example: "Leave config.layout unset, or set a layout name, false, or a callable that takes controller:.",
        icon: :"rectangle-group"
      }
    ]

    @query_example = <<~RUBY
      target_recordable_type = "Page" # e.g. "Workspace", "Project", "Post"

      recordings_with_images = RecordingStudioAttachable::Queries::WithAttachments.new(
        recordable_type: target_recordable_type,
        kind: :images
      ).call

      records_with_images = target_recordable_type.constantize.where(
        id: recordings_with_images.select(:recordable_id)
      )
    RUBY
  end
end
