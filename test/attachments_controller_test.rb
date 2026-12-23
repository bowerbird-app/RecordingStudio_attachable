# frozen_string_literal: true

require "test_helper"
require ActiveStorage::Engine.root.join("app/models/active_storage/variation.rb").to_s
require ActiveStorage::Engine.root.join("app/models/active_storage/current.rb").to_s
require_relative "../lib/recording_studio_attachable/services/base_service"
require_relative "../app/services/recording_studio_attachable/services/application_service"
require_relative "../app/controllers/recording_studio_attachable/application_controller"
require_relative "../app/controllers/recording_studio_attachable/attachments_controller"
require_relative "../app/services/recording_studio_attachable/services/replace_attachment_file"
require_relative "../app/services/recording_studio_attachable/services/revise_attachment_metadata"
require_relative "../app/services/recording_studio_attachable/services/ensure_image_variant"

module RecordingStudioAttachable
  class AttachmentsControllerTest < ActionController::TestCase
    include ActiveSupport::Testing::TimeHelpers

    FakeRecording = Struct.new(:id, :recordable_type, :recordable, keyword_init: true)

    def setup
      @controller = AttachmentsController.new
      ensure_recording_lookup!
    end

    def test_show_assigns_attachment_configuration_and_place_labels
      attachment = Struct.new(:name, :description, :original_filename, :file).new("Hero", "", "hero.png", Object.new)
      attachment_recording = FakeRecording.new(
        id: "att-1",
        recordable_type: "RecordingStudioAttachable::Attachment",
        recordable: attachment
      )

      with_routing do |set|
        set.draw do
          get "/attachments/:id", to: "recording_studio_attachable/attachments#show"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            configured_option = lambda { |_recording, option_name|
              {
                allowed_content_types: ["image/*"],
                max_file_size: 25.megabytes,
                image_processing_enabled: true,
                image_processing_max_width: 1600,
                image_processing_max_height: 1200,
                image_processing_quality: 0.72,
                max_image_pixels: 40_000_000,
                max_image_longest_side: 12_000
              }.fetch(option_name)
            }

            @controller.stub(:configured_attachable_option, configured_option) do
              RecordingStudioAttachable.configuration.stub(:attachment_place_labels_for, ["Home page"]) do
                @controller.define_singleton_method(:default_render) do
                  render plain: [@attachment.name, @place_labels.join(","), @replace_allowed_content_types.join(",")].join("|")
                end

                get :show, params: { id: attachment_recording.id }
              end
            end
          end
        end
      end

      assert_response :success
      assert_equal "Hero|Home page|image/*", @response.body
    end

    def test_update_replaces_attachment_file_when_signed_blob_id_is_present
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
      updated_recording = FakeRecording.new(id: "att-2", recordable_type: "RecordingStudioAttachable::Attachment")
      result = RecordingStudioAttachable::Services::BaseService::Result.new(success: true, value: updated_recording)
      captured = nil

      with_routing do |set|
        set.draw do
          patch "/attachments/:id", to: "recording_studio_attachable/attachments#update"
          get "/attachments/:id", to: "recording_studio_attachable/attachments#show"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            @controller.define_singleton_method(:attachment_path) { |recording| "/attachments/#{recording.id}" }
            @controller.stub(:current_attachable_actor, :actor) do
              @controller.stub(:current_attachable_impersonator, :impersonator) do
                RecordingStudioAttachable::Services::ReplaceAttachmentFile.stub(:call, lambda { |**kwargs|
                  captured = kwargs
                  result
                }) do
                  @controller.stub(:protect_against_forgery?, false) do
                    patch :update, params: {
                      id: attachment_recording.id,
                      attachment: {
                        signed_blob_id: "blob-1",
                        name: "Updated",
                        description: "New description"
                      }
                    }
                  end
                end
              end
            end
          end
        end
      end

      assert_redirected_to "/attachments/att-2"
      assert_equal "Saved", flash[:notice]
      assert_equal attachment_recording, captured[:attachment_recording]
      assert_equal :actor, captured[:actor]
      assert_equal :impersonator, captured[:impersonator]
      assert_equal "blob-1", captured[:signed_blob_id]
    end

    def test_update_redirects_to_return_to_after_file_replacement_when_requested
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
      updated_recording = FakeRecording.new(id: "att-2", recordable_type: "RecordingStudioAttachable::Attachment")
      result = RecordingStudioAttachable::Services::BaseService::Result.new(success: true, value: updated_recording)

      with_routing do |set|
        set.draw do
          patch "/attachments/:id", to: "recording_studio_attachable/attachments#update"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            @controller.define_singleton_method(:attachment_path) { |recording| "/attachments/#{recording.id}" }
            @controller.stub(:attachable_owner_recording, FakeRecording.new(id: "parent-1", recordable_type: "User")) do
              RecordingStudioAttachable::Services::ReplaceAttachmentFile.stub(:call, ->(**) { result }) do
                @controller.stub(:protect_against_forgery?, false) do
                  patch :update, params: {
                    id: attachment_recording.id,
                    redirect_mode: "return_to",
                    return_to: "/users/1",
                    attachment: { signed_blob_id: "blob-1" }
                  }
                end
              end
            end
          end
        end
      end

      assert_redirected_to "/users/1"
      assert_equal 303, @response.status
      assert_equal "File updated", flash[:notice]
    end

    def test_update_revises_metadata_when_signed_blob_id_is_blank
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment")
      result = RecordingStudioAttachable::Services::BaseService::Result.new(success: false, error: "revision failed")
      captured = nil

      with_routing do |set|
        set.draw do
          patch "/attachments/:id", to: "recording_studio_attachable/attachments#update"
          get "/attachments/:id", to: "recording_studio_attachable/attachments#show"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            @controller.define_singleton_method(:attachment_path) { |recording| "/attachments/#{recording.id}" }
            @controller.stub(:current_attachable_actor, :actor) do
              @controller.stub(:current_attachable_impersonator, :impersonator) do
                RecordingStudioAttachable::Services::ReviseAttachmentMetadata.stub(:call, lambda { |**kwargs|
                  captured = kwargs
                  result
                }) do
                  @controller.stub(:protect_against_forgery?, false) do
                    patch :update, params: {
                      id: attachment_recording.id,
                      attachment: {
                        signed_blob_id: "",
                        name: "Updated",
                        description: "New description"
                      }
                    }
                  end
                end
              end
            end
          end
        end
      end

      assert_redirected_to "/attachments/att-1"
      assert_equal "revision failed", flash[:alert]
      assert_equal attachment_recording, captured[:attachment_recording]
      assert_equal "Updated", captured[:name]
      assert_equal "New description", captured[:description]
    end

    FakeVariant = Struct.new(:processed_data, keyword_init: true) do
      def processed
        self
      end

      def download
        yield processed_data if block_given?
        processed_data
      end
    end

    FakeFile = Struct.new(:downloaded_data, keyword_init: true) do
      def download
        yield downloaded_data if block_given?
        downloaded_data
      end
    end

    def test_download_streams_attachment_data
      file = FakeFile.new(downloaded_data: "blob-bytes")
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment_recording = FakeRecording.new(
        id: "att-1",
        recordable_type: "RecordingStudioAttachable::Attachment",
        recordable: attachment
      )

      with_routing do |set|
        set.draw do
          get "/attachments/:id/download", to: "recording_studio_attachable/attachments#download"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            get :download, params: { id: attachment_recording.id }
          end
        end
      end

      assert_response :success
      assert_equal "blob-bytes", @response.body
      assert_equal "attachment; filename=\"hero.png\"; filename*=UTF-8''hero.png", @response.headers["Content-Disposition"]
      assert_equal "image/png", @response.media_type
      assert_equal "sandbox", @response.headers["Content-Security-Policy"]
      assert_equal "nosniff", @response.headers["X-Content-Type-Options"]
    end

    def test_file_streams_attachment_data_inline
      file = FakeFile.new(downloaded_data: "blob-bytes")
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/file", to: "recording_studio_attachable/attachments#file"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            get :file, params: { id: attachment_recording.id }
          end
        end
      end

      assert_response :success
      assert_equal "blob-bytes", @response.body
      assert_equal "inline; filename=\"hero.png\"; filename*=UTF-8''hero.png", @response.headers["Content-Disposition"]
      assert_equal "sandbox", @response.headers["Content-Security-Policy"]
      assert_equal "nosniff", @response.headers["X-Content-Type-Options"]
    end

    def test_file_downloads_types_outside_the_inline_list
      file = FakeFile.new(downloaded_data: "<svg></svg>")
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "icon.svg", "image/svg+xml")
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/file", to: "recording_studio_attachable/attachments#file"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            get :file, params: { id: attachment_recording.id }
          end
        end
      end

      assert_response :success
      assert_includes @response.headers["Content-Disposition"], "attachment"
      assert_equal "sandbox", @response.headers["Content-Security-Policy"]
    end

    def test_file_sends_a_private_day_cache_and_revalidates
      downloads = 0
      blob = Struct.new(:checksum, :created_at, :key).new("abc123==", Time.utc(2026, 1, 2), "blob-key")
      file = FakeFile.new(downloaded_data: "blob-bytes")
      file.define_singleton_method(:blob) { blob }
      file.define_singleton_method(:download) do |&block|
        downloads += 1
        block&.call("blob-bytes")
        "blob-bytes"
      end
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/file", to: "recording_studio_attachable/attachments#file"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            get :file, params: { id: attachment_recording.id }
            assert_response :success
            assert_equal "blob-bytes", @response.body
            etag = @response.headers["ETag"]
            modified = @response.headers["Last-Modified"]
            assert etag.present?
            refute_match(%r{\AW/}, etag)
            assert modified.present?
            assert_private_file_cache

            @request.headers["If-None-Match"] = etag
            @request.headers["If-Modified-Since"] = modified
            get :file, params: { id: attachment_recording.id }
            assert_response :not_modified
            assert_private_file_cache
            assert_equal 1, downloads

            blob.checksum = "other-checksum=="
            @request.headers["If-None-Match"] = nil
            @request.headers["If-Modified-Since"] = nil
            get :file, params: { id: attachment_recording.id }
            assert_response :success
            refute_equal etag, @response.headers["ETag"]
          end
        end
      end
    end

    def test_file_uses_a_public_cache_when_an_anonymous_viewer_may_see_it
      blob = Struct.new(:checksum, :created_at, :key).new("abc123==", Time.utc(2026, 1, 2), "blob-key")
      file = FakeFile.new(downloaded_data: "blob-bytes")
      file.define_singleton_method(:blob) { blob }
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/file", to: "recording_studio_attachable/attachments#file"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, true) do
            RecordingStudioAttachable::PreviewCache.stub(:publicly_visible?, true) do
              get :file, params: { id: attachment_recording.id }
            end
          end
        end
      end

      header = @response.headers["Cache-Control"].to_s
      assert_includes header, "public"
      assert_includes header, "max-age=86400"
      refute_match(/\bprivate\b/, header)
    end

    def test_file_does_not_return_not_modified_when_unauthorized
      file = FakeFile.new(downloaded_data: "secret-bytes")
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/file", to: "recording_studio_attachable/attachments#file"
        end

        @routes = set
        @request.headers["If-None-Match"] = '"abc123=="'

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:authorize_attachment_owner_action!, lambda { |*|
            raise RecordingStudioAttachable::Authorization::OwnerUnavailableError, "Not found"
          }) do
            get :file, params: { id: attachment_recording.id }
          end
        end
      end

      assert_response :not_found
      refute_equal "secret-bytes", @response.body
    end

    def test_preview_streams_processed_variant_inline
      file = Struct.new(:variable?).new(true)
      attachment = Struct.new(:file, :original_filename, :content_type) do
        def preview_target_named(_variant_name)
          FakeVariant.new(processed_data: "preview-bytes")
        end
      end.new(file, "hero.png", "image/png")
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:permit_preview!, false) do
            RecordingStudioAttachable::Services::EnsureImageVariant.stub(:call, ->(variant:) { variant }) do
              get :preview, params: { id: attachment_recording.id, variant_name: "large" }
            end
          end
        end
      end

      assert_response :success
      assert_equal "preview-bytes", @response.body
      assert_equal "inline; filename=\"hero.png\"; filename*=UTF-8''hero.png", @response.headers["Content-Disposition"]
      assert_equal "sandbox", @response.headers["Content-Security-Policy"]
      assert_equal "nosniff", @response.headers["X-Content-Type-Options"]
    end

    def test_preview_of_a_stored_variant_redirects_without_downloading
      steps = []
      service = Object.new
      service.define_singleton_method(:exist?) do |_key|
        steps << :stored
        true
      end
      service.define_singleton_method(:download) { |*| raise "download" }
      service.define_singleton_method(:open) { |*| raise "open" }
      service.define_singleton_method(:download_chunk) { |*| raise "download_chunk" }
      service.define_singleton_method(:public?) { false }

      stored = Object.new
      stored.define_singleton_method(:key) { "variant-key" }
      stored.define_singleton_method(:service) { service }
      stored.define_singleton_method(:url) { |**| "https://cdn.example/variant-key" }

      image = Object.new
      image.define_singleton_method(:attached?) { true }
      image.define_singleton_method(:blob) { stored }

      record = Object.new
      record.define_singleton_method(:image) { image }

      records = Object.new
      records.define_singleton_method(:find_by) { |_attrs| record }

      variation = Object.new
      variation.define_singleton_method(:digest) { "large-digest" }
      named_variant = Object.new
      named_variant.define_singleton_method(:variation) { variation }

      original = Object.new
      original.define_singleton_method(:variant_records) { records }
      original.define_singleton_method(:variant) { |_transformations| named_variant }
      original.define_singleton_method(:service) { service }
      original.define_singleton_method(:key) { "original-key" }

      file = Object.new
      file.define_singleton_method(:attached?) { true }
      file.define_singleton_method(:variable?) { true }
      file.define_singleton_method(:blob) { original }

      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment.define_singleton_method(:variants_allowed?) { raise "variants_allowed?" }
      attachment.define_singleton_method(:preview_target_named) { |_name| raise "preview target" }
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:permit_preview!, lambda { |*|
            steps << :authorized
            false
          }) do
            get :preview, params: { id: attachment_recording.id, variant_name: "large" }
            get :preview, params: { id: attachment_recording.id, variant_name: "large" }
          end
        end
      end

      assert_equal %i[authorized authorized], steps
      refute_includes steps, :stored
      assert_redirected_to "https://cdn.example/variant-key"
    end

    def test_preview_of_a_stored_variant_redirects_to_the_direct_url_in_direct_mode
      previous_mode = RecordingStudioAttachable.configuration.url_mode
      previous_host = RecordingStudioAttachable.configuration.direct_url_host
      RecordingStudioAttachable.configuration.url_mode = :direct
      RecordingStudioAttachable.configuration.direct_url_host = "images.example.test"
      attachment_recording = stored_variant_preview_recording

      with_routing do |set|
        set.draw do
          get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
        end
        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:permit_preview!, false) do
            get :preview, params: { id: attachment_recording.id, variant_name: "large" }
          end
        end
      end

      assert_redirected_to "https://images.example.test/variant-key"
      assert_private_redirect_cache
    ensure
      RecordingStudioAttachable.configuration.url_mode = previous_mode
      RecordingStudioAttachable.configuration.direct_url_host = previous_host
    end

    def test_preview_of_a_stored_variant_falls_back_to_storage_when_direct_host_is_blank
      previous_mode = RecordingStudioAttachable.configuration.url_mode
      previous_host = RecordingStudioAttachable.configuration.direct_url_host
      RecordingStudioAttachable.configuration.url_mode = :direct
      RecordingStudioAttachable.configuration.direct_url_host = nil
      attachment_recording = stored_variant_preview_recording

      with_routing do |set|
        set.draw do
          get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
        end
        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:permit_preview!, false) do
            get :preview, params: { id: attachment_recording.id, variant_name: "large" }
          end
        end
      end

      assert_redirected_to "https://cdn.example/variant-key"
    ensure
      RecordingStudioAttachable.configuration.url_mode = previous_mode
      RecordingStudioAttachable.configuration.direct_url_host = previous_host
    end

    def test_preview_of_a_stored_variant_falls_back_to_storage_in_rails_mode
      previous_mode = RecordingStudioAttachable.configuration.url_mode
      previous_host = RecordingStudioAttachable.configuration.direct_url_host
      RecordingStudioAttachable.configuration.url_mode = :rails
      RecordingStudioAttachable.configuration.direct_url_host = "images.example.test"
      attachment_recording = stored_variant_preview_recording

      with_routing do |set|
        set.draw do
          get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
        end
        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:permit_preview!, false) do
            get :preview, params: { id: attachment_recording.id, variant_name: "large" }
          end
        end
      end

      assert_redirected_to "https://cdn.example/variant-key"
    ensure
      RecordingStudioAttachable.configuration.url_mode = previous_mode
      RecordingStudioAttachable.configuration.direct_url_host = previous_host
    end

    def test_preview_of_a_stored_s3_variant_signs_one_url_for_the_utc_day
      signed = []
      service_class = Class.new
      service_class.define_singleton_method(:name) { "ActiveStorage::Service::S3Service" }
      service = service_class.new
      service.define_singleton_method(:public?) { false }

      stored = Object.new
      stored.define_singleton_method(:key) { "variant-key" }
      stored.define_singleton_method(:checksum) { "checksum" }
      stored.define_singleton_method(:created_at) { Time.utc(2026, 1, 1) }
      stored.define_singleton_method(:service) { service }
      stored.define_singleton_method(:url) do |**options|
        signed << options
        "https://cdn.example/#{options[:time].utc.iso8601}"
      end

      image = Object.new
      image.define_singleton_method(:attached?) { true }
      image.define_singleton_method(:blob) { stored }
      record = Object.new
      record.define_singleton_method(:image) { image }
      records = Object.new
      records.define_singleton_method(:find_by) { |_attrs| record }
      variation = Object.new
      variation.define_singleton_method(:digest) { "large-digest" }
      named_variant = Object.new
      named_variant.define_singleton_method(:variation) { variation }
      original = Object.new
      original.define_singleton_method(:variant_records) { records }
      original.define_singleton_method(:variant) { |_transformations| named_variant }
      file = Object.new
      file.define_singleton_method(:attached?) { true }
      file.define_singleton_method(:variable?) { true }
      file.define_singleton_method(:blob) { original }
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      travel_to Time.utc(2026, 6, 15, 9, 0, 0) do
        with_routing do |set|
          set.draw do
            get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
          end
          @routes = set

          RecordingStudio::Recording.stub(:find, attachment_recording) do
            @controller.stub(:permit_preview!, false) do
              get :preview, params: { id: attachment_recording.id, variant_name: "large" }
              assert_response :redirect
              first = @response.location
              assert_private_redirect_cache

              travel 3.hours
              get :preview, params: { id: attachment_recording.id, variant_name: "large" }
              assert_redirected_to first
            end
          end
        end

        assert_equal Time.utc(2026, 6, 15), signed.first[:time]
        assert_equal "private, max-age=86400", signed.first[:response_cache_control]
        assert_equal signed.first, signed.last
      end
    end

    def test_preview_is_not_found_when_the_attachment_has_no_target
      file = Struct.new(:variable?).new(false)
      attachment = Struct.new(:file).new(file)
      attachment.define_singleton_method(:preview_target_named) { |_name| nil }
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:permit_preview!, false) do
            get :preview, params: { id: attachment_recording.id, variant_name: "large" }
          end
        end
      end

      assert_response :not_found
    end

    def test_preview_is_not_found_when_the_variant_cannot_be_built
      file = Struct.new(:variable?).new(true)
      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      attachment.define_singleton_method(:preview_target_named) { |_name| FakeVariant.new(processed_data: "unused") }
      attachment_recording = FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)

      with_routing do |set|
        set.draw do
          get "/attachments/:id/preview/:variant_name", to: "recording_studio_attachable/attachments#preview"
        end

        @routes = set

        RecordingStudio::Recording.stub(:find, attachment_recording) do
          @controller.stub(:permit_preview!, false) do
            RecordingStudioAttachable::Services::EnsureImageVariant.stub(:call, nil) do
              get :preview, params: { id: attachment_recording.id, variant_name: "large" }
            end
          end
        end
      end

      assert_response :not_found
    end

    private

    def assert_private_file_cache
      header = @response.headers["Cache-Control"].to_s
      assert_includes header, "private"
      assert_includes header, "max-age=86400"
      refute_match(/\bpublic\b/, header)
    end

    def assert_private_redirect_cache
      header = @response.headers["Cache-Control"].to_s
      max_age = header[/max-age=(\d+)/, 1].to_i
      remaining = (Time.now.utc.beginning_of_day + 48.hours - Time.now).to_i

      assert_includes header, "private"
      assert_equal RecordingStudioAttachable::PreviewCache.redirect_max_age, max_age
      assert_operator max_age, :<=, remaining
      assert_operator max_age, :>=, 86_400
      refute_match(/\bpublic\b/, header)
    end

    def stored_variant_preview_recording
      service = Object.new
      service.define_singleton_method(:public?) { false }

      stored = Object.new
      stored.define_singleton_method(:key) { "variant-key" }
      stored.define_singleton_method(:checksum) { "checksum" }
      stored.define_singleton_method(:created_at) { Time.utc(2026, 1, 1) }
      stored.define_singleton_method(:service) { service }
      stored.define_singleton_method(:url) { |**| "https://cdn.example/variant-key" }

      image = Object.new
      image.define_singleton_method(:attached?) { true }
      image.define_singleton_method(:blob) { stored }

      record = Object.new
      record.define_singleton_method(:image) { image }

      records = Object.new
      records.define_singleton_method(:find_by) { |_attrs| record }

      variation = Object.new
      variation.define_singleton_method(:digest) { "large-digest" }
      named_variant = Object.new
      named_variant.define_singleton_method(:variation) { variation }

      original = Object.new
      original.define_singleton_method(:variant_records) { records }
      original.define_singleton_method(:variant) { |_transformations| named_variant }
      original.define_singleton_method(:service) { service }
      original.define_singleton_method(:key) { "original-key" }

      file = Object.new
      file.define_singleton_method(:attached?) { true }
      file.define_singleton_method(:variable?) { true }
      file.define_singleton_method(:blob) { original }

      attachment = Struct.new(:file, :original_filename, :content_type).new(file, "hero.png", "image/png")
      FakeRecording.new(id: "att-1", recordable_type: "RecordingStudioAttachable::Attachment", recordable: attachment)
    end

    def ensure_recording_lookup!
      studio = defined?(RecordingStudio) ? RecordingStudio : Object.const_set(:RecordingStudio, Module.new)
      studio.const_set(:Recording, Class.new) unless defined?(RecordingStudio::Recording)

      return if RecordingStudio::Recording.respond_to?(:find)

      RecordingStudio::Recording.define_singleton_method(:find) { |_id| raise NotImplementedError }
    end
  end
end
