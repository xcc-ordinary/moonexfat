///|
/// Human-readable rendering of the Backup Boot Region verdict.
pub impl Show for BackupStatus with fn to_string(self) {
  match self {
    Valid => "Valid"
    Absent => "Absent"
    Invalid(why) => "Invalid(\{why})"
  }
}

///|
/// Human-readable rendering of the decoded VolumeFlags field.
pub impl Show for VolumeFlagsInfo with fn to_string(self) {
  "VolumeFlagsInfo { active_fat: \{self.active_fat}, volume_dirty: \{self.volume_dirty}, media_failure: \{self.media_failure} }"
}
