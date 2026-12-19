# frozen_string_literal: true

ActiveRecord::Base.establish_connection(adapter: 'sqlite3', database: ':memory:')
ActiveRecord::Migration.verbose = false

ActiveRecord::Schema.define do
  create_table :users, id: :string

  create_table :posts do |t|
    t.string :user_id
  end

  create_table :accounts, id: :string do |t|
    t.string :type
  end

  create_table :line_items, primary_key: %i[order_id position] do |t|
    t.string :order_id, null: false
    t.integer :position, null: false
  end

  create_table :admin_audit_logs
end
