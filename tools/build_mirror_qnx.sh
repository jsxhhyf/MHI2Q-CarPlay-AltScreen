#!/bin/sh
# Convenience entry point for GitHub Download ZIP users.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
exec /bin/sh "$ROOT/native/mirror_display/build_qnx.sh"
