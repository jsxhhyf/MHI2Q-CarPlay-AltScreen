#!/usr/bin/env python3
"""Assemble the AltScreen VC SD-card tree from verified inputs (MHI2Q).

Copied from MHI2-CarPlay-AltScreen tools/build_package.py; the layout is the
same: vehicles/<id>/<id>.profile, package/altscreen.sh, package/mib/.

The profiles under vehicles/<id>/<id>.profile are the only source of truth for
payload hashes: every payload file is looked up by name in the --payload directories
(as <name> or altscreen-<name>, the aberbic bundle spelling) and must match its
profile's new-sha256 exactly.  Nothing unverified reaches the card.

Default payload directories: out/<id> for files we build, vehicles/<id>/package/
for static files, then aberbic's published bundle under ref/aberbic/out/.  The
checksum tool altscreen-sha256 is also taken from them; this repository's ref/
has no aberbic bundle, so pass --payload ~/Repos/MHI2-CarPlay-AltScreen/ref/aberbic/out/bundle.
--profile limits the card to the named profiles.

--survey (implied when no profile exists) builds the first-visit card: no
profiles, no payload, and the GEM screen offers only the read-only actions
probe and logs.  Such a card cannot change anything on the unit.

Usage:
    build_package.py [--payload DIR ...] [--profile ID ... | --survey] [--out DIR] [--card /Volumes/MIB]

Output (merge into the root of an M.I.B. SD card):
    mod/custom.sh, mod/command.sh       M.I.B. entry points
    mod/altscreen/                      engine, profiles, payload, MODE=probe
    mod/altscreen/gem/<action>.sh       one per button of the GEM screen

--card merges mod/ into an M.I.B. card and adds the AltScreen VC screen
(package/mib/altscreen-vc.esd) to M.I.B.'s own GEM menu file on the card,
replacing the copy a previous run added.  The unit links its GEM menu to that
file and GEM rereads it on every entry, so nothing on the unit changes.
"""
import argparse
import hashlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
PKG = REPO / 'package'
VEHICLES = REPO / 'vehicles'
SHA_TOOL = ('altscreen-sha256', 'c5609239ca978c0e29926c879d8ea3459b0ca29e6691cc72ad484feda570da9d')
ESD = PKG / 'mib' / 'altscreen-vc.esd'
ESD_BEGIN, ESD_END = '# >>> AltScreen VC', '# <<< AltScreen VC'
READ_ONLY = ('probe', 'logs')
ACTION = re.compile(r'"/net/mmx/fs/sda0/mod/altscreen/gem/(\w+)\.sh"')


def main_repo():
    # In a worktree, ref/ lives next to the main checkout's .git.
    out = subprocess.run(['git', '-C', str(REPO), 'rev-parse', '--git-common-dir'],
                         capture_output=True, text=True)
    common = Path(out.stdout.strip()) if out.returncode == 0 else REPO / '.git'
    if not common.is_absolute():
        common = REPO / common
    return common.resolve().parent


def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def profiles():
    for path in sorted(VEHICLES.glob('*/*.profile')):
        pid, puts = None, []
        for line in path.read_text().splitlines():
            f = line.split()
            if f[:1] == ['id']:
                pid = f[1]
            elif f[:1] == ['put']:
                name, mode, new, old, dest = f[1:6]
                puts.append((name, new))
        if not pid or not puts:
            sys.exit(f'{path}: profile needs an id and at least one put line')
        yield path, pid, puts


def find(name, dirs):
    for d in dirs:
        for candidate in (d / name, d / f'altscreen-{name}'):
            if candidate.is_file():
                return candidate
    return None


def place(src, dst, digest, executable):
    data = src.read_bytes()
    got = hashlib.sha256(data).hexdigest()
    if got != digest:
        sys.exit(f'REFUSING {src}: sha256 {got}, profile wants {digest}')
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(data)
    dst.chmod(0o755 if executable else 0o644)


def screen(actions):
    """package/mib/altscreen-vc.esd with only the buttons for actions.

    Blocks are separated by blank lines.  A survey card drops the buttons it
    does not offer and the rule that sets install and restore apart."""
    text = ESD.read_text().rstrip()
    if not text.endswith(ESD_END):
        sys.exit(f'{ESD}: must end with {ESD_END}')
    blocks = text[:-len(ESD_END)].rstrip().split('\n\n')
    keep = [b for b in blocks
            if all(m in actions for m in ACTION.findall(b))
            and not ('"____' in b and set(actions) <= set(READ_ONLY))]
    return '\n\n'.join(keep) + '\n' + ESD_END + '\n'


def add_screen(esd, actions):
    """Append our screen to one of M.I.B.'s menu files, in its line endings."""
    text = esd.read_bytes().decode('latin-1')
    if 'screen =>M.I.B.<= main' not in text:
        sys.exit(f'{esd}: no M.I.B. main screen to hang the AltScreen VC screen on')
    begin = text.find(ESD_BEGIN)
    if begin >= 0:
        end = text.index(ESD_END, begin) + len(ESD_END)
        text = text[:begin] + text[end:]
    nl = '\r\n' if '\r\n' in text else '\n'
    text = text.rstrip() + nl + nl + screen(actions).replace('\n', nl)
    esd.write_bytes(text.encode('latin-1'))


def to_card(tree, card, actions):
    esds = sorted((card / 'esd').glob('Launcher*.esd'))
    if not (card / 'metainfo2.txt').is_file() or not esds:
        sys.exit(f'{card}: not an M.I.B. card (needs metainfo2.txt and esd/Launcher*.esd)')
    # Profiles and payloads on the card are exactly this build's: a profile
    # left over from an earlier card (e.g. mu1438 next to mu1438-aa, same fp)
    # could be picked instead. Installed units restore from their own backup.
    for old in ('profiles', 'payload'):
        shutil.rmtree(card / 'mod' / 'altscreen' / old, ignore_errors=True)
    shutil.copytree(tree / 'mod', card / 'mod', dirs_exist_ok=True)
    for esd in esds:
        add_screen(esd, actions)
    subprocess.run(['dot_clean', '-m', str(card)], check=True)
    print(f'card {card}: mod/ merged; AltScreen VC screen in '
          + ', '.join(str(e.relative_to(card)) for e in esds))


def main():
    ref = main_repo() / 'ref'
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--payload', action='append', type=Path,
                    help='directory holding payload files and altscreen-sha256 '
                         f'(default: out/*, vehicles/*/package, {ref}/aberbic/out/bundle, {ref}/aberbic/out/prebuilt)')
    ap.add_argument('--profile', action='append', metavar='ID',
                    help='put only this profile on the card (repeatable; default: every profile)')
    ap.add_argument('--survey', action='store_true',
                    help='first-visit card: no profiles, GEM offers only probe and logs')
    ap.add_argument('--out', type=Path, default=REPO / 'out' / 'sd')
    ap.add_argument('--card', type=Path, help='M.I.B. SD card root to merge into, e.g. /Volumes/MIB')
    a = ap.parse_args()
    dirs = a.payload or [*sorted(p for p in (REPO / 'out').glob('*') if p.is_dir() and p.name != 'sd'),
                         *sorted(VEHICLES.glob('*/package')),
                         ref / 'aberbic' / 'out' / 'bundle', ref / 'aberbic' / 'out' / 'prebuilt']
    if a.survey and a.profile:
        sys.exit('--survey puts no profile on the card; drop --profile')
    chosen = [] if a.survey else [p for p in profiles() if not a.profile or p[1] in a.profile]
    unknown = set(a.profile or ()) - {pid for _, pid, _ in chosen}
    if unknown:
        sys.exit(f'no such profile: {", ".join(sorted(unknown))}')
    actions = ACTION.findall(ESD.read_text())
    if not chosen:
        actions = [x for x in actions if x in READ_ONLY]
        print('survey card: no profiles; GEM offers ' + ', '.join(actions))

    if a.out.exists():
        shutil.rmtree(a.out)
    mod = a.out / 'mod'
    alt = mod / 'altscreen'

    for name in ('custom.sh', 'command.sh'):
        place(PKG / 'mib' / name, mod / name, sha256(PKG / 'mib' / name), True)
    place(PKG / 'altscreen.sh', alt / 'altscreen.sh', sha256(PKG / 'altscreen.sh'), True)
    for name in ('probe.list', 'logs.list'):
        place(PKG / name, alt / name, sha256(PKG / name), False)
    tool = find(SHA_TOOL[0], dirs) or sys.exit(f'missing {SHA_TOOL[0]} in {dirs}')
    place(tool, alt / 'bin' / SHA_TOOL[0], SHA_TOOL[1], True)

    for path, pid, puts in chosen:
        place(path, alt / 'profiles' / path.name, sha256(path), False)
        for name, digest in puts:
            src = find(name, dirs) or sys.exit(f'{pid}: payload {name} not found in {dirs}')
            place(src, alt / 'payload' / pid / name, digest, True)
        print(f'profile {pid}: {len(puts)} payload files verified')

    # GEM cannot pass arguments, so each button gets a file that names its action.
    for action in actions:
        sh = alt / 'gem' / f'{action}.sh'
        sh.parent.mkdir(parents=True, exist_ok=True)
        sh.write_text('#!/bin/sh\n'
                      f'# GEM -> m.i.b. -> altscreen-vc -> {action}\n'
                      f'exec /bin/sh "${{0%/altscreen/gem/*}}/custom.sh" {action}\n')
        sh.chmod(0o755)

    (alt / 'MODE').write_text('probe\n')
    manifest = sorted(p for p in a.out.rglob('*') if p.is_file())
    lines = [f'{sha256(p)}  {p.relative_to(a.out)}' for p in manifest]
    (a.out / 'ALTSCREEN-SHA256SUMS').write_text('\n'.join(lines) + '\n')
    print(f'{len(manifest)} files in {a.out}; checksums in ALTSCREEN-SHA256SUMS')
    if a.card:
        to_card(a.out, a.card, actions)


if __name__ == '__main__':
    main()
