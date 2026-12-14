#!/usr/bin/env bash
# Rebuild the Q7 P3638 HMI jar (carplay_hook-basevideo3.jar, installed as
# /mnt/app/eso/hmi/lsd/jars/carplay_hook.jar) from hmi/ and compare it, class
# by class, with the vehicle-tested jar in vehicles/q7-p3638/package/.
#
# hmi/src on er-rgi-card (56f5c52) is identical to hmi/src here, so no patch.
# The sources compile only against the stock lsd classes (de.audi..., IContext
# and friends); hmi/stubs covers a few of them, not all.  The stock classes are
# not in Git: convert /ifs/lsd.jxe from a P3638 backup (jxe2jar, as for MHI2
# MU1339) into ref/q7-p3638/lsd-stock.jar first.  Without it this script stops.
# Status: never run to the end (no P3638 lsd.jxe on hand).
#
# Inputs: ref/q7-p3638/lsd-stock.jar, hmi/vendor/carplay_hook-wheel-v25.jar,
# JDK 8 via JAVA_HOME.  Output: out/hmi-q7-p3638/.
set -euo pipefail
v=$(cd "$(dirname "$0")" && pwd)
here=$(cd "$v/../.." && pwd)
common=$(git -C "$here" rev-parse --git-common-dir)
case $common in /*) ;; *) common=$here/$common;; esac
ref=$(cd "$common/.." && pwd)/ref
out=$here/out/hmi-q7-p3638

stock=$ref/q7-p3638/lsd-stock.jar
[ -f "$stock" ] || { echo "missing $stock (jxe2jar of P3638 /ifs/lsd.jxe)" >&2; exit 1; }
: "${JAVA_HOME:?set JAVA_HOME to a JDK 8}"
"$JAVA_HOME/bin/javac" -version 2>&1 | grep -q '^javac 1\.8\.' || { echo "JAVA_HOME is not a JDK 8: $JAVA_HOME" >&2; exit 1; }
vendor=$here/hmi/vendor/carplay_hook-wheel-v25.jar
tested=$v/package/carplay_hook-basevideo3.jar

rm -rf "$out"
mkdir -p "$out/stubs" "$out/classes" "$out/tested"
"$JAVA_HOME/bin/javac" -nowarn -source 1.3 -target 1.2 -g:none -cp "$stock" \
  -d "$out/stubs" $(find "$here/hmi/stubs" -name '*.java')
"$JAVA_HOME/bin/javac" -nowarn -source 1.3 -target 1.2 -g:none \
  -cp "$stock:$out/stubs:$vendor" -d "$out/classes" $(find "$here/hmi/src" -name '*.java')
(cd "$out/tested" && unzip -q "$tested")

# Only com/luka is built from hmi/src; de/audi comes from the vendor jar and
# resources from hmi/resources, so compare those against their sources.
bad=0
for f in $(cd "$out/tested" && find com -name '*.class' | sort); do
  cmp -s "$out/tested/$f" "$out/classes/$f" || { echo "DIFF $f" >&2; bad=1; }
done
for f in $(cd "$out/classes" && find com -name '*.class' | sort); do
  [ -f "$out/tested/$f" ] || { echo "EXTRA $f" >&2; bad=1; }
done
[ $bad = 0 ] && echo "OK   com/luka classes match $(basename "$tested")"
exit $bad
