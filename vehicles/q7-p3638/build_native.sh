#!/usr/bin/env bash
# Build the two Q7 P3638 (MHI2Q_ER_AUG22_P3638) native payloads and check them
# against q7-p3638.profile:
#   libcarplay_altscreen.so  native/altscreen_hook + patches/01 (libairplay
#                            offsets 0x48/0xc8, base cluster URL) + patches/03
#                            (drop the later 292 mm panel-size change: the
#                            car ran the 200 mm default; re-test before keeping it)
#   libcarplay_rgi_meta.so   native/rgi_native + patches/02 (RGI ids added to
#                            Identify, clang qnxshim/qnxrt), build_rgi_meta_clang.sh
# Source of truth: luka's er-rgi-card branch (56f5c52); the patches are
# `git diff 718b2bf origin/er-rgi-card` with paths moved to this layout.
#
# Toolchain: Debian 13 clang/lld 19.1.7 in the image altscreen-clang19:local,
# built here from debian:13-slim when missing.  Needs a running Docker.
# The patches are applied to a clean `git archive HEAD` copy; the working tree
# is never touched.  Output: out/q7-p3638/.
set -euo pipefail
v=$(cd "$(dirname "$0")" && pwd)
here=$(cd "$v/../.." && pwd)
img=altscreen-clang19:local
out=$here/out/q7-p3638

docker image inspect "$img" >/dev/null 2>&1 ||
  printf 'FROM debian:13-slim\nRUN apt-get update && apt-get install -y --no-install-recommends clang lld python3 python3-pyelftools file binutils-arm-linux-gnueabihf && rm -rf /var/lib/apt/lists/*\n' |
  docker build -t "$img" -

work=$(mktemp -d "${TMPDIR:-/tmp}/q7-p3638.XXXXXX")
trap 'rm -rf "$work"' EXIT
git -C "$here" archive HEAD native tools | tar -x -C "$work"
for p in "$v"/native/patches/*.patch; do
  (cd "$work" && git apply --whitespace=nowarn "$p")
done
cp "$v/native/build_rgi_meta_clang.sh" "$work/tools/"
# stb_image.h's __FILE__ ends up in the .so.  The vehicle-tested build ran
# from Toolbox/carplay_alt_screen/rgi_native under /work; build from that
# path so the output is byte-identical to it.
mkdir -p "$work/Toolbox/carplay_alt_screen"
mv "$work/native/rgi_native" "$work/Toolbox/carplay_alt_screen/rgi_native"

docker run --rm -v "$work:/work" -w /work "$img" sh -c '
  set -e
  clang --version | head -1
  sh native/altscreen_hook/build_qnx_arm.sh /work/out/universal >/work/out-universal.log
  RGI_DIR=/work/Toolbox/carplay_alt_screen/rgi_native sh tools/build_rgi_meta_clang.sh /work /work/out/rgi-clang'

rm -rf "$out"
mkdir -p "$out"
cp "$work/out/universal/libcarplay_altscreen.so" "$work/out/rgi-clang/libcarplay_rgi_meta.so" "$out/"

want() { awk -v n="$1" '$1 == "put" && $2 == n { print $4 }' "$v/q7-p3638.profile"; }
bad=0
for f in libcarplay_altscreen.so libcarplay_rgi_meta.so; do
  got=$(shasum -a 256 "$out/$f" | cut -c1-64)
  if [ "$got" = "$(want "$f")" ]; then echo "OK   $f $got"
  else echo "DIFF $f $got, profile wants $(want "$f")" >&2; bad=1; fi
done
exit $bad
