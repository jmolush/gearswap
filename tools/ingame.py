#!/usr/bin/env python3
"""Claude's side of ClaudeBridge: send a command to a character's in-game mailbox and read the result.

  ingame.py status                              who is online, bridge on/off, job, zone
  ingame.py send <who> "<command>" [--capture N] [--shot] [--timeout S]
        <who> = a character name or prefix (eisen), 'all' (every character with a mailbox) or 'online'
  ingame.py screenshot                          path of the newest screenshot
  ingame.py registry                            every addon command the bridge accepts (addons/ClaudeBridge/registry.json)
  ingame.py cmd <who> <id> [name=value ...]     build a registry command exactly and send it, eg
        ingame.py cmd eisen findall.search terms="beastmen's medal"
  ingame.py ah <who> buy "<item>" <0|1> <price> [--max G --step G --count N --every S] [--confirm]
        an auction house order: without --confirm it only prints the order to show the user
  ingame.py ah <who> status | stop

Default mailbox root: ~/mnt/Windower/addons/ClaudeBridge/mail (alacrious, via the device shell).
Override with CB_MAIL=<path>. The addon enforces the allowlist; this tool only writes and reads files.
"""
import argparse, glob, json, os, re, shlex, sys, time

MAIL = os.environ.get('CB_MAIL', os.path.expanduser('~/mnt/Windower/addons/ClaudeBridge/mail'))
SHOTS = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(MAIL.rstrip('/')))), 'screenshots')
FRESH = 15  # seconds: a heartbeat newer than this means the character is online
REGISTRY = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'addons', 'ClaudeBridge', 'registry.json')


def load_registry():
    with open(REGISTRY, encoding='utf-8') as f:
        return json.load(f)


def check_arg(name, spec, value):
    """The same checks as the addon (it also checks item names against the game's item list)."""
    t = spec['type']
    if t == 'int':
        if not re.fullmatch(r'\d+', value):
            return f'{name} must be a whole number'
        n = int(value)
        if n < spec.get('min', n) or n > spec.get('max', n):
            return f"{name} must be between {spec.get('min')} and {spec.get('max')}"
    elif t == 'enum':
        if value.lower() not in spec['values']:
            return f"{name} must be one of {', '.join(spec['values'])}"
    elif t == 'text':
        if not value or len(value) > spec.get('max', 40):
            return f'{name} is empty or too long'
        if not re.fullmatch(r"[A-Za-z0-9\s'.+*()&,!/]+", value):
            return f'{name} has characters that are not allowed'
        if any(w.startswith('-') for w in value.split()):
            return f'{name} may not have a word starting with -'
    elif t == 'pattern':
        lua = spec['pattern'].replace('%a', '[A-Za-z]').replace('%d', '[0-9]')
        if not re.fullmatch(lua.strip('^$'), value):
            return f"{name} must look like {spec.get('example', spec['pattern'])}"
    elif t == 'item':
        if not value or '"' in value:
            return f'{name} must be an item name'
    return None


def build(entry_id, values):
    """The exact command text for a registry entry, or exit with what's wrong."""
    reg = load_registry()
    entry = next((e for e in reg['commands'] if e['id'] == entry_id), None)
    if not entry:
        sys.exit(f'no registry entry {entry_id} (ingame.py registry lists them)')
    out = []
    for tok in entry['words']:
        m = re.fullmatch(r'\{(\w+)(\.\.\.)?\}', tok)
        if not m:
            out.append(tok)
            continue
        name = m.group(1)
        if name not in values:
            sys.exit(f'{entry_id} needs {name}=')
        problem = check_arg(name, entry['args'][name], values[name])
        if problem:
            sys.exit(problem)
        v = values[name]
        out.append(f'"{v}"' if (' ' in v and not m.group(2)) else v)
    extra = set(values) - {re.fullmatch(r'\{(\w+)(\.\.\.)?\}', t).group(1) for t in entry['words'] if t.startswith('{')}
    if extra:
        sys.exit(f"{entry_id} takes no {', '.join(sorted(extra))}")
    return ' '.join(out), entry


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
    sub.add_parser('registry')
    c = sub.add_parser('cmd')
    c.add_argument('who'); c.add_argument('id'); c.add_argument('values', nargs='*')
    c.add_argument('--capture', type=int); c.add_argument('--shot', action='store_true'); c.add_argument('--timeout', type=int)
    h = sub.add_parser('ah')
    h.add_argument('who'); h.add_argument('verb', choices=['buy', 'status', 'stop'])
    h.add_argument('item', nargs='?'); h.add_argument('stack', nargs='?', choices=['0', '1']); h.add_argument('price', nargs='?', type=int)
    h.add_argument('--max', type=int); h.add_argument('--step', type=int); h.add_argument('--count', type=int)
    h.add_argument('--every', type=int); h.add_argument('--confirm', action='store_true')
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
    elif a.op == 'registry':
        reg = load_registry()
        for e in reg['commands']:
            print(f"{e['id']:22s} {e['tier']:3s} {' '.join(e['words'])[:70]}")
            print(f"{'':27s}{e['help']}")
    elif a.op == 'cmd':
        values = {}
        for kv in a.values:
            k, _, v = kv.partition('=')
            if not _:
                sys.exit(f'expected name=value, got {kv!r}')
            values[k] = v
        command, entry = build(a.id, values)
        print(f'-> {command}   (tier {entry["tier"]})')
        for n in resolve(a.who):
            r = send(n, command, a.capture, a.shot, a.timeout)
            print(f'== {n}: {r.get("status")}' + (f' ({r.get("reason")})' if r.get('reason') else ''))
            for line in r.get('chat') or []:
                if line:
                    print('   chat:', line)
    elif a.op == 'ah':
        if a.verb in ('status', 'stop'):
            for n in resolve(a.who):
                r = send(n, f'@ah {a.verb}')
                print(f'== {n}: {r.get("status")}' + (f' ({r.get("reason")})' if r.get('reason') else ''))
                print('   order:', json.dumps(r.get('order')))
            return
        if not (a.item and a.stack and a.price):
            sys.exit('ah buy needs "<item>" <0|1> <price>')
        problem = check_arg('item', {'type': 'item'}, a.item) or check_arg('price', {'type': 'int', 'min': 1, 'max': 999999999}, str(a.price))
        if problem:
            sys.exit(problem)
        top = a.max or a.price
        if top < a.price or (top > a.price and not a.step):
            sys.exit('--max must be at least the price, and a higher --max needs --step')
        every = max(a.every or 5, 5)
        opts = ''.join(f' {k}={v}' for k, v in (('max', a.max), ('step', a.step), ('count', a.count), ('every', every)) if v)
        order = f'@ah buy "{a.item}" {a.stack} {a.price}{opts}'
        what = 'stack' if a.stack == '1' else 'single'
        print(f'Order: {a.item} ({what}) at {a.price:,} gil' + (f', raising by {a.step:,} up to {top:,}' if top > a.price else '')
              + f", up to {a.count or 'as many as sell'}, one bid every {every} s.")
        print('Stops on the first bid that does not buy at the top price, when gil runs short, inventory is full,')
        print('on zoning, or //cb stop. Needs //cb ah on in game.')
        print(f'-> {order}')
        if not a.confirm:
            print('Not sent: show this to the user and rerun with --confirm once they say yes.')
            return
        targets = resolve(a.who)
        if len(targets) != 1:
            sys.exit('an order goes to exactly one character')
        r = send(targets[0], order)
        print(f'== {targets[0]}: {r.get("status")}' + (f' ({r.get("reason")})' if r.get('reason') else ''))
        print('   order:', json.dumps(r.get('order')))
    elif a.op == 'screenshot':
        files = sorted(glob.glob(os.path.join(SHOTS, '*.png')) + glob.glob(os.path.join(SHOTS, '*.jpg')), key=os.path.getmtime)
        print(files[-1] if files else f'no screenshots in {SHOTS}')


if __name__ == '__main__':
    main()
