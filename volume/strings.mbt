// Unallocated-space string extraction: the classic forensic keyword
// search over clusters the bitmap reports as free. Deleted file data
// survives here until those clusters are reused.

///|
#derive(Debug, Eq)
pub struct StringHit {
  cluster : UInt
  /// Byte offset of the run within its cluster.
  offset : Int
  text : String
}

///|
/// Extract runs of printable ASCII (0x20..0x7E) of at least `min_len`
/// characters from every cluster marked free in the allocation bitmap.
/// Runs are capped at 256 characters to bound pathological cases.
pub fn Volume::unallocated_strings(
  self : Volume,
  min_len : Int,
) -> Array[StringHit] {
  let out : Array[StringHit] = []
  let csize = self.boot.cluster_size()
  let count = self.boot.cluster_count.reinterpret_as_int()
  let flush = fn(run : String, cluster : UInt, start : Int) {
    if run.length() >= min_len {
      out.push({ cluster, offset: start, text: run })
    }
  }
  for c in 2..<(count + 2) {
    let cu = c.reinterpret_as_uint()
    let alloc = self.bitmap.is_allocated(cu) catch { _ => true }
    if alloc {
      continue
    }
    let off = self.boot.cluster_offset(cu) catch { _ => continue }
    let base = off.to_int()
    if base < 0 || base + csize > self.image.length() {
      continue
    }
    let mut run = ""
    let mut run_start = 0
    for i in 0..<csize {
      let b = self.image.at(base + i).to_int()
      if b >= 0x20 && b <= 0x7E {
        if run == "" {
          run_start = i
        }
        run = run + b.unsafe_to_char().to_string()
        if run.length() >= 256 {
          flush(run, cu, run_start)
          run = ""
        }
      } else {
        flush(run, cu, run_start)
        run = ""
      }
    }
    flush(run, cu, run_start)
  }
  out
}
///|
/// Like `unallocated_strings`, but extracts UTF-16LE runs (the encoding
/// Windows writes): pairs whose high byte is 0x00 and low byte is
/// printable ASCII. `offset` is the byte offset within the cluster.
pub fn Volume::unallocated_strings_utf16(
  self : Volume,
  min_len : Int,
) -> Array[StringHit] {
  let out : Array[StringHit] = []
  let csize = self.boot.cluster_size()
  let count = self.boot.cluster_count.reinterpret_as_int()
  let flush = fn(run : String, cluster : UInt, start : Int) {
    if run.length() >= min_len {
      out.push({ cluster, offset: start, text: run })
    }
  }
  for c in 2..<(count + 2) {
    let cu = c.reinterpret_as_uint()
    let alloc = self.bitmap.is_allocated(cu) catch { _ => true }
    if alloc {
      continue
    }
    let off = self.boot.cluster_offset(cu) catch { _ => continue }
    let base = off.to_int()
    if base < 0 || base + csize > self.image.length() {
      continue
    }
    let mut run = ""
    let mut run_start = 0
    let mut i = 0
    while i + 1 < csize {
      let lo = self.image.at(base + i).to_int()
      let hi = self.image.at(base + i + 1).to_int()
      if hi == 0 && lo >= 0x20 && lo <= 0x7E {
        if run == "" {
          run_start = i
        }
        run = run + lo.unsafe_to_char().to_string()
        if run.length() >= 256 {
          flush(run, cu, run_start)
          run = ""
        }
      } else {
        flush(run, cu, run_start)
        run = ""
      }
      i = i + 2
    }
    flush(run, cu, run_start)
  }
  out
}
