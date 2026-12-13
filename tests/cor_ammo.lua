-- sim: Eisenzahn COR
-- AmmoMode (Ctrl+F7): what to keep stocked, from the gun in hand or its pouch, out of combat only.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    local ready = {}
    get_usable_item = function(name) return { usable = ready[name] or false, next_use_time = ready[name] and (os.time() - 18000) or (os.time() + 999) } end
    item_available = function(name) return name and name:find('Pouch') ~= nil end
    local function stock(chrono, living)
        player.inventory['Chrono Bullet'] = { count = chrono }
        player.inventory['Living Bullet'] = { count = living }
    end
    local function reset() useItem = false; useItemName = nil; in_combat = false; sim.clear() end
    local function wanted() return table.concat(core.ammo.wanted(), ',') end

    sim.check(state.AmmoMode and state.AmmoMode.value == 'Auto', 'AmmoMode exists, default Auto')

    -- Earp, Auto: Chrono only, from the Chrono pouch (Earp makes nothing).
    player.equipment.range = 'Earp'; state.Weapons:set('Earp')
    sim.check(wanted() == 'Chrono Bullet', 'Earp Auto wants Chrono only, got '..wanted())
    ready['Chr. Bul. Pouch'] = true
    stock(10, 99); reset()
    sim.check(core.ammo.check() and useItemName == 'Chr. Bul. Pouch', 'Earp: low Chrono uses the Chrono pouch')

    -- Death Penalty, Auto: Chrono and Living; Living comes from the gun itself.
    player.equipment.range = 'Death Penalty'; state.Weapons:set('DeathPenalty')
    sim.check(wanted() == 'Chrono Bullet,Living Bullet', 'DP Auto wants Chrono and Living, got '..wanted())
    ready['Death Penalty'] = true
    stock(98, 5); reset()
    local started = core.ammo.check()
    local used_gun = false
    for _, i in ipairs(sim.inputs()) do if i.cmd:find("/item 'Death Penalty'", 1, true) then used_gun = true end end
    sim.check(started and used_gun, 'DP: low Living uses Death Penalty itself')

    -- Chrono mode with Death Penalty in hand: DP cannot make Chrono, so the pouch is used.
    state.AmmoMode:set('Chrono')
    sim.check(wanted() == 'Chrono Bullet', 'Chrono mode wants Chrono only')
    stock(10, 5); reset()
    sim.check(core.ammo.check() and useItemName == 'Chr. Bul. Pouch', 'Chrono mode: pouch, never a gun swap')

    -- Living mode on Earp: Living from its pouch.
    state.AmmoMode:set('Living'); player.equipment.range = 'Earp'
    ready['Liv. Bul. Pouch'] = true
    stock(99, 5); reset()
    sim.check(core.ammo.check() and useItemName == 'Liv. Bul. Pouch', 'Living mode on Earp: Living pouch')

    -- At or above 98: nothing.
    state.AmmoMode:set('Both'); stock(98, 98); reset()
    sim.check(not core.ammo.check(), 'both at 98: nothing to do')

    -- In combat: waits. gs c ammo now: goes ahead.
    stock(10, 98); reset(); in_combat = true
    sim.check(not core.ammo.check(), 'in combat: waits')
    useItem = false
    sim.command('ammo now')
    sim.check(useItemName == 'Chr. Bul. Pouch', 'ammo now restocks even in combat')

    -- Off: nothing.
    state.AmmoMode:set('Off'); stock(1, 1); reset()
    sim.check(not core.ammo.check(), 'Off: never restocks')

    -- Status command and display do not error.
    state.AmmoMode:set('Auto'); reset()
    sim.command('ammo')
    sim.check(sim.call(update_job_states), 'display draws with AmmoMode')
end
