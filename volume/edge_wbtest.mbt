// Edge-case coverage for the volume layer: zero-length and malformed
// DataLength values, out-of-range clusters, reused clusters behind deleted
// entries, metadata-length mismatches, container detection failures and
// the string-extraction run cap.

///|
fn vol_set_u32(img : Bytes, off : Int, v : UInt) -> Bytes {
  Bytes::makei(img.length(), fn(i) {
    if i >= off && i < off + 4 {
      ((v >> ((i - off) * 8)) & 0xFFU).to_byte()
    } else {
      img.at(i)
    }
  })
}

///|
fn vol_set_u64(img : Bytes, off : Int, v : Int64) -> Bytes {
  Bytes::makei(img.length(), fn(i) {
    if i >= off && i < off + 8 {
      ((v >> ((i - off) * 8)) & 0xFFL).to_int().to_byte()
    } else {
      img.at(i)
    }
  })
}

///|
/// Recompute the SetChecksum of the entry set starting at `start`, so a
/// patched live entry set still passes verification.
fn fix_set(img : Bytes, start : Int, total : Int) -> Bytes {
  let mut sum = 0
  for k in 0..<total {
    if k == 2 || k == 3 {
      continue
    }
    sum = (((sum & 1) << 15) + (sum >> 1) + img.at(start + k).to_int()) & 0xFFFF
  }
  Bytes::makei(img.length(), fn(i) {
    if i == start + 2 {
      (sum & 0xFF).to_byte()
    } else if i == start + 3 {
      ((sum >> 8) & 0xFF).to_byte()
    } else {
      img.at(i)
    }
  })
}

///|
fn open_img(img : Bytes) -> Volume {
  Volume::open(img) catch {
    e => abort("open failed: " + e.message())
  }
}

///|
fn chain_msg(vol : Volume, c : UInt) -> String {
  let chain = vol.cluster_chain(c) catch {
    e => return e.message()
  }
  ignore(chain)
  "ok"
}

///|
fn read_msg(vol : Volume, path : String) -> String {
  let e = vol.resolve(path) catch {
    err => return "resolve: " + err.message()
  }
  let data = vol.read_file(e) catch {
    err => return err.message()
  }
  ignore(data)
  "ok"
}

///|
fn runs_msg(vol : Volume, path : String) -> String {
  let e = vol.resolve(path) catch {
    err => return "resolve: " + err.message()
  }
  let runs = vol.cluster_runs(e) catch {
    err => return err.message()
  }
  ignore(runs)
  "ok"
}

// Offsets inside the in-memory mini volume: root directory at 14336,
// HELLO.TXT set at 14432 (stream entry at 14464), DATA.BIN set at 14528
// (stream entry at 14560), SUB set at 14624 (stream entry at 14656),
// deleted GONE.TXT set at 14720 (stream entry at 14752).

///|
test "zero-length files read as empty and map to no clusters" {
  let img = fix_set(vol_set_u64(mini(), 14488, 0L), 14432, 96)
  let vol = open_img(img)
  let e = vol.resolve("HELLO.TXT") catch {
    err => abort(err.message())
  }
  assert_eq(e.data_length, 0L)
  let data = vol.read_file(e) catch {
    err => abort(err.message())
  }
  assert_eq(data.length(), 0)
  let runs = vol.cluster_runs(e) catch {
    err => abort(err.message())
  }
  assert_eq(runs.length(), 0)
  // The still-allocated cluster is now unreachable: reported as an orphan.
  let r = vol.verify()
  assert_eq(r.files, 3)
  assert_eq(r.orphan_clusters, 1)
  assert_eq(r.problems.length(), 0)
}

///|
test "negative DataLength is rejected" {
  let img = fix_set(vol_set_u64(mini(), 14488, -1L), 14432, 96)
  let vol = open_img(img)
  assert_eq(
    read_msg(vol, "HELLO.TXT"),
    "metadata DataLength -1 exceeds its cluster chain",
  )
}

///|
test "a NoFatChain file with an out-of-range first cluster is rejected" {
  let img = fix_set(vol_set_u32(mini(), 14484, 0U), 14432, 96)
  let vol = open_img(img)
  assert_eq(
    read_msg(vol, "HELLO.TXT"),
    "metadata DataLength 27 exceeds its cluster chain",
  )
  // verify() reports the out-of-range cluster as a problem.
  let r = vol.verify()
  assert_eq(r.problems.length(), 1)
  assert_eq(r.problems[0], "HELLO.TXT: cluster 0 out of range")
}

///|
test "a DataLength larger than the cluster chain is rejected" {
  // DATA.BIN owns 3 clusters (1536 bytes); claim 5000.
  let img = fix_set(vol_set_u64(mini(), 14584, 5000L), 14528, 96)
  let vol = open_img(img)
  assert_eq(
    read_msg(vol, "DATA.BIN"),
    "metadata DataLength 5000 exceeds its cluster chain",
  )
  assert_eq(
    runs_msg(vol, "DATA.BIN"),
    "metadata DataLength 5000 exceeds its cluster chain",
  )
}

///|
test "a deleted entry whose clusters were reused is not intact" {
  // Point the deleted GONE.TXT at cluster 5, which HELLO.TXT still owns.
  let vol = open_img(vol_set_u32(mini(), 14772, 5U))
  let gone = vol.resolve_deleted("GONE.TXT") catch {
    err => abort(err.message())
  }
  assert_eq(vol.deleted_intact(gone), false)
  // Recovery is best effort: it returns the current owner's bytes.
  let data = vol.recover(gone) catch {
    err => abort(err.message())
  }
  // Cluster 5 now holds HELLO.TXT, whose content starts with "Hello".
  assert_eq(data.length(), 5)
  assert_eq(data.at(0), b'H')
  assert_eq(data.at(1), b'e')
  assert_eq(data.at(4), b'o')
}

///|
test "a deleted entry pointing outside the volume is not intact" {
  let vol = open_img(vol_set_u32(mini(), 14772, 500U))
  let gone = vol.resolve_deleted("GONE.TXT") catch {
    err => abort(err.message())
  }
  assert_eq(vol.deleted_intact(gone), false)
  // The healthy fixture keeps the same entry intact.
  let healthy = opened()
  let intact = healthy.resolve_deleted("GONE.TXT") catch {
    err => abort(err.message())
  }
  assert_eq(healthy.deleted_intact(intact), true)
}

///|
test "metadata entry lengths are validated at open" {
  // The bitmap entry claims more bytes than its single-cluster chain holds.
  assert_eq(
    open_result(vol_set_u64(mini(), 14360, 100000L)),
    Err(DataLengthInvalid(100000L)),
  )
  // A bitmap shorter than ClusterCount requires is rejected by Bitmap::new.
  assert_eq(
    open_result(vol_set_u64(mini(), 14360, 1L)),
    Err(BitmapFailed("bitmap has 1 bytes, needs 61")),
  )
}

///|
test "open_disk rejects an image without any exFAT volume" {
  let msg = try {
    ignore(Volume::open_disk(Bytes::make(4096, b'\x00')))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(
    msg,
    "boot region: no exFAT volume found (checked offset 0, MBR and GPT partitions)",
  )
}

///|
test "cluster_chain rejects out-of-range starts" {
  let vol = opened()
  assert_eq(chain_msg(vol, 6U), "ok")
  assert_eq(
    chain_msg(vol, 0U),
    "FAT: cluster 0 out of range 2..ClusterCount+1",
  )
  assert_eq(
    chain_msg(vol, 486U),
    "FAT: cluster 486 out of range 2..ClusterCount+1",
  )
}

///|
test "unreadable directories surface as structured errors" {
  // SUB's directory content starts with a file primary whose
  // SecondaryCount is below the minimum.
  let img = set_byte(set_byte(mini(), 17920, b'\x85'), 17921, b'\x01')
  let vol = open_img(img)
  let sub = vol.resolve("SUB") catch {
    err => abort(err.message())
  }
  let msg = try {
    ignore(vol.list_dir_entry(sub))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(msg, "directory: file entry SecondaryCount 1 out of range 2..18")
  // verify() records the same failure as a problem instead of raising.
  let r = vol.verify()
  assert_eq(r.problems.length(), 1)
  assert_eq(
    r.problems[0],
    "directory 'SUB': file entry SecondaryCount 1 out of range 2..18",
  )
  // tree() raises; directory listing failures carry no path prefix.
  let tree_msg = try {
    ignore(vol.tree())
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(tree_msg, "directory: file entry SecondaryCount 1 out of range 2..18")
}

///|
test "a directory with an invalid cluster chain is reported" {
  // SUB's first cluster becomes 0: its FAT chain cannot be walked.
  let img = fix_set(vol_set_u32(mini(), 14676, 0U), 14624, 96)
  let vol = open_img(img)
  let r = vol.verify()
  // Reported twice: once while marking clusters, once while reading the
  // directory content (SUB is NoFatChain, so the read guard fires first).
  assert_eq(r.problems.length(), 2)
  assert_eq(r.problems[0], "SUB: cluster 0 out of range")
  assert_eq(
    r.problems[1],
    "SUB: metadata DataLength 512 exceeds its cluster chain",
  )
  let tree_msg = try {
    ignore(vol.tree())
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(
    tree_msg,
    "directory: SUB: metadata DataLength 512 exceeds its cluster chain",
  )
}

///|
test "resolve_deleted rejects empty paths and file intermediates" {
  let vol = opened()
  let empty = try {
    ignore(vol.resolve_deleted(""))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(empty, "path not found: ")
  let through_file = try {
    ignore(vol.resolve_deleted("HELLO.TXT/X"))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(through_file, "not a directory: HELLO.TXT")
}

///|
test "unallocated string runs are capped at 256 characters" {
  // Fill free cluster 20 (offset 23552) with 300 printable bytes.
  let base = mini()
  let img = Bytes::makei(base.length(), fn(i) {
    if i >= 23552 && i < 23852 {
      b'A'
    } else {
      base.at(i)
    }
  })
  let vol = open_img(img)
  let hits = vol.unallocated_strings(4)
  let mut long_runs = 0
  let mut first_len = 0
  let mut second_len = 0
  for h in hits {
    if h.cluster == 20U {
      long_runs = long_runs + 1
      if h.offset == 0 {
        first_len = h.text.length()
      } else {
        second_len = h.text.length()
      }
    }
  }
  assert_eq(long_runs, 2)
  assert_eq(first_len, 256)
  assert_eq(second_len, 44)
  // The UTF-16LE pass applies the same cap.
  let wide = vol.unallocated_strings_utf16(4)
  assert_eq(wide.length(), 1)
}
