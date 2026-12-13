-- sim: Eisenzahn COR
-- Shot tracking counts projectiles per ranged attack, split by gun and Triple Shot.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5102, 'Aminon')
    player.equipment.range = 'Death Penalty'
    local function shot(n)
        local acts = {}
        for i = 1, n do acts[i] = { message = 352 } end
        core.handle_action({ actor_id = player.id, category = 2, param = 0, targets = { { id = 5102, actions = acts } } })
    end
    h.buff('Triple Shot', true)
    shot(1); shot(3); shot(3); shot(4)
    h.buff('Triple Shot', false)
    shot(1); shot(2)
    local ts = core.ranged.stats['Death Penalty + Triple Shot']
    local plain = core.ranged.stats['Death Penalty']
    sim.check(ts and ts.shots == 4 and ts.counts[3] == 2 and ts.counts[4] == 1, 'Triple Shot bucket: 4 shots, 2 triple, 1 quad')
    sim.check(plain and plain.shots == 2 and plain.counts[2] == 1, 'plain bucket: 2 shots, 1 double')
    sim.check(core.ranged.last == 2, 'last shot count remembered')
    -- Barrage: the next shot is a volley, counted on its own and not as a Quad Shot.
    core.handle_action({ actor_id = player.id, category = 6, param = 60, targets = { { id = 5102, actions = { {} } } } })
    shot(4)
    sim.check(core.ranged.stats['Death Penalty + Barrage'] and core.ranged.stats['Death Penalty + Barrage'].shots == 1, 'Barrage volley in its own bucket')
    sim.check(plain.shots == 2, 'Barrage volley not counted as a normal shot')
    shot(1)
    sim.check(plain.shots == 3, 'the shot after the volley counts normally again')
    sim.clear()
    sim.command('shots')
    sim.command('shots reset')
    sim.check(next(core.ranged.stats) == nil, 'shots reset clears the counts')
end
