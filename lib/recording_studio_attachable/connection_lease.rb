# frozen_string_literal: true

module RecordingStudioAttachable
  module ConnectionLease
    module_function

    def release_for_network
      if ActiveRecord::Base.connected?
        pool = ActiveRecord::Base.connection_pool
        connection = pool.active_connection
        pool.release_connection if connection && !connection.transaction_open?
      end
      yield
    end
  end
end
