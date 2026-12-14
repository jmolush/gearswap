-- sim: Eisenzahn SCH
-- Key binds live in the job file (job_binds), run before the gear file's setup, and are unbound when the
-- job unloads so one job's keys don't stay bound on the next.
return function(sim)
    sim.check(type(job_binds) == 'function', 'SCH.lua defines job_binds')
    sim.check(job_bound_keys and job_bound_keys['^`'] and job_bound_keys['@backspace'], 'its keys are remembered at load')
    local n = #job_bound_keys
    local before = #sim.report.binds
    global_unload()
    local unbound = {}
    for i = before + 1, #sim.report.binds do
        local key = tostring(sim.report.binds[i]):match('^unbind (%S+)$')
        if key then unbound[key] = true end
    end
    local all = true
    for _, key in ipairs({'^`', '!`', '@`', '^q', '!q', '@f10', '@f8', '!pause', '@^`', '^backspace', '^=', '!='}) do
        if not unbound[key] then all = false end
    end
    sim.check(all and job_bound_keys == nil, ('unload unbinds the %d job keys'):format(n))
    -- A gear file can still override a key: its setup runs after job_binds.
    local real_setup = character_user_job_setup
    character_user_job_setup = function() send_command('bind ^` gs c my override') end
    before = #sim.report.binds
    run_job_binds(); character_user_job_setup()
    local last
    for i = before + 1, #sim.report.binds do
        if tostring(sim.report.binds[i]):match('^bind %^` ') then last = sim.report.binds[i] end
    end
    sim.check(last == 'bind ^` gs c my override', 'a gear-file bind still wins over the job bind')
    character_user_job_setup = real_setup
end
