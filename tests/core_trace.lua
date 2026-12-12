-- sim: Eisenzahn WAR
-- Equip trace: equips are recorded with the calling function; gs c why prints them.
return function(sim)
    core.trace.begin('Test WS')
    equip({head = 'Trace Helm'})
    sim.check(#core.trace.current == 1 and core.trace.current[1]:find('head=Trace Helm', 1, true) ~= nil, 'equip recorded with its items')
    sim.command('why')
    local printed = false
    for _, m in ipairs(sim.report.messages) do if tostring(m):find('Trace Helm', 1, true) then printed = true end end
    sim.check(printed, 'gs c why prints the trail')
end
