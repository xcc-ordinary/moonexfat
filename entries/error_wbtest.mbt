// Every directory-entry constraint must render a readable message; the
// remaining scan paths (malformed sets, non-file entry types, up-case-free
// scanning) and UTF-16 surrogate-pair names are covered here.
//
// NameHash expectations were computed independently (PowerShell, spec
// §7.4.2 rotate-right-1 over UTF-16LE bytes of the up-cased name).

///|
fn ascii_upcase() -> @upcase.UpcaseTable {
  let table = Bytes::makei(256, fn(i) {
    if i % 2 == 0 {
      let u = i / 2
      let v = if u >= 97 && u <= 122 {
        u - 32
      } else {
        u
      }
      v.to_byte()
    } else {
      b'\x00'
    }
  })
  @upcase.UpcaseTable::parse(table, 0x88E38EE3U) catch {
    e => abort("upcase setup failed: " + e.message())
  }
}

///|
/// UTF-16 code units of a name, splitting astral characters into
/// surrogate pairs exactly as exFAT stores them.
fn utf16_units(s : String) -> Array[Int] {
  let out : Array[Int] = []
  for c in s.iter() {
    let u = c.to_int()
    if u > 0xFFFF {
      let v = u - 0x10000
      out.push(0xD800 + (v >> 10))
      out.push(0xDC00 + (v & 0x3FF))
    } else {
      out.push(u)
    }
  }
  out
}

///|
fn set_checksum_of(set : Bytes) -> Int {
  let mut sum = 0
  for i in 0..<set.length() {
    if i == 2 || i == 3 {
      continue
    }
    sum = (((sum & 1) << 15) + (sum >> 1) + set.at(i).to_int()) & 0xFFFF
  }
  sum
}

///|
/// A file entry set with explicit control over every field the scanner
/// validates: SecondaryCount, stream / name entry types, NameLength, the
/// stored NameHash and whether SetChecksum is written.
fn raw_set(
  units : Array[Int],
  sc : Int,
  stream_type : Int,
  name_type : Int,
  name_len : Int,
  stored_hash : Int,
  fix : Bool,
) -> Bytes {
  let total = 32 * (1 + sc)
  let base = Bytes::makei(total, fn(i) {
    let rel = i % 32
    let which = i / 32
    if which == 0 {
      if rel == 0 {
        b'\x85'
      } else if rel == 1 {
        sc.to_byte()
      } else {
        b'\x00'
      }
    } else if which == 1 {
      if rel == 0 {
        stream_type.to_byte()
      } else if rel == 3 {
        name_len.to_byte()
      } else if rel == 4 {
        (stored_hash & 0xFF).to_byte()
      } else if rel == 5 {
        ((stored_hash >> 8) & 0xFF).to_byte()
      } else {
        b'\x00'
      }
    } else {
      let k = which - 2
      if rel == 0 {
        name_type.to_byte()
      } else if rel >= 2 {
        let idx = k * 15 + (rel - 2) / 2
        if idx < units.length() {
          let u = units[idx]
          if rel % 2 == 0 {
            (u & 0xFF).to_byte()
          } else {
            ((u >> 8) & 0xFF).to_byte()
          }
        } else {
          b'\x00'
        }
      } else {
        b'\x00'
      }
    }
  })
  if fix {
    let cs = set_checksum_of(base)
    Bytes::makei(total, fn(i) {
      if i == 2 {
        (cs & 0xFF).to_byte()
      } else if i == 3 {
        ((cs >> 8) & 0xFF).to_byte()
      } else {
        base.at(i)
      }
    })
  } else {
    base
  }
}

///|
fn scan_msg(dir : Bytes, upcase : @upcase.UpcaseTable?) -> String {
  let listing = list_dir(dir, upcase) catch {
    e => return e.message()
  }
  ignore(listing)
  "ok"
}

///|
fn dir_of(parts : Array[Bytes]) -> Bytes {
  concat(parts)
}

///|
test "every entries error renders a readable message" {
  assert_eq(
    TruncatedSet(64).message(),
    "directory entry set at 64 is truncated",
  )
  assert_eq(
    BadSecondaryCount(1).message(),
    "file entry SecondaryCount 1 out of range 2..18",
  )
  assert_eq(
    SetChecksumMismatch(0x357E, 0x1234).message(),
    "entry set checksum mismatch: expected 0x357e, found 0x1234",
  )
  assert_eq(
    MissingStream(96).message(),
    "file entry at 96 lacks a Stream Extension (0xC0)",
  )
  assert_eq(
    BadFileNameEntry(160).message(),
    "expected File Name entry (0xC1) at 160",
  )
  assert_eq(
    NameLengthInvalid(0).message(),
    "NameLength 0 does not fit the file name entries",
  )
  assert_eq(
    NameHashMismatch(0x3046, 0x1234).message(),
    "name hash mismatch: expected 0x3046, found 0x1234",
  )
}

///|
test "find_special only accepts bitmap and up-case entry types" {
  let dir = concat([entry(0x81, 0, 3U, 61L), Bytes::make(32, b'\x00')])
  assert_eq(find_special(dir, 0x81).unwrap().first_cluster, 3U)
  assert_eq(find_special(dir, 0x83), None)
  assert_eq(find_special(dir, 0x85), None)
  assert_eq(find_special(dir, 0x00), None)
}

///|
test "volume label with an out-of-range character count is rejected" {
  let label = Bytes::makei(32, fn(i) {
    match i {
      0 => b'\x83'
      1 => b'\x0C' // 12 > 11
      _ => b'\x00'
    }
  })
  assert_eq(volume_label(label), None)
}

///|
test "scan rejects malformed entry sets" {
  let tail = Bytes::make(32, b'\x00')
  // SecondaryCount below the minimum.
  assert_eq(
    scan_msg(dir_of([raw_set([0x41], 1, 0xC0, 0xC1, 1, 0, true), tail]), None),
    "file entry SecondaryCount 1 out of range 2..18",
  )
  // Set longer than the directory buffer.
  let long = raw_set([0x41], 2, 0xC0, 0xC1, 1, 0, true)
  assert_eq(
    scan_msg(@util.slice(long, 0, 64), None),
    "directory entry set at 0 is truncated",
  )
  // Missing Stream Extension.
  assert_eq(
    scan_msg(dir_of([raw_set([0x41], 2, 0xC1, 0xC1, 1, 0, true), tail]), None),
    "file entry at 0 lacks a Stream Extension (0xC0)",
  )
  // Name entry with the wrong type.
  assert_eq(
    scan_msg(dir_of([raw_set([0x41], 2, 0xC0, 0xC0, 1, 0, true), tail]), None),
    "expected File Name entry (0xC1) at 64",
  )
  // NameLength larger than the name entries can hold, and zero.
  assert_eq(
    scan_msg(dir_of([raw_set([0x41], 2, 0xC0, 0xC1, 16, 0, true), tail]), None),
    "NameLength 16 does not fit the file name entries",
  )
  assert_eq(
    scan_msg(dir_of([raw_set([0x41], 2, 0xC0, 0xC1, 0, 0, true), tail]), None),
    "NameLength 0 does not fit the file name entries",
  )
  // Stale SetChecksum (bytes 2..3 left zero).
  let stale = raw_set([0x41], 2, 0xC0, 0xC1, 1, 0, false)
  let actual = set_checksum_of(stale)
  assert_eq(
    scan_msg(dir_of([stale, tail]), None),
    "entry set checksum mismatch: expected 0x0, found 0x\{actual.to_string(radix=16)}",
  )
}

///|
test "NameHash is verified only when an up-case table is supplied" {
  let uc = ascii_upcase()
  let wrong = raw_set(utf16_units("OK.TXT"), 2, 0xC0, 0xC1, 6, 0x1234, true)
  let dir = dir_of([wrong, Bytes::make(32, b'\x00')])
  let computed = name_hash("OK.TXT", uc)
  assert_eq(computed, 0x2B98)
  assert_eq(
    scan_msg(dir, Some(uc)),
    "name hash mismatch: expected 0x1234, found 0x\{computed.to_string(radix=16)}",
  )
  // Without a table the name hash cannot be checked.
  assert_eq(scan_msg(dir, None), "ok")
}

///|
test "scan skips vendor-extension and deleted entry sets" {
  let uc = ascii_upcase()
  let ok = raw_set(utf16_units("OK.TXT"), 2, 0xC0, 0xC1, 6, 0x2B98, true)
  let dir = dir_of([
    entry(0x03, 0, 0U, 0L), // unknown primary without secondaries
    entry(0xA0, 1, 0U, 0L), // vendor extension set (1 secondary)
    Bytes::make(32, b'\xA1'),
    entry(0x05, 2, 0U, 0L), // deleted set, skipped in live mode
    Bytes::make(32, b'\x40'),
    Bytes::make(32, b'\x41'),
    ok,
    Bytes::make(32, b'\x00'),
  ])
  let listing = list_dir(dir, Some(uc)) catch {
    e => abort("scan failed: " + e.message())
  }
  assert_eq(listing.length(), 1)
  assert_eq(listing[0].name, "OK.TXT")
}

///|
test "a vendor secondary entry cannot masquerade as a metadata entry" {
  // 0xA0 declares one secondary entry whose type byte happens to be 0x81;
  // metadata discovery must skip the whole vendor set.
  let dir = concat([
    entry(0xA0, 1, 0U, 0L),
    entry(0x81, 0, 0U, 0L),
    entry(0x81, 0, 3U, 61L),
    Bytes::make(32, b'\x00'),
  ])
  assert_eq(find_special(dir, 0x81).unwrap().first_cluster, 3U)
}

///|
test "UTF-16 surrogate-pair names round-trip and hash per spec" {
  let uc = ascii_upcase()
  let name = "A\u{1F600}B"
  let units = utf16_units(name)
  assert_eq(units.length(), 4)
  assert_eq(units[1], 0xD83D)
  assert_eq(units[2], 0xDE00)
  assert_eq(name_hash(name, uc), 0x6A68)
  // Case folding applies to the ASCII parts only.
  assert_eq(name_hash("a\u{1F600}b", uc), 0x6A68)
  let set = raw_set(units, 2, 0xC0, 0xC1, 4, 0x6A68, true)
  let dir = dir_of([set, Bytes::make(32, b'\x00')])
  let listing = list_dir(dir, Some(uc)) catch {
    e => abort("scan failed: " + e.message())
  }
  assert_eq(listing.length(), 1)
  assert_eq(listing[0].name, name)
}
