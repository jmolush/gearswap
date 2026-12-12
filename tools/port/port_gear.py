#!/usr/bin/env python3
"""Port character gear files onto Selindrile HEAD (919ed7d, 2026-12-06) conventions.

Every change here is mechanical and keeps your gear exactly as it was. Run from the repo root:
    python3 tools/port/port_gear.py            # edits src/chars/* in place, prints a change log

What it does (per character, per job):
  1. user_job_setup()         -> character_user_job_setup()   (new hook name; old one still works)
  2. COR  item_name_to_id()   -> get_item_id_by_name()        (old helper removed: lockstyle would error)
  3. COR  CastingMode adds 'Fodder' so the existing sets.precast.CorsairShot.Damage is reachable
  4. MNK  sets.FootworkWS     -> sets.buff.FootworkWS         (renamed upstream)
  5. BST  sets.RewardAxesDW   -> sets.precast.JA.Reward.DW    (renamed upstream); sets.RewardAxe dropped
  6. sets.buff.Sleep          -> commented out (retired; the library now auto-equips Vim Torque /
                                 Frenzy Sallet / Berserker's Torque / Sacrifice Torque when slept)
  7. Keybinds to modes that changed or never existed:
       toggle AutoRuneMode -> cycle AutoRuneMode (now Off/Runes/Full)
       DNC cycle altstep   -> cycle CycleStep ;  toggle usealtstep -> set MainStep Cycle Step
       SMN cycle MagicBurst -> cycle MagicBurstMode
  8. Empty placeholders for job-specific sets the new logic reads, in a marked block at the end of
     init_gear_sets(). Empty sets change nothing until you put gear in them.
"""
import os
import re

ROOT = 'src/chars'
CHARS = ['Eisenzahn', 'Regelinda', 'Domitius']

PLACEHOLDERS = {
    'Cor': ['sets.precast.CorsairRoll.Recast = {}  -- RollMode Recast: roll gear when you want fast recast',
            'sets.precast.CorsairRoll.Weak = {}    -- RollMode Weak: minimal roll gear',
            'sets.TrueShot = {}                    -- worn when the target is in the True Shot sweet spot (TrueShotMode)'],
    'Rng': ['sets.TrueShot = {}                    -- worn when the target is in the True Shot sweet spot (TrueShotMode)'],
    'Sch': ["sets.buff['Focalization'] = {}        -- Focalization active on black magic"],
    'Rdm': ['sets.buff.Stymie = {}                 -- Stymie active'],
    'Sam': ['sets.buff.Seigan = {}                 -- Seigan without Third Eye (melee and Seigan/Counter defense)'],
    'Run': ['sets.precast.FC.Inspiration = {}      -- fast cast while Inspiration is up'],
    'Brd': ['sets.midcast.Pianissimo = {}          -- Pianissimo songs'],
}

log = []


def note(path, what):
    log.append(f'{os.path.relpath(path, ROOT)}: {what}')


def insert_placeholders(text, lines, path):
    m = re.search(r'^function init_gear_sets\(\)', text, re.M)
    if not m:
        note(path, 'WARNING no init_gear_sets() found, placeholders skipped')
        return text
    end = re.search(r'^end\b', text[m.end():], re.M)
    pos = m.end() + end.start()
    block = ('\n\t-- New in Selindrile 2026 (added by the port). Empty until you add gear; safe to leave empty.\n'
             + ''.join('\t' + l + '\n' for l in lines))
    note(path, 'added placeholders: ' + ', '.join(l.split(' =')[0] for l in lines))
    return text[:pos] + block + text[pos:]


for char in CHARS:
    for name in sorted(os.listdir(os.path.join(ROOT, char))):
        m = re.match(re.escape(char) + r'_(\w+)_Gear\.lua$', name)
        if not m:
            continue
        job = m.group(1)
        path = os.path.join(ROOT, char, name)
        raw = open(path, 'rb').read()
        text = raw.decode('latin-1')
        orig = text

        n = len(re.findall(r'^function user_job_setup\(\)', text, re.M))
        text = re.sub(r'^function user_job_setup\(\)', 'function character_user_job_setup()', text, flags=re.M)
        if n:
            note(path, 'hook renamed to character_user_job_setup()')

        if job == 'Cor':
            k = text.count('item_name_to_id(')
            text = text.replace('item_name_to_id(', 'get_item_id_by_name(')
            if k:
                note(path, f'lockstyle: item_name_to_id -> get_item_id_by_name ({k} calls)')
            new = re.sub(r"state\.CastingMode:options\('Normal', 'Resistant'\)",
                         "state.CastingMode:options('Normal', 'Resistant', 'Fodder')", text)
            if new != text:
                note(path, "CastingMode += 'Fodder' (unlocks sets.precast.CorsairShot.Damage)")
                text = new

        if job == 'Mnk' and 'sets.FootworkWS' in text:
            text = text.replace('sets.FootworkWS', 'sets.buff.FootworkWS')
            note(path, 'sets.FootworkWS -> sets.buff.FootworkWS')

        if job == 'Bst':
            if re.search(r'^\s*sets\.RewardAxe = \{\}\s*\n', text, re.M):
                text = re.sub(r'^\s*sets\.RewardAxe = \{\}\s*\n', '', text, flags=re.M)
                note(path, 'dropped empty sets.RewardAxe (no longer used)')
            if 'sets.RewardAxesDW' in text:
                text = text.replace('sets.RewardAxesDW', 'sets.precast.JA.Reward.DW')
                note(path, 'sets.RewardAxesDW -> sets.precast.JA.Reward.DW')

        def sleep_sub(mm):
            note(path, f'retired {mm.group(2).strip()}')
            return (mm.group(1) + '-- Retired upstream: the library auto-equips wake-up gear when slept.\n'
                    + mm.group(1) + '-- ' + mm.group(2))
        text = re.sub(r'^([ \t]*)(sets\.buff\.Sleep = \{[^\n]*\}[^\n]*)$', sleep_sub, text, flags=re.M)

        for old, new_, why in [
            (r"gs c toggle AutoRuneMode", 'gs c cycle AutoRuneMode', 'bind: toggle AutoRuneMode -> cycle (Off/Runes/Full)'),
            (r"gs c cycle altstep", 'gs c cycle CycleStep', 'bind: cycle altstep -> cycle CycleStep'),
            (r"gs c toggle usealtstep", 'gs c set MainStep Cycle Step', 'bind: toggle usealtstep -> set MainStep Cycle Step'),
            (r"gs c cycle MagicBurst'", "gs c cycle MagicBurstMode'", 'bind: cycle MagicBurst -> cycle MagicBurstMode'),
        ]:
            if old in text:
                text = text.replace(old, new_)
                note(path, why)

        if job in PLACEHOLDERS:
            text = insert_placeholders(text, PLACEHOLDERS[job], path)

        if text != orig:
            if orig.count('\r\n') > orig.count('\n') // 2:      # keep the file's own CRLF line endings
                text = text.replace('\r\n', '\n').replace('\n', '\r\n')
            with open(path, 'wb') as f:
                f.write(text.encode('latin-1'))

print('\n'.join(log))
