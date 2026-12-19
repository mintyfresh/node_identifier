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
end
