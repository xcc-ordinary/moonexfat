// Snapshot manifests and image-to-image comparison.
//
// A snapshot is the list of live files with their size and SHA-256 digest;
// `diff` merges two snapshots and reports what was added, removed or
// changed between two acquisitions of the same volume. Both live on the
// volume layer, so they work for raw volumes and for disk images alike.

///|
#derive(Debug, Eq)
pub struct SnapshotFile {
  path : String
  size : Int64
  sha256 : String
}

///|
/// Manifest of every live file in the volume: path, size and SHA-256
/// digest of its content. Directories are not listed; the order follows
/// the directory-tree walk.
pub fn Volume::snapshot(self : Volume) -> Array[SnapshotFile] raise VolumeError {
  let out : Array[SnapshotFile] = []
  for pair in self.tree() {
    let (path, e) = pair
    if e.is_dir() {
      continue
    }
    let data = self.read_file(e)
    out.push({ path, size: e.data_length, sha256: @util.sha256_hex(data) })
  }
  out
}

///|
/// Pair every file with its case-folded path, so two volumes whose
/// up-case tables differ still compare case-insensitively.
fn keyed(
  files : Array[SnapshotFile],
  upcase : @upcase.UpcaseTable,
) -> Array[(String, SnapshotFile)] {
  files.map(fn(f) { (upcase.upcase_string(f.path), f) })
}

///|
/// Insertion sort by case-folded path: the manifest is small (one entry
/// per file) and a stable, allocation-light sort keeps `diff` output
/// deterministic.
fn sort_keyed(
  items : Array[(String, SnapshotFile)],
) -> Array[(String, SnapshotFile)] {
  let out = items.copy()
  let mut i = 1
  while i < out.length() {
    let cur = out[i]
    let mut j = i - 1
    while j >= 0 && out[j].0 > cur.0 {
      out[j + 1] = out[j]
      j = j - 1
    }
    out[j + 1] = cur
    i = i + 1
  }
  out
}

///|
#derive(Debug, Eq)
pub enum DiffKind {
  Added
  Removed
  Changed
}

///|
/// Lower-case label of a difference kind: "added", "removed", "changed".
pub fn DiffKind::label(self : DiffKind) -> String {
  match self {
    Added => "added"
    Removed => "removed"
    Changed => "changed"
  }
}

///|
/// One-character marker for compact listings: '+', '-' or '~'.
pub fn DiffKind::symbol(self : DiffKind) -> String {
  match self {
    Added => "+"
    Removed => "-"
    Changed => "~"
  }
}

///|
#derive(Debug, Eq)
pub struct DiffEntry {
  path : String
  kind : DiffKind
  old_size : Int64
  new_size : Int64
  old_sha256 : String
  new_sha256 : String
}

///|
#derive(Debug, Eq)
pub struct DiffReport {
  added : Int
  removed : Int
  changed : Int
  unchanged : Int
  entries : Array[DiffEntry]
}

///|
/// Compare the live file trees of two volumes: paths are matched
/// case-insensitively, and a file counts as changed when its size or its
/// SHA-256 digest differs. Deleted entries are ignored — a diff describes
/// what the two acquisitions still contain, not what they used to.
/// The entries are sorted by case-folded path.
pub fn Volume::diff(old : Volume, new : Volume) -> DiffReport raise VolumeError {
  let a = sort_keyed(keyed(old.snapshot(), old.upcase))
  let b = sort_keyed(keyed(new.snapshot(), new.upcase))
  let entries : Array[DiffEntry] = []
  let mut added = 0
  let mut removed = 0
  let mut changed = 0
  let mut unchanged = 0
  let mut i = 0
  let mut j = 0
  while i < a.length() || j < b.length() {
    if j >= b.length() {
      let (_, f) = a[i]
      entries.push({
        path: f.path,
        kind: Removed,
        old_size: f.size,
        new_size: 0L,
        old_sha256: f.sha256,
        new_sha256: "",
      })
      removed = removed + 1
      i = i + 1
    } else if i >= a.length() {
      let (_, f) = b[j]
      entries.push({
        path: f.path,
        kind: Added,
        old_size: 0L,
        new_size: f.size,
        old_sha256: "",
        new_sha256: f.sha256,
      })
      added = added + 1
      j = j + 1
    } else {
      let (ka, fa) = a[i]
      let (kb, fb) = b[j]
      if ka == kb {
        if fa.size == fb.size && fa.sha256 == fb.sha256 {
          unchanged = unchanged + 1
        } else {
          entries.push({
            path: fb.path,
            kind: Changed,
            old_size: fa.size,
            new_size: fb.size,
            old_sha256: fa.sha256,
            new_sha256: fb.sha256,
          })
          changed = changed + 1
        }
        i = i + 1
        j = j + 1
      } else if ka < kb {
        entries.push({
          path: fa.path,
          kind: Removed,
          old_size: fa.size,
          new_size: 0L,
          old_sha256: fa.sha256,
          new_sha256: "",
        })
        removed = removed + 1
        i = i + 1
      } else {
        entries.push({
          path: fb.path,
          kind: Added,
          old_size: 0L,
          new_size: fb.size,
          old_sha256: "",
          new_sha256: fb.sha256,
        })
        added = added + 1
        j = j + 1
      }
    }
  }
  {
    added: added,
    removed: removed,
    changed: changed,
    unchanged: unchanged,
    entries: entries,
  }
}
