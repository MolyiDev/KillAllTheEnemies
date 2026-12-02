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
-- A shot that flies (TGun.ProjectileSpeed, the Rocket Launcher's) is dealt as WeaponService deals it: it stops in the
-- first body in its way (or at its range), and when it gets there the body it stopped in takes its damage if still in
-- the blast, the rest in it SPLASH_SHARE, and each survivor is shoved away from it.
-- The Spatula's swing (TGun.Spell "Smack") is dealt as WeaponService/Spells/Smack deals it on SpatulaCore's numbers:
-- the player swings at the nearest body once it is in the swing's reach (a melee waits for the crowd to walk in), every
-- body in the sector takes the blow and the survivors are shoved out along it, each body it kills is batted away low
-- and bowls over every body near its line (those it kills batted on in turn), and every FLIP_EVERY-th swing is the
-- flip, whose kills go up and land in a burst.
-- A trigger pull is a crit as WeaponService rolls it (GunsCore.Tune.CRIT_*: every pellet, a rocket or a lob's blast
-- doubled; a spell's bursts never), and a pellet that pulverizes a body spends no pierce on it and goes on at
-- OVERKILL_PIERCE_KEEP. Jackpots are Gold, run.luau's.
--   local Crowd = require("./crowd")(H)
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

-- WeaponService's Tune.KNOCKBACK_MIN_SHARE and BLAST_SHOVE_EDGE, EnemiesService's OVERKILL_DAMAGE_RATIO and
-- CharacterService's Tune.HURT_WINDOW_SECONDS: keep them in step.
local KNOCKBACK_MIN_SHARE = 0.25
local BLAST_SHOVE_EDGE = 0.5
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
	local SpatulaCore = H.require("ReplicatedStorage/GlobalShared/Core/SpatulaCore")
	local Spatula = SpatulaCore.Tune

	local LAG_PAD = GunsCore.Tune.LAG_PAD
	local EYE = Vector3.new(0, ROOT_HEIGHT + GunsCore.Tune.EYE_HEIGHT, 0)
	local bodies = GunsCore.NewBodies()
	local directions = {}

	local Crowd = {}

	-- The damage a pellet of `gun` does on a trigger pull that is a crit or not.
	function Crowd.PelletDamage(gun, isCrit)
		return gun.Damage / gun.Pellets * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1)
	end

	-- Whether a trigger pull is a crit, rolled as WeaponService rolls it.
	function Crowd.RollCrit(random)
		return random:NextNumber() < GunsCore.Tune.CRIT_CHANCE
	end

	-- What crits add to a gun's damage on average (an eye's bursts are never one; a swing is, as a trigger pull).
	function Crowd.CritFactor(gun)
		if gun.Spell == "Eye" then return 1 end
		return 1 + GunsCore.Tune.CRIT_CHANCE * (GunsCore.Tune.CRIT_MULTIPLIER - 1)
	end

	-- One shot at `aim` against `crowd` (bodies with x, z, hp): the damage each body takes, as WeaponService.shoot adds
	-- it up. Returns the map body -> damage and the shot's direction.
	function Crowd.Resolve(gun, crowd, aim, seed, isCrit)
		bodies.Count = 0
		for _, body in crowd do
			GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
		end

		local direction = (aim - EYE).Unit
		local pellets = math.min(gun.Pellets, GunsCore.Tune.MAX_PELLETS)
		local pelletDamage = Crowd.PelletDamage(gun, isCrit)
		local pad = gun.HitRadius + LAG_PAD
		local pierce = gun.Pierce or 0
		local damage = {}
		GunsCore.PelletDirections(direction, seed, gun.SpreadDeg, pellets, directions, gun.FanDeg)
		for pellet = 1, pellets do
			local unit = directions[pellet]
			local index, distance = GunsCore.CastBodies(bodies, EYE, unit, gun.Range, pad, -1)
			local piercesLeft = pierce
			local stoppedIn = nil
			local dealt = pelletDamage
			while index > 0 do
				local body = crowd[index]
				local total = (damage[body] or 0) + dealt
				damage[body] = total
				-- A body it pulverizes costs it no pierce, and it goes on weaker.
				if total >= body.max * OVERKILL_RATIO then
					dealt *= GunsCore.Tune.OVERKILL_PIERCE_KEEP
				elseif piercesLeft == 0 then
					stoppedIn = body
					break
				else
					piercesLeft -= 1
				end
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
		-- Its own stream, so the crowd drawn is the same with crits or without.
		local critRandom = H.Random.new(seed * 7907 + 13)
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

		-- The Spatula's bodies in flight: { Flight, LeftAt, SweptTo, Generation, IsFlip, Struck, Damage }.
		local flights = {}

		-- `hit`'s bodies take `blow` (Smack's own: Damage, the swing's Figure, Shove, and the way the struck go, IsAway
		-- from From or bent off Way by a body flying at From, and what it bats, Generation and IsFlip); then each dead
		-- one (not a boss) is batted on while its chain may still bowl, and each living one shoved.
		local function smackDeal(hit, blow, now)
			if #hit == 0 then return end
			local taken, feet = {}, {}
			for _, body in hit do
				taken[body] = blow.Damage
				feet[body] = Vector3.new(body.x, 0, body.z)
			end
			land(taken, nil)
			for _, body in hit do
				local at = feet[body]
				local way = if blow.IsAway
					then SpatulaCore.Away(blow.From, at, blow.Way)
					else SpatulaCore.Deflect(blow.Way, blow.From, at)
				if body.hp <= 0 then
					if not body.data.IsBoss and blow.Generation <= Spatula.BOWL_GENERATIONS then
						flights[#flights + 1] = {
							Flight = SpatulaCore.Bat(at, way, blow.IsFlip),
							LeftAt = now,
							SweptTo = 0,
							Generation = blow.Generation,
							IsFlip = blow.IsFlip,
							Struck = {},
							Damage = blow.Figure,
						}
					end
				elseif blow.Shove > 0 and not body.data.IsBoss then
					body.x += way.X * blow.Shove / body.mass
					body.z += way.Z * blow.Shove / body.mass
				end
			end
		end

		-- What a flying body deals (a bowl or a landing): `share` of its swing, `isAway` from `from` or bent off its way.
		local function chainBlow(spell, share, isAway, from)
			return {
				Damage = spell.Damage * share,
				Figure = spell.Damage,
				Shove = Spatula.BOWL_SHOVE,
				IsAway = isAway,
				From = from,
				Way = spell.Flight.Way,
				Generation = spell.Generation + 1,
				IsFlip = false,
			}
		end

		-- Swing number `count` at `target` from the player's feet.
		local function smack(target, count, isCrit, now)
			local way = SpatulaCore.Away(Vector3.zero, Vector3.new(target.x, 0, target.z), Vector3.new(0, 0, -1))
			local isFlip = SpatulaCore.IsFlip(count)
			local reach, cosHalf, most = SpatulaCore.Sector(count)
			local figure = gun.Damage * (if isFlip then Spatula.FLIP_SCALE else 1)
			local hit = {}
			for _, body in crowd do
				if SpatulaCore.InSector(body.x, body.z, body.aim.z, way.X, way.Z, reach, cosHalf) then
					hit[#hit + 1] = body
				end
			end
			-- The nearest `most` of them.
			table.sort(hit, function(a, b)
				return a.x * a.x + a.z * a.z < b.x * b.x + b.z * b.z
			end)
			for index = #hit, most + 1, -1 do
				hit[index] = nil
			end
			smackDeal(hit, {
				Damage = figure * (if isCrit then GunsCore.Tune.CRIT_MULTIPLIER else 1),
				Figure = figure,
				Shove = if isFlip then Spatula.FLIP_SHOVE else gun.Knockback or 0,
				IsAway = true,
				From = Vector3.zero,
				Way = way,
				Generation = 1,
				IsFlip = isFlip,
			}, now)
		end

		-- Each flight's step: a low one bowls over the bodies near its line under it, a flip's bursts where it lands.
		local function stepFlights(now)
			for index = #flights, 1, -1 do
				local spell = flights[index]
				local flight = spell.Flight
				local t = math.min(now - spell.LeftAt, flight.Seconds)
				if spell.IsFlip then
					if t < flight.Seconds then continue end
					table.remove(flights, index)
					local at = SpatulaCore.At(flight, flight.Seconds)
					local hit = {}
					for _, body in crowd do
						local dx, dz = body.x - at.X, body.z - at.Z
						if dx * dx + dz * dz <= Spatula.LAND_RADIUS * Spatula.LAND_RADIUS then hit[#hit + 1] = body end
					end
					smackDeal(hit, chainBlow(spell, Spatula.LAND_SHARE, true, at), now)
					continue
				end

				local hit = {}
				local steps = math.max(1, math.ceil((t - spell.SweptTo) * flight.Speed / 1.5))
				for step = 1, steps do
					local at = spell.SweptTo + (t - spell.SweptTo) * step / steps
					if SpatulaCore.Height(flight, at) > Spatula.BOWL_HEIGHT then continue end
					local point = SpatulaCore.At(flight, at)
					for _, body in crowd do
						if spell.Struck[body] or body.hp <= 0 then continue end
						local dx, dz = body.x - point.X, body.z - point.Z
						if dx * dx + dz * dz <= Spatula.BOWL_RADIUS * Spatula.BOWL_RADIUS then
							spell.Struck[body] = true
							hit[#hit + 1] = body
						end
					end
				end
				spell.SweptTo = t
				if t >= flight.Seconds then table.remove(flights, index) end
				smackDeal(hit, chainBlow(spell, Spatula.BOWL_SHARE, false, SpatulaCore.At(flight, t)), now)
			end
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
				if spell.Kind == "Rocket" then
					local radius = gun.SplashRadius or 0
					local damage = {}
					for _, body in crowd do
						local dx, dz = body.x - spell.X, body.z - spell.Z
						if dx * dx + dz * dz > radius * radius then continue end
						damage[body] = if body == spell.Body
							then spell.Damage
							else spell.Damage * GunsCore.Tune.SPLASH_SHARE
					end
					land(damage, nil)
					if gun.Knockback then
						for _, body in crowd do
							if not damage[body] or body.data.IsBoss then continue end
							local dx, dz = body.x - spell.X, body.z - spell.Z
							local distance = math.max(math.sqrt(dx * dx + dz * dz), 0.1)
							local near = 1 - math.min(distance / math.max(radius, 1), 1) * (1 - BLAST_SHOVE_EDGE)
							local push = gun.Knockback * near / body.mass
							body.x += dx / distance * push
							body.z += dz / distance * push
						end
					end
					continue
				end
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
			if #flights > 0 then stepFlights(now) end

			if #crowd == 0 then
				if toSpawn == 0 and #spells == 0 and #flights == 0 then
					ran = now
					break
				end
				continue
			end

			if now < nextShotAt then continue end
			-- A swing waits for a body in its reach: swung at the air it would only be spent.
			if gun.Spell == "Smack" then
				local reach = SpatulaCore.Sector(shots + 1)
				local isNear = false
				for _, body in crowd do
					local far = reach + body.aim.z
					if body.x * body.x + body.z * body.z <= far * far then
						isNear = true
						break
					end
				end
				if not isNear then continue end
			end
			-- Kept on the gun's own rhythm, not re-armed from this step: the game checks every frame, and re-arming at
			-- this 20 Hz step would round a 0.1 s gun down to one shot every 0.15 s.
			nextShotAt = math.max(nextShotAt + gun.FireInterval, now - DT)
			shots += 1
			local isCrit = Crowd.RollCrit(critRandom)

			-- A spell's aim passes over a body an eye up (flying or gathering) will burst on, unless every body is one
			-- (WeaponController's spellPoint).
			local taken = nil
			if gun.Spell == "Eye" then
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

			if gun.Spell == "Smack" then
				smack(target, shots, isCrit, now)
				continue
			end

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

			-- A lob (TGun.Lob) comes down on the body aimed at, after its hang and its time over the ground.
			local lob = gun.Lob
			if lob and gun.ProjectileSpeed then
				local flat = Vector3.new(target.x - EYE.X, 0, target.z - EYE.Z).Magnitude
				local landAt = now + lob.Hang + math.min(flat, gun.Range) / gun.ProjectileSpeed
				spells[#spells + 1] = {
					Kind = "Rocket",
					Body = target,
					Damage = Crowd.PelletDamage(gun, isCrit),
					X = target.x,
					Z = target.z,
					LandAt = landAt,
					EndAt = landAt,
					Pulled = {},
				}
				continue
			end

			if gun.ProjectileSpeed then
				-- It stops in the first body on its line to the lined-up aim, or at its range.
				local direction = (Crowd.LineUp(gun, crowd, target) - EYE).Unit
				bodies.Count = 0
				for _, body in crowd do
					GunsCore.AddBody(bodies, Vector3.new(body.x, 0, body.z), body.aim.z, body.aim.y)
				end
				local index, distance =
					GunsCore.CastBodies(bodies, EYE, direction, gun.Range, gun.HitRadius + LAG_PAD, -1)
				if index == 0 then distance = gun.Range end
				local at = EYE + direction * distance
				spells[#spells + 1] = {
					Kind = "Rocket",
					Body = if index > 0 then crowd[index] else nil,
					Damage = Crowd.PelletDamage(gun, isCrit),
					X = at.X,
					Z = at.Z,
					LandAt = now + distance / gun.ProjectileSpeed,
					EndAt = now + distance / gun.ProjectileSpeed,
					Pulled = {},
				}
				continue
			end

			local damage, direction =
				Crowd.Resolve(gun, crowd, Crowd.LineUp(gun, crowd, target), seed * 7919 + shots, isCrit)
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
