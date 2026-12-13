-- sim: Domitius WAR
-- /warp on a job that can't cast it: Sel equips and uses the Warp Ring. When GearSwap can't read the
-- ring's timer it used to raise "sel-utility.lua:1731" on every tick; now it says so once and stops.
return function(sim)
    local real_get = get_usable_item
    local function start()
        useItem, useItemName, useItemSlot = true, 'Warp Ring', 'ring2'
        player.wardrobe['Warp Ring'] = {count = 1}
        sim.report.messages = {}
    end
    local function said(text)
        for _, m in ipairs(sim.report.messages) do if tostring(m):find(text, 1, true) then return true end end
        return false
    end

    start()
    get_usable_item = function() return nil end
    local ok, err = pcall(check_use_item)
    sim.check(ok, 'ring not found by GearSwap: no error (' .. tostring(err) .. ')')
    sim.check(useItem == false and said('not in your inventory, wardrobes or satchel'), 'says why once and stops trying')

    start()
    get_usable_item = function() return {type = 'Equipment'} end
    ok, err = pcall(check_use_item)
    sim.check(ok and useItem == false and said('no recast data (Equipment)'), 'ring with no timer: says why and stops (' .. tostring(err) .. ')')

    start()
    local disabled
    local real_disable = internal_disable_set
    internal_disable_set = function(set, name) disabled = set end
    get_usable_item = function() return {type = 'Enchanted Equipment', usable = false, next_use_time = os.time() - local_offset + 5} end
    ok, err = pcall(check_use_item)
    sim.check(ok and disabled and disabled.ring2 == 'Warp Ring' and useItem == true, 'ready within 10 s: equips the ring as before (' .. tostring(err) .. ')')
    internal_disable_set = real_disable
    get_usable_item = real_get
    useItem = false
    player.wardrobe['Warp Ring'] = nil
end
