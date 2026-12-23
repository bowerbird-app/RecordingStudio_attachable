# frozen_string_literal: true

require "test_helper"
require "base64"
require "stringio"

class StoredVariantUrlTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  setup do
    skip "libvips is not available" unless vips_available?

    password = "Password123!"
    @owner = User.create!(
      email: "stored-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Stored"
    )
    sign_in @owner
    Current.actor = @owner
    @workspace = Workspace.create!(name: "Stored #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @owner)
    bootstrap!(@root, @owner)
  end

  teardown do
    Current.actor = nil
  end

  test "an authorized processed variant matches the preview redirect and the utc day" do
    recording = processed_image("photo.png", :large)
    direct = nil

    travel_to Time.utc(2026, 6, 15, 12, 0, 0) do
      direct = signed_url(recording, :large)
      again = signed_url(recording, :large)
      assert_equal direct, again
      refute_includes direct, "/preview/"

      get recording_studio_attachable.attachment_preview_file_path(recording, variant_name: "large")
      assert_response :redirect
      assert_equal direct, response.location

      get recording_studio_attachable.attachment_path(recording)
      assert_response :success
      assert_includes response.body, URI.parse(direct).path
    end

    travel_to Time.utc(2026, 6, 16, 12, 0, 0) do
      refute_equal direct, signed_url(recording, :large)
    end
  end

  test "direct mode stored variant urls use the host and rails mode stays signed" do
    configuration = RecordingStudioAttachable.configuration
    previous_mode = configuration.url_mode
    previous_host = configuration.direct_url_host
    recording = processed_image("direct.png", :med)
    blob = recording.recordable.preview_target_named(:med).image.blob
    expected = "https://images.example.test/#{blob.key}"
    helper = helper_for(@owner)

    configuration.url_mode = :direct
    configuration.direct_url_host = "images.example.test"
    ActiveStorage::Current.url_options = storage_url_options

    assert_equal expected, RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: true)
    urls = RecordingStudioAttachable.stored_variant_urls([recording], :med, authorized: true)
    assert_equal expected, urls.fetch(recording)
    RecordingStudioAttachable::StoredVariantUrlCache.reset
    helper.prepare_stored_variant_urls([recording], :med)
    assert_equal expected, helper.stored_attachment_variant_url(recording, :med)

    configuration.direct_url_host = nil
    RecordingStudioAttachable::StoredVariantUrlCache.reset
    without_host = RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: true)
    refute_equal expected, without_host
    assert_includes without_host, "/rails/active_storage/"

    configuration.url_mode = :rails
    configuration.direct_url_host = "images.example.test"
    RecordingStudioAttachable::StoredVariantUrlCache.reset
    rails_url = RecordingStudioAttachable.stored_variant_url(recording, :med, authorized: true)
    refute_equal expected, rails_url
    assert_includes rails_url, "/rails/active_storage/"
  ensure
    configuration.url_mode = previous_mode
    configuration.direct_url_host = previous_host
    RecordingStudioAttachable::StoredVariantUrlCache.reset
  end

  test "unprocessed unauthorized anonymous and no actor stay off the storage url" do
    ready = processed_image("ready.png", :med)
    waiting = attach_png("waiting.png")
    outsider = User.create!(
      email: "outsider-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      name: "Outsider"
    )

    assert_nil RecordingStudioAttachable.stored_variant_url(waiting, :med, authorized: true)
    assert signed_url(ready, :med).present?
    assert_nil RecordingStudioAttachable::PreviewPaths.stored_url(ready, :med, Object.new)
    assert_nil RecordingStudioAttachable::PreviewPaths.stored_url(ready, :med, viewer_context(nil))
    assert_nil RecordingStudioAttachable::PreviewPaths.stored_url(ready, :med, viewer_context(outsider))
    assert_equal signed_url(ready, :med), RecordingStudioAttachable::PreviewPaths.stored_url(ready, :med, viewer_context(@owner))
  end

  test "a batch loads every variant in one query and skips unprocessed rows" do
    ready = processed_image("batch-ready.png", :med)
    waiting = attach_png("batch-waiting.png")
    other = processed_image("batch-other.png", :med)
    recordings = [ready, waiting, other].map { |recording| RecordingStudio::Recording.find(recording.id) }

    urls = nil
    queries = capture_queries do
      ActiveStorage::Current.url_options = storage_url_options
      urls = RecordingStudioAttachable.stored_variant_urls(recordings, :med, authorized: true)
    end

    assert urls.fetch(recordings[0]).present?
    assert_nil urls.fetch(recordings[1])
    assert urls.fetch(recordings[2]).present?
    assert_equal 1, queries.count { |sql| sql.include?("active_storage_variant_records") }
  end

  test "grid list and picker query counts do not grow with the image count" do
    get recording_studio_attachable.recording_attachments_path(@root, view: :grid, kind: :images)

    assert_equal page_queries(2, :grid, :med), page_queries(6, :grid, :med)
    assert_equal page_queries(2, :list, :square_small), page_queries(6, :list, :square_small)
    assert_equal picker_queries(2), picker_queries(6)
  end

  test "picker thumbnails are storage urls and saved variant urls stay on the preview path" do
    recording = processed_image("picker.png", :square_small)
    %i[small med large].each { |name| recording.recordable.preview_target_named(name).processed }

    get recording_studio_attachable.recording_attachment_picker_path(@root)
    assert_response :success
    item = JSON.parse(response.body).fetch("items").find { |row| row.fetch("id") == recording.id }

    assert_includes item.fetch("thumbnail_url"), "/rails/active_storage/"
    %w[small medium large].each do |name|
      url = item.dig("payload", "variant_urls", name)
      assert_includes url, "/preview/"
      refute_includes url, "active_storage"
    end
  end

  private

  def vips_available?
    require "vips"
    Vips::Image.new_from_buffer(PNG, "")
    true
  rescue LoadError, Vips::Error
    false
  end

  def signed_url(recording, variant_name)
    ActiveStorage::Current.url_options = storage_url_options
    RecordingStudioAttachable.stored_variant_url(recording, variant_name, authorized: true)
  end

  def storage_url_options
    { protocol: "http://", host: "www.example.com", port: 80 }
  end

  def viewer_context(actor)
    context = Object.new
    context.define_singleton_method(:current_attachable_actor) { actor }
    context.define_singleton_method(:capability_options_for) { |_recording| {} }
    context
  end

  def helper_for(actor)
    helper = Object.new
    helper.extend(RecordingStudioAttachable::ApplicationHelper)
    helper.define_singleton_method(:current_attachable_actor) { actor }
    helper.define_singleton_method(:capability_options_for) { |_recording| {} }
    helper
  end

  def page_queries(count, view, variant)
    root = fresh_root
    count.times do |index|
      processed_image("#{view}-#{index}.png", variant, root)
    end
    queries = capture_queries do
      get recording_studio_attachable.recording_attachments_path(root, view: view, kind: :images)
    end
    assert_response :success
    assert_operator response.body.scan("/rails/active_storage/").length, :>=, count
    assert_equal 1, queries.count { |sql| sql.include?("attachment__id") }
    queries.length
  end

  def picker_queries(count)
    root = fresh_root
    count.times { |index| processed_image("picker-#{index}.png", :square_small, root) }
    queries = capture_queries do
      get recording_studio_attachable.recording_attachment_picker_path(root)
    end
    assert_response :success
    assert_equal count, JSON.parse(response.body).fetch("items").count { |item|
      item.fetch("thumbnail_url").include?("/rails/active_storage/")
    }
    assert_equal 1, queries.count { |sql| sql.include?("attachment__id") }
    queries.length
  end

  def fresh_root
    workspace = Workspace.create!(name: "Batch #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: @owner)
    bootstrap!(root, @owner)
    root
  end

  def processed_image(filename, variant_name, root = @root)
    recording = attach_png(filename, root)
    recording.recordable.preview_target_named(variant_name).processed
    recording
  end

  def attach_png(filename, root = @root)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(PNG),
      filename: filename,
      content_type: "image/png"
    )
    attachment = RecordingStudioAttachable::Attachment.build_from_blob(
      blob: blob,
      name: filename,
      root_recording: root
    )
    RecordingStudio.record!(
      action: "attachment_uploaded",
      recordable: attachment,
      root_recording: root,
      parent_recording: root,
      actor: @owner
    ).recording
  end

  def capture_queries
    queries = []
    callback = lambda do |_name, _started, _finished, _id, payload|
      next if payload[:name].to_s == "SCHEMA" || payload[:cached]

      queries << payload[:sql].to_s.gsub(/\s+/, " ")
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    queries
  end

  def bootstrap!(recording, actor)
    authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = authorizer
  end
end
