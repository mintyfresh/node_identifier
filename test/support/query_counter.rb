# frozen_string_literal: true

module QueryCounter
  # Returns the number of SQL queries made while running the block.
  def count_queries(&block)
    count = 0
    counter = -> (*, payload) { count += 1 unless payload[:name] == 'SCHEMA' || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record', &block)
    count
  end
end
