# frozen_string_literal: true

require "test_helper"
require "fileutils"
require "tmpdir"
require "generators/recording_studio_attachable/install/install_generator"

class InstallGeneratorTest < Minitest::Test
  def with_temp_app
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "app/assets/tailwind"))
      FileUtils.mkdir_p(File.join(dir, "app/javascript/controllers"))
      FileUtils.mkdir_p(File.join(dir, "config"))
      File.write(File.join(dir, "config/importmap.rb"), "pin_all_from 'app/javascript/controllers', under: 'controllers'\n")
      File.write(File.join(dir, "app/javascript/application.js"), "import \"controllers\"\n")
      File.write(
        File.join(dir, "app/javascript/controllers/index.js"),
        "import { application } from \"controllers/application\"\nimport { eagerLoadControllersFrom } from \"@hotwired/stimulus-loading\"\n"
      )
      yield dir
    end
  end

  def build_generator(destination_root, options = {})
    RecordingStudioAttachable::Generators::InstallGenerator.new([], options, destination_root: destination_root)
  end

  def test_mount_engine_uses_configured_mount_path
    generator = build_generator("/tmp", mount_path: "/studio/files")
    routes = []

    generator.stub(:route, ->(value) { routes << value }) do
      generator.mount_engine
    end

    assert_equal ['mount RecordingStudioAttachable::Engine, at: "/studio/files"'], routes
  end

  def test_add_tailwind_source_injects_attachable_sources
    with_temp_app do |dir|
      css_path = File.join(dir, "app/assets/tailwind/application.css")
      File.write(css_path, "@import \"tailwindcss\";\n")

      generator = build_generator(dir)
      Rails.stub(:root, Pathname.new(dir)) { generator.add_tailwind_source }

      css = File.read(css_path)
      assert_includes css, "recording_studio_attachable/app/views/**/*.erb"
      assert_includes css, "flat_pack/app/components"
    end
  end

  def test_add_importmap_entries_appends_engine_pin_and_javascript_wiring
    with_temp_app do |dir|
      generator = build_generator(dir)
      Rails.stub(:root, Pathname.new(dir)) { generator.add_importmap_entries }

      importmap = File.read(File.join(dir, "config/importmap.rb"))
      application_js = File.read(File.join(dir, "app/javascript/application.js"))
      controllers_index = File.read(File.join(dir, "app/javascript/controllers/index.js"))

      assert_includes importmap, "@rails/activestorage"
      assert_includes importmap, "controllers/recording_studio_attachable"
      assert_includes importmap, <<~RUBY
        pin "recording_studio_attachable/tiptap/attachment_image_addon",
          to: "recording_studio_attachable/tiptap/attachment_image_addon.js",
          preload: false
      RUBY
      assert_includes importmap, "RecordingStudioAttachable::Engine.root"
      assert_includes importmap, 'to: "controllers/recording_studio_attachable"'
      assert_includes application_js, "import * as ActiveStorage from \"@rails/activestorage\"\nActiveStorage.start()\n"
      assert_not_includes application_js, "recording_studio_attachable/tiptap/attachment_image_addon"
      assert_includes controllers_index, "eagerLoadControllersFrom(\"controllers/recording_studio_attachable\", application)\n"
    end
  end

  def test_initializer_template_defaults_to_blank_layout_and_mentions_override
    initializer_template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_attachable/install/templates/recording_studio_attachable_initializer.rb",
        __dir__
      )
    )

    assert_includes initializer_template, 'config.layout = "application"'
    assert_includes initializer_template, "recording_studio/default_layout"
    assert_not_includes initializer_template, "config.layout = :blank"
  end

  def test_install_docs_describe_recording_studio_4_hierarchy_setup
    install_docs = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_attachable/install/templates/INSTALL.md",
        __dir__
      )
    )

    readme = File.read(File.expand_path("../README.md", __dir__))
    short_install = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_attachable/install/INSTALL.md",
        __dir__
      )
    )

    [install_docs, readme, short_install].each do |docs|
      assert_includes docs, 'import: "recording_studio_attachable/tiptap/attachment_image_addon"'
      assert_includes docs, "preload: false"
      assert_includes docs, "application.js"
      assert_includes docs, "v0.2.22"
    end
    assert_includes install_docs, "Recording Studio 7 (`>= 7.0, < 8.0`)"
    assert_includes install_docs, "recording_studio_recordable"
    assert_includes install_docs, "allowed_parent_types"
    assert_includes install_docs, "RecordingStudioAttachable::Attachment"
    assert_includes install_docs, ":attachable"
    assert_not_includes install_docs, "Register `RecordingStudioAttachable::Attachment` in `RecordingStudio.configure`"
  end

  def test_restrict_active_storage_routes_is_off_unless_the_flag_is_passed
    with_host_config do |dir|
      application = File.read(File.join(dir, "config/application.rb"))
      routes = File.read(File.join(dir, "config/routes.rb"))

      generator = build_generator(dir)
      Rails.stub(:root, Pathname.new(dir)) { generator.apply_active_storage_route_restriction }

      assert_equal application, File.read(File.join(dir, "config/application.rb"))
      assert_equal routes, File.read(File.join(dir, "config/routes.rb"))
    end
  end

  def test_restrict_active_storage_routes_writes_the_flag_once
    with_host_config do |dir|
      generator = build_generator(dir, restrict_active_storage_routes: true)
      Rails.stub(:root, Pathname.new(dir)) do
        generator.apply_active_storage_route_restriction
        generator.apply_active_storage_route_restriction
      end

      application = File.read(File.join(dir, "config/application.rb"))
      routes = File.read(File.join(dir, "config/routes.rb"))

      assert_equal 1, application.scan("config.active_storage.draw_routes = false").size
      assert_equal 1, application.scan("ActiveStorage.draw_routes = false").size
      assert_equal 1, routes.scan("RecordingStudioAttachable::ActiveStorageRoutes.draw(self)").size
      assert_not_includes routes, "direct_uploads#create"
    end
  end

  def test_install_docs_cover_the_active_storage_route_restriction
    install_docs = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_attachable/install/templates/INSTALL.md",
        __dir__
      )
    )
    readme = File.read(File.expand_path("../README.md", __dir__))

    [install_docs, readme].each do |docs|
      assert_includes docs, "--restrict-active-storage-routes"
      assert_includes docs, "config.active_storage.draw_routes = false"
      assert_includes docs, "config.active_storage.urls_expire_in"
      assert_includes docs, "warn_on_active_storage_routes"
      assert_includes docs, "variation key"
      assert_includes docs, "RecordingStudioAttachable::ActiveStorageRoutes.draw(self)"
    end
  end

  def with_host_config
    with_temp_app do |dir|
      File.write(
        File.join(dir, "config/application.rb"),
        <<~RUBY
          module Example
            class Application < Rails::Application
              config.load_defaults 8.1
            end
          end
        RUBY
      )
      File.write(
        File.join(dir, "config/routes.rb"),
        <<~RUBY
          Rails.application.routes.draw do
            root "home#index"
          end
        RUBY
      )
      yield dir
    end
  end
end
