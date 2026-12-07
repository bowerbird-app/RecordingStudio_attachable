# frozen_string_literal: true

require "test_helper"
require "base64"
require "stringio"

class IncludeFilesPreloadTest < ActiveSupport::TestCase
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  setup do
    @previous_actor = Current.actor
    password = "Password123!"
    @owner = User.create!(
      email: "preload-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Preload"
    )
    Current.actor = @owner
    workspace = Workspace.create!(name: "Preload #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @owner)
    bootstrap!(@root, @owner)
    @image = attach!("logo.png", "image/png", PNG)
    @file = attach!("notes.pdf", "application/pdf", "%PDF-1.4\n")
  end

  teardown do
    Current.actor = @previous_actor
  end

  test "paged listings preload the file and blob by default" do
    assert_file_preloaded @root.images(per_page: 24), @image
    assert_file_preloaded @root.files(per_page: 24), @file
    assert_file_preloaded @root.attachments(per_page: 24), @image
  end

  test "paged listings with include_files false load the recordable only" do
    assert_recordable_only @root.images(per_page: 24, include_files: false), @image
    assert_recordable_only @root.files(per_page: 24, include_files: false), @file
    assert_recordable_only @root.attachments(per_page: 24, include_files: false), @image
  end

  test "unpaged listings honor include_files" do
    assert_file_preloaded unpaged, @image
    assert_recordable_only unpaged(include_files: false), @image
    assert_recordable_only unpaged(kind: :files, include_files: false), @file
  end

  private

  def unpaged(**options)
    RecordingStudioAttachable::Queries::ForRecording.new(
      recording: @root,
      per_page: 24,
      **options
    ).unpaged
  end

  def assert_file_preloaded(relation, expected)
    child = relation.to_a.find { |recording| recording.id == expected.id }
    recordable = child.recordable
    file = recordable.file_attachment

    assert child.association(:recordable).loaded?
    assert recordable.association(:file_attachment).loaded?
    assert file.association(:blob).loaded?
    assert_equal expected.recordable.name, recordable.name
    assert_equal expected.recordable.original_filename, recordable.original_filename
  end

  def assert_recordable_only(relation, expected)
    child = relation.to_a.find { |recording| recording.id == expected.id }
    recordable = child.recordable

    assert child.association(:recordable).loaded?
    assert_not recordable.association(:file_attachment).loaded?

    assert_no_queries do
      assert_equal expected.recordable.name, recordable.name
      assert_equal expected.recordable.original_filename, recordable.original_filename
    end
  end

  def attach!(filename, content_type, bytes)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(bytes),
      filename: filename,
      content_type: content_type
    )
    attachment = RecordingStudioAttachable::Attachment.build_from_blob(
      blob: blob,
      name: filename,
      root_recording: @root
    )
    RecordingStudio.record!(
      action: "attachment_uploaded",
      recordable: attachment,
      root_recording: @root,
      parent_recording: @root,
      actor: @owner
    ).recording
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
