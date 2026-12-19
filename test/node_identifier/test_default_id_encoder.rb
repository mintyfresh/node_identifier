# frozen_string_literal: true

require 'test_helper'

class TestDefaultIDEncoder < Minitest::Test
  UUID = '0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182'

  def setup
    @encoder = NodeIdentifier::DefaultIDEncoder.new
  end

  def test_encode_uuid
    assert_equal 'cgE8xTrLZRMjUnFUM5X81', @encoder.encode(UUID)
  end

  def test_encode_integer
    assert_equal '21', @encoder.encode(58)
  end

  def test_encode_composite_primary_key
    assert_equal 'cgE8xTrLZRMjUnFUM5X81_21', @encoder.encode([UUID, 58])
  end

  def test_encode_raises_on_unsupported_primary_keys
    assert_raises(ArgumentError) { @encoder.encode(-1) }
    assert_raises(ArgumentError) { @encoder.encode(2**64) }
    assert_raises(ArgumentError) { @encoder.encode('not-a-uuid') }
    assert_raises(ArgumentError) { @encoder.encode([UUID]) }
    assert_raises(ArgumentError) { @encoder.encode([1] * 9) }
  end

  def test_decode
    assert_equal UUID, @encoder.decode('cgE8xTrLZRMjUnFUM5X81')
    assert_equal 58, @encoder.decode('21')
    assert_equal [UUID, 58], @encoder.decode('cgE8xTrLZRMjUnFUM5X81_21')
  end

  def test_decode_rejects_invalid_encodings
    ['', '_', '21_', '_21', '0OIl', '21_0OIl', '21é', '1_' * 9, 'z' * 40_000].each do |encoded_id|
      assert_nil @encoder.decode(encoded_id), encoded_id.inspect
    end
  end

  def test_pure_ruby_and_native_codecs_are_interchangeable
    skip 'Native extension is not compiled' unless defined?(NodeIdentifier::NativeBase58)

    ruby = NodeIdentifier::DefaultIDEncoder.new(base58: NodeIdentifier::Base58)
    native = NodeIdentifier::DefaultIDEncoder.new(base58: NodeIdentifier::NativeBase58)

    assert_equal ruby.encode([UUID, 58]), native.encode([UUID, 58])
    assert_equal ruby.decode('cgE8xTrLZRMjUnFUM5X81_21'), native.decode('cgE8xTrLZRMjUnFUM5X81_21')
  end
end
