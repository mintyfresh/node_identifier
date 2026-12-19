# frozen_string_literal: true

class ApplicationRecord < ActiveRecord::Base
  self.abstract_class = true

  before_create { self.id ||= SecureRandom.uuid_v7 if self.class.type_for_attribute(:id).type == :string }
end

module Publishable; end

class User < ApplicationRecord; end

class Post < ApplicationRecord
  include Publishable
end

class Account < ApplicationRecord; end

class AdminAccount < Account; end

class LineItem < ApplicationRecord; end

module Admin
  def self.table_name_prefix
    'admin_'
  end

  class AuditLog < ApplicationRecord; end
end
