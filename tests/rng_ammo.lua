-- sim: Eisenzahn RNG
-- RNG ammo: Fail-Not shoots and keeps Chrono Arrows (Chrono Quiver), Gastraphetes keeps Quelling Bolts.
return function(sim)
    local ready = {}
    get_usable_item = function(name) return { usable = ready[name] or false, next_use_time = ready[name] and (os.time() - 18000) or (os.time() + 999) } end
    item_available = function(name) return name and (name:find('Quiver') ~= nil or name:find('Pouch') ~= nil) end
    local function reset() useItem = false; useItemName = nil; in_combat = false; sim.clear() end
    local function wanted() return table.concat(core.ammo.wanted(), ',') end

    -- Fail-Not: per-weapon ammo wins over the bow default (Yoichi's Arrow).
    player.equipment.range = 'Fail-Not'; RangedWeaponType = 'Bow'
    sim.check(ranged_ammo_table().Default == 'Chrono Arrow', "Fail-Not shoots Chrono Arrow, got "..tostring(ranged_ammo_table().Default))
    sim.check(wanted() == 'Chrono Arrow', 'Fail-Not Auto keeps Chrono Arrows, got '..wanted())
    player.inventory['Chrono Arrow'] = { count = 12 }
    ready['Chrono Quiver'] = true
    reset()
    sim.check(core.ammo.check() and useItemName == 'Chrono Quiver', 'low Chrono Arrows: Chrono Quiver')
    sim.clear()
    sim.call(job_aftercast, { action_type = 'Ranged Attack', english = 'Ranged' }, nil, {})
    local equipped = false
    for _, e in ipairs(SIM.equips) do if type(e) == 'table' and e.ammo == 'Chrono Arrow' then equipped = true end end
    sim.check(equipped, 'Fail-Not re-equips Chrono Arrows after a shot')

    -- Yoichinoyumi keeps the bow default.
    player.equipment.range = 'Yoichinoyumi'
    sim.check(ranged_ammo_table().Default == "Yoichi's Arrow", "Yoichinoyumi still shoots Yoichi's Arrow")

    -- Gastraphetes: Quelling Bolts, from the crossbow itself when ready, else the quiver.
    player.equipment.range = 'Gastraphetes'; RangedWeaponType = 'Crossbow'
    sim.check(wanted() == 'Quelling Bolt', 'Gastraphetes Auto keeps Quelling Bolts, got '..wanted())
    player.inventory['Quelling Bolt'] = { count = 20 }
    ready['Quelling B. Quiver'] = true
    reset()
    sim.check(core.ammo.check() and useItemName == 'Quelling B. Quiver', 'low Quelling Bolts: Quelling quiver')
    ready['Gastraphetes'] = true
    reset()
    local started, used = core.ammo.check(), false
    for _, i in ipairs(sim.inputs()) do if i.cmd:find("/item 'Gastraphetes'", 1, true) then used = true end end
    sim.check(started and used, 'Gastraphetes ready: uses the crossbow itself')

    -- Off: nothing.
    state.AmmoMode:set('Off'); reset()
    sim.check(not core.ammo.check(), 'Off: never restocks')
end
