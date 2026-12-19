# typed: true
# frozen_string_literal: true

module NodeIdentifier
  # Base class for encoding the primary key of a node identifier.
  # Composite primary keys are arrays of their values, in the order of the primary key's columns.
  class IDEncoder
    # Encodes a primary key, or raises `ArgumentError` if it can't be encoded.
    #
    #: (String | Integer | Array[String | Integer] id) -> String
    def encode(id)
      raise NotImplementedError, "#{self.class.name} must implement #encode"
    end

    # Decodes a primary key, or returns nil if the encoded ID is invalid.
    #
    #: (String encoded_id) -> (String | Integer | Array[String | Integer])?
    def decode(encoded_id)
      raise NotImplementedError, "#{self.class.name} must implement #decode"
    end
  end
end
