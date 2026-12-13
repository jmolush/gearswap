#!/usr/bin/env python3
"""Golden snapshots of what every character x job loads: keybinds (in order), modes, and every gear set.

  snapshot.py write <report_dir> <snap_dir>    regenerate tests/snapshots from a run_all report directory
  snapshot.py check <report_dir> <snap_dir>    exit 1 and show the differences if anything changed

Snapshots are plain text so a gear, bind or mode change is readable in `git diff`. They are committed: an
intended change is accepted with `tools/check.sh --update`, an unintended one fails the check.
"""
import difflib, json, os, sys


def render(report):
    out = [f"# {report.get('char', '?')} {report.get('job', '?')}", '', '[binds]  (in order: the last bind of a key wins)']
    out += list(report.get('binds', []))
    out += ['', '[modes]']
    for s in sorted(report.get('states', []), key=lambda s: s['name']):
        opts = ', '.join(str(o) for o in s.get('options', []))
        out.append(f"{s['name']} = {s.get('value')}" + (f"   [{opts}]" if opts else ''))
    out += ['', '[sets]']
    for st in sorted(report.get('sets', []), key=lambda s: s['path']):
        if st['items']:
            out.append(f"{st['path']}: " + ', '.join(sorted(st['items'])))
    out.append('')
    return '\n'.join(out)


def load(report_dir):
    snaps = {}
    for f in sorted(os.listdir(report_dir)):
        if f.endswith('.json'):
            with open(os.path.join(report_dir, f)) as fh:
                r = json.load(fh)
            if r.get('errors'):
                print(f'{f}: {len(r["errors"])} load errors (fix these first)')
            snaps[f[:-5] + '.txt'] = render(r)
    return snaps


def main():
    if len(sys.argv) != 4 or sys.argv[1] not in ('write', 'check'):
        sys.exit(__doc__)
    op, report_dir, snap_dir = sys.argv[1:]
    snaps = load(report_dir)
    if op == 'write':
        os.makedirs(snap_dir, exist_ok=True)
        for name, text in snaps.items():
            with open(os.path.join(snap_dir, name), 'w', newline='\n') as fh:
                fh.write(text)
        print(f'wrote {len(snaps)} snapshots to {snap_dir}')
        return
    changed = 0
    existing = set(os.listdir(snap_dir)) if os.path.isdir(snap_dir) else set()
    for name, text in snaps.items():
        path = os.path.join(snap_dir, name)
        old = open(path).read() if name in existing else ''
        if old != text:
            changed += 1
            diff = list(difflib.unified_diff(old.splitlines(), text.splitlines(), name + ' (committed)', name + ' (now)', lineterm='', n=0))
            print('\n'.join(diff[:40]) + (f'\n... {len(diff) - 40} more lines' if len(diff) > 40 else ''))
    for name in sorted(existing - set(snaps)):
        changed += 1
        print(f'{name}: snapshot exists but nothing was loaded for it')
    print(f'---- snapshots: {len(snaps) - changed} unchanged, {changed} changed')
    sys.exit(1 if changed else 0)


if __name__ == '__main__':
    main()
