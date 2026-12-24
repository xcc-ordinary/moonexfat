#!/usr/bin/env bash
# Cross-validate moonexfat against a real mkfs.exfat-formatted image.
#
# Image source : Debian package forensics-samples-exfat (fs.exfat.xz, MIT),
#                a 50 MiB disk with one exFAT partition at sector 2048.
# Ground truth : original-files/ from the upstream repository
#                (CC-BY-SA-4.0 / MIT, Joao Eriberto Mota Filho).
#
# For every surviving file, `moonexfat extract` output is compared
# byte-for-byte with the upstream original. Exits non-zero on any mismatch.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

DEB_URL="https://deb.debian.org/debian/pool/main/f/forensics-samples/forensics-samples-exfat_1.1.4-5_all.deb"
RAW="https://raw.githubusercontent.com/eribertomota/forensics-samples/master/original-files"

echo "== downloading real exFAT sample (Debian forensics-samples) =="
curl -fsSL "$DEB_URL" -o "$WORK/samples.deb"

# .deb is an ar archive; pull out data.tar.* without external ar tools.
python3 - "$WORK" <<'PY'
import sys, pathlib
work = pathlib.Path(sys.argv[1])
data = (work / 'samples.deb').read_bytes()
pos = 8
while pos < len(data):
    name = data[pos:pos+16].decode().strip()
    size = int(data[pos+48:pos+58].decode().strip())
    if name.startswith('data.tar'):
        (work / name).write_bytes(data[pos+60:pos+60+size])
    pos += 60 + size + (size % 2)
PY
tar -xf "$WORK"/data.tar.* -C "$WORK"

# Decompress and carve the exFAT partition (starts at sector 2048).
python3 - "$WORK" <<'PY'
import sys, lzma, pathlib
work = pathlib.Path(sys.argv[1])
img = lzma.open(work / 'usr/share/forensics-samples/fs.exfat.xz').read()
(work / 'real.exfat').write_bytes(img[2048*512:])
PY

FILES="
audio1/debian.mp3
audio1/debian.ogg
audio1/debian.wav
movie1/VID_20191220_170832.mp4
pic1/debian_logo.jpg
pic1/debian_logo.png
pic1/debian.png
pic1/debian.ppm
pic1/debian.xcf
pic1/empty.jpg
pic1/IMG_1054.JPG
pic1/IMG-20191006-WA0002.jpg
pic1/IMG_20200827_231612.jpg
text1/a-text.docx
text1/a-text.odt
text1/a-text-pass-A5d.pdf
text1/a-text-pass-peanuts.pdf
text1/a-text.pdf
"

echo "== inspect =="
moon run cmd/moonexfat --target wasm -- inspect "$WORK/real.exfat"
echo "== ls =="
moon run cmd/moonexfat --target wasm -- ls "$WORK/real.exfat"

ok=0; fail=0
for f in $FILES; do
  curl -fsSL "$RAW/$f" -o "$WORK/orig"
  moon run cmd/moonexfat --target wasm -- extract "$WORK/real.exfat" "$f" "$WORK/out" > /dev/null
  if cmp -s "$WORK/orig" "$WORK/out"; then
    echo "MATCH     $f ($(stat -c%s "$WORK/out") bytes)"
    ok=$((ok+1))
  else
    echo "MISMATCH  $f"
    fail=$((fail+1))
  fi
done

echo "== $ok matched, $fail failed =="

# Deleted-file recovery: directories ending in 2 were deleted after
# copying; their entry sets and (unreused) data survive in the image.
DELETED_FILES="
audio2/deleted.mp3
audio2/deleted.ogg
audio2/deleted.wav
movie2/movie-hello.avi
movie2/movie-hello.mp4
movie2/movie-hello.mpeg
movie2/movie-hello.ogg
pic2/d-debian.jpg
pic2/d-debian.png
pic2/d-debian.ppm
pic2/d-debian.xcf
pic2/IMG_20191224_234846.jpg
pic2/IMG_20200124_231153.jpg
pic2/IMG_20200608_111614.jpg
text2/d-text.docx
text2/d-text.odt
text2/d-text.pdf
text2/test.sh
"

echo "== deleted-file recovery =="
rok=0; rfail=0
for f in $DELETED_FILES; do
  curl -fsSL "$RAW/$f" -o "$WORK/orig"
  moon run cmd/moonexfat --target wasm -- recover "$WORK/real.exfat" "$f" "$WORK/out" > /dev/null
  if cmp -s "$WORK/orig" "$WORK/out"; then
    echo "RECOVERED  $f ($(stat -c%s "$WORK/out") bytes)"
    rok=$((rok+1))
  else
    echo "RECOVERY-MISMATCH  $f"
    rfail=$((rfail+1))
  fi
done
echo "== $rok recovered & matched, $rfail failed =="

echo "== snapshot diff =="
dfail=0
moon run cmd/moonexfat --target wasm -- diff "$WORK/real.exfat" "$WORK/real.exfat" > "$WORK/diff_self.txt"
cat "$WORK/diff_self.txt"
grep -q '0 added, 0 removed, 0 changed, 18 unchanged' "$WORK/diff_self.txt" || dfail=$((dfail+1))

# Flip one byte inside a live file's first cluster: the diff must report
# exactly that file as changed, and its snapshot digest must equal the
# SHA-256 of the upstream original.
FIRST=$(moon run cmd/moonexfat --target wasm -- map "$WORK/real.exfat" pic1/debian_logo.png |
  sed -n 's/.*run(s): \([0-9][0-9]*\).*/\1/p')
INSPECT=$(moon run cmd/moonexfat --target wasm -- inspect "$WORK/real.exfat")
HEAP=$(printf '%s\n' "$INSPECT" | sed -n 's/.*cluster heap offset: *\([0-9][0-9]*\).*/\1/p')
SSIZE=$(printf '%s\n' "$INSPECT" | sed -n 's/.*sector size *: *\([0-9][0-9]*\).*/\1/p')
CSIZE=$(printf '%s\n' "$INSPECT" | sed -n 's/.*cluster size *: *\([0-9][0-9]*\).*/\1/p')
: "${FIRST:?could not parse the first cluster from map output}"
: "${HEAP:?could not parse the cluster heap offset}"
: "${SSIZE:?could not parse the sector size}"
: "${CSIZE:?could not parse the cluster size}"
OFFSET=$(( HEAP * SSIZE + (FIRST - 2) * CSIZE ))
cp "$WORK/real.exfat" "$WORK/real_mod.exfat"
printf 'X' | dd of="$WORK/real_mod.exfat" bs=1 seek="$OFFSET" count=1 conv=notrunc status=none
moon run cmd/moonexfat --target wasm -- diff "$WORK/real.exfat" "$WORK/real_mod.exfat" > "$WORK/diff_mod.txt"
cat "$WORK/diff_mod.txt"
grep -q '0 added, 0 removed, 1 changed, 17 unchanged' "$WORK/diff_mod.txt" || dfail=$((dfail+1))
grep -q '^~ pic1/debian_logo.png' "$WORK/diff_mod.txt" || dfail=$((dfail+1))

curl -fsSL "$RAW/pic1/debian_logo.png" -o "$WORK/logo.png"
if grep -q "old sha256 $(sha256sum "$WORK/logo.png" | cut -d' ' -f1)" "$WORK/diff_mod.txt"; then
  echo "DIGEST-OK  pic1/debian_logo.png snapshot digest matches the upstream original"
else
  echo "DIGEST-MISMATCH  pic1/debian_logo.png"
  dfail=$((dfail+1))
fi
echo "== diff checks failed: $dfail =="

[ "$fail" -eq 0 ] && [ "$rfail" -eq 0 ] && [ "$dfail" -eq 0 ]