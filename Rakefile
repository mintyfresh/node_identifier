# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'minitest/test_task'

Minitest::TestTask.create

require 'rb_sys/extensiontask'

task build: :compile

GEMSPEC = Gem::Specification.load('node_identifier.gemspec')

RbSys::ExtensionTask.new('node_identifier', GEMSPEC) do |ext|
  ext.lib_dir = 'lib/node_identifier'
end

task default: %i[compile test]
