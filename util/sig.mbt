// File-signature (magic byte) checking: does a file's content start with
// the bytes its extension claims? A recovered file whose clusters were
// reused typically fails this check even when its length looks plausible.

///|
#derive(Eq, @debug.Debug)
pub enum SigResult {
  /// Content starts with the expected signature.
  Matched
  /// Content does not match; carries the expected signature description.
  Mismatch(String)
  /// No signature known for this extension (e.g. plain text).
  Unknown
}

///|
/// Lowercase extension after the last '.', or "" when there is none.
pub fn file_extension(name : String) -> String {
  let mut ext = ""
  let mut seen_dot = false
  for ch in name.iter() {
    if ch == '.' {
      ext = ""
      seen_dot = true
    } else if seen_dot {
      let lower = if ch >= 'A' && ch <= 'Z' {
        (ch.to_int() + 32).unsafe_to_char()
      } else {
        ch
      }
      ext = ext + lower.to_string()
    }
  }
  ext
}

///|
fn starts_with(data : Bytes, prefix : Bytes, off : Int) -> Bool {
  if data.length() < off + prefix.length() {
    return false
  }
  for i in 0..<prefix.length() {
    if data.at(off + i) != prefix.at(i) {
      return false
    }
  }
  true
}

///|
/// Check the leading bytes of `data` against the signature implied by the
/// file name's extension. Signatures follow the public file-format specs
/// (JPEG SOI, PNG, GIF, BMP, PDF, RIFF, Ogg, ISO-BMFF, ZIP, PPM, XCF,
/// MPEG-PS); MP3 accepts ID3v2 or an MPEG frame sync.
pub fn check_signature(name : String, data : Bytes) -> SigResult {
  let ok = fn(prefix : Bytes, desc : String) -> SigResult {
    if starts_with(data, prefix, 0) {
      Matched
    } else {
      Mismatch(desc)
    }
  }
  match file_extension(name) {
    "jpg" | "jpeg" => ok(b"\xFF\xD8\xFF", "JPEG SOI FF D8 FF")
    "png" => ok(b"\x89PNG\r\n\x1A\n", "PNG 89 50 4E 47")
    "gif" => ok(b"GIF8", "GIF8")
    "bmp" => ok(b"BM", "BM")
    "pdf" => ok(b"%PDF", "%PDF")
    "ogg" => ok(b"OggS", "OggS")
    "wav" | "avi" => ok(b"RIFF", "RIFF")
    "docx" | "odt" | "xlsx" | "pptx" | "zip" => ok(b"PK\x03\x04", "ZIP PK 03 04")
    "xcf" => ok(b"gimp xcf ", "gimp xcf")
    "ppm" =>
      if starts_with(data, b"P6", 0) || starts_with(data, b"P3", 0) {
        Matched
      } else {
        Mismatch("expected P3/P6")
      }
    "mp4" =>
      if starts_with(data, b"ftyp", 4) {
        Matched
      } else {
        Mismatch("expected ftyp at offset 4")
      }
    "mpg" | "mpeg" =>
      if starts_with(data, b"\x00\x00\x01\xBA", 0) ||
        starts_with(data, b"\x00\x00\x01\xB3", 0) {
        Matched
      } else {
        Mismatch("expected MPEG program/sequence header")
      }
    "mp3" =>
      if starts_with(data, b"ID3", 0) ||
        (data.length() >= 2 &&
          data.at(0) == b'\xFF' &&
          (data.at(1).to_int() & 0xE0) == 0xE0) {
        Matched
      } else {
        Mismatch("expected ID3 or MPEG frame sync")
      }
    _ => Unknown
  }
}