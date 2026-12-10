# frozen_string_literal: true

require "test_helper"

class ConnectionLeaseTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  test "release_for_network returns the leased connection to the pool" do
    ActiveRecord::Base.connection
    assert ActiveRecord::Base.connection_pool.active_connection

    held = :unset
    RecordingStudioAttachable::ConnectionLease.release_for_network do
      held = ActiveRecord::Base.connection_pool.active_connection
    end

    assert_nil held
  end

  test "release_for_network keeps the connection when a transaction is open" do
    ActiveRecord::Base.transaction do
      held = nil
      RecordingStudioAttachable::ConnectionLease.release_for_network do
        held = ActiveRecord::Base.connection_pool.active_connection
      end
      assert held
      assert held.transaction_open?
    end
  end
end
