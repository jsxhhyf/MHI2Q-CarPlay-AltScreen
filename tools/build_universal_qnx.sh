#!/bin/sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
exec /bin/sh "$ROOT/tools/build_source_snapshot.sh" universal "$ROOT/out/universal"
