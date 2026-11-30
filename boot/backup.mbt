// Backup Boot Region verification (spec section 3.2, sectors 12..23).

///|
/// Outcome of verifying the Backup Boot Region.
#derive(Eq, @debug.Debug)
pub enum BackupStatus {
  /// Sectors 12..23 replicate the main region and pass all checks.
  Valid
  /// No backup region present (signature absent or image too short).
  Absent
  /// A backup is present but fails verification; carries the reason.
  Invalid(String)
}

///|
/// Verify the Backup Boot Region (sectors 12..23).
///
/// The backup is a replica of the Main Boot Region with its own Boot
/// Checksum. It is verified independently (parse + extended signatures +
/// checksum) and its geometry is compared against the main region.
/// A missing backup is reported as `Absent`, not an error: the main
/// region remains authoritative.
pub fn verify_backup_region(data : Bytes, main : BootRegion) -> BackupStatus {
  let size = main.sector_size()
  let base = 12 * size
  guard data.length() >= 24 * size else {
    return Absent
  }
  // "EXFAT   " FileSystemName at offset 3 of the backup boot sector.
  let sig = b"EXFAT   "
  let mut sig_ok = true
  for i in 0..<8 {
    if data.at(base + 3 + i) != sig.at(i) {
      sig_ok = false
    }
  }
  guard sig_ok else {
    return Absent
  }
  let backup_bytes = @util.slice(data, base, 12 * size)
  let backup = try verify_boot_region(backup_bytes) catch {
    e => return Invalid(e.message())
  }
  // Geometry must replicate the main region (mutable VolumeFlags /
  // PercentInUse are allowed to differ).
  let checks : Array[(String, Bool)] = [
    ("VolumeLength", backup.volume_length == main.volume_length),
    ("FatOffset", backup.fat_offset == main.fat_offset),
    ("FatLength", backup.fat_length == main.fat_length),
    ("ClusterHeapOffset", backup.cluster_heap_offset == main.cluster_heap_offset),
    ("ClusterCount", backup.cluster_count == main.cluster_count),
    ("FirstClusterOfRootDirectory", backup.root_dir_cluster == main.root_dir_cluster),
    ("VolumeSerialNumber", backup.volume_serial == main.volume_serial),
  ]
  for (name, ok) in checks {
    guard ok else {
      return Invalid("\{name} differs from main boot region")
    }
  }
  Valid
}