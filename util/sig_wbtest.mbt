// File-signature tests: real magic bytes, deliberate mismatches,
// case-insensitive extensions and the offset-4 MP4 box.

///|
test "file_extension lowercases and takes the last dot" {
  assert_eq(file_extension("PHOTO.JPG"), "jpg")
  assert_eq(file_extension("archive.tar.zip"), "zip")
  assert_eq(file_extension("noext"), "")
  assert_eq(file_extension(".hidden"), "hidden")
}

///|
test "check_signature matches real magic bytes" {
  assert_eq(check_signature("a.jpg", b"\xFF\xD8\xFF\xE0rest"), Matched)
  assert_eq(check_signature("a.PNG", b"\x89PNG\r\n\x1A\nrest"), Matched)
  assert_eq(check_signature("a.pdf", b"%PDF-1.4"), Matched)
  assert_eq(check_signature("a.docx", b"PK\x03\x04rest"), Matched)
  assert_eq(check_signature("a.ogg", b"OggSrest"), Matched)
  assert_eq(check_signature("a.wav", b"RIFFrest"), Matched)
  assert_eq(check_signature("a.xcf", b"gimp xcf v011"), Matched)
  assert_eq(check_signature("a.ppm", b"P6\n"), Matched)
  assert_eq(check_signature("a.mp3", b"ID3\x03\x00"), Matched)
  assert_eq(check_signature("a.mp3", b"\xFF\xFB\x90"), Matched)
  assert_eq(check_signature("a.mpeg", b"\x00\x00\x01\xBA"), Matched)
  // MP4: 'ftyp' lives at offset 4, after the box length.
  assert_eq(check_signature("a.mp4", b"\x00\x00\x00\x18ftypisom"), Matched)
}

///|
test "check_signature flags reused-cluster garbage" {
  match check_signature("photo.jpg", b"\x00\x00\x00\x00garbage") {
    Mismatch(_) => ()
    _ => abort("expected mismatch")
  }
  match check_signature("clip.mp4", b"RIFFnotanmp4") {
    Mismatch(_) => ()
    _ => abort("expected mismatch")
  }
  // Truncated header shorter than the signature.
  match check_signature("a.png", b"\x89P") {
    Mismatch(_) => ()
    _ => abort("expected mismatch")
  }
  assert_eq(check_signature("notes.txt", b"anything"), Unknown)
  assert_eq(check_signature("script.sh", b"#!/bin/sh"), Unknown)
}