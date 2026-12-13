-- sim: Eisenzahn WAR
-- Phase 4: Subtle Blow is an Extra Melee Mode option (Alt+F11), CritAM layers sets.CritAM while Aftermath is up.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    sim.check(core.has_option(state.ExtraMeleeMode, 'SubtleBlow'), 'Extra Melee Mode offers SubtleBlow')
    sets.SubtleBlow = {neck = 'Bathy Choker +1'}
    sets.CritAM = {ring1 = 'Begrudging Ring'}
    player.status = 'Engaged'
    state.ExtraMeleeMode:set('SubtleBlow')
    local set = get_melee_set()
    sim.check(set.neck == 'Bathy Choker +1', 'Subtle Blow layer on')
    state.ExtraMeleeMode:set('None')
    local function ring() local s = get_melee_set() return s.left_ring or s.ring1 end
    sim.check(ring() ~= 'Begrudging Ring', 'no Aftermath: no CritAM layer')
    h.buff('Aftermath: Lv.3', true)
    sim.check(ring() == 'Begrudging Ring', 'Aftermath: CritAM layer on')
    sim.command('toggle CritAM')
    sim.check(ring() ~= 'Begrudging Ring', 'CritAM off: layer gone')
end
