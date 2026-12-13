--[[
GSX-Ranged: feature module on the GSX-Core bus (included by GSX-Core.lua).

  core.ranged   COR/RNG ranged layers (base -> PDL -> aftermath -> job buff layers), aftermath per gun,
                shot tracking (Double / Triple / Quad Shot rates)
  core.ammo     AmmoMode (Ctrl+F7): what to keep stocked, from the gun in hand or its pouch
Commands: gs c shots [reset|log], gs c ammo [now]
]]
local msg = core.msg

---------------------------------------------------------------------------------------------------
-- Ranged engine (COR and RNG): aftermath per gun, shot tracking, and one fixed layer order.
--
-- Midcast layers for a ranged attack, applied by the job file through core.ranged.layer(spell):
--   Sel base set (sets.midcast.RA[gun][RangedMode]...)  ->  PDL (sets.midcast.RA.PDL, when PDL is on)
--   ->  Aftermath (below)  ->  the job's buff layers (Triple Shot, Double Shot, True Shot, Barrage...)
-- so Triple Shot / Quad Shot gear is never overwritten by a later generic layer.
--
-- Aftermath sets, most specific first (gun name as the game shows it, level as Lv1 / Lv2 / Lv3):
--   sets.midcast.RA.Aftermath['Death Penalty'].Lv3   (also .Lv1 / .Lv2)
--   sets.midcast.RA.Aftermath['Death Penalty']        (any level)
-- An aftermath only counts while the gun that earned it is still equipped.
---------------------------------------------------------------------------------------------------
core.ranged = core.ranged or {}

-- What each gun's aftermath does (BG Wiki). Display only; gear choice comes from your sets.
core.ranged.guns = {
	['Death Penalty'] = {kind = 'Mythic',   ws = 'Leaden Salute', am = {'Ranged Accuracy+', 'Ranged Attack+', 'occasionally double (40%) or triple (20%) damage'}},
	['Armageddon']    = {kind = 'Empyrean', ws = 'Wildfire',      am = {'chance of triple damage', '40% chance of triple damage', '50% chance of triple damage'}},
	['Fomalhaut']     = {kind = 'Aeonic',   ws = 'Last Stand',    am = {'skillchain / burst +3-4%', 'skillchain / burst +5-9%', 'skillchain / burst +10%'}},
	['Earp']          = {kind = 'Prime',    ws = 'Terminus'},
	['Gastraphetes']  = {kind = 'Mythic',   ws = 'Trueflight',    am = {'Ranged Accuracy+', 'Ranged Attack+', 'occasionally double or triple damage'}},
	['Annihilator']   = {kind = 'Relic',    ws = 'Coronach',      am = {'Ranged Attack+10%, Enmity-25'}},
	['Yoichinoyumi']  = {kind = 'Relic',    ws = 'Namas Arrow',   am = {'Ranged Accuracy+30, Snapshot+5'}},
	['Gandiva']       = {kind = 'Empyrean', ws = "Jishnu's Radiance", am = {'30% chance of triple damage', '40% chance of triple damage', '50% chance of triple damage'}},
	['Fail-Not']      = {kind = 'Aeonic',   ws = 'Apex Arrow',    am = {'skillchain / burst +3-4%', 'skillchain / burst +5-9%', 'skillchain / burst +10%'}},
}

local function gun() return player and player.equipment and player.equipment.range end

-- Current aftermath: level (1-3, or 0 for a plain 'Aftermath'), the gun it belongs to; nil if none applies.
function core.ranged.aftermath()
	local level
	if buffactive['Aftermath: Lv.3'] then level = 3
	elseif buffactive['Aftermath: Lv.2'] then level = 2
	elseif buffactive['Aftermath: Lv.1'] then level = 1
	elseif buffactive['Aftermath'] then level = 0
	else return nil end
	local g = gun()
	if not g or g == 'empty' then return nil end
	if core.ranged.am_gun and core.ranged.am_gun ~= g then return nil end
	return level, g
end

function core.ranged.aftermath_set()
	local level, g = core.ranged.aftermath()
	if not level then return nil end
	local root = sets.midcast and sets.midcast.RA and sets.midcast.RA.Aftermath
	local per_gun = type(root) == 'table' and root[g]
	if type(per_gun) ~= 'table' then return nil end
	local mode = state.RangedMode and state.RangedMode.value
	local lv = level > 0 and per_gun['Lv'..level]
	if type(lv) == 'table' then
		return type(lv[mode]) == 'table' and lv[mode] or lv
	end
	return type(per_gun[mode]) == 'table' and per_gun[mode] or per_gun
end

-- Called by COR / RNG job_post_midcast before their own buff layers.
-- Jobs that call this set core.ranged.owned = true in job_setup, so the generic PDL ranged layer
-- (for every other job) stays out of the way.
function core.ranged.layer(spell)
	if core.pdl.active then core.pdl.ranged() end
	local am = core.ranged.aftermath_set()
	if am then
		local level, g = core.ranged.aftermath()
		core.use(am, 'Aftermath'..(level > 0 and ' Lv'..level or '')..' ('..g..')')
	end
end

-- Remember which gun earned the aftermath; forget it when the aftermath ends.
core.on('buff', function(buff, gain)
	if type(buff) ~= 'string' or not buff:startswith('Aftermath') then return end
	if gain then core.ranged.am_gun = gun()
	elseif not (buffactive['Aftermath'] or buffactive['Aftermath: Lv.1'] or buffactive['Aftermath: Lv.2'] or buffactive['Aftermath: Lv.3']) then
		core.ranged.am_gun = nil
	end
end)

-- Shot tracking: each ranged attack's packet carries one action per projectile, so 2 = Double Shot,
-- 3 = Triple Shot, 4 = Quad Shot (Lanun Gants with Triple Shot up).
core.ranged.names = {[2] = 'Double Shot', [3] = 'Triple Shot', [4] = 'Quad Shot'}
core.ranged.log = false
function core.ranged.reset()
	core.ranged.stats = {}
	core.ranged.last = nil
end
core.ranged.reset()

-- Barrage fires a volley in one ranged attack; its hits are not Double/Triple/Quad Shot procs, so the
-- shot right after Barrage is used goes in its own bucket and is never announced as a multi-shot.
core.on('ja_done', function(ability_id)
	local ja = res and res.job_abilities and res.job_abilities[ability_id]
	if ja and ja.en == 'Barrage' then core.ranged.barrage_next = true end
end)

function core.ranged.bucket(barrage)
	local key = (gun() or '?')..(barrage and ' + Barrage' or buffactive['Triple Shot'] and ' + Triple Shot' or buffactive['Double Shot'] and ' + Double Shot' or '')
	local b = core.ranged.stats[key]
	if not b then b = {shots = 0, counts = {}}; core.ranged.stats[key] = b end
	return b, key
end

core.on('ra_done', function(hits)
	hits = tonumber(hits) or 0
	if hits < 1 then return end
	local barrage = core.ranged.barrage_next
	core.ranged.barrage_next = false
	local b = core.ranged.bucket(barrage)
	b.shots = b.shots + 1
	b.counts[hits] = (b.counts[hits] or 0) + 1
	core.ranged.last = hits
	if core.ranged.log and not barrage and core.ranged.names[hits] then msg(core.ranged.names[hits]..'!') end
end)

function core.ranged.report()
	local any = false
	for key, b in pairs(core.ranged.stats) do
		any = true
		local parts = {}
		for n = 2, 4 do
			if b.counts[n] and not key:find('Barrage', 1, true) then parts[#parts + 1] = ('%s %d (%.0f%%)'):format(core.ranged.names[n], b.counts[n], 100 * b.counts[n] / b.shots) end
		end
		msg(('%s: %d shots. %s'):format(key, b.shots, #parts > 0 and table.concat(parts, ', ') or 'no multi-shots'))
	end
	if not any then msg('no ranged attacks recorded yet') end
	local level, g = core.ranged.aftermath()
	if level then
		local info = core.ranged.guns[g]
		local text = info and info.am and info.am[math.max(level, 1)]
		msg(('Aftermath %s on %s%s%s'):format(level > 0 and 'Lv.'..level or '', g, text and ': '..text or '',
			core.ranged.aftermath_set() and ' (aftermath set on)' or ' (no aftermath set for this gun)'))
	end
end

---------------------------------------------------------------------------------------------------
-- Ammo restock (COR and RNG): what to keep stocked is chosen by AmmoMode (Ctrl+F7), not only by the gun.
--   Auto   = ammo_plan[<Weapons value>] from the gear file if given, else gear.RAbullet, plus gear.MAbullet
--            when the gun has a magic WS (Death Penalty: Leaden Salute, Armageddon: Wildfire);
--            only bullets a pouch or gun can make
--   Chrono / Living / Both = those bullets whatever gun is equipped        Off = nothing
-- Sources, in order: the gun in hand if it makes that ammo (never swaps guns: that costs TP), then its pouch.
-- Out of combat only (same as Sel). `gs c ammo` = status, `gs c ammo now` = restock now (ignores combat).
---------------------------------------------------------------------------------------------------
core.ammo = core.ammo or {}
core.ammo.magic_ws_guns = {['Death Penalty'] = true, ['Armageddon'] = true}
core.ammo.fixed = {
	Chrono = {'Chrono Bullet'},
	Living = {'Living Bullet'},
	Both   = {'Chrono Bullet', 'Living Bullet'},
}

local function makeable(ammo)
	local eq = data and data.equipment
	return eq and ammo and ((eq.rema_ammo_pouch_of and eq.rema_ammo_pouch_of[ammo]) or (eq.rema_ammo_weapon_of and eq.rema_ammo_weapon_of[ammo])) and true or false
end

function core.ammo.wanted()
	local mode = state.AmmoMode and state.AmmoMode.value or 'Auto'
	if mode == 'Off' then return {} end
	if core.ammo.fixed[mode] then return core.ammo.fixed[mode] end
	local plan = type(ammo_plan) == 'table' and state.Weapons and ammo_plan[state.Weapons.value]
	if type(plan) == 'table' then return plan end
	local list, seen = {}, {}
	local function add(a) if a and not seen[a] and makeable(a) then seen[a] = true; list[#list + 1] = a end end
	-- A job can supply its own Auto list (RNG: what the equipped weapon shoots).
	if type(core.ammo.auto) == 'function' then
		for _, a in ipairs(core.ammo.auto() or {}) do add(a) end
		return list
	end
	-- Stock what you shoot, plus the magic WS bullet when the gun has a magic WS (Leaden Salute, Wildfire).
	local range = player and player.equipment and player.equipment.range
	add(gear and gear.RAbullet)
	if core.ammo.magic_ws_guns[range] then add(gear and gear.MAbullet) end
	return list
end

local function threshold(ammo)
	if type(ammostock) == 'table' then return ammostock[ammo] or 98 end
	return tonumber(ammostock) or 98
end

-- The source that would restock `ammo` right now: 'gun', 'pouch', or nil plus a reason.
function core.ammo.source(ammo)
	local eq = data.equipment
	local range = player.equipment.range
	if eq.rema_ammo_weapon_of[ammo] == range then
		local u = get_usable_item(range)
		if u and u.usable then return 'gun', range end
	end
	local pouch = eq.rema_ammo_pouch_of[ammo]
	if pouch and item_available(pouch) then
		local u = get_usable_item(pouch)
		if u and u.next_use_time and (u.next_use_time + 18000 - os.time()) < 10 then return 'pouch', pouch end
		return nil, pouch..' not ready'
	end
	return nil, pouch and ('no '..pouch) or 'nothing makes it'
end

-- Returns true when it started a restock (so the tick waits), like Sel's check_ammo.
function core.ammo.check(force)
	if not (state.AutoAmmoMode and state.AutoAmmoMode.value) then return false end
	if useItem or not player.equipment.range or world.in_mog_house then return false end
	if in_combat and not force then return false end
	for _, ammo in ipairs(core.ammo.wanted()) do
		if count_total_ammo(ammo) < threshold(ammo) then
			local kind, name = core.ammo.source(ammo)
			if kind == 'gun' then
				windower.chat.input("/item '"..name.."' <me>")
				add_to_chat(217, "You're low on "..ammo..", using "..name..".")
				add_tick_delay(2)
				return true
			elseif kind == 'pouch' then
				add_to_chat(217, "You're low on "..ammo..", using "..name..".")
				useItem = true
				useItemName = name
				useItemSlot = 'waist'
				return true
			end
		end
	end
	return false
end

function core.ammo.status()
	local list = core.ammo.wanted()
	msg('Ammo mode: '..tostring(state.AmmoMode and state.AmmoMode.value)..(#list == 0 and ' (nothing to restock)' or ''))
	for _, ammo in ipairs(list) do
		local kind, why = core.ammo.source(ammo)
		msg(('  %s: %d / %d, next source: %s'):format(ammo, count_total_ammo(ammo), threshold(ammo), kind and (kind..' ('..why..')') or tostring(why)))
	end
end

---------------------------------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------------------------------
core.settings.track('AmmoMode')

-- Gear-file inputs (gs c contract)
core.gear_input{jobs = 'COR', path = 'gear.RAbullet', level = 'required',
	use = 'your ranged bullet: AmmoMode Auto keeps it stocked', missing = 'Auto stocks nothing'}
core.gear_input{jobs = 'COR', path = 'gear.MAbullet', level = 'required',
	use = 'magic WS bullet: stocked while Death Penalty or Armageddon is in hand', missing = 'not stocked'}
core.gear_input{jobs = 'RNG', path = 'DefaultAmmo', level = 'required',
	use = 'ammo per weapon or weapon type: AmmoMode Auto keeps it stocked', missing = 'Auto stocks nothing'}
core.gear_input{jobs = 'COR', path = 'ammo_plan',
	use = 'what Auto stocks per weapon set (ammo_plan[<weapon set>])', missing = 'Auto uses gear.RAbullet / gear.MAbullet'}
core.gear_input{jobs = 'COR RNG', path = 'sets.midcast.RA.Aftermath',
	use = 'aftermath sets per gun (.Lv1-3)', missing = 'no aftermath layer'}
core.gear_input{jobs = 'COR RNG', path = 'sets.midcast.RA.PDL',
	use = 'ranged PDL layer (Ctrl+Alt+F9)', missing = 'no ranged PDL layer'}

-- Jobs without their own ranged layers (anything but COR/RNG) still get PDL on ranged attacks.
core.on('post_midcast', function(spell)
	if spell.action_type == 'Ranged Attack' and not core.ranged.owned then core.pdl.ranged() end
end)

core.command('shots', function(args)
	local sub = args[2] and args[2]:lower()
	if sub == 'reset' then core.ranged.reset(); msg('shot counts cleared')
	elseif sub == 'log' then core.ranged.log = not core.ranged.log; msg('multi-shot messages '..(core.ranged.log and 'on' or 'off'))
	else core.ranged.report() end
end, 'shots [reset|log]: multi-shot rates and aftermath')

core.command('ammo', function(args)
	if args[2] and args[2]:lower() == 'now' then
		if not core.ammo.check(true) then msg('ammo: nothing to restock right now') end
	else core.ammo.status() end
end, 'ammo [now]: stock status, or restock now')
