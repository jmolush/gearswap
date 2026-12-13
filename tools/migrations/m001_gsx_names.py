"""Character files load the GSX modules, not the Eis-* names they had before 2026-12-13.

The shared modules were renamed Eis-Core/Modes/Ranged -> GSX-Core/Modes/Ranged (GearSwapX) so no shared file
is named after a character. Any character file still pointing at the old names (an old copy, an export) is fixed.
"""
import re

FILES = '*.lua'   # every Lua file under src/chars (gear, globals, items, User-Globals)
OLD = re.compile(r'\bEis-(Core|Modes|Ranged)\.lua\b')


def migrate(text, path):
    return OLD.sub(r'GSX-\1.lua', text)
