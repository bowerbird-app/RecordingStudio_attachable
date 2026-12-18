# frozen_string_literal: true

require "test_helper"

class FlatPackModalTest < Minitest::Test
  def test_reads_modal_id_from_params
    assert_equal "pk-editor-xl", id_from(params: { modal_id: "pk-editor-xl" }, headers: {})
    assert_equal "pk-editor", id_from(params: { modal_id: "pk-editor" }, headers: {})
  end

  def test_reads_modal_id_from_the_navigable_turbo_frame
    assert_equal "pk-editor-xl", id_from(params: {}, headers: { "Turbo-Frame" => "pk-editor-xl-screen" })
  end

  def test_prefers_the_param_over_the_frame
    assert_equal(
      "pk-editor-md",
      id_from(params: { modal_id: "pk-editor-md" }, headers: { "Turbo-Frame" => "pk-editor-xl-screen" })
    )
  end

  def test_ignores_top_frames_and_blank_values
    assert_nil id_from(params: {}, headers: { "Turbo-Frame" => "_top" })
    assert_nil id_from(params: { modal_id: "" }, headers: {})
    assert_nil id_from(params: { modal_id: "bad id" }, headers: {})
  end

  private

  def id_from(params:, headers:)
    RecordingStudioAttachable::FlatPackModal.id_from(params: params, headers: headers)
  end
end
