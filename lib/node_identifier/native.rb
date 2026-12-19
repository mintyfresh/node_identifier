# typed: true
# frozen_string_literal: true

# Precompiled gems ship an extension for each Ruby version, and source gems compile one for the installed Ruby.
begin
  require "node_identifier/#{RUBY_VERSION[/\A\d+\.\d+/]}/node_identifier"
rescue LoadError
  begin
    require 'node_identifier/node_identifier'
  rescue LoadError
    # Without the extension, `NodeIdentifier::DefaultIDEncoder` falls back to `NodeIdentifier::Base58`.
  end
end
