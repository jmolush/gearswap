-- sim: Eisenzahn SCH
-- Event bus: the action packet becomes named events (cast_done, interrupted, sc_landed, tp_move, ra_done).
return function(sim)
    local seen = {}
    for _, ev in ipairs({'cast_start', 'cast_done', 'interrupted', 'sc_landed', 'tp_move', 'ra_done', 'ws_done'}) do
        core.on(ev, function(...) seen[ev] = {...} end)
    end
    local me = player.id
    sim.fire('action', {actor_id = me, category = 8, param = 24931, targets = {{id = 9001, actions = {{param = 159}}}}})
    sim.fire('action', {actor_id = me, category = 4, param = 159, targets = {{id = 9001, actions = {{message = 2}}}}})
    sim.fire('action', {actor_id = me, category = 8, param = 28787, targets = {{id = 9001, actions = {{}}}}})
    sim.fire('action', {actor_id = me, category = 4, param = 281, targets = {{id = 9001, actions = {{message = 2, has_add_effect = true, add_effect_message = 295}}}}})
    sim.fire('action', {actor_id = 9001, category = 11, param = 2510, targets = {{id = me, actions = {{}}}}})
    sim.fire('action', {actor_id = me, category = 2, param = 0, targets = {{id = 9001, actions = {{}, {}, {}}}}})
    sim.check(seen.cast_start and seen.cast_start[1] == 159, 'cast_start carries the spell id')
    sim.check(seen.cast_done and seen.cast_done[1] == 281 and seen.cast_done[2] == 9001, 'cast_done carries spell and target')
    sim.check(seen.interrupted ~= nil, 'interrupted fires on param 28787')
    sim.check(seen.sc_landed and seen.sc_landed[1] == 9001 and seen.sc_landed[2] == 'Liquefaction', 'sc_landed: target and skillchain name')
    sim.check(seen.tp_move and seen.tp_move[1] == 9001 and seen.tp_move[2] == 2510, 'tp_move: monster and ability')
    sim.check(seen.ra_done and seen.ra_done[1] == 3, 'ra_done counts hits (Triple Shot = 3)')
end
