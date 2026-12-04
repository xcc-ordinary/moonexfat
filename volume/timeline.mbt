// Forensic timeline: live and deleted entries ordered by modification
// time, so an examiner can reconstruct the sequence of volume activity.

///|
#derive(Debug, Eq)
pub struct TimelineEvent {
  path : String
  modified : @entries.DateTime
  modified_10ms : Int
  size : Int64
  is_dir : Bool
  deleted : Bool
}

///|
/// Packed sortable timestamp key: YYYYMMDDHHMMSS * 100 + 10ms units.
fn ts_key(d : @entries.DateTime, ten_ms : Int) -> Int64 {
  let mut k = d.year.to_int64()
  k = k * 100L + d.month.to_int64()
  k = k * 100L + d.day.to_int64()
  k = k * 100L + d.hour.to_int64()
  k = k * 100L + d.minute.to_int64()
  k = k * 100L + d.second.to_int64()
  k * 100L + ten_ms.to_int64()
}

///|
/// All live entries (via the directory tree) plus all deleted entry sets
/// found in the root, inside live directories (the common single-file
/// accidental deletion) and inside deleted directories, sorted ascending
/// by modification timestamp (path as tie-breaker). Deleted directories
/// are walked best-effort: their clusters may have been reused, in which
/// case the listing is skipped rather than raised.
pub fn Volume::timeline(self : Volume) -> Array[TimelineEvent] raise VolumeError {
  let out : Array[TimelineEvent] = []
  let live = self.tree()
  for (p, e) in live {
    out.push({
      path: p,
      modified: e.modified,
      modified_10ms: e.modified_10ms,
      size: e.data_length,
      is_dir: e.is_dir(),
      deleted: false,
    })
  }
  let stack : Array[(@entries.FileEntry?, String, Int)] = [(None, "", 0)]
  // Also scan deleted sets inside every live directory.
  for (p, e) in live {
    if e.is_dir() {
      stack.push((Some(e), p, 0))
    }
  }
  while stack.length() > 0 {
    let (dir, prefix, depth) = match stack.pop() {
      Some(t) => t
      None => break
    }
    let listing = self.entries_of(dir, true) catch { _ => continue }
    for e in listing {
      let full = if prefix == "" {
        e.name
      } else {
        prefix + "/" + e.name
      }
      out.push({
        path: full,
        modified: e.modified,
        modified_10ms: e.modified_10ms,
        size: e.data_length,
        is_dir: e.is_dir(),
        deleted: true,
      })
      if e.is_dir() && depth < 64 {
        stack.push((Some(e), full, depth + 1))
      }
    }
  }
  out.sort_by(fn(a, b) {
    let ka = ts_key(a.modified, a.modified_10ms)
    let kb = ts_key(b.modified, b.modified_10ms)
    if ka < kb {
      -1
    } else if ka > kb {
      1
    } else {
      a.path.compare(b.path)
    }
  })
  out
}