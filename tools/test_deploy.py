#!/usr/bin/env python3
"""Tests for tools/deploy.py against a throwaway clone and a fake Windower folder (never the real one)."""
import os, shutil, subprocess, sys, tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
passed = failed = 0


def check(cond, label):
    global passed, failed
    if cond:
        passed += 1
    else:
        failed += 1
        print('FAIL:', label)


def run(clone, *args, env=None):
    r = subprocess.run([sys.executable, os.path.join(clone, 'tools', 'deploy.py'), *args], capture_output=True, text=True,
                       env=env)
    return r.returncode, r.stdout + r.stderr


def zips(clone):
    return sorted(f for f in os.listdir(os.path.join(clone, '.deploy-backups')) if f.endswith('.zip'))


tmp = tempfile.mkdtemp()
try:
    clone = os.path.join(tmp, 'repo')
    subprocess.run(['git', 'clone', '-q', REPO, clone], check=True)
    for k, v in (('user.email', 'test@example.com'), ('user.name', 'test')):
        subprocess.run(['git', '-C', clone, 'config', k, v], check=True)
    # the clone has the last commit; mirror the working src/, addons/ and deploy.py so what's tested is what's
    # about to be committed (renames and removals included)
    for sub in ('src', 'addons'):
        shutil.rmtree(os.path.join(clone, sub), ignore_errors=True)
        shutil.copytree(os.path.join(REPO, sub), os.path.join(clone, sub))
    shutil.copy(os.path.join(REPO, 'tools', 'deploy.py'), os.path.join(clone, 'tools', 'deploy.py'))
    subprocess.run(['git', '-C', clone, 'add', '-A'], check=True)
    subprocess.run(['git', '-C', clone, 'commit', '-qm', 'working tree under test', '--allow-empty'], check=True)

    win = os.path.join(tmp, 'Windower', 'addons')
    gs = os.path.join(win, 'GearSwap')
    os.makedirs(os.path.join(gs, 'libs'))
    open(os.path.join(gs, 'gearswap.lua'), 'w').write('-- fake')
    open(os.path.join(gs, 'libs', 'Sel-Include.lua'), 'w').write('-- old live copy')
    os.makedirs(os.path.join(win, 'Bidder'))
    open(os.path.join(win, 'Bidder', 'bidder.lua'), 'w').write('-- someone else\'s addon')
    open(os.path.join(gs, 'libs', 'Eis-Core.lua'), 'w').write('-- the core under its old name')

    code, out = run(clone, gs)
    check(code == 0 and 'Dry run' in out, 'dry run succeeds')
    check('changed  libs/Sel-Include.lua' in out.replace('\\', '/'), 'dry run lists the changed lib')
    check('new      addons/ClaudeBridge/ClaudeBridge.lua' in out.replace('\\', '/'), 'dry run lists the bridge addon')
    check(not os.path.exists(os.path.join(win, 'ClaudeBridge')), 'dry run copies nothing')
    check('retired  libs/Eis-Core.lua' in out.replace('\\', '/'), 'dry run lists the retired Eis-Core.lua')

    # Uncommitted change: refused.
    with open(os.path.join(clone, 'src', 'libs', 'GSX-Core.lua'), 'a') as f:
        f.write('\n-- uncommitted\n')
    code, out = run(clone, gs, '--apply')
    check(code != 0 and 'Uncommitted changes' in out, 'apply refused with uncommitted changes')
    check(not os.path.exists(os.path.join(win, 'ClaudeBridge')), 'nothing copied when refused')
    subprocess.run(['git', '-C', clone, 'checkout', '-q', '--', 'src'], check=True)

    code, out = run(clone, gs, '--apply')
    check(code == 0 and 'deployed' in out, 'apply succeeds on a clean tree')
    check(os.path.isfile(os.path.join(win, 'ClaudeBridge', 'ClaudeBridge.lua')), 'bridge addon lands next to GearSwap')
    check(os.path.isfile(os.path.join(gs, 'libs', 'GSX-Core.lua')), 'core lands in GearSwap/libs')
    check(open(os.path.join(win, 'Bidder', 'bidder.lua')).read() == "-- someone else's addon", 'other addons untouched')
    check(len(zips(clone)) == 1, 'one backup zip written')
    tags = subprocess.run(['git', '-C', clone, 'tag'], capture_output=True, text=True).stdout
    check('deploy-' in tags, 'deploy tagged')
    log = open(os.path.join(clone, '.deploy-backups', 'deploy-log.txt')).read()
    check(log.count('\n') == 1 and 'changed' in log, 'deploy logged')
    check(os.path.isfile(os.path.join(gs, 'libs', 'Eis-Core.lua')), 'retired file kept without --prune')
    first_zip = zips(clone)[0]

    code, out = run(clone, gs)
    check('0 new, 0 changed' in out, 'second dry run: everything matches')

    import time; time.sleep(1.1)   # backup zips are named by the second
    code, out = run(clone, gs, '--apply', '--prune')
    check(code == 0 and not os.path.exists(os.path.join(gs, 'libs', 'Eis-Core.lua')), '--prune removes the retired file')
    import zipfile
    with zipfile.ZipFile(os.path.join(clone, '.deploy-backups', zips(clone)[-1])) as z:
        check('libs/Eis-Core.lua' in [n.replace('\\', '/') for n in z.namelist()], 'the removed file is in the backup zip')

    # A file edited in the live folder after a deploy (a gear tweak in place) is flagged and never overwritten
    # silently; --overwrite-live replaces it after backing it up.
    check(os.path.isfile(os.path.join(gs, 'gsx-deployed.json')), 'deploy records fingerprints in the GearSwap folder')
    gear = os.path.join(gs, 'data', 'User', 'User-Globals.lua')
    with open(gear, 'a') as f:
        f.write('\n-- my live tweak\n')
    code, out = run(clone, gs)
    check(code == 0 and 'EDITED   data/User/User-Globals.lua' in out.replace('\\', '/') and '1 edited live' in out,
          'dry run flags the file edited live')
    code, out = run(clone, gs, '--apply')
    check(code != 0 and 'edited in the live folder' in out and 'my live tweak' in open(gear).read(),
          'apply refuses and leaves the live edit alone')

    # No git on the PC (deploy.bat on a fresh Windows machine): still deploys, says it can't check or tag.
    time.sleep(1.1)
    code, out = run(clone, gs, '--apply', '--overwrite-live', env={'PATH': '', 'SYSTEMROOT': os.environ.get('SYSTEMROOT', '')})
    check(code == 0 and 'git not found' in out and 'deployed 1 files' in out, 'deploys without git')
    check('tagged' not in out, 'no tag without git')
    check('my live tweak' not in open(gear).read(), '--overwrite-live replaces the live edit')
    with zipfile.ZipFile(os.path.join(clone, '.deploy-backups', zips(clone)[-1])) as z:
        check(any('User-Globals' in n for n in z.namelist()), 'the overwritten live edit is in the backup zip')
    code, out = run(clone, gs)
    check('0 new, 0 changed' in out and 'EDITED' not in out, 'after overwrite, the live folder matches again')
    log = open(os.path.join(clone, '.deploy-backups', 'deploy-log.txt')).read().splitlines()
    check(log[1].endswith('1 removed') and log[-1].endswith('0 removed'), 'deploy log counts actual removals')

    code, out = run(clone, gs, '--restore', os.path.join(clone, '.deploy-backups', first_zip))
    check(code == 0 and open(os.path.join(gs, 'libs', 'Sel-Include.lua')).read() == '-- old live copy', 'restore puts the old file back')
finally:
    shutil.rmtree(tmp, ignore_errors=True)

print(f'---- deploy: {passed} passed, {failed} failed')
sys.exit(1 if failed else 0)
