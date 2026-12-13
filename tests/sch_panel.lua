-- sim: Eisenzahn SCH
-- The SCH Sortie panel shows the closer mode, the boss's rules and the chains you'd get right now.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5801, 'Aminon')
    h.tp(5801, 'Frozen Blood')
    sim.command('toggle SCPanel')
    sim.fire('prerender'); sim.advance(1)
    local text = table.concat(sc_panel_lines(), '\n')
    sim.check(sc_panel.box ~= nil, 'panel created')
    sim.check(text:find('closer Helix', 1, true) ~= nil, 'shows the closer mode')
    sim.check(text:find('Aminon  use Fire  avoid Ice', 1, true) ~= nil, 'shows Aminon counter Fire, avoid Ice')
    sim.check(text:find('L1  Stone > Pyrohelix = Liquefaction', 1, true) ~= nil, 'shows the level 1 chain')
    sim.check(text:find('L2  Fire > Ionohelix = Fusion', 1, true) ~= nil, 'shows the level 2 chain')
end
