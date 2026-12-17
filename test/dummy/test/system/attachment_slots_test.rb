# frozen_string_literal: true

require "application_system_test_case"

class AttachmentSlotsSystemTest < ApplicationSystemTestCase
  # The browser runs in another thread and cannot see an open transaction.
  self.use_transactional_tests = false

  setup do
    @user = User.find_by(email: "admin@admin.com") || User.create!(
      email: "admin@admin.com", password: "Password", password_confirmation: "Password", name: "Avery"
    )
    Current.actor = @user
    login_as @user, scope: :user
  end

  test "avatar and background uploads refresh their own frames" do
    recording = shown_profile_recording
    clear_attachments!(recording)
    visit attachment_slots_path

    avatar_modal = "attachable-upload-modal-#{recording.id}-avatar"
    background_modal = "attachable-upload-modal-#{recording.id}-background"
    assert_selector "##{avatar_modal}", visible: :all
    assert_selector "##{background_modal}", visible: :all
    assert_no_selector "#attachable-upload-modal-#{recording.id}", visible: :all

    upload_in_modal(avatar_modal, "slot-avatar-#{SecureRandom.hex(4)}.png")
    within "#avatar-slot" do
      assert_button "Change", wait: 10
      assert_selector "img[src]", wait: 10
    end
    within "#background-slot" do
      assert_button "Add"
      assert_no_selector "img[src]"
    end

    upload_in_modal(background_modal, "slot-background-#{SecureRandom.hex(4)}.png")
    within "#background-slot" do
      assert_button "Change", wait: 10
      assert_selector "img[src]", wait: 10
    end
    within "#avatar-slot" do
      assert_button "Change"
      assert_selector "img[src]"
    end
  end

  private

  def upload_in_modal(modal_id, filename)
    section = modal_id.end_with?("-background") ? "#background-slot" : "#avatar-slot"
    within section do
      click_on "Add"
    end

    within "##{modal_id}" do
      assert_text "Upload a file", wait: 10
      attach_file png_file(filename), make_visible: true
    end

    assert_no_selector "##{modal_id}", visible: true, wait: 20
  end

  def shown_profile_recording
    visit attachment_slots_path
    profile = Profile.first
    raise "slots page did not create a profile" if profile.nil?

    recording = RecordingStudio::Recording.unscoped.find_by!(recordable: profile)
    grant_workspace_access!(recording.root_recording)
    recording
  end

  def clear_attachments!(recording)
    %i[avatar background gallery].each do |slot|
      existing = recording.attachments(scope: :direct, slot: slot, per_page: 50).to_a
      next if existing.empty?

      removed = recording.remove_attachments(attachment_recordings: existing, actor: @user, slot: slot)
      raise "could not remove #{slot}" if removed.blank?
    end
  end

  def png_file(name)
    path = Rails.root.join("tmp", name)
    FileUtils.mkdir_p(path.dirname)
    File.binwrite(path, Base64.decode64(TINY_PNG))
    path.to_s
  end

  def grant_workspace_access!(root)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: root, actor: @user)
    return if result.success?
    return if result.error.to_s.match?(/already exists/i)

    raise result.error
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end

  TINY_PNG = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
end
