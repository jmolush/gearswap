#!/usr/bin/env python3
"""Deploy this repo into a live Windower GearSwap folder.

Default is a dry run: it prints what would change and touches nothing.

    python3 tools/deploy.py <GearSwap folder>            # dry run: list new / changed files
    python3 tools/deploy.py <GearSwap folder> --apply    # copy, after backing up every file it replaces

Mapping (repo -> Windower):
    src/libs/*            -> addons/GearSwap/libs/*
    src/jobs/*            -> addons/GearSwap/data/*
    src/chars/<Char>/*    -> addons/GearSwap/data/<Char>/*      (User -> data/User)
    addons/<Name>/*       -> addons/<Name>/*                    (eg ClaudeBridge, next to GearSwap)

--apply also:
  * zips every file it is about to overwrite into .deploy-backups/<timestamp>.zip in the repo
    (restore with: python3 tools/deploy.py <GearSwap folder> --restore .deploy-backups/<file>.zip)
  * tags the repo deploy-<timestamp> so you can see exactly what went live
  * never deletes anything in the GearSwap folder
  * refuses to run with uncommitted changes in src/ or addons/ (the tag would not match what went live);
    --allow-dirty overrides
"""
import argparse
import datetime
import filecmp
import os
import shutil
import subprocess
import sys
import zipfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, 'src')
ADDONS = os.path.join(REPO, 'addons')


def mapping():
    """Yield (repo_path, target path relative to the GearSwap folder; addons/ entries start with 'addons/')."""
    for sub, dest in (('libs', 'libs'), ('jobs', 'data')):
        base = os.path.join(SRC, sub)
        for name in sorted(os.listdir(base)):
            path = os.path.join(base, name)
            if os.path.isfile(path):
                yield path, os.path.join(dest, name)
    chars = os.path.join(SRC, 'chars')
    for char in sorted(os.listdir(chars)):
        cdir = os.path.join(chars, char)
        for root, _, files in os.walk(cdir):
            for name in sorted(files):
                path = os.path.join(root, name)
                rel = os.path.relpath(path, cdir)
                yield path, os.path.join('data', char, rel)
    if os.path.isdir(ADDONS):
        for addon in sorted(os.listdir(ADDONS)):
            adir = os.path.join(ADDONS, addon)
            for root, _, files in os.walk(adir):
                for name in sorted(files):
                    path = os.path.join(root, name)
                    yield path, os.path.join('addons', addon, os.path.relpath(path, adir))


def target(gs, rel):
    """Where a mapped file lives: GearSwap entries inside the GearSwap folder, addons/ entries next to it.
    rel may use / (zip names) or the OS separator (mapping)."""
    parts = rel.replace('\\', '/').split('/')
    if parts[0] == 'addons':
        return os.path.join(os.path.dirname(gs), *parts[1:])
    return os.path.join(gs, *parts)


def git(*args):
    r = subprocess.run(['git', '-C', REPO, *args], capture_output=True, text=True)
    return r.stdout.strip()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('gearswap', help='path to Windower/addons/GearSwap')
    ap.add_argument('--apply', action='store_true', help='actually copy (default is a dry run)')
    ap.add_argument('--restore', metavar='ZIP', help='put back the files saved in a deploy backup zip')
    ap.add_argument('--allow-dirty', action='store_true', help='deploy even with uncommitted changes in src/ or addons/')
    args = ap.parse_args()

    gs = os.path.abspath(args.gearswap)
    if not os.path.isfile(os.path.join(gs, 'gearswap.lua')):
        sys.exit(f'{gs} does not look like a GearSwap folder (no gearswap.lua)')

    if args.restore:
        with zipfile.ZipFile(args.restore) as z:
            for rel in z.namelist():
                dest = target(gs, rel)
                os.makedirs(os.path.dirname(dest), exist_ok=True)
                with z.open(rel) as src, open(dest, 'wb') as out:
                    shutil.copyfileobj(src, out)
                print(f'restored {rel}')
        return

    print(f'repo at {git("log", "-1", "--format=%h %s")}')
    dirty = git('status', '--porcelain', '--', 'src', 'addons')
    new, changed, same = [], [], 0
    for path, rel in mapping():
        dest = target(gs, rel)
        if not os.path.exists(dest):
            new.append((path, rel))
        elif not filecmp.cmp(path, dest, shallow=False):
            changed.append((path, rel))
        else:
            same += 1

    for _, rel in new:
        print(f'  new      {rel}')
    for _, rel in changed:
        print(f'  changed  {rel}')
    print(f'{len(new)} new, {len(changed)} changed, {same} unchanged')

    if not args.apply:
        print('Dry run: nothing copied. Re-run with --apply to deploy.')
        return
    if not new and not changed:
        print('Nothing to deploy.')
        return
    if dirty and not args.allow_dirty:
        sys.exit('Uncommitted changes in src/ or addons/; commit first so the deploy tag matches what goes live '
                 '(or pass --allow-dirty):\n' + dirty)

    stamp = datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    if changed:
        bdir = os.path.join(REPO, '.deploy-backups')
        os.makedirs(bdir, exist_ok=True)
        zpath = os.path.join(bdir, f'{stamp}.zip')
        with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED) as z:
            for _, rel in changed:
                z.write(target(gs, rel), rel)
        print(f'backed up {len(changed)} files to {os.path.relpath(zpath, REPO)}')

    for path, rel in new + changed:
        dest = target(gs, rel)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        shutil.copyfile(path, dest)
    print(f'deployed {len(new) + len(changed)} files')

    tag = f'deploy-{stamp}'
    subprocess.run(['git', '-C', REPO, 'tag', tag], check=False)
    print(f'tagged {tag}')


if __name__ == '__main__':
    main()
