// moonexfat CLI: inspect exFAT disk images.
// Run via:
//   moon run cmd/moonexfat --target wasm -- inspect testdata/mini.exfat
//   moon run cmd/moonexfat --target wasm -- chain testdata/mini.exfat 2

///|
fn main {
  let args = @env.args()
  if args.length() < 2 {
    print_usage()
    return
  }
  match args[1] {
    "inspect" =>
      if args.length() >= 3 {
        inspect(args[2])
      } else {
        println("inspect: need an image file path")
      }
    "chain" =>
      if args.length() >= 4 {
        chain_cli(args[2], args[3])
      } else {
        println("chain: need an image file path and a cluster number")
      }
    "ls" =>
      if args.length() >= 3 {
        ls_cli(args[2], if args.length() >= 4 { args[3] } else { "/" })
      } else {
        println("ls: need an image file path")
      }
    "cat" =>
      if args.length() >= 4 {
        cat_cli(args[2], args[3])
      } else {
        println("cat: need an image file path and a file path inside it")
      }
    "extract" =>
      if args.length() >= 5 && args[3] == "--all" {
        extract_all_cli(args[2], args[4], false)
      } else if args.length() >= 5 {
        extract_cli(args[2], args[3], args[4])
      } else {
        println("extract: need IMAGE PATH_IN_IMAGE OUTPUT_FILE (or IMAGE --all OUTDIR)")
      }
    "deleted" =>
      if args.length() >= 3 {
        deleted_cli(args[2], if args.length() >= 4 { args[3] } else { "/" })
      } else {
        println("deleted: need an image file path")
      }
    "recover" =>
      if args.length() >= 5 && args[3] == "--all" {
        extract_all_cli(args[2], args[4], true)
      } else if args.length() >= 5 {
        recover_cli(args[2], args[3], args[4])
      } else {
        println("recover: need IMAGE DELETED_PATH OUTPUT_FILE (or IMAGE --all OUTDIR)")
      }
    "stat" =>
      if args.length() >= 4 {
        stat_cli(args[2], args[3])
      } else {
        println("stat: need an image file path and a file path inside it")
      }
    "verify" =>
      if args.length() >= 3 {
        verify_cli(args[2])
      } else {
        println("verify: need an image file path")
      }
    "tree" =>
      if args.length() >= 3 {
        tree_cli(args[2])
      } else {
        println("tree: need an image file path")
      }
    "map" =>
      if args.length() >= 3 {
        map_cli(args[2], if args.length() >= 4 { args[3] } else { "" })
      } else {
        println("map: need an image file path")
      }
    "find" =>
      if args.length() >= 4 {
        find_cli(args[2], args[3])
      } else {
        println("find: need an image file path and a name pattern")
      }
    "hash" =>
      if args.length() >= 3 {
        hash_cli(args[2], if args.length() >= 4 { args[3] } else { "" })
      } else {
        println("hash: need an image file path")
      }
    "partitions" =>
      if args.length() >= 3 {
        partitions_cli(args[2])
      } else {
        println("partitions: need an image file path")
      }
    "usage" =>
      if args.length() >= 3 {
        usage_cli(args[2])
      } else {
        println("usage: need an image file path")
      }
    "timeline" =>
      if args.length() >= 3 {
        timeline_cli(args[2])
      } else {
        println("timeline: need an image file path")
      }
    "sigcheck" =>
      if args.length() >= 3 {
        sigcheck_cli(args[2])
      } else {
        println("sigcheck: need an image file path")
      }
    "report" =>
      if args.length() >= 3 {
        report_cli(args[2], if args.length() >= 4 { args[3] } else { "" })
      } else {
        println("report: need an image file path")
      }
    "diff" =>
      if args.length() >= 4 {
        diff_cli(args[2], args[3])
      } else {
        println("diff: need two image file paths")
      }
    "strings" =>
      if args.length() >= 3 {
        strings_cli(
          args[2],
          if args.length() >= 4 {
            @string.parse_int(args[3]) catch { _ => 6 }
          } else {
            6
          },
          args.length() >= 5 && args[4] == "utf16",
        )
      } else {
        println("strings: need an image file path")
      }
    _ => print_usage()
  }
}

///|
fn print_usage() -> Unit {
  println("moonexfat - pure-MoonBit exFAT image parser")
  println("")
  println("usage:")
  println("  moonexfat inspect IMAGE")
  println("      Validate the boot region and volume metadata (FAT, root")
  println("      directory, allocation bitmap, up-case table); print geometry.")
  println("  moonexfat chain IMAGE CLUSTER")
  println("      Walk and print the FAT cluster chain starting at CLUSTER.")
  println("  moonexfat ls IMAGE [DIR]")
  println("      List a directory (default: root).")
  println("  moonexfat cat IMAGE PATH")
  println("      Print a file's content as UTF-8 text.")
  println("  moonexfat extract IMAGE PATH OUTPUT")
  println("      Extract a file from the image to OUTPUT.")
  println("  moonexfat deleted IMAGE [DIR|--all]")
  println("      List deleted entry sets; 'intact' = clusters still free.")
  println("  moonexfat recover IMAGE DELETED_PATH OUTPUT")
  println("      Best-effort recovery of a deleted file's former clusters.")
  println("  moonexfat stat IMAGE PATH")
  println("      Full metadata: attributes, timestamps, UTC offset, clusters.")
  println("  moonexfat verify IMAGE")
  println("      Whole-volume consistency: FAT vs bitmap, orphan clusters.")
  println("  moonexfat tree IMAGE")
  println("      Recursively list the whole directory tree.")
  println("  moonexfat map IMAGE [PATH]")
  println("      Cluster-run layout: per-file extents and fragmentation.")
  println("  moonexfat find IMAGE PATTERN")
  println("      Case-insensitive name search across the whole tree.")
  println("  moonexfat hash IMAGE [PATH]")
  println("      SHA-256 of one file (deleted files too) or every file.")
  println("  moonexfat partitions IMAGE")
  println("      List MBR/GPT partitions and flag exFAT volumes.")
  println("  moonexfat usage IMAGE")
  println("      Capacity statistics and per-directory file totals.")
  println("  moonexfat timeline IMAGE")
  println("      Live + deleted entries ordered by modification time.")
  println("  moonexfat sigcheck IMAGE")
  println("      Verify file content against extension magic bytes.")
  println("  moonexfat strings IMAGE [MIN_LEN] [utf16]")
  println("      Printable strings from unallocated clusters (default 6;")
  println("      'utf16' extracts UTF-16LE runs instead of ASCII).")
  println("  moonexfat report IMAGE [OUT.json]")
  println("      Machine-readable forensic report (geometry, verify,")
  println("      usage, per-file SHA-256 and signature).")
  println("  moonexfat diff OLD_IMAGE NEW_IMAGE")
  println("      Compare two acquisitions of a volume: files added, removed")
  println("      or changed (size and SHA-256), matched case-insensitively.")
}

///|
async fn read_image(path : String) -> Bytes? {
  let b = @fs.read_binary(path) catch {
    e => {
      println("error: cannot read \{path}: \{e}")
      return None
    }
  }
  Some(carve_exfat(b))
}

///|
/// Accept both raw volumes and full disk images (MBR/GPT): slice out the
/// exFAT partition when one is detected.
fn carve_exfat(image : Bytes) -> Bytes {
  match @disk.exfat_offset(image) {
    Some(off) =>
      if off == 0L {
        image
      } else {
        let o = off.to_int()
        @util.slice(image, o, image.length() - o)
      }
    None => image
  }
}

///|
async fn inspect(path : String) -> Unit {
  let image = match read_image(path) {
    Some(b) => b
    None => return
  }
  let boot = @boot.verify_boot_region(image) catch {
    e => {
      println("boot region INVALID: \{e.message()}")
      return
    }
  }
  println("exFAT boot region OK (main, sectors 0-11, checksum verified)")
  println("  sector size        : \{boot.sector_size()} bytes")
  println("  cluster size       : \{boot.cluster_size()} bytes")
  println("  volume length      : \{boot.volume_length} sectors")
  println("  partition offset   : \{boot.partition_offset} sectors")
  println("  FAT offset/length  : \{boot.fat_offset} / \{boot.fat_length} sectors")
  println("  number of FATs     : \{boot.number_of_fats}")
  println("  cluster heap offset: \{boot.cluster_heap_offset} sectors")
  println("  cluster count      : \{boot.cluster_count}")
  println("  root dir cluster   : \{boot.root_dir_cluster}")
  println("  volume serial      : 0x\{boot.volume_serial.to_string(radix=16)}")
  println("  fs revision        : \{boot.fs_revision >> 8}.\{boot.fs_revision & 0xFF}")
  println("  volume flags       : \{boot.volume_flags}")
  let fi = @boot.decode_volume_flags(boot.volume_flags)
  println(
    "    active FAT \{fi.active_fat}, dirty: \{fi.volume_dirty}, media failure: \{fi.media_failure}",
  )
  println("  percent in use     : \{boot.percent_in_use}")
  match @boot.verify_backup_region(image, boot) {
    @boot.Valid =>
      println("  backup boot region : OK (sectors 12-23, checksum verified)")
    @boot.Absent => println("  backup boot region : absent")
    @boot.Invalid(msg) => println("  backup boot region : INVALID - \{msg}")
  }
  let vol = @volume.Volume::open(image) catch {
    e => {
      println("")
      println("volume metadata unavailable: \{e.message()}")
      return
    }
  }
  println("")
  println("volume metadata OK:")
  match vol.label {
    Some(l) => println("  volume label       : \{l}")
    None => println("  volume label       : (none)")
  }
  let root_chain = vol.cluster_chain(boot.root_dir_cluster) catch {
    e => {
      println("  root dir chain     : ERROR \{e.message()}")
      return
    }
  }
  println("  root dir chain     : \{show_chain(root_chain)}")
  println(
    "  allocation bitmap  : \{vol.bitmap.allocated_count()} / \{boot.cluster_count} clusters allocated",
  )
  println(
    "  up-case table      : \{vol.upcase.length()} entries, checksum verified",
  )
}

///|
async fn chain_cli(path : String, cluster_arg : String) -> Unit {
  let start = @string.parse_int(cluster_arg) catch {
    _ => {
      println("chain: invalid cluster number \"\{cluster_arg}\"")
      return
    }
  }
  guard start >= 2 else {
    println("chain: cluster numbers start at 2")
    return
  }
  let image = match read_image(path) {
    Some(b) => b
    None => return
  }
  let vol = @volume.Volume::open(image) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  let chain = vol.cluster_chain(start.reinterpret_as_uint()) catch {
    e => {
      println("chain INVALID: \{e.message()}")
      return
    }
  }
  println("chain from cluster \{start}: \{show_chain(chain)}")
}

///|
fn show_chain(chain : Array[UInt]) -> String {
  let parts : Array[String] = []
  for c in chain {
    parts.push("\{c}")
  }
  parts.join(" -> ") + " -> EOC"
}

///|
async fn open_volume(path : String) -> @volume.Volume? {
  let image = match read_image(path) {
    Some(b) => b
    None => return None
  }
  let vol = @volume.Volume::open(image) catch {
    e => {
      println("error: \{e.message()}")
      return None
    }
  }
  Some(vol)
}

///|
/// Compare two acquisitions of a volume: one line per added ('+'),
/// removed ('-') or changed ('~') file, followed by a summary line.
async fn diff_cli(old_path : String, new_path : String) -> Unit {
  let old = match open_volume(old_path) {
    Some(v) => v
    None => return
  }
  let new = match open_volume(new_path) {
    Some(v) => v
    None => return
  }
  let report = @volume.Volume::diff(old, new) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  for d in report.entries {
    println("\{d.kind.symbol()} \{d.path}  size \{d.old_size} -> \{d.new_size}")
    if d.old_sha256 != "" {
      println("    old sha256 \{d.old_sha256}")
    }
    if d.new_sha256 != "" {
      println("    new sha256 \{d.new_sha256}")
    }
  }
  println(
    "\{report.added} added, \{report.removed} removed, \{report.changed} changed, \{report.unchanged} unchanged",
  )
}

///|
fn two(n : Int) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
async fn ls_cli(path : String, dir_path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let listing = if dir_path == "/" || dir_path == "" {
    vol.list_root() catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
  } else {
    let entry = vol.resolve(dir_path) catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
    vol.list_dir_entry(entry) catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
  }
  println("TYPE   SIZE       MODIFIED          NAME")
  for e in listing {
    let kind = if e.is_dir() { "<DIR>" } else { "     " }
    let m = e.modified
    let date = "\{m.year}-\{two(m.month)}-\{two(m.day)} \{two(m.hour)}:\{two(m.minute)}"
    println("\{kind}  \{e.data_length}  \{date}  \{e.name}")
  }
  println("\{listing.length()} entries")
}

///|
async fn cat_cli(path : String, file_path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let entry = vol.resolve(file_path) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  guard !entry.is_dir() else {
    println("error: \{file_path} is a directory")
    return
  }
  let data = vol.read_file(entry) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  let text = @utf8.decode(data) catch {
    _ => {
      println("error: \{file_path} is not valid UTF-8 (\{data.length()} bytes); use extract")
      return
    }
  }
  println(text)
}

///|
async fn extract_all_cli(path : String, outdir : String, deleted : Bool) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let events = vol.timeline() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  let verb = if deleted {
    "recovered"
  } else {
    "extracted"
  }
  let mut n = 0
  let mut total : Int64 = 0L
  for ev in events {
    if ev.is_dir || ev.deleted != deleted {
      continue
    }
    let data = if deleted {
      let e = vol.resolve_deleted(ev.path) catch { _ => continue }
      vol.recover(e) catch { _ => continue }
    } else {
      let e = vol.resolve(ev.path) catch { _ => continue }
      vol.read_file(e) catch { _ => continue }
    }
    // Recreate the parent directory chain under outdir.
    let mut parent = outdir
    let mut acc = ""
    for ch in ev.path.iter() {
      if ch == '/' {
        parent = outdir + "/" + acc
        acc = ""
      } else {
        acc = acc + ch.to_string()
      }
    }
    @fs.mkdir(parent, recursive=true, allow_existing=true)
    let out = outdir + "/" + ev.path
    @fs.write_binary(out, data) catch {
      e => {
        println("error: cannot write \{out}: \{e}")
        continue
      }
    }
    println("\{verb} \{ev.path} (\{data.length()} B)")
    n = n + 1
    total = total + data.length().to_int64()
  }
  println("\{n} file(s), \{total} bytes total")
}

///|
async fn extract_cli(path : String, file_path : String, out : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let entry = vol.resolve(file_path) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  guard !entry.is_dir() else {
    println("error: \{file_path} is a directory")
    return
  }
  let data = vol.read_file(entry) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  @fs.write_binary(out, data) catch {
    e => {
      println("error: cannot write \{out}: \{e}")
      return
    }
  }
  println("extracted \{data.length()} bytes to \{out}")
}

///|
async fn find_cli(path : String, pattern : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let hits = vol.find(pattern) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  for (p, e) in hits {
    let kind = if e.is_dir() {
      "<DIR>"
    } else {
      "\{e.data_length} B"
    }
    println("\{p}  (\{kind})")
  }
  println("\{hits.length()} match(es)")
}

///|
async fn hash_cli(path : String, inner : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  if inner == "" {
    // Hash every live file in the tree.
    let all = vol.tree() catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
    for (p, e) in all {
      if e.is_dir() {
        continue
      }
      let data = vol.read_file(e) catch {
        err => {
          println("ERROR  \{p}: \{err.message()}")
          continue
        }
      }
      println("\{@util.sha256_hex(data)}  \{p}")
    }
    return
  }
  // One file: live first, then deleted (recovered) as a fallback.
  let live = try Some(vol.resolve(inner)) catch { _ => None }
  match live {
    Some(e) => {
      let data = vol.read_file(e) catch {
        err => {
          println("error: \{err.message()}")
          return
        }
      }
      println("\{@util.sha256_hex(data)}  \{inner}")
    }
    None => {
      let e = vol.resolve_deleted(inner) catch {
        err => {
          println("error: \{err.message()}")
          return
        }
      }
      let data = vol.recover(e) catch {
        err => {
          println("error: \{err.message()}")
          return
        }
      }
      println("\{@util.sha256_hex(data)}  \{inner} (deleted, recovered)")
    }
  }
}

///|
async fn partitions_cli(path : String) -> Unit {
  // Read the raw container: read_image would already carve out the volume.
  let image = @fs.read_binary(path) catch {
    e => {
      println("error: cannot read \{path}: \{e}")
      return
    }
  }
  match @disk.exfat_offset(image) {
    Some(0L) => {
      println("raw exFAT volume (no partition table needed)")
      return
    }
    _ => ()
  }
  let parts = @disk.scan_partitions(image)
  if parts.length() == 0 {
    println("no MBR/GPT partition table found")
    return
  }
  println("PART  TYPE              START LBA    SECTORS      SIZE        exFAT")
  for i, (p, ex) in parts {
    let mib = p.lba_count / 2048L // 512-byte sectors per MiB
    let flag = if ex { "yes" } else { "no" }
    println(
      "\{i}     \{p.kind}  \{p.start_lba}  \{p.lba_count}  \{mib} MiB  \{flag}",
    )
  }
  println("\{parts.length()} partition(s)")
}

///|
fn mib_str(bytes : Int64) -> String {
  let whole = bytes / 1048576L
  let frac = (bytes % 1048576L) * 100L / 1048576L
  "\{whole}.\{two(frac.to_int())} MiB"
}

///|
async fn usage_cli(path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let u = vol.usage()
  println("cluster size : \{u.cluster_size} bytes")
  println(
    "clusters     : \{u.total_clusters} total, \{u.allocated_clusters} allocated, \{u.free_clusters} free",
  )
  println(
    "capacity     : \{mib_str(u.total_bytes)} total, \{mib_str(u.allocated_bytes)} allocated, \{mib_str(u.free_bytes)} free",
  )
  // Per top-level entry: sum file lengths recursively under each root
  // directory; root files are listed with their own length.
  let all = vol.tree() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  let sums : Map[String, Int64] = Map([])
  let mut file_total : Int64 = 0L
  for (p, e) in all {
    if e.is_dir() {
      continue
    }
    file_total = file_total + e.data_length
    let mut top = ""
    for ch in p.iter() {
      if ch == '/' {
        break
      }
      top = top + ch.to_string()
    }
    sums[top] = sums.get(top).unwrap_or(0L) + e.data_length
  }
  println("")
  println("TOP-LEVEL        FILE BYTES")
  let roots = vol.list_root() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  for e in roots {
    let n = sums.get(e.name).unwrap_or(0L)
    let tag = if e.is_dir() { "<DIR>" } else { "     " }
    println("\{tag} \{e.name}  \{n}")
  }
  println("total file bytes: \{file_total}")
}

///|
async fn timeline_cli(path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let events = vol.timeline() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  println("MODIFIED                  SIZE        DEL  PATH")
  for ev in events {
    let del = if ev.deleted {
      "DEL"
    } else {
      "   "
    }
    let size = if ev.is_dir {
      "<DIR>"
    } else {
      "\{ev.size}"
    }
    println("\{fmt_ts(ev.modified, ev.modified_10ms)}  \{size}  \{del}  \{ev.path}")
  }
  println("\{events.length()} event(s)")
}

///|
async fn sigcheck_cli(path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let events = vol.timeline() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  let mut matched = 0
  let mut mismatched = 0
  let mut unknown = 0
  let mut unreadable = 0
  for ev in events {
    if ev.is_dir {
      continue
    }
    let data : Bytes? = if ev.deleted {
      try {
        let e = vol.resolve_deleted(ev.path)
        Some(vol.recover(e))
      } catch {
        _ => None
      }
    } else {
      try {
        let e = vol.resolve(ev.path)
        Some(vol.read_file(e))
      } catch {
        _ => None
      }
    }
    let bytes = match data {
      Some(b) => b
      None => {
        unreadable = unreadable + 1
        println("UNREADABLE  \{ev.path}")
        continue
      }
    }
    let tag = if ev.deleted {
      " (deleted)"
    } else {
      ""
    }
    match @util.check_signature(ev.path, bytes) {
      @util.Matched => {
        matched = matched + 1
        println("OK        \{ev.path}\{tag}")
      }
      @util.Mismatch(desc) => {
        mismatched = mismatched + 1
        println("MISMATCH  \{ev.path}\{tag}: \{desc}")
      }
      @util.Unknown => {
        unknown = unknown + 1
        println("UNKNOWN   \{ev.path}\{tag}")
      }
    }
  }
  println(
    "\{matched} matched, \{mismatched} mismatched, \{unknown} unknown, \{unreadable} unreadable",
  )
}

///|
async fn strings_cli(path : String, min_len : Int, utf16 : Bool) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let hits = if utf16 {
    vol.unallocated_strings_utf16(min_len)
  } else {
    vol.unallocated_strings(min_len)
  }
  for h in hits {
    let shown = if h.text.length() > 80 {
      let mut t = ""
      let mut i = 0
      for ch in h.text.iter() {
        if i >= 77 {
          break
        }
        t = t + ch.to_string()
        i = i + 1
      }
      t + "..."
    } else {
      h.text
    }
    println("cluster \{h.cluster} +\{h.offset}: \{shown}")
  }
  println("\{hits.length()} string(s) from unallocated space")
}

///|
fn jnum(n : Int64) -> @json.Json {
  @json.Json::number(n.to_double())
}

///|
async fn report_cli(path : String, out : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let boot = vol.boot
  let fi = @boot.decode_volume_flags(boot.volume_flags)
  let r = vol.verify()
  let u = vol.usage()
  let geom : Map[String, @json.Json] = Map([])
  geom["sector_size"] = jnum(boot.sector_size().to_int64())
  geom["cluster_size"] = jnum(boot.cluster_size().to_int64())
  geom["volume_length_sectors"] = jnum(boot.volume_length)
  geom["cluster_count"] = jnum(boot.cluster_count.to_int64())
  geom["fat_offset"] = jnum(boot.fat_offset.to_int64())
  geom["root_dir_cluster"] = jnum(boot.root_dir_cluster.to_int64())
  geom["volume_serial"] = @json.Json::string(
    "0x" + boot.volume_serial.to_string(radix=16),
  )
  geom["label"] = @json.Json::string(vol.label.unwrap_or(""))
  let flags : Map[String, @json.Json] = Map([])
  flags["active_fat"] = jnum(fi.active_fat.to_int64())
  flags["volume_dirty"] = @json.Json::boolean(fi.volume_dirty)
  flags["media_failure"] = @json.Json::boolean(fi.media_failure)
  let ver : Map[String, @json.Json] = Map([])
  ver["files"] = jnum(r.files.to_int64())
  ver["dirs"] = jnum(r.dirs.to_int64())
  ver["fat_bitmap_mismatches"] = jnum(r.fat_bitmap_mismatches.to_int64())
  ver["orphan_clusters"] = jnum(r.orphan_clusters.to_int64())
  ver["percent_in_use_ok"] = @json.Json::boolean(r.percent_in_use_ok)
  ver["consistent"] = @json.Json::boolean(
    r.problems.length() == 0 &&
    r.fat_bitmap_mismatches == 0 &&
    r.orphan_clusters == 0,
  )
  let probs : Array[@json.Json] = []
  for p in r.problems {
    probs.push(@json.Json::string(p))
  }
  ver["problems"] = @json.Json::array(probs)
  let usg : Map[String, @json.Json] = Map([])
  usg["total_clusters"] = jnum(u.total_clusters)
  usg["allocated_clusters"] = jnum(u.allocated_clusters)
  usg["free_clusters"] = jnum(u.free_clusters)
  usg["total_bytes"] = jnum(u.total_bytes)
  usg["allocated_bytes"] = jnum(u.allocated_bytes)
  usg["free_bytes"] = jnum(u.free_bytes)
  let events = vol.timeline() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  let files : Array[@json.Json] = []
  for ev in events {
    if ev.is_dir {
      continue
    }
    let data = if ev.deleted {
      let e = vol.resolve_deleted(ev.path) catch { _ => continue }
      vol.recover(e) catch { _ => continue }
    } else {
      let e = vol.resolve(ev.path) catch { _ => continue }
      vol.read_file(e) catch { _ => continue }
    }
    let sig = match @util.check_signature(ev.path, data) {
      @util.Matched => "matched"
      @util.Mismatch(_) => "mismatch"
      @util.Unknown => "unknown"
    }
    let fm : Map[String, @json.Json] = Map([])
    fm["path"] = @json.Json::string(ev.path)
    fm["size"] = jnum(ev.size)
    fm["deleted"] = @json.Json::boolean(ev.deleted)
    fm["sha256"] = @json.Json::string(@util.sha256_hex(data))
    fm["signature"] = @json.Json::string(sig)
    files.push(@json.Json::object(fm))
  }
  let root : Map[String, @json.Json] = Map([])
  root["geometry"] = @json.Json::object(geom)
  root["flags"] = @json.Json::object(flags)
  root["verify"] = @json.Json::object(ver)
  root["usage"] = @json.Json::object(usg)
  root["files"] = @json.Json::array(files)
  let text = @json.Json::object(root).stringify(indent=2)
  if out == "" {
    println(text)
  } else {
    @fs.write_binary(out, @utf8.encode(text)) catch {
      e => {
        println("error: cannot write \{out}: \{e}")
        return
      }
    }
    println("report written to \{out} (\{files.length()} files)")
  }
}

///|
fn show_runs(runs : Array[(UInt, Int)]) -> String {
  let parts : Array[String] = []
  for (start, len) in runs {
    if len == 1 {
      parts.push("\{start}")
    } else {
      parts.push("\{start}..\{start.reinterpret_as_int() + len - 1}")
    }
  }
  parts.join(", ")
}

///|
async fn map_cli(path : String, file_path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  if file_path != "" {
    let entry = vol.resolve(file_path) catch {
      _ =>
        vol.resolve_deleted(file_path) catch {
          e2 => {
            println("error: \{e2.message()}")
            return
          }
        }
    }
    let runs = vol.cluster_runs(entry) catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
    println("\{entry.name}: \{runs.length()} run(s): \{show_runs(runs)}")
    return
  }
  let entries = vol.tree() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  let mut fragmented = 0
  for (p, e) in entries {
    if e.is_dir() {
      continue
    }
    let runs = vol.cluster_runs(e) catch {
      _ => {
        println("\{p}: ERROR")
        continue
      }
    }
    if runs.length() > 1 {
      fragmented = fragmented + 1
    }
    println("\{p}: \{runs.length()} run(s): \{show_runs(runs)}")
  }
  println("\{fragmented} fragmented file(s)")
}

///|
async fn tree_cli(path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let entries = vol.tree() catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  for (p, e) in entries {
    let mut depth = 0
    for c in p.iter() {
      if c == '/' {
        depth = depth + 1
      }
    }
    let mut indent = ""
    for _ in 0..<depth {
      indent = indent + "  "
    }
    let mut name = ""
    let mut last = 0
    let mut idx = 0
    for c in p.iter() {
      if c == '/' {
        last = idx + 1
      }
      idx = idx + 1
    }
    idx = 0
    for c in p.iter() {
      if idx >= last {
        name = name + "\{c}"
      }
      idx = idx + 1
    }
    let suffix = if e.is_dir() {
      "/"
    } else {
      "  (\{e.data_length} B)"
    }
    println("\{indent}\{name}\{suffix}")
  }
  println("\{entries.length()} entries")
}

///|
async fn verify_cli(path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let r = vol.verify()
  println("files checked      : \{r.files}")
  println("directories checked: \{r.dirs}")
  println("FAT/bitmap mismatches: \{r.fat_bitmap_mismatches}")
  println("orphan clusters    : \{r.orphan_clusters}")
  println(
    "PercentInUse vs bitmap: \{if r.percent_in_use_ok { "ok" } else { "stale (advisory, not an inconsistency)" }}",
  )
  if r.problems.length() > 0 {
    println("problems:")
    for p in r.problems {
      println("  - \{p}")
    }
  }
  if r.problems.length() == 0 && r.fat_bitmap_mismatches == 0 && r.orphan_clusters == 0 {
    println("volume consistent")
  } else {
    println("volume has inconsistencies")
  }
}

///|
fn fmt_ts(d : @entries.DateTime, ten_ms : Int) -> String {
  "\{d.year}-\{two(d.month)}-\{two(d.day)} \{two(d.hour)}:\{two(d.minute)}:\{two(d.second)}.\{two(ten_ms)}"
}

///|
fn fmt_offset(minutes : Int?) -> String {
  match minutes {
    None => "(not recorded)"
    Some(m) => {
      let sign = if m < 0 {
        "-"
      } else {
        "+"
      }
      let a = if m < 0 {
        -m
      } else {
        m
      }
      "UTC\{sign}\{two(a / 60)}:\{two(a % 60)}"
    }
  }
}

///|
async fn stat_cli(path : String, file_path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let entry = vol.resolve(file_path) catch {
    _ => {
      let e = vol.resolve_deleted(file_path) catch {
        e2 => {
          println("error: \{e2.message()}")
          return
        }
      }
      e
    }
  }
  let csize = vol.boot.cluster_size()
  let nclusters = if entry.data_length <= 0L {
    0
  } else {
    ((entry.data_length + csize.to_int64() - 1L) / csize.to_int64()).to_int()
  }
  println("name             : \{entry.name}")
  println("type             : \{if entry.is_dir() { "directory" } else { "file" }}\{if entry.deleted { " (DELETED)" } else { "" }}")
  println("attributes       : \{@entries.attribute_string(entry.attributes)}")
  println("data length      : \{entry.data_length} bytes")
  println("valid data length: \{entry.valid_data_length} bytes")
  println("first cluster    : \{entry.first_cluster}")
  println("cluster count    : \{nclusters} (\{csize} B clusters)")
  println("allocation       : \{if entry.no_fat_chain { "contiguous (NoFatChain)" } else { "FAT chain" }}")
  println("created          : \{fmt_ts(entry.created, entry.create_10ms)}")
  println("modified         : \{fmt_ts(entry.modified, entry.modified_10ms)}")
  println("accessed         : \{fmt_ts(entry.accessed, 0)}")
  println("utc offset       : \{fmt_offset(entry.utc_offset_minutes)}")
  if entry.deleted {
    println("recovery hint    : \{if vol.deleted_intact(entry) { "clusters still free — data likely intact" } else { "clusters reallocated — data may be overwritten" }}")
  }
}

///|
async fn deleted_cli(path : String, dir_path : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  if dir_path == "--all" {
    // Recursive: every deleted entry anywhere (live or deleted parents),
    // with full paths, via the timeline walk.
    let events = vol.timeline() catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
    println("STATUS   SIZE       PATH")
    let mut n = 0
    for ev in events {
      if !ev.deleted {
        continue
      }
      let status = if ev.is_dir {
        "<DIR> "
      } else {
        let e = vol.resolve_deleted(ev.path) catch { _ => continue }
        if vol.deleted_intact(e) {
          "intact"
        } else {
          "reused"
        }
      }
      println("\{status}  \{ev.size}  \{ev.path}")
      n = n + 1
    }
    println("\{n} deleted entries (recursive)")
    return
  }
  let listing = if dir_path == "/" || dir_path == "" {
    vol.list_deleted_root() catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
  } else {
    let entry = vol.resolve_deleted(dir_path) catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
    vol.list_deleted_dir(entry) catch {
      e => {
        println("error: \{e.message()}")
        return
      }
    }
  }
  println("STATUS   SIZE       NAME")
  for e in listing {
    let status = if e.is_dir() {
      "<DIR> "
    } else if vol.deleted_intact(e) {
      "intact"
    } else {
      "reused"
    }
    println("\{status}  \{e.data_length}  \{e.name}")
  }
  println("\{listing.length()} deleted entries")
}

///|
async fn recover_cli(path : String, file_path : String, out : String) -> Unit {
  let vol = match open_volume(path) {
    Some(v) => v
    None => return
  }
  let entry = vol.resolve_deleted(file_path) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  guard !entry.is_dir() else {
    println("error: \{file_path} is a directory")
    return
  }
  let intact = vol.deleted_intact(entry)
  let data = vol.recover(entry) catch {
    e => {
      println("error: \{e.message()}")
      return
    }
  }
  @fs.write_binary(out, data) catch {
    e => {
      println("error: cannot write \{out}: \{e}")
      return
    }
  }
  let hint = if intact {
    "clusters still free — data likely intact"
  } else {
    "WARNING: clusters reallocated — data may be overwritten"
  }
  println("recovered \{data.length()} bytes to \{out} (\{hint})")
}