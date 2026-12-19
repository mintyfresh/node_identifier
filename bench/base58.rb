# frozen_string_literal: true

# Compares the Base58 codecs on the UUID <-> Base58 step of encoding/decoding a node identifier.
#
#   bundle exec rake compile && bundle exec ruby bench/base58.rb

require 'bundler/setup'
require 'base58'
require 'benchmark/ips'
require 'securerandom'
require_relative '../lib/node_identifier/base58'
require_relative '../lib/node_identifier/node_identifier'

# The reference implementation, using the `base58` gem.
module GemBase58
  def self.encode_uuid(uuid)
    Base58.binary_to_base58([uuid.delete('-')].pack('H*'))
  end

  def self.decode_uuid(input)
    hex = Base58.base58_to_binary(input).unpack1('H*')
    "#{hex[0..7]}-#{hex[8..11]}-#{hex[12..15]}-#{hex[16..19]}-#{hex[20..31]}"
  end
end

CODECS = {
  'base58 gem' => GemBase58,
  'pure Ruby'  => NodeIdentifier::Base58,
  'native'     => NodeIdentifier::NativeBase58,
}.freeze

uuids = Array.new(1_000) { SecureRandom.uuid_v7 }
encoded = uuids.map { |uuid| NodeIdentifier::Base58.encode_uuid(uuid) }

CODECS.each do |name, codec|
  next if uuids.map { |uuid| codec.encode_uuid(uuid) } == encoded &&
          encoded.map { |input| codec.decode_uuid(input) } == uuids

  abort "#{name} is not compatible with the other codecs"
end

puts "Ruby #{RUBY_VERSION}, YJIT: #{defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled?}"

Benchmark.ips do |x|
  CODECS.each do |name, codec|
    x.report("encode (#{name})") { uuids.each { |uuid| codec.encode_uuid(uuid) } }
  end
  x.compare!
end

Benchmark.ips do |x|
  CODECS.each do |name, codec|
    x.report("decode (#{name})") { encoded.each { |input| codec.decode_uuid(input) } }
  end
  x.compare!
end
