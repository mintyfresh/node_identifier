# frozen_string_literal: true

require_relative 'lib/node_identifier/version'

Gem::Specification.new do |spec|
  spec.name        = 'node_identifier'
  spec.version     = NodeIdentifier::VERSION
  spec.authors     = ['Minty Fresh']
  spec.email       = ['7896757+mintyfresh@users.noreply.github.com']
  spec.homepage    = 'https://github.com/mintyfresh/node_identifier'
  spec.summary     = 'Compact URL-safe identifiers for ActiveRecord models'
  spec.description = 'Encodes ActiveRecord models as globally-unique identifiers (eg. for GraphQL Node IDs)'
  spec.license     = 'MIT'

  spec.required_ruby_version = '>= 4.0.0'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir['ext/**/*.{rb,rs,toml}', 'lib/**/*.rb', 'Cargo.{lock,toml}', 'CHANGELOG.md', 'LICENSE.txt', 'README.md']
  end

  spec.require_paths = ['lib']
  spec.extensions = ['ext/node_identifier/extconf.rb']

  spec.add_dependency 'activerecord', '>= 7.1'
  spec.add_dependency 'activesupport', '>= 7.1'
  spec.add_dependency 'rb_sys', '>= 0.9.128'
end
