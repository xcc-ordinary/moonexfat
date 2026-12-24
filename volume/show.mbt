///|
/// Human-readable rendering of a whole-volume consistency report.
pub impl Show for VerifyReport with fn to_string(self) {
  let mut probs = ""
  for p in self.problems {
    if probs != "" {
      probs = probs + ", "
    }
    probs = probs + p
  }
  "VerifyReport { files: \{self.files}, dirs: \{self.dirs}, " +
  "fat_bitmap_mismatches: \{self.fat_bitmap_mismatches}, " +
  "orphan_clusters: \{self.orphan_clusters}, " +
  "percent_in_use_ok: \{self.percent_in_use_ok}, problems: [\{probs}] }"
}

///|
/// Human-readable rendering of the capacity statistics.
pub impl Show for UsageReport with fn to_string(self) {
  "UsageReport { cluster_size: \{self.cluster_size}, " +
  "total_clusters: \{self.total_clusters}, " +
  "allocated_clusters: \{self.allocated_clusters}, " +
  "free_clusters: \{self.free_clusters}, total_bytes: \{self.total_bytes}, " +
  "allocated_bytes: \{self.allocated_bytes}, free_bytes: \{self.free_bytes} }"
}

///|
/// Human-readable rendering of one timeline event.
pub impl Show for TimelineEvent with fn to_string(self) {
  "TimelineEvent { path: \{self.path}, modified: \{self.modified}, " +
  "modified_10ms: \{self.modified_10ms}, size: \{self.size}, " +
  "is_dir: \{self.is_dir}, deleted: \{self.deleted} }"
}

///|
/// Human-readable rendering of one extracted string run.
pub impl Show for StringHit with fn to_string(self) {
  "StringHit { cluster: \{self.cluster}, offset: \{self.offset}, text: \{self.text} }"
}

///|
/// Human-readable rendering of one snapshot manifest row.
pub impl Show for SnapshotFile with fn to_string(self) {
  "SnapshotFile { path: \{self.path}, size: \{self.size}, sha256: \{self.sha256} }"
}

///|
/// Human-readable rendering of a difference kind.
pub impl Show for DiffKind with fn to_string(self) {
  self.label()
}

///|
/// Human-readable rendering of one difference.
pub impl Show for DiffEntry with fn to_string(self) {
  "DiffEntry { path: \{self.path}, kind: \{self.kind}, " +
  "old_size: \{self.old_size}, new_size: \{self.new_size}, " +
  "old_sha256: \{self.old_sha256}, new_sha256: \{self.new_sha256} }"
}

///|
/// Human-readable rendering of a diff summary.
pub impl Show for DiffReport with fn to_string(self) {
  "DiffReport { added: \{self.added}, removed: \{self.removed}, " +
  "changed: \{self.changed}, unchanged: \{self.unchanged}, " +
  "entries: \{self.entries.length()} }"
}
