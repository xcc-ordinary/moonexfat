// Black-box acceptance tests: published API only, no whitebox access.
// SHA-256 expectations were computed independently with .NET, not by the
// library under test.

///|
async fn mini() -> Bytes {
  @fs.read_binary("testdata/mini.exfat")
}

///|
fn entry_named(
  list : Array[@entries.FileEntry],
  name : String,
) -> @entries.FileEntry? {
  for e in list {
    if e.name == name {
      return Some(e)
    }
  }
  None
}

///|
fn allocated(bm : @bitmap.Bitmap, cluster : UInt) -> Bool {
  bm.is_allocated(cluster) catch {
    _ => false
  }
}

///|
fn fat_text(vol : @volume.Volume, cluster : UInt) -> String {
  let e = vol.fat.entry(cluster) catch {
    err => return err.message()
  }
  "\{e}"
}

///|
async test "integration: open_disk exposes geometry, label and summary" {
  let vol = @volume.Volume::open_disk(mini())
  assert_eq(vol.boot.sector_size(), 512)
  assert_eq(vol.boot.sectors_per_cluster(), 1)
  assert_eq(vol.boot.cluster_size(), 512)
  assert_eq(vol.boot.cluster_count, 484U)
  assert_eq(vol.boot.root_dir_cluster, 2U)
  assert_eq(vol.boot.volume_serial, 0x20261125U)
  assert_eq(vol.boot.number_of_fats, 1)
  assert_eq(vol.boot.percent_in_use, 2)
  assert_eq(vol.label, Some("TEST"))
  assert_eq(
    @integration.summarize(vol),
    "TEST: 3 files, 1 dirs, 9/484 clusters allocated",
  )
}

///|
async test "integration: listing, resolution and structured errors" {
  let vol = @volume.Volume::open_disk(mini())
  let root = vol.list_root()
  assert_eq(root.length(), 3)
  let hello = match entry_named(root, "HELLO.TXT") {
    Some(e) => e
    None => abort("HELLO.TXT missing from root")
  }
  assert_eq(hello.data_length, 27L)
  assert_eq(hello.is_dir(), false)
  assert_eq(hello.no_fat_chain, true)
  assert_eq(hello.first_cluster, 5U)
  let data = match entry_named(root, "DATA.BIN") {
    Some(e) => e
    None => abort("DATA.BIN missing from root")
  }
  assert_eq(data.data_length, 1200L)
  assert_eq(data.no_fat_chain, false)
  assert_eq(data.first_cluster, 6U)
  let sub = match entry_named(root, "SUB") {
    Some(e) => e
    None => abort("SUB missing from root")
  }
  assert_eq(sub.is_dir(), true)
  let inside = vol.list_dir_entry(sub)
  assert_eq(inside.length(), 1)
  assert_eq(inside[0].name, "NESTED.TXT")
  // Case-insensitive resolution, with and without a leading slash.
  assert_eq(vol.resolve("sub/nested.txt").name, "NESTED.TXT")
  assert_eq(vol.resolve("SUB/NESTED.TXT").data_length, 18L)
  assert_eq(vol.resolve("/HELLO.TXT").name, "HELLO.TXT")
  // Failures are structured errors with readable messages.
  let missing = try {
    ignore(vol.resolve("NOPE.TXT"))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(missing, "path not found: NOPE.TXT")
  let not_dir = try {
    ignore(vol.list_dir_entry(hello))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(not_dir, "not a directory: HELLO.TXT")
}

///|
async test "integration: file contents match independently computed vectors" {
  let vol = @volume.Volume::open_disk(mini())
  let hello = vol.read_file(vol.resolve("HELLO.TXT"))
  assert_eq(hello.length(), 27)
  assert_eq(@utf8.decode(hello), "Hello, exFAT from MoonBit!\n")
  assert_eq(
    @util.sha256_hex(hello),
    "e1bc749fdff5b64bef700347c76f9f37a275029b756cf0d931eae036fc73733a",
  )
  let data = vol.read_file(vol.resolve("DATA.BIN"))
  assert_eq(data.length(), 1200)
  for i in 0..<1200 {
    assert_eq(data.at(i).to_int(), i % 251)
  }
  assert_eq(
    @util.sha256_hex(data),
    "27dd43e8c516b70a84c9d8f18aa77112f5acf4df685ecd7de556dbe989739ced",
  )
  let nested = vol.read_file(vol.resolve("SUB/NESTED.TXT"))
  assert_eq(
    @util.sha256_hex(nested),
    "c6c7ba77acdeec8fe872dcc54128f8a71d70b3ae900c8d1fd4cd2fcd41871c07",
  )
  // Fragmented file: FAT chain and the contiguous run it forms.
  let chain = vol.cluster_chain(6U)
  assert_eq(chain.length(), 3)
  assert_eq(chain[0], 6U)
  assert_eq(chain[1], 7U)
  assert_eq(chain[2], 8U)
  let runs = vol.cluster_runs(vol.resolve("DATA.BIN"))
  assert_eq(runs.length(), 1)
  assert_eq(runs[0].0, 6U)
  assert_eq(runs[0].1, 3)
  let hello_runs = vol.cluster_runs(vol.resolve("HELLO.TXT"))
  assert_eq(hello_runs.length(), 1)
  assert_eq(hello_runs[0].0, 5U)
  assert_eq(hello_runs[0].1, 1)
}

///|
async test "integration: verify and usage reports" {
  let vol = @volume.Volume::open_disk(mini())
  let r = vol.verify()
  assert_eq(r.files, 3)
  assert_eq(r.dirs, 1)
  assert_eq(r.fat_bitmap_mismatches, 0)
  assert_eq(r.orphan_clusters, 0)
  assert_eq(r.percent_in_use_ok, true)
  assert_eq(r.problems.length(), 0)
  let u = vol.usage()
  assert_eq(u.cluster_size, 512L)
  assert_eq(u.total_clusters, 484L)
  assert_eq(u.allocated_clusters, 9L)
  assert_eq(u.free_clusters, 475L)
  assert_eq(u.total_bytes, 247808L)
  assert_eq(u.allocated_bytes, 4608L)
  assert_eq(u.free_bytes, 243200L)
  // The bitmap view agrees with the usage totals.
  assert_eq(vol.bitmap.allocated_count(), 9)
  assert_eq(allocated(vol.bitmap, 2U), true)
  assert_eq(allocated(vol.bitmap, 10U), true)
  assert_eq(allocated(vol.bitmap, 11U), false)
}

///|
async test "integration: deleted file inside a live directory is recovered" {
  let vol = @volume.Volume::open_disk(mini())
  // The root directory itself holds no deleted entries ...
  assert_eq(vol.list_deleted_root().length(), 0)
  // ... but the still-live SUB directory does.
  let del = vol.list_deleted_dir(vol.resolve("SUB"))
  assert_eq(del.length(), 1)
  assert_eq(del[0].name, "LOST.TXT")
  assert_eq(del[0].deleted, true)
  assert_eq(vol.deleted_intact(del[0]), true)
  let e = vol.resolve_deleted("SUB/LOST.TXT")
  assert_eq(e.first_cluster, 12U)
  let recovered = vol.recover(e)
  assert_eq(@utf8.decode(recovered), "lost\n")
  assert_eq(
    @util.sha256_hex(recovered),
    "ed1d1a8db09e369fa33bde54f504d1fda0161a5ccd8a0d5517d92456fec28c41",
  )
  // Deleted files map to their former contiguous run.
  let runs = vol.cluster_runs(e)
  assert_eq(runs.length(), 1)
  assert_eq(runs[0].0, 12U)
  assert_eq(runs[0].1, 1)
  // Deleted-path resolution is case-insensitive too.
  assert_eq(vol.resolve_deleted("sub/lost.txt").name, "LOST.TXT")
  // A live path is still reachable through the deleted resolver.
  assert_eq(vol.resolve_deleted("SUB/NESTED.TXT").name, "NESTED.TXT")
}

///|
async test "integration: timeline, tree and find" {
  let vol = @volume.Volume::open_disk(mini())
  let tl = vol.timeline()
  assert_eq(tl.length(), 5)
  let mut deleted_events = 0
  let mut deleted_path = ""
  for ev in tl {
    if ev.deleted {
      deleted_events = deleted_events + 1
      deleted_path = ev.path
    }
  }
  assert_eq(deleted_events, 1)
  assert_eq(deleted_path, "SUB/LOST.TXT")
  assert_eq(vol.tree().length(), 4)
  let hits = vol.find("nested")
  assert_eq(hits.length(), 1)
  assert_eq(hits[0].0, "SUB/NESTED.TXT")
  assert_eq(vol.find("zzz").length(), 0)
}

///|
async test "integration: unallocated-space strings (ASCII and UTF-16LE)" {
  let vol = @volume.Volume::open_disk(mini())
  let ascii = vol.unallocated_strings(4)
  assert_eq(ascii.length(), 1)
  assert_eq(ascii[0].cluster, 12U)
  assert_eq(ascii[0].offset, 0)
  assert_eq(ascii[0].text, "lost")
  let wide = vol.unallocated_strings_utf16(4)
  assert_eq(wide.length(), 1)
  assert_eq(wide[0].cluster, 13U)
  assert_eq(wide[0].text, "WIDE")
  // A higher threshold filters the same runs out.
  assert_eq(vol.unallocated_strings(5).length(), 0)
}

///|
async test "integration: boot region, backup region, flags and disk scan" {
  let img = mini()
  let boot = @boot.verify_boot_region(img)
  assert_eq(boot.cluster_count, 484U)
  let status = @boot.verify_backup_region(img, boot)
  assert_eq("\{status}", "Valid")
  let flags = @boot.decode_volume_flags(boot.volume_flags)
  assert_eq(flags.active_fat, 1)
  assert_eq(flags.volume_dirty, false)
  assert_eq(flags.media_failure, false)
  // A raw volume has no partition table and starts at offset 0.
  assert_eq(@disk.exfat_offset(img), Some(0L))
  assert_eq(@disk.mbr_partitions(img).length(), 0)
  assert_eq(@disk.gpt_partitions(img).length(), 0)
  assert_eq(@disk.scan_partitions(img).length(), 0)
  // The stored boot checksum (sector 11) matches a fresh computation.
  let sum = @boot.boot_checksum(img, 512)
  assert_eq(sum, @util.le_u32(img, 11 * 512))
  // The up-case table is loaded and case-folds ASCII.
  let vol = @volume.Volume::open_disk(img)
  assert_eq(vol.upcase.length(), 128)
  assert_eq(vol.upcase.upcase_string("MixedCase"), "MIXEDCASE")
}

///|
test "integration: pure helpers need no image" {
  assert_eq(
    @util.sha256_hex(b"abc"),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  assert_eq(
    @util.sha256_hex(b""),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  assert_eq(@util.le_u16(b"\x01\x02", 0), 0x0201)
  assert_eq(@util.le_u32(b"\x01\x02\x03\x04", 0), 0x04030201U)
  assert_eq(@util.le_u64(b"\x01\x02\x03\x04\x05\x06\x07\x08", 0), 0x0807060504030201L)
  assert_eq(@utf8.decode(@util.slice(b"abcdef", 1, 3)), "bcd")
  assert_eq(@util.file_extension("a/b.JPG"), "jpg")
  assert_eq(@util.file_extension("noext"), "")
  assert_eq("\{@util.check_signature("x.jpg", b"\xFF\xD8\xFF\x00")}", "Matched")
  assert_eq(
    "\{@util.check_signature("x.jpg", b"NOPE")}",
    "Mismatch(JPEG SOI FF D8 FF)",
  )
  assert_eq("\{@util.check_signature("x.txt", b"hello")}", "Unknown")
  // Bitmap: bit i describes cluster i+2.
  let bm = @bitmap.Bitmap::new(b"\xFF\x01", 16U) catch {
    e => abort(e.message())
  }
  assert_eq(bm.allocated_count(), 9)
  assert_eq(allocated(bm, 2U), true)
  assert_eq(allocated(bm, 10U), true)
  assert_eq(allocated(bm, 11U), false)
  let oob = try {
    ignore(bm.is_allocated(18U))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(oob, "cluster 18 out of bitmap range")
  let small = try {
    ignore(@bitmap.Bitmap::new(b"\xFF", 16U))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(small, "bitmap has 1 bytes, needs 2")
  // FAT view over a hand-built table.
  let fat = @fat.FatView::new(
    b"\x00\x00\x00\x00\x00\x00\x00\x00\xFF\xFF\xFF\xFF",
    1U,
  ) catch {
    e => abort(e.message())
  }
  assert_eq("\{fat.entry(0U)}", "Free")
  assert_eq("\{fat.entry(2U)}", "EndOfChain")
  let too_small = try {
    ignore(@fat.FatView::new(b"\x00", 1U))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(too_small, "FAT buffer has 1 bytes, needs 12")
}

///|
async test "integration: public values render through Show" {
  let vol = @volume.Volume::open_disk(mini())
  assert_eq(fat_text(vol, 2U), "EndOfChain")
  let e = vol.resolve("HELLO.TXT")
  assert_eq("\{e.modified}", "2026-11-25 12:00:00")
  assert_true("\{e}".contains("name: HELLO.TXT"))
  assert_true("\{e}".contains("no_fat_chain: true"))
  assert_true("\{vol.verify()}".contains("files: 3"))
  assert_true("\{vol.usage()}".contains("allocated_clusters: 9"))
  let mut lost = ""
  for ev in vol.timeline() {
    if ev.deleted {
      lost = "\{ev}"
    }
  }
  assert_true(lost.contains("SUB/LOST.TXT"))
  assert_true(lost.contains("deleted: true"))
  assert_true("\{vol.unallocated_strings(4)[0]}".contains("text: lost"))
  assert_eq(
    "\{@boot.decode_volume_flags(0)}",
    "VolumeFlagsInfo { active_fat: 1, volume_dirty: false, media_failure: false }",
  )
}
