# frozen_string_literal: true

require "test_helper"
require "recording_studio_admin"
require "recording_studio_attachable/admin"

class AdminRegistrationTest < Minitest::Test
  def setup
    RecordingStudioAdmin.registry.clear!
    RecordingStudioAttachable::Admin.register!
  end

  def test_registers_the_read_only_attachments_section
    section = RecordingStudioAdmin.section_for("attachments")
    screen = RecordingStudioAdmin.screen_for("attachments_usage")
    keys = %w[
      widgets.attachments.storage_used
      widgets.attachments.storage_over_time
      widgets.attachments.uploads_over_time
      widgets.attachments.by_kind
      widgets.attachments.by_content_type
    ]

    assert_equal RecordingStudioAttachable::Admin::Section, section
    assert_equal :site, section.blast_radius
    link_names = section.links.map { |link| link.name.to_s }
    assert_equal ["usage"], link_names
    assert_equal :secondary, section.links.first.style
    assert_equal %i[compact compact compact compact], section.widget_usages.map(&:view_variant)
    assert_equal RecordingStudioAttachable::Admin::UsageScreen, screen
    assert_equal :site, screen.blast_radius
    assert_operator screen, :<, RecordingStudioAdmin::Screen
    refute_operator screen, :<, RecordingStudioAdmin::Resource
    assert_nil screen.table_value
    assert_equal %i[date_range group_by], screen.filters.map(&:key)
    keys.each { |key| assert RecordingStudioAdmin.widget_for(key), key }
    assert_equal keys.last(3), screen.widget_keys
  end

  def test_engine_registers_admin_only_when_admin_is_loaded
    source = File.read(File.expand_path("../lib/recording_studio_attachable/engine.rb", __dir__))
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    initializer = source[/initializer "recording_studio_attachable\.admin".*?\n  end/m]

    assert_includes initializer, "next unless defined?(RecordingStudioAdmin)"
    assert_includes initializer, "Admin.register!"
    refute_includes gemspec, "recording_studio_admin"
  end

  def test_byte_labels_use_binary_units
    assert_equal "1 KB", RecordingStudioAttachable::Admin.format_bytes(1024)
    assert_equal "1 GB", RecordingStudioAttachable::Admin.format_bytes(1024**3)
    assert_equal "1.5 GB", RecordingStudioAttachable::Admin.format_bytes((3 * (1024**3)) / 2)
    assert_equal "1.2 GB", RecordingStudioAttachable::Admin.format_bytes(1_288_490_188)
    assert_equal "1000 Bytes", RecordingStudioAttachable::Admin.format_bytes(1000)
  end

  def test_site_metrics_stay_closed_until_the_site_gate_opens
    context = Object.new
    context.define_singleton_method(:access_recording) { nil }
    context.define_singleton_method(:current_actor) { nil }

    assert_equal false, RecordingStudioAttachable::Admin.site_open?(context)
    assert_equal 0, RecordingStudioAttachable::Admin.scalar(context, "attachments.storage_used")
    assert_equal [], RecordingStudioAttachable::Admin.storage_series(context).first[:data]
    assert_equal [], RecordingStudioAttachable::Admin.kind_series(context).first[:data]
  end
end
