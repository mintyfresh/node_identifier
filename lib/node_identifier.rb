# typed: true
# frozen_string_literal: true

require 'active_record'
require 'node_identifier/native'
require 'node_identifier/version'

module NodeIdentifier
  autoload :Base58, 'node_identifier/base58'
  autoload :DefaultIDEncoder, 'node_identifier/default_id_encoder'
  autoload :DefaultTypeEncoder, 'node_identifier/default_type_encoder'
  autoload :IDEncoder, 'node_identifier/id_encoder'
  autoload :TypeEncoder, 'node_identifier/type_encoder'

  # Separates the encoded type from the encoded ID.
  DELIMITER = '_'

  class << self
    #: TypeEncoder
    attr_writer :type_encoder

    #: IDEncoder
    attr_writer :id_encoder

    #: -> TypeEncoder
    def type_encoder
      @type_encoder ||= DefaultTypeEncoder.new(disallowed_characters: DELIMITER)
    end

    #: -> IDEncoder
    def id_encoder
      @id_encoder ||= DefaultIDEncoder.new
    end

    # Encodes a record, or a model class and primary key, as a node identifier.
    # STI models are encoded as their base class (as with polymorphic associations).
    #
    #: (
    #|   ActiveRecord::Base | [singleton(ActiveRecord::Base), String | Integer | Array[String | Integer]] record,
    #|   ?type_encoder: TypeEncoder,
    #|   ?id_encoder: IDEncoder
    #| ) -> String
    def encode(record, type_encoder: self.type_encoder, id_encoder: self.id_encoder)
      model_class, id = record.is_a?(ActiveRecord::Base) ? [record.class, record.id] : record
      if id.nil? || Array(id).include?(nil)
        raise ArgumentError, "Can't encode #{model_class.name} without a primary key"
      end

      "#{type_encoder.encode(model_class)}#{DELIMITER}#{id_encoder.encode(id)}"
    end

    # Decodes a node identifier into its model class and primary key.
    # Returns nil if the identifier is invalid, or doesn't match the primary key of its model.
    #
    #: (
    #|   String identifier,
    #|   ?type_encoder: TypeEncoder,
    #|   ?id_encoder: IDEncoder
    #| ) -> [singleton(ActiveRecord::Base), String | Integer | Array[String | Integer]]?
    def decode(identifier, type_encoder: self.type_encoder, id_encoder: self.id_encoder)
      encoded_type, encoded_id = identifier.split(DELIMITER, 2) if identifier.valid_encoding?
      return if encoded_type.blank? || encoded_id.blank?

      id = id_encoder.decode(encoded_id)
      return if id.nil?

      model_class = type_encoder.decode(encoded_type)
      [model_class, id] if concrete_model?(model_class) && primary_key_matches?(model_class, id)
    end

    # Finds the record for a node identifier.
    # Returns nil if the identifier is invalid, the record doesn't exist, or it isn't one of the `only` types.
    #
    #: (
    #|   String identifier,
    #|   ?only: Module | Array[Module] | nil,
    #|   ?type_encoder: TypeEncoder,
    #|   ?id_encoder: IDEncoder
    #| ) -> ActiveRecord::Base?
    def find(identifier, only: nil, type_encoder: self.type_encoder, id_encoder: self.id_encoder)
      find_all([identifier], only:, type_encoder:, id_encoder:).first
    end

    # Finds the record for a node identifier (see `find`), or raises `ActiveRecord::RecordNotFound`.
    #
    #: (
    #|   String identifier,
    #|   ?only: Module | Array[Module] | nil,
    #|   ?type_encoder: TypeEncoder,
    #|   ?id_encoder: IDEncoder
    #| ) -> ActiveRecord::Base
    def find!(identifier, only: nil, type_encoder: self.type_encoder, id_encoder: self.id_encoder)
      find_all!([identifier], only:, type_encoder:, id_encoder:).first
    end

    # Finds the records for a list of node identifiers (see `find`), in the same order,
    # with nil in place of each record that can't be found.
    # Runs one query per table (ie. STI models share a query with their base class).
    #
    #: (
    #|   Array[String] identifiers,
    #|   ?only: Module | Array[Module] | nil,
    #|   ?type_encoder: TypeEncoder,
    #|   ?id_encoder: IDEncoder
    #| ) -> Array[ActiveRecord::Base?]
    def find_all(identifiers, only: nil, type_encoder: self.type_encoder, id_encoder: self.id_encoder)
      only = Array(only).presence
      requests = identifiers.map do |identifier|
        request = decode(identifier, type_encoder:, id_encoder:)
        request if request && may_be_any?(request.first, only)
      end

      records = load_records(requests.compact)
      requests.map do |request|
        next if request.nil?

        model_class, id = request
        record = records.dig(model_class.base_class, id)
        record if record.is_a?(model_class) && instance_of_any?(record, only)
      end
    end

    # Finds the records for a list of node identifiers (see `find_all`),
    # or raises `ActiveRecord::RecordNotFound` if any of them can't be found.
    #
    #: (
    #|   Array[String] identifiers,
    #|   ?only: Module | Array[Module] | nil,
    #|   ?type_encoder: TypeEncoder,
    #|   ?id_encoder: IDEncoder
    #| ) -> Array[ActiveRecord::Base]
    def find_all!(identifiers, only: nil, type_encoder: self.type_encoder, id_encoder: self.id_encoder)
      records = find_all(identifiers, only:, type_encoder:, id_encoder:)

      missing = identifiers.zip(records).filter_map { |identifier, record| identifier if record.nil? }
      return records.compact if missing.empty?

      raise ActiveRecord::RecordNotFound.new(
        "Couldn't find records with identifiers: #{missing.join(', ')}", nil, nil, missing
      )
    end

  private

    # Checks if a decoded type is a model class with a table.
    #
    #: (untyped type) -> bool
    def concrete_model?(type)
      type.is_a?(Class) && type < ActiveRecord::Base && !type.abstract_class?
    end

    # Checks if the ID matches the model's primary key: single or composite, with the same number of columns,
    # and with integers for integer columns (otherwise an ID could be cast into another, e.g. `'123abc'` into `123`).
    #
    #: (singleton(ActiveRecord::Base) model_class, String | Integer | Array[String | Integer] id) -> bool
    def primary_key_matches?(model_class, id)
      primary_key = model_class.primary_key
      return false if primary_key.nil? || primary_key.is_a?(Array) != id.is_a?(Array)

      columns = Array(primary_key)
      values = Array(id)
      return false if columns.size != values.size

      columns.zip(values).all? do |column, value|
        value.is_a?(Integer) == (model_class.type_for_attribute(column).type == :integer)
      end
    end

    # Checks if records of the model class may be instances of any of the `only` types.
    # Rules out classes before querying, but modules can only be checked against the loaded records.
    #
    #: (singleton(ActiveRecord::Base) model_class, Array[Module]? only) -> bool
    def may_be_any?(model_class, only)
      only.nil? || only.any? { |type| !type.is_a?(Class) || model_class <= type || type < model_class }
    end

    #: (ActiveRecord::Base record, Array[Module]? only) -> bool
    def instance_of_any?(record, only)
      only.nil? || only.any? { |type| record.is_a?(type) }
    end

    # Loads the requested records with one query per table, indexed by base class and primary key.
    #
    #: (
    #|   Array[[singleton(ActiveRecord::Base), untyped]] requests
    #| ) -> Hash[singleton(ActiveRecord::Base), Hash[untyped, ActiveRecord::Base]]
    def load_records(requests)
      requests.group_by { |(model_class, _)| model_class.base_class }.to_h do |base_class, requests_for_table|
        ids = requests_for_table.map(&:last).uniq

        [base_class, base_class.where(base_class.primary_key => ids).index_by(&:id)]
      end
    end
  end
end
