-- Shared scenario helpers. Load with: local h = dofile(sim.dir .. '/_helpers.lua')
local h = {}
h.mobs = {}

-- Put a monster on <t> and make the Windower mob lookups return it.
function h.monster(id, name)
    local mob = { id = id, index = id % 4096, name = name or 'Test Mob', hpp = 100, status = 1, valid_target = true,
                  is_npc = true, spawn_type = 16, distance = 100, model_size = 1, x = 0, y = 0, z = 0 }
    h.mobs[id] = mob
    player.target = { id = id, index = mob.index, name = mob.name, type = 'MONSTER', hpp = 100, distance = 10,
                      model_size = 1, status = 'Engaged', isallymember = false, in_party = false, in_alliance = false }
    windower.ffxi.get_mob_by_target = function(t)
        if (t == 't' or t == 'bt' or t == '<t>') and player.target and player.target.type == 'MONSTER' then return h.mobs[player.target.id] end
        if t == 'me' or t == '<me>' then return { id = player.id, name = player.name, hpp = player.hpp, status = 0 } end
    end
    windower.ffxi.get_mob_by_id = function(i) return h.mobs[i] end
    return mob
end

function h.untarget() player.target = { type = 'NONE' } end

function h.kill(mob) mob.hpp = 0; mob.status = 3; mob.valid_target = false
    if player.target and player.target.id == mob.id then player.target.hpp = 0 end end

function h.buff(name, on)
    buffactive[name] = on and 1 or nil
    buffactive[name:lower()] = on and 1 or nil
    if state and state.Buff then state.Buff[name] = on and true or false end
end

-- Count captured inputs whose text contains `needle`.
function h.count(sim, needle) return #sim.inputs(needle) end

-- A GearSwap-style action table built from the resources, as precast/midcast/aftercast receive it.
-- kind: 'ma' (spell), 'ja' (job ability), 'ws' (weaponskill) or 'ra' (ranged attack).
function h.action(kind, name, target)
    target = target or { type = 'MONSTER', raw = '<t>', name = 'Test Mob', id = 7001, index = 7001 % 4096,
                         distance = 4, model_size = 1, hpp = 100, isallymember = false, in_party = false, in_alliance = false }
    if kind == 'ra' then
        return { english = 'Ranged', name = 'Ranged', en = 'Ranged', type = 'Misc', action_type = 'Ranged Attack',
                 prefix = '/range', skill = 'Marksmanship', targets = { Enemy = true }, target = target, interrupted = false }
    end
    local tbl = ({ ma = res.spells, ja = res.job_abilities, ws = res.weapon_skills })[kind]
    local entry
    for _, r in pairs(tbl) do if r.en == name then entry = r break end end
    assert(entry, 'no ' .. kind .. ' named ' .. tostring(name))
    local a = {}
    for k, v in pairs(entry) do a[k] = v end
    a.english, a.name = entry.en, entry.en
    a.action_type = (kind == 'ma') and 'Magic' or 'Ability'
    a.prefix = ({ ma = '/magic', ja = '/jobability', ws = '/weaponskill' })[kind]
    if type(entry.skill) == 'number' then a.skill = res.skills[entry.skill] and res.skills[entry.skill].en end
    if type(entry.element) == 'number' then a.element = res.elements[entry.element] and res.elements[entry.element].en end
    if kind == 'ws' then a.type = 'WeaponSkill' end
    a.targets = entry.targets or { Enemy = true }
    if a.targets.Self and not a.targets.Enemy then
        target = { type = 'SELF', raw = '<me>', name = player.name, id = player.id, distance = 0, model_size = 1, hpp = 100,
                   isallymember = true, in_party = true, in_alliance = true }
    end
    a.target, a.interrupted = target, false
    return a
end

-- A monster TP move landing (action packet category 11), by the move's name.
function h.tp(mob_id, move)
    local id
    for i, a in pairs(res.monster_abilities) do if a.en == move then id = i break end end
    assert(id, 'no monster ability named ' .. tostring(move))
    core.handle_action({ actor_id = mob_id, category = 11, param = id, targets = { { id = player.id, actions = { {} } } } })
end

-- The spells a chain cast, in order: {'Stone', 'Pyrohelix'}
function h.casts(sim)
    local out = {}
    for _, i in ipairs(sim.inputs('/ma ')) do out[#out + 1] = i.cmd:match('/ma "([^"]+)"') end
    return out
end

return h
