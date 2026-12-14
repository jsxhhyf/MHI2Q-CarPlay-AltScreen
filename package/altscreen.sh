#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# AltScreen VC, on-unit engine.  Usage: altscreen.sh probe|logs|check|install|restore
#
# Train knowledge lives in profiles/*.profile; this script only interprets it.
# MHI2Q copy of MHI2-CarPlay-AltScreen package/altscreen.sh 0.2.6; the "q"
# suffix marks the MHI2Q changes (busy list, checksum tool fallback).
# The QNX 6.5 base system has no date, printf, cmp, tr or awk, and its ksh
# returns 1 from "unset" on an unset name.  Keep it that way.

PATH=/proc/boot:/bin:/usr/bin:/sbin:/usr/sbin:/mnt/app/armle/bin:/mnt/app/armle/usr/bin:/mnt/app/armle/sbin:/mnt/app/armle/usr/sbin
export PATH
unset LD_PRELOAD 2>/dev/null || :
VERSION=0.2.6-q1
STATE=/mnt/app/root/altscreen-vc

case $0 in */*) D=${0%/*};; *) D=.;; esac
D=$(cd "$D" && pwd)

# Tolerate a MODE file saved with CR/LF or trailing blanks.
case ${1:-probe} in
 probe*) MODE=probe;; logs*) MODE=logs;; check*) MODE=check;; install*) MODE=install;; restore*) MODE=restore;;
 *) echo "Usage: altscreen.sh probe|logs|check|install|restore"; exit 2;;
esac

T=/tmp/altscreen-vc-sha.$$
LOG=/tmp/altscreen-vc.log
SD=
SDRW=0
RW=0
SYSRW=0
PHASE=
P=
say() { echo "$*"; echo "$*" >> "$LOG"; }
die() { say "FAIL: $*"; exit 1; }

# Undo what this run changed besides its results: temporary files next to
# the targets, the /mnt/app, /mnt/system and SD remounts.  A second signal
# must not cut this short, and a filesystem left writable is a failure.
cleanup() {
 rc=$?
 trap '' 1 2 15
 if test -n "$PHASE"; then
  while read -r k name mode new old dest; do
   test "$k" = put && rm -f "$dest.vc-new" "$dest.vc-old"
  done < "$P"
 fi
 if test "$RW" = 1; then
  sync
  if ! mount -ur /mnt/app; then
   say "WARNING: /mnt/app is still read-write. Restart the MMI while parked."
   test "$rc" = 0 && rc=1
  fi
 fi
 if test "$SYSRW" = 1; then
  sync
  if ! mount -ur /mnt/system; then
   say "WARNING: /mnt/system is still read-write. Restart the MMI while parked."
   test "$rc" = 0 && rc=1
  fi
 fi
 rm -f "$T" /tmp/altscreen-vc-*.$$
 test "$SDRW" = 1 && { sync; mount -ur "$SD" 2>/dev/null; }
 exit $rc
}
trap cleanup 0
trap 'exit 1' 1 2 15

# The stock system mounts SD cards read-only, and M.I.B. does not change
# that before running mod/custom.sh.  Make our card writable for the run;
# cleanup puts it back.
case $D in */fs/sd*/mod/*) SD=/fs/${D#*/fs/}; SD=${SD%%/mod/*};; esac
if test -n "$SD" && ! ( : > "$D/.w" ) 2>/dev/null; then
 mount -uw "$SD" && SDRW=1
fi
rm -f "$D/.w" 2>/dev/null
( : > "$D/LAST.txt" ) 2>/dev/null && LOG=$D/LAST.txt
: > "$LOG"

# The checksum tool is the MHI2 build; nobody has run it on an MHI2Q unit
# yet.  probe and logs must still bring files back if it does not work here.
SHAOK=0
if cp "$D/bin/altscreen-sha256" "$T" 2>/dev/null && chmod 755 "$T"; then
 case $( { "$T" "$D/altscreen.sh"; } 2>/dev/null) in
  ????????????????????????????????????????????????????????????????) SHAOK=1;;
 esac
fi
if test "$SHAOK" = 0; then
 case $MODE in
  probe|logs) say "WARNING: checksum tool does not run here; hashes.txt will say sha256-unavailable.";;
  *) die "cannot run the checksum tool on this unit";;
 esac
fi
sha() { if test "$SHAOK" = 1; then "$T" "$1" 2>/dev/null; else echo sha256-unavailable; fi; }
verify() { "$T" "$1" "$2" 2>/dev/null; }
size() { set -- $(ls -ln "$1" 2>/dev/null); echo "$5"; }

# First profile whose fp lines all match.  AppleDouble junk (._x.profile)
# has no fp lines, so it never matches.
pick_profile() {
 P=
 for f in "$D"/profiles/*.profile; do
  test -f "$f" || continue
  hit=1 n=0
  while read -r k h p; do
   test "$k" = fp || continue
   n=$((n+1))
   verify "$h" "$p" || { hit=0; break; }
  done < "$f"
  if test "$hit" = 1 && test "$n" -gt 0; then P=$f; return 0; fi
 done
 return 1
}

pval() {
 while read -r k v rest; do
  test "$k" = "$1" && { echo "$v"; return 0; }
 done < "$2"
 return 1
}

# old | new | other, for one put line.
state() {
 if test ! -e "$3"; then
  if test "$1" = absent; then echo old; else echo other; fi
  return
 fi
 h=$(sha "$3")
 if test "$h" = "$2"; then echo new
 elif test "$h" = "$1"; then echo old
 else echo other; fi
}

survey() {
 NOLD=0 NNEW=0 NOTHER=0
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  s=$(state "$old" "$new" "$dest")
  say "  $s $dest"
  case $s in
   old) NOLD=$((NOLD+1));;
   new) NNEW=$((NNEW+1));;
   *) NOTHER=$((NOTHER+1));;
  esac
 done < "$1"
}

# The first process that belongs to a CarPlay or Android Auto session, if
# any: the stock dio_manager and gal, and the Q7 P3638 Toolbox build's
# mirror and RGI renderer (er-* branches).
busy() {
 pidin ar > /tmp/altscreen-vc-ps.$$ 2>/dev/null || { echo "cannot list processes"; return; }
 while read -r line; do
  case $line in *dio_manager*|*carplay-alt111*|*maneuver_render*|*/gal|*/gal\ *|*\ gal|*\ gal\ *) echo "$line"; return;; esac
 done < /tmp/altscreen-vc-ps.$$
}

next_run() {
 n=0
 test -s "$D/RUNS" && read -r n < "$D/RUNS"
 case $n in ''|*[!0-9]*) n=0;; esac
 n=$((n+1))
 echo "$n" > "$D/RUNS" 2>/dev/null
 echo "run$n-$$"
}

# Remount what profile $1 writes: always /mnt/app (backups live there), and
# /mnt/system only when a target sits on it.
rw_mount() {
 mount -uw /mnt/app || die "cannot remount /mnt/app read-write"
 RW=1
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  case $dest in /mnt/system/*) ;; *) continue;; esac
  mount -uw /mnt/system || die "cannot remount /mnt/system read-write"
  SYSRW=1
  return 0
 done < "$1"
}

# probe.list and logs.list: read-only either way, results go to the SD card.
do_probe() {
 R=$D/reports/$(next_run)
 mkdir -p "$R/files" "$R/cmd" || die "cannot write $R (SD card locked or full?)"
 say "report: $R"
 S=$R/summary.txt
 echo "engine $VERSION $MODE" > "$S"
 if pick_profile; then
  say "profile: $(pval id "$P") ($(pval train "$P"))"
  echo "profile $(pval id "$P")" >> "$S"
  survey "$P"
  echo "targets old=$NOLD new=$NNEW other=$NOTHER" >> "$S"
 else
  say "profile: none. This unit is not supported yet; bring the report back."
  echo "profile none" >> "$S"
 fi
 test -s "$STATE/CURRENT" && echo "current $(cat "$STATE/CURRENT")" >> "$S"
 while read -r k a b; do
  case $k in
   hash)
    for p in $a; do
     test -f "$p" || continue
     echo "$(sha "$p") $(size "$p") $p" >> "$R/hashes.txt"
    done;;
   cmd)
    $b < /dev/null > "$R/cmd/$a.txt" 2>&1;;
   copy)
    for p in $a; do
     test -f "$p" || continue
     say "  copy $p"
     mkdir -p "$R/files${p%/*}" && cp "$p" "$R/files$p" || echo "copy failed: $p" >> "$R/errors.txt"
    done;;
  esac
 done < "$D/$MODE.list"
 sync
 case $MODE in probe) say "PROBE DONE. Nothing on the unit was changed.";;
  *) say "LOGS DONE. Nothing on the unit was changed.";; esac
}

do_install() {
 pick_profile || die "no profile matches this unit. Run probe and bring the report back."
 id=$(pval id "$P")
 say "profile: $id ($(pval train "$P"))"
 survey "$P"
 test "$NOTHER" = 0 || die "a target is neither stock nor ours; refusing to touch it."
 test "$NNEW" = 0 || die "already installed (fully or partly). Run restore first."
 test ! -s "$STATE/CURRENT" || die "an installation is recorded. Run restore before changing profiles."
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  # /mnt/system only for the production configs (gal.json); nothing else there.
  case $dest in /mnt/app/*|/mnt/system/etc/eso/production/*) ;; *) die "profile writes outside /mnt/app and the production configs: $dest";; esac
  verify "$new" "$D/payload/$id/$name" || die "payload missing or damaged on SD: $name"
 done < "$P"
 b=$(busy)
 test -z "$b" || die "CarPlay or Android Auto may be running ($b). Disconnect the phone, wait a minute, retry."
 if test "$MODE" = check; then
  say "CHECK PASSED. Nothing was changed. Write install into MODE to proceed."
  return 0
 fi

 B=$STATE/$id-$(next_run)
 test ! -e "$B" || die "backup directory already exists: $B"
 rw_mount "$P"
 mkdir -p "$B/bin" "$B/profiles" || die "cannot create $B"
 cp "$D/altscreen.sh" "$B/altscreen.sh" &&
  cp "$D/bin/altscreen-sha256" "$B/bin/altscreen-sha256" &&
  cp "$P" "$B/profile" &&
  cp "$P" "$B/profiles/$id.profile" || die "cannot write the backup"
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  test "$old" = absent && continue
  cp -p "$dest" "$B/$name.before" && verify "$old" "$B/$name.before" || die "backup of $dest failed"
 done < "$P"
 echo staged > "$B/STATE"
 echo "$B" > "$STATE/CURRENT" || die "cannot record $STATE/CURRENT"
 # The backup must be on flash before any target changes, and the staged
 # copies before any rename, or a power cut could leave a renamed target
 # with no data behind it.
 sync

 PHASE=stage
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  dir=${dest%/*}
  if test ! -d "$dir"; then
   mkdir -p "$dir" || die "cannot create $dir"
   echo "$dir" >> "$B/DIRS"
  fi
  cp "$D/payload/$id/$name" "$dest.vc-new" && chmod "$mode" "$dest.vc-new" &&
   verify "$new" "$dest.vc-new" || die "staging $dest failed"
 done < "$P"
 sync

 PHASE=commit
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  mv "$dest.vc-new" "$dest" && verify "$new" "$dest" || die "commit of $dest failed. Run restore."
 done < "$P"
 PHASE=
 echo installed > "$B/STATE"
 say "INSTALLED. Backup: $B"
 # The profile says how to try it: it knows the car.
 while read -r k rest; do
  test "$k" = note && say "$rest"
 done < "$P"
 reset_mode
}

# After install or restore, a later Run Custom Script must not repeat it by
# accident.  A MODE that already holds a read-only action stays as it is.
reset_mode() {
 m=
 test -s "$D/MODE" && read -r m < "$D/MODE"
 case $m in install*|restore*) ;; *) return 0;; esac
 if echo probe 2>/dev/null > "$D/MODE"; then say "MODE is now probe."
 else say "WARNING: could not reset MODE. Set it back to probe on the card by hand."; fi
}

do_restore() {
 B=
 test -s "$STATE/CURRENT" && read -r B < "$STATE/CURRENT"
 test -n "$B" || case $D in "$STATE"/*) B=$D;; esac
 test -n "$B" && test -f "$B/profile" || die "no install record under $STATE; nothing to restore."
 P=$B/profile
 say "backup: $B"
 survey "$P"
 test "$NOTHER" = 0 || die "a target changed since install; refusing to touch it."
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  test "$old" = absent && continue
  verify "$old" "$B/$name.before" || die "backup copy damaged: $B/$name.before"
 done < "$P"
 # Restore is the way out of a broken install, so a live CarPlay session
 # only warns: running processes keep the files they already opened.
 b=$(busy)
 test -z "$b" || say "WARNING: CarPlay or Android Auto may be running ($b). Restoring anyway."

 rev=
 while read -r k rest; do
  test "$k" = put && rev="put $rest
$rev"
 done < "$P"
 echo "$rev" > /tmp/altscreen-vc-rev.$$ || die "cannot write /tmp"

 rw_mount "$P"
 PHASE=restore
 while read -r k name mode new old dest; do
  test "$k" = put || continue
  rm -f "$dest.vc-new"
  if test "$old" = absent; then
   if test -e "$dest"; then mv "$dest" "$B/$name.disabled" || die "cannot remove $dest"; fi
  elif test "$(state "$old" "$new" "$dest")" = new; then
   # cp -p keeps the stock mode (dio_manager ships as 0777, not 0755).
   cp -p "$B/$name.before" "$dest.vc-old" &&
    mv "$dest.vc-old" "$dest" && verify "$old" "$dest" || die "restoring $dest failed"
  fi
 done < /tmp/altscreen-vc-rev.$$
 # No rmdir on this system: remove our directories only when just . and .. remain.
 if test -f "$B/DIRS"; then
  while read -r dir; do
   set -- $(ls -a "$dir" 2>/dev/null)
   test $# = 2 && rm -r "$dir"
  done < "$B/DIRS"
 fi
 PHASE=
 say "after restore:"
 survey "$P"
 test "$NNEW" = 0 && test "$NOTHER" = 0 || die "restore incomplete; the backup stays at $B"
 echo restored > "$B/STATE"
 rm -f "$STATE/CURRENT"
 say "RESTORED to the state before install. Restart the MMI while parked."
 reset_mode
}

say "AltScreen VC $VERSION: $MODE"
case $MODE in
 probe|logs) do_probe;;
 check|install) do_install;;
 restore) do_restore;;
esac
