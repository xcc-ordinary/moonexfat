// Snapshot manifests and image-to-image diffs.

///|
fn snap(vol : Volume) -> Array[SnapshotFile] {
  vol.snapshot() catch {
    e => abort("snapshot failed: " + e.message())
  }
}

///|
fn diff_of(old : Volume, new : Volume) -> DiffReport {
  Volume::diff(old, new) catch {
    e => abort("diff failed: " + e.message())
  }
}

///|
fn find_snap(files : Array[SnapshotFile], path : String) -> SnapshotFile {
  for f in files {
    if f.path == path {
      return f
    }
  }
  abort("no snapshot row for " + path)
}

///|
test "a snapshot lists every live file with its size and digest" {
  let vol = opened()
  let files = snap(vol)
  // HELLO.TXT, DATA.BIN and SUB/NESTED.TXT; directories are not listed.
  assert_eq(files.length(), 3)
  let hello = find_snap(files, "HELLO.TXT")
  assert_eq(hello.size, 27L)
  let entry = vol.resolve("HELLO.TXT") catch {
    e => abort(e.message())
  }
  let data = vol.read_file(entry) catch {
    e => abort(e.message())
  }
  assert_eq(hello.sha256, @util.sha256_hex(data))
  assert_eq(find_snap(files, "DATA.BIN").size, 1200L)
  assert_eq(find_snap(files, "SUB/NESTED.TXT").size, 18L)
  // The rendering exposes the same fields.
  assert_true("\{hello}".contains("path: HELLO.TXT"))
  assert_true("\{hello}".contains("size: 27"))
}

///|
test "diffing a volume against itself reports no differences" {
  let vol = opened()
  let report = diff_of(vol, vol)
  assert_eq(report.added, 0)
  assert_eq(report.removed, 0)
  assert_eq(report.changed, 0)
  assert_eq(report.unchanged, 3)
  assert_eq(report.entries.length(), 0)
  assert_true("\{report}".contains("unchanged: 3"))
}

///|
test "a modified file content is reported as changed" {
  let base = mini()
  // First byte of HELLO.TXT's cluster 5 (heap 14336 + 3 * 512).
  let patched = open_img(set_byte(base, 15872, b'X'))
  let report = diff_of(opened(), patched)
  assert_eq(report.changed, 1)
  assert_eq(report.unchanged, 2)
  assert_eq(report.entries.length(), 1)
  let d = report.entries[0]
  assert_eq(d.path, "HELLO.TXT")
  assert_eq(d.kind, Changed)
  assert_eq(d.old_size, 27L)
  assert_eq(d.new_size, 27L)
  assert_eq(d.old_sha256, find_snap(snap(opened()), "HELLO.TXT").sha256)
  assert_eq(d.new_sha256, find_snap(snap(patched), "HELLO.TXT").sha256)
  assert_true(d.old_sha256 != d.new_sha256)
  assert_eq(d.kind.label(), "changed")
}

///|
test "a file that disappears is removed and re-adding it is added" {
  // Turn HELLO.TXT's file entry into a deleted set (0x85 -> 0x05).
  let gone = open_img(set_byte(mini(), 14432, b'\x05'))
  let forward = diff_of(opened(), gone)
  assert_eq(forward.removed, 1)
  assert_eq(forward.added, 0)
  assert_eq(forward.unchanged, 2)
  assert_eq(forward.entries[0].path, "HELLO.TXT")
  assert_eq(forward.entries[0].kind, Removed)
  assert_eq(forward.entries[0].old_size, 27L)
  assert_eq(forward.entries[0].new_size, 0L)
  assert_eq(forward.entries[0].new_sha256, "")
  // The reverse comparison sees the file appear.
  let backward = diff_of(gone, opened())
  assert_eq(backward.added, 1)
  assert_eq(backward.removed, 0)
  assert_eq(backward.unchanged, 2)
  assert_eq(backward.entries[0].kind, Added)
  assert_eq(backward.entries[0].old_size, 0L)
  assert_eq(backward.entries[0].new_size, 27L)
  assert_eq(backward.entries[0].kind.label(), "added")
}

///|
test "diff entries are sorted by case-folded path" {
  // DATA.BIN content changes (cluster 6), HELLO.TXT and SUB/NESTED.TXT
  // disappear.
  let img = set_byte(
    set_byte(set_byte(mini(), 16384, b'Z'), 14432, b'\x05'),
    17920,
    b'\x05',
  )
  let report = diff_of(opened(), open_img(img))
  assert_eq(report.changed, 1)
  assert_eq(report.removed, 2)
  assert_eq(report.added, 0)
  assert_eq(report.unchanged, 0)
  assert_eq(report.entries.length(), 3)
  assert_eq(report.entries[0].path, "DATA.BIN")
  assert_eq(report.entries[0].kind, Changed)
  assert_eq(report.entries[1].path, "HELLO.TXT")
  assert_eq(report.entries[1].kind, Removed)
  assert_eq(report.entries[2].path, "SUB/NESTED.TXT")
  assert_eq(report.entries[2].kind, Removed)
}

///|
test "diff propagates directory failures" {
  let broken = open_img(set_byte(set_byte(mini(), 17920, b'\x85'), 17921, b'\x01'))
  let msg = try {
    ignore(Volume::diff(opened(), broken))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(msg, "directory: file entry SecondaryCount 1 out of range 2..18")
}
