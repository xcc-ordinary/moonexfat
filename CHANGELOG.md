# Changelog

## 0.9.0 (2026-12-24)

Acceptance hardening: black-box integration tests, error-path coverage,
a vendor-entry-set parsing fix and image diffing.

- **Added**: `integration/` — a black-box package that consumes only the
  published API (no internal imports) and drives the library end to end:
  geometry, listing, case-insensitive resolution, structured error
  messages, file content against independent SHA-256 vectors,
  verify / usage, accidental-deletion recovery, timeline / tree / find,
  ASCII + UTF-16LE strings, boot / backup / flags and disk containers.
- **Added**: `Show` renderings for the public result types (`FileEntry`,
  `BootRegion`, `Partition`, `VerifyReport`, `UsageReport`,
  `TimelineEvent`, `StringHit`, `SnapshotFile`, `DiffEntry`,
  `DiffReport`, and the error types), so `println("\{x}")` works for
  library consumers.
- **Added**: `Volume::snapshot` (path, size and SHA-256 of every live
  file) and `Volume::diff` — two acquisitions of a volume compared into
  added / removed / changed entries, matched case-insensitively through
  each volume's up-case table and sorted by path; new
  `diff OLD_IMAGE NEW_IMAGE` CLI subcommand.
- **Fixed**: `find_entry` could mistake a vendor-extension secondary
  entry (0xA0..0xBF entry sets) for a bitmap / up-case / volume-label
  metadata entry; such sets are now skipped as a whole.
- **Hardened**: 21 new error-path and boundary tests driven by the
  coverage report — every `FatError` / `BitmapError` / `UpcaseError` /
  `BootError` / `EntriesError` message, malformed GPT headers and
  truncated entry arrays, out-of-range clusters, negative and oversized
  `DataLength`, reused clusters behind deleted entries, metadata-length
  mismatches, container-detection failures, the 256-character string-run
  cap, and UTF-16 surrogate-pair names against an independently computed
  NameHash vector (`0x6A68` for `A😀B`).
- 152 tests green on wasm (142 on wasm-gc), 0 warnings; 20 CLI
  subcommands; CI smoke suite extended with diff checks.

## 0.8.0 (2026-12-04)

Self-audit hardening + forensic feature expansion (7 new commits).

- **Fixed**: `map` could not locate a deleted file's clusters — it walked
  the zeroed FAT chain. Deleted entries now map to their contiguous
  cluster runs (same assumption as `recover`), and the CLI falls back to
  deleted-path resolution.
- **Added**: `deleted --all` lists deleted files recursively across the
  whole volume with full paths and intact/reused status.
- **Added**: `strings` UTF-16LE extraction mode (`strings IMAGE LEN utf16`)
  for wide-character remnants in unallocated space.
- **Added**: `extract --all OUTDIR` / `recover --all OUTDIR` batch modes
  that recreate the directory tree and dump every live / deleted file.
- **Added**: `report IMAGE [OUT.json]` — machine-readable JSON forensic
  report (geometry, VolumeFlags, verify, usage, per-file SHA-256 + signature).
- **Hardened**: the 300-mutation fuzz suite now exercises every analytic
  API (verify / tree / timeline / find / strings / recovery), zero panics.
- 100 tests green on wasm and wasm-gc; CLI smoke suite extended to 27 checks.

## 0.7.1 (2026-12-04)

Acceptance-feedback fix: complete the accidental-deletion recovery flow.

- **Fixed**: a file individually deleted inside a directory that still
  exists could not be found or recovered — `resolve_deleted` searched
  only deleted listings at every path level. It now mixes live and
  deleted directories (intermediate levels prefer live, the leaf prefers
  deleted), so `deleted DIR`, `recover DIR/FILE`, `hash` and `sigcheck`
  all work for the common single-file accident case.
- **Fixed**: deleted-set scanning inside a live directory used contiguous
  reads; live directories now use their FAT chain (fragmentation-safe).
- `timeline` now also reports deleted entries inside live directories.
- Regression fixture: `SUB/LOST.TXT` (deleted inside live `SUB`, data in
  a free cluster) added to both the in-memory and on-disk mini volumes;
  covered by tests and CI smoke (`deleted SUB`, `recover SUB/LOST.TXT`).
- 98 tests (wasm + wasm-gc), 0 warnings. Real-sample results unchanged
  (18/18 recovery, 44 timeline events, volume consistent).

## 0.7.0 (2026-11-30)

Forensic chronology, content verification and unallocated-space search.

- `boot`: VolumeFlags decoding (ActiveFat / VolumeDirty / MediaFailure,
  spec §3.1.12); `inspect` shows the decoded state.
- `verify`: PercentInUse cross-checked against the bitmap (floor/ceil
  rounding, 0xFF accepted) — reported as **advisory**, since real-world
  images often carry a stale value (the Debian sample reports 0 at 18%).
- `timeline`: live **and deleted** entries merged and sorted by
  modification time (10 ms precision); 44 events on the real sample.
- `sigcheck`: file content verified against extension magic bytes for
  14 formats (JPEG/PNG/GIF/BMP/PDF/RIFF/Ogg/ISO-BMFF/ZIP/PPM/XCF/MPEG/MP3).
  Real sample: **35 matched, 0 mismatched** across live and deleted files.
- `strings`: printable-string extraction from unallocated clusters;
  recovers deleted script text (`echo "A test only..."`) and encoder
  metadata remnants on the real sample.
- 97 tests (wasm + wasm-gc), 0 warnings; 18 CLI subcommands.

## 0.6.0 (2026-11-30)

Spec-coverage completion and self-contained forensic hashing.

- `boot`: **Backup Boot Region verification** (spec §3.2, sectors 12–23):
  independent parse + checksum, geometry cross-check against the main
  region; `inspect` reports backup status (valid / absent / invalid).
- `util`: **pure-MoonBit SHA-256** (FIPS 180-4), tested against NIST
  vectors, padding-boundary lengths cross-checked with .NET, and a
  1,000,000-byte stress vector.
- `hash` CLI: SHA-256 of one file, every file, or a **deleted file**
  (recovered transparently). On the real forensics sample all 18 live
  hashes and the recovered 6.3 MB JPEG hash match independent computation.
- `disk`: `scan_partitions` enumerates all MBR/GPT partitions with exFAT
  confirmation; `partitions` CLI.
- `volume`: `usage` capacity report (clusters/bytes from the bitmap);
  `usage` CLI adds per-top-level-directory file totals, cross-checked
  against upstream file sizes.
- 90 tests (wasm + wasm-gc), 0 warnings; 15 CLI subcommands.

## 0.5.0 (2026-11-25)

Forensics-grade extensions on top of the complete parser.

- `disk`: MBR/GPT partition auto-detection — every CLI command now accepts
  full disk images, not just raw volumes (candidates confirmed by boot
  signature; works with 0x07, 0x0C and 0x83 partition types).
- **Deleted-file recovery**: deleted entry sets (0x05/0x40/0x41) parsed
  with NameHash verification; bitmap-based intactness check; `deleted`
  and `recover` CLI. Validated on the real sample: **18/18 deleted files
  recovered byte-for-byte** (incl. a 6.3 MB JPEG), hashes in
  `docs/cross-validation.md`.
- `stat`: full metadata — decoded attributes, create/modify/access
  timestamps with 10 ms increments and UTC-offset decoding (§7.4.9).
- `verify`: whole-volume consistency checker — FAT vs allocation bitmap
  cross-check (NoFatChain-aware), orphan-cluster detection, full
  directory-tree walk with per-set checksum verification.
- `tree`: recursive directory listing; `find`: case-insensitive name
  search via the volume's up-case table.
- `map`: cluster-run (extent) layout and fragmentation report.
- 82 tests (wasm + wasm-gc), 0 warnings; CI smoke covers all 12 commands.

## 0.4.0 (2026-11-25)

Week 4 — real-image cross-validation, fuzzing, benchmarks.

- **Cross-validation**: 18/18 files extracted from a real `mkfs.exfat`
  image (Debian `forensics-samples-exfat`) match upstream originals
  byte-for-byte (SHA-256), including multi-MB files across hundreds of
  FAT-chained clusters. Reproducible via `scripts/cross-validate.sh`,
  also run in CI; full report in `docs/cross-validation.md`.
- **Fix: up-case table compression (§7.2.5)** — expand `0xFFFF` + count
  identity runs; a bare trailing `0xFFFF` is the literal mapping of code
  point 0xFFFF. The real image's recommended compressed table (65536
  entries) now parses and verifies.
- **Fix: SetChecksum accumulator width (§7.4.1.2)** — 16-bit rotate-right
  accumulate, not 32-bit truncated. Corrected independent vector:
  HELLO.TXT SetChecksum `0x357E` (was `0xEF86` under the wrong width);
  mini fixture patched accordingly.
- **Fuzzing**: 300 deterministic mutations (byte flips, targeted metadata
  flips, truncations) — zero panics, structured errors only.
- **Benchmarks**: `moon bench` suite for open / list / read / checksum.
- 67 tests (wasm + wasm-gc), 0 warnings.

## 0.3.0 (2026-11-25)

Week 3 — directory entry sets, path resolution and file reading.

- `entries`: file directory entry set parsing (File 0x85 + Stream Extension
  0xC0 + File Name 0xC1), SetChecksum (§6.3.3) and NameHash (§7.4.2)
  verification, deleted-set skipping, UTF-16 names with surrogate pairs,
  timestamp decoding; 7 new structured error variants.
- `volume`: `list_root` / `list_dir_entry`, case-insensitive `resolve`
  through subdirectories, `read_file` with contiguous (`NoFatChain`) and
  FAT-chain reads truncated to DataLength.
- CLI: new `ls`, `cat` (UTF-8) and `extract` subcommands.
- `testdata/mini.exfat` extended with real files: HELLO.TXT (single cluster,
  NoFatChain), DATA.BIN (1200 bytes across a 3-cluster FAT chain) and
  SUB/NESTED.TXT.
- 61 tests (wasm + wasm-gc); new independent vectors: HELLO.TXT SetChecksum
  0xEF86, NameHash 0x3046 / 0x6A4A. The mini boot checksum stays 0x46987370
  after PercentInUse changes — the spec's mutable-field exclusion in action.

## 0.2.0 (2026-11-25)

Week 2 — space management and volume metadata.

- `fat`: FAT entry classification and cluster-chain walking with cycle,
  bad-cluster and invalid-entry detection.
- `bitmap`: allocation bitmap with correct bit addressing and padding-bit
  masking in the allocated count.
- `upcase`: Up-case Table parsing with TableChecksum verification, ASCII
  mapping rule and 0xFFFF rejection; char/string case mapping.
- `entries`: root-directory scanning for Allocation Bitmap / Up-case Table /
  Volume Label entries; file entry sets skipped via SecondaryCount.
- `volume`: `Volume::open` integrates boot → FAT → root chain → bitmap +
  up-case; `cluster_chain` for inspection.
- `util`: shared little-endian readers, byte slicing, rotate checksum.
- CLI: `inspect` now reports volume metadata; new `chain` subcommand.
- 52 tests (wasm + wasm-gc); new independent vectors 0x46987370 (mini boot)
  and 0x88E38EE3 (up-case table); 256 KiB full mini-volume fixture.

## 0.1.0 (2026-11-25)

Initial release — week 1 of the 2026 MoonBit Hackathon (November season).

- `boot`: Main Boot Sector parsing with full spec-level validation
  (17 structured error variants), geometry helpers and 64-bit cluster offsets.
- `boot`: Boot Checksum per spec §3.4 (skips VolumeFlags / PercentInUse),
  full 12-sector boot-region verification including extended-sector signatures.
- `cmd/moonexfat`: `inspect` CLI — validates an image's boot region and
  prints its geometry; reports the exact checksum mismatch on corruption.
- 23 tests (wasm + wasm-gc), including an independently computed checksum
  vector (0x829BD81D) and a committed 6 KiB synthetic fixture.