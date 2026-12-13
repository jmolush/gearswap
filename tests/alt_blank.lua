-- sim: Blankalt ALL
-- A character with no gear folder (an alt) loads every job with empty sets and runs idle, engage,
-- spells, abilities, weaponskills and ranged attacks without errors and without equipping anything.
local ACTIONS = {
    WAR = { ja = {'Berserk', 'Warcry'} },
    MNK = { ja = {'Boost', 'Focus'} },
    WHM = { ja = {'Divine Seal'}, ma = {'Cure', 'Protect', 'Banish'} },
    BLM = { ja = {'Elemental Seal'}, ma = {'Fire', 'Sleep', 'Aspir'} },
    RDM = { ja = {'Convert'}, ma = {'Cure', 'Dia', 'Phalanx', 'Fire'} },
    THF = { ja = {'Steal', 'Sneak Attack'} },
    PLD = { ja = {'Sentinel'}, ma = {'Cure', 'Flash'} },
    DRK = { ja = {'Last Resort'}, ma = {'Stun', 'Drain'} },
    BST = { ja = {'Charm'} },
    BRD = { ja = {'Nightingale'}, ma = {'Valor Minuet', 'Foe Lullaby'} },
    RNG = { ja = {'Sharpshot', 'Barrage'}, ra = true },
    SAM = { ja = {'Meditate', 'Hasso'} },
    NIN = { ja = {'Yonin'}, ma = {'Utsusemi: Ichi'} },
    DRG = { ja = {'Jump', 'Call Wyvern'} },
    SMN = { ja = {'Elemental Siphon'}, ma = {'Carbuncle'} },
    BLU = { ja = {'Burst Affinity'}, ma = {'Cocoon'} },
    COR = { ja = {"Fighter's Roll", 'Fire Shot'}, ra = true },
    PUP = { ja = {'Activate', 'Deploy'} },
    DNC = { ja = {'Curing Waltz', 'Box Step', 'Violent Flourish', 'Saber Dance'} },
    SCH = { ja = {'Light Arts'}, ma = {'Stone', 'Cure'} },
    GEO = { ja = {'Full Circle'}, ma = {'Indi-Regen', 'Geo-Regen', 'Stone'} },
    RUN = { ja = {'Vallation', 'Ignis'}, ma = {'Flash'} },
}
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(7001, 'Test Mob')
    local job = player.main_job
    local plan = ACTIONS[job] or {}
    sim.check(core.blank.active, 'no gear file: loaded with empty sets')
    local notices = 0
    for _, m in ipairs(sim.messages()) do if m:find('no gear file for', 1, true) then notices = notices + 1 end end
    sim.check(notices == 1, 'one gray notice, not an error')
    sim.clear()
    local function act(a)
        sim.call(precast, a); sim.advance(0.5)
        sim.call(midcast, a); sim.advance(1)
        sim.call(aftercast, a); sim.advance(1)
    end
    sim.call(status_change, 'Engaged', 'Idle'); player.status = 'Engaged'
    for _, name in ipairs(plan.ja or {}) do act(h.action('ja', name)) end
    for _, name in ipairs(plan.ma or {}) do act(h.action('ma', name)) end
    act(h.action('ws', 'Savage Blade'))
    if plan.ra then act(h.action('ra')) end
    sim.call(buff_change, 'Haste', true); sim.call(buff_change, 'Haste', false)
    sim.call(status_change, 'Idle', 'Engaged'); player.status = 'Idle'
    sim.command('cycle OffenseMode'); sim.command('cycle Weapons'); sim.command('cycle PrimaryMode'); sim.command('update')
    sim.fire('prerender'); sim.advance(10); sim.fire('prerender')
    local SLOTS = {}
    for _, k in ipairs({'main','sub','range','ranged','ammo','head','neck','ear1','ear2','left_ear','right_ear','lear','rear',
                        'body','hands','ring1','ring2','left_ring','right_ring','lring','rring','back','waist','legs','feet'}) do SLOTS[k] = true end
    local items = 0
    for _, set in ipairs(SIM.equips or {}) do
        if type(set) == 'table' then for slot, v in pairs(set) do
            local n = type(v) == 'table' and v.name or v
            if SLOTS[slot] and n ~= nil and n ~= '' and n ~= 'empty' then items = items + 1 end
        end end
    end
    sim.check(items == 0, 'nothing is equipped (' .. items .. ' items)')
end
