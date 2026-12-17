# frozen_string_literal: true

require "test_helper"

class SlotsTest < Minitest::Test
  PARENT = {
    allowed_content_types: ["image/*", "application/pdf"],
    max_file_size: 25.megabytes,
    max_file_count: 20,
    max_image_longest_side: 8_000,
    slots: {
      avatar: {
        cardinality: :one,
        allowed_content_types: %w[image/png image/jpeg image/webp],
        max_file_size: 5.megabytes,
        max_image_longest_side: 512
      },
      background: { cardinality: :one },
      gallery: { max_file_count: 10 }
    }
  }.freeze

  def test_declaration_rejects_blank_names_duplicates_and_bad_cardinality
    slots = RecordingStudioAttachable::Slots

    blank = assert_raises(ArgumentError) { slots.validate_declaration!("" => {}) }
    assert_includes blank.message, "slot name is blank"

    shape = assert_raises(ArgumentError) { slots.validate_declaration!(avatar: "one") }
    assert_includes shape.message, "must be a Hash"

    bad = assert_raises(ArgumentError) { slots.validate_declaration!(avatar: { cardinality: :several }) }
    assert_includes bad.message, "must be :one or :many"

    duplicate = assert_raises(ArgumentError) { slots.validate_declaration!(avatar: {}, "avatar" => {}) }
    assert_includes duplicate.message, "more than once"

    empty = assert_raises(ArgumentError) { slots.validate_declaration!({}) }
    assert_includes empty.message, "at least one slot"

    missing = assert_raises(ArgumentError) { RecordingStudio::Capabilities::Attachable.to(slots: nil) }
    assert_includes missing.message, "must be a Hash"
  end

  def test_a_slot_inherits_parent_limits_and_overrides_its_own
    resolved = RecordingStudioAttachable::Slots.resolve_write(PARENT, slot: :avatar)

    assert_equal "avatar", resolved[:slot]
    assert_equal :one, resolved[:cardinality]
    assert_equal %w[image/png image/jpeg image/webp], resolved[:options][:allowed_content_types]
    assert_equal 5.megabytes, resolved[:options][:max_file_size]
    assert_equal 512, resolved[:options][:max_image_longest_side]
    assert_equal 20, resolved[:options][:max_file_count]
    refute resolved[:options].key?(:slots)

    background = RecordingStudioAttachable::Slots.resolve_write(PARENT, slot: "background")
    assert_equal ["image/*", "application/pdf"], background[:options][:allowed_content_types]
    assert_equal 25.megabytes, background[:options][:max_file_size]

    gallery = RecordingStudioAttachable::Slots.resolve_write(PARENT, slot: :gallery)
    assert_equal :many, gallery[:cardinality]
    assert_equal 10, gallery[:options][:max_file_count]
  end

  def test_writes_require_a_declared_slot_and_reads_do_not_filter_a_blank_slot
    slots = RecordingStudioAttachable::Slots

    required = assert_raises(ArgumentError) { slots.resolve_write(PARENT, slot: nil) }
    assert_includes required.message, "slot is required"

    unknown = assert_raises(ArgumentError) { slots.resolve_write(PARENT, slot: :nope) }
    assert_includes unknown.message, "Unknown slot nope"

    untyped = assert_raises(ArgumentError) { slots.resolve_write({ max_file_size: 1 }, slot: :avatar) }
    assert_includes untyped.message, "does not use attachment slots"
    assert_nil slots.resolve_write({ max_file_size: 1 }, slot: nil)[:slot]

    assert_nil slots.resolve_read(PARENT, slot: nil)[:slot]
    assert_equal "avatar", slots.resolve_read(PARENT, slot: :avatar)[:slot]
    assert slots.one?(PARENT, slot: :avatar)
    refute slots.one?(PARENT, slot: :gallery)
    refute slots.one?({ max_file_size: 1 }, slot: :avatar)
  end

  def test_a_slot_image_cap_is_the_cap_image_limits_reads
    options = RecordingStudioAttachable::Slots.resolve_write(PARENT, slot: :avatar)[:options]
    caps = RecordingStudioAttachable::ImageLimits.caps_for(options)

    assert_equal 512, caps[:max_longest_side]
  end
end
