# frozen_string_literal: true

require "test_helper"

require_relative "../lib/recording_studio_attachable/services/base_service"
require_relative "../app/services/recording_studio_attachable/services/application_service"
require_relative "../app/services/recording_studio_attachable/services/ensure_image_variant"

module RecordingStudioAttachable
  class EnsureImageVariantCapTest < Minitest::Test
    def test_build_branch_skips_an_over_cap_image
      blob = Object.new
      service = service_for(blob)

      service.stub(:ready_variant, nil) do
        service.stub(:with_build_lock, ->(&block) { block.call }) do
          service.stub(:build_variant, -> { raise "built" }) do
            seen = nil
            ImageLimits.stub(:over_cap?, lambda { |candidate|
              seen = candidate
              true
            }) do
              assert_nil service.call
            end
            assert_same blob, seen
          end
        end
      end
    end

    def test_build_branch_still_builds_an_image_under_the_cap
      blob = Object.new
      service = service_for(blob)
      built = Object.new

      service.stub(:ready_variant, nil) do
        service.stub(:with_build_lock, ->(&block) { block.call }) do
          service.stub(:remove_record, nil) do
            service.stub(:build_variant, built) do
              service.stub(:variant_ready?, true) do
                ImageLimits.stub(:over_cap?, false) do
                  assert_same built, service.call
                end
              end
            end
          end
        end
      end
    end

    private

    def service_for(blob)
      variation = Struct.new(:transformations).new({ resize_to_limit: [10, 10] })
      variant = Struct.new(:blob, :variation).new(blob, variation)
      Services::EnsureImageVariant.new(variant: variant)
    end
  end
end
