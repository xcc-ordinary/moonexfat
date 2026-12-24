// GPT edge cases, out-of-range signature probes and the Show rendering of
// a partition entry.

///|
/// GPT header at LBA 1 with a single entry array entry; `size` / `num`
/// override the header fields so invalid combinations can be exercised.
fn gpt_with(size : Int, num : Int, entry_lba : Int, guid_match : Bool) -> Bytes {
  let guid = [
    0xA2, 0xA0, 0xD0, 0xEB, 0xE5, 0xB9, 0x33, 0x44, 0x87, 0xC0, 0x68, 0xB6,
    0xB7, 0x26, 0x99, 0xC7,
  ]
  Bytes::makei(4096, fn(i) {
    if i >= 512 && i < 520 {
      "EFI PART"[i - 512].to_int().to_byte()
    } else if i >= 584 && i < 592 {
      // Only the low byte is written: an 8-byte field cannot be produced
      // with 32-bit shifts on wasm (the shift count is masked to 5 bits).
      if i == 584 {
        entry_lba.to_byte()
      } else {
        b'\x00'
      }
    } else if i >= 592 && i < 596 {
      ((num >> ((i - 592) * 8)) & 0xFF).to_byte()
    } else if i >= 596 && i < 600 {
      ((size >> ((i - 596) * 8)) & 0xFF).to_byte()
    } else if i >= 1024 && i < 1040 {
      if guid_match {
        guid[i - 1024].to_byte()
      } else {
        b'\x00'
      }
    } else if i >= 1056 && i < 1064 {
      [0x00, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00][i - 1056].to_byte()
    } else if i >= 1064 && i < 1072 {
      [0x0B, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00][i - 1064].to_byte()
    } else {
      b'\x00'
    }
  })
}

///|
test "GPT parsing rejects malformed headers and truncated entry arrays" {
  // Image shorter than the GPT header.
  assert_eq(gpt_partitions(Bytes::make(512, b'\x00')).length(), 0)
  // Entry size below the 128-byte minimum.
  assert_eq(gpt_partitions(gpt_with(64, 1, 2, true)).length(), 0)
  // Entry size above the 4096-byte maximum.
  assert_eq(gpt_partitions(gpt_with(8192, 1, 2, true)).length(), 0)
  // Entry count above the sanity limit.
  assert_eq(gpt_partitions(gpt_with(128, 5000, 2, true)).length(), 0)
  // Entry array beyond the end of the image.
  assert_eq(gpt_partitions(gpt_with(128, 1, 64, true)).length(), 0)
  // A partition whose type GUID is not "Microsoft Basic Data".
  assert_eq(gpt_partitions(gpt_with(128, 1, 2, false)).length(), 0)
  // The healthy combination is still detected.
  let ok = gpt_partitions(gpt_with(128, 1, 2, true))
  assert_eq(ok.length(), 1)
  assert_eq(ok[0].start_lba, 2048L)
  assert_eq(ok[0].lba_count, 12L)
  assert_eq(ok[0].kind, "gpt:basic-data")
}

///|
test "partition entries render through Show" {
  let parts = gpt_partitions(gpt_with(128, 1, 2, true))
  assert_eq(
    "\{parts[0]}",
    "Partition { start_lba: 2048, lba_count: 12, kind: gpt:basic-data }",
  )
  let mbr = mbr_partitions(mbr_disk())
  assert_eq(
    "\{mbr[0]}",
    "Partition { start_lba: 2048, lba_count: 12, kind: mbr:0x7 }",
  )
}

///|
test "scan_partitions covers GPT containers and out-of-range probes" {
  let parts = scan_partitions(gpt_disk())
  assert_eq(parts.length(), 1)
  assert_eq(parts[0].0.start_lba, 2048L)
  assert_eq(parts[0].1, true)
  // A partition that starts beyond the end of the image cannot be probed.
  let beyond = Bytes::makei(1024, fn(i) {
    if i == 450 {
      b'\x07'
    } else if i >= 454 && i < 458 {
      ((100000 >> ((i - 454) * 8)) & 0xFF).to_byte()
    } else if i >= 458 && i < 462 {
      ((12 >> ((i - 458) * 8)) & 0xFF).to_byte()
    } else if i == 510 {
      b'\x55'
    } else if i == 511 {
      b'\xAA'
    } else {
      b'\x00'
    }
  })
  let scanned = scan_partitions(beyond)
  assert_eq(scanned.length(), 1)
  assert_eq(scanned[0].1, false)
  assert_eq(exfat_offset(beyond), None)
}
