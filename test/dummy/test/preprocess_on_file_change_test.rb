# frozen_string_literal: true

require "test_helper"
require "base64"
require "digest"
require "stringio"

class PreprocessOnFileChangeTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  setup do
    @user = User.create!(
      email: "preprocess-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      name: "Preprocess"
    )
    sign_in @user
    Current.actor = @user
    workspace = Workspace.create!(name: "Preprocess #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_workspace_access!(@root)
  end

  teardown do
    Current.actor = nil if defined?(Current)
  end

  test "creating an image enqueues preprocessing once" do
    assert_enqueued_jobs 1, only: RecordingStudioAttachable::PreprocessVariantsJob do
      attach_bytes("photo.png", PNG)
    end
  end

  test "replacing the file enqueues preprocessing once" do
    created = attach_bytes("photo.png", PNG)
    recording = RecordingStudio::Recording.find(created.fetch("id"))
    ticket = upload_ticket("next.png", PNG)
    put_upload(ticket, PNG)

    assert_enqueued_jobs 1, only: RecordingStudioAttachable::PreprocessVariantsJob do
      patch recording_studio_attachable.attachment_path(recording),
            params: { attachment: { signed_blob_id: ticket.fetch("signed_id"), name: "Photo" } }
    end

    assert_response :see_other
    replaced = recording.reload.recordable
    assert_equal "next.png", replaced.original_filename
    assert_enqueued_with(job: RecordingStudioAttachable::PreprocessVariantsJob, args: [replaced.id])
  end

  test "saving a different file on an existing image enqueues preprocessing once" do
    created = attach_bytes("photo.png", PNG)
    attachment = RecordingStudio::Recording.find(created.fetch("id")).recordable
    previous_blob_id = attachment.file.blob.id
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(PNG),
      filename: "swapped.png",
      content_type: "image/png"
    )
    attachment.define_singleton_method(:readonly?) { false }
    attachment.define_singleton_method(:raise_immutable_error) { }

    assert_enqueued_jobs 1, only: RecordingStudioAttachable::PreprocessVariantsJob do
      attachment.file.attach(blob)
    end

    assert_equal blob.id, attachment.reload.file.blob.id
    assert_not_equal previous_blob_id, attachment.file.blob.id
    assert_enqueued_with(job: RecordingStudioAttachable::PreprocessVariantsJob, args: [attachment.id])
  end

  private

  def attachments_path
    "/recording_studio_attachable/recordings/#{@root.id}/attachments"
  end

  def attach_bytes(filename, bytes)
    ticket = upload_ticket(filename, bytes)
    put_upload(ticket, bytes)
    post attachments_path, params: { attachments: [{ signed_blob_id: ticket.fetch("signed_id"), name: filename }] }, as: :json
    assert_response :created, response.body
    JSON.parse(response.body).fetch("attachments").first
  end

  def upload_ticket(filename, bytes)
    post recording_studio_attachable.recording_direct_uploads_path(@root),
         params: {
           blob: {
             filename: filename,
             byte_size: bytes.bytesize,
             checksum: Base64.strict_encode64(Digest::MD5.digest(bytes)),
             content_type: "image/png"
           }
         },
         as: :json
    assert_response :success, response.body
    JSON.parse(response.body)
  end

  def put_upload(ticket, bytes)
    uri = URI(ticket.dig("direct_upload", "url"))
    put "#{uri.path}?#{uri.query}", params: bytes, headers: ticket.dig("direct_upload", "headers")
    assert_response :no_content, response.body
  end

  def grant_workspace_access!(root)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor: @user)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end
end
