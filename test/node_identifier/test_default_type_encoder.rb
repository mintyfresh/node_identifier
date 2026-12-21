# frozen_string_literal: true

require 'test_helper'

class TestDefaultTypeEncoder < Minitest::Test
  def setup
    @encoder = NodeIdentifier::DefaultTypeEncoder.new(disallowed_characters: '_')
  end

  def test_encode
    assert_equal 'user', @encoder.encode(User)
    assert_equal 'line-item', @encoder.encode(LineItem)
    assert_equal 'admin.audit-log', @encoder.encode(Admin::AuditLog)
  end

  def test_encode_sti_model_as_base_class
    assert_equal 'account', @encoder.encode(AdminAccount)
  end

  def test_encode_raises_on_disallowed_characters
    encoder = NodeIdentifier::DefaultTypeEncoder.new(disallowed_characters: '.')

    assert_raises(ArgumentError) { encoder.encode(Admin::AuditLog) }
  end

  def test_decode
    assert_equal User, @encoder.decode('user')
    assert_equal LineItem, @encoder.decode('line-item')
    assert_equal Admin::AuditLog, @encoder.decode('admin.audit-log')
  end

  def test_decode_rejects_non_canonical_encodings
    assert_nil @encoder.decode('User')
    assert_nil @encoder.decode('line_item')
    assert_nil @encoder.decode('admin/audit-log')
    assert_nil @encoder.decode('admin-account')
  end

  def test_decode_rejects_classes_that_arent_models
    assert_nil @encoder.decode('string')
    assert_nil @encoder.decode('active-record.base')
    assert_nil @encoder.decode('unknown')
  end

  def test_encode_caches_encoded_types
    assert_same @encoder.encode(User), @encoder.encode(User)
    assert_predicate @encoder.encode(User), :frozen?
  end

  def test_decode_repeatedly
    2.times { assert_equal Admin::AuditLog, @encoder.decode('admin.audit-log') }
  end

  def test_decode_after_class_is_reloaded
    original = define_model

    assert_equal original, @encoder.decode('reloadable')

    Object.send(:remove_const, :Reloadable)

    assert_nil @encoder.decode('reloadable')

    reloaded = define_model

    refute_same original, reloaded
    assert_same reloaded, @encoder.decode('reloadable')
    assert_equal 'reloadable', @encoder.encode(reloaded)
  ensure
    Object.send(:remove_const, :Reloadable) if Object.const_defined?(:Reloadable)
  end

  def test_decode_only_caches_valid_types
    %w[user unknown string admin-account User].each { |encoded_type| @encoder.decode(encoded_type) }

    assert_equal %w[user], @encoder.instance_variable_get(:@class_names).keys
  end

private

  def define_model
    Object.const_set(:Reloadable, Class.new(ApplicationRecord))
  end
end
