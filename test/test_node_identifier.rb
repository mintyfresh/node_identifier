# frozen_string_literal: true

require 'test_helper'

class TestNodeIdentifier < Minitest::Test
  include QueryCounter

  UUID = '0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182'

  # Maps model classes to short codes, to test custom encoders.
  class CodeTypeEncoder < NodeIdentifier::TypeEncoder
    CODES = { 'u' => User, 'p' => Post }.freeze

    def encode(type) = ensure_allowed!(CODES.key(type))
    def decode(encoded_type) = CODES[encoded_type]
  end

  def setup
    @user = User.create!(id: UUID)
    @post = Post.create!(user_id: @user.id)
    @account = Account.create!
    @admin_account = AdminAccount.create!
    @line_item = LineItem.create!(order_id: UUID, position: 1)
    @audit_log = Admin::AuditLog.create!
  end

  def teardown
    [User, Post, Account, LineItem, Admin::AuditLog].each(&:delete_all)
  end

  def test_version
    refute_nil NodeIdentifier::VERSION
  end

  def test_encode_matches_the_original_implementation
    assert_equal 'user_cgE8xTrLZRMjUnFUM5X81', NodeIdentifier.encode(@user)
  end

  def test_encode
    assert_equal "post_#{NodeIdentifier::Base58.encode_integer(@post.id)}", NodeIdentifier.encode(@post)
    assert_equal 'line-item_cgE8xTrLZRMjUnFUM5X81_2', NodeIdentifier.encode(@line_item)
    assert_match(/\Aadmin\.audit-log_\w+\z/, NodeIdentifier.encode(@audit_log))
  end

  def test_encode_sti_model_as_base_class
    assert_match(/\Aaccount_\w+\z/, NodeIdentifier.encode(@admin_account))
  end

  def test_encode_model_class_and_primary_key
    assert_equal NodeIdentifier.encode(@user), NodeIdentifier.encode([User, UUID])
    assert_equal NodeIdentifier.encode(@line_item), NodeIdentifier.encode([LineItem, [UUID, 1]])
  end

  def test_encode_raises_without_primary_key
    assert_raises(ArgumentError) { NodeIdentifier.encode(User.new) }
    assert_raises(ArgumentError) { NodeIdentifier.encode(LineItem.new(order_id: UUID)) }
  end

  def test_decode
    assert_equal [User, UUID], NodeIdentifier.decode(NodeIdentifier.encode(@user))
    assert_equal [Post, @post.id], NodeIdentifier.decode(NodeIdentifier.encode(@post))
    assert_equal [LineItem, [UUID, 1]], NodeIdentifier.decode(NodeIdentifier.encode(@line_item))
    assert_equal [Account, @admin_account.id], NodeIdentifier.decode(NodeIdentifier.encode(@admin_account))
  end

  def test_decode_rejects_invalid_identifiers
    [
      '', 'user', 'user_', '_cgE8xTrLZRMjUnFUM5X81',
      "user_#{'z' * 40_000}", # oversized key
      'user_cgE8xTrLZRMjUnFUM5X81_cgE8xTrLZRMjUnFUM5X81', # more keys than the primary key has columns
      'line-item_cgE8xTrLZRMjUnFUM5X81', # fewer keys than the primary key has columns
      'user_0OIl', # characters outside the Base58 alphabet
      'user_21', # integer for a string primary key
      "post_#{NodeIdentifier::Base58.encode_uuid(UUID)}", # UUID for an integer primary key
      'string_21', # not a model
      'application-record_cgE8xTrLZRMjUnFUM5X81', # abstract model
      "user_\xff".b, # invalid encoding
    ].each do |identifier|
      assert_nil NodeIdentifier.decode(identifier), identifier.inspect
    end
  end

  def test_find
    assert_equal @user, NodeIdentifier.find(NodeIdentifier.encode(@user))
    assert_equal @line_item, NodeIdentifier.find(NodeIdentifier.encode(@line_item))
    assert_equal @admin_account, NodeIdentifier.find(NodeIdentifier.encode(@admin_account))
  end

  def test_find_returns_nil_for_missing_records
    assert_nil NodeIdentifier.find(NodeIdentifier.encode([User, SecureRandom.uuid]))
    assert_nil NodeIdentifier.find('invalid')
  end

  def test_find_only
    identifier = NodeIdentifier.encode(@post)

    assert_equal @post, NodeIdentifier.find(identifier, only: Post)
    assert_equal @post, NodeIdentifier.find(identifier, only: [User, Post])
    assert_equal @post, NodeIdentifier.find(identifier, only: ApplicationRecord)
    assert_equal @post, NodeIdentifier.find(identifier, only: Publishable)
    assert_nil NodeIdentifier.find(identifier, only: User)
  end

  def test_find_only_sti_model
    assert_equal @admin_account, NodeIdentifier.find(NodeIdentifier.encode(@admin_account), only: AdminAccount)
    assert_nil NodeIdentifier.find(NodeIdentifier.encode(@account), only: AdminAccount)
  end

  def test_find_doesnt_query_types_ruled_out_by_only
    identifier = NodeIdentifier.encode(@post)

    assert_equal(0, count_queries { NodeIdentifier.find(identifier, only: User) })
  end

  def test_find_with_custom_encoders
    encoder = CodeTypeEncoder.new(disallowed_characters: '_')
    identifier = NodeIdentifier.encode(@user, type_encoder: encoder)

    assert_equal 'u_cgE8xTrLZRMjUnFUM5X81', identifier
    assert_equal @user, NodeIdentifier.find(identifier, type_encoder: encoder)
  end

  def test_find!
    assert_equal @user, NodeIdentifier.find!(NodeIdentifier.encode(@user))
    assert_raises(ActiveRecord::RecordNotFound) { NodeIdentifier.find!(NodeIdentifier.encode(@user), only: Post) }
    assert_raises(ActiveRecord::RecordNotFound) { NodeIdentifier.find!('invalid') }
  end

  def test_find_all
    records = [@user, @post, @account, @admin_account, @line_item, @audit_log, @user]
    identifiers = records.map { |record| NodeIdentifier.encode(record) }

    assert_equal records, NodeIdentifier.find_all(identifiers)
  end

  def test_find_all_returns_nil_for_missing_records
    identifiers = [NodeIdentifier.encode(@user), 'invalid', NodeIdentifier.encode([User, SecureRandom.uuid])]

    assert_equal [@user, nil, nil], NodeIdentifier.find_all(identifiers)
  end

  def test_find_all_runs_one_query_per_table
    users = Array.new(3) { User.create! }
    accounts = [@account, @admin_account] + Array.new(3) { AdminAccount.create! }
    identifiers = (users + accounts + [@post]).map { |record| NodeIdentifier.encode(record) }

    assert_equal(3, count_queries { NodeIdentifier.find_all(identifiers) })
  end

  def test_find_all!
    assert_equal [@user, @post], NodeIdentifier.find_all!([NodeIdentifier.encode(@user), NodeIdentifier.encode(@post)])

    error = assert_raises(ActiveRecord::RecordNotFound) do
      NodeIdentifier.find_all!([NodeIdentifier.encode(@user), 'invalid'])
    end
    assert_equal ['invalid'], error.id
  end

  def test_methods_have_signatures
    [NodeIdentifier, NodeIdentifier::Base58].each do |mod|
      mod.singleton_methods(false).each do |name|
        assert T::Utils.signature_for_method(mod.method(name)), "#{mod}.#{name} has no signature"
      end
    end

    [
      NodeIdentifier::TypeEncoder, NodeIdentifier::DefaultTypeEncoder,
      NodeIdentifier::IDEncoder, NodeIdentifier::DefaultIDEncoder,
    ].each do |klass|
      klass.instance_methods(false).each do |name|
        assert T::Utils.signature_for_instance_method(klass, name), "#{klass}##{name} has no signature"
      end
    end
  end
end
