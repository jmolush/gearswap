-- sim: Eisenzahn SCH
-- The on-screen display draws without error for every value of every mode (Windower-strict string.format).
return function(sim)
    state.DisplayMode:set(true)
    local bad, steps = {}, 0
    for name, m in pairs(state) do
        if type(m) == 'table' and m._track and m.cycle then
            local n = m._track._count or 2
            for _ = 1, n do
                pcall(function() m:cycle() end)
                steps = steps + 1
                local ok, err = pcall(update_job_states)
                if not ok then bad[#bad + 1] = name .. '=' .. tostring(m.value) .. ': ' .. tostring(err) end
            end
        end
    end
    sim.check(steps > 20, 'cycled '..steps..' mode values')
    sim.check(#bad == 0, 'display errors: ' .. table.concat(bad, ' | '))
end
