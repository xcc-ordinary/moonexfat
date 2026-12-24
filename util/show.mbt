///|
/// Human-readable rendering of a content-signature verdict.
pub impl Show for SigResult with fn to_string(self) {
  match self {
    Matched => "Matched"
    Mismatch(why) => "Mismatch(\{why})"
    Unknown => "Unknown"
  }
}
