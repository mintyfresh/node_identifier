# typed: true
# frozen_string_literal: true

module NodeIdentifier
  # Pure-Ruby counterpart of `NodeIdentifier::NativeBase58`, using the Flickr alphabet.
  # Encodes UUIDs as the `base58` gem's `binary_to_base58`, and integers as its `int_to_base58`.
  # Only canonical encodings are decoded, so that each ID has exactly one encoding.
  module Base58
    ALPHABET = '123456789abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ'
    DIGITS = ALPHABET.chars.freeze #: Array[String]
    VALUES = ALPHABET.each_byte.with_index.to_h.freeze #: Hash[Integer, Integer]
    PATTERN = /\A[#{ALPHABET}]+\z/
    UUID_PATTERN = /\A(?:\h{8}-\h{4}-\h{4}-\h{4}-\h{12}|\h{32})\z/

    # Encoded UUIDs are 16-22 characters (16 when all but the last byte are zero),
    # and encoded integers are at most 11, so the two can be told apart by length.
    MIN_UUID_LENGTH = 16
    MAX_UUID_LENGTH = 22
    MAX_INTEGER_LENGTH = 11
    MAX_INTEGER = (2**64) - 1

    # Values are converted in chunks of digits that fit in an Integer, since Bignum arithmetic is slow.
    CHUNK_DIGITS = 10
    CHUNK = 58**CHUNK_DIGITS

    class << self
      # Encodes a UUID (with or without dashes), preserving leading zero bytes as leading `1`s.
      #
      #: (String uuid) -> String
      def encode_uuid(uuid)
        raise ArgumentError, "Invalid UUID: #{uuid.inspect}" unless UUID_PATTERN.match?(uuid)

        value = uuid.delete('-').to_i(16)
        leading_zero_bytes = value.zero? ? 15 : (128 - value.bit_length) / 8

        ('1' * leading_zero_bytes) << encode_value(value)
      end

      # Decodes a UUID (lowercase, with dashes), or returns nil unless the input is the encoding of one.
      #
      #: (String input) -> String?
      def decode_uuid(input)
        return unless input.length.between?(MIN_UUID_LENGTH, MAX_UUID_LENGTH) && PATTERN.match?(input)

        value = decode_value(input)
        leading_ones = input.index(/[^1]/) || (input.length - 1)
        return if leading_ones + (value.zero? ? 1 : (value.bit_length + 7) / 8) != 16

        hex = value.to_s(16).rjust(32, '0')
        "#{hex[0, 8]}-#{hex[8, 4]}-#{hex[12, 4]}-#{hex[16, 4]}-#{hex[20, 12]}"
      end

      # Encodes a 64-bit unsigned integer.
      #
      #: (Integer value) -> String
      def encode_integer(value)
        raise RangeError, "Integer #{value} out of range of u64" unless value.between?(0, MAX_INTEGER)

        encode_value(value)
      end

      # Decodes a 64-bit unsigned integer, or returns nil unless the input is the encoding of one.
      #
      #: (String input) -> Integer?
      def decode_integer(input)
        return if input.length > MAX_INTEGER_LENGTH || !PATTERN.match?(input)
        return if input.length > 1 && input.start_with?('1')

        value = decode_value(input)
        value if value <= MAX_INTEGER
      end

    private

      #: (Integer value) -> String
      def encode_value(value)
        output = +''

        while value >= CHUNK
          value, chunk = value.divmod(CHUNK)
          CHUNK_DIGITS.times do
            chunk, digit = chunk.divmod(58)
            output << DIGITS.fetch(digit)
          end
        end

        loop do
          value, digit = value.divmod(58)
          output << DIGITS.fetch(digit)
          break if value.zero?
        end

        output.reverse!
      end

      #: (String input) -> Integer
      def decode_value(input)
        input.each_char.each_slice(CHUNK_DIGITS).reduce(0) do |value, chunk|
          (value * (58**chunk.size)) + chunk.reduce(0) { |sum, char| (sum * 58) + VALUES.fetch(char.ord) }
        end
      end
    end
  end
end
