///|
/// Human-readable rendering of a partition-table entry.
pub impl Show for Partition with fn to_string(self) {
  "Partition { start_lba: \{self.start_lba}, lba_count: \{self.lba_count}, kind: \{self.kind} }"
}
