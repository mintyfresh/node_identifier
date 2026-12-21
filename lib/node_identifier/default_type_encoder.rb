# typed: true
# frozen_string_literal: true

module NodeIdentifier
  # Encodes model classes by their polymorphic name, underscored, with `/` replaced by `.` and `_` by `-`
  # (e.g. `Admin::UserProfile` is encoded as `admin.user-profile`).
  # Only canonical encodings are decoded, so that each model class has exactly one encoding.
  #
  # Inflecting names is slow, so the results are cached. Only names are cached (rather than classes),
  # so that reloaded classes are neither returned nor retained.
  class DefaultTypeEncoder < TypeEncoder
    PATTERN = /\A[a-z0-9]+(?:[.-][a-z0-9]+)*\z/

    #: (?disallowed_characters: String?) -> void
    def initialize(disallowed_characters: nil)
      super
      @encoded_types = {} #: Hash[String, String]
      @class_names = {} #: Hash[String, String]
    end

    # @override
    #: (singleton(ActiveRecord::Base) type) -> String
    def encode(type)
      name = type.polymorphic_name
      @encoded_types[name] ||= ensure_allowed!(name.underscore.tr('/_', '.-')).freeze
    end

    # @override
    #: (String encoded_type) -> singleton(ActiveRecord::Base)?
    def decode(encoded_type)
      class_name = @class_names[encoded_type] || class_name_for(encoded_type)
      type = class_name&.safe_constantize
      return unless type.is_a?(Class) && type < ActiveRecord::Base

      # STI models are encoded as their base class, so their own names aren't canonical
      return unless encode(type) == encoded_type

      # Only cached once valid, so that untrusted input can't grow the cache
      @class_names[encoded_type] ||= class_name
      type
    end

  private

    #: (String encoded_type) -> String?
    def class_name_for(encoded_type)
      encoded_type.tr('.-', '/_').camelize if PATTERN.match?(encoded_type) && allowed?(encoded_type)
    end
  end
end
