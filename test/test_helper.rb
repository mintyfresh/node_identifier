# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

# Loaded before Tapioca, whose constant tracking otherwise interrupts I18n's autoloads (a circular require).
require 'active_record'
require 'active_support/core_ext/kernel/reporting'

# Translates the inline RBS signatures of files loaded from here on into runtime-checked Sorbet signatures,
# as Tapioca does when it loads the gem in an application.
# Tapioca redefines `exit` and `abort`, which `-w` warns about.
silence_warnings { require 'tapioca/internal' }

require 'node_identifier'
require 'minitest/autorun'

require_relative 'support/database'
require_relative 'support/models'
require_relative 'support/query_counter'
