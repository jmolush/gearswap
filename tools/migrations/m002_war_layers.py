"""WAR gear files get the Phase 4 layers: Subtle Blow as an Extra Melee Mode option (Alt+F11), and empty
sets.SubtleBlow, sets.CritAM (layered while Aftermath is up) and sets.engaged.DW for you to fill in.
"""
FILES = '*_War_Gear.lua'

OLD_MODE = "state.ExtraMeleeMode = M{['description']='Extra Melee Mode','None'}"
NEW_MODE = "state.ExtraMeleeMode = M{['description']='Extra Melee Mode','None','SubtleBlow'}"
ANCHOR = 'sets.engaged.Charge = '
LAYERS = """-- GSX layers (Phase 4). Subtle Blow: Alt+F11 (Extra Melee Mode). CritAM: on while any Aftermath is up
	-- (gs c toggle CritAM). DW: used by itself while you dual wield.
	sets.SubtleBlow = {}
	sets.CritAM = {}
	sets.engaged.DW = {}
	sets.engaged.DW.Acc = {}
	sets.engaged.DW.DT = {}

	"""


def migrate(text, path):
    text = text.replace(OLD_MODE, NEW_MODE)
    if 'sets.SubtleBlow' not in text and ANCHOR in text:
        i = text.index(ANCHOR)
        text = text[:i] + LAYERS + text[i:]
    return text
