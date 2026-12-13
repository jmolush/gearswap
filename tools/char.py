#!/usr/bin/env python3
"""Add, copy or rename characters in the repo (src/chars). Nothing here touches Windower; deploy does that.

    python tools/char.py list
    python tools/char.py new <Name> --from <Char> [--jobs COR,SCH]   copy a character's gear files, renamed
    python tools/char.py rename <Old> <New>                          rename a character (files and folder)
    python tools/char.py alt <Name>                                  record an alt: no gear, loads empty sets

Shared code (src/libs, src/jobs, User-Globals) never names a character, so a new character needs only its own
folder. Files whose names start with the character name are renamed (Eisenzahn_Cor_Gear.lua becomes
<Name>_Cor_Gear.lua); any whole-word mention of the old name inside a file is replaced and reported.
Windows: newchar.bat, renamechar.bat and altchar.bat in the repo root run these.
"""
import argparse
import os
import re
import shutil
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(REPO, 'src', 'chars')
ROSTER = os.path.join(REPO, 'tools', 'characters.txt')
JOBS = 'BLM BLU BRD BST COR DNC DRG DRK GEO MNK NIN PLD PUP RDM RNG RUN SAM SCH SMN THF WAR WHM'.split()
NAME_RE = re.compile(r'^[A-Z][a-z]{2,14}$')   # FFXI names: 3-15 letters, first one capital
GEAR_RE = re.compile(r'^(?P<char>[A-Za-z]+)_(?P<job>[A-Za-z]{3})_Gear\.lua$', re.I)


def fail(text):
    sys.exit('error: ' + text)


def geared():
    return sorted(d for d in os.listdir(CHARS) if d != 'User' and os.path.isdir(os.path.join(CHARS, d)))


def alts():
    out = []
    with open(ROSTER, encoding='utf-8') as f:
        for line in f:
            parts = line.split('#')[0].split()
            if len(parts) == 2 and parts[0] == 'alt':
                out.append(parts[1])
    return out


def set_alt(name, on):
    """Add or remove 'alt <name>' in tools/characters.txt."""
    with open(ROSTER, encoding='utf-8', newline='') as f:
        lines = f.read().split('\n')
    lines = [l for l in lines if l.split('#')[0].split() != ['alt', name]]
    if on:
        while lines and lines[-1] == '':
            lines.pop()
        lines.append(f'alt {name}')
        lines.append('')
    with open(ROSTER, 'w', encoding='utf-8', newline='') as f:
        f.write('\n'.join(lines))


def check_name(name):
    if not NAME_RE.match(name):
        fail(f'"{name}" is not a character name (3-15 letters, first one capital, eg Eisenzahn)')


def find_char(name):
    for c in geared():
        if c.lower() == name.lower():
            return c
    fail(f'no character folder src/chars/{name} (have: {", ".join(geared())})')


def renamed(filename, old, new):
    """Eisenzahn_Cor_Gear.lua -> New_Cor_Gear.lua, Eisenzahn-Globals.lua -> New-Globals.lua; others unchanged."""
    for sep in ('_', '-'):
        if filename.lower().startswith(old.lower() + sep):
            return new + filename[len(old):]
    return filename


def rewrite_names(path, old, new):
    """Replace whole-word mentions of the old name inside a text file. Returns how many."""
    if not path.lower().endswith(('.lua', '.txt', '.md')):
        return 0
    with open(path, 'rb') as f:
        data = f.read()
    text = data.decode('utf-8', errors='surrogateescape')
    pattern = re.compile(r'\b' + re.escape(old) + r'\b')
    count = len(pattern.findall(text))
    if count:
        text = pattern.sub(new, text)
        with open(path, 'wb') as f:
            f.write(text.encode('utf-8', errors='surrogateescape'))
    return count


def cmd_list(_):
    print('Geared characters (src/chars):')
    for c in geared():
        jobs = []
        for f in os.listdir(os.path.join(CHARS, c)):
            m = GEAR_RE.match(f)
            if m:
                jobs.append(m.group('job').upper())
        print(f'  {c:<14} {len(jobs):>2} jobs: {" ".join(sorted(jobs))}')
    a = alts()
    print('Alts (no gear; every job loads with empty sets):')
    print('  ' + (', '.join(a) if a else '(none)'))


def cmd_new(args):
    name = args.name
    check_name(name)
    src_char = find_char(args.source)
    dest = os.path.join(CHARS, name)
    if os.path.exists(dest) or name.lower() in (c.lower() for c in geared()):
        fail(f'src/chars/{name} already exists')
    jobs = None
    if args.jobs:
        jobs = {j.strip().upper() for j in args.jobs.split(',') if j.strip()}
        bad = jobs - set(JOBS)
        if bad:
            fail('unknown job(s): ' + ', '.join(sorted(bad)))
    src_dir = os.path.join(CHARS, src_char)
    copied, mentions, skipped = 0, 0, 0
    for root, _, files in os.walk(src_dir):
        for f in sorted(files):
            m = GEAR_RE.match(f)
            if m and jobs is not None and m.group('job').upper() not in jobs:
                skipped += 1
                continue
            rel_dir = os.path.relpath(root, src_dir)
            out_dir = os.path.normpath(os.path.join(dest, rel_dir))
            os.makedirs(out_dir, exist_ok=True)
            out = os.path.join(out_dir, renamed(f, src_char, name))
            shutil.copyfile(os.path.join(root, f), out)
            n = rewrite_names(out, src_char, name)
            if n:
                print(f'  {os.path.relpath(out, REPO)}: replaced {n} mention(s) of {src_char}')
            mentions += n
            copied += 1
    if name in alts():
        set_alt(name, False)
        print(f'{name} was an alt; removed from tools/characters.txt (it has gear now)')
    print(f'created src/chars/{name}: {copied} files copied from {src_char}'
          + (f', {skipped} other jobs left out' if skipped else ''))
    next_steps(f'new character {name} (from {src_char})')


def cmd_rename(args):
    old = find_char(args.old)
    new = args.new
    check_name(new)
    if new.lower() in (c.lower() for c in geared()) and new.lower() != old.lower():
        fail(f'src/chars/{new} already exists')
    old_dir, new_dir = os.path.join(CHARS, old), os.path.join(CHARS, new)
    mentions = 0
    for root, _, files in os.walk(old_dir):
        for f in files:
            path = os.path.join(root, f)
            mentions += rewrite_names(path, old, new)
            nf = renamed(f, old, new)
            if nf != f:
                os.rename(path, os.path.join(root, nf))
    tmp = old_dir + '.renaming'
    os.rename(old_dir, tmp)          # two steps so a case-only rename works on Windows too
    os.rename(tmp, new_dir)
    if new in alts():
        set_alt(new, False)
    print(f'renamed src/chars/{old} to src/chars/{new} ({mentions} mention(s) inside files replaced)')
    print(f'In Windower, data/{old}/ keeps the old files (deploy never deletes). To keep saved modes, copy')
    print(f'data/{old}/settings/ to data/{new}/settings/ after deploying.')
    next_steps(f'rename character {old} to {new}')


def cmd_alt(args):
    name = args.name
    check_name(name)
    if name.lower() in (c.lower() for c in geared()):
        fail(f'{name} has a gear folder (src/chars/{name}); alts have none')
    if name in alts():
        print(f'{name} is already listed as an alt')
        return
    set_alt(name, True)
    print(f'added alt {name} to tools/characters.txt (no gear: every job loads with empty sets)')
    next_steps(f'add alt {name}')


def next_steps(what):
    print()
    print('Next:')
    print('  1. Check it: tools/check.sh --update   (or ask Claude; it needs the simulator)')
    print(f'  2. Commit: git add -A && git commit -m "{what}" && git push')
    print('  3. Deploy: deploy.bat (Windows) or python tools/deploy.py <GearSwap folder>, then //gs reload in game')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    sub.add_parser('list', help='geared characters, their jobs, and alts').set_defaults(fn=cmd_list)
    p = sub.add_parser('new', help='copy a character to a new name')
    p.add_argument('name')
    p.add_argument('--from', dest='source', required=True, help='existing character to copy')
    p.add_argument('--jobs', help='only these jobs, eg COR,SCH (default: every job the source has)')
    p.set_defaults(fn=cmd_new)
    p = sub.add_parser('rename', help='rename a character')
    p.add_argument('old')
    p.add_argument('new')
    p.set_defaults(fn=cmd_rename)
    p = sub.add_parser('alt', help='record an alt (no gear files)')
    p.add_argument('name')
    p.set_defaults(fn=cmd_alt)
    args = ap.parse_args()
    args.fn(args)


if __name__ == '__main__':
    main()
