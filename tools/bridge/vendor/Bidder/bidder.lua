_addon = {
    name = 'Bidder',
    author = 'Cair',
    version = '1.1',
    command = 'bidder',
}

local packets = require('packets')
local res = require('resources')

local zone = windower.ffxi.get_info().zone

local ah_zone = {}
local mh_zones = {}

local lc_names = {
    english = {},
    log = {}
}

for k, v in pairs(res.items) do
    local english = v.english:lower()
    local log = v.enl
    lc_names.english[english] = v
    lc_names.log[log] = v
end

local ah_packet = string.char(0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x01, 0x00)
    .. string.char(0):rep(42)

local mh_packet = string.char(0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00)

local dbox_packet = string.char(0x00, 0x00, 0x00, 0x00, 0x0E, 0xFF, 0xFF, 0xFF,
    0xFF, 0xFF, 0xFF, 0xFF, 0x01, 0xFF, 0xFF, 0xFF,
    0x00, 0x00, 0x00, 0x00)

local obox_packet = string.char(0x00, 0x00, 0x00, 0x00, 0x0D, 0xFF, 0xFF, 0xFF,
    0xFF, 0xFF, 0xFF, 0xFF, 0x01, 0xFF, 0xFF, 0xFF,
    0x00, 0x00, 0x00, 0x00)

local open_ah = function()
    windower.packets.inject_incoming(0x4c, ah_packet)
end

local open_mh = function()
    windower.packets.inject_incoming(0x2D, mh_packet)
end

local open_obox = function()
    windower.packets.inject_incoming(0x4b, obox_packet)
end

local open_dbox = function()
    windower.packets.inject_incoming(0x4b, dbox_packet)
end

local find_item_id = function(name)
    if type(name) == 'number' then
        return name
    end
    local l_name = name and name:lower()
    return lc_names.english[l_name] or lc_names.log[l_name] or false
end

local parse_bool_string = function(str)
    local str = str and str:lower()
    if str == '1' or str == 'stack' then
        return true, true
    elseif str == '0' or str == 'single' then
        return true, false
    end
    return false
end

local place_bid = function(item, stack, price)
    local item = find_item_id(item)
    local matched, stack = parse_bool_string(stack)
    local price = tonumber(price)

    if not item or not matched or not price then
        return 'Invalid args, expected <item> <stack> <price>'
    end

    if item.flags['No Auction'] then
        return 'That item cannot be placed on the auction house'
    end

    local inject = packets.new('outgoing', 0x4e, {
        ['Type'] = 0x0E,
        ['Slot'] = 0x07,
        ['Price'] = price,
        ['Item'] = item.id,
        ['Stack'] = not stack,
    }, 0x0E)

    packets.inject(inject)
end

--------------------------------------------------------------------------
-- Repeat / interval bidding
--------------------------------------------------------------------------

local DEFAULT_INTERVAL = 300 -- seconds (5 minutes)

local repeat_state = {
    active = false,
    interval = DEFAULT_INTERVAL,
    item = nil,
    stack = nil,
    price = nil,
    id = 0, -- bumped whenever repeating starts/stops, invalidates stale timers
}

local do_repeat_bid -- forward declaration

do_repeat_bid = function(id)
    -- If repeating was stopped or restarted since this timer was scheduled, drop it.
    if not repeat_state.active or repeat_state.id ~= id then
        return
    end

    local msg = place_bid(repeat_state.item, repeat_state.stack, repeat_state.price)
    if msg then
        print('Bidder: ' .. msg)
    end

    coroutine.schedule(function() do_repeat_bid(id) end, repeat_state.interval)
end

local start_repeat = function(item, stack, price, interval)
    local item_id = find_item_id(item)
    local matched = parse_bool_string(stack)
    local price_num = tonumber(price)
    local interval_num = interval and tonumber(interval) or repeat_state.interval

    if not item_id or not matched or not price_num then
        return 'Invalid args, expected <item> <stack> <price> [interval_seconds]'
    end

    if not interval_num or interval_num <= 0 then
        return 'Invalid interval, expected a positive number of seconds'
    end

    repeat_state.active = true
    repeat_state.interval = interval_num
    repeat_state.item = item
    repeat_state.stack = stack
    repeat_state.price = price
    repeat_state.id = repeat_state.id + 1

    print(('Bidder: repeating bid on %s (%s) at %s gil every %d seconds.'):format(
        tostring(item), tostring(stack), tostring(price), interval_num))

    do_repeat_bid(repeat_state.id)
end

local stop_repeat = function()
    if repeat_state.active then
        repeat_state.active = false
        repeat_state.id = repeat_state.id + 1
        print('Bidder: repeat bidding stopped.')
    else
        print('Bidder: repeat bidding is not currently active.')
    end
end

local set_interval = function(seconds)
    local n = tonumber(seconds)
    if not n or n <= 0 then
        return 'Invalid interval, expected a positive number of seconds'
    end
    repeat_state.interval = n
    print(('Bidder: default interval set to %d seconds.'):format(n))
end

local repeat_status = function()
    if repeat_state.active then
        print(('Bidder: ACTIVE - bidding %s (%s) at %s gil every %d seconds.'):format(
            tostring(repeat_state.item), tostring(repeat_state.stack),
            tostring(repeat_state.price), repeat_state.interval))
    else
        print(('Bidder: INACTIVE - default interval is %d seconds.'):format(repeat_state.interval))
    end
end

--------------------------------------------------------------------------

local print_help_text = function()
    print('Bidder commands:')
    print('  //bidder ah                                - open the Auction House')
    print('  //bidder mog                                - open the Mog House')
    print('  //bidder obox                               - open the Outgoing box')
    print('  //bidder dbox                               - open the Delivery box')
    print('  //bidder buy <item> <stack> <price>         - place a single bid')
    print('  //bidder repeat <item> <stack> <price> [interval]')
    print('                                               - start repeating bids (default interval '
        .. DEFAULT_INTERVAL .. 's / 5 min)')
    print('  //bidder stoprepeat                          - stop repeating bids')
    print('  //bidder interval <seconds>                  - set the default repeat interval')
    print('  //bidder status                              - show current repeat status')
end

local handlers = {
    help = { print_help_text, false },
    ah = { open_ah, true },
    buy = { place_bid, true },
    mog = { open_mh, true },
    obox = { open_obox, true },
    dbox = { open_dbox, true },
    ['repeat'] = { start_repeat, true },
    stoprepeat = { stop_repeat, true },
    interval = { set_interval, true },
    status = { repeat_status, true },
}

local unify_handler = function(handle, cmd, ...)
    local cmd = cmd and cmd:lower() or 'help'
    if handlers[cmd] and (handle or handlers[cmd][2]) then
        local msg = handlers[cmd][1](...)
        if msg then
            print(msg)
        end
        return true
    elseif handle then
        print('Unrecognized command:', cmd)
    end
end

windower.register_event('addon command', function(cmd, ...) unify_handler(true, cmd, ...) end)
windower.register_event('unhandled command', function(cmd, ...) return unify_handler(false, cmd, ...) end)
windower.register_event('zone change', function(new) zone = new end)

-- Make sure repeating bids stop if the addon is unloaded, to avoid orphaned timers.
windower.register_event('unload', function()
    repeat_state.active = false
    repeat_state.id = repeat_state.id + 1
end)
