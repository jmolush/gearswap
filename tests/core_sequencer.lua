-- sim: Eisenzahn SCH
-- Sequencer: steps wait for events, time out, obey the guard, and stop cleanly.
return function(sim)
    local log = {}
    -- 1. happy path: act -> wait cast_done -> delay -> act
    core.seq.run{name = 'happy', on_done = function() log.done = true end, steps = {
        {act = '/ma "Stone" <t>', wait = 'cast_done', timeout = 8},
        {delay = 1},
        {act = '/ma "Fire" <t>', wait = 'cast_done', timeout = 8},
    }}
    sim.check(#sim.inputs('/ma "Stone"') == 1 and #sim.inputs('/ma "Fire"') == 0, 'first step runs, second waits')
    sim.advance(2)
    sim.check(#sim.inputs('/ma "Fire"') == 0, 'still waiting for cast_done')
    core.emit('cast_done', 159, 1)
    sim.advance(1.5)
    sim.check(#sim.inputs('/ma "Fire"') == 1, 'next step after event + delay')
    core.emit('cast_done', 144, 1)
    sim.check(log.done and not core.seq.running(), 'sequence completes')

    -- 2. timeout
    sim.clear()
    core.seq.run{name = 'slow', on_abort = function(r) log.abort = r end, steps = {{act = '/ma "Stone" <t>', wait = 'cast_done', timeout = 3}, {act = '/ma "Fire" <t>'}}}
    sim.advance(4)
    sim.check(log.abort and log.abort:find('timed out', 1, true) ~= nil and #sim.inputs('/ma "Fire"') == 0, 'times out and stops')

    -- 3. guard
    sim.clear(); log.abort = nil
    local allow = true
    core.seq.run{name = 'guarded', guard = function() return allow, 'target died' end, on_abort = function(r) log.abort = r end,
        steps = {{act = '/ma "Stone" <t>', wait = 'cast_done', timeout = 8}, {act = '/ma "Fire" <t>'}}}
    allow = false
    core.emit('cast_done', 159, 1)
    sim.check(log.abort == 'target died' and #sim.inputs('/ma "Fire"') == 0, 'guard failure stops before the next step')

    -- 4. one at a time + stop
    sim.clear()
    core.seq.run{name = 'a', steps = {{wait = 'cast_done', timeout = 30}}}
    sim.check(core.seq.run{name = 'b', steps = {{act = '/ja "Test" <me>'}}} == false, 'second sequence refused while one runs')
    sim.command('seq stop')
    sim.check(not core.seq.running(), 'gs c seq stop clears it')
    sim.fire('zone change', 1, 2)
    sim.check(sim.pending() >= 0, 'zone with nothing running is harmless')
end
