//! Native Base58 codec for node identifiers.
//!
//! Uses the Flickr alphabet, and is byte-for-byte compatible with the `base58` gem's
//! `binary_to_base58`/`base58_to_binary` (for UUIDs) and `int_to_base58`/`base58_to_int` (for integers).
//! Only canonical encodings are decoded, so each identifier maps to exactly one ID.

use magnus::{function, prelude::*, Error, Ruby};

const ALPHABET: &[u8; 58] = b"123456789abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ";
const INVALID: u8 = u8::MAX;
const DECODE_TABLE: [u8; 256] = {
    let mut table = [INVALID; 256];
    let mut index = 0;
    while index < ALPHABET.len() {
        table[ALPHABET[index] as usize] = index as u8;
        index += 1;
    }
    table
};

/// The longest Base58 encoding of a UUID (16 bytes).
pub const MAX_UUID_LENGTH: usize = 22;
/// The shortest Base58 encoding of a UUID: 15 leading zero bytes, followed by a non-zero byte.
pub const MIN_UUID_LENGTH: usize = 16;
/// The longest Base58 encoding of a 64-bit unsigned integer.
pub const MAX_INTEGER_LENGTH: usize = 11;

fn encode_u128(mut value: u128, output: &mut Vec<u8>) {
    let start = output.len();
    loop {
        output.push(ALPHABET[(value % 58) as usize]);
        value /= 58;
        if value == 0 {
            break;
        }
    }
    output[start..].reverse();
}

fn decode_u128(input: &[u8]) -> Option<u128> {
    input.iter().try_fold(0u128, |value, &byte| {
        let digit = DECODE_TABLE[byte as usize];
        if digit == INVALID {
            return None;
        }
        value.checked_mul(58)?.checked_add(digit as u128)
    })
}

fn hex_value(byte: u8) -> Option<u8> {
    match byte {
        b'0'..=b'9' => Some(byte - b'0'),
        b'a'..=b'f' => Some(byte - b'a' + 10),
        b'A'..=b'F' => Some(byte - b'A' + 10),
        _ => None,
    }
}

/// Parses a UUID, with or without dashes (`xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx` or 32 hex digits).
pub fn parse_uuid(uuid: &str) -> Option<u128> {
    let bytes = uuid.as_bytes();
    let dashed = match bytes.len() {
        36 => true,
        32 => false,
        _ => return None,
    };

    let mut value = 0u128;
    for (index, &byte) in bytes.iter().enumerate() {
        if dashed && matches!(index, 8 | 13 | 18 | 23) {
            if byte != b'-' {
                return None;
            }
            continue;
        }
        value = (value << 4) | hex_value(byte)? as u128;
    }

    Some(value)
}

/// Formats a UUID as lowercase hex, with dashes.
pub fn format_uuid(value: u128) -> String {
    const HEX: &[u8; 16] = b"0123456789abcdef";
    let mut output = Vec::with_capacity(36);
    for index in 0..32 {
        if matches!(index, 8 | 12 | 16 | 20) {
            output.push(b'-');
        }
        output.push(HEX[((value >> (124 - index * 4)) & 0xf) as usize]);
    }
    // SAFETY: the output only contains ASCII characters.
    unsafe { String::from_utf8_unchecked(output) }
}

/// Encodes a UUID's 16 bytes, preserving leading zero bytes as leading `1`s.
pub fn encode_uuid_value(value: u128) -> String {
    let leading_zero_bytes = if value == 0 { 15 } else { (value.leading_zeros() / 8) as usize };
    let mut output = Vec::with_capacity(MAX_UUID_LENGTH);
    output.resize(leading_zero_bytes, ALPHABET[0]);
    encode_u128(value, &mut output);
    // SAFETY: the output only contains ASCII characters.
    unsafe { String::from_utf8_unchecked(output) }
}

/// Decodes a UUID's 16 bytes, rejecting any encoding that doesn't decode to exactly 16 bytes.
pub fn decode_uuid_value(input: &str) -> Option<u128> {
    let bytes = input.as_bytes();
    if !(MIN_UUID_LENGTH..=MAX_UUID_LENGTH).contains(&bytes.len()) {
        return None;
    }

    let value = decode_u128(bytes)?;
    let leading_ones = bytes.iter().take_while(|&&byte| byte == ALPHABET[0]).count();
    let leading_zero_bytes = if leading_ones == bytes.len() { leading_ones - 1 } else { leading_ones };
    let value_bytes = if value == 0 { 1 } else { 16 - (value.leading_zeros() / 8) as usize };

    (leading_zero_bytes + value_bytes == 16).then_some(value)
}

/// Encodes a non-negative integer, without leading `1`s.
pub fn encode_integer_value(value: u64) -> String {
    let mut output = Vec::with_capacity(MAX_INTEGER_LENGTH);
    encode_u128(value as u128, &mut output);
    // SAFETY: the output only contains ASCII characters.
    unsafe { String::from_utf8_unchecked(output) }
}

/// Decodes a non-negative integer, rejecting leading `1`s (except for zero itself).
pub fn decode_integer_value(input: &str) -> Option<u64> {
    let bytes = input.as_bytes();
    if bytes.is_empty() || bytes.len() > MAX_INTEGER_LENGTH || (bytes.len() > 1 && bytes[0] == ALPHABET[0]) {
        return None;
    }

    decode_u128(bytes)?.try_into().ok()
}

fn encode_uuid(ruby: &Ruby, uuid: String) -> Result<String, Error> {
    let value = parse_uuid(&uuid)
        .ok_or_else(|| Error::new(ruby.exception_arg_error(), format!("invalid UUID: {uuid:?}")))?;

    Ok(encode_uuid_value(value))
}

fn decode_uuid(input: String) -> Option<String> {
    decode_uuid_value(&input).map(format_uuid)
}

fn encode_integer(value: u64) -> String {
    encode_integer_value(value)
}

fn decode_integer(input: String) -> Option<u64> {
    decode_integer_value(&input)
}

#[magnus::init]
fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.define_module("NodeIdentifier")?.define_module("Base58")?;
    module.const_set("MIN_UUID_LENGTH", MIN_UUID_LENGTH)?;
    module.const_set("MAX_UUID_LENGTH", MAX_UUID_LENGTH)?;
    module.const_set("MAX_INTEGER_LENGTH", MAX_INTEGER_LENGTH)?;
    module.const_set("MAX_INTEGER", u64::MAX)?;
    module.define_singleton_method("encode_uuid", function!(encode_uuid, 1))?;
    module.define_singleton_method("decode_uuid", function!(decode_uuid, 1))?;
    module.define_singleton_method("encode_integer", function!(encode_integer, 1))?;
    module.define_singleton_method("decode_integer", function!(decode_integer, 1))?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_uuid_round_trip() {
        for uuid in [
            "00000000-0000-0000-0000-000000000000",
            "00000000-0000-0000-0000-0000000000ff",
            "00ffffff-ffff-ffff-ffff-ffffffffffff",
            "0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182",
            "ffffffff-ffff-ffff-ffff-ffffffffffff",
        ] {
            let encoded = encode_uuid_value(parse_uuid(uuid).unwrap());
            assert!((MIN_UUID_LENGTH..=MAX_UUID_LENGTH).contains(&encoded.len()), "{encoded}");
            assert_eq!(uuid, format_uuid(decode_uuid_value(&encoded).unwrap()));
        }
    }

    #[test]
    fn test_uuid_matches_base58_gem() {
        // Base58.binary_to_base58(["0192d4a87c3e7f1a9b2c3d4e5f607182"].pack('H*'))
        assert_eq!("cgE8xTrLZRMjUnFUM5X81", encode_uuid_value(parse_uuid("0192d4a8-7c3e-7f1a-9b2c-3d4e5f607182").unwrap()));
        assert_eq!("1111111111111111", encode_uuid_value(0));
    }

    #[test]
    fn test_uuid_rejects_non_canonical_encodings() {
        assert_eq!(None, decode_uuid_value("1cgE8xTrLZRMjUnFUM5X81")); // 17 bytes
        assert_eq!(None, decode_uuid_value("ZZZZZZZZZZZZZZZZZZZZZZ")); // more than 16 bytes
        assert_eq!(None, decode_uuid_value("0OIlzzzzzzzzzzzzzzzzzz")); // outside the alphabet
        assert_eq!(None, decode_uuid_value("11111111111111111")); // 17 zero bytes
    }

    #[test]
    fn test_parse_uuid_rejects_malformed_input() {
        assert_eq!(None, parse_uuid("0192d4a8-7c3e-7f1a-9b2c-3d4e5f60718"));
        assert_eq!(None, parse_uuid("0192d4a87-c3e-7f1a-9b2c-3d4e5f607182"));
        assert_eq!(None, parse_uuid("0192d4a8-7c3e-7f1a-9b2c-3d4e5f60718g"));
        assert_eq!(Some(1), parse_uuid("00000000000000000000000000000001"));
    }

    #[test]
    fn test_integer_round_trip() {
        for value in [0, 1, 57, 58, 1_000_000, i64::MAX as u64, u64::MAX] {
            assert_eq!(Some(value), decode_integer_value(&encode_integer_value(value)));
        }
        assert_eq!("1", encode_integer_value(0));
        assert_eq!("21", encode_integer_value(58));
    }

    #[test]
    fn test_integer_rejects_non_canonical_encodings() {
        assert_eq!(None, decode_integer_value(""));
        assert_eq!(None, decode_integer_value("11"));
        assert_eq!(None, decode_integer_value("ZZZZZZZZZZZ")); // more than 64 bits
        assert_eq!(None, decode_integer_value("0"));
    }
}
