-- A gun's score, shared by the weapon tools (Balance.md section 3): the geometric mean of its kills a
-- second over the crowds of the waves its tier is held on, with the cards an average hand holds by then, and beside it
-- its damage a second into one boss, where pierce and splash count for nothing. Geometric, so a gun that only shines in
-- one crowd cannot top its tier on it. Every gun is taken as the game hands it over: PassivesCore.Shape (the areas' growth
-- for the spaced crowd) at a loadout level.
--   local Score = require("./score")(H, Crowd)
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

return function(H, Crowd)
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
	local PassivesCore = H.require("ReplicatedStorage/GlobalShared/Core/PassivesCore")
	local EyeBookCore = H.require("ReplicatedStorage/GlobalShared/Core/EyeBookCore")
	local SpatulaCore = H.require("ReplicatedStorage/GlobalShared/Core/SpatulaCore")
	local FlaskCore = H.require("ReplicatedStorage/GlobalShared/Core/FlaskCore")
	local BoomboxCore = H.require("ReplicatedStorage/GlobalShared/Core/BoomboxCore")
	local DrumCore = H.require("ReplicatedStorage/GlobalShared/Core/DrumCore")
	local GuitarCore = H.require("ReplicatedStorage/GlobalShared/Core/GuitarCore")
	local DiceCore = H.require("ReplicatedStorage/GlobalShared/Core/DiceCore")
	local AxeCore = H.require("ReplicatedStorage/GlobalShared/Core/AxeCore")
	local HarpoonCore = H.require("ReplicatedStorage/GlobalShared/Core/HarpoonCore")
	local SharkCore = H.require("ReplicatedStorage/GlobalShared/Core/SharkCore")
	local FrogCore = H.require("ReplicatedStorage/GlobalShared/Core/FrogCore")
	local BlasterCore = H.require("ReplicatedStorage/GlobalShared/Core/SlimeBlasterCore")
	local HandsCore = H.require("ReplicatedStorage/GlobalShared/Core/GiantHandsCore")
	local SkullStaffCore = H.require("ReplicatedStorage/GlobalShared/Core/SkullStaffCore")
	local BoulderCore = H.require("ReplicatedStorage/GlobalShared/Core/BoulderCore")
	local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
	local Specials = require("./specials")(H)
	local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
	local Cards = require("./cards")(H)

	local SEEDS = 4

	local Score = {}

	-- The crowds each tier is scored on ({ wave, alive }), over the waves a free player holds it.
	Score.CROWDS = {
		{ { 1, 6 }, { 2, 10 }, { 3, 14 }, { 4, 18 } },
		{ { 4, 18 }, { 6, 10 }, { 7, 25 }, { 9, 38 } },
		{ { 10, 40 }, { 12, 10 }, { 15, 20 }, { 18, 45 }, { 22, 60 } },
		{ { 23, 60 }, { 26, 10 }, { 30, 25 }, { 36, 60 }, { 45, 60 } },
	}
	-- The wave each tier is bought on and how many of it stand: where it is held against the tier below.
	Score.STEPS = { { 1, 6 }, { 4, 18 }, { 10, 40 }, { 23, 60 } }

	local function none()
		return 0
	end

	-- `gun` as a run hands it over at loadout `level`.
	function Score.Shape(gun, level: number?)
		return PassivesCore.Shape(gun, none, nil, LoadoutCore.DamageScale(level or 1))
	end

	-- `gun` with the average hand of cards a run holds by `round`.
	function Score.WithCards(gun, round: number)
		local damage, rate = Cards.AVERAGE.Of(Cards.By(round))
		return Score.Grown(gun, 1 + damage, 1 + rate)
	end

	-- `gun` dealing `damage` times as much, `rate` times as often: every blow of it (a hole, a stuck bolt, a puddle).
	function Score.Grown(gun, damage: number, rate: number)
		local out = table.clone(gun)
		out.Damage = gun.Damage * damage
		out.FireInterval = gun.FireInterval / rate
		if gun.HoleDamage then out.HoleDamage = gun.HoleDamage * damage end
		for _, part in { "Stick", "Puddle" } do
			if not gun[part] then continue end
			out[part] = table.clone(gun[part])
			out[part].Damage *= damage
		end
		return out
	end

	-- Kills a second of `gun` (shaped) into `crowd` ({ wave, alive }).
	function Score.Kills(gun, crowd): number
		local held = Score.WithCards(gun, crowd[1])
		local kills = 0
		for seed = 1, SEEDS do
			kills += Crowd.Hold(held, crowd[1], crowd[2], seed) / SEEDS
		end
		return kills
	end

	-- (its score on its tier's crowds, the kills a second in each).
	function Score.Of(gun): (number, { number })
		local cells, logSum = {}, 0
		local crowds = Score.CROWDS[gun.Tier]
		for index, crowd in crowds do
			local kills = Score.Kills(gun, crowd)
			cells[index] = kills
			logSum += math.log(math.max(kills, 1e-3))
		end
		return math.exp(logSum / #crowds), cells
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

	-- The wait between two Boulder throws: the window's middle and the snap when every press is timed.
	local function boulderInterval(gun): number
		if not Crowd.BoulderTimed then return gun.FireInterval end
		local tune = BoulderCore.Tune
		return gun.FireInterval * (tune.WINDOW_OPEN + tune.WINDOW_CLOSE) / 2 + tune.SNAP_SECONDS
	end

	-- Its damage a second into one boss standing 20 and 45 studs off, every boss's body averaged: pellets that miss and a
	-- slow gun's wait count, pierce and splash do not, crits at their average.
	local BOSS_DISTANCES = { 20, 45 }
	local BOSS_SHOTS = 200
	local bossBodies = {}
	for _, enemyData in DataCore.Enemies.All do
		if enemyData.IsBoss then bossBodies[#bossBodies + 1] = enemyData end
	end

	function Score.BossDps(gun): number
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
		-- A bar on a boss in its waves: every stroke lands, then the beat of rest.
		if gun.Spell == "Drum" then
			local every = DrumCore.Every(gun)
			local blows = (every - 1 + DrumCore.Tune.SKULL) / (every + DrumCore.Tune.REST)
			return gun.Damage * blows / gun.FireInterval * Crowd.CritFactor(gun) * DrumCore.Tune.BOSS_SCALE
		end
		-- A strum on a boss in its cone: every wave lands, and the pyro's fire burns it once.
		if gun.Spell == "Strum" then
			local every = GuitarCore.Tune.PYRO_EVERY
			local blows = (every + GuitarCore.Tune.FIRE_SCALE) / every
			return gun.Damage * blows / gun.FireInterval * Crowd.CritFactor(gun) * GuitarCore.Tune.BOSS_SCALE
		end
		-- A crack on a boss kept at the lash's length: every cracker lands on it at its full Power.
		if gun.Spell == "Crack" then return gun.Damage / gun.FireInterval * Crowd.CritFactor(gun) end
		-- A plain melee weapon at a boss it stands at: every swing lands.
		-- A special melee weapon at each boss it stands at: its own rule, run on it for half a minute.
		if gun.Spell == "Special" then
			local total = 0
			for _, enemyData in bossBodies do
				total += Specials.BossDps(gun, enemyData, EnemiesCore.AimShape(enemyData), Crowd.CritFactor(gun), 30)
			end
			return total / #bossBodies
		end
		-- A plain melee weapon at a boss it stands at: every swing lands.
		if gun.Spell == "Swing" then return gun.Damage / gun.FireInterval * Crowd.CritFactor(gun) end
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
		-- Every hand comes up before the boss it is aimed at (GiantHandsCore.AimAt), in his own shape, turned every way, near and
		-- far: the plan's blows that reach him, each second's once.
		if gun.Spell == "Hands" then
			local every = HandsCore.ClapEvery(gun)
			local total, tries = 0, 0
			for _, enemyData in bossBodies do
				local shape = EnemiesCore.AimShape(enemyData)
				local pieces = enemyData.AimPieces or { { Ahead = 0, Bottom = 0, Height = shape.y, Radius = shape.z } }
				for _, distance in BOSS_DISTANCES do
					for turn = 0, 11 do
						local yaw = turn * math.pi / 6
						local bodies = { Count = #pieces, X = {}, Z = {}, FloorY = {}, Radius = {} }
						local aimed = { IsKept = true, Mass = {} }
						for index, piece in pieces do
							local left = piece.Left or 0
							bodies.X[index] = math.sin(yaw) * piece.Ahead + math.cos(yaw) * left
							bodies.Z[index] = -distance + math.cos(yaw) * piece.Ahead - math.sin(yaw) * left
							bodies.FloorY[index], bodies.Radius[index] = piece.Bottom, piece.Radius
							aimed.Mass[index] = index
						end
						local aim = Vector3.new(0, 4, -distance)
						for count = 1, every do
							tries += 1
							local played = Crowd.HandsCount(gun, count)
							local at = HandsCore.AimAt(gun, played, Vector3.new(0, 4.5, 0), aim, nil, bodies, aimed)
							local way = Vector3.new(at.X, 0, at.Z)
							local struckAt = {}
							for _, blow in HandsCore.Plan(gun, played, way, way.Unit).Blows do
								if struckAt[blow.At] then continue end
								for index, piece in pieces do
									local y = bodies.FloorY[index]
									if
										not HandsCore.InBlow(
											blow,
											bodies.X[index],
											y,
											bodies.Z[index],
											piece.Radius,
											piece.Height
										)
									then
										continue
									end
									struckAt[blow.At] = true
									total += blow.Share
									break
								end
							end
						end
					end
				end
			end
			return gun.Damage * total / tries * HandsCore.Tune.BOSS_SCALE / gun.FireInterval * Crowd.CritFactor(gun)
		end
		-- Every blob sticks to the boss, and each time it is full of them they go together (the ones spat while it trembles
		-- are lost in it).
		if gun.Spell == "Blob" then
			local full = BlasterCore.Full(true)
			local _, pop = BlasterCore.Pop(gun, full, 0, true)
			local lost = BlasterCore.Trembles(true) / gun.FireInterval
			return ((full + lost) * gun.Damage + pop) / ((full + lost) * gun.FireInterval) * Crowd.CritFactor(gun)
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
					local lasts = DebuffsCore.Seconds(mark)
					if mark.Debuff == "Burn" then
						local isOut = now >= state.burnUntil
						if isOut or blow * mark.Strength >= state.burnDps then state.burnDps = blow * mark.Strength end
						state.burnUntil = math.max(state.burnUntil, now + lasts)
					elseif mark.Debuff == "Poison" then
						if now >= state.poisonUntil then
							state.poisonStacks, state.poisonShare = 0, 0
						end
						state.poisonStacks = math.min(state.poisonStacks + 1, debuffs.POISON_MAX_STACKS)
						state.poisonShare = math.max(state.poisonShare, mark.Strength)
						state.poisonUntil = now + lasts
					elseif mark.Debuff == "Curse" then
						if now >= state.curseUntil then state.curse = 0 end
						state.curse = math.min(
							state.curse + math.max(math.floor(mark.Strength + 0.5), 1),
							debuffs.CURSE_MAX_STACKS
						)
						state.curseUntil = now + lasts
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

	return Score
end
