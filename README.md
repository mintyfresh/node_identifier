# NodeIdentifier

Encodes ActiveRecord models as compact, opaque, globally-unique identifiers (e.g. for GraphQL Node IDs),
and finds records by them without N+1 queries.

```ruby
NodeIdentifier.encode(user) # => "user_cgE8xTrLZRMjUnFUM5X81"
NodeIdentifier.find('user_cgE8xTrLZRMjUnFUM5X81') # => #<User id: "0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182">
```

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'node_identifier'
```

And then execute:

```bash
$ bundle
```

Precompiled gems are published for common platforms (see [`NodeIdentifier::DefaultIDEncoder`](#nodeidentifierdefaultidencoder)).
Other platforms build the native extension from source, which requires a Rust toolchain (see [Development](#development)).

## Usage

### Encoding

Records are encoded by their model class and primary key:

```ruby
NodeIdentifier.encode(user) # => "user_cgE8xTrLZRMjUnFUM5X81"
NodeIdentifier.encode(post) # => "post_nh" (integer primary key)
NodeIdentifier.encode(line_item) # => "line-item_cgE8xTrLZRMjUnFUM5X81_2" (composite primary key)
NodeIdentifier.encode(audit_log) # => "admin.audit-log_8" (Admin::AuditLog)
```

STI models are encoded as their base class (as with polymorphic associations), so a record keeps its identifier
if its type changes.

A model class and primary key can be encoded without loading the record:

```ruby
NodeIdentifier.encode([User, '0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182']) # => "user_cgE8xTrLZRMjUnFUM5X81"
NodeIdentifier.encode([LineItem, ['0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182', 1]]) # => "line-item_cgE8xTrLZRMjUnFUM5X81_2"
```

### Decoding

Identifiers are decoded into their model class and primary key, or `nil` if they're invalid:

```ruby
NodeIdentifier.decode('user_cgE8xTrLZRMjUnFUM5X81') # => [User, "0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182"]
NodeIdentifier.decode('line-item_cgE8xTrLZRMjUnFUM5X81_2') # => [LineItem, ["0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182", 1]]
NodeIdentifier.decode('user_invalid') # => nil
```

Only canonical identifiers are decoded, so each record has exactly one identifier.
Identifiers are also rejected if they don't match the model's primary key
(e.g. an integer for a UUID primary key, or the wrong number of columns for a composite primary key).

### Finding Records

```ruby
NodeIdentifier.find('user_cgE8xTrLZRMjUnFUM5X81') # => #<User> (or nil)
NodeIdentifier.find!('user_cgE8xTrLZRMjUnFUM5X81') # => #<User> (or raises ActiveRecord::RecordNotFound)
```

Records can be restricted to certain types (classes or modules) with `only:`,
which is useful when an identifier comes from user input:

```ruby
NodeIdentifier.find(identifier, only: Post) # => nil unless the identifier is for a Post
NodeIdentifier.find(identifier, only: [Post, Comment])
NodeIdentifier.find(identifier, only: Commentable)
```

Lists of identifiers are found with one query per table, in the same order:

```ruby
NodeIdentifier.find_all(identifiers) # => [#<User>, nil, #<Post>]
NodeIdentifier.find_all!(identifiers) # => [#<User>, #<Post>] (or raises ActiveRecord::RecordNotFound)
```

### Encoders

Model classes are encoded by `NodeIdentifier.type_encoder`, and primary keys by `NodeIdentifier.id_encoder`.
These can be replaced globally, or passed to any method (e.g. `NodeIdentifier.find(identifier, type_encoder:)`).

#### `NodeIdentifier::DefaultTypeEncoder`

Encodes model classes by their polymorphic name, underscored, with `/` replaced by `.` and `_` replaced by `-`
(e.g. `Admin::AuditLog` is encoded as `admin.audit-log`).

#### `NodeIdentifier::DefaultIDEncoder`

Encodes UUIDs and 64-bit unsigned integers in Base58 (using the Flickr alphabet),
joining the columns of composite primary keys with `_`.

UUIDs are encoded as their 16 bytes (16-22 characters), and integers as numbers (1-11 characters),
so the two are told apart by their length.

Encoding is done by a native extension (`NodeIdentifier::Base58`), which is 20-50x faster than the `base58` gem.
Gems are precompiled for Linux (x86_64 and aarch64, glibc and musl), macOS (x86_64 and arm64),
and Windows (x64 and arm64), so installing them doesn't require Rust.

#### Custom Encoders

Custom encoders extend `NodeIdentifier::TypeEncoder` or `NodeIdentifier::IDEncoder`:

```ruby
class ShortTypeEncoder < NodeIdentifier::TypeEncoder
  TYPES = { 'u' => User, 'p' => Post }.freeze

  def encode(type) = ensure_allowed!(TYPES.key(type) || raise(ArgumentError, "Unknown type: #{type}"))
  def decode(encoded_type) = TYPES[encoded_type]
end

NodeIdentifier.type_encoder = ShortTypeEncoder.new(disallowed_characters: NodeIdentifier::DELIMITER)
NodeIdentifier.encode(user) # => "u_cgE8xTrLZRMjUnFUM5X81"
```

Type encoders must reject the `disallowed_characters`, since `_` delimits the encoded type from the encoded ID
(`ensure_allowed!` raises `ArgumentError` for encoded types that contain them, and `allowed?` checks them).

### Sorbet

NodeIdentifier is typed with inline RBS comments, which Tapioca translates into signatures when generating RBIs:

```bash
$ bin/tapioca gem node_identifier
```

## Development

The native extension is written in Rust, and requires a Rust toolchain and libclang
(set `LIBCLANG_PATH` if it isn't installed system-wide).

```bash
$ bin/setup
$ bundle exec rake compile # builds the native extension
$ bundle exec rake test
$ cargo test
$ bin/rubocop
```

To compare the native Base58 codec with the `base58` gem:

```bash
$ bundle exec ruby bench/base58.rb
```

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
