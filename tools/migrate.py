#!/usr/bin/env python3
"""Apply structure changes to every character's files, the same way, every time.

When a feature changes what a gear file must look like, the change is written once as a migration in
tools/migrations/ and applied to every character (and to any character added later from an older copy).

    python tools/migrate.py             dry run: which files each migration would change
    python tools/migrate.py --apply     rewrite those files
    python tools/migrate.py --check     exit 1 if any file still needs a migration (tools/check.sh runs this)
    python tools/migrate.py --chars Regelinda,Domitius   only these characters

A migration is tools/migrations/mNNN_<what>.py with:
    FILES = '*.lua'                       glob for the file names it looks at, under src/chars/<Char>/
    def migrate(text, path): -> text      return the new text (or the same text if nothing to do)
It must be idempotent: running it on its own output changes nothing (tools/test_tools.py checks this on
every current character file). Migrations run in file-name order.
"""
import argparse
import fnmatch
import importlib.util
import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(REPO, 'src', 'chars')
MIGRATIONS = os.path.join(REPO, 'tools', 'migrations')


def load_migrations():
    out = []
    for name in sorted(os.listdir(MIGRATIONS)):
        if name.startswith('m') and name.endswith('.py'):
            spec = importlib.util.spec_from_file_location(name[:-3], os.path.join(MIGRATIONS, name))
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            out.append((name[:-3], mod))
    return out


def char_files(chars=None):
    for char in sorted(os.listdir(CHARS)):
        cdir = os.path.join(CHARS, char)
        if not os.path.isdir(cdir) or (chars and char.lower() not in chars):
            continue
        for root, _, files in os.walk(cdir):
            for f in sorted(files):
                yield os.path.join(root, f)


def read(path):
    with open(path, 'rb') as f:
        return f.read().decode('utf-8', errors='surrogateescape')


def write(path, text):
    with open(path, 'wb') as f:
        f.write(text.encode('utf-8', errors='surrogateescape'))


def plan(migrations, chars=None):
    """[(path, new_text, [migration names that changed it])] for every file a migration would change."""
    out = []
    for path in char_files(chars):
        name = os.path.basename(path)
        text = new = read(path)
        applied = []
        for mname, mod in migrations:
            if fnmatch.fnmatch(name, getattr(mod, 'FILES', '*')):
                after = mod.migrate(new, path)
                if after != new:
                    applied.append(mname)
                    new = after
        if new != text:
            out.append((path, new, applied))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--apply', action='store_true', help='rewrite the files')
    ap.add_argument('--check', action='store_true', help='exit 1 if any file still needs a migration')
    ap.add_argument('--chars', help='comma-separated character names (default: all, including User)')
    args = ap.parse_args()
    chars = {c.strip().lower() for c in args.chars.split(',')} if args.chars else None
    migrations = load_migrations()
    todo = plan(migrations, chars)
    for path, _, applied in todo:
        print(f'  {os.path.relpath(path, REPO)}: {", ".join(applied)}')
    if args.apply:
        for path, new, _ in todo:
            write(path, new)
        print(f'---- migrations: {len(migrations)} known, {len(todo)} files rewritten')
        return
    print(f'---- migrations: {len(migrations)} known, {len(todo)} files need one')
    if args.check and todo:
        print('Run: python tools/migrate.py --apply')
        sys.exit(1)
    if todo and not args.check:
        print('Dry run: nothing changed. Re-run with --apply.')


if __name__ == '__main__':
    main()
