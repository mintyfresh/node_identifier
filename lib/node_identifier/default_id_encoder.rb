# typed: true
# frozen_string_literal: true

module NodeIdentifier
  # Encodes UUIDs and 64-bit unsigned integers in Base58, joining the columns of composite primary keys with `_`.
  # UUIDs are decoded in lowercase, with dashes.
  class DefaultIDEncoder < IDEncoder
    DELIMITER = '_'
    MAX_COLUMNS = 8
    MAX_LENGTH = MAX_COLUMNS * (Base58::MAX_UUID_LENGTH + DELIMITER.length)

    # The codec used to encode each column (`NodeIdentifier::NativeBase58` or `NodeIdentifier::Base58`).
    #
    #: untyped
    attr_reader :base58

    #: (?base58: untyped) -> void
    def initialize(base58: defined?(NativeBase58) ? NativeBase58 : Base58)
      super()
      @base58 = base58
    end

    # @override
    #: (String | Integer | Array[String | Integer] id) -> String
    def encode(id)
      return encode_column(id) unless id.is_a?(Array)

      unless id.size.between?(2, MAX_COLUMNS)
        raise ArgumentError,
              "Composite primary keys must have between 2 and #{MAX_COLUMNS} columns, got: #{id.inspect}"
      end

      id.map { |value| encode_column(value) }.join(DELIMITER)
    end

    # @override
    #: (String encoded_id) -> (String | Integer | Array[String | Integer])?
    def decode(encoded_id)
      return if encoded_id.length > MAX_LENGTH || !encoded_id.ascii_only?

      encoded_values = encoded_id.split(DELIMITER, -1)
      return decode_column(encoded_values.first) if encoded_values.one?
      return unless encoded_values.size.between?(2, MAX_COLUMNS)

      values = encoded_values.map { |encoded_value| decode_column(encoded_value) }
      values unless values.include?(nil)
    end

  private

    #: (untyped value) -> String
    def encode_column(value)
      case value
      when String
        base58.encode_uuid(value)
      when Integer
        raise ArgumentError, "Integer #{value} out of range of u64" unless value.between?(0, Base58::MAX_INTEGER)

        base58.encode_integer(value)
      else
        raise ArgumentError, "Primary keys must be UUIDs or integers, got: #{value.inspect}"
      end
    end

    # Encoded UUIDs are always longer than encoded integers.
    #
    #: (String encoded_value) -> (String | Integer)?
    def decode_column(encoded_value)
      if encoded_value.length > Base58::MAX_INTEGER_LENGTH
        base58.decode_uuid(encoded_value)
      else
        base58.decode_integer(encoded_value)
      end
    end
  end
end
