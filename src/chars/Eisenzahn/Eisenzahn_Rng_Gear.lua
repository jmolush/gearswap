-- Setup vars that are user-dependent.  Can override this function in a sidecar file.
function character_user_job_setup()
	state.OffenseMode:options('Normal','Acc')
	state.HybridMode:options('Normal','DTLite','DT')
	state.RangedMode:options('Normal', 'Acc')
	state.WeaponskillMode:options('Match','Normal', 'Acc')
	state.IdleMode:options('Normal', 'PDT')
	state.Weapons:options('Default','DualWeapons','DualYoichi','DualAnnihilator','DualSavageWeapons','Armageddon', 'Formalhaut', 'Earp', 'Trials')
	
	--Ikenga_vest_bonus = 190  -- It is 190 at R20. Uncomment if you need to manually adjust because you are using below R20
	
	WeaponType =  {['Fail-Not'] = "Bow",
			['Yoichinoyumi'] = "Bow",
                   	['Earp'] = "Gun",
                   	['Fomalhaut'] = "Gun",
			['Armageddon'] = "Gun",
			['Anarchy +2'] = "Gun",
			['Annihilator'] = "Gun",
			['Gastraphetes'] = "Crossbow",
                        ['Accipiter'] = "Bow",
                        ['Bow of Trials'] = "Bow",
                   }

	DefaultAmmo = {
		['Bow']  = {['Default'] = "Yoichi's Arrow",
					['WS'] = "Yoichi's Arrow",
					['Acc'] = "Yoichi's Arrow",
					['Magic'] = "Yoichi's Arrow",
					['MagicAcc'] = "Yoichi's Arrow",
					['Unlimited'] = "Hauksbok Arrow",
					['MagicUnlimited'] ="Hauksbok Arrow",
					['MagicAccUnlimited'] ="Hauksbok Arrow"},
					
		['Gun']  = {['Default'] = "Chrono Bullet",
					['WS'] = "Chrono Bullet",
					['Acc'] = "Chrono Bullet",
					['Magic'] = "Orichalc. Bullet",
					['MagicAcc'] = "Orichalc. Bullet",
					['Unlimited'] = "Hauksbok Bullet",
					['MagicUnlimited'] = "Hauksbok Bullet",
					['MagicAccUnlimited'] ="Animikii Bullet"},
					
		['Crossbow'] = {['Default'] = "Quelling Bolt",
						['WS'] = "Quelling Bolt",
						['Acc'] = "Quelling Bolt",
						['Magic'] = "Quelling Bolt",
						['MagicAcc'] = "Quelling Bolt",
						['Unlimited'] = "Hauksbok Bolt",
						['MagicUnlimited'] = "Hauksbok Bolt",
						['MagicAccUnlimited'] ="Hauksbok Bolt"}
	}

	-- Per-weapon ammo (wins over the weapon type above): Fail-Not shoots its own Chrono Arrows.
	DefaultAmmo['Fail-Not'] = {['Default'] = "Chrono Arrow",
					['WS'] = "Chrono Arrow",
					['Acc'] = "Chrono Arrow",
					['Magic'] = "Chrono Arrow",
					['MagicAcc'] = "Chrono Arrow",
					['Unlimited'] = "Hauksbok Arrow",
					['MagicUnlimited'] = "Hauksbok Arrow",
					['MagicAccUnlimited'] = "Hauksbok Arrow"}
	
	gear.tp_ranger_jse_back = {name="Belenus's Cape",augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','"Store TP"+10',}}
	gear.wsd_ranger_jse_back = {name="Belenus's Cape",augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}}
	gear.snapshot_jse_back = {name="Belenus's Cape",augments={'"Snapshot"+10',}}
	
	    -- Additional local binds
    send_command('bind !` input /ra <t>')
	send_command('bind !backspace input /ja "Bounty Shot" <t>')
	send_command('bind @f7 gs c toggle RngHelper')
	send_command('bind @` gs c cycle SkillchainMode')
	send_command('bind !r gs c weapons MagicWeapons;gs c update')
	send_command('bind ^q gs c weapons SingleWeapon;gs c update')
	
	select_default_macro_book()

end

-- Set up all gear sets.
function init_gear_sets()
	--------------------------------------
	-- Precast sets
	--------------------------------------

	
	
	-- Precast sets to enhance JAs
	sets.TreasureHunter = set_combine(sets.TreasureHunter, {})
	sets.precast.JA['Bounty Shot'] = set_combine(sets.TreasureHunter, {hands="Amini Glove. +3"})
	sets.precast.JA['Camouflage'] = {body="Orion Jerkin +1"}
	sets.precast.JA['Scavenge'] = {feet="Orion Socks +1"}
	sets.precast.JA['Shadowbind'] = {hands="Orion Bracers +1"}
	sets.precast.JA['Sharpshot'] = {legs="Orion Braccae +3"}
	sets.precast.JA['Double Shot'] = {back=gear.tp_ranger_jse_back}


	-- Fast cast sets for spells

    sets.precast.FC = {
        head="Carmine Mask +1",neck="Baetyl Pendant",ear1="Enchntr. Earring +1",ear2="Loquac. Earring",
        body="Dread Jupon",hands="Leyline Gloves",ring1="Prolix Ring",ring2="Lebeche Ring",
        back="Moonlight Cape",waist="Flume Belt +1",legs="Rawhide Trousers",feet="Carmine Greaves +1"}

	sets.precast.FC.Utsusemi = set_combine(sets.precast.FC, {neck="Magoraga Beads",body="Passion Jacket"})


	-- Ranged sets (snapshot)
	
	sets.precast.RA = {
                head="Orion Beret +4",
		body="Amini Caban +3",hands="Carmine Fin. Ga. +1",ring1="Crepuscular Ring", --11
		back={name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Snapshot +10',}},waist="Yemaya Belt",legs="Pursuer's Pants",feet="Meg. Jam. +2"}
		
	sets.precast.RA.Flurry = set_combine(sets.precast.RA, {legs="Adhemar Kecks +1"})
	sets.precast.RA.Flurry2 = set_combine(sets.precast.RA, {legs="Adhemar Kecks +1", feet="Arcadian socks +3"})


	-- Weaponskill sets
	-- Default set for any weaponskill that isn't any more specifically defined
    sets.precast.WS = {
    head="Orion Beret +4",
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Arc. Braccae +4",
    feet="Amini Bottillons +3",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}
		
    sets.precast.WS.Acc = {
    head="Orion Beret +4",
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Arc. Braccae +4",
    feet="Amini Bottillons +3",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Savage Blade'] = { 
    head="Orion Beret +4",
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Arc. Braccae +4",
    feet="Amini Bottillons +3",
    neck="Rep. Plat. Medal",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Moonshade earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Chirich Ring +1",
    right_ring="Cornelia's Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Wildfire'] = { 
    ammo="Living Bullet",
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Nyame Sollerets", augments={'Path: B',}},
    neck={ name="Scout's Gorget +2", augments={'Path: A',}},
    waist="Yemaya Belt",
    left_ear="Moonshade earring",
    right_ear="Friomisi Earring",
    left_ring="Dingir Ring",
    right_ring="Cornelia's Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Wildfire'].Acc = {

    ammo="Living Bullet",
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Nyame Sollerets", augments={'Path: B',}},
    neck={ name="Scout's Gorget +2", augments={'Path: A',}},
    waist="Yemaya Belt",
    left_ear="Moonshade earring",
    right_ear="Friomisi Earring",
    left_ring="Dingir Ring",
    right_ring="Cornelia's Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}
		
    sets.precast.WS['Aeolian Edge'] = {ammo="Living Bullet",
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Nyame Sollerets", augments={'Path: B',}},
    neck={ name="Scout's Gorget +2", augments={'Path: A',}},
    waist="Yemaya Belt",
    left_ear="Moonshade earring",
    right_ear="Friomisi Earring",
    left_ring="Dingir Ring",
    right_ring="Cornelia's Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}
		
    sets.precast.WS['Trueflight'] = {
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Nyame Sollerets", augments={'Path: B',}},
    neck="Scout's Gorget +2",
    waist="Hachirin-no-Obi",
    left_ear="Friomisi Earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Weatherspoon ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Trueflight'].Acc = {
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Nyame Sollerets", augments={'Path: B',}},
    neck="Scout's Gorget +2",
    waist="Eschan Stone",
    left_ear="Friomisi Earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Weatherspoon ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Namas Arrow'] = {
    head="Orion Beret +4",
    body="Amini Caban +3",
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Arc. Braccae +4",
    feet={ name="Nyame Sollerets", augments={'Path: B',}},
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Moonshade earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Dulling Arrow'] = {
    head="Malignance Chapeau",
    body="Amini Caban +3",
    hands="Amini Glovelettes +3",
    legs="Amini Bragues +3",
    feet="Tatenashi sune-ate +1",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Moonshade earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Hajduk ring +1",
    right_ring="Dingir Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Coronach'] = {
    head="Orion Beret +4",
    body="Amini Caban +3",
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Arc. Braccae +4",
    feet="Amini Bottillons +3",
    neck="Fotia Gorget",
    waist="Yemaya belt",
    left_ear="Moonshade earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Last Stand'] = {
    head="Orion Beret +4",
    body="Amini Caban +3",
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Arc. Braccae +4",
    feet="Amini Bottillons +3",
    neck="Scout's Gorget +2",
    waist="Yemaya belt",
    left_ear="Moonshade earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}

    sets.precast.WS['Terminus'] = {
    head="Orion Beret +4",
    body="Amini caban +3",
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Arc. Braccae +4",
    feet="Amini Bottillons +3",
    neck="Scout's Gorget +2",
    waist="Tellen belt",
    left_ear="Moonshade earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Weapon skill damage +10%',}},}
		
	-- Swap to these on Moonshade using WS if at 3000 TP
	sets.MaxTP = {left_ear="Ishvara earring"}
	sets.AccMaxTP = {}

	-- Specific weaponskill sets.  Uses the base set if an appropriate WSMod version isn't found.


	--------------------------------------
	-- Midcast sets
	--------------------------------------

	-- Fast recast for spells
	
    sets.midcast.FastRecast = {
        head="Carmine Mask +1",neck="Baetyl Pendant",ear1="Enchntr. Earring +1",ear2="Loquac. Earring",
        body="Dread Jupon",hands="Leyline Gloves",ring1="Kishar Ring",ring2="Lebeche Ring",
        back="Moonlight Cape",waist="Flume Belt +1",legs="Rawhide Trousers",feet="Carmine Greaves +1"}
		
	-- Ranged sets

    sets.midcast.RA = {
       head="Arcadian Beret +3",
    body="Ikenga's Vest",
    hands="Amini Glove. +3",
    legs="Amini Bragues +3",
    feet="Ikenga's Clogs",
    neck="Iskur Gorget",
    waist="Tellen belt",
    left_ear="Telos Earring",
    right_ear="Crep. Earring",
    left_ring="Ilabrat Ring",
    right_ring={ name="Cacoethic Ring +1", augments={'Path: A',}},
    back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','"Store TP"+10',}},}
	
    sets.midcast.RA.Acc = {       
    head="Arcadian Beret +3",
    body="Amini Caban +3",
    hands="Amini Glove. +3",
    legs="Amini Bragues +3",
    feet="Ikenga's Clogs",
    neck="Iskur Gorget",
    waist="Kwahu Kachina belt",
    left_ear="Telos Earring",
    right_ear="Beyla Earring",
    left_ring="Hajduk Ring +1",
    right_ring={ name="Cacoethic Ring +1", augments={'Path: A',}},
	back={ name="Belenus's Cape", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','"Store TP"+10',}},}
		
		
	--These sets will overlay based on accuracy level, regardless of other options.
	sets.buff.Camouflage = {body="Orion Jerkin +1"}
	sets.buff.Camouflage.Acc = {}
	-- Aftermath sets, per gun (layered on top of the ranged set while that gun's aftermath is up).
	-- Most specific first: .Lv3 / .Lv2 / .Lv1, then the gun's own table for any level. Empty = no change.
	-- Gastraphetes (Mythic, Trueflight): Lv.1 R.Acc+, Lv.2 R.Atk+, Lv.3 occasionally double or triple damage.
	-- Annihilator (Relic, Coronach): Ranged Attack+10%, Enmity-25.
	-- Yoichinoyumi (Relic, Namas Arrow): Ranged Accuracy+30, Snapshot+5.
	-- Armageddon (Empyrean, Wildfire): chance of triple damage (Lv.2 40%, Lv.3 50%).
	-- Fomalhaut (Aeonic, Last Stand): skillchain and magic burst damage +3% to +10%.
	-- Earp (Prime, Terminus).
	-- Double Shot also has per-weapon .AM variants: sets.buff['Double Shot'][Weapons][RangedMode].AM
	sets.midcast.RA.Aftermath = {}
	sets.midcast.RA.Aftermath['Gastraphetes'] = {}
	sets.midcast.RA.Aftermath['Gastraphetes'].Lv3 = {}
	sets.midcast.RA.Aftermath['Annihilator'] = {}
	sets.midcast.RA.Aftermath['Yoichinoyumi'] = {}
	sets.midcast.RA.Aftermath['Armageddon'] = {}
	sets.midcast.RA.Aftermath['Fomalhaut'] = {}
	sets.midcast.RA.Aftermath['Earp'] = {}

	sets.buff['Double Shot'] = {head="Oshosi Mask +1", body="Arc. Jerkin +3", feet="Oshosi leggings +1", back=gear.tp_ranger_jse_back}
	sets.buff['Double Shot'].Acc = {}
	sets.buff.Barrage = {hands="Orion Bracers +1"}
	
	sets.Self_Healing = {neck="Phalaina Locket",hands="Buremte Gloves",ring2="Kunaji Ring",waist="Gishdubar Sash"}
	sets.Cure_Received = {neck="Phalaina Locket",hands="Buremte Gloves",ring2="Kunaji Ring",waist="Gishdubar Sash"}
	sets.Self_Refresh = {waist="Gishdubar Sash"}
	
    sets.midcast.Utsusemi = sets.midcast.FastRecast
	
	--------------------------------------
	-- Idle/resting/defense/etc sets
	--------------------------------------

	-- Sets to return to when not performing an action.

	-- Resting sets
	sets.resting = {}

	-- Idle sets
    sets.idle = {head={ name="Arcadian Beret +3", augments={'Enhances "Recycle" effect',}},
    body="Amini Caban +3",
    hands="Amini Glove. +3",
    legs="Amini Bragues +3",
    feet="Amini Bottillons +3",
    neck="Iskur Gorget",
    waist="Tellen Belt",
    left_ear="Sanare Earring",
    right_ear={ name="Amini Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring="Chirich Ring +1",
    right_ring="Murky ring",
    back={ name="Belenus's Cape", augments={'DEX+20','Accuracy+20 Attack+20','"Dual Wield"+10','Damage taken-5%',}},}
    
    -- Defense sets
    sets.defense.PDT = {
        head="Malignance Chapeau",neck="Loricate Torque +1",ear1="Genmei Earring",ear2="Sanare Earring",
        body="Malignance Tabard",hands="Malignance Gloves",ring1="Defending Ring",ring2="Dark Ring",
        back="Moonlight Cape",waist="Flume Belt +1",legs="Malignance Tights",feet="Malignance Boots"}

    sets.defense.MDT = {
        head="Malignance Chapeau",neck="Loricate Torque +1",ear1="Genmei Earring",ear2="Sanare Earring",
        body="Malignance Tabard",hands="Malignance Gloves",ring1="Defending Ring",ring2="Shadow Ring",
        back="Moonlight Cape",waist="Carrier's Sash",legs="Malignance Tights",feet="Malignance Boots"}
		
    sets.defense.MEVA = {
        head="Malignance Chapeau",neck="Warder's Charm +1",ear1="Genmei Earring",ear2="Sanare Earring",
        body="Malignance Tabard",hands="Malignance Gloves",ring1="Defending Ring",ring2="Vengeful Ring",
        back="Moonlight Cape",waist="Carrier's Sash",legs="Malignance Tights",feet="Malignance Boots"}

    sets.Kiting = {legs="Carmine Cuisses +1"}
	sets.DayIdle = {}
	sets.NightIdle = {}
	sets.BulletPouch = {waist="Chr. Bul. Pouch"}
	
	-- Weapons sets
	sets.weapons.Default = {main="Naegling",sub="Nusku Shield",range="Gastraphetes"}
	sets.weapons.DualWeapons = {main="Malevolence",sub="Malevolence",range="Gastraphetes"}
	sets.weapons.DualSavageWeapons = {main="Naegling",sub="Ternion Dagger +1",range="Accipiter", ammo="Hauksbok Arrow"}
	sets.weapons.DualYoichi = {main="Tauret",sub="Ternion Dagger +1",range="Yoichinoyumi"}
	sets.weapons.DualAnnihilator = {main="Kustawi +1",sub="Ternion Dagger +1",range="Annihilator"}
	sets.weapons.Formalhaut= {main="Kustawi +1", sub="Ternion Dagger +1", range="Fomalhaut"}
	sets.weapons.Earp= {main="Crepuscular knife", sub="Ternion dagger +1", range="Earp"}
	sets.weapons.Armageddon = {main="Malevolence",sub="Malevolence",range="Armageddon"}
	sets.weapons.Trials = {main="Twilight knife",sub="Ternion Dagger +1",range="Sparrowhawk +3"}
	

	--------------------------------------
	-- Engaged sets
	--------------------------------------

    -- Normal melee group
    sets.engaged = {    head="Malignance chapeau",
    body={ name="Adhemar Jacket +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    hands={ name="Adhemar Wrist. +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    legs="Amini Bragues +3",
    feet={ name="Tatena. Sune. +1", augments={'Path: A',}},
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Sherida Earring",
    left_ring="Chirich Ring +1",
    right_ring="Epona's Ring",
    back={ name="Belenus's Cape", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dual Wield"+10','Damage taken-5%',}},}
    
    sets.engaged.Acc = {
		head="Dampening Tam",neck="Combatant's Torque",ear1="Cessance Earring",ear2="Telos Earring",
		body="Malignance Tabard",hands="Adhemar Wrist. +1",ring1="Epona's Ring",ring2="Petrov Ring",
		back=gear.tp_ranger_jse_back,waist="Olseni Belt",legs="Samnuha Tights",feet="Malignance Boots"}

    sets.engaged.DTLite = {
		head="Malignance chapeau",
    body="Malignance Tabard",
    hands={ name="Adhemar Wrist. +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    legs="Amini Bragues +3",
    feet="Malignance boots",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Sherida Earring",
    left_ring="Chirich Ring +1",
    right_ring="Epona's Ring",
    back={ name="Belenus's Cape", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dual Wield"+10','Damage taken-5%',}},}
		
    sets.engaged.DT = {
		head="Malignance chapeau",
    body="Malignance Tabard",
    hands="Amini glove. +3",
    legs="Amini Bragues +3",
    feet="Malignance boots",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Sherida Earring",
    left_ring="Chirich Ring +1",
    right_ring="Epona's Ring",
    back={ name="Belenus's Cape", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dual Wield"+10','Damage taken-5%',}}}

    sets.engaged.DW = {head="Amini Gapette +3",
    body={ name="Adhemar Jacket +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    hands={ name="Adhemar Wrist. +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    legs="Amini Bragues +3",
    feet={ name="Tatena. Sune. +1", augments={'Path: A',}},
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Sherida Earring",
    left_ring="Chirich Ring +1",
    right_ring="Epona's Ring",
    back={ name="Belenus's Cape", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dual Wield"+10','Damage taken-5%',}},}

    sets.engaged.DW.DTLite = {
		head="Malignance chapeau",
    body="Malignance Tabard",
    hands={ name="Adhemar Wrist. +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    legs="Amini Bragues +3",
    feet="Malignance boots",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Sherida Earring",
    left_ring="Chirich Ring +1",
    right_ring="Epona's Ring",
    back={ name="Belenus's Cape", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dual Wield"+10','Damage taken-5%',}},}
		
    sets.engaged.DW.DT = {
		head="Malignance chapeau",
    body="Malignance Tabard",
    hands={ name="Adhemar Wrist. +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    legs="Amini Bragues +3",
    feet="Malignance boots",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Sherida Earring",
    left_ring="Chirich Ring +1",
    right_ring="Epona's Ring",
    back={ name="Belenus's Cape", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dual Wield"+10','Damage taken-5%',}},}
    
    sets.engaged.DW.Acc = {
		head="Dampening Tam",neck="Combatant's Torque",ear1="Digni. Earring",ear2="Telos Earring",
		body="Adhemar Jacket +1",hands="Floral Gauntlets",ring1="Ramuh Ring +1",ring2="Ramuh Ring +1",
		back=gear.tp_ranger_jse_back,waist="Olseni Belt",legs="Meg. Chausses +2",feet="Malignance Boots"}

	--------------------------------------
	-- Custom buff sets
	--------------------------------------
	sets.buff.Doom = set_combine(sets.buff.Doom, {})

	-- New in Selindrile 2026 (added by the port). Empty until you add gear; safe to leave empty.
	sets.TrueShot = {}                    -- worn when the target is in the True Shot sweet spot (TrueShotMode)
end

-- Select default macro book on initial load or subjob change.
function select_default_macro_book()
    if player.sub_job == 'NIN' then
        set_macro_page(3, 7)
    elseif player.sub_job == 'DNC' then
		set_macro_page(3, 7)
    elseif player.sub_job == 'DRG' then
        set_macro_page(3, 7)
    else
        set_macro_page(1, 7)
    end
end