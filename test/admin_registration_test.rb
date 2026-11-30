# frozen_string_literal: true

require "test_helper"

class AdminRegistrationTest < Minitest::Test
  def test_engine_registers_admin_only_when_admin_is_loaded
    source = File.read(File.expand_path("../lib/recording_studio_attachable/engine.rb", __dir__))
    gemspec = File.read(File.expand_path("../recording_studio_attachable.gemspec", __dir__))
    initializer = source[/initializer "recording_studio_attachable\.admin".*?\n  end/m]

    assert_includes initializer, "next unless defined?(RecordingStudioAdmin)"
    assert_includes initializer, "Admin.register!"
    refute_includes initializer, "install_chart_ticks"
    refute_includes gemspec, "recording_studio_admin"

    admin = File.read(File.expand_path("../lib/recording_studio_attachable/admin.rb", __dir__))
    refute_includes admin, "prepend"
    refute_includes admin, "FlatPack::Chart"
    refute File.exist?(File.expand_path("../lib/recording_studio_attachable/admin/chart_ticks.rb", __dir__))
    refute File.exist?(File.expand_path("../lib/recording_studio_attachable/admin/chart_options.rb", __dir__))
    refute File.exist?(File.expand_path("../app/javascript/recording_studio_attachable/byte_chart.js", __dir__))
  end
end
