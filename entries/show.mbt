///|
/// Zero-pad a 1-digit field to 2 characters for ISO-like rendering.
fn pad2(n : Int) -> String {
  if n >= 0 && n <= 9 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// ISO-8601-like rendering of a decoded exFAT timestamp.
pub impl Show for DateTime with fn to_string(self) {
  "\{self.year}-\{pad2(self.month)}-\{pad2(self.day)} " +
  "\{pad2(self.hour)}:\{pad2(self.minute)}:\{pad2(self.second)}"
}

///|
/// Human-readable rendering of a parsed directory entry set.
pub impl Show for FileEntry with fn to_string(self) {
  let off = match self.utc_offset_minutes {
    Some(m) => "\{m}"
    None => "none"
  }
  "FileEntry { name: \{self.name}, attributes: \{self.attributes}, " +
  "first_cluster: \{self.first_cluster}, data_length: \{self.data_length}, " +
  "valid_data_length: \{self.valid_data_length}, " +
  "no_fat_chain: \{self.no_fat_chain}, modified: \{self.modified}, " +
  "deleted: \{self.deleted}, created: \{self.created}, " +
  "accessed: \{self.accessed}, create_10ms: \{self.create_10ms}, " +
  "modified_10ms: \{self.modified_10ms}, utc_offset_minutes: \{off} }"
}
