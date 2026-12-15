-- Headless check of the guns: how fast each kills. Every gun must score above the cheaper guns of its tier and every
-- gun of the tiers below (the last table), so each step of a run's ladder (GunsCore.Ladder) is a step up whatever
-- the player equipped, and no paid gun may deal a boss less than its tier's free gun. Shots are resolved as
-- WeaponService resolves them (GunsCore's pellets against the bodies' aim shapes, the pierce, the splash), from a
-- player standing still who aims at the chest of the nearest body, as the aim assist does, with the shot lined up
-- through the bodies behind it as the game lines it up (GunsCore.LineUp). A shove is only a step back here: the second
-- a shoved body then takes to get back up to speed (enemiesUpdate) is not modelled, so a shoving gun holds a crowd off
-- better than this shows. A trigger pull is a crit as the game rolls it, and a pellet that pulverizes a body goes on
-- (crowd.luau). Four readings:
--   * one Basic alone at a distance: seconds to put it down (the starters' ladder);
--   * a crowd of the round's own mix walking in from the spawn ring, kept at a count: kills a second (the same);
--   * every gun by tier and price: the geometric mean of its kills a second over five crowds, so a gun that only
--     shines in one (a sniper's pierce in a thick crowd) cannot top the list on it;
--   * beside it, its damage a second into one boss, where pierce and splash count for nothing.
-- The crowd fight itself is crowd.luau's, shared with run.luau.
-- Run from the repo root:
--   lune run tools/lune/guns.luau "$PWD" [overrides.luau]
-- `overrides.luau` returns { [gun Name] = { field = value } }, to try numbers before they go into Data/Weapons.
-- The Boulder is scored with every press timed; BOULDER_PLAIN=1 scores it on the plain rhythm (a held trigger).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local EyeBookCore = H.require("ReplicatedStorage/GlobalShared/Core/EyeBookCore")
local SpatulaCore = H.require("ReplicatedStorage/GlobalShared/Core/SpatulaCore")
local FlaskCore = H.require("ReplicatedStorage/GlobalShared/Core/FlaskCore")
local BoomboxCore = H.require("ReplicatedStorage/GlobalShared/Core/BoomboxCore")
local GuitarCore = H.require("ReplicatedStorage/GlobalShared/Core/GuitarCore")
local DiceCore = H.require("ReplicatedStorage/GlobalShared/Core/DiceCore")
local WhipCore = H.require("ReplicatedStorage/GlobalShared/Core/WhipCore")
local AxeCore = H.require("ReplicatedStorage/GlobalShared/Core/AxeCore")
local HarpoonCore = H.require("ReplicatedStorage/GlobalShared/Core/HarpoonCore")
local SharkCore = H.require("ReplicatedStorage/GlobalShared/Core/SharkCore")
local FrogCore = H.require("ReplicatedStorage/GlobalShared/Core/FrogCore")
local SkullStaffCore = H.require("ReplicatedStorage/GlobalShared/Core/SkullStaffCore")
local BoulderCore = H.require("ReplicatedStorage/GlobalShared/Core/BoulderCore")
local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
local Crowd = require("./crowd")(H)
Crowd.BoulderTimed = process.env.BOULDER_PLAIN == nil

local SEEDS = 4

local overrides = {}
if process.args[2] then overrides = luau.load(luau.compile(fs.readFile(process.args[2])))() end

-- Every area a gun has grown as the game grows it for the spaced crowd (PassivesCore.CROWD_AREA), or AREA=<k> times.
local PassivesCore = H.require("ReplicatedStorage/GlobalShared/Core/PassivesCore")
local AREA = tonumber(process.env.AREA) or PassivesCore.CROWD_AREA

local function scaledRadius(record, fields: { string })
	if not record then return nil end
	local grown = table.clone(record)
	for _, field in fields do
		if grown[field] then
			grown[field] *= AREA
		end
	end
	return grown
end

local function gunOf(step)
	local gun = table.clone(DataCore.Weapons.ById[step.Gun])
	for field, value in overrides[gun.Name] or {} do
		gun[field] = value
	end
	if AREA ~= 1 then
		if gun.SplashRadius then
			gun.SplashRadius *= AREA
		end
		gun.Chain = scaledRadius(gun.Chain, { "Radius" })
		gun.Strike = scaledRadius(gun.Strike, { "Radius" })
		gun.Stick = scaledRadius(gun.Stick, { "Radius", "RadiusPerBolt" })
		gun.Puddle = scaledRadius(gun.Puddle, { "Radius" })
		gun.AreaScale = AREA
	end
	return gun
end

-- What a gun's own burn (TGun.Marks) adds to a shot on a body it keeps hitting: lit again by every shot, the body
-- burns the shot's Strength a second for as much of the wait to the next as the fire lasts.
local function burnShare(gun): number
	for _, mark in gun.Marks or {} do
		if mark.Debuff ~= "Burn" then continue end
		return 1 + mark.Strength * math.min(gun.FireInterval, DebuffsCore.Seconds(mark))
	end
	return 1
end

-- A gun's own chill (TGun.Marks) on one body it keeps hitting, as DebuffsService lays it: what the shot fired at `at`
-- lands times (brittle, chilled through by the hits before it), and then the chill the shot lays if the body lives.
local function chillMarkOf(gun)
	for _, mark in gun.Marks or {} do
		if mark.Debuff == "Chill" then return mark end
	end
	return nil
end

local function chillScale(state, at: number): number
	return if at < (state.brittleUntil or 0) then DebuffsCore.Tune.BRITTLE_SCALE else 1
end

local function chillAfter(mark, state, at: number)
	if not mark or at < (state.respiteUntil or 0) then return end
	local tune = DebuffsCore.Tune
	state.chill = (if at >= (state.chillUntil or 0) then 0 else state.chill) + mark.Strength
	state.chillUntil = at + DebuffsCore.Seconds(mark)
	if state.chill < 1 then return end
	state.chill = 0
	state.chillUntil = 0
	state.brittleUntil = at + tune.BRITTLE_SECONDS
	state.respiteUntil = state.brittleUntil + tune.CHILL_RESPITE
end

-- Seconds to kill one Basic standing `distance` away in `round`, averaged.
-- The wait between two Boulder throws: the window's middle and the snap when every press is timed.
local function boulderInterval(gun): number
	if not Crowd.BoulderTimed then return gun.FireInterval end
	local tune = BoulderCore.Tune
	return gun.FireInterval * (tune.WINDOW_OPEN + tune.WINDOW_CLOSE) / 2 + tune.SNAP_SECONDS
end

local function timeToKill(gun, round, distance)
	local basic = DataCore.Enemies.ById[1]
	local healthScale = RoundCore.GetScales(round)
	local total, trials = 0, 300
	local harpoonCycle = nil
	local critRandom = H.Random.new(round * 101 + distance)
	for trial = 1, trials do
		local body = Crowd.NewBody(basic, healthScale, 1, 0, -distance)
		local crowd = { body }
		local shots = 0
		while body.hp > 0 and shots < 200 do
			shots += 1
			if gun.Spell == "Smack" then
				-- Swung once it is in reach: the walk up is not counted.
				local scale = if SpatulaCore.IsFlip(shots) then SpatulaCore.Tune.FLIP_SCALE else 1
				local isCrit = Crowd.RollCrit(critRandom)
				body.hp -= gun.Damage * scale * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Beat" then
				-- Beaten once it is in the ring's reach: the walk up is not counted.
				local _, damage = BoomboxCore.Ring(shots, gun.SplashRadius, gun.Damage)
				local isCrit = Crowd.RollCrit(critRandom)
				body.hp -= damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Strum" then
				-- Strummed once it is in the cone's reach (the walk up is not counted); the pyro's fire burns it too.
				local isCrit = Crowd.RollCrit(critRandom)
				local scale = if GuitarCore.IsPyro(shots) then 1 + GuitarCore.Tune.FIRE_SCALE else 1
				body.hp -= gun.Damage * scale * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Chop" then
				-- Swung once it is in reach (the walk up is not counted), at full health; the slam its SLAM_SCALE.
				local isCrit = Crowd.RollCrit(critRandom)
				local scale = if AxeCore.Kind(shots) == "Slam" then AxeCore.Tune.SLAM_SCALE else 1
				body.hp -= gun.Damage * scale * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Crack" then
				-- Cracked with the body at the sweet spot, as far off as it stands (the lash's reach).
				local isCrit = Crowd.RollCrit(critRandom)
				local power = WhipCore.Power(distance)
				body.hp -= gun.Damage * power * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Dice" then
				-- Both dice roll into the body it is aimed at and blow on it by their faces (a double's giant crush).
				local isCrit = Crowd.RollCrit(critRandom)
				local share = DiceCore.Worth(DiceCore.Faces(DiceCore.Seed(shots, trial), shots))
				body.hp -= gun.Damage * share * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Harpoon" then
				-- The harpoon goes through it, and it rides the shaft into the slam if it lives.
				local isCrit = Crowd.RollCrit(critRandom)
				local crit = if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1
				body.hp -= gun.Damage * crit
				if body.hp > 0 then
					local _, slam = HarpoonCore.Slam(gun, 1)
					body.hp -= slam * crit
				end
				-- Fired at the floor behind it, the next waits until this one is home.
				harpoonCycle =
					math.max(gun.FireInterval, HarpoonCore.HomeAfter(distance + 4, distance, HarpoonCore.Speed(gun)))
				continue
			end
			if gun.Spell == "Shark" then
				-- Launched at its feet, the shark lands on it and bites.
				local isCrit = Crowd.RollCrit(critRandom)
				local crit = if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1
				local isGiant = SharkCore.IsGiant(shots, gun)
				local _, bite = SharkCore.Bite(gun, isGiant, distance)
				body.hp -= bite * crit
				continue
			end
			if gun.Spell == "Frog" then
				-- The toad lands on it, and with no other body in reach on it again, every landing. The flights' wait
				-- is not counted.
				local isCrit = Crowd.RollCrit(critRandom)
				local _, squash = FrogCore.Splash(gun, FrogCore.IsBull(shots, gun))
				body.hp -= squash * FrogCore.Tune.HOPS * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Skulls" then
				-- Each of a cast's skulls bites it once (a skull bites a body once); the Death's Head chomps it once
				-- and its swarm bites it once a skull. The flights' wait is not counted.
				local isCrit = Crowd.RollCrit(critRandom)
				local tune = SkullStaffCore.Tune
				local bites = if SkullStaffCore.IsHead(shots) then tune.HEAD_SHARE + tune.SWARM else tune.SKULLS
				body.hp -= gun.Damage * bites * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				continue
			end
			if gun.Spell == "Boulder" then
				-- The rock bursts in it (or goes through it and on, a throw that ploughs: the same blow).
				local isCrit = Crowd.RollCrit(critRandom)
				local blow = BoulderCore.Blow(shots, Crowd.BoulderTimed, gun.Damage, gun.SplashRadius, gun.HitRadius)
				body.hp -= blow * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				harpoonCycle = boulderInterval(gun)
				continue
			end
			if gun.Spell == "Flask" then
				-- Its break lands on the body it is aimed at, then the body stands in its puddle until the next.
				local isCrit = Crowd.RollCrit(critRandom)
				body.hp -= gun.Damage * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
				body.hp -= gun.Puddle.Damage * math.floor(gun.FireInterval / FlaskCore.Tune.TICK)
				continue
			end
			if gun.Spell and gun.Spell ~= "Fireball" then
				-- Its burst lands on the body it is aimed at; the flight's wait is not counted.
				local isHole = EyeBookCore.IsHole(shots)
				body.hp -= if isHole then gun.HoleDamage or gun.Damage else gun.Damage
				continue
			end
			local damage =
				Crowd.Resolve(gun, crowd, Crowd.ChestOf(body), trial * 977 + shots, Crowd.RollCrit(critRandom))
			local at = (shots - 1) * gun.FireInterval
			body.hp -= (damage[body] or 0) * burnShare(gun) * chillScale(body, at)
			if body.hp > 0 then chillAfter(chillMarkOf(gun), body, at) end
		end
		total += (shots - 1) * (harpoonCycle or gun.FireInterval)
	end

	return total / trials
end

local ladder = {}
for index, step in GunsCore.STARTER_LADDER do
	ladder[index] = { Label = step.Label, Price = step.Price, Gun = gunOf(step) }
end

print("gun        dmg  x  pellets  every   spread  range  pierce  shove   dps (all hit)")
for _, entry in ladder do
	local gun = entry.Gun
	print(
		string.format(
			"%-9s %5.1f  x  %2d      %.2f s  %4.1f    %3d    %d       %-4s    %.0f",
			entry.Label,
			gun.Damage / gun.Pellets,
			gun.Pellets,
			gun.FireInterval,
			gun.SpreadDeg,
			gun.Range,
			gun.Pierce or 0,
			tostring(gun.Knockback or "-"),
			gun.Damage / gun.FireInterval
		)
	)
end

print("\nseconds to kill one Basic alone (0 = the first shot)")
print("round  studs   " .. (function()
	local names = {}
	for _, entry in ladder do
		names[#names + 1] = string.format("%-8s", entry.Label)
	end
	return table.concat(names, " ")
end)())
for _, round in { 1, 4, 8 } do
	for _, distance in { 8, 20, 35, 50, 70 } do
		local cells = {}
		for _, entry in ladder do
			cells[#cells + 1] = string.format("%-8.2f", timeToKill(entry.Gun, round, distance))
		end
		print(string.format("%-6d %-7d %s", round, distance, table.concat(cells, " ")))
	end
end

print("\nkills a second against the round's mix (overkills a second), and the step up from the gun before")
for _, round in { 1, 4, 8, 12 } do
	for _, alive in { 6, 20, 45 } do
		local cells = {}
		local previous = nil
		for _, entry in ladder do
			local kills, overkills = 0, 0
			for seed = 1, SEEDS do
				local k, o = Crowd.Hold(entry.Gun, round, alive, seed)
				kills += k / SEEDS
				overkills += o / SEEDS
			end
			local stepUp = if previous then string.format("x%.2f", kills / previous) else "     "
			cells[#cells + 1] = string.format("%-8s %4.2f (%4.2f) %s", entry.Label, kills, overkills, stepUp)
			previous = kills
		end
		print(string.format("round %-2d alive %-2d | %s", round, alive, table.concat(cells, " | ")))
	end
end

-- Its damage a second into one boss standing 20 and 45 studs off, every boss's body averaged: pellets that miss and a
-- slow gun's wait count, pierce and splash do not, crits at their average.
local BOSS_DISTANCES = { 20, 45 }
local BOSS_SHOTS = 200
local bossBodies = {}
for _, enemyData in DataCore.Enemies.All do
	if enemyData.IsBoss then bossBodies[#bossBodies + 1] = enemyData end
end

local function bossDps(gun): number
	-- A swing on a boss it stands at: every blow lands, the flip's too (what it bats bowls nothing here).
	if gun.Spell == "Smack" then
		local every = SpatulaCore.Tune.FLIP_EVERY
		local blows = (every - 1 + SpatulaCore.Tune.FLIP_SCALE) / every
		return gun.Damage * blows / gun.FireInterval * Crowd.CritFactor(gun)
	end
	-- A beat on a boss stood in its ring: every beat lands, the drop's too.
	if gun.Spell == "Beat" then
		local every = BoomboxCore.Tune.DROP_EVERY
		local blows = (every - 1 + BoomboxCore.Tune.DROP_DAMAGE) / every
		return gun.Damage * blows / gun.FireInterval * Crowd.CritFactor(gun) * BoomboxCore.Tune.BOSS_SCALE
	end
	-- A strum on a boss in its cone: every wave lands, and the pyro's fire burns it once.
	if gun.Spell == "Strum" then
		local every = GuitarCore.Tune.PYRO_EVERY
		local blows = (every + GuitarCore.Tune.FIRE_SCALE) / every
		return gun.Damage * blows / gun.FireInterval * Crowd.CritFactor(gun) * GuitarCore.Tune.BOSS_SCALE
	end
	-- A crack on a boss kept at the lash's length: every cracker lands on it at its full Power.
	if gun.Spell == "Crack" then return gun.Damage / gun.FireInterval * Crowd.CritFactor(gun) end
	-- Swings at a boss it stands at, at full health: every sweep and every slam lands.
	if gun.Spell == "Chop" then
		local every = AxeCore.Tune.SLAM_EVERY
		local blows = (every - 1 + AxeCore.Tune.SLAM_SCALE) / every
		return gun.Damage * blows / gun.FireInterval * Crowd.CritFactor(gun)
	end
	-- Every die rolls into the boss and blows on it: every throw of faces at its odds (a lucky throw's each the best of
	-- LUCKY_ROLLS, a mega throw's three the best of MEGA_ROLLS), fused dice the giant's crush (DiceCore.Worth); one
	-- throw in LUCKY_EVERY lucky, one in MEGA_EVERY the mega (one of those lucky ones).
	if gun.Spell == "Dice" then
		local tune = DiceCore.Tune
		local function chance(face: number, rolls: number): number
			return (face ^ rolls - (face - 1) ^ rolls) / 6 ^ rolls
		end
		local function expected(dice: number, rolls: number): number
			local total = 0
			local faces = table.create(dice, 1)
			for _ = 1, 6 ^ dice do
				local odds = 1
				for _, face in faces do
					odds *= chance(face, rolls)
				end
				total += odds * DiceCore.Worth(faces)
				for index = 1, dice do
					faces[index] += 1
					if faces[index] <= 6 then break end
					faces[index] = 1
				end
			end
			return total
		end
		local every, mega = tune.LUCKY_EVERY, tune.MEGA_EVERY
		local lucky = mega // every - 1
		local plain = mega - lucky - 1
		local throw = (
			plain * expected(2, 1)
			+ lucky * expected(2, tune.LUCKY_ROLLS)
			+ expected(tune.MEGA_DICE, tune.MEGA_ROLLS)
		) / mega
		return gun.Damage * throw / gun.FireInterval * Crowd.CritFactor(gun)
	end
	-- A harpoon stops in the boss it is aimed at and slams there, carrying nothing.
	if gun.Spell == "Harpoon" then
		local _, slam = HarpoonCore.Slam(gun, 0)
		-- At each boss distance the next waits until the last is home.
		local cycle = 0
		for _, distance in BOSS_DISTANCES do
			cycle += math.max(gun.FireInterval, HarpoonCore.HomeAfter(distance, distance, HarpoonCore.Speed(gun))) / #BOSS_DISTANCES
		end
		return (gun.Damage + slam) / cycle * Crowd.CritFactor(gun)
	end
	-- Every shark flies into the boss and bites it on its way and on landing, BOSS_SCALE of each (a giant's every
	-- GiantEvery-th).
	if gun.Spell == "Shark" then
		local every = SharkCore.GiantEvery(gun)
		local cycle = 0
		for _, distance in BOSS_DISTANCES do
			local _, bite = SharkCore.Bite(gun, false, distance)
			local _, giant = SharkCore.Bite(gun, true, distance)
			local pass = SharkCore.PassDamage(gun, false, distance)
			local giantPass = SharkCore.PassDamage(gun, true, distance)
			cycle += ((every - 1) * (bite + pass) + giant + giantPass) / every / #BOSS_DISTANCES
		end
		return cycle * SharkCore.Tune.BOSS_SCALE / gun.FireInterval * Crowd.CritFactor(gun)
	end
	-- Every toad lands on the boss every landing (nothing else in reach), BOSS_SCALE of each; the bullfrog's every
	-- BullEvery-th.
	if gun.Spell == "Frog" then
		local tune = FrogCore.Tune
		local every = FrogCore.BullEvery(gun)
		local landings = tune.HOPS * ((every - 1) + tune.BULL_DAMAGE) / every
		return gun.Damage * landings * tune.BOSS_SCALE / gun.FireInterval * Crowd.CritFactor(gun)
	end
	-- Every skull bites the boss once and burns out (the boss alone in reach), the Death's Head chomps it once and its
	-- swarm bites it once a skull: each bite BOSS_SCALE of one.
	if gun.Spell == "Skulls" then
		local tune = SkullStaffCore.Tune
		local every = tune.HEAD_EVERY
		local bites = ((every - 1) * tune.SKULLS + tune.HEAD_SHARE + tune.SWARM) / every
		return gun.Damage * bites * tune.BOSS_SCALE / gun.FireInterval * Crowd.CritFactor(gun)
	end
	-- Every rock stops in the boss it is aimed at and bursts in it, its throw's blow: the eight throws' average.
	if gun.Spell == "Boulder" then
		local total = 0
		for count = 1, #BoulderCore.STAGES do
			total += BoulderCore.Blow(count, Crowd.BoulderTimed, gun.Damage, gun.SplashRadius, gun.HitRadius)
		end
		return total / #BoulderCore.STAGES / boulderInterval(gun) * Crowd.CritFactor(gun)
	end
	-- A flask breaks on the boss it is aimed at, and the boss stands in its puddle the whole time (the newest): its
	-- throws' potions in their bag, the big one every BigEvery-th, and what their marks do
	-- to a boss as DebuffsService deals them (a burn, a poison at its boss share of the boss's own health, a curse on
	-- every blow; no chill holds on a boss, and a shock strikes the bodies round it, none here).
	if gun.Spell == "Flask" then
		local tune, debuffs = FlaskCore.Tune, DebuffsCore.Tune
		local health = 0
		for _, enemyData in bossBodies do
			health += enemyData.BaseMaxHealth / #bossBodies
		end
		local total, seconds = 0, 0
		for seed = 1, 4 do
			local state = {
				burnDps = 0,
				burnUntil = 0,
				poisonStacks = 0,
				poisonShare = 0,
				poisonUntil = 0,
				curse = 0,
				curseUntil = 0,
			}
			local puddle, puddleUntil, ticks, nextTick = nil, 0, 0, 0
			local function curseScale(now)
				return if now < state.curseUntil then 1 + debuffs.CURSE_PER_STACK * state.curse else 1
			end
			local function lay(mark, blow, now)
				local seconds = DebuffsCore.Seconds(mark)
				if mark.Debuff == "Burn" then
					local isOut = now >= state.burnUntil
					if isOut or blow * mark.Strength >= state.burnDps then state.burnDps = blow * mark.Strength end
					state.burnUntil = math.max(state.burnUntil, now + seconds)
				elseif mark.Debuff == "Poison" then
					if now >= state.poisonUntil then
						state.poisonStacks, state.poisonShare = 0, 0
					end
					state.poisonStacks = math.min(state.poisonStacks + 1, debuffs.POISON_MAX_STACKS)
					state.poisonShare = math.max(state.poisonShare, mark.Strength)
					state.poisonUntil = now + seconds
				elseif mark.Debuff == "Curse" then
					if now >= state.curseUntil then state.curse = 0 end
					state.curse =
						math.min(state.curse + math.max(math.floor(mark.Strength + 0.5), 1), debuffs.CURSE_MAX_STACKS)
					state.curseUntil = now + seconds
				end
			end
			local dealt, now, count, nextThrow = 0, 0, 0, 0
			local dt = debuffs.TICK
			local finish = 120
			while now < finish do
				if now >= nextThrow then
					count += 1
					nextThrow += gun.FireInterval
					local throw = FlaskCore.Throw(gun, count, seed)
					local blow = throw.Damage * Crowd.CritFactor(gun)
					dealt += blow * curseScale(now)
					for _, mark in throw.Marks do
						lay(mark, blow, now)
					end
					puddle, puddleUntil, ticks = throw, now + throw.Puddle.Seconds, 0
				end
				if puddle and now < puddleUntil and now >= nextTick then
					ticks += 1
					dealt += puddle.Puddle.Damage * curseScale(now)
					if (ticks - 1) % tune.MARK_EVERY == 0 then
						for _, mark in puddle.PuddleMarks do
							lay(mark, puddle.PuddleBlow, now)
						end
					end
				end
				nextTick = now + dt
				if now < state.burnUntil then
					dealt += state.burnDps * dt * curseScale(now)
				end
				if now < state.poisonUntil then
					dealt += state.poisonShare * state.poisonStacks * health * debuffs.POISON_BOSS_SHARE * dt * curseScale(
						now
					)
				end
				now += dt
			end
			total += dealt
			seconds += finish
		end
		return total / seconds
	end
	-- A spell's every burst lands on the boss it is aimed at. A fireball is a shot that flies, scored as one.
	if gun.Spell and gun.Spell ~= "Fireball" then
		local every = EyeBookCore.Tune.HOLE_EVERY
		return (gun.Damage * (every - 1) + (gun.HoleDamage or gun.Damage)) / every / gun.FireInterval
	end
	local total, count = 0, 0
	for _, enemyData in bossBodies do
		for _, distance in BOSS_DISTANCES do
			local body = Crowd.NewBody(enemyData, 1, 1, 0, -distance)
			local crowd = { body }
			local damage = 0
			for shot = 1, BOSS_SHOTS do
				damage += Crowd.Resolve(gun, crowd, Crowd.ChestOf(body), shot * 7919)[body] or 0
			end
			total += damage / BOSS_SHOTS / gun.FireInterval
			count += 1
		end
	end

	-- A thunder strike comes down on the boss the shot stopped in, every Every-th shot.
	local strike = gun.Strike
	local strikes = if strike then 1 + strike.Share / strike.Every else 1
	-- Every bolt that goes into the boss blows in it a moment later (TGun.Stick).
	local stick = gun.Stick
	local blows = if stick then 1 + stick.Damage / gun.Damage else 1
	return total / count * Crowd.CritFactor(gun) * strikes * blows * burnShare(gun)
end

print(
	"\nevery gun by tier, then price: score (geometric mean) | kills a second r4/20 r8/6 r8/20 r8/45 r12/45 alive"
		.. " | damage a second into a boss"
)
local CROWDS = { { 4, 20 }, { 8, 6 }, { 8, 20 }, { 8, 45 }, { 12, 45 } }
local all = {}
for _, data in DataCore.Weapons.Every do
	all[#all + 1] = gunOf({ Gun = data.Id })
end
table.sort(all, function(a, b)
	if a.Tier ~= b.Tier then return a.Tier < b.Tier end
	return a.Price < b.Price
end)

local best = 0
-- The free gun's damage into a boss, by tier: the guns after it in the list are its tier's paid ones.
local starterBoss = {}
for _, gun in all do
	local cells = {}
	local logSum = 0
	for _, crowd in CROWDS do
		local kills = 0
		for seed = 1, SEEDS do
			kills += Crowd.Hold(gun, crowd[1], crowd[2], seed) / SEEDS
		end
		cells[#cells + 1] = string.format("%5.2f", kills)
		logSum += math.log(kills)
	end

	local score = math.exp(logSum / #CROWDS)
	local boss = bossDps(gun)
	if gun.Price == 0 then starterBoss[gun.Tier] = boss end
	local mark = if score <= best then "  <- not above the gun before it" else ""
	if boss < (starterBoss[gun.Tier] or 0) then
		mark ..= "  <- under its tier's free gun on a boss"
	end
	best = math.max(best, score)
	print(
		string.format(
			"%d  %-20s %6d  %5.2f | %s | %4.0f%s",
			gun.Tier,
			gun.Name,
			gun.Price,
			score,
			table.concat(cells, " "),
			boss,
			mark
		)
	)
end
