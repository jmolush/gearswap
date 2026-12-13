#!/usr/bin/env python3
"""Deploy this repo into a live Windower GearSwap folder.

Default is a dry run: it prints what would change and touches nothing.

    python3 tools/deploy.py <GearSwap folder>            # dry run: list new / changed files
    python3 tools/deploy.py <GearSwap folder> --apply    # copy, after backing up every file it replaces
    python3 tools/deploy.py <GearSwap folder> --apply --prune   # also remove retired files (backed up first)
    deploy.bat (Windows, repo root) pulls from GitHub, shows the dry run, asks, then runs --apply --prune.

Mapping (repo -> Windower):
    src/libs/*            -> addons/GearSwap/libs/*
    src/jobs/*            -> addons/GearSwap/data/*
    src/chars/<Char>/*    -> addons/GearSwap/data/<Char>/*      (User -> data/User)
    addons/<Name>/*       -> addons/<Name>/*                    (eg ClaudeBridge, next to GearSwap)

--apply also:
  * zips every file it is about to overwrite into .deploy-backups/<timestamp>.zip in the repo
    (restore with: python3 tools/deploy.py <GearSwap folder> --restore .deploy-backups/<file>.zip)
  * tags the repo deploy-<timestamp> so you can see exactly what went live
  * appends a line to .deploy-backups/deploy-log.txt (time, commit, file counts)
  * records what it deployed in <GearSwap folder>/gsx-deployed.json (a fingerprint per file). On the next run, a
    live file that no longer matches its fingerprint was edited in the live folder (eg a gear tweak between
    deploys): it is listed as "edited live" and --apply refuses to overwrite it until the edit is in the repo,
    or --overwrite-live is given (the backup is still taken).
  * never deletes anything in the GearSwap folder, except with --prune: files this repo used to deploy and
    has since renamed or retired (RETIRED below) are zipped into the backup, then removed
  * refuses to run with uncommitted changes in src/ or addons/ (the tag would not match what went live);
    --allow-dirty overrides. Without git installed it still deploys, but can't check that or tag.
"""
import argparse
import datetime
import filecmp
import hashlib
import json
import os
import shutil
import subprocess
import sys
import zipfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, 'src')
ADDONS = os.path.join(REPO, 'addons')

# Files earlier versions of this repo deployed that nothing loads any more (paths inside the GearSwap folder).
# --prune backs them up and removes them; otherwise the dry run just lists them.
RETIRED = [
    'libs/Eis-Core.lua',     # renamed GSX-Core.lua (2026-12-13)
    'libs/Eis-Modes.lua',    # renamed GSX-Modes.lua
    'libs/Eis-Ranged.lua',   # renamed GSX-Ranged.lua
]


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


HAVE_GIT = shutil.which('git') is not None


def git(*args):
    if not HAVE_GIT:
        return ''
    r = subprocess.run(['git', '-C', REPO, *args], capture_output=True, text=True)
    return r.stdout.strip()


MANIFEST = 'gsx-deployed.json'   # in the GearSwap folder: what the last deploy put there


def fingerprint(path):
    with open(path, 'rb') as f:
        return hashlib.sha1(f.read()).hexdigest()


def load_manifest(gs):
    try:
        with open(os.path.join(gs, MANIFEST), encoding='utf-8') as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_manifest(gs, commit, files):
    data = {'note': 'Written by the GearSwapX deploy (tools/deploy.py): what it last deployed. Safe to delete.',
            'commit': commit, 'time': datetime.datetime.now().isoformat(timespec='seconds'), 'files': files}
    with open(os.path.join(gs, MANIFEST), 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1, sort_keys=True)


def copy_or_explain(src, dest):
    try:
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        shutil.copyfile(src, dest)
    except PermissionError:
        sys.exit(f'Windows would not let this write {dest}.\n'
                 'Close the game client using that file if it is open, or run deploy.bat as administrator '
                 '(right-click it, Run as administrator).')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('gearswap', help='path to Windower/addons/GearSwap')
    ap.add_argument('--apply', action='store_true', help='actually copy (default is a dry run)')
    ap.add_argument('--restore', metavar='ZIP', help='put back the files saved in a deploy backup zip')
    ap.add_argument('--allow-dirty', action='store_true', help='deploy even with uncommitted changes in src/ or addons/')
    ap.add_argument('--prune', action='store_true', help='with --apply: back up and remove retired files (RETIRED)')
    ap.add_argument('--overwrite-live', action='store_true',
                    help='with --apply: replace files edited in the live folder since the last deploy (backed up first)')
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

    commit = git('log', '-1', '--format=%h %s')
    print(f'repo at {commit}' if commit else 'git not found: deploying the files in this folder as they are '
          '(no commit check, no tag)')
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

    retired = [rel for rel in RETIRED if os.path.isfile(target(gs, rel))]
    # A changed file whose live copy no longer matches what the last deploy put there was edited in place.
    deployed = load_manifest(gs).get('files', {})
    key = lambda rel: rel.replace('\\', '/')
    edited = [rel for _, rel in changed
              if key(rel) in deployed and fingerprint(target(gs, rel)) != deployed[key(rel)]]

    for _, rel in new:
        print(f'  new      {rel}')
    for _, rel in changed:
        if rel in edited:
            print(f'  EDITED   {rel}  (changed in the live folder since the last deploy; the repo copy would replace it)')
        else:
            print(f'  changed  {rel}')
    for rel in retired:
        print(f'  retired  {rel}  (not loaded any more; --prune backs it up and removes it)')
    print(f'{len(new)} new, {len(changed)} changed, {same} unchanged'
          + (f', {len(retired)} retired' if retired else '') + (f', {len(edited)} edited live' if edited else ''))

    if not args.apply:
        print('Dry run: nothing copied. Re-run with --apply to deploy.')
        return
    if edited and not args.overwrite_live:
        sys.exit(f'{len(edited)} file(s) were edited in the live folder since the last deploy (EDITED above). '
                 'Nothing was copied.\nPut those edits into the repo first (or ask Claude to), then deploy again. '
                 'To replace them anyway (they are backed up first): --overwrite-live')
    if not args.prune:
        retired = []
    if not new and not changed and not retired:
        if not deployed:   # first run with fingerprints: record what is live (it matches the repo)
            save_manifest(gs, commit, {key(rel): fingerprint(path) for path, rel in mapping()})
            print(f'Nothing to deploy. Recorded the deployed files in {MANIFEST}.')
        else:
            print('Nothing to deploy.')
        return
    if dirty and not args.allow_dirty:
        sys.exit('Uncommitted changes in src/ or addons/; commit first so the deploy tag matches what goes live '
                 '(or pass --allow-dirty):\n' + dirty)

    stamp = datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    bdir = os.path.join(REPO, '.deploy-backups')
    os.makedirs(bdir, exist_ok=True)
    backup = [rel for _, rel in changed] + retired
    if backup:
        zpath = os.path.join(bdir, f'{stamp}.zip')
        with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED) as z:
            for rel in backup:
                z.write(target(gs, rel), rel)
        print(f'backed up {len(backup)} files to {os.path.relpath(zpath, REPO)}')

    for path, rel in new + changed:
        copy_or_explain(path, target(gs, rel))
    print(f'deployed {len(new) + len(changed)} files')
    removed = 0
    for rel in retired:
        try:
            os.remove(target(gs, rel))
            removed += 1
            print(f'removed retired {rel}')
        except OSError as e:
            print(f'could not remove {rel} ({e.strerror}); it is harmless, nothing loads it')
    # Fingerprints of every mapped file as it now stands live (all match the repo after the copy).
    save_manifest(gs, commit, {key(rel): fingerprint(path) for path, rel in mapping()})

    if HAVE_GIT:
        tag = f'deploy-{stamp}'
        subprocess.run(['git', '-C', REPO, 'tag', tag], check=False)
        print(f'tagged {tag}')
    with open(os.path.join(bdir, 'deploy-log.txt'), 'a', encoding='utf-8') as log:
        log.write(f'{stamp}  {commit or "commit unknown (no git)"}  -> {gs}  '
                  f'{len(new)} new, {len(changed)} changed, {removed} removed\n')


if __name__ == '__main__':
    main()
