-- Setup vars that are user-dependent.  Can override this function in a sidecar file.
function character_user_job_setup()
    state.OffenseMode:options('Normal', 'DT', 'Acc')
    state.RangedMode:options('Normal', 'Acc')
    state.WeaponskillMode:options('Match','Normal', 'Acc','Proc')
    state.CastingMode:options('Normal', 'Resistant')
    state.IdleMode:options('Normal', 'PDT', 'Refresh')
	state.HybridMode:options('Normal','DT')
	state.ExtraMeleeMode = M{['description']='Extra Melee Mode', 'None'}
	state.Weapons:options('Default','SavageBlade','Earp', 'EarpAcc','DeathPenalty', 'DeathPenalty2', 'ArmageddonSortie', 'ArmageddonOngo','ArmageddonOngoTP', 'Aeolian', 'Fomalhaut')
	state.CompensatorMode:options('Always','300','1000','Never')

    gear.RAbullet = "Chrono Bullet"
    gear.WSbullet = "Bayeux bullet"
    gear.MAbullet = "Living Bullet" --For MAB WS, do not put single-use bullets here.
    gear.QDbullet = "Hauksbok Bullet"
    options.ammo_warning_limit = 15

	

    -- Additional local binds
	send_command('bind ^` gs c cycle ElementalMode')
	send_command('bind @` gs c cycle QuickDrawMode')
	
	
	send_command('bind ^@!\\\\ gs c toggle LuzafRing')
	send_command('bind @f7 gs c toggle RngHelper')

	send_command('bind @pause roller roll')

    select_default_macro_book()
end

-- Define sets and vars used by this job file.
function init_gear_sets()
    --------------------------------------
    -- Start defining the sets
    --------------------------------------

    -- Precast Sets

    -- Precast sets to enhance JAs

	sets.precast.JA['Triple Shot'] = {body="Chasseur's Frac +3"}
    sets.precast.JA['Snake Eye'] = {legs="Lanun Trews +3"}
    sets.precast.JA['Wild Card'] = {feet="Lanun Bottes +4"}
    sets.precast.JA['Random Deal'] = {body="Lanun Frac +4"}
    sets.precast.FoldDoubleBust = {hands="Lanun Gants +4"}

    sets.precast.CorsairRoll = {    
    head={ name="Lanun Tricorne +2", augments={'Enhances "Winning Streak" effect',}},
    body="Chasseur's Frac +3",
    hands="Chasseur's Gants +3",
    legs={ name="Lanun Trews +3", augments={'Enhances "Snake Eye" effect',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck="Regal Necklace",}

    sets.precast.LuzafRing = {ring1="Luzaf's Ring"}
    
    sets.precast.CorsairRoll["Caster's Roll"] = set_combine(sets.precast.CorsairRoll, {legs="Chas. Culottes +3"})
    sets.precast.CorsairRoll["Courser's Roll"] = set_combine(sets.precast.CorsairRoll, {feet="Chass. Bottes +3"})
    sets.precast.CorsairRoll["Blitzer's Roll"] = set_combine(sets.precast.CorsairRoll, {head="Chass. Tricorne +3"})
    sets.precast.CorsairRoll["Tactician's Roll"] = set_combine(sets.precast.CorsairRoll, {body="Chasseur's Frac +3"})
    sets.precast.CorsairRoll["Allies' Roll"] = set_combine(sets.precast.CorsairRoll, {hands="Chasseur's Gants +3"})
    
    sets.precast.CorsairShot = {    ammo=gear.QDbullet,
    head="Ikenga's hat",
    body={ name="Lanun Frac +4", augments={'Enhances "Loaded Deck" effect',}},
    hands={ name="Carmine Fin. Ga. +1", augments={'Rng.Atk.+20','"Mag.Atk.Bns."+12','"Store TP"+6',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet="Chass. Bottes +3",
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Orpheus's Sash",
    left_ear="Friomisi Earring",
    right_ear="Crematio earring",
    left_ring="Acumen Ring",
    right_ring="Dingir Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},}
		
	sets.precast.CorsairShot.Damage = { ammo=gear.QDbullet,
    head="Nyame Helm",
    body={ name="Lanun Frac +4", augments={'Enhances "Loaded Deck" effect',}},
    hands={ name="Carmine Fin. Ga. +1", augments={'Rng.Atk.+20','"Mag.Atk.Bns."+12','"Store TP"+6',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet="Chass. Bottes +3",
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Orpheus's Sash",
    left_ear="Friomisi Earring",
    right_ear="Crematio earring",
    left_ring="Acumen Ring",
    right_ring="Dingir Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','AGI+10','Weapon skill damage +10%','Damage taken-5%',}},}
	
    sets.precast.CorsairShot.Proc = {  ammo=gear.QDbullet,
    head="Nyame Helm",
    body={ name="Lanun Frac +4", augments={'Enhances "Loaded Deck" effect',}},
    hands={ name="Carmine Fin. Ga. +1", augments={'Rng.Atk.+20','"Mag.Atk.Bns."+12','"Store TP"+6',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Eschan Stone",
    left_ear="Friomisi Earring",
    right_ear="Crematio earring",
    left_ring="Acumen Ring",
    right_ring="Dingir Ring",}

    sets.precast.CorsairShot['Light Shot'] = {ammo=gear.QDbullet,
    head="Nyame Helm",
    body={ name="Lanun Frac +4", augments={'Enhances "Loaded Deck" effect',}},
    hands={ name="Carmine Fin. Ga. +1", augments={'Rng.Atk.+20','"Mag.Atk.Bns."+12','"Store TP"+6',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Orpheus's Sash",
    left_ear="Friomisi Earring",
    right_ear="Crematio earring",
    left_ring="Weatherspoon Ring",
    right_ring="Dingir Ring",}

    sets.precast.CorsairShot['Dark Shot'] = set_combine(sets.precast.CorsairShot['Light Shot'], {feet="Chass. Bottes +3"})

    -- Waltz set (chr and vit) // Empty for now
    sets.precast.Waltz = {}
        
    -- Don't need any special gear for Healing Waltz.
    sets.precast.Waltz['Healing Waltz'] = {}

    -- Fast cast sets for spells
    
    sets.precast.FC = {
head={ name="Herculean Helm", augments={'"Mag.Atk.Bns."+15','"Fast Cast"+5','Mag. Acc.+7',}},
    body={ name="Herculean Vest", augments={'"Cure" potency +2%','"Store TP"+4','"Fast Cast"+7','Accuracy+14 Attack+14',}},
    hands={ name="Leyline Gloves", augments={'Accuracy+15','Mag. Acc.+15','"Mag.Atk.Bns."+15','"Fast Cast"+3',}},
    legs={ name="Herculean Trousers", augments={'Magic dmg. taken -1%','"Fast Cast"+5','Accuracy+16 Attack+16',}},
    feet={ name="Herculean Boots", augments={'"Fast Cast"+6','MND+3',}},
    neck="Baetyl Pendant",
    waist="Fotia Belt",
    left_ear="Loquac. Earring",
    right_ear="Etiolation Earring",
    left_ring="Prolix Ring",
    right_ring="Lebeche Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},}

    sets.precast.FC.Utsusemi = set_combine(sets.precast.FC, {neck="Magoraga Beads",body="Passion Jacket"})
	
	sets.precast.FC.Cure = set_combine(sets.precast.FC, {ear2="Mendi. Earring"})

    sets.precast.RA = {
    ammo="Chrono Bullet",
    head="Chass. Tricorne +3",
    body="Laksa. Frac +3",
    hands={ name="Carmine Fin. Ga. +1", augments={'Rng.Atk.+20','"Mag.Atk.Bns."+12','"Store TP"+6',}},
    legs={ name="Adhemar Kecks +1", augments={'AGI+12','"Rapid Shot"+13','Enmity-6',}},
    feet="Meg. Jam. +2",
    waist="Impulse belt",
    right_ring="Crepuscular Ring",
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    right_ear={ name="Chas. Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},    
back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','"Snapshot"+10',}},}
		

    sets.precast.RA.Acc = {ammo="Chrono Bullet",
    head="Chass. Tricorne +3",
    body="Laksa. Frac +3",
    hands={ name="Carmine Fin. Ga. +1", augments={'Rng.Atk.+20','"Mag.Atk.Bns."+12','"Store TP"+6',}},
    legs={ name="Adhemar Kecks +1", augments={'AGI+12','"Rapid Shot"+13','Enmity-6',}},
    feet="Meg. Jam. +2",
    waist="Impulse belt",
    right_ring="Crepuscular Ring",
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    right_ear={ name="Chas. Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','"Snapshot"+10',}},}
		
	sets.precast.RA.Flurry = set_combine(sets.precast.RA, {})
	sets.precast.RA.Flurry2 = set_combine(sets.precast.RA, {    legs={ name="Pursuer's Pants", augments={'AGI+10','"Rapid Shot"+10','"Subtle Blow"+7',}},
    feet={ name="Pursuer's Gaiters", augments={'Rng.Acc.+10','"Rapid Shot"+10','"Recycle"+15',}},})

       
    -- Weaponskill sets
    -- Default set for any weaponskill that isn't any more specifically defined
    sets.precast.WS = {		ammo=gear.RAbullet,
    head="Nyame Helm",
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Digni. Earring",
    left_ring="Cornelia's Ring",
    right_ring="Chirich Ring +1",
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Magic Damage +10','Weapon skill damage +10%','Damage taken-5%',}},}
		
    sets.precast.WS.Acc = {
    head="Nyame Helm",
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Digni. Earring",
    left_ring="Cornelia's Ring",
    right_ring="Chirich Ring +1",
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Magic Damage +10','Weapon skill damage +10%','Damage taken-5%',}},}		
		
    sets.precast.WS.Proc = {}
		
    -- Specific weaponskill sets.  Uses the base set if an appropriate WSMod version isn't found.

    sets.precast.WS['Requiescat'] = set_combine(sets.precast.WS, {head="Carmine Mask +1",ring2="Rufescent Ring",legs="Carmine Cuisses +1",feet="Carmine Greaves +1"})

	sets.precast.WS['Savage Blade'] = {ammo=gear.WSbullet,
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands="Chasseur's Gants +3",
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck="Rep. Plat. Medal",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Moonshade earring",
right_ear={ name="Chas. Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},    
    left_ring="Cornelia's Ring",
    right_ring="Regal Ring",
    back={ name="Camulus's Mantle", augments={'STR+20','Accuracy+20 Attack+20','STR+10','Weapon skill damage +10%',}},}

    sets.precast.WS['Savage Blade'].Acc = {ammo=gear.WSbullet,
    head="Chass. Tricorne +3",
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Gazu Bracelets +1", augments={'Path: A',}},
    legs="Chas. Culottes +3",
    feet="Chass. Bottes +3",
    neck="Rep. Plat. Medal",
    waist="Eschan Stone",
    left_ear="Telos Earring",
    right_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    left_ring="Cornelia's Ring",
    right_ring="Chirich Ring +1",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','"Dbl.Atk."+10','Damage taken-5%',}},}

sets.precast.WS['Exenterator'] = {ammo=gear.WSbullet,
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands="Chasseur's Gants +3",
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck="Rep. Plat. Medal",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    left_ring="Cornelia's Ring",
    right_ring="Chirich Ring +1",
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Magic Damage +10','Weapon skill damage +10%','Damage taken-5%',}},}

    sets.precast.WS['Exenterator'].Acc = {ammo=gear.WSbullet,
    head="Chass. Tricorne +3",
    body="Chasseur's Frac +3",
    hands={ name="Gazu Bracelets +1", augments={'Path: A',}},
    legs="Chas. Culottes +3",
    feet="Chass. Bottes +3",
    neck="Null loop",
    waist="Null belt",
    left_ear="Telos Earring",
    right_ear="Dignitary's earring",
    left_ring={ name="Cacoethic Ring +1", augments={'Path: A',}},
    right_ring="Chirich Ring +1",
    back="Null Shawl",}
	
    sets.precast.WS['Last Stand'] = {ammo=gear.RAbullet,
    head={ name="Nyame Helm", augments={'Path: B',}},
    body="Ikenga's Vest",
    hands="Chasseur's Gants +3",
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Nyame Sollerets", augments={'Path: B',}},
    neck="Fotia Gorget",
    waist="Yemaya belt",
    left_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    right_ear="Ishvara earring",
    left_ring="Dingir ring",
    right_ring="Cornelia's Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','AGI+10','Weapon skill damage +10%',}},}

    sets.precast.WS['Last Stand'].Acc = {ammo=gear.WSbullet,
    head="Chass. Tricorne +3",
    body="Chasseur's Frac +3",
    hands="Chasseur's Gants +3",
    legs="Chas. Culottes +3",
    feet="Chass. Bottes +3",
    neck="Null loop",
    waist="Null belt",
    left_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    right_ear="Telos Earring",
    left_ring="Hajduk Ring +1",
    left_ring={ name="Cacoethic Ring +1", augments={'Path: A',}},
    back="Null Shawl",}
		
    sets.precast.WS['Detonator'] = sets.precast.WS['Last Stand']
    sets.precast.WS['Detonator'].Acc = sets.precast.WS['Last Stand'].Acc
    sets.precast.WS['Slug Shot'] = sets.precast.WS['Last Stand']
    sets.precast.WS['Slug Shot'].Acc = sets.precast.WS['Last Stand'].Acc
    sets.precast.WS['Numbing Shot'] = sets.precast.WS['Last Stand']
    sets.precast.WS['Numbing Shot'].Acc = sets.precast.WS['Last Stand'].Acc
    sets.precast.WS['Sniper Shot'] = sets.precast.WS['Last Stand']
    sets.precast.WS['Sniper Shot'].Acc = sets.precast.WS['Last Stand'].Acc
    sets.precast.WS['Split Shot'] = sets.precast.WS['Last Stand']
    sets.precast.WS['Split Shot'].Acc = sets.precast.WS['Last Stand'].Acc
    sets.precast.WS['Terminus'] = sets.precast.WS['Last Stand']
    sets.precast.WS['Terminus'].Acc = sets.precast.WS['Last Stand'].Acc
	
    sets.precast.WS['Leaden Salute'] = {    ammo=gear.MAbullet,
        head="Pixie Hairpin +1",
    body={ name="Lanun Frac +4", augments={'Enhances "Loaded Deck" effect',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Orpheus's Sash",
    left_ear="Friomisi Earring",
    right_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},
}

    sets.precast.WS['Aeolian Edge'] = {ammo=gear.MAbullet,
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Lanun Frac +4", augments={'Enhances "Loaded Deck" effect',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Hachirin-no-Obi",
    left_ear="Friomisi Earring",
    right_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    left_ring="Cornelia's Ring",
    right_ring="Dingir Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},}

    sets.precast.WS['Wildfire'] = {ammo=gear.MAbullet,
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Lanun Frac +4", augments={'Enhances "Loaded Deck" effect',}},
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Orpheus's Sash",
    left_ear="Friomisi Earring",
    right_ear="Crematio Earring",
    left_ring="Dingir Ring",
    right_ring="Cornelia's Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},
}

    sets.precast.WS['Wildfire'].Acc = {ammo=gear.MAbullet,
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands={ name="Carmine Fin. Ga. +1", augments={'Rng.Atk.+20','"Mag.Atk.Bns."+12','"Store TP"+6',}},
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Orpheus's Sash",
    left_ear="Friomisi Earring",
    right_ear="Crematio Earring",
    left_ring="Dingir Ring",
    right_ring="Cornelia's Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},
}

    sets.precast.WS['Hot Shot'] = {ammo=gear.RAbullet,
    head={ name="Nyame Helm", augments={'Path: B',}},
    body={ name="Nyame Mail", augments={'Path: B',}},
    hands="Chasseur's Gants +3",
    legs={ name="Nyame Flanchard", augments={'Path: B',}},
    feet={ name="Lanun Bottes +4", augments={'Enhances "Wild Card" effect',}},
    neck="Fotia Gorget",
    waist="Orpheus's Sash",
    left_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    right_ear="Friomisi Earring",
    left_ring="Dingir Ring",
    right_ring="Cornelia's Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},
}

    sets.precast.WS['Hot Shot'].Acc = sets.precast.WS['Hot Shot']

		
		--Because omen skillchains.
    sets.precast.WS['Burning Blade'] = {ammo=gear.RAbullet,
    head="Malignance Chapeau",
    body="Malignance Tabard",
    hands="Malignance Gloves",
    legs="Malignance Tights",
    feet="Malignance Boots",
    neck="Fotia Gorget",
    waist="Fotia Belt",
    left_ear={ name="Moonshade Earring", augments={'Accuracy+4','TP Bonus +250',}},
    right_ear="Telos Earring",
    left_ring="Vocane Ring",
    right_ring="Murky ring",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dbl.Atk."+10','Damage taken-5%',}},}

	-- Swap to these on Moonshade using WS if at 3000 TP
	sets.MaxTP = {}
	sets.AccMaxTP = {}
        
    -- Midcast Sets
    sets.midcast.FastRecast = {
    head={ name="Herculean Helm", augments={'"Mag.Atk.Bns."+15','"Fast Cast"+5','Mag. Acc.+7',}},
    body={ name="Herculean Vest", augments={'"Cure" potency +2%','"Store TP"+4','"Fast Cast"+7','Accuracy+14 Attack+14',}},
    hands={ name="Leyline Gloves", augments={'Accuracy+15','Mag. Acc.+15','"Mag.Atk.Bns."+15','"Fast Cast"+3',}},
    legs={ name="Herculean Trousers", augments={'Magic dmg. taken -1%','"Fast Cast"+5','Accuracy+16 Attack+16',}},
    feet={ name="Herculean Boots", augments={'"Fast Cast"+6','MND+3',}},
    neck="Baetyl Pendant",
    waist="Fotia Belt",
    left_ear="Loquac. Earring",
    right_ear="Etiolation Earring",
    left_ring="Prolix Ring",
    right_ring="Lebeche Ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Mag. Acc+20 /Mag. Dmg.+20','AGI+10','Weapon skill damage +10%','Mag. Evasion+15',}},}

sets.midcast.Absorb = {head="Chass. Tricorne +3",
    body="Chasseur's Frac +3",
    hands="Chasseur's Gants +3",
    legs="Chas. Culottes +3",
    feet="Chass. Bottes +3",
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Null belt",
    left_ear="Crep. Earring",
    right_ear={ name="Chas. Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},
    left_ring={ name="Metamor. Ring +1", augments={'Path: A',}},
    right_ring="Stikini Ring +1",
    back="Null Shawl",
}
        
    -- Specific spells

	sets.midcast.Cure = {
        head="Carmine Mask +1",neck="Phalaina Locket",ear1="Enchntr. Earring +1",ear2="Mendi. Earring",
        body="Dread Jupon",hands="Leyline Gloves",ring1="Janniston Ring",ring2="Lebeche Ring",
        back="Solemnity Cape",waist="Flume Belt +1",legs="Carmine Cuisses +1",feet="Carmine Greaves +1"}
	
	sets.Self_Healing = {neck="Phalaina Locket",hands="Buremte Gloves",ring2="Kunaji Ring",waist="Gishdubar Sash"}
	sets.Cure_Received = {neck="Phalaina Locket",hands="Buremte Gloves",ring2="Kunaji Ring",waist="Gishdubar Sash"}
	sets.Self_Refresh = {waist="Gishdubar Sash"}
	
    sets.midcast.Utsusemi = sets.midcast.FastRecast

    -- Ranged gear
    sets.midcast.RA = {
    head="Malignance Chapeau",
    body="Malignance Tabard",
    hands="Ikenga's Gloves",
    legs="Chas. Culottes +3",
    feet="Ikenga's Clogs",
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Tellen Belt",
    left_ear="Telos Earring",
    right_ear="Crep. Earring",
    left_ring="Dingir Ring",
    right_ring={ name="Cacoethic Ring +1", augments={'Path: A',}},
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Rng.Acc.+10','"Store TP"+10',}},}

    sets.midcast.RA.Acc = {
    head="Chass. Tricorne +3",
    body="Chasseur's Frac +3",
    hands="Chasseur's Gants +3",
    legs="Chas. Culottes +3",
    feet="Chass. Bottes +3",
    neck="Iskur Gorget",
    waist="Tellen Belt",
    left_ear="Telos Earring",
    right_ear="Beyla Earring",
    left_ring="Hajduk Ring +1",
    right_ring={ name="Cacoethic Ring +1", augments={'Path: A',}},
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Rng.Acc.+10','"Store TP"+10',}},}


	-- Aftermath sets, per gun (layered on top of the ranged set while that gun's aftermath is up).
	-- Most specific first: .Lv3 / .Lv2 / .Lv1, then the gun's own table for any level. Empty = no change.
	-- Death Penalty (Mythic, Leaden Salute): Lv.1 R.Acc+, Lv.2 R.Atk+, Lv.3 occasionally double (40%) or triple (20%) damage.
	-- Armageddon (Empyrean, Wildfire): chance of triple damage (Lv.2 40%, Lv.3 50%).
	-- Fomalhaut (Aeonic, Last Stand): skillchain and magic burst damage +3% to +10%.
	-- Earp (Prime, Terminus).
	sets.midcast.RA.Aftermath = {}
	sets.midcast.RA.Aftermath['Death Penalty'] = {}
	sets.midcast.RA.Aftermath['Armageddon'] = {}
	sets.midcast.RA.Aftermath['Fomalhaut'] = {}
	sets.midcast.RA.Aftermath['Earp'] = {}
	sets.midcast.RA.Aftermath['Death Penalty'].Lv3 = {
   head="Meghanada Visor +2",
    body="Meg. Cuirie +2",
    hands="Chasseur's Gants +3",
    legs="Darraigner's Brais",
    feet="Osh. Leggings +1",
    neck={ name="Comm. Charm +2", augments={'Path: A',}},
    waist="Kwahu Kachina Belt +1",
    left_ear="Telos Earring",
    right_ear={ name="Chas. Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},    left_ring="Dingir ring",
    right_ring="Begrudging ring",
    back={ name="Camulus's Mantle", augments={'AGI+20','Rng.Acc.+20 Rng.Atk.+20','Rng.Acc.+10','"Store TP"+10',}},
}

		
	sets.buff['Triple Shot'] = {head="Oshosi Mask +1", body="Chasseur's Frac +3", hands="Lanun Gants +4", feet="Osh. Leggings +1"}
    
    -- Sets to return to when not performing an action.
	
	sets.DayIdle = {}
	sets.NightIdle = {}
	
	sets.buff.Doom = set_combine(sets.buff.Doom, {    head="Malignance Chapeau",
    body="Malignance Tabard",
    hands="Malignance Gloves",
    legs="Malignance Tights",
    feet="Malignance Boots",
    neck="Nicander's Necklace",
    waist="Gishdubar Sash",
    left_ear="Cessance Earring",
    right_ear="Brutal Earring",
    left_ring="Eshmun's Ring",
    right_ring="Eshmun's Ring",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dbl.Atk."+10','Damage taken-5%',}},})
    
    -- Resting sets
    sets.resting = {}
    

    -- Idle sets
    sets.idle = {ammo=gear.RAbullet,
    head="Chass. Tricorne +3",
    body="Malignance Tabard",
    hands="Chasseur's Gants +3",
    legs="Chas. Culottes +3",
    feet="Malignance Boots",
    neck="Loricate torque +1",
    waist="Null belt",
    left_ear="Sanare Earring",
right_ear={ name="Chas. Earring +2", augments={'System: 1 ID: 1676 Val: 0','Accuracy+16','Mag. Acc.+16','Crit.hit rate+6','STR+7 AGI+7',}},    
left_ring="Murky ring",
    right_ring="Chirich Ring +1",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','"Dbl.Atk."+10','Damage taken-5%',}},}
		
    sets.idle.PDT = {ammo=gear.RAbullet,
    head="Malignance Chapeau",
    body="Malignance Tabard",
    hands="Malignance Gloves",
    legs="Malignance Tights",
    feet="Malignance Boots",
    neck="Loricate Torque +1",
    waist="Reiki Yotai",
    left_ear="Sanare Earring",
    right_ear="Infused Earring",
    left_ring="Vocane Ring",
    right_ring="Murky ring",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dbl.Atk."+10','Damage taken-5%',}},}
		
    sets.idle.Refresh = {ammo=gear.RAbullet,
    head="Rawhide Mask",
    body="Malignance Tabard",
    hands="Malignance Gloves",
    legs="Malignance Tights",
    feet="Malignance Boots",
    neck="Loricate Torque +1",
    waist="Reiki Yotai",
    left_ear="Sanare Earring",
    right_ear="Infused Earring",
    left_ring="Stikini Ring +1",
    right_ring="Stikini Ring +1",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dbl.Atk."+10','Damage taken-5%',}},}
    
    -- Defense sets
    sets.defense.PDT = {ammo=gear.RAbullet,
    head="Malignance Chapeau",
    body="Malignance Tabard",
    hands="Malignance Gloves",
    legs="Malignance Tights",
    feet="Malignance Boots",
    neck="Loricate Torque +1",
    waist="Reiki Yotai",
    left_ear="Sanare Earring",
    right_ear="Infused Earring",
    left_ring="Vocane Ring",
    right_ring="Murky ring",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dbl.Atk."+10','Damage taken-5%',}},}

    sets.defense.MDT = {ammo=gear.RAbullet,
    head="Malignance Chapeau",
    body="Malignance Tabard",
    hands="Malignance Gloves",
    legs="Malignance Tights",
    feet="Malignance Boots",
    neck="Bathy Choker +1",
    waist="Reiki Yotai",
    left_ear="Sanare Earring",
    right_ear="Infused Earring",
    left_ring="Vocane Ring",
    right_ring="Murky ring",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dbl.Atk."+10','Damage taken-5%',}},}
		
    sets.defense.MEVA = {ammo=gear.RAbullet,
    head="Malignance Chapeau",
    body="Malignance Tabard",
    hands="Malignance Gloves",
    legs="Malignance Tights",
    feet="Malignance Boots",
    neck="Bathy Choker +1",
    waist="Reiki Yotai",
    left_ear="Sanare Earring",
    right_ear="Infused Earring",
    left_ring="Vocane Ring",
    right_ring="Murky ring",
    back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','Accuracy+10','"Dbl.Atk."+10','Damage taken-5%',}},}

    sets.Kiting = {legs="Carmine Cuisses +1"}
	sets.TreasureHunter = set_combine(sets.TreasureHunter, {waist="Chaac Belt"})
	sets.DWMax = {ear1="Dudgeon Earring",ear2="Heartseeker Earring",body="Adhemar Jacket +1",hands="Floral Gauntlets",waist="Reiki Yotai"}

	-- Weapons sets
	sets.weapons.Default = {main={ name="Rostam", augments={'Path: C',}},sub="Rostam",range="Death Penalty"}
	sets.weapons.SavageBlade = {main="Naegling",sub="Gleti's knife",range="Anarchy +2"}
        sets.weapons.Earp = {main={ name="Rostam", augments={'Path: A',}}, sub="Crepuscular knife",range="Earp"}
        sets.weapons.EarpAcc = {main={ name="Rostam", augments={'Path: A',}},sub="Kustawi +1",range="Earp"}
	sets.weapons.DeathPenalty = {main="Naegling",sub="Tauret",range="Death Penalty"}
	sets.weapons.DeathPenalty2 = {main={ name="Rostam", augments={'Path: A',}},sub="Naegling",range="Death Penalty"}
        sets.weapons.ArmageddonSortie = {main={ name="Rostam", augments={'Path: A',}},sub="Kustawi +1",range="Armageddon"}
        sets.weapons.ArmageddonOngo = {main={ name="Rostam", augments={'Path: C',}},sub="Tauret",range="Armageddon"}
        sets.weapons.ArmageddonOngoTP = {main={ name="Rostam", augments={'Path: A',}},sub="Tauret",range="Armageddon"}
	sets.weapons.Aeolian = {main="Tauret",sub={ name="Rostam", augments={'Path: A',}},range="Anarchy +2"}
        sets.weapons.Fomalhaut = {main="Blurred Knife +1",sub="Nusku shield",range="Fomalhaut"}
        sets.weapons.Fomalhaut2 = {main="Gleti's knife",sub="Kustawi +1",range="Fomalhaut"}

	
    -- Engaged sets

    -- Variations for TP weapon and (optional) offense/defense modes.  Code will fall back on previous
    -- sets if more refined versions aren't defined.
    -- If you create a set with both offense and defense modes, the offense mode should be first.
    -- EG: sets.engaged.Dagger.Accuracy.Evasion
    
    -- Normal melee group
    sets.engaged = {
    head="Chass. Tricorne +3",
    body={ name="Adhemar Jacket +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    hands={ name="Adhemar Wrist. +1", augments={'DEX+12','AGI+12','Accuracy+20',}},
    legs={ name="Samnuha Tights", augments={'STR+8','DEX+9','"Dbl.Atk."+3','"Triple Atk."+2',}},
    feet="Malignance Boots",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Crepuscular earring",
    left_ring="Epona's Ring",
    right_ring="Chirich Ring +1",
   back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','"Dbl.Atk."+10','Damage taken-5%',}},}
		
    sets.engaged.DT = {
    head="Malignance chapeau",
    body="Malignance Tabard",
    hands={ name="Nyame Gauntlets", augments={'Path: B',}},
    legs="Chas. Culottes +3",
    feet="Malignance Boots",
    neck="Iskur Gorget",
    waist={ name="Sailfi Belt +1", augments={'Path: A',}},
    left_ear="Telos Earring",
    right_ear="Brutal earring",
    left_ring="Murky ring",
    right_ring="Chirich Ring +1",
   back={ name="Camulus's Mantle", augments={'DEX+20','Accuracy+20 Attack+20','"Dbl.Atk."+10','Damage taken-5%',}},}


	-- New in Selindrile 2026 (added by the port). Empty until you add gear; safe to leave empty.
	sets.precast.CorsairRoll.Recast = {}  -- RollMode Recast: roll gear when you want fast recast
	sets.precast.CorsairRoll.Weak = {}    -- RollMode Weak: minimal roll gear
	sets.TrueShot = {}                    -- worn when the target is in the True Shot sweet spot (TrueShotMode)

	-- F9 overrides (added 2026-12-11). Fill these in; until then they match your base set.
	sets.engaged.Acc = set_combine(sets.engaged, {})  -- high accuracy override (Sortie basement)
	sets.midcast.Absorb.Acc = {}   -- enfeebling accuracy override (F9 = Acc)
end

-- Select default macro book on initial load or subjob change.
function select_default_macro_book()
    if player.sub_job == 'NIN' then
        set_macro_page(4, 2)
    elseif player.sub_job == 'DNC' then
		set_macro_page(4, 2)
    elseif player.sub_job == 'RNG' then
        set_macro_page(4, 2)
    elseif player.sub_job == 'DRG' then
        set_macro_page(4, 2)
    else
        set_macro_page(4, 2)
    end
end

function user_job_lockstyle()
	if player.equipment.main == nil or player.equipment.main == 'empty' then
		windower.chat.input('/lockstyleset 95')
	elseif res.items[get_item_id_by_name(player.equipment.main)].skill == 3 then --Sword in main hand.
		if player.equipment.sub == nil or player.equipment.sub == 'empty' then --Sword/Nothing.
				windower.chat.input('/lockstyleset 95')
		elseif res.items[get_item_id_by_name(player.equipment.sub)].shield_size then --Sword/Shield
				windower.chat.input('/lockstyleset 95')
		elseif res.items[get_item_id_by_name(player.equipment.sub)].skill == 3 then --Sword/Sword.
			windower.chat.input('/lockstyleset 95')
		elseif res.items[get_item_id_by_name(player.equipment.sub)].skill == 2 then --Sword/Dagger.
			windower.chat.input('/lockstyleset 95')
		else
			windower.chat.input('/lockstyleset 95') --Catchall just in case something's weird.
		end
	elseif res.items[get_item_id_by_name(player.equipment.main)].skill == 2 then --Dagger in main hand.
		if player.equipment.sub == nil or player.equipment.sub == 'empty' then --Dagger/Nothing.
			windower.chat.input('/lockstyleset 95')
		elseif res.items[get_item_id_by_name(player.equipment.sub)].shield_size then --Dagger/Shield
			windower.chat.input('/lockstyleset 95')
		elseif res.items[get_item_id_by_name(player.equipment.sub)].skill == 3 then --Dagger/Sword.
			windower.chat.input('/lockstyleset 95')
		elseif res.items[get_item_id_by_name(player.equipment.sub)].skill == 2 then --Dagger/Dagger.
			windower.chat.input('/lockstyleset 95')
		else
			windower.chat.input('/lockstyleset 95') --Catchall just in case something's weird.
		end
	end
end