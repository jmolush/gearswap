#!/usr/bin/env python3
"""Claude's side of ClaudeBridge: send a command to a character's in-game mailbox and read the result.

  ingame.py status                              who is online, bridge on/off, job, zone
  ingame.py send <who> "<command>" [--capture N] [--shot] [--timeout S]
        <who> = a character name or prefix (eisen), 'all' (every character with a mailbox) or 'online'
  ingame.py screenshot                          path of the newest screenshot

Default mailbox root: ~/mnt/Windower/addons/ClaudeBridge/mail (alacrious, via the device shell).
Override with CB_MAIL=<path>. The addon enforces the allowlist; this tool only writes and reads files.
"""
import argparse, glob, json, os, sys, time

MAIL = os.environ.get('CB_MAIL', os.path.expanduser('~/mnt/Windower/addons/ClaudeBridge/mail'))
SHOTS = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(MAIL.rstrip('/')))), 'screenshots')
FRESH = 15  # seconds: a heartbeat newer than this means the character is online


def characters():
    return sorted(d for d in os.listdir(MAIL) if os.path.isdir(os.path.join(MAIL, d))) if os.path.isdir(MAIL) else []


def status_of(name):
    try:
        with open(os.path.join(MAIL, name, 'status.json')) as f:
            s = json.load(f)
        s['age'] = time.time() - s.get('time', 0)
        s['online'] = s['age'] < FRESH
        return s
    except (OSError, ValueError):
        return {'name': name, 'online': False, 'age': None}


def resolve(who):
    names = characters()
    if who.lower() == 'all':
        return names
    if who.lower() == 'online':
        return [n for n in names if status_of(n)['online']]
    hits = [n for n in names if n.lower().startswith(who.lower())]
    if len(hits) != 1:
        sys.exit(f'no single character matches {who!r} (known: {", ".join(names) or "none yet"})')
    return hits


def send(name, command, capture=None, shot=False, timeout=None):
    inbox, outbox = os.path.join(MAIL, name, 'in'), os.path.join(MAIL, name, 'out')
    os.makedirs(inbox, exist_ok=True)
    seq = int(time.time() * 1000)
    opts = ' '.join(x for x in [f'capture={capture}' if capture else '', 'shot=1' if shot else ''] if x)
    tmp = os.path.join(inbox, f'{seq}.tmp')
    with open(tmp, 'w', newline='\n') as f:
        f.write(command + ('\n' + opts if opts else '') + '\n')
    os.replace(tmp, os.path.join(inbox, f'{seq}.cmd'))
    wait = timeout or ((capture or 3) + 10)
    target = os.path.join(outbox, f'{seq}.json')
    end = time.time() + wait
    while time.time() < end:
        if os.path.exists(target):
            time.sleep(0.2)
            with open(target) as f:
                return json.load(f)
        time.sleep(0.25)
    pending = os.path.exists(os.path.join(inbox, f'{seq}.cmd'))
    return {'status': 'timeout', 'cmd': command,
            'reason': 'not picked up: is the character online with ClaudeBridge loaded?' if pending
            else 'picked up but no result yet'}


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest='op', required=True)
    sub.add_parser('status')
    s = sub.add_parser('send')
    s.add_argument('who'); s.add_argument('command')
    s.add_argument('--capture', type=int); s.add_argument('--shot', action='store_true'); s.add_argument('--timeout', type=int)
    sub.add_parser('screenshot')
    a = ap.parse_args()

    if a.op == 'status':
        names = characters()
        if not names:
            print('no mailboxes yet: load ClaudeBridge in game (//lua load ClaudeBridge)')
        for n in names:
            st = status_of(n)
            age = 'never' if st['age'] is None else f"{int(st['age'])}s ago"
            print(f"{n:12s} {'ONLINE ' if st['online'] else 'offline'} bridge={'on' if st.get('enabled') else 'off'} "
                  f"automation={'on' if st.get('automation') else 'off'} job={st.get('job')} zone={st.get('zone')} (heartbeat {age})")
    elif a.op == 'send':
        for n in resolve(a.who):
            r = send(n, a.command, a.capture, a.shot, a.timeout)
            print(f'== {n}: {r.get("status")}' + (f' ({r.get("reason")})' if r.get('reason') else '') + (f' tier {r["tier"]}' if r.get('tier') else ''))
            for line in r.get('chat') or []:
                if line:
                    print('   chat:', line)
            snap = r.get('snapshot')
            if snap:
                print('   now:', snap.get('job'), '|', snap.get('zone'))
                eq = snap.get('equipment') or {}
                if eq:
                    print('   gear:', ', '.join(f'{k}={v}' for k, v in eq.items() if v != 'empty'))
    elif a.op == 'screenshot':
        files = sorted(glob.glob(os.path.join(SHOTS, '*.png')) + glob.glob(os.path.join(SHOTS, '*.jpg')), key=os.path.getmtime)
        print(files[-1] if files else f'no screenshots in {SHOTS}')


if __name__ == '__main__':
    main()
