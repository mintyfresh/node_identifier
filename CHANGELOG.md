## [Unreleased]

- Cache encoded types in `NodeIdentifier::DefaultTypeEncoder` (which now returns frozen strings)

## [0.1.0] - 2026-12-19

- Initial release
- Pluggable `NodeIdentifier::TypeEncoder` and `NodeIdentifier::IDEncoder`
- Integer and composite primary keys
- `NodeIdentifier.find_all` to find records in one query per table
- Native Base58 codec
