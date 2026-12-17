# frozen_string_literal: true

require "test_helper"
require "base64"
require "digest"
require "stringio"
require Rails.root.join("../../test/support/oversized_png")

class AttachmentSlotsTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

  setup do
    @previous_actor = Current.actor
    password = "Password123!"
    @owner = User.create!(
      email: "slots-owner-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Owner"
    )
    @viewer = User.create!(
      email: "slots-viewer-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Viewer"
    )
    sign_in @owner
    Current.actor = @owner
    workspace = Workspace.create!(name: "Slots #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @owner)
    bootstrap!(@root, @owner)
    grant!(@viewer, :view)
    @profile = @root.record(Profile, actor: @owner) { |profile| profile.title = "Studio profile" }
  end

  teardown do
    Current.actor = @previous_actor
  end

  test "the slots page renders avatar and background as separate modals" do
    get attachment_slots_path

    assert_response :success
    assert_select "link[rel=stylesheet]"
    assert_select "script"
    assert_includes response.body, "Avatar"
    assert_includes response.body, "Background"
    assert_includes response.body, %(id="attachable-upload-modal-#{@profile.id}-avatar")
    assert_includes response.body, %(id="attachable-upload-modal-#{@profile.id}-background")
    assert_includes response.body, "profile-avatar"
    assert_includes response.body, "profile-background"
    refute_includes response.body, %(id="attachable-upload-modal-#{@profile.id}")
  end

  test "direct upload enforces the slot and a viewer cannot upload" do
    post recording_studio_attachable.recording_direct_uploads_path(@profile, slot: :avatar),
         params: blob_params,
         as: :json
    assert_response :success, response.body
    assert_equal "avatar", ActiveStorage::Blob.find_signed!(JSON.parse(response.body).fetch("signed_id"), purpose: :attachable_upload).metadata["slot"]

    post recording_studio_attachable.recording_direct_uploads_path(@profile),
         params: blob_params,
         as: :json
    assert_response :unprocessable_content
    assert_includes response.body, "slot is required"

    post recording_studio_attachable.recording_direct_uploads_path(@profile, slot: :nope),
         params: blob_params,
         as: :json
    assert_response :unprocessable_content
    assert_includes response.body, "Unknown slot nope"

    post recording_studio_attachable.recording_direct_uploads_path(@root, slot: :avatar),
         params: blob_params,
         as: :json
    assert_response :unprocessable_content
    assert_includes response.body, "does not use attachment slots"

    post recording_studio_attachable.recording_direct_uploads_path(@profile, slot: :avatar),
         params: blob_params(content_type: "application/pdf", filename: "notes.pdf"),
         as: :json
    assert_response :unprocessable_content
    assert_includes response.body, "not allowed"

    post recording_studio_attachable.recording_direct_uploads_path(@profile, slot: :avatar),
         params: blob_params(byte_size: 6.megabytes),
         as: :json
    assert_response :unprocessable_content
    assert_includes response.body, "maximum file size"

    post recording_studio_attachable.recording_direct_uploads_path(@profile, slot: :background),
         params: blob_params(byte_size: 6.megabytes),
         as: :json
    assert_response :success, response.body

    sign_in @viewer
    post recording_studio_attachable.recording_direct_uploads_path(@profile, slot: :avatar),
         params: blob_params,
         as: :json
    assert_response :unprocessable_content
    assert_includes response.body, "Not authorized"
  end

  test "a one slot replaces in place and a many slot keeps each file" do
    first = attach!(:avatar, filename: "first.png")
    second = attach!(:avatar, filename: "second.png")

    assert second.success?, second.error.to_s
    assert_equal first.value.id, second.value.id
    assert_equal "avatar", second.value.recordable.slot
    assert_equal "second.png", second.value.recordable.original_filename
    assert_equal "avatar", RecordingStudioAttachable::Attachment.find(first.value.recordable_id).slot
    assert_equal 1, @profile.attachments(slot: :avatar).count
    assert_equal second.value.id, @profile.attachment(slot: :avatar).id
    assert @profile.has_attachments?(slot: :avatar)
    refute @profile.has_attachments?(slot: :background)

    one = issued_blob(:avatar)
    two = issued_blob(:avatar, filename: "pair.png")
    batch = RecordingStudioAttachable::Services::RecordAttachmentUploads.call(
      parent_recording: @profile,
      actor: @owner,
      slot: :avatar,
      attachments: [{ signed_blob_id: signed_id(one) }, { signed_blob_id: signed_id(two) }]
    )
    assert batch.failure?
    assert_includes batch.error.to_s, "one file at a time"

    gallery_a = attach!(:gallery, filename: "one.png")
    gallery_b = attach!(:gallery, filename: "two.png")
    assert gallery_a.success?, gallery_a.error.to_s
    assert gallery_b.success?, gallery_b.error.to_s
    assert_not_equal gallery_a.value.id, gallery_b.value.id
    assert_equal 2, @profile.attachments(slot: :gallery).count
    assert_equal [gallery_a.value.id, gallery_b.value.id].sort, @profile.images(slot: :gallery).map(&:id).sort

    blobs = Array.new(11) { |index| issued_blob(:gallery, filename: "g#{index}.png") }
    too_many = RecordingStudioAttachable::Services::RecordAttachmentUploads.call(
      parent_recording: @profile,
      actor: @owner,
      slot: :gallery,
      attachments: blobs.map { |blob| { signed_blob_id: signed_id(blob) } }
    )
    assert too_many.failure?
    assert_includes too_many.error.to_s, "10"

    stolen = issued_blob(:gallery, filename: "stolen.png")
    moved = RecordingStudioAttachable::Services::RecordAttachmentUpload.call(
      parent_recording: @profile,
      signed_blob_id: signed_id(stolen),
      actor: @owner,
      slot: :avatar
    )
    assert moved.failure?
    assert_includes moved.error.to_s, "not issued for this slot"
  end

  test "trashing a one slot frees it and restoring into an occupied slot is refused" do
    original = attach!(:avatar, filename: "original.png")
    removed = RecordingStudioAttachable::Services::RemoveAttachment.call(
      attachment_recording: original.value,
      actor: @owner,
      slot: :avatar
    )
    assert removed.success?, removed.error.to_s
    assert_nil @profile.attachment(slot: :avatar)

    fresh = attach!(:avatar, filename: "fresh.png")
    assert fresh.success?, fresh.error.to_s
    assert_not_equal original.value.id, fresh.value.id
    assert_equal "avatar", fresh.value.recordable.slot

    restored = RecordingStudioAttachable::Services::RestoreAttachment.call(
      attachment_recording: original.value,
      actor: @owner
    )
    assert restored.failure?
    assert_includes restored.error.to_s, "already has a file"

    viewer = RecordingStudioAttachable::Services::RecordAttachmentUpload.call(
      parent_recording: @profile,
      signed_blob_id: signed_id(issued_blob(:avatar, filename: "viewer.png")),
      actor: @viewer,
      slot: :avatar
    )
    assert viewer.failure?
  end

  test "a tighter image cap on the slot refuses the upload" do
    wide = OversizedPng.bytes(8, 8, valid: true)
    with_avatar_side_cap(2) do
      result = attach!(:avatar, filename: "wide.png", bytes: wide)
      assert result.failure?
      assert_includes result.error.to_s, "too big"
    end

    restored = attach!(:avatar, filename: "ok.png", bytes: wide)
    assert restored.success?, restored.error.to_s
  end

  test "api upload attach and list use the slot and still require upload rights" do
    Rails.application.routes.default_url_options[:host] = "example.com"
    refused = assert_raises(RecordingStudioApi::InvalidActionInputError) do
      RecordingStudioAttachable::Api::AttachmentActions::CreateUpload.call(
        api_context(slot: "avatar", rights_confirmed: false)
      )
    end
    assert_includes refused.message, "right to upload"

    missing = assert_raises(RecordingStudioApi::InvalidActionInputError) do
      RecordingStudioAttachable::Api::AttachmentActions::CreateUpload.call(api_context(slot: nil))
    end
    assert_includes missing.message, "slot is required"

    ticket = RecordingStudioAttachable::Api::AttachmentActions::CreateUpload.call(api_context(slot: "avatar"))
    blob = ActiveStorage::Blob.find_signed!(ticket.fetch(:signed_blob_id), purpose: :attachable_upload)
    blob.upload(StringIO.new(PNG))

    attached = RecordingStudioAttachable::Api::AttachmentActions::Attach.call(
      api_context(slot: "avatar", signed_blob_id: ticket.fetch(:signed_blob_id), filename: nil, byte_size: nil, checksum: nil, content_type: nil)
    )
    assert_equal "avatar", attached.fetch(:slot)
    assert_equal @profile.attachment(slot: :avatar).id.to_s, attached.fetch(:id)

    listed = RecordingStudioAttachable::Api::AttachmentActions::ListAttachments.call(api_context(slot: "avatar", filename: nil, byte_size: nil, checksum: nil, content_type: nil, rights_confirmed: nil))
    assert_equal ["avatar"], listed.fetch(:attachments).map { |row| row.fetch(:slot) }

    stranger = User.create!(
      email: "slots-stranger-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      name: "Stranger"
    )
    denied = assert_raises(RecordingStudioApi::AuthorizationError) do
      RecordingStudioAttachable::Api::AttachmentActions::ListAttachments.call(
        api_context(actor: stranger, slot: "avatar", filename: nil, byte_size: nil, checksum: nil, content_type: nil, rights_confirmed: nil)
      )
    end
    assert denied.message.present?

    assert_equal :view, RecordingStudioAttachable::Api.role_for(:list_attachments)
  end

  private

  def blob_params(filename: "photo.png", content_type: "image/png", byte_size: PNG.bytesize)
    { blob: { filename: filename, byte_size: byte_size, checksum: checksum(PNG), content_type: content_type } }
  end

  def checksum(bytes)
    Base64.strict_encode64(Digest::MD5.digest(bytes))
  end

  def issued_blob(slot, filename: "photo.png", content_type: "image/png", bytes: PNG)
    blob = RecordingStudioAttachable::DirectUpload.prepare!(
      recording: @profile,
      actor: @owner,
      filename: filename,
      byte_size: bytes.bytesize,
      checksum: checksum(bytes),
      content_type: content_type,
      slot: slot
    )
    blob.upload(StringIO.new(bytes))
    blob
  end

  def signed_id(blob)
    RecordingStudioAttachable::DirectUpload.sign(blob)
  end

  def attach!(slot, filename:, bytes: PNG)
    blob = issued_blob(slot, filename: filename, bytes: bytes)
    RecordingStudioAttachable::Services::RecordAttachmentUpload.call(
      parent_recording: @profile,
      signed_blob_id: signed_id(blob),
      actor: @owner,
      name: filename,
      slot: slot
    )
  end

  def api_context(actor: @owner, slot: "avatar", rights_confirmed: true, filename: "photo.png", byte_size: PNG.bytesize, checksum: checksum(PNG), content_type: "image/png", **extra)
    params = {
      filename: filename,
      byte_size: byte_size,
      checksum: checksum,
      content_type: content_type,
      rights_confirmed: rights_confirmed,
      slot: slot
    }.merge(extra)
    Struct.new(:recording, :actor, :params, keyword_init: true).new(recording: @profile, actor: actor, params: params)
  end

  def with_avatar_side_cap(side)
    config = RecordingStudio.configuration
    store = config.instance_variable_get(:@capability_options)
    key = [:attachable, "Profile"]
    original = store[key].deep_dup
    tightened = original.deep_dup
    tightened[:slots][:avatar][:max_image_longest_side] = side
    store[key] = tightened
    yield
  ensure
    store[key] = original if defined?(original) && original
  end

  def bootstrap!(recording, actor)
    authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = authorizer
  end

  def grant!(actor, role)
    authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.grant_access(
      recording: @root,
      actor: actor,
      role: role,
      manager_actor: @owner
    )
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = authorizer
  end
end
