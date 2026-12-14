#!/usr/bin/env python3
"""Tests for tools/char.py and tools/migrate.py on a throwaway copy of the repo (never the real src/chars)."""
import importlib.util, os, shutil, subprocess, sys, tempfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
passed = failed = 0


def check(cond, label):
    global passed, failed
    if cond:
        passed += 1
    else:
        failed += 1
        print('FAIL:', label)


def run(root, tool, *args):
    r = subprocess.run([sys.executable, os.path.join(root, 'tools', tool), *args], capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr


# Every migration is idempotent on every current character file: running it on its own output changes nothing.
mdir = os.path.join(REPO, 'tools', 'migrations')
for name in sorted(os.listdir(mdir)):
    if not (name.startswith('m') and name.endswith('.py')):
        continue
    spec = importlib.util.spec_from_file_location(name[:-3], os.path.join(mdir, name))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    stable = True
    for root, _, files in os.walk(os.path.join(REPO, 'src', 'chars')):
        for f in files:
            path = os.path.join(root, f)
            text = open(path, 'rb').read().decode('utf-8', errors='surrogateescape')
            once = mod.migrate(text, path)
            if mod.migrate(once, path) != once:
                stable = False
    check(stable, f'{name} is idempotent on every character file')

# m003: a bind the job file has is removed from a gear file; a bind changed for one character stays.
spec = importlib.util.spec_from_file_location('m003', os.path.join(mdir, 'm003_binds_to_jobs.py'))
m003 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m003)
old_gear = """function character_user_job_setup()
	state.OffenseMode:options('Normal', 'Acc')

	-- Additional local binds
	send_command('bind ^` gs c cycle ElementalMode')
	send_command('bind !` gs c scholar power')
	send_command('bind ^f12 gs c my own thing')

	select_default_macro_book()
end
"""
new_gear = m003.migrate(old_gear, '/x/src/chars/Someone/Someone_Sch_Gear.lua')
check("ElementalMode" not in new_gear and "scholar power" not in new_gear, 'm003 removes binds the job file has')
check("bind ^f12 gs c my own thing" in new_gear and '-- Additional local binds' in new_gear,
      'm003 keeps a character-specific bind and its heading')
only_job = old_gear.replace("\tsend_command('bind ^f12 gs c my own thing')\n", '')
cleaned = m003.migrate(only_job, '/x/src/chars/Someone/Someone_Sch_Gear.lua')
check('-- Additional local binds' not in cleaned and '\n\n\n' not in cleaned and 'select_default_macro_book()' in cleaned,
      'm003 drops the empty heading and the blank lines left behind')

tmp = tempfile.mkdtemp()
try:
    root = os.path.join(tmp, 'repo')
    for sub in ('src', 'tools'):
        shutil.copytree(os.path.join(REPO, sub), os.path.join(root, sub), ignore=shutil.ignore_patterns('__pycache__'))
    chars = os.path.join(root, 'src', 'chars')

    code, out = run(root, 'char.py', 'list')
    check(code == 0 and 'Eisenzahn' in out and 'Alacrious' in out, 'list shows geared characters and alts')

    # new: copy two jobs from Regelinda to a new character
    code, out = run(root, 'char.py', 'new', 'Testchar', '--from', 'Regelinda', '--jobs', 'COR,sch')
    files = sorted(os.listdir(os.path.join(chars, 'Testchar'))) if code == 0 else []
    check(code == 0, 'new succeeds')
    check('Testchar_Cor_Gear.lua' in files and 'Testchar_Sch_Gear.lua' in files, 'gear files renamed for the new character')
    check(not any(f.endswith('_Gear.lua') and '_Cor_' not in f and '_Sch_' not in f for f in files), '--jobs copies only those jobs')
    check('Testchar-Globals.lua' in files and 'Testchar-Items.lua' in files, 'globals and items copied and renamed')
    same = open(os.path.join(chars, 'Regelinda', 'Regelinda_Cor_Gear.lua'), 'rb').read() == \
        open(os.path.join(chars, 'Testchar', 'Testchar_Cor_Gear.lua'), 'rb').read()
    check(same, 'gear content copied byte for byte (no name inside)')

    code, out = run(root, 'char.py', 'new', 'Testchar', '--from', 'Regelinda')
    check(code != 0 and 'already exists' in out, 'new refuses an existing character')
    code, out = run(root, 'char.py', 'new', 'x1', '--from', 'Regelinda')
    check(code != 0 and 'not a character name' in out, 'new refuses a bad name')
    code, out = run(root, 'char.py', 'new', 'Other', '--from', 'Nobody')
    check(code != 0 and 'no character folder' in out, 'new refuses an unknown source')

    # a mention of the old name inside a file is replaced on copy and reported
    with open(os.path.join(chars, 'Testchar', 'Testchar-Globals.lua'), 'a') as f:
        f.write('\n-- Testchar keeps its own lockstyle\n')
    code, out = run(root, 'char.py', 'rename', 'Testchar', 'Renamed')
    rdir = os.path.join(chars, 'Renamed')
    check(code == 0 and os.path.isdir(rdir) and not os.path.exists(os.path.join(chars, 'Testchar')), 'rename moves the folder')
    check(os.path.isfile(os.path.join(rdir, 'Renamed_Cor_Gear.lua')), 'rename renames gear files')
    check('Renamed keeps' in open(os.path.join(rdir, 'Renamed-Globals.lua')).read(), 'rename replaces mentions inside files')
    check('settings' in out, 'rename explains saved settings in Windower')

    # alt: listed, refused for a geared character, removed from the list when it gets gear
    code, out = run(root, 'char.py', 'alt', 'Newalt')
    roster = open(os.path.join(root, 'tools', 'characters.txt')).read()
    check(code == 0 and 'alt Newalt' in roster, 'alt is recorded')
    code, out = run(root, 'char.py', 'alt', 'Renamed')
    check(code != 0 and 'has a gear folder' in out, 'alt refused for a geared character')
    code, out = run(root, 'char.py', 'new', 'Newalt', '--from', 'Domitius', '--jobs', 'BRD')
    roster = open(os.path.join(root, 'tools', 'characters.txt')).read()
    check(code == 0 and 'alt Newalt' not in roster and 'alt Alacrious' in roster, 'an alt that gets gear leaves the alt list')

    # migrations: an old include in a character file is found by --check and fixed by --apply
    code, out = run(root, 'migrate.py', '--check')
    check(code == 0 and '0 files need one' in out, 'migrate --check passes on the repo')
    gpath = os.path.join(rdir, 'Renamed-Globals.lua')
    with open(gpath, 'a') as f:
        f.write("\ninclude('Eis-Core.lua')\n")
    code, out = run(root, 'migrate.py', '--check')
    check(code != 0 and 'm001_gsx_names' in out, 'migrate --check finds a character file that needs a migration')
    code, out = run(root, 'migrate.py')
    check("include('Eis-Core.lua')" in open(gpath).read(), 'dry run changes nothing')
    code, out = run(root, 'migrate.py', '--apply')
    text = open(gpath).read()
    check(code == 0 and "include('GSX-Core.lua')" in text and 'Eis-Core' not in text, 'migrate --apply fixes it')
    code, out = run(root, 'migrate.py', '--check')
    check(code == 0, 'migrate --check passes after --apply')

    # lint: a character name in shared code fails; the escape comment allows it
    lint = os.path.join(root, 'tools', 'sim', 'lint.py')
    job = os.path.join(root, 'src', 'jobs', 'WAR.lua')
    with open(job, 'a') as f:
        f.write("\nif player.name == 'Regelinda' then end\n")
    r = subprocess.run([sys.executable, lint], capture_output=True, text=True)
    check(r.returncode != 0 and 'names character Regelinda' in r.stdout, 'lint fails on a character name in a job file')
    with open(job, 'a') as f:
        f.write("-- the alt Santaria  lint: names ok\n")
    r = subprocess.run([sys.executable, lint], capture_output=True, text=True)
    check('Santaria' not in r.stdout, 'lint: names ok allows a line')
finally:
    shutil.rmtree(tmp, ignore_errors=True)

print(f'---- tools: {passed} passed, {failed} failed')
sys.exit(1 if failed else 0)
