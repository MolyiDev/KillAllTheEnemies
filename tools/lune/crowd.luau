-- The crowd fight the headless balance tools share (guns.luau, run.luau): one player standing still, shooting the
-- nearest body of a round's own mix as it walks in from the spawn ring. Shots are resolved as WeaponService resolves
-- them (GunsCore's pellets against the bodies' aim shapes, the pierce, the splash), aimed at the chest of the nearest
-- body, as the aim assist does, and lined up through the bodies behind it as the game lines them up (GunsCore.LineUp).
-- A shove is only a step back here: the second a shoved body then takes to get back up to speed (enemiesUpdate) is not
-- modelled, so a shoving gun holds a crowd off better than this shows.
-- A spell (TGun.Spell, the Eye Book's) is dealt on EyeBookCore's beats as WeaponService deals it: a small eye lands
-- after its flight, drags the bodies round its point in for its gather (Push: slowed by Mass, never a boss) and
-- bursts; every HOLE_EVERY-th shot is the hole, which drags its reach in (a body once pulled is spared it for the
-- respite) and bursts.
--   local Crowd = require("./crowd")(H)
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

-- WeaponService's Tune.KNOCKBACK_MIN_SHARE, EnemiesService's OVERKILL_DAMAGE_RATIO and CharacterService's
-- Tune.HURT_WINDOW_SECONDS: keep them in step.
local KNOCKBACK_MIN_SHARE = 0.25
local OVERKILL_RATIO = 4
local HURT_WINDOW = 0.35
-- An R6 body's root over its feet: the shot leaves EYE_HEIGHT above it.
local ROOT_HEIGHT = 3
-- RoundService's spawn ring.
local RING_MIN, RING_MAX = 60, 85
local ARC = math.rad(120)
local REACH = 3
local SPACING = 2.6
local DT = 0.05
local SECONDS = 60
-- A wave that is never cleared (a gun that cannot keep up) stops here.
local WAVE_SECONDS_MAX = 600

return function(H)
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
	local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
	local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
	local EyeBookCore = H.require("ReplicatedStorage/GlobalShared/Core/EyeBookCore")
	local Eye = EyeBookCore.Tune
	local PULL_AT, _, HOLE_BURST_AT = EyeBookCore.HoleBeats()

	local LAG_PAD = GunsCore.Tune.LAG_PAD
	local EYE = Vector3.new(0, ROOT_HEIGHT + GunsCore.Tune.EYE_HEIGHT, 0)
	local bodies = GunsCore.NewBodies()
	local directions = {}

	local Crowd = {}

	-- One shot at `aim` against `crowd` (bodies with x, z, hp): the damage each body takes, as WeaponService.shoot adds
	-- it up. Returns the map body -> damage and the shot's direction.
	function Crowd.Resolve(gun, crowd, aim, seed)
		bodies.Count = 0
		for _, body in crowd do
			GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
		end

		local direction = (aim - EYE).Unit
		local pellets = math.min(gun.Pellets, GunsCore.Tune.MAX_PELLETS)
		local pelletDamage = gun.Damage / gun.Pellets
		local pad = gun.HitRadius + LAG_PAD
		local pierce = gun.Pierce or 0
		local damage = {}
		GunsCore.PelletDirections(direction, seed, gun.SpreadDeg, pellets, directions, gun.FanDeg)
		for pellet = 1, pellets do
			local unit = directions[pellet]
			local index, distance = GunsCore.CastBodies(bodies, EYE, unit, gun.Range, pad, -1)
			local piercesLeft = pierce
			local stoppedIn = nil
			while index > 0 do
				local body = crowd[index]
				damage[body] = (damage[body] or 0) + pelletDamage
				if piercesLeft == 0 then
					stoppedIn = body
					break
				end
				piercesLeft -= 1
				index, distance = GunsCore.CastBodies(bodies, EYE, unit, gun.Range, pad, distance)
			end

			-- A blast where the bullet stopped in a body, as WeaponService's addSplash (a miss lands on the arena, which
			-- is not here).
			if gun.SplashRadius and stoppedIn then
				local at = EYE + unit * distance
				local splash = pelletDamage * GunsCore.Tune.SPLASH_SHARE
				for _, body in crowd do
					if body == stoppedIn then continue end
					local dx, dz = body.x - at.X, body.z - at.Z
					if dx * dx + dz * dz <= gun.SplashRadius * gun.SplashRadius then
						damage[body] = (damage[body] or 0) + splash
					end
				end
			end
		end

		return damage, direction
	end

	-- Where a shot at the chest of `target` in `crowd` goes, lined up as WeaponController lines it up (no floor or wall
	-- here). The crowd's own bodies are each one's owner.
	local shot = {
		Bodies = bodies,
		Owners = {},
		Origin = EYE,
		CastWall = function(_, vector)
			return vector.Magnitude
		end,
	}
	function Crowd.LineUp(gun, crowd, target)
		bodies.Count = 0
		for index, body in crowd do
			GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
			if body == target then shot.Body = index end
		end

		shot.Owners = crowd
		shot.Target = Vector3.new(target.x, target.aim.x, target.z)
		shot.Pierce = gun.Pierce or 0
		shot.Range = gun.Range
		shot.Pad = gun.HitRadius + LAG_PAD
		return GunsCore.LineUp(shot)
	end

	function Crowd.NewBody(enemyData, healthScale, speedScale, x, z)
		local health = enemyData.BaseMaxHealth * healthScale
		return {
			x = x,
			z = z,
			hp = health,
			max = health,
			speed = enemyData.BaseMovementSpeed * speedScale,
			mass = enemyData.Mass,
			aim = EnemiesCore.AimShape(enemyData),
			data = enemyData,
		}
	end

	function Crowd.ChestOf(body)
		return Vector3.new(body.x, body.aim.x, body.z)
	end

	-- `gun` against `round`'s mix for one player standing still: `count` bodies poured in at the game's rate and
	-- fought to the last (a wave), or with no `count`, `alive` bodies kept up for a minute, each replaced at the ring
	-- as it dies. Returns kills a second, overkills a second, the seconds it ran, the share of the bodies killed that
	-- got to the player first, and the health their blows would take from a player who never steps away (every body
	-- in reach striking as often as its attack allows, the hardest blow of each hurt window).
	local function fight(gun, round, seed, alive, count)
		local random = H.Random.new(seed)
		local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
		local pool = {}
		local weight = RoundCore.GetPool(round, "Baseplate", DataCore.Enemies.All, pool)
		local function spawn(minRadius)
			local enemyData = RoundCore.Draw(pool, weight, random:NextNumber())
			local radius = random:NextNumber(minRadius, RING_MAX)
			local angle = random:NextNumber(-ARC / 2, ARC / 2)
			return Crowd.NewBody(
				enemyData,
				healthScale,
				speedScale,
				math.sin(angle) * radius,
				-math.cos(angle) * radius
			)
		end

		local crowd = {}
		local toSpawn, spawnBank = 0, 0
		if count then
			toSpawn = count
		else
			for index = 1, alive do
				crowd[index] = spawn(12)
			end
		end

		local kills, overkills, shots, nextShotAt = 0, 0, 0, 0
		local reached, hurt, windowUntil, windowBlow = 0, 0, 0, 0
		-- A spell's shots in the air or gathering: { Kind, X, Z, LandAt, EndAt }.
		local spells = {}

		-- The damage a shot or a spell dealt, taken off the bodies: a kill counted (and replaced while holding a
		-- count), a survivor shoved by a shoving gun.
		local function land(damage, direction)
			for index = #crowd, 1, -1 do
				local body = crowd[index]
				local taken = damage[body]
				if not taken then continue end
				body.hp -= taken
				if body.hp <= 0 then
					kills += 1
					if body.reached then
						reached += 1
					end
					if taken >= body.max * OVERKILL_RATIO then
						overkills += 1
					end
					if count then
						table.remove(crowd, index)
					else
						crowd[index] = spawn(RING_MIN)
					end
				elseif direction and gun.Knockback and taken >= gun.Damage * KNOCKBACK_MIN_SHARE then
					local push = gun.Knockback * math.min(taken / gun.Damage, 1) / body.mass
					body.x += direction.X * push
					body.z += direction.Z * push
				end
			end
		end

		-- Drags the bodies within `radius` of (x, z) in at `speedOf(distance)` for a step, as Push moves them.
		local function drag(spell, radius, speedOf, stop, now)
			for _, body in crowd do
				if body.data.IsBoss then continue end
				if spell.Kind == "Hole" and (body.sparedUntil or 0) > now and not spell.Pulled[body] then continue end
				local dx, dz = spell.X - body.x, spell.Z - body.z
				local distance = math.sqrt(dx * dx + dz * dz)
				if distance > radius or distance <= stop then continue end
				if spell.Kind == "Hole" and not spell.Pulled[body] then
					spell.Pulled[body] = true
					body.sparedUntil = spell.EndAt + Eye.PULL_RESPITE
				end
				local move = math.min(speedOf(distance) * DT / body.mass, distance - stop)
				body.x += dx / distance * move
				body.z += dz / distance * move
			end
		end

		local function eyeSpeed()
			return Eye.GATHER_SPEED
		end

		-- Each spell's step: dragging while it gathers or pulls, its burst once due.
		local function stepSpells(now)
			for index = #spells, 1, -1 do
				local spell = spells[index]
				if now < spell.LandAt then continue end
				-- A small eye homes on the body it was aimed at: it lands where that body is (WeaponService).
				local mark = spell.Mark
				if mark then
					spell.Mark = nil
					if mark.hp > 0 then
						spell.X, spell.Z = mark.x, mark.z
					end
				end
				local isHole = spell.Kind == "Hole"
				if now < spell.EndAt then
					if not isHole then
						drag(spell, Eye.GATHER_RADIUS, eyeSpeed, Eye.GATHER_STOP, now)
					elseif now >= spell.LandAt + PULL_AT and now < spell.EndAt - Eye.COLLAPSE_SECONDS then
						drag(spell, Eye.PULL_RADIUS, EyeBookCore.PullSpeed, Eye.PULL_STOP, now)
					end
					continue
				end

				table.remove(spells, index)
				local radius = if isHole then Eye.HOLE_BURST_RADIUS else Eye.BURST_RADIUS
				local figure = if isHole then gun.HoleDamage or gun.Damage else gun.Damage
				local damage = {}
				for _, body in crowd do
					local dx, dz = body.x - spell.X, body.z - spell.Z
					if dx * dx + dz * dz <= radius * radius then damage[body] = figure end
				end
				land(damage, nil)
			end
		end
		local seconds = if count then WAVE_SECONDS_MAX else SECONDS
		local ran = seconds
		for step = 1, seconds / DT do
			local now = step * DT
			if toSpawn > 0 then
				spawnBank += RoundCore.SPAWNS_PER_SECOND * DT
				while spawnBank >= 1 and toSpawn > 0 do
					spawnBank -= 1
					toSpawn -= 1
					crowd[#crowd + 1] = spawn(RING_MIN)
				end
			end

			-- Walk in, queueing behind whoever is already in the way.
			local blow = 0
			for _, body in crowd do
				local distance = math.sqrt(body.x * body.x + body.z * body.z)
				if distance <= REACH then
					if not body.reached then
						body.reached = true
						-- Its first blow lands a wind-up after it arrives.
						body.blowAt = now + body.data.Attacks[1].Delay
					end
					if now >= body.blowAt then
						local attack = body.data.Attacks[1]
						body.blowAt = now + attack.Delay + attack.Cooldown
						blow = math.max(blow, body.data.BaseDamage * damageScale * attack.DamageScale)
					end
					continue
				end

				local move = math.min(body.speed * DT, distance - REACH)
				local nx, nz = body.x - body.x / distance * move, body.z - body.z / distance * move
				local isBlocked = false
				for _, other in crowd do
					if other == body then continue end
					local dx, dz = other.x - nx, other.z - nz
					if
						dx * dx + dz * dz < SPACING * SPACING
						and other.x * other.x + other.z * other.z < distance * distance
					then
						isBlocked = true
						break
					end
				end
				if not isBlocked then
					body.x, body.z = nx, nz
				end
			end

			-- CharacterService.Damage: one blow a window, and a harder one in it for what it is over the hardest.
			if blow > 0 and now >= windowUntil then
				windowUntil, windowBlow = now + HURT_WINDOW, 0
			end
			if blow > windowBlow then
				hurt += blow - windowBlow
				windowBlow = blow
			end

			if #spells > 0 then stepSpells(now) end

			if #crowd == 0 then
				if toSpawn == 0 and #spells == 0 then
					ran = now
					break
				end
				continue
			end

			if now < nextShotAt then continue end
			-- Kept on the gun's own rhythm, not re-armed from this step: the game checks every frame, and re-arming at
			-- this 20 Hz step would round a 0.1 s gun down to one shot every 0.15 s.
			nextShotAt = math.max(nextShotAt + gun.FireInterval, now - DT)
			shots += 1

			-- A spell's aim passes over a body an eye up (flying or gathering) will burst on, unless every body is one
			-- (WeaponController's spellPoint).
			local taken = nil
			if gun.Spell then
				taken = {}
				for _, spell in spells do
					if spell.Kind ~= "Eye" then continue end
					local mark = spell.Mark
					local cx, cz = if mark then mark.x else spell.X, if mark then mark.z else spell.Z
					for _, body in crowd do
						local dx, dz = body.x - cx, body.z - cz
						if dx * dx + dz * dz <= Eye.BURST_RADIUS * Eye.BURST_RADIUS then taken[body] = true end
					end
				end
			end
			local target, best = nil, math.huge
			local fallback, fallbackBest = nil, math.huge
			for _, body in crowd do
				local distanceSq = body.x * body.x + body.z * body.z
				if distanceSq < fallbackBest then
					fallback, fallbackBest = body, distanceSq
				end
				if taken and taken[body] then continue end
				if distanceSq < best then
					target, best = body, distanceSq
				end
			end
			target = target or fallback

			if gun.Spell == "Eye" then
				-- Aimed at the nearest body's chest, as the aim assist picks it; the hole hangs over the floor there.
				local chest = Crowd.ChestOf(target)
				local isHole = EyeBookCore.IsHole(shots)
				local landAt = now
					+ if isHole
						then EyeBookCore.HoleFlight(EYE, Vector3.new(target.x, Eye.HOLE_HEIGHT, target.z))
						else EyeBookCore.EyeFlight(EYE, chest)
				spells[#spells + 1] = {
					Kind = if isHole then "Hole" else "Eye",
					Mark = if isHole then nil else target,
					X = target.x,
					Z = target.z,
					LandAt = landAt,
					EndAt = landAt + if isHole then HOLE_BURST_AT else Eye.GATHER_SECONDS,
					Pulled = {},
				}
				continue
			end

			local damage, direction = Crowd.Resolve(gun, crowd, Crowd.LineUp(gun, crowd, target), seed * 7919 + shots)
			land(damage, direction)
		end

		return kills / ran, overkills / ran, ran, reached / math.max(kills, 1), hurt
	end

	-- A crowd kept at `alive` bodies for a minute: (kills a second, overkills a second).
	function Crowd.Hold(gun, round, alive, seed)
		local kills, overkills = fight(gun, round, seed, alive, nil)
		return kills, overkills
	end

	-- A wave of `count` bodies fought to the last: (its seconds, the share of it that reached the player, the health
	-- their blows took).
	function Crowd.Wave(gun, round, count, seed)
		local _, _, ran, reached, hurt = fight(gun, round, seed, 0, count)
		return ran, reached, hurt
	end

	return Crowd
end
