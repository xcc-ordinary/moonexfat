// Consumer smoke test for the package published on mooncakes.io.
//
// CI copies this file into a fresh `moon new` project that depends on the
// released version (not on this repository), so it proves that the
// published tarball is installable and that the documented public API
// works from the outside.

///|
async fn main {
  let image = @fs.read_binary("mini.exfat") catch {
    e => {
      println("cannot read mini.exfat: \{e}")
      return
    }
  }
  let vol = @volume.Volume::open_disk(image) catch {
    e => {
      println("open_disk failed: \{e.message()}")
      return
    }
  }
  let entries = vol.list_root() catch {
    e => {
      println("list_root failed: \{e.message()}")
      return
    }
  }
  println("root entries: \{entries.length()}")
  let entry = vol.resolve("SUB/NESTED.TXT") catch {
    e => {
      println("resolve failed: \{e.message()}")
      return
    }
  }
  let data = vol.read_file(entry) catch {
    e => {
      println("read_file failed: \{e.message()}")
      return
    }
  }
  println("nested bytes: \{data.length()}")
  let report = vol.verify()
  println("verify files: \{report.files} dirs: \{report.dirs}")
  let manifest = vol.snapshot() catch {
    e => {
      println("snapshot failed: \{e.message()}")
      return
    }
  }
  println("manifest files: \{manifest.length()}")
  let delta = @volume.Volume::diff(vol, vol) catch {
    e => {
      println("diff failed: \{e.message()}")
      return
    }
  }
  println("diff unchanged: \{delta.unchanged}")
  let gone = vol.resolve_deleted("SUB/LOST.TXT") catch {
    e => {
      println("resolve_deleted failed: \{e.message()}")
      return
    }
  }
  let recovered = vol.recover(gone) catch {
    e => {
      println("recover failed: \{e.message()}")
      return
    }
  }
  println("recovered bytes: \{recovered.length()}")
}
