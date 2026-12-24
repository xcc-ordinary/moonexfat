// Every boot-region constraint must render a readable message; the
// remaining parse paths (bad JumpBoot, a declared sector size larger than
// the buffer, an undersized checksum input) and both Backup Boot Region
// failure modes are exercised here.

///|
fn join(a : Bytes, b : Bytes) -> Bytes {
  Bytes::makei(a.length() + b.length(), fn(i) {
    if i < a.length() {
      a.at(i)
    } else {
      b.at(i - a.length())
    }
  })
}

///|
/// Recompute the boot checksum over sectors 0..10 and store 128 copies of
/// it in sector 11, so a modified region stays self-consistent.
fn with_checksum(region : Bytes) -> Bytes {
  let sum = boot_checksum(region, 512) catch {
    e => abort("checksum failed: " + e.message())
  }
  Bytes::makei(region.length(), fn(i) {
    if i >= 5632 {
      ((sum >> ((i - 5632) % 4 * 8)) & 0xFFU).to_byte()
    } else {
      region.at(i)
    }
  })
}

///|
fn main_of(img : Bytes) -> BootRegion {
  parse_boot_sector(img) catch {
    e => abort("parse failed: " + e.message())
  }
}

///|
test "every boot error renders a readable message" {
  assert_eq(Truncated("x").message(), "truncated image: x")
  assert_eq(BadJumpBoot.message(), "JumpBoot is not EB 76 90")
  assert_eq(BadFileSystemName.message(), "FileSystemName is not \"EXFAT   \"")
  assert_eq(
    NonZeroMustBeZero(11).message(),
    "MustBeZero region is non-zero at byte 11",
  )
  assert_eq(
    BadSectorShift(8).message(),
    "BytesPerSectorShift 8 out of range 9..12",
  )
  assert_eq(
    BadClusterShift(20).message(),
    "SectorsPerClusterShift 20 makes clusters exceed 32 MiB",
  )
  assert_eq(BadNumberOfFats(3).message(), "NumberOfFats 3 must be 1 or 2")
  assert_eq(
    BadPercentInUse(101).message(),
    "PercentInUse 101 must be 0..100 or 255 (unknown)",
  )
  assert_eq(BadRevision(0x0200).message(), "FileSystemRevision major 2 is not 1")
  assert_eq(
    BadFatOffset(23U).message(),
    "FatOffset 23 must be at least 24 (behind both boot regions)",
  )
  assert_eq(
    BadFatLength(1U).message(),
    "FatLength 1 sectors cannot hold ClusterCount + 2 entries",
  )
  assert_eq(
    BadClusterHeapOffset(1U).message(),
    "ClusterHeapOffset 1 overlaps the FAT region",
  )
  assert_eq(
    BadClusterCount(0U).message(),
    "ClusterCount 0 out of range 1..2^32-11",
  )
  assert_eq(
    BadRootCluster(1U).message(),
    "FirstClusterOfRootDirectory 1 out of range 2..ClusterCount+1",
  )
  assert_eq(
    BadClusterIndex(1U).message(),
    "cluster index 1 out of range 2..ClusterCount+1",
  )
  assert_eq(
    VolumeTooSmall(1L).message(),
    "VolumeLength 1 sectors cannot contain the cluster heap",
  )
  assert_eq(BadSignature(3).message(), "sector 3 lacks the 0xAA55 boot signature")
  assert_eq(
    ChecksumMismatch(0x829BD81DU, 0x829BD800U).message(),
    "boot checksum mismatch: expected 0x829bd81d, found 0x829bd800",
  )
}

///|
test "bad JumpBoot is rejected" {
  assert_eq(parse_result(set_byte(synthetic(), 0, b'\x00')), Err(BadJumpBoot))
}

///|
test "declared sector size beyond the buffer is rejected" {
  // A 512-byte buffer that declares 1024-byte sectors.
  let head = @util.slice(synthetic(), 0, 512)
  let img = set_byte(head, 108, b'\x0A')
  assert_eq(
    parse_result(img),
    Err(Truncated("declared sector size 1024 exceeds buffer")),
  )
}

///|
test "boot checksum rejects an undersized buffer" {
  let msg = try {
    ignore(boot_checksum(Bytes::make(1000, b'\x00'), 512))
    "no error"
  } catch {
    e => e.message()
  }
  assert_eq(msg, "truncated image: boot checksum needs 11 sectors (5632 bytes)")
}

///|
test "backup region is absent when the image is too short" {
  let main = main_of(synthetic())
  assert_eq("\{verify_backup_region(synthetic(), main)}", "Absent")
}

///|
test "backup region with diverging geometry is Invalid" {
  let main_region = synthetic()
  let main = main_of(main_region)
  // Identical replica: valid.
  assert_eq(
    "\{verify_backup_region(join(main_region, with_checksum(main_region)), main)}",
    "Valid",
  )
  // VolumeLength changed from 0x00020000 to 0x00030000 in the replica.
  let backup = with_checksum(set_byte(main_region, 74, b'\x03'))
  assert_eq(
    "\{verify_backup_region(join(main_region, backup), main)}",
    "Invalid(VolumeLength differs from main boot region)",
  )
}
