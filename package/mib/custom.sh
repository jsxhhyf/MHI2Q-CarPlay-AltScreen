#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Entry point.  The action comes from the GEM menu or from the MODE file:
#  GEM -> m.i.b. -> altscreen-vc -> <action> runs altscreen/gem/<action>.sh,
#   which passes the action as $1 (GEM itself cannot pass arguments);
#  GEM -> m.i.b. -> Advanced Settings -> Run Custom Script passes nothing,
#   so the action is the word in altscreen/MODE: probe (default), logs,
#   check, install or restore.
case $0 in */*) D=${0%/*};; *) D=.;; esac
D=$(cd "$D" && pwd)
# M.I.B. may start us on the RCC; the files we read and write live on the MMX.
if test ! -d /mnt/app/eso/hmi/lsd && test -d /net/mmx/mnt/app/eso/hmi/lsd; then
 exec on -f mmx /bin/sh "$D/custom.sh" "$@"
fi
# The GEM menu starts us directly, so do what M.I.B.'s own wrapper
# (esd/scripts/custom.sh) does before it calls us: stay out of a running
# M.I.B. job, ignore SIGINT, and use its library path.
for f in reboot backup flash; do
 if test -f /net/rcc/dev/shmem/$f.mib; then
  echo "AltScreen VC: an M.I.B. $f job is still running. Try again when it is done."
  exit 1
 fi
done
trap '' 2
LD_LIBRARY_PATH=/lib:/mnt/app/root/lib-target:/eso/lib:/mnt/app/usr/lib:/mnt/app/armle/lib:/mnt/app/armle/lib/dll:/mnt/app/armle/usr/lib
export LD_LIBRARY_PATH
mode=$1
if test -z "$mode"; then
 mode=probe
 test -s "$D/altscreen/MODE" && read -r mode < "$D/altscreen/MODE"
fi
/bin/sh "$D/altscreen/altscreen.sh" "$mode"
rc=$?
echo "AltScreen VC: done, rc=$rc. Log: mod/altscreen/LAST.txt"
exit $rc
