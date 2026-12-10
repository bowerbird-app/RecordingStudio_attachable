# frozen_string_literal: true

require "test_helper"

class ImportPayloadsTransactionTest < ActiveSupport::TestCase
  test "provider remote imports run after the local transaction" do
    depths = { tx: 0, remote: nil }
    parent = Struct.new(:id, :recordable_type).new("parent-1", "Workspace")
    local_result = RecordingStudioAttachable::Services::BaseService::Result.new(success: true, value: [:local])
    provider = Struct.new(:key) do
      define_method(:import_remote_attachments) do |**|
        depths[:remote] = depths[:tx]
        RecordingStudioAttachable::Services::BaseService::Result.new(success: true, value: [:remote])
      end
    end.new(:my_cloud)
    payloads = RecordingStudioAttachable::Services::ImportAttachmentPayloads
    uploads = RecordingStudioAttachable::Services::RecordAttachmentUploads
    configuration = RecordingStudioAttachable.configuration

    payloads.class_eval do
      alias_method :transaction_wrapper_without_probe, :transaction_wrapper
      define_method(:transaction_wrapper) do |&block|
        depths[:tx] += 1
        transaction_wrapper_without_probe(&block)
      ensure
        depths[:tx] -= 1
      end
    end

    with_stub(configuration, :upload_provider, ->(*) { provider }) do
      with_stub(uploads, :call, ->(**) { local_result }) do
        result = payloads.call(
          parent_recording: parent,
          attachments: [
            { signed_blob_id: "blob-1", name: "Local file" },
            { provider_key: "my_cloud", provider_payload: { id: "file-1" }, name: "Cloud file" }
          ]
        )

        assert result.success?
      end
    end

    assert_equal 0, depths[:remote]
  ensure
    payloads.class_eval do
      alias_method :transaction_wrapper, :transaction_wrapper_without_probe
      remove_method :transaction_wrapper_without_probe
    end
  end

  private

  def with_stub(object, name, callable)
    singleton = object.singleton_class
    original = singleton.instance_method(name) if singleton.method_defined?(name) || singleton.private_method_defined?(name)
    singleton.define_method(name, callable)
    yield
  ensure
    if original
      singleton.define_method(name, original)
    elsif singleton.method_defined?(name) || singleton.private_method_defined?(name)
      singleton.remove_method(name)
    end
  end
end
