# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

# Translates the inline RBS signatures of files loaded from here on into runtime-checked Sorbet signatures,
# as Tapioca does when it loads the gem in an application.
require 'tapioca/internal'

require 'node_identifier'
require 'minitest/autorun'

require_relative 'support/database'
require_relative 'support/models'
require_relative 'support/query_counter'
