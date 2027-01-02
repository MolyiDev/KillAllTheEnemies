-- The Slime's and the Dragon's abilities for classes.luau (Balance.md section 15), dealt on their server kinds' numbers
-- (AbilityService/Kinds/SlimeBall, BouncePad, GiantSlime, FireBreath, FireTornado, DragonForm; Fires, Falls, Passives/Wildfire
-- and their Cores), simplified where the crowd model has no room for the real thing:
--   * the player stays at the origin: while a Giant Slime or a dragon travels it is the field that goes past them (shift), so
--     whoever it left behind has to walk to where it is now, as in play; there are no walls;
--   * a body in the air (flung, lifted) is held and bites nobody until it is down; heights are not kept;
--   * the slime and the dragon go where the skill aims (classes.luau's SKILLS); a pass of the dragon's bends TURN_AIR a second;
--   * nobody bursts the slime early, and a dragon breathes for as long as anybody is in reach;
--   * a pro breathes before their tornado when both are ready (it drinks the fires).
-- The numbers marked KEEP IN STEP are locals of those server modules.
--   local Kits = require("./slimedragon")(H, TUNES);  local kit = Kits.New("Slime", env)
local DT = 0.05
local LEAST = 3

return function(H, TUNES)
	local CORE = "ReplicatedStorage/GlobalShared/Core/"
	local BallCore = H.require(CORE .. "SlimeBallCore")
	local PadCore = H.require(CORE .. "BouncePadCore")
	local GiantCore = H.require(CORE .. "GiantSlimeCore")
	local FireCore = H.require(CORE .. "DragonFireCore")
	local FormCore = H.require(CORE .. "DragonFormCore")

	-- A Core's numbers with TUNE's on top: `TUNE="Form.BREATH_SHARE=0.12,Giant.DIGEST_SHARE=0.5"`.
	local function tuned(prefix, tune)
		local copy = table.clone(tune)
		for key, value in TUNES do
			local field = string.match(key, `^{prefix}%.([%u_]+)$`)
			if field then copy[field] = assert(tonumber(value), key) end
		end
		return copy
	end
	local Ball = tuned("Ball", BallCore.Tune)
	local Pad = tuned("Pad", PadCore.Tune)
	local Giant = tuned("Giant", GiantCore.Tune)
	local Breath = tuned("Breath", FireCore.Breath)
	local Twister = tuned("Twister", FireCore.Tornado)
	local Form = tuned("Form", FormCore.Tune)
	local Beats = FormCore.Beats
	local GENERATIONS = BallCore.GENERATIONS

	-- KEEP IN STEP: Fires' Tune.
	local Fire =
		tuned("Fire", { LOOK_SECONDS = 0.25, HURT_SECONDS = 0.5, LINGER = 1.5, MERGE = 0.7, MOST_A_CASTER = 34 })
	-- KEEP IN STEP: FireTornado's Tune.
	local Spin = tuned("Tornado", {
		HURT_SECONDS = 0.25,
		BURN_SECONDS = 2.5,
		BURN_SHARE = 0.7,
		LIFT_SECONDS = 0.1,
		LIFTS_A_LOOK = 5,
		LOOK_SECONDS = 0.3,
		CELL = 8,
		STAY = 1.35,
		FAR_COST = 0.008,
		CLEAR = 3,
		TAKE_SHARE = 0.95,
		THROW_LEAST = 5,
		THROW_MOST = 13,
		LAND_SHARE = 1.5,
		UNDER_SHARE = 0.5,
		LAND_RADIUS = 2.5,
		LIE_SECONDS = 0.8,
		LIE_WALK = 0.2,
		CALM_SECONDS = 0.6,
		BLAST_TIMES = 4.5,
		BLAST_GROW = 0.5,
		BLAST_SHOVE = 9,
		FIRES = 6,
		FIRE_AT = 0.62,
		FIRE_SHARE = 0.4,
		FIRE_SECONDS = 5,
	})
	-- KEEP IN STEP: Wildfire's Tune.
	local Wild = tuned(
		"Wildfire",
		{ REACH = 9, TARGETS = 3, SECONDS = 3, DECAY = 0.72, LEAST = 0.2, LEAPS_A_SECOND = 22, LEAPS_A_STEP = 12 }
	)
	-- The dragon's, in the air (its maker's word, 2026-12-31) and on its feet (the body's slow turn with the neck's reach), degrees
	-- a second; the wait for its wing beat before it comes down, of BEAT_WAIT at most.
	local TURN_AIR, TURN_FEET, BEAT_WAIT = 46, 120, 0.6
	-- How often a player aims a held thing again, by skill (seconds).
	local REAIM = { best = 0.2, nearest = 0.4, any = 1 }

	local function wrap(angle)
		return (angle + math.pi) % (2 * math.pi) - math.pi
	end

	local function turned(from, to, most)
		return from + math.clamp(wrap(to - from), -most, most)
	end

	local Kits = {}

	-- `env`: the wave's hands on the crowd (classes.luau's Begin). The kit answers Step(now), Ultimate(now), Kill(body, now),
	-- Blow(landed, now) and IsArmed(now) (whether the gun shoots).
	function Kits.New(className, env)
		local crowd, abilities, skill = env.Crowd, env.Abilities, env.Skill
		local random, later, deal = env.Random, env.Later, env.Deal
		-- Everything that lies in the world, moved with the bodies when the player travels.
		local placed = {}

		local function place(x, z)
			local spot = { X = x, Z = z }
			placed[spot] = true
			return spot
		end

		local function shift(dx, dz)
			for _, body in crowd do
				body.x -= dx
				body.z -= dz
			end
			for spot in placed do
				spot.X -= dx
				spot.Z -= dz
			end
		end

		-- A body no blow of ours moves: a boss, or what does not walk.
		local function isHeavy(body)
			return body.data.IsBoss or body.speed == 0
		end

		local function hold(body, untilAt)
			body.lure = { Held = untilAt }
		end

		local function letGo(body)
			body.lure = nil
		end

		-- The bodies within `radius` and their own half width of (x, z), those `skip` holds left out.
		local function touching(x, z, radius, skip)
			local out = {}
			for _, body in crowd do
				if body.hp <= 0 or (skip and skip[body]) then continue end
				local far = radius + body.aim.z
				if (body.x - x) ^ 2 + (body.z - z) ^ 2 <= far * far then out[#out + 1] = body end
			end
			return out
		end

		local function blow(name, bodies, figure, now)
			if #bodies == 0 then return end
			local damage = {}
			for _, body in bodies do
				damage[body] = figure
			end
			deal(name, damage, now)
		end

		local function shove(bodies, x, z, studs)
			local moved = {}
			for _, body in bodies do
				if body.hp > 0 and not isHeavy(body) then moved[body] = true end
			end
			env.ShoveOff(moved, x, z, function()
				return studs
			end)
		end

		local function calm(bodies, untilAt)
			for _, body in bodies do
				body.calmUntil = math.max(body.calmUntil or 0, untilAt)
			end
		end

		local function slow(body, untilAt, share)
			body.slowUntil, body.slowShare = untilAt, share
		end

		-- The angle the skill looks at within `range`, or nil with nobody there; `skip(x, z)` leaves bodies out.
		local function look(range, radius, skip)
			local x, z
			if skill.Aim == "best" then
				x, z = env.BestSpot(0, 0, range, radius, skip)
			else
				local body = env.PickBody(0, 0, range, skip)
				if body then
					x, z = body.x, body.z
				end
			end
			if not x then return nil end
			return math.atan2(z, x) + (random() - 0.5) * math.rad(skill.Off * 5)
		end

		-------------------------------------------------------------------- the Slime Ball
		local taken = {}
		local slime = nil

		local function seek(x, z, hits, apart)
			local best, score = nil, math.huge
			for _, body in crowd do
				if body.hp <= 0 or body.isFlung then continue end
				local dx, dz = body.x - x, body.z - z
				local distance = math.sqrt(dx * dx + dz * dz)
				if distance > Ball.SEEK then continue end
				local worth = distance + (taken[body] or 0) * Ball.TAKEN + (hits[body] or 0) * Ball.HIT
				if apart and distance > 0.1 then
					worth += math.max(dx / distance * apart[1] + dz / distance * apart[2], 0) * Ball.SAME_WAY
				end
				if worth < score then
					best, score = body, worth
				end
			end
			return best
		end

		local function aimAt(ball, body)
			local before = ball.Body
			if before then
				local left = (taken[before] or 1) - 1
				taken[before] = if left > 0 then left else nil
			end
			ball.Body = body
			if body then taken[body] = (taken[body] or 0) + 1 end
		end

		local land
		local function fly(ball, body, now, seconds)
			aimAt(ball, body)
			later(now + seconds, function(at)
				land(ball, at)
			end)
		end

		-- On the floor looking round until somebody comes, or it pops.
		local function sit(ball, now, untilAt)
			later(now + Ball.LOOK_SECONDS, function(at)
				local body = seek(ball.Spot.X, ball.Spot.Z, ball.Brood.Hits)
				if body then
					local studs = math.sqrt((body.x - ball.Spot.X) ^ 2 + (body.z - ball.Spot.Z) ^ 2)
					fly(ball, body, at, BallCore.HopSeconds(math.max(ball.Generation, 2), studs, random()))
				elseif at < untilAt then
					sit(ball, at, untilAt)
				else
					placed[ball.Spot] = nil
				end
			end)
		end

		function land(ball, now)
			local target = ball.Body
			local spot, brood = ball.Spot, ball.Brood
			if not target or target.hp <= 0 then
				-- Its monster is gone: another from there, or down to the floor to wait.
				aimAt(ball, nil)
				if target then
					spot.X, spot.Z = target.x, target.z
				end
				local other = seek(spot.X, spot.Z, brood.Hits)
				if other then
					local studs = math.sqrt((other.x - spot.X) ^ 2 + (other.z - spot.Z) ^ 2)
					local hop = BallCore.HopSeconds(math.max(ball.Generation, 2), studs, 0.5)
					fly(ball, other, now, math.max(Ball.TURN_LEAST, hop * 0.7))
				else
					sit(ball, now, now + Ball.WAIT_SECONDS)
				end
				return
			end

			local generation = GENERATIONS[ball.Generation]
			local x, z = target.x, target.z
			local ability = abilities[1]
			local struck = env.Near(x, z, ability.Radius * ball.Size * generation.Splat)
			if not table.find(struck, target) then struck[#struck + 1] = target end
			for _, body in struck do
				brood.Hits[body] = (brood.Hits[body] or 0) + 1
			end
			blow("Slime Ball", struck, ability.Damage * generation.Damage, now)
			if target.hp > 0 and not isHeavy(target) then
				local far = math.max(math.sqrt(x * x + z * z), 0.1)
				target.x += x / far * Ball.SHOVE / target.mass
				target.z += z / far * Ball.SHOVE / target.mass
			end
			aimAt(ball, nil)
			placed[spot] = nil
			if ball.Generation >= BallCore.LAST then return end

			local apart = nil
			for _ = 1, 2 do
				local half = {
					Generation = ball.Generation + 1,
					Size = ball.Size,
					Brood = brood,
					Spot = place(x, z),
					Body = nil,
				}
				local body = seek(x, z, brood.Hits, apart)
				local dx, dz = if body then body.x - x else 0, if body then body.z - z else 0
				local studs = if body then math.sqrt(dx * dx + dz * dz) else Ball.FLOOR_HOP
				apart = if body and studs > 0.1 then { dx / studs, dz / studs } else nil
				local seconds
				if half.Generation < BallCore.LAST then
					seconds = BallCore.HopSeconds(half.Generation, studs, random())
				else
					if brood.Chained == 0 then
						brood.ChainFrom = now + BallCore.HopSeconds(half.Generation, studs, 0.5) + Ball.CHAIN_WAITS
					end
					local at = brood.ChainFrom + brood.Chained * Ball.CHAIN / math.max(brood.Chain - 1, 1)
					brood.Chained += 1
					seconds = math.max(at - now, Ball.CHAIN_LEAST)
				end
				fly(half, body, now, seconds)
			end
		end

		local function stepBall(now)
			if not env.CanCast(1, now) then return end
			local ability = abilities[1]
			local isRiding = slime ~= nil
			local count, size = if isRiding then Ball.PAIR else 1, if isRiding then Giant.EMPOWERED_SIZE else 1
			local x, z = env.AimSpot(
				ability.Range,
				ability.Radius,
				if slime
					then function(bx, bz)
						return bx * bx + bz * bz < slime.Reach * slime.Reach
					end
					else nil
			)
			if not x or env.Count(x, z, Ball.SEEK) < (if isRiding then 1 else LEAST) then return end
			env.Pay(1, now)
			local brood = { Hits = {}, ChainFrom = 0, Chained = 0, Chain = count * 2 ^ (BallCore.LAST - 1) }
			for index = 1, count do
				local body = seek(x, z, brood.Hits)
				local tx, tz = if body then body.x else x, if body then body.z else z
				local ball = { Generation = 1, Size = size, Brood = brood, Spot = place(tx, tz), Body = nil }
				fly(ball, body, now, BallCore.ThrowSeconds(math.sqrt(tx * tx + tz * tz)) + (index - 1) * 0.09)
			end
		end

		-------------------------------------------------------------------- the Bounce Pad
		local pad = nil

		-- `body` down at `to` after `seconds`: what it deals to itself and those under it; `catch(at)` true when the pad has it.
		local function fling(name, body, to, seconds, figure, under, radius, lie, walk, now, catch)
			body.isFlung = true
			hold(body, now + seconds + 1)
			later(now + seconds, function(at)
				body.isFlung = nil
				placed[to] = nil
				if body.hp <= 0 then return end
				body.x, body.z = to.X, to.Z
				letGo(body)
				calm({ body }, at + 0.4)
				if catch and catch(at) then return end
				local below = {}
				for _, other in touching(to.X, to.Z, radius) do
					if other ~= body and not other.isFlung then below[#below + 1] = other end
				end
				blow(name, below, figure * under, at)
				blow(name, { body }, figure, at)
				for _, other in below do
					if other.hp > 0 and not other.data.IsBoss then slow(other, at + lie, walk) end
				end
				slow(body, at + lie, walk)
			end)
		end

		local throwUp
		local function landingOf(body, bounce)
			local radius = abilities[2].Radius
			local dx, dz = body.x - pad.Spot.X, body.z - pad.Spot.Z
			local out = math.sqrt(dx * dx + dz * dz)
			local face = math.atan2(-pad.Spot.Z, -pad.Spot.X)
			local straight = if out > 0.3 then wrap(math.atan2(dz, dx) - face) else (random() * 2 - 1) * math.pi
			local hidesFace = out > radius * Pad.NEAR_OUT and math.abs(straight) < Pad.NEAR_WIDE
			if not hidesFace and bounce < Pad.BOUNCES and random() < Pad.RETURN[bounce] then
				local angle, far = random() * 2 * math.pi, radius * Pad.RETURN_WITHIN * random()
				return pad.Spot.X + math.cos(angle) * far, pad.Spot.Z + math.sin(angle) * far, true
			end
			local bestX, bestZ, best = body.x, body.z, -1
			for _ = 1, Pad.TRIES do
				local angle = straight + (random() * 2 - 1) * Pad.SIDEWAYS
				local side = if straight < 0 then -1 else 1
				if hidesFace then
					angle = side * (Pad.NEAR_ASIDE.Min + random() * (Pad.NEAR_ASIDE.Max - Pad.NEAR_ASIDE.Min))
				elseif math.abs(angle) < Pad.NEAR_CLEAR then
					angle = side * (Pad.NEAR_CLEAR + math.abs(angle))
				end
				local far = radius + Pad.OUT.Min + random() * (Pad.OUT.Max - Pad.OUT.Min)
				local x, z = pad.Spot.X + math.cos(face + angle) * far, pad.Spot.Z + math.sin(face + angle) * far
				local worth = 0
				for _, other in crowd do
					if other == body or other.isFlung or other.hp <= 0 then continue end
					if (other.x - x) ^ 2 + (other.z - z) ^ 2 <= (abilities[2].BlastRadius + 1) ^ 2 then
						worth += 1
					end
				end
				if worth > best then
					bestX, bestZ, best = x, z, worth
				end
			end
			return bestX, bestZ, false
		end

		function throwUp(bodies, bounce, now)
			local ability, own = abilities[2], pad
			blow("Bounce Pad", bodies, ability.Damage * Pad.SLAP, now)
			local flung = 0
			for _, body in bodies do
				if body.hp <= 0 then continue end
				if isHeavy(body) or flung >= Pad.MOST then
					own.Heavy[body] = true
					continue
				end
				flung += 1
				local seconds = Pad.SECONDS[bounce] * (1 + (random() * 2 - 1) * Pad.SECONDS_SPREAD)
				local x, z, isBack = landingOf(body, bounce)
				local figure = ability.Damage * Pad.LAND[bounce]
				fling(
					"Bounce Pad",
					body,
					place(x, z),
					seconds,
					figure,
					Pad.UNDER,
					ability.BlastRadius,
					Pad.LIE,
					Pad.LIE_WALK,
					now,
					if isBack
						then function(at)
							if pad ~= own then return false end
							throwUp({ body }, bounce + 1, at)
							return true
						end
						else nil
				)
			end
		end

		local function onPad()
			local out, isNear = {}, false
			for _, body in crowd do
				if body.isFlung or pad.Heavy[body] or body.hp <= 0 then continue end
				local dx, dz = body.x - pad.Spot.X, body.z - pad.Spot.Z
				if dx * dx + dz * dz <= (abilities[2].Radius + Pad.GRACE) ^ 2 then
					out[#out + 1] = body
					-- On the side its owner is: thrown sooner.
					if dx * pad.Spot.X + dz * pad.Spot.Z < 0 then isNear = true end
				end
			end
			return out, isNear
		end

		local function stepPad(now)
			local ability = abilities[2]
			if env.CanCast(2, now) then
				local x, z, n = env.AimSpot(ability.Range, ability.Radius)
				if x and n >= LEAST then
					env.Pay(2, now)
					local flight = PadCore.FlightSeconds(math.sqrt(x * x + z * z))
					if pad then placed[pad.Spot] = nil end
					pad = { Spot = place(x, z), LandsAt = now + flight, EndsAt = now + flight + ability.Duration }
					pad.ThrowsAt, pad.ThrewAt, pad.Heavy = pad.LandsAt, now, {}
				end
			end
			if not pad or now < pad.LandsAt then return end
			if now >= pad.EndsAt then
				placed[pad.Spot] = nil
				pad = nil
				return
			end
			if now >= pad.ThrowsAt then
				pad.ThrowsAt, pad.ThrewAt = math.huge, now
				throwUp(onPad(), 1, now)
			elseif pad.ThrowsAt == math.huge and now - pad.ThrewAt >= Pad.GAP - Pad.GIVE then
				local bodies, isNear = onPad()
				if #bodies > 0 then pad.ThrowsAt = now + (if isNear then Pad.GIVE_NEAR else Pad.GIVE) end
			end
		end

		-------------------------------------------------------------------- the Giant Slime
		local shieldUntil = -math.huge
		local GOLDEN = math.pi * (3 - math.sqrt(5))

		local function swallow(now)
			local ability, reach = abilities[3], slime.Reach
			for _, body in crowd do
				if slime.Held[body] or body.hp <= 0 or body.isFlung then continue end
				local away = body.x * body.x + body.z * body.z
				if isHeavy(body) or body.aim.y > Giant.BIG_TALL or body.aim.z > Giant.BIG_WIDE then
					local near = reach + body.aim.z
					if away > near * near or now < (slime.Bumped[body] or 0) then continue end
					slime.Bumped[body] = now + Giant.BUMP_SECONDS
					slime.Bumps[#slime.Bumps + 1] = body
					continue
				end
				if away > (reach * Giant.REACH_IN) ^ 2 or #slime.Belly >= Giant.BELLY_MOST then continue end
				slime.Belly[#slime.Belly + 1] = body
				slime.Held[body] = now + Giant.DIGEST_FROM
				slime.Swallowed += 1
				hold(body, math.huge)
			end
			-- (dealt after the walk over the crowd: a death takes a body out of it)
			local bumped = slime.Bumps
			slime.Bumps = {}
			blow("Giant Slime", bumped, ability.Damage * Giant.BUMP_SHARE, now)
			shove(bumped, 0, 0, Giant.BUMP_SHOVE)
		end

		local function digest(now)
			local due, kept = {}, {}
			for _, body in slime.Belly do
				if body.hp <= 0 then
					slime.Held[body] = nil
					continue
				end
				kept[#kept + 1] = body
				if now >= slime.Held[body] then
					slime.Held[body] += Giant.DIGEST_EVERY
					due[#due + 1] = body
				end
			end
			slime.Belly = kept
			for index, body in kept do
				local out = slime.Reach * 0.5 * math.sqrt((index - 0.5) / math.max(#kept, 6))
				body.x, body.z = math.cos(index * GOLDEN) * out, math.sin(index * GOLDEN) * out
			end
			blow("Giant Slime", due, abilities[3].Damage * Giant.DIGEST_SHARE, now)
		end

		local function hunt(now, spot, wait, littles)
			local best, score = nil, math.huge
			for _, body in crowd do
				if body.hp <= 0 then continue end
				local distance = math.sqrt((body.x - spot.X) ^ 2 + (body.z - spot.Z) ^ 2)
				if distance > Giant.HUNT_REACH then continue end
				local worth = distance + (littles.Taken[body] or 0) * (if body.data.IsBoss then 8 else Giant.HUNT_REACH)
				if worth < score then
					best, score = body, worth
				end
			end
			if not best then
				littles.Left -= 1
				placed[spot] = nil
				return
			end
			littles.Taken[best] = (littles.Taken[best] or 0) + 1
			local far = math.sqrt((best.x - spot.X) ^ 2 + (best.z - spot.Z) ^ 2)
			local takes = math.clamp(far / Giant.HUNT_SPEED, Giant.HUNT_LEAST, Giant.HUNT_MOST) + wait
			later(now + takes, function(at)
				littles.Taken[best] -= 1
				if best.hp <= 0 then
					hunt(at, spot, 0, littles)
					return
				end
				spot.X, spot.Z = best.x, best.z
				later(at + Giant.SIT_SECONDS, function(when)
					littles.Left -= 1
					placed[spot] = nil
					local x, z = if best.hp > 0 then best.x else spot.X, if best.hp > 0 then best.z else spot.Z
					blow(
						"Giant Slime",
						touching(x, z, Giant.LITTLE_REACH),
						abilities[3].Damage * Giant.LITTLE_SHARE,
						when
					)
				end)
			end)
		end

		local function stepSlime(now)
			if not slime then return end
			local ability = abilities[3]
			if slime.Littles then
				if slime.Littles.Left <= 0 then
					slime = nil
					env.EndUltimate()
				end
				return
			end
			if now < slime.LandsAt then return end
			if not slime.IsDown then
				slime.IsDown = true
				swallow(now)
				local struck = touching(0, 0, slime.Reach + Giant.LAND_PAST, slime.Held)
				blow("Giant Slime", struck, ability.Damage * Giant.LAND_SHARE, now)
				shove(struck, 0, 0, Giant.LAND_SHOVE)
				calm(struck, now + 0.6)
			end
			local wanted = GiantCore.Reach(ability.Radius, slime.Swallowed)
			slime.Reach += math.clamp(wanted - slime.Reach, -Giant.SIZE_SPEED * DT, Giant.SIZE_SPEED * DT)
			if now < slime.EndsAt then
				if now >= slime.NextLook then
					slime.NextLook = now + REAIM[skill.Aim]
					local reach = slime.Reach
					slime.Wanted = look(70, reach, function(x, z)
						return x * x + z * z < reach * reach
					end)
				end
				if slime.Wanted then
					slime.Way = turned(slime.Way or slime.Wanted, slime.Wanted, math.rad(Giant.TURN_DEG) * DT)
					shift(math.cos(slime.Way) * ability.Speed * DT, math.sin(slime.Way) * ability.Speed * DT)
				end
				swallow(now)
				digest(now)
				return
			end
			digest(now)
			if now < slime.EndsAt + Giant.SWELL_SECONDS then return end
			-- The burst, then the slimelings.
			shieldUntil = now + Giant.AFTER_SHIELD
			for _, body in slime.Belly do
				letGo(body)
			end
			local struck = touching(0, 0, GiantCore.BurstReach(ability, slime.Reach))
			blow("Giant Slime", struck, ability.Damage * GiantCore.BurstScale(slime.Swallowed), now)
			shove(struck, 0, 0, Giant.BURST_SHOVE)
			calm(struck, now + 1)
			local littles = { Left = GiantCore.Littles(slime.Swallowed), Taken = {} }
			slime.Littles = littles
			for index = 1, littles.Left do
				hunt(now, place(0, 0), index * Giant.LITTLE_STAGGER, littles)
			end
		end

		-------------------------------------------------------------------- the dragons' fire
		local fires, alight = {}, {}
		local nextLookAt, nextHurtAt = 0, 0
		-- Wildfire: the leaps left, the hottest fire a body died in, those that died burning since the last step.
		local leaps, hottest, dead = Wild.LEAPS_A_SECOND, 0, {}

		local function light(name, body, untilAt, perSecond)
			local state = alight[body]
			if not state then
				alight[body] = { Name = name, Until = untilAt, PerSecond = perSecond }
				return
			end
			if perSecond >= state.PerSecond then
				state.Name, state.PerSecond = name, perSecond
			end
			state.Until = math.max(state.Until, untilAt)
		end

		local function burn(name, bodies, untilAt, perSecond)
			for _, body in bodies do
				light(name, body, untilAt, perSecond)
			end
		end

		local function lay(name, x, z, radius, untilAt, perSecond)
			for _, fire in fires do
				local near = math.min(fire.Radius, radius) * Fire.MERGE
				if (fire.Spot.X - x) ^ 2 + (fire.Spot.Z - z) ^ 2 > near * near then continue end
				fire.Until = math.max(fire.Until, untilAt)
				fire.PerSecond = math.max(fire.PerSecond, perSecond)
				fire.Radius = math.max(fire.Radius, radius)
				return
			end
			if #fires >= Fire.MOST_A_CASTER then
				local soonest = 1
				for index, fire in fires do
					if fire.Until < fires[soonest].Until then soonest = index end
				end
				placed[fires[soonest].Spot] = nil
				table.remove(fires, soonest)
			end
			fires[#fires + 1] =
				{ Name = name, Spot = place(x, z), Radius = radius, Until = untilAt, PerSecond = perSecond }
		end

		local function stepFires(now)
			-- Whoever died burning passes it on.
			leaps = math.min(leaps + Wild.LEAPS_A_SECOND * DT, Wild.LEAPS_A_SECOND)
			local most = Wild.LEAPS_A_STEP
			for _, death in dead do
				if leaps < 1 or most <= 0 then break end
				hottest = math.max(hottest, death.PerSecond)
				local heat = death.PerSecond * Wild.DECAY
				if heat < hottest * Wild.LEAST then continue end
				local near = {}
				for _, body in env.Near(death.X, death.Z, Wild.REACH) do
					if not alight[body] and body.hp > 0 then near[#near + 1] = body end
				end
				for _, body in env.NearestOf(death.X, death.Z, near, Wild.TARGETS) do
					if leaps < 1 or most <= 0 then break end
					leaps -= 1
					most -= 1
					light("Wildfire", body, now + Wild.SECONDS, heat)
				end
			end
			table.clear(dead)

			if now >= nextLookAt then
				nextLookAt = now + Fire.LOOK_SECONDS
				for index = #fires, 1, -1 do
					local fire = fires[index]
					if now >= fire.Until then
						placed[fire.Spot] = nil
						table.remove(fires, index)
						continue
					end
					burn(fire.Name, env.Near(fire.Spot.X, fire.Spot.Z, fire.Radius), now + Fire.LINGER, fire.PerSecond)
				end
			end
			if now >= nextHurtAt then
				nextHurtAt = now + Fire.HURT_SECONDS
				local byName = {}
				for body, state in alight do
					if now >= state.Until or body.hp <= 0 then
						alight[body] = nil
						continue
					end
					byName[state.Name] = byName[state.Name] or {}
					byName[state.Name][body] = state.PerSecond * Fire.HURT_SECONDS
				end
				for _, name in { "Fire Breath", "Fire Tornado", "Dragon Form", "Wildfire" } do
					if byName[name] then deal(name, byName[name], now) end
				end
			end
		end

		-- One blow of a breath from `ahead` studs out along `way`.
		local function breathe(name, now, way, ahead, reach, width, damage, floorRadius)
			local ux, uz = math.cos(way), math.sin(way)
			local perSecond = damage * Breath.FLOOR_SHARE
			for _, share in Breath.FLOOR_AT do
				local far = ahead + share * reach
				lay(name, ux * far, uz * far, floorRadius, now + Breath.FLOOR_SECONDS, perSecond)
			end
			local bands = {}
			for _, body in crowd do
				if body.hp <= 0 then continue end
				local along = body.x * ux + body.z * uz - ahead
				local half = body.aim.z
				if along < -half or along > reach + half then continue end
				local across = math.abs(body.z * ux - body.x * uz)
				if across > FireCore.HalfWidth(along, reach, width) + half then continue end
				local which = math.min(math.floor(math.clamp(along / reach, 0, 1) * Breath.BANDS) + 1, Breath.BANDS)
				bands[which] = bands[which] or {}
				table.insert(bands[which], body)
			end
			for which, bodies in bands do
				local share = (which - 1) / (Breath.BANDS - 1)
				later(now + Breath.FRONT_SECONDS * share, function(at)
					local push = Breath.PUSH_STUDS * math.max(1 - share / Breath.PUSH_SHARE, 0)
					local living = {}
					for _, body in bodies do
						if body.hp <= 0 then continue end
						living[#living + 1] = body
						if body.data.IsBoss then continue end
						slow(body, at + Breath.SLOW_SECONDS, Breath.SLOW_SHARE)
						if push > 0 and not isHeavy(body) then
							body.x += ux * push / body.mass
							body.z += uz * push / body.mass
						end
					end
					burn(name, living, at + Fire.LINGER + 1, perSecond)
					local hurts = damage * (Breath.NEAR_BLOW + (Breath.FAR_BLOW - Breath.NEAR_BLOW) * share)
					blow(name, living, hurts, at)
				end)
			end
		end

		local form = nil
		local breath = nil
		local function stepBreath(now)
			local ability = abilities[1]
			if not form and not breath and env.CanCast(1, now) and env.Count(0, 0, ability.Range) > LEAST then
				local way = look(ability.Range, ability.Radius)
				if way then
					env.Pay(1, now)
					breath = { Way = way, Wanted = way, EndsAt = now + ability.Duration, NextAt = now, LookAt = 0 }
				end
			end
			if not breath then return end
			if now >= breath.EndsAt or form then
				breath = nil
				return
			end
			if now >= breath.LookAt then
				breath.LookAt = now + REAIM[skill.Aim]
				breath.Wanted = look(ability.Range, ability.Radius) or breath.Wanted
			end
			breath.Way = turned(breath.Way, breath.Wanted, math.rad(Breath.TURN_DEG) * DT)
			if now < breath.NextAt then return end
			breath.NextAt += Breath.TICK
			local width = 2 * ability.Range * math.tan(math.rad(ability.AngleDeg / 2))
			breathe(
				"Fire Breath",
				now,
				breath.Way,
				Breath.SOURCE_AHEAD,
				ability.Range,
				width,
				ability.Damage,
				ability.Radius
			)
		end

		-------------------------------------------------------------------- the Fire Tornado
		local tornado = nil

		-- The middle of the thickest crowd near the player, nearer the tornado first among as thick (FireTornado.thickest).
		local function thickest()
			local ability = abilities[2]
			local cells = {}
			for _, body in crowd do
				if tornado.Lifted[body] or body.x ^ 2 + body.z ^ 2 > ability.Range ^ 2 then continue end
				local cx, cz = body.x // Spin.CELL, body.z // Spin.CELL
				local key = cx * 1000 + cz
				local cell = cells[key]
				if not cell then
					cell = { Count = 0, X = 0, Z = 0 }
					cells[key] = cell
				end
				cell.Count += 1
				cell.X += body.x
				cell.Z += body.z
			end
			local bestX, bestZ, best = nil, nil, 0
			for key in cells do
				local n, x, z = 0, 0, 0
				for dx = -1, 1 do
					for dz = -1, 1 do
						local beside = cells[key + dx * 1000 + dz]
						if not beside then continue end
						n += beside.Count
						x += beside.X
						z += beside.Z
					end
				end
				x /= n
				z /= n
				local distance = math.sqrt((x - tornado.Spot.X) ^ 2 + (z - tornado.Spot.Z) ^ 2)
				local worth = n * (1 - math.min(distance * Spin.FAR_COST, 0.8))
				if distance <= ability.Radius * 2 then
					worth *= Spin.STAY
				end
				if worth > best or (worth == best and bestX and x < bestX) then
					bestX, bestZ, best = x, z, worth
				end
			end
			return bestX, bestZ
		end

		local function throwOut(body, state, now)
			tornado.Lifted[body] = nil
			tornado.Count -= 1
			if body.hp <= 0 then return end
			local spot, radius = tornado.Spot, abilities[2].Radius * tornado.Size
			-- On along the way it goes round, and never at the player.
			local way = state.Angle + (now - state.Since) * Twister.TURNS_PER_SECOND * 2 * math.pi + math.rad(35)
			local toward = math.atan2(-spot.Z, -spot.X)
			if math.cos(way - toward) > 0.1 then way = 2 * toward + math.pi - way end
			local far = radius + Spin.THROW_LEAST + random() * (Spin.THROW_MOST - Spin.THROW_LEAST)
			fling(
				"Fire Tornado",
				body,
				place(spot.X + math.cos(way) * far, spot.Z + math.sin(way) * far),
				Twister.THROW,
				abilities[2].Damage * Spin.LAND_SHARE,
				Spin.UNDER_SHARE,
				Spin.LAND_RADIUS,
				Spin.LIE_SECONDS,
				Spin.LIE_WALK,
				now
			)
		end

		local function sortedLifted()
			local out = {}
			for body in tornado.Lifted do
				out[#out + 1] = body
			end
			table.sort(out, function(a, b)
				return tornado.Lifted[a].Order < tornado.Lifted[b].Order
			end)
			return out
		end

		local function stepTornado(now)
			local ability = abilities[2]
			if not tornado and not (form and not form.LandedAt) and env.CanCast(2, now) then
				local waits = skill.Aim == "best" and not form and #fires < LEAST and (breath or env.CanCast(1, now))
				if not waits and env.Count(0, 0, ability.Range) >= LEAST * 2 then
					local way = look(ability.Range, ability.Radius)
					if way then
						env.Pay(2, now)
						local born = if form then Twister.BORN_AHEAD_DRAGON else Twister.BORN_AHEAD
						local goesAt = now + Twister.SPIN_UP
						tornado = {
							Spot = place(math.cos(way) * born, math.sin(way) * born),
							Way = way,
							Size = 1,
							Added = 0,
							GoesAt = goesAt,
							EndsAt = goesAt + ability.Duration,
							HurtAt = goesAt,
							LiftAt = goesAt,
							LookAt = goesAt,
							Lifted = {},
							Count = 0,
							Order = 0,
						}
					end
				end
			end
			if not tornado or now < tornado.GoesAt then return end
			local spot, radius = tornado.Spot, ability.Radius * tornado.Size

			if now >= tornado.EndsAt + tornado.Added + Twister.COLLAPSE then
				for _, body in sortedLifted() do
					throwOut(body, tornado.Lifted[body], now)
				end
				local grown = 1 + (tornado.Size - 1) * Spin.BLAST_GROW
				local reach = ability.BlastRadius * grown
				local struck = env.Near(spot.X, spot.Z, reach)
				local perSecond = ability.Damage * Spin.BURN_SHARE
				burn("Fire Tornado", struck, now + Spin.BURN_SECONDS, perSecond)
				blow("Fire Tornado", struck, ability.Damage * Spin.BLAST_TIMES * grown, now)
				shove(struck, spot.X, spot.Z, Spin.BLAST_SHOVE)
				calm(struck, now + 0.6)
				local wide = reach * Spin.FIRE_SHARE
				lay("Fire Tornado", spot.X, spot.Z, wide, now + Spin.FIRE_SECONDS, perSecond)
				for index = 1, Spin.FIRES do
					local turn = index / Spin.FIRES * 2 * math.pi
					local out = reach * Spin.FIRE_AT
					lay(
						"Fire Tornado",
						spot.X + math.cos(turn) * out,
						spot.Z + math.sin(turn) * out,
						wide,
						now + Spin.FIRE_SECONDS,
						perSecond
					)
				end
				placed[spot] = nil
				tornado = nil
				return
			end

			if now < tornado.EndsAt + tornado.Added then
				if now >= tornado.LookAt then
					tornado.LookAt = now + Spin.LOOK_SECONDS
					tornado.PreyX, tornado.PreyZ = thickest()
				end
				-- Straight after it at one speed (FireTornado.travel); its middle keeps CLEAR and its radius off the player, and
				-- goes round them.
				local room = radius + Spin.CLEAR
				local off = math.max(math.sqrt(spot.X ^ 2 + spot.Z ^ 2), 0.1)
				tornado.AimX, tornado.AimZ = tornado.PreyX or tornado.AimX, tornado.PreyZ or tornado.AimZ
				if tornado.AimX then
					local px, pz = tornado.AimX, tornado.AimZ
					local out = math.sqrt(px * px + pz * pz)
					if out < room then
						local nx, nz =
							if out > 1 then px / out else spot.X / off, if out > 1 then pz / out else spot.Z / off
						px, pz = nx * room, nz * room
					end
					local ox, oz = px - spot.X, pz - spot.Z
					local far = math.sqrt(ox * ox + oz * oz)
					local studs = math.min(Twister.SPEED * DT, far)
					if far > 1e-3 then
						local x, z = spot.X + ox / far * studs, spot.Z + oz / far * studs
						if x * x + z * z < (room - 0.01) ^ 2 then
							local sx, sz = spot.X / off, spot.Z / off
							local ax, az = -sz, sx
							if ax * ox + az * oz < 0 then
								ax, az = -ax, -az
							end
							local wx, wz = sx, sz
							if off >= room - studs then
								wx, wz = sx * room + ax * studs - spot.X, sz * room + az * studs - spot.Z
							end
							local long = math.max(math.sqrt(wx * wx + wz * wz), 1e-3)
							x, z = spot.X + wx / long * studs, spot.Z + wz / long * studs
						end
						spot.X, spot.Z = x, z
					end
				end

				local drunk = 0
				for index = #fires, 1, -1 do
					local fire = fires[index]
					if (fire.Spot.X - spot.X) ^ 2 + (fire.Spot.Z - spot.Z) ^ 2 > (radius + 1) ^ 2 then continue end
					drunk += 1
					placed[fire.Spot] = nil
					table.remove(fires, index)
				end
				tornado.Size = math.min(tornado.Size + drunk * Twister.GROW, Twister.MOST)
				tornado.Added = math.min(tornado.Added + drunk * Twister.SECONDS_A_FIRE, Twister.SECONDS_MOST)
				if now >= tornado.LiftAt then
					tornado.LiftAt = now + Spin.LIFT_SECONDS
					local lifted = 0
					for _, body in env.Near(spot.X, spot.Z, radius * Spin.TAKE_SHARE) do
						if lifted >= Spin.LIFTS_A_LOOK or tornado.Count >= Twister.LIFTED_MOST then break end
						if tornado.Lifted[body] or body.isFlung or isHeavy(body) or body.lure then continue end
						if body.aim.y > Twister.HEAVY_TALL or body.aim.z > Twister.HEAVY_HALF then continue end
						lifted += 1
						tornado.Count += 1
						tornado.Order += 1
						tornado.Lifted[body] = {
							Angle = math.atan2(body.z - spot.Z, body.x - spot.X),
							Since = now,
							Order = tornado.Order,
						}
						hold(body, math.huge)
					end
				end
			end
			for _, body in sortedLifted() do
				local state = tornado.Lifted[body]
				local age = now - state.Since
				if body.hp <= 0 or age >= Twister.LIFT then
					throwOut(body, state, now)
					continue
				end
				local out = FireCore.FunnelAt(radius, (age / Twister.LIFT) ^ 2) * Twister.ORBIT
				local angle = state.Angle + age * Twister.TURNS_PER_SECOND * 2 * math.pi
				body.x, body.z = spot.X + math.cos(angle) * out, spot.Z + math.sin(angle) * out
			end
			if now >= tornado.HurtAt and now < tornado.EndsAt + tornado.Added then
				tornado.HurtAt = now + Spin.HURT_SECONDS
				local struck = touching(spot.X, spot.Z, radius)
				for body in tornado.Lifted do
					if body.hp > 0 and not table.find(struck, body) then struck[#struck + 1] = body end
				end
				burn("Fire Tornado", struck, now + Spin.BURN_SECONDS, ability.Damage * Spin.BURN_SHARE)
				blow("Fire Tornado", struck, ability.Damage, now)
			end
		end

		-------------------------------------------------------------------- the Dragon Form
		-- Whoever stands within `half` studs to either side of the way, `from` to `to` studs along it, once each (`done`).
		local function sweep(way, from, to, half, done)
			local ux, uz = math.cos(way), math.sin(way)
			local struck = {}
			for _, body in crowd do
				if done[body] or body.hp <= 0 then continue end
				local along = body.x * ux + body.z * uz
				if along < from - body.aim.z or along > to + body.aim.z then continue end
				if math.abs(body.z * ux - body.x * uz) > half + body.aim.z then continue end
				done[body] = true
				struck[#struck + 1] = body
			end
			return struck
		end

		-- Off the way to whichever side each stands, and on along it (DragonForm's blow).
		local function aside(bodies, way, studs)
			local ux, uz = math.cos(way), math.sin(way)
			for _, body in bodies do
				if body.hp <= 0 or isHeavy(body) then continue end
				local side = if body.z * ux - body.x * uz < 0 then -1 else 1
				local x, z = -uz * side * Form.ASIDE + ux, ux * side * Form.ASIDE + uz
				local length = math.sqrt(x * x + z * z)
				body.x += x / length * studs / body.mass
				body.z += z / length * studs / body.mass
			end
		end

		local NAME = "Dragon Form"
		local function stepFlight(now)
			local ability = abilities[3]
			local age = now - form.At
			local passEnd = Beats.FLAME + ability.Range / Form.PACE
			local lands = passEnd + BEAT_WAIT + Form.FORE
			if now >= form.LookAt then
				form.LookAt = now + REAIM[skill.Aim]
				form.Wanted = look(Form.FOOT_TO + 25, ability.Radius) or form.Wanted
			end
			if age >= Beats.HAND then form.Way = turned(form.Way, form.Wanted, math.rad(TURN_AIR) * DT) end
			local gone = if age < passEnd + BEAT_WAIT
				then FormCore.Pace(age) * DT
				else Form.LANDING_STUDS / Form.SETTLED * DT
			shift(math.cos(form.Way) * gone, math.sin(form.Way) * gone)

			if age >= Beats.LEAP and age <= Form.STRIP_UNTIL then
				local half, ahead = FormCore.Strip(age)
				local struck = sweep(form.Way, -gone, ahead, half, form.Struck)
				blow(NAME, struck, ability.Damage, now)
				aside(struck, form.Way, Form.STRIP_SHOVE)
				calm(struck, now + 0.6)
			end
			if age >= Beats.STROKE and age <= Form.GUST_UNTIL then
				local struck
				if not form.Stroke then
					form.Stroke, form.StrokeWay = place(0, 0), form.Way
					struck = touching(0, 0, Form.STROKE_REACH, form.Blown)
					for _, body in struck do
						form.Blown[body] = true
					end
				else
					local run = (age - Beats.STROKE) * Form.GUST_SPEED
					local ux, uz = math.cos(form.StrokeWay), math.sin(form.StrokeWay)
					local base = form.Stroke.X * ux + form.Stroke.Z * uz
					struck = sweep(form.StrokeWay, base + math.max(run - 8, 0), base + run, Form.GUST_HALF, form.Blown)
				end
				blow(NAME, struck, ability.Damage * Form.STROKE_SHARE, now)
				aside(struck, form.StrokeWay, Form.STROKE_SHOVE)
				calm(struck, now + 0.6)
			end
			-- (175 studs a second from its jaws: DragonForm's FLAME_SPEED; its neck brings it 42 degrees aside)
			if age >= Beats.FLAME + Form.FOOT_FROM / 175 and age <= passEnd then
				local way = turned(form.Way, form.Wanted, math.rad(42))
				local far = FormCore.FootAt(age - Beats.FLAME, 1)
				local x, z = math.cos(way) * far, math.sin(way) * far
				local struck = touching(x, z, ability.Radius, form.Burnt)
				local perSecond = ability.Damage * Form.ROAD_SHARE
				for _, body in struck do
					form.Burnt[body] = true
				end
				burn(NAME, struck, now + 2.5, perSecond)
				blow(NAME, struck, ability.Damage * Form.FLAME_SHARE, now)
				aside(struck, way, Form.FLAME_SHOVE)
				calm(struck, now + 0.6)
				local road = form.Road
				if not road or (road.X - x) ^ 2 + (road.Z - z) ^ 2 >= Form.ROAD_STEP ^ 2 then
					if road then placed[road] = nil end
					form.Road = place(x, z)
					lay(NAME, x, z, ability.Radius, now + Form.ROAD_SECONDS, perSecond)
				end
			end
			if age < lands then return end

			form.LandedAt, form.EndsAt = now, now + ability.Duration
			form.BreathAt, form.LookAt = now + Form.DRAW, now
			shieldUntil = now + Form.LANDING_SHIELD
			env.AddHealth(ability.BonusHealth)
			env.Empower(form.EndsAt, 2, Form.TORNADO_SECONDS)
			local struck = touching(0, 0, ability.BlastRadius)
			blow(NAME, struck, ability.Damage, now)
			shove(struck, 0, 0, Form.LAND_SHOVE)
			calm(struck, now + 0.8)
		end

		local function stepForm(now)
			if not form then return end
			if not form.LandedAt then
				stepFlight(now)
				return
			end
			local ability = abilities[3]
			if now >= form.EndsAt then
				if not form.IsBack then
					form.IsBack = true
					env.AddHealth(0)
					shieldUntil = now + FormCore.Back.END
				end
				if now >= form.EndsAt + FormCore.Back.END then
					for _, spot in { form.Stroke, form.Road } do
						placed[spot] = nil
					end
					form = nil
					env.EndUltimate()
				end
				return
			end
			if now >= form.LookAt then
				form.LookAt = now + REAIM[skill.Aim]
				form.Wanted = look(Form.BREATH_REACH + Form.MOUTH_AHEAD, 8) or look(400, 8) or form.Wanted
			end
			form.Way = turned(form.Way, form.Wanted, math.rad(TURN_FEET) * DT)
			local reach = Form.BREATH_REACH + Form.MOUTH_AHEAD
			local isNear = env.Count(0, 0, reach) > 0
			-- Up to the crowd breathing at a walk; at a run when nobody is in reach, and then the breath has to be drawn again.
			local isClose = env.Count(0, 0, 12) > 0
			local studs = if not isNear then Form.RUN * DT elseif isClose then 0 else Form.WALK * DT
			shift(math.cos(form.Way) * studs, math.sin(form.Way) * studs)
			form.Walked += studs
			if form.Walked >= Form.STEP_STUDS then
				form.Walked = 0
				blow(NAME, touching(0, 0, Form.STEP_REACH), ability.Damage * Form.STEP_SHARE, now)
			end
			if not isNear then
				form.BreathAt = now + Form.DRAW
				return
			end
			if now < form.BreathAt then return end
			form.BreathAt += Breath.TICK
			breathe(
				NAME,
				now,
				form.Way,
				Form.MOUTH_AHEAD,
				Form.BREATH_REACH,
				Form.BREATH_WIDTH,
				ability.Damage * Form.BREATH_SHARE,
				Form.BREATH_FLOOR
			)
		end

		local kit = {}

		function kit.Step(now)
			if className == "Slime" then
				stepSlime(now)
				stepBall(now)
				stepPad(now)
			else
				stepForm(now)
				stepBreath(now)
				stepTornado(now)
				stepFires(now)
			end
		end

		-- The ultimate, once it is charged: true when it was worth casting.
		function kit.Ultimate(now)
			local ability = abilities[3]
			if className == "Slime" then
				if env.Count(0, 0, 40) < LEAST * 2 then return false end
				local landsAt = now + Giant.FALL_SECONDS
				local endsAt = landsAt + ability.Duration
				slime =
					{ LandsAt = landsAt, EndsAt = endsAt, Reach = ability.Radius, Swallowed = 0, NextLook = landsAt }
				slime.Belly, slime.Held, slime.Bumped, slime.Bumps = {}, {}, {}, {}
				env.Empower(endsAt + Giant.SWELL_SECONDS, 1, ability.EmpoweredCooldown)
				return true
			end
			if env.Count(0, 0, 80) < LEAST * 2 then return false end
			local way = look(80, ability.Radius)
			if not way then return false end
			form = { At = now, Way = way, Wanted = way, LookAt = now, Struck = {}, Blown = {}, Burnt = {}, Walked = 0 }
			return true
		end

		function kit.Kill(body, _now)
			local state = alight[body]
			if not state then return end
			alight[body] = nil
			dead[#dead + 1] = { X = body.x, Z = body.z, PerSecond = state.PerSecond }
		end

		-- What of a blow gets through.
		function kit.Blow(landed, now)
			if now < shieldUntil or (slime and not slime.Littles) or (form and not form.LandedAt) then return 0 end
			return if form then landed * abilities[3].BlowsTaken else landed
		end

		function kit.IsArmed()
			return form == nil
		end

		return kit
	end

	return Kits
end
