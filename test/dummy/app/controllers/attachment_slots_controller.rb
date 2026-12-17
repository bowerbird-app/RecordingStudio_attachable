# frozen_string_literal: true

class AttachmentSlotsController < ApplicationController
  recording_studio_layout { nil }

  def show
    @profile_recording = profile_recording
    @return_to = attachment_slots_path
  end

  private

  def profile_recording
    profile = Profile.first || Profile.create!(title: "Studio profile")
    existing = RecordingStudio::Recording.unscoped.find_by(recordable: profile)
    return existing if existing

    workspace = Workspace.first || Workspace.create!(name: "Studio")
    root = RecordingStudio.root_recording_for(workspace) ||
           RecordingStudio.create_root_recording!(workspace, actor: Current.actor)
    RecordingStudio::Recording.unscoped.find_or_create_by!(
      root_recording_id: root.id,
      parent_recording_id: root.id,
      recordable: profile
    )
  end
end
