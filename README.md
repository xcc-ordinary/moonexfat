# moonexfat

Pure-MoonBit **exFAT filesystem image parser** — no mount, no root, no FFI.
Built from the public [Microsoft exFAT specification][spec], cross-checked
against `exfatprogs` and the Linux kernel exfat driver.

exFAT is the standard format of SDXC cards and most USB flash drives.
The MoonBit ecosystem already has FAT12/16/32 ([moonfat][moonfat]),
NTFS + ext4 ([moonfs][moonfs]) and ISO 9660 ([mooniso][mooniso]) parsers —
**exFAT was the missing member of the family.** moonexfat fills that gap.

## Status (v0.9.0 — parser complete + forensics toolkit)

- ✅ **Main Boot Sector parsing** with spec-level validation: JumpBoot,
  `EXFAT   ` signature, MustBeZero region, sector/cluster shift ranges,
  FAT geometry consistency, cluster-count / root-cluster bounds,
  volume-length containment, revision check.
- ✅ **Boot Checksum** (spec §3.4): rotate-right accumulate over sectors
  0–10, excluding the mutable `VolumeFlags` / `PercentInUse` bytes;
  every 4-byte repetition in sector 11 is verified.
- ✅ **Full boot-region verification** (sectors 0–11) including the
  0xAA55 signature of all 8 Extended Boot Sectors, plus **Backup Boot
  Region verification** (sectors 12–23, spec §3.2) with geometry
  cross-check against the main region.
- ✅ **FAT cluster chains** (spec §5): entry classification, chain walking
  with cycle / bad-cluster / invalid-entry detection.
- ✅ **Allocation Bitmap** (spec §7.1): bit addressing, allocated count
  with padding-bit masking.
- ✅ **Up-case Table** (spec §7.2): TableChecksum verification, ASCII
  mapping rule, **compressed-table expansion** (`0xFFFF` identity runs,
  literal trailing mapping), case mapping for names.
- ✅ **Root-directory scanning**: locates the Allocation Bitmap (0x81),
  Up-case Table (0x82) and Volume Label (0x83) entries; skips file entry
  sets via SecondaryCount.
- ✅ **`Volume::open`**: boot → FAT → root chain → bitmap + up-case,
  end to end on an in-memory image.
- ✅ **File directory entry sets** (spec §6.3 / §7.4 / §7.5): File (0x85) +
  Stream Extension (0xC0) + File Name (0xC1) entries, SetChecksum and
  NameHash verification, deleted-set skipping, UTF-16 names incl.
  surrogate pairs, timestamp decoding.
- ✅ **Path resolution & file reading**: case-insensitive `/`-separated
  paths through subdirectories; contiguous reads for `NoFatChain` files
  and FAT-chain reads otherwise, truncated to DataLength.
- ✅ Structured, per-constraint errors with readable messages.
- ✅ `inspect` / `chain` / `ls` / `cat` / `extract` CLI.
- ✅ **Real-image cross-validation**: 18/18 files extracted from a real
  `mkfs.exfat` image (Debian forensics-samples) match upstream originals
  byte-for-byte — see [docs/cross-validation.md](docs/cross-validation.md).
- ✅ **Deleted-file recovery**: deleted entry sets + bitmap intactness
  check; **18/18 deleted files recovered** from the same real image,
  including a 6.3 MB JPEG across ~1500 clusters. Works for files deleted
  inside still-live directories too (mixed live/deleted path resolution).
- ✅ **Disk containers**: MBR/GPT partition auto-detection — CLI accepts
  full disk images directly.
- ✅ **Forensics CLI**: `stat` (attributes, timestamps, UTC offsets),
  `verify` (FAT/bitmap consistency, orphan clusters, PercentInUse
  advisory), `tree`, `find`, `map` (fragmentation / cluster runs),
  `hash` (pure-MoonBit SHA-256, live and deleted files), `partitions`
  (MBR/GPT enumeration), `usage` (capacity + per-directory totals),
  `timeline` (live + deleted chronology), `sigcheck` (magic-byte content
  verification, 14 formats), `strings` (unallocated-space extraction,
  ASCII **and UTF-16LE**), `report` (machine-readable JSON forensic
  report: geometry, flags, verify, usage, per-file SHA-256 + signature).
- ✅ **Batch operations**: `extract --all` / `recover --all` recreate the
  directory tree and dump every live / deleted file in one pass;
  `deleted --all` lists deleted files recursively across the whole volume.
- ✅ **Deleted-file cluster mapping**: `map` resolves deleted files to
  their contiguous cluster runs (FAT entries are zeroed on deletion).
- ✅ **Snapshot manifests & image diff**: `Volume::snapshot` lists every
  live file with its size and SHA-256 digest, and `Volume::diff` compares
  two acquisitions of a volume into added / removed / changed entries —
  matched case-insensitively through each volume's up-case table and
  sorted by path, so a chain-of-custody comparison is reproducible
  (`diff` CLI subcommand).
- ✅ **VolumeFlags decoding** (ActiveFat / VolumeDirty / MediaFailure).
- ✅ **Fuzzing**: 300 deterministic mutations (byte flips, targeted
  metadata corruption, truncations) exercised across **every** read and
  analytic API (verify / tree / timeline / find / strings / recovery),
  zero panics.
- ✅ **Benchmarks**: `moon bench` suite (open ≈ 23 µs, list ≈ 3 µs,
  chained 1200 B read ≈ 7 µs on wasm).
- ✅ 152 tests green on `wasm` (142 on `wasm-gc`), including a
  black-box `integration/` package that uses only the published API;
  checksum tests assert **independently computed vectors**
  (`0x829BD81D`, `0x46987370`, `0x88E38EE3`, set checksum `0x357E`,
  name hashes `0x3046` / `0x6A4A` / `0x6A68`, SHA-256 of every fixture
  file), not self-consistent ones.

## Install

As a library (requires MoonBit toolchain, moonc ≥ 0.10.16):

```sh
moon add xcc-ordinary/moonexfat
```

```moonbit
// moon.pkg
import {
  "xcc-ordinary/moonexfat/volume",
}
```

```moonbit
let vol = @volume.Volume::open_disk(image_bytes)   // raw volume or MBR/GPT disk
let entries = vol.list_root()
let entry = vol.resolve("photos/img_0001.jpg")     // case-insensitive
let data = vol.read_file(entry)
let report = vol.verify()                          // FAT/bitmap consistency
let manifest = vol.snapshot()                      // path, size, SHA-256 per file
let delta = @volume.Volume::diff(before, vol)      // added / removed / changed
```

A complete runnable sample lives in [`examples/basic`](examples/basic):

```sh
moon run examples/basic --target wasm              # uses testdata/mini.exfat
moon run examples/basic --target wasm -- your.exfat
```

## Quick start (CLI)

```sh
moon update
moon test --target wasm          # 152 tests
moon run cmd/moonexfat --target wasm -- inspect testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- chain testdata/mini.exfat 6
moon run cmd/moonexfat --target wasm -- ls testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- cat testdata/mini.exfat SUB/NESTED.TXT
moon run cmd/moonexfat --target wasm -- extract testdata/mini.exfat DATA.BIN out.bin
moon run cmd/moonexfat --target wasm -- tree testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- verify testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- stat testdata/mini.exfat HELLO.TXT
moon run cmd/moonexfat --target wasm -- map testdata/mini.exfat DATA.BIN
moon run cmd/moonexfat --target wasm -- find testdata/mini.exfat nested
moon run cmd/moonexfat --target wasm -- deleted testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- deleted testdata/mini.exfat SUB
moon run cmd/moonexfat --target wasm -- recover testdata/mini.exfat SUB/LOST.TXT out.txt
moon run cmd/moonexfat --target wasm -- hash testdata/mini.exfat HELLO.TXT
moon run cmd/moonexfat --target wasm -- partitions testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- usage testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- timeline testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- sigcheck testdata/mini.exfat
moon run cmd/moonexfat --target wasm -- strings testdata/mini.exfat 6
moon run cmd/moonexfat --target wasm -- strings testdata/mini.exfat 4 utf16
moon run cmd/moonexfat --target wasm -- deleted testdata/mini.exfat --all
moon run cmd/moonexfat --target wasm -- extract testdata/mini.exfat --all out_dir
moon run cmd/moonexfat --target wasm -- recover testdata/mini.exfat --all rec_dir
moon run cmd/moonexfat --target wasm -- report testdata/mini.exfat report.json
moon run cmd/moonexfat --target wasm -- diff before.exfat after.exfat
```

`diff` output (one line per added `+`, removed `-` or changed `~` file,
then a summary):

```
~ DATA.BIN  size 1200 -> 1200
    old sha256 27dd43e8c516b70a84c9d8f18aa77112f5acf4df685ecd7de556dbe989739ced
    new sha256 fa9d405fa4205ec2f2b3fba264c7b304bf902d075f9a11cfdcd4e13989946a27
- HELLO.TXT  size 27 -> 0
    old sha256 e1bc749fdff5b64bef700347c76f9f37a275029b756cf0d931eae036fc73733a
0 added, 1 removed, 1 changed, 1 unchanged
```

All commands accept raw volumes **and** full disk images (MBR/GPT).
On your own disk image, deleted-file recovery looks like:

```sh
moon run cmd/moonexfat --target wasm -- deleted disk.img
moon run cmd/moonexfat --target wasm -- recover disk.img pic2/photo.jpg out.jpg
```

`ls` output:

```
TYPE   SIZE       MODIFIED          NAME
       27  2026-11-25 12:00  HELLO.TXT
       1200  2026-11-25 12:00  DATA.BIN
<DIR>  512  2026-11-25 12:00  SUB
3 entries
```

Output:

```
exFAT boot region OK (main, sectors 0-11, checksum verified)
  sector size        : 512 bytes
  cluster size       : 512 bytes
  volume length      : 512 sectors
  ...

volume metadata OK:
  volume label       : TEST
  root dir chain     : 2 -> EOC
  allocation bitmap  : 3 / 484 clusters allocated
  up-case table      : 128 entries, checksum verified
```

Corrupt one byte of the checksum sector and the same command reports:

```
boot region INVALID: boot checksum mismatch: expected 0x829bd81d, found 0x829bd800
```

Fixtures (both generated by independent scripts, layouts mirrored in the
whitebox tests): `testdata/synthetic.exfat` (6 KiB boot region) and
`testdata/mini.exfat` (256 KiB full mini volume with FAT, bitmap, up-case
table, two files — one single-cluster `NoFatChain`, one 3-cluster FAT
chain — and a subdirectory containing a nested file).

## Roadmap (one-month scope)

| Week | Deliverable |
|------|-------------|
| W1 | Boot region: parse + validate + checksum, `inspect` CLI ✅ |
| W2 | Allocation bitmap, FAT cluster chains, up-case table + checksum, root-directory metadata location ✅ |
| W3 | Directory entry sets (file / stream-extension / file-name), path resolution, file reading; `ls` / `cat` / `extract` CLI ✅ |
| W4 | Cross-validation against a real `mkfs.exfat` image (18/18 files byte-for-byte vs upstream originals), malformed-image fuzzing, benchmarks, docs ✅ |

Read-only parsing only; no formatting, no writing, no block-device access.

## Verification

- `moon test --target wasm` / `--target wasm-gc` — 152 / 142 tests incl.
  fuzzing and black-box integration.
- `moon bench --target wasm` — micro-benchmarks.
- `bash scripts/cross-validate.sh` — downloads a public real exFAT image
  (Debian forensics-samples, MIT) and compares every extracted file with
  the upstream original by SHA-256; runs in CI on every push. It also
  diffs the sample against itself and against a copy with one byte flipped
  inside a live file, and asserts that the reported snapshot digest equals
  the SHA-256 of the upstream original.
- CI additionally installs the **published** package into a fresh
  `moon new` project and runs `scripts/consumer/main.mbt` against
  `testdata/mini.exfat`, so the released tarball — not just the working
  tree — is verified on every push.

## Originality & references

- Implemented from the public [exFAT specification][spec] (rev 1.00).
  **No code copied from any GPL implementation.**
- Behavior is cross-checked against [exfatprogs][exfatprogs] (GPL-2.0,
  used as a behavioral oracle only) and the Linux kernel exfat driver.
- License: MIT.

## How it differs from neighboring projects

- [moonfat][moonfat]: FAT12/16/32 volume codec (in-memory, read/write).
  exFAT is a different on-disk format (directory entry sets, allocation
  bitmap, up-case table) — not covered by moonfat.
- [moonfs][moonfs]: NTFS 3.1 + ext4 image parser. No exFAT support.
- moonexfat: read-only exFAT image parser, spec-driven validation with
  structured errors, targeting native / JS / WebAssembly.

[spec]: https://learn.microsoft.com/en-us/windows/win32/fileio/exfat-specification
[exfatprogs]: https://github.com/exfatprogs/exfatprogs
[moonfat]: https://mooncakes.io/docs/chenliyi-cly/moonfat
[moonfs]: https://mooncakes.io/docs/wwt1733/moonfs
[mooniso]: https://mooncakes.io/docs/LL728/mooniso