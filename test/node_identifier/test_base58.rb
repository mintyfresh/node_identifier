# frozen_string_literal: true

require 'test_helper'
require 'base58'

# Runs against both the pure-Ruby and native codecs, and checks they're compatible with the `base58` gem
# (which the original implementation used), so that existing identifiers keep working.
module Base58Tests
  UUIDS = %w[
    00000000-0000-0000-0000-000000000000
    00000000-0000-0000-0000-000000000001
    00000000-0000-0000-0000-0000000000ff
    00ffffff-ffff-ffff-ffff-ffffffffffff
    0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182
    ffffffff-ffff-ffff-ffff-ffffffffffff
  ].freeze

  INTEGERS = [0, 1, 57, 58, 1_000_000, (2**63) - 1, (2**64) - 1].freeze

  def test_encode_uuid_matches_the_base58_gem
    (UUIDS + Array.new(100) { SecureRandom.uuid }).each do |uuid|
      assert_equal ::Base58.binary_to_base58([uuid.delete('-')].pack('H*')), codec.encode_uuid(uuid)
    end
  end

  def test_decode_uuid_matches_the_base58_gem
    (UUIDS + Array.new(100) { SecureRandom.uuid }).each do |uuid|
      assert_equal uuid, codec.decode_uuid(::Base58.binary_to_base58([uuid.delete('-')].pack('H*')))
    end
  end

  def test_encode_uuid_accepts_uuids_without_dashes_and_in_uppercase
    uuid = '0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182'

    assert_equal codec.encode_uuid(uuid), codec.encode_uuid(uuid.delete('-'))
    assert_equal codec.encode_uuid(uuid), codec.encode_uuid(uuid.upcase)
  end

  def test_encode_uuid_rejects_malformed_uuids
    [
      '', 'not-a-uuid', '0192d4a8-7c3e-7f1a-9b2c-3d4e5f60718', '0192d4a8-7c3e-7f1a-9b2c-3d4e5f60718g',
      '0192d4a87-c3e-7f1a-9b2c-3d4e5f607182', '0192d4a8-7c3e-7f1a-9b2c3d4e5f607182',
    ].each do |uuid|
      assert_raises(ArgumentError, uuid.inspect) { codec.encode_uuid(uuid) }
    end
  end

  def test_decode_uuid_rejects_invalid_and_non_canonical_encodings
    [
      '',
      'cgE8xTrLZRMjUnFUM5X8', # too short
      '1cgE8xTrLZRMjUnFUM5X81', # 17 bytes (leading zero byte)
      'ZZZZZZZZZZZZZZZZZZZZZZ', # more than 16 bytes
      '11111111111111111', # 17 zero bytes
      '0OIlcgE8xTrLZRMjUnFUM5', # outside the alphabet
      'cgE8xTrLZRMjUnFUM5X81_', # delimiter
      'z' * 40_000,
    ].each do |input|
      assert_nil codec.decode_uuid(input), input.inspect
    end
  end

  def test_integer_round_trip
    INTEGERS.each do |value|
      encoded = codec.encode_integer(value)

      assert_equal ::Base58.int_to_base58(value), encoded
      assert_equal value, codec.decode_integer(encoded)
    end
  end

  def test_decode_integer_rejects_invalid_and_non_canonical_encodings
    ['', '0', '11', '1z', 'ZZZZZZZZZZZ', 'zzzzzzzzzzzz', '-1', 'a_b'].each do |input|
      assert_nil codec.decode_integer(input), input.inspect
    end
  end

  def test_encoded_uuids_and_integers_have_disjoint_lengths
    assert_equal 16, codec.encode_uuid(UUIDS.first).length
    assert_equal 11, codec.encode_integer((2**64) - 1).length
  end
end

class TestBase58 < Minitest::Test
  include Base58Tests

  def codec = NodeIdentifier::Base58
end

class TestNativeBase58 < Minitest::Test
  include Base58Tests

  def setup
    skip 'Native extension is not compiled' unless defined?(NodeIdentifier::NativeBase58)
  end

  def codec = NodeIdentifier::NativeBase58
end
