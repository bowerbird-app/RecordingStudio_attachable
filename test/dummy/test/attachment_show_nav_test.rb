# frozen_string_literal: true

require "test_helper"
require "base64"
require "stringio"

class AttachmentShowNavTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
  ).freeze

  setup do
    password = "Password123!"
    @owner = User.create!(
      email: "show-nav-#{SecureRandom.hex(4)}@example.com",
      password: password,
      password_confirmation: password,
      name: "Owner"
    )
    sign_in @owner
    Current.actor = @owner
    workspace = Workspace.create!(name: "Show nav #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @owner)
    bootstrap!(@root, @owner)
    @attachment = attach_png
  end

  teardown do
    Current.actor = nil
  end

  test "the page nav trash button renders at medium size" do
    get recording_studio_attachable.attachment_path(@attachment)

    assert_response :success
    document = Nokogiri::HTML(response.body)
    trash = document.at_css('button[aria-label="Trash attachment"]')
    save = document.at_xpath('//button[normalize-space()="Save"]')

    assert trash, "expected a Trash button in the attachment page nav"
    assert save, "expected the medium Save button on the attachment page"
    assert_equal @attachment.id.to_s, trash.ancestors("form").first["action"][%r{attachments/([^/?]+)}, 1]
    assert_equal "md", button_size(trash)
    assert_equal button_size(save), button_size(trash)
    refute_includes trash["class"], "fp-type-size-sm"
  end

  private

  def button_size(element)
    element["class"][/--control-padding-x-(sm|md|lg)/, 1]
  end

  def attach_png
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new(PNG),
      filename: "photo.png",
      content_type: "image/png"
    )
    attachment = RecordingStudioAttachable::Attachment.build_from_blob(
      blob: blob,
      name: "Nav photo",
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
