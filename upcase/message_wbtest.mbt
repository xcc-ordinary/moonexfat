// Structured up-case errors must render readable messages.

///|
test "every up-case error renders a readable message" {
  assert_eq(
    ChecksumMismatch(0x88E38EE3U, 0x1234U).message(),
    "up-case checksum mismatch: expected 0x88e38ee3, found 0x1234",
  )
  assert_eq(
    TableTooShort(50).message(),
    "up-case table expands to 50 entries, needs at least 128",
  )
  assert_eq(
    OddLength(257).message(),
    "up-case table length 257 is not a multiple of 2",
  )
  assert_eq(
    NotIdentity(65).message(),
    "up-case entry 65 violates the ASCII mapping rule",
  )
  assert_eq(
    TruncatedCompression(128).message(),
    "up-case compression marker at entry 128 has no following count",
  )
  assert_eq(
    InvalidCompression(0).message(),
    "up-case compression count 0 is zero or overflows the code-point space",
  )
}
