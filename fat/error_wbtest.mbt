// Every structured FAT error must render a readable message, and the two
// remaining defensive paths (a media-descriptor value inside a chain, and
// the buffer-bounds check inside `entry`) are exercised here.

///|
fn entry_text(f : FatView, i : UInt) -> String {
  let e = f.entry(i) catch {
    err => return err.message()
  }
  "\{e}"
}

///|
test "every FAT error renders a readable message" {
  assert_eq(FatTooSmall(4, 12L).message(), "FAT buffer has 4 bytes, needs 12")
  assert_eq(
    StartOutOfRange(9U).message(),
    "cluster 9 out of range 2..ClusterCount+1",
  )
  assert_eq(CycleAt(5U).message(), "cluster chain cycles back to cluster 5")
  assert_eq(
    BadClusterInChain(7U).message(),
    "chain hits bad-cluster marker at cluster 7",
  )
  assert_eq(
    InvalidEntry(3U, 0xFFFFFFF8U).message(),
    "invalid FAT entry at cluster 3: 0xfffffff8",
  )
}

///|
test "media descriptor inside a chain is rejected" {
  let f = fat_of([0xFFFFFFF8U, 0xFFFFFFFFU, 0xFFFFFFF8U, 0U, 0U, 0U], 4U)
  assert_eq(chain_result(f, 2U), Err(InvalidEntry(2U, 0xFFFFFFF8U)))
}

///|
test "entry rejects an undersized buffer (defensive bounds check)" {
  // FatView::new validates the table size, so the bounds check inside
  // `entry` is only reachable through a directly constructed view.
  let f : FatView = { data: Bytes::make(8, b'\x00'), cluster_count: 4U }
  assert_eq(entry_r(f, 2U), Err(FatTooSmall(8, 12L)))
}

///|
test "entry values render through Show" {
  let f = fat_of([0xFFFFFFF8U, 0xFFFFFFFFU, 3U, 0xFFFFFFF7U, 0U, 1U], 4U)
  assert_eq(entry_text(f, 0U), "MediaDescriptor")
  assert_eq(entry_text(f, 1U), "EndOfChain")
  assert_eq(entry_text(f, 2U), "Next(3)")
  assert_eq(entry_text(f, 3U), "Bad")
  assert_eq(entry_text(f, 4U), "Free")
  assert_eq(entry_text(f, 5U), "Reserved(0x1)")
  assert_eq(entry_text(f, 6U), "cluster 6 out of range 2..ClusterCount+1")
}
