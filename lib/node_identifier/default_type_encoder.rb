# typed: true
# frozen_string_literal: true

module NodeIdentifier
  # Encodes model classes by their polymorphic name, underscored, with `/` replaced by `.` and `_` by `-`
  # (e.g. `Admin::UserProfile` is encoded as `admin.user-profile`).
  # Only canonical encodings are decoded, so that each model class has exactly one encoding.
  class DefaultTypeEncoder < TypeEncoder
    PATTERN = /\A[a-z0-9]+(?:[.-][a-z0-9]+)*\z/

    # @override
    #: (singleton(ActiveRecord::Base) type) -> String
    def encode(type)
      ensure_allowed!(type.polymorphic_name.underscore.tr('/_', '.-'))
    end

    # @override
    #: (String encoded_type) -> singleton(ActiveRecord::Base)?
    def decode(encoded_type)
      return unless PATTERN.match?(encoded_type) && allowed?(encoded_type)

      type = encoded_type.tr('.-', '/_').camelize.safe_constantize
      return unless type.is_a?(Class) && type < ActiveRecord::Base

      # STI models are encoded as their base class, so their own names aren't canonical
      type if encode(type) == encoded_type
    end
  end
end
