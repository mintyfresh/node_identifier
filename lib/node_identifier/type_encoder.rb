# typed: true
# frozen_string_literal: true

module NodeIdentifier
  # Base class for encoding the model class of a node identifier.
  # Encoded types mustn't contain the `disallowed_characters`, since they delimit the type from the ID.
  class TypeEncoder
    #: String?
    attr_reader :disallowed_characters

    #: (?disallowed_characters: String?) -> void
    def initialize(disallowed_characters: nil)
      @disallowed_characters = disallowed_characters
    end

    # Encodes a model class, or raises `ArgumentError` if it can't be encoded.
    #
    #: (singleton(ActiveRecord::Base) type) -> String
    def encode(type)
      raise NotImplementedError, "#{self.class.name} must implement #encode"
    end

    # Decodes a model class, or returns nil if the encoded type is invalid.
    #
    #: (String encoded_type) -> singleton(ActiveRecord::Base)?
    def decode(encoded_type)
      raise NotImplementedError, "#{self.class.name} must implement #decode"
    end

    # Checks if an encoded type is free of disallowed characters.
    #
    #: (String encoded_type) -> bool
    def allowed?(encoded_type)
      disallowed_characters.nil? || disallowed_characters.each_char.none? { |char| encoded_type.include?(char) }
    end

  private

    #: (String encoded_type) -> String
    def ensure_allowed!(encoded_type)
      return encoded_type if allowed?(encoded_type)

      raise ArgumentError,
            "Encoded type #{encoded_type.inspect} contains disallowed characters (#{disallowed_characters.inspect})"
    end
  end
end
