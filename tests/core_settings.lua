-- sim: Eisenzahn COR
-- Saved modes: a mode change is written, and a fresh load restores it (ignoring values that no longer exist).
return function(sim)
    state.Weapons:set('DeathPenalty')
    state.PDLMode:set('Auto')
    sim.check(core.settings.save(), 'settings file written')
    local f = io.open(core.settings.path()); local text = f and f:read('*a') or ''; if f then f:close() end
    sim.check(text:find('Weapons = "DeathPenalty"', 1, true) ~= nil, 'file holds Weapons = DeathPenalty')
    -- corrupt one value, then reload into fresh defaults
    local edited = text:gsub('"Auto"', '"Bogus"')
    f = io.open(core.settings.path(), 'w'); f:write(edited); f:close()
    state.Weapons:set('Default'); state.PDLMode:set('Off')
    local n = core.settings.load()
    sim.check(state.Weapons.value == 'DeathPenalty', 'Weapons restored')
    sim.check(state.PDLMode.value == 'Off', 'an unknown saved value is ignored, not applied')
    sim.check(n >= 1, 'restore count reported')
    -- a corrupt file is ignored, never fatal
    f = io.open(core.settings.path(), 'w'); f:write('return { this is not lua'); f:close()
    sim.check(core.settings.load() == 0, 'corrupt settings file ignored')
    os.remove(core.settings.path())
end
