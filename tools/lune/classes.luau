-- A class for the balance tools (Balance.md section 15): its two abilities, its ultimate and its passive played in a
-- wave beside the gun (crowd.luau's fight calls its hooks, as it calls a worn set's), so classes are compared by what
-- they carry a run to: a wave's seconds, the health its blows take, the downs, the Gold the abilities cost.
-- Each kind is dealt on its server module's numbers (the Cores' constants, the abilities' data at the level asked),
-- simplified where the crowd model has no room for the real thing:
--   * the player stands at the origin and never moves: a Bull Rush charges down the crowd's lane and its heap is dumped
--     where it ends, but its charger is back at the origin for the next step;
--   * a body lured (a Decoy, a statue it is nearer than to the player) walks to it in a straight line and stops in
--     reach; a statue takes STATUE_BITERS at once and the rest go on to the player;
--   * an aim is the smart aim's: the body within reach whose area takes the most bodies, the nearer on a tie;
--   * a heal is the player's own (solo): Potion Toss heals the Witch only when she is under HEAL_UNDER, Midnight Ride's
--     sparks heal teammates only, so solo they do nothing.
-- How a player plays one (SKILLS): every ability once it has been ready for the skill's reaction, paid for and worth it
-- (its least bodies), aimed as the skill aims (a pro at the spot that takes the most, a normal player at the nearest
-- body, a noob at any body in reach, each a little off), the ultimate once it has been charged for the skill's wait,
-- with a crowd near. What the server aims by itself (a Grasp's hunt, the swoops, the guards, the beam) is the same
-- for every skill. Gold is spent as it comes unless GOLD=free.
--   local Classes = require("./classes")(H);  Classes.New("Gargoyle", level, "normal")
local process = require("@lune/process")

local DT = 0.05
-- CharacterService's Tune: health back a second once nothing has hit for REGEN_DELAY. Keep them in step.
local REGEN_PER_SECOND = 5
local REGEN_DELAY = 4
-- AbilityService's COOLDOWN_TOLERANCE: the server's cooldown is this share of the data's.
local TOLERANCE = 0.9
-- How many bodies bite one statue at once (its 4 x 4 plinth's ring, bodies 2.6 apart).
local STATUE_BITERS = 8
-- crowd.luau's SPACING: how close a body queues behind another.
local SPACING = 2.6
-- The least bodies a cast is worth.
local LEAST = 3
-- The Witch throws her potion at herself under this share of her health.
local HEAL_UNDER = 0.6
local IS_FREE = process.env.GOLD == "free"
-- Awakening's own drop when no statue stands (its kind's DROP), and how far a Doomsday guard hunts (its kind's HUNT).
local AWAKE_DROP = 0.35
local GUARD_HUNT = 60
-- The players: seconds from an ability ready to its cast, from the ultimate charged to its cast; where they aim
-- ("best": the spot taking the most; "nearest": the nearest body; "any": any body in reach), and how many studs off.
local SKILLS = {
	pro = { React = 0, UltWait = 0, Aim = "best", Off = 0 },
	normal = { React = 0.6, UltWait = 2, Aim = "nearest", Off = 2 },
	noob = { React = 2.5, UltWait = 6, Aim = "any", Off = 4 },
}
-- The smart aim (AreaAimCore) moves a splash's shot to the best body this near the crosshair.
local ASSIST_REACH = 10

return function(H)
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local AbilitiesCore = H.require("ReplicatedStorage/GlobalShared/Core/AbilitiesCore")
	local GargoyleCore = H.require("ReplicatedStorage/GlobalShared/Core/GargoyleCore")
	local LichCore = H.require("ReplicatedStorage/GlobalShared/Core/LichCore")
	local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
	local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
	local healthUpgrades = H.require("ReplicatedStorage/Shared/Utils/healthUpgrades")

	local WardTune = GargoyleCore.Ward
	local Heart = GargoyleCore.Heart
	local ShatterTune = GargoyleCore.Shatter
	local AwakeTune = GargoyleCore.Awake
	local BEATS = GargoyleCore.BEATS
	local Doom = LichCore.Doom
	local Lance = LichCore.Lance
	local Grasp = LichCore.Grasp
	local Day = LichCore.Doomsday
	local BLOWS = LichCore.BLOWS

	local function classByName(name)
		for _, class in DataCore.Classes.All do
			if class.Name == name then return class end
		end
		error(`no class {name}`)
	end

	local Classes = {}

	function Classes.New(className: string?, level: number?, skillName: string?)
		level = level or 1
		local skill = assert(SKILLS[skillName or "pro"], `no skill {skillName}`)
		local class = if className then classByName(className) else nil
		local abilities = {}
		if class then
			abilities[1] = AbilitiesCore.AtLevel(class.Abilities[1], level)
			abilities[2] = AbilitiesCore.AtLevel(class.Abilities[2], level)
			abilities[3] = AbilitiesCore.AtLevel(class.Ultimate, level)
		end
		local self = {
			Name = if className then `{className} {level} ({skillName or "pro"})` else "none",
			MaxHealth = healthUpgrades.BASE,
			Gold = 0, -- what the wave may spend (run.luau sets it and reads it back)
			Round = 1,
			DamageBonus = 0, -- the cards' Damage, every blow's
			Hurt = 0,
			Healed = 0,
			Regen = 0,
			Downs = 0,
			Dealt = {}, -- by ability name
			Casts = {},
			Spent = 0,
		}
		-- Paid casts a slot this run (the price climbs).
		local paid = { 0, 0 }
		-- The ultimate's meter survives waves.
		local charge = 0

		-- What carries from one wave to the next (run.luau plays each wave's seeds from the same start).
		self.Statues = {}

		local function copyStatues(list)
			local out = {}
			for index, statue in list do
				local copy = table.clone(statue)
				copy.Biters = {}
				out[index] = copy
			end
			return out
		end

		function self.Save()
			return { paid[1], paid[2], charge, copyStatues(self.Statues) }
		end

		function self.Restore(saved)
			paid[1], paid[2], charge = saved[1], saved[2], saved[3]
			self.Statues = copyStatues(saved[4])
		end

		function self.Begin(ctx)
			local crowd, gun = ctx.Crowd, ctx.Gun
			local baseShot = gun.Damage
			local _, damageScale = RoundCore.GetScales(self.Round)
			local health, lastHurtAt, lastNow = self.MaxHealth, -math.huge, 0
			local maxHealth = self.MaxHealth
			local readyAt = { 0, 0 }
			local castAt = { -math.huge, -math.huge }
			local readySince = {}
			local chargedAt = nil
			local ultOut = false
			-- Frenzy / Midnight Ride / Doomsday / Awakening: what the ultimate empowers until `empowerUntil`.
			local empowerUntil, empowerSlot, empowerCooldown = -math.huge, 0, 0
			local giantUntil, guardUntil = -math.huge, -math.huge
			local events = {}
			-- The statues stand from wave to wave: { X, Z, Hp, Max, Biters, Awake, NextSwoop, PosX, PosZ, Target }.
			local statues = self.Statues
			for _, statue in statues do
				statue.Biters, statue.Awake, statue.Target = {}, false, nil
				if statue.Falling then
					statue.Hp, statue.Falling = statue.Max, false
				end
			end
			local doll = nil -- { X, Z, Blows, Until, HurtAt, LandAt }
			local cauldron = nil
			local piles = {} -- { X, Z, Spikes, Until }
			local marked = nil
			local nextMarkAt = 0
			local guards = {}
			local ray = nil
			local orbital = nil

			local function later(at, fn)
				events[#events + 1] = { At = at, Fn = fn }
			end

			local function multiplier(now)
				return 1 + self.DamageBonus + (if now < giantUntil then abilities[3].BonusDamage else 0)
			end

			local function deal(name, damage, now)
				local m = multiplier(now)
				for body, taken in damage do
					damage[body] = taken * m
					self.Dealt[name] = (self.Dealt[name] or 0) + math.min(taken * m * (body.takenScale or 1), body.hp)
				end
				ctx.Land(damage)
			end

			-- The bodies within `radius` of (x, z); with `pad`, measured to their near side plus it.
			local function bodiesNear(x, z, radius, pad)
				local out = {}
				for _, body in crowd do
					local far = radius + (if pad then pad + body.aim.z else 0)
					local dx, dz = body.x - x, body.z - z
					if dx * dx + dz * dz <= far * far then out[#out + 1] = body end
				end
				return out
			end

			-- A blow of `figure` on every body bodiesNear finds, as a damage map.
			local function around(x, z, radius, figure, pad)
				local damage = {}
				for _, body in bodiesNear(x, z, radius, pad) do
					damage[body] = figure
				end
				return damage
			end

			-- A shove of a fixed `n` studs (ShoveOff's distance function).
			local function studs(n)
				return function()
					return n
				end
			end

			local function count(x, z, radius)
				local n = 0
				for _, body in crowd do
					local dx, dz = body.x - x, body.z - z
					if dx * dx + dz * dz <= radius * radius then
						n += 1
					end
				end
				return n
			end

			-- The smart aim: the body within `range` of (fromX, fromZ) whose `radius` takes the most, the nearer on a tie;
			-- `skip(x, z)` leaves a spot out.
			local function bestSpot(fromX, fromZ, range, radius, skip)
				local bestX, bestZ, best, bestDistance = nil, nil, 0, math.huge
				for _, body in crowd do
					local dx, dz = body.x - fromX, body.z - fromZ
					local distanceSq = dx * dx + dz * dz
					if distanceSq > range * range then continue end
					if skip and skip(body.x, body.z) then continue end
					local n = count(body.x, body.z, radius)
					if n > best or (n == best and distanceSq < bestDistance) then
						bestX, bestZ, best, bestDistance = body.x, body.z, n, distanceSq
					end
				end
				return bestX, bestZ, best
			end

			-- The `most` of `list` nearest (x, z) (sorts `list`).
			local function nearestOf(x, z, list, most)
				table.sort(list, function(a, b)
					return (a.x - x) ^ 2 + (a.z - z) ^ 2 < (b.x - x) ^ 2 + (b.z - z) ^ 2
				end)
				local out = {}
				for index = 1, math.min(most, #list) do
					out[index] = list[index]
				end
				return out
			end

			local function heal(amount)
				local back = math.max(math.min(amount, maxHealth - health), 0)
				health += back
				self.Healed += back
			end

			-- Whether the ultimate makes slot `slot` free and quick now (empowerSlot 0: both slots).
			local function isEmpowered(slot, now)
				return now < empowerUntil and (empowerSlot == 0 or empowerSlot == slot)
			end

			-- Whether slot `slot` is ready and paid for, and the player has reacted to it (before looking for a target).
			local function canCast(slot, now)
				local empowered = isEmpowered(slot, now)
				local ready = if empowered
					then math.min(readyAt[slot], castAt[slot] + empowerCooldown * TOLERANCE)
					else readyAt[slot]
				if now < ready then return false end
				if not (empowered or IS_FREE or self.Gold >= AbilitiesCore.CastCost(abilities[slot], paid[slot])) then
					return false
				end
				readySince[slot] = readySince[slot] or now
				return now - readySince[slot] >= skill.React
			end

			-- Casts slot `slot` (canCast said it can): its price, its cooldown. Always true, to be read in a condition.
			local function pay(slot, now)
				local ability = abilities[slot]
				if not isEmpowered(slot, now) then
					if not IS_FREE then
						local price = AbilitiesCore.CastCost(ability, paid[slot])
						self.Gold -= price
						self.Spent += price
					end
					paid[slot] += 1
				end
				readySince[slot] = nil
				readyAt[slot] = now + ability.Cooldown * TOLERANCE
				castAt[slot] = now
				self.Casts[ability.Name] = (self.Casts[ability.Name] or 0) + 1
				return true
			end

			local function centroid(radius)
				local sx, sz, n = 0, 0, 0
				for _, body in crowd do
					if body.x * body.x + body.z * body.z <= radius * radius then
						sx += body.x
						sz += body.z
						n += 1
					end
				end
				if n == 0 then return 0, -1, 0 end
				local length = math.sqrt(sx * sx + sz * sz)
				if length < 1e-3 then return 0, -1, n end
				return sx / length, sz / length, n
			end

			-- The same picks for every seed of a wave: a stream of its own.
			local seedState = 12345
			local function random()
				seedState = (seedState * 1103515245 + 12345) % 2147483648
				return seedState / 2147483648
			end

			-- The body the skill aims at within `range` of (fromX, fromZ), or nil.
			local function pickBody(fromX, fromZ, range, skip)
				local nearest, best, any = nil, math.huge, {}
				for _, body in crowd do
					local dx, dz = body.x - fromX, body.z - fromZ
					local distanceSq = dx * dx + dz * dz
					if distanceSq > range * range then continue end
					if skip and skip(body.x, body.z) then continue end
					any[#any + 1] = body
					if distanceSq < best then
						nearest, best = body, distanceSq
					end
				end
				if #any == 0 then return nil end
				if skill.Aim == "nearest" then return nearest end
				return any[math.floor(random() * #any) + 1]
			end

			-- Where the player aims an area at (a spot, how many its `radius` takes); `assist` for a splash the smart aim moves.
			local function aimSpot(range, radius, skip, assist)
				if skill.Aim == "best" then return bestSpot(0, 0, range, radius, skip) end
				local body = pickBody(0, 0, range, skip)
				if not body then return nil, nil, 0 end
				local angle = random() * 2 * math.pi
				local x, z = body.x + math.cos(angle) * skill.Off, body.z + math.sin(angle) * skill.Off
				if assist then
					local ax, az = bestSpot(x, z, ASSIST_REACH, radius, skip)
					if ax then
						x, z = ax, az
					end
				end
				return x, z, count(x, z, radius)
			end

			-- The way the player aims a line or a cone (a unit x, z), and how many bodies are within `radius`.
			local function aimWay(radius)
				if skill.Aim == "best" then return centroid(radius) end
				local _, _, n = centroid(radius)
				local body = pickBody(0, 0, radius)
				if not body then return 0, -1, n end
				local angle = math.atan2(body.z, body.x) + (random() - 0.5) * math.rad(skill.Off * 5)
				return math.cos(angle), math.sin(angle), n
			end

			------------------------------------------------------------------ Human
			local function stepHuman(now)
				-- Decoy: thrown at the crowd's best spot within its range, pulling every body within its Radius.
				local decoy = abilities[1]
				if not doll and canCast(1, now) then
					local x, z, n = aimSpot(decoy.Range, decoy.Radius)
					if x and n >= LEAST * 2 and pay(1, now) then
						doll = { X = x, Z = z, Blows = decoy.Blows, LandAt = now + decoy.FlightSeconds, HurtAt = 0 }
						doll.Until = doll.LandAt + decoy.Duration
					end
				end
				if doll and now >= doll.LandAt then
					for _, body in crowd do
						if body.data.IsBoss then continue end
						local dx, dz = body.x - doll.X, body.z - doll.Z
						if dx * dx + dz * dz <= decoy.Radius * decoy.Radius then body.lure = doll end
					end
					if now >= doll.Until or doll.Blows <= 0 then
						for _, body in crowd do
							if body.lure == doll then body.lure = nil end
						end
						deal("Decoy", around(doll.X, doll.Z, decoy.BlastRadius, decoy.Damage), now)
						doll = nil
					end
				end

				-- Foam Cannon: the cone down the crowd's way holds and makes Brittle every body in it.
				local foam = abilities[2]
				if canCast(2, now) then
					local ux, uz = aimWay(foam.Range)
					local half = math.rad(foam.AngleDeg / 2)
					local caught = {}
					for _, body in crowd do
						if body.data.IsBoss then continue end
						local distance = math.sqrt(body.x * body.x + body.z * body.z)
						if distance > foam.Range then continue end
						local cos = (body.x * ux + body.z * uz) / math.max(distance, 1e-3)
						if distance <= 5 or cos >= math.cos(half) then caught[#caught + 1] = body end
					end
					if #caught >= LEAST + 1 and pay(2, now) then
						for _, body in caught do
							if (body.foamUntil or 0) <= now then body.brittle = foam.DamageTaken end
							body.foamUntil = now + foam.Duration
						end
					end
				end
			end

			local function stepOrbital(now)
				local orb = abilities[3]
				if not orbital then return end
				if now < orbital.LandAt then return end
				local radius = if not orbital.Landed then orb.Radius * 1.5 else orb.Radius
				orbital.Landed = true
				if now >= orbital.NextLook then
					orbital.NextLook = now + 0.25
					local x, z, n = bestSpot(0, 0, orb.Range, orb.Radius)
					if x and n > orbital.Count * 1.3 then
						orbital.TX, orbital.TZ, orbital.Count = x, z, n
					elseif orbital.TX then
						orbital.Count = count(orbital.TX, orbital.TZ, orb.Radius)
					end
				end
				if orbital.TX then
					local dx, dz = orbital.TX - orbital.X, orbital.TZ - orbital.Z
					local distance = math.sqrt(dx * dx + dz * dz)
					local move = math.min(orb.Speed * DT, distance)
					if distance > 1e-3 then
						orbital.X += dx / distance * move
						orbital.Z += dz / distance * move
					end
				end
				if now >= orbital.NextTick then
					orbital.NextTick = now + orb.TickSeconds
					local damage = {}
					for _, body in bodiesNear(orbital.X, orbital.Z, radius) do
						if not body.data.IsBoss then damage[body] = body.max * 4 end
					end
					if next(damage) then deal("Orbital Cannon", damage, now) end
				end
				if now >= orbital.EndAt then
					orbital = nil
					ultOut = false
				end
			end

			------------------------------------------------------------------ Witch
			local function throwPotion(now, skipX, skipZ)
				local potion = abilities[1]
				if health < self.MaxHealth * HEAL_UNDER and not skipX then
					later(now + 0.4, function(at)
						heal(potion.Heal)
						local damage = around(0, 0, potion.BlastRadius, potion.Damage)
						if next(damage) then
							deal("Potion Toss", damage, at)
							ctx.ShoveOff(damage, 0, 0, studs(4))
						end
					end)
					return 0, 0
				end
				local x, z = aimSpot(potion.Range, potion.BlastRadius, function(bx, bz)
					return skipX ~= nil and (bx - skipX) ^ 2 + (bz - skipZ) ^ 2 < potion.BlastRadius ^ 2
				end, true)
				if not x then return nil end
				local distance = math.sqrt(x * x + z * z)
				later(now + math.clamp(0.4 + distance / 110, 0.4, 0.85), function(at)
					local damage = around(x, z, potion.BlastRadius, potion.Damage)
					if next(damage) then
						deal("Potion Toss", damage, at)
						ctx.ShoveOff(damage, x, z, studs(4))
					end
				end)
				return x, z
			end

			local function stepWitch(now)
				local potion = abilities[1]
				if canCast(1, now) then
					local isHurt = health < self.MaxHealth * HEAL_UNDER
					local _, _, n = bestSpot(0, 0, potion.Range, potion.BlastRadius)
					if (isHurt or n >= LEAST) and pay(1, now) then
						local x, z = throwPotion(now)
						if now < empowerUntil and x then
							later(now + 0.12, function(at)
								throwPotion(at, x, z)
							end)
						end
					end
				end

				-- The Cauldron: dropped between the Witch and the crowd, her inside its ring.
				local pot = abilities[2]
				if canCast(2, now) then
					local ux, uz, n = aimWay(pot.Radius * 2)
					if n >= LEAST and pay(2, now) then
						local x, z = ux * pot.Radius * 0.55, uz * pot.Radius * 0.55
						local landAt = now + 0.55
						cauldron = { X = x, Z = z, LandAt = landAt, EndAt = landAt + pot.Duration, NextHeal = landAt }
						cauldron.NextBoil = landAt + 1
						later(landAt, function(at)
							local damage = around(x, z, pot.BlastRadius, pot.Damage * 1.5)
							if next(damage) then
								deal("Cauldron", damage, at)
								ctx.ShoveOff(damage, x, z, function(distance)
									return math.max(pot.BlastRadius + 9 - distance, 0)
								end)
							end
						end)
					end
				end
				if cauldron and now >= cauldron.LandAt then
					local c = cauldron
					if now >= c.EndAt then
						cauldron = nil
					else
						if now >= c.NextHeal then
							c.NextHeal += 0.5
							if c.X * c.X + c.Z * c.Z <= pot.Radius * pot.Radius then heal(pot.Heal * 0.5) end
						end
						if now >= c.NextBoil then
							c.NextBoil += 1
							local damage = around(c.X, c.Z, pot.Radius, pot.Damage)
							if next(damage) then
								deal("Cauldron", damage, now)
								ctx.ShoveOff(damage, c.X, c.Z, function(distance)
									return math.max(pot.Radius + 4 - distance, 4)
								end)
							end
						end
					end
				end
			end

			------------------------------------------------------------------ Minotaur
			local function size(now)
				return if now < giantUntil then abilities[3].Size else 1
			end

			local function stepMinotaur(now)
				-- Bull Rush: down the crowd's lane, catching bodies in its width, dumped where it ends.
				local rush = abilities[1]
				if canCast(1, now) then
					local ux, uz = aimWay(rush.Speed * rush.Duration)
					local s = size(now)
					local half = rush.Radius * s
					local length = rush.Speed * rush.Duration
					local lane = {}
					for _, body in crowd do
						if body.data.IsBoss then continue end
						local along = body.x * ux + body.z * uz
						local across = math.abs(body.x * uz - body.z * ux)
						if along >= -0.5 and along <= length + 5 * s and across <= half + body.aim.z then
							lane[#lane + 1] = { Body = body, Along = along }
						end
					end
					if #lane >= LEAST and pay(1, now) then
						table.sort(lane, function(a, b)
							return a.Along < b.Along
						end)
						-- It is dumped where the lane's last body is caught (a press past the heap), or at its end.
						local heap = {}
						local caught = 0
						local stopAlong = 0
						for _, entry in lane do
							if caught >= 36 then break end
							caught += 1
							heap[#heap + 1] = entry.Body
							stopAlong = entry.Along
						end
						stopAlong = math.min(stopAlong + 3, length)
						local x, z = ux * stopAlong, uz * stopAlong
						local dumpAt = now + stopAlong / rush.Speed + 0.3
						-- Carried (held, hitting nothing) until the dump.
						local carried = { X = x, Z = z, Held = dumpAt }
						local caughtDamage = {}
						for _, body in heap do
							caughtDamage[body] = rush.Damage * 0.2
							body.lure = carried
						end
						deal("Bull Rush", caughtDamage, now)
						later(dumpAt, function(at)
							local scale = 1 + 1.5 * math.min(caught, 20) / 20
							local clump = 1.3 * math.sqrt(math.max(caught, 1)) + 1 + 3
							for _, body in heap do
								if body.hp > 0 then
									-- Spread over the dump's 2 x 2 studs, the same for every seed.
									body.x, body.z = x + (body.aim.z * 3) % 2 - 1, z + (body.max % 2) - 1
									body.lure = nil
								end
							end
							local damage = around(x, z, clump, rush.Damage * scale, 0)
							local roar = {}
							for _, body in bodiesNear(x, z, 11 * s + 1, 0) do
								if not damage[body] then roar[body] = rush.Damage * 0.5 end
							end
							deal("Bull Rush", damage, at)
							deal("Bull Rush", roar, at)
							ctx.ShoveOff(damage, x, z, studs(6))
							ctx.ShoveOff(roar, x, z, studs(5))
						end)
					end
				end

				-- Ghost Axe: a rectangle down the crowd's way, landing full grown.
				local axe = abilities[2]
				if canCast(2, now) then
					local s = size(now)
					local ux, uz = aimWay(axe.Range * s + 6)
					local from, length, half = 2.5 * s, axe.Range * s, axe.Radius * s
					local function inside(body)
						local along = body.x * ux + body.z * uz - from
						local across = math.abs(body.x * uz - body.z * ux)
						local pad = 1.5 + body.aim.z
						return along >= -pad and along <= length + pad and across <= half + pad
					end
					local n = 0
					for _, body in crowd do
						if inside(body) then
							n += 1
						end
					end
					if n >= LEAST + 1 and pay(2, now) then
						later(now + axe.Duration / s + 0.24 + 0.26, function(at)
							local damage = {}
							for _, body in crowd do
								if inside(body) then damage[body] = axe.Damage end
							end
							deal("Ghost Axe", damage, at)
						end)
					end
				end
			end

			------------------------------------------------------------------ Gargoyle
			local function dropStatue(now, x, z, drop)
				local ward = abilities[1]
				if #statues >= GargoyleCore.LIMIT then
					local oldest = table.remove(statues, 1)
					oldest.Hp, oldest.Falling, oldest.Awake = 0, false, false
				end
				local statue = { X = x, Z = z, Hp = 0, Max = ward.Health * damageScale, Biters = {}, Falling = true }
				statues[#statues + 1] = statue
				later(now + drop, function(at)
					local damage = around(x, z, ward.BlastRadius + GargoyleCore.HALF, ward.Damage)
					if next(damage) then
						deal("Stone Ward", damage, at)
						ctx.ShoveOff(damage, x, z, function(distance)
							return math.max(ward.BlastRadius + GargoyleCore.HALF + WardTune.SHOVE_PAST - distance, 3)
						end)
					end
					if statue.Falling then statue.Hp = statue.Max end
					statue.Falling = false
				end)
			end

			local function stepGargoyle(now)
				local ward = abilities[1]
				local isEmpowered = now < empowerUntil
				for index = #statues, 1, -1 do
					local statue = statues[index]
					if not statue.Falling and statue.Hp <= 0 then table.remove(statues, index) end
				end
				-- Stone Ward: on the crowd's best spot, away from the statues standing (5 studs: a wall, not a pile).
				local weakest = nil
				for _, statue in statues do
					if statue.Hp > 0 and (not weakest or statue.Hp < weakest.Hp) then weakest = statue end
				end
				local wants = #statues < GargoyleCore.LIMIT
					or (weakest ~= nil and weakest.Hp < weakest.Max * 0.5 and not isEmpowered)
				if wants and canCast(1, now) then
					local x, z, n = aimSpot(ward.Range, ward.BlastRadius + GargoyleCore.HALF, function(bx, bz)
						if bx * bx + bz * bz < 8 * 8 then return true end
						for _, statue in statues do
							if (statue.X - bx) ^ 2 + (statue.Z - bz) ^ 2 < 5 * 5 then return true end
						end
						return false
					end)
					if x and n >= LEAST and pay(1, now) then
						dropStatue(now, x, z, if isEmpowered then ward.EmpoweredDrop else ward.FlightSeconds)
					end
				end

				-- Statues: the bodies nearer to one than to the player go to bite it.
				for _, statue in statues do
					if statue.Hp <= 0 or statue.Awake then continue end
					for index = #statue.Biters, 1, -1 do
						if statue.Biters[index].hp <= 0 then table.remove(statue.Biters, index) end
					end
					for _, body in crowd do
						if #statue.Biters >= STATUE_BITERS then break end
						if body.lure or body.data.IsBoss then continue end
						local dx, dz = body.x - statue.X, body.z - statue.Z
						if dx * dx + dz * dz < body.x * body.x + body.z * body.z then
							body.lure = statue
							statue.Biters[#statue.Biters + 1] = body
						end
					end
				end

				local shatter = abilities[2]
				if canCast(2, now) then
					local volleys = {}
					local targets = 0
					for _, statue in statues do
						if statue.Hp <= 0 or statue.Awake then continue end
						local near = bodiesNear(statue.X, statue.Z, shatter.Range)
						local picked = nearestOf(statue.X, statue.Z, near, shatter.Shards)
						volleys[#volleys + 1] = picked
						targets += #picked
					end
					if #volleys == 0 then
						volleys[1] = nearestOf(0, 0, bodiesNear(0, 0, shatter.Range), ShatterTune.SELF_SHARDS)
						targets = #volleys[1]
					end
					if targets >= LEAST and pay(2, now) then
						later(now + ShatterTune.FIRE + ShatterTune.FLIGHT, function(at)
							local damage = {}
							for _, volley in volleys do
								for _, body in volley do
									damage[body] = (damage[body] or 0) + shatter.Damage
								end
							end
							deal("Shatter", damage, at)
						end)
					end
				end

				-- Awakening's swoops.
				local wake = abilities[3]
				for _, statue in statues do
					if not statue.Awake or now < statue.NextSwoop then continue end
					if now >= statue.AwakeUntil then
						statue.Awake = false
						statue.Target = nil
						continue
					end
					local x, z, n = bestSpot(statue.X, statue.Z, wake.Range, wake.Radius, function(bx, bz)
						for _, other in statues do
							if other ~= statue and other.Target then
								if
									(other.Target[1] - bx) ^ 2 + (other.Target[2] - bz) ^ 2
									< (wake.Radius * AwakeTune.APART) ^ 2
								then
									return true
								end
							end
						end
						return false
					end)
					if not x or n == 0 then
						statue.NextSwoop = now + AwakeTune.IDLE
						continue
					end
					statue.Target = { x, z }
					local distance = math.sqrt((x - statue.PosX) ^ 2 + (z - statue.PosZ) ^ 2)
					local fly = if distance > AwakeTune.SWOOP_REACH
						then math.max((distance - AwakeTune.SWOOP_LEAD) / AwakeTune.FLY_SPEED, 0.35)
						else 0
					local start = now + fly
					statue.PosX, statue.PosZ = x, z
					statue.NextSwoop = start + BEATS.SwoopChain
					later(start + BEATS.SwoopImpact, function(at)
						local damage = around(x, z, wake.Radius, wake.Damage)
						if next(damage) then
							deal("Awakening", damage, at)
							ctx.ShoveOff(damage, x, z, function(d)
								return math.max(wake.Radius + AwakeTune.SHOVE - d, AwakeTune.SHOVE)
							end)
						end
					end)
				end
				if ultOut then
					local anyAwake = false
					for _, statue in statues do
						if statue.Awake then anyAwake = true end
					end
					if not anyAwake and now >= empowerUntil then ultOut = false end
				end
			end

			-- A bite on statue `statue` by `body`: its health, the Stone Heart's chip and slow.
			local function bite(statue, body, now)
				local attack = body.data.Attacks[1]
				statue.Hp -= body.data.BaseDamage * damageScale * attack.DamageScale
				deal("Stone Heart", { [body] = Heart.DAMAGE }, now)
				if body.hp > 0 then
					body.slowUntil, body.slowShare = now + Heart.SLOW_SECONDS, Heart.SLOW
				end
			end

			------------------------------------------------------------------ Lich
			local function addPiles(x, z, n, spikes, seconds, now)
				for index = 1, n do
					piles[#piles + 1] = {
						X = x + (index - 1) * Doom.PILE_APART,
						Z = z,
						Spikes = spikes,
						Until = now + seconds,
					}
				end
			end

			local function castLance(now)
				local lance = abilities[1]
				local spikes = {}
				for index = #piles, 1, -1 do
					local pile = piles[index]
					if pile.Until <= now or pile.Spikes <= 0 then
						table.remove(piles, index)
						continue
					end
				end
				table.sort(piles, function(a, b)
					return a.X * a.X + a.Z * a.Z < b.X * b.X + b.Z * b.Z
				end)
				for _, pile in piles do
					if #spikes >= Lance.MOST then break end
					if pile.X * pile.X + pile.Z * pile.Z > lance.Radius * lance.Radius then continue end
					while pile.Spikes > 0 and #spikes < Lance.MOST do
						pile.Spikes -= 1
						spikes[#spikes + 1] = { pile.X, pile.Z }
					end
				end
				while #spikes < Lance.LEAST do
					spikes[#spikes + 1] = { 0, 0 }
				end
				local predicted = {}
				for index, spike in spikes do
					local target, best = nil, math.huge
					local doomed = nil
					for _, body in crowd do
						if body.x * body.x + body.z * body.z > lance.Range * lance.Range then continue end
						local left = body.hp - (predicted[body] or 0)
						if left <= 0 then continue end
						if body == marked or (body.curseUntil or 0) > now then doomed = doomed or body end
						local distanceSq = (body.x - spike[1]) ^ 2 + (body.z - spike[2]) ^ 2
						if distanceSq < best then
							target, best = body, distanceSq
						end
					end
					target = doomed or target
					if not target then break end
					predicted[target] = (predicted[target] or 0) + lance.Damage
					local distance = math.sqrt(best)
					local landAt = now
						+ Lance.RISE
						+ (index - 1) * Lance.STAGGER
						+ math.clamp((distance + Lance.CLIMB) / Lance.SPEED, Lance.FLIGHT_LEAST, Lance.FLIGHT_MOST)
					later(landAt, function(at)
						local hit = target
						if hit.hp <= 0 then
							hit = nil
							local x, z = target.x, target.z
							local reach = Lance.RETARGET + 4
							for _, body in crowd do
								if (body.x - x) ^ 2 + (body.z - z) ^ 2 <= reach * reach then
									hit = body
									break
								end
							end
						end
						if hit then deal("Corpse Lance", { [hit] = lance.Damage }, at) end
					end)
				end
			end

			local function stepLich(now)
				-- Doom: the toughest body within its reach is cursed.
				if now >= nextMarkAt then
					nextMarkAt = now + Doom.EVERY
					if
						marked
						and (marked.hp <= 0 or marked.x * marked.x + marked.z * marked.z > (Doom.REACH * Doom.KEEP) ^ 2)
					then
						marked = nil
					end
					for _, body in crowd do
						if body.x * body.x + body.z * body.z > Doom.REACH * Doom.REACH then continue end
						if not marked or body.max > marked.max * Doom.STEAL then marked = body end
					end
				end

				-- Corpse Lance: free and quick through Doomsday, so cast then at a body or more.
				local lance = abilities[1]
				if canCast(1, now) then
					local least = if isEmpowered(1, now) then 1 else LEAST
					if count(0, 0, lance.Range) >= least and pay(1, now) then castLance(now) end
				end

				local grasp = abilities[2]
				if canCast(2, now) then
					local x, z, n = bestSpot(0, 0, grasp.Range, grasp.Radius)
					if x and n >= LEAST and pay(2, now) then
						local handSize = grasp.Radius / Grasp.HAND_RADIUS
						local distance = math.sqrt(x * x + z * z)
						local ux, uz = x / math.max(distance, 1e-3), z / math.max(distance, 1e-3)
						local reach = Grasp.PALM_AHEAD * handSize + grasp.Speed * 0.6 * (0.6 + 0.4 * 1.25 / 2)
						local travel = math.abs(distance - Grasp.FROM * handSize - reach)
						local landAt = now + Grasp.BURST + travel / (grasp.Speed * 0.85) + Grasp.FALL
						local holeFrom = Grasp.FROM * handSize
						local holeTo = holeFrom + travel
						later(landAt, function(at)
							-- The forearm's plough along the hole's way, then the palm.
							local plough = {}
							local reachPlough = Grasp.PLOUGH_REACH * handSize
							for _, body in crowd do
								local along = body.x * ux + body.z * uz
								local across = math.abs(body.x * uz - body.z * ux)
								if along >= holeFrom and along <= holeTo and across <= reachPlough + body.aim.z then
									plough[body] = grasp.Damage * Grasp.PLOUGH
								end
							end
							if next(plough) then deal("Grave Grasp", plough, at) end
							local palm = around(x, z, grasp.Radius, grasp.Damage, Grasp.GRACE)
							for body in palm do
								body.graspedAt = at
							end
							deal("Grave Grasp", palm, at)
							local laid = 0
							for body in palm do
								if body.hp <= 0 and body ~= marked and laid < Grasp.PILES_MOST then
									laid += 1
									addPiles(body.x, body.z, 1, Lance.PILE_SPIKES, Grasp.PILE_SECONDS, at)
								end
							end
							ctx.ShoveOff(palm, x, z, studs(3))
						end)
					end
				end

				-- Doomsday's guards and ray.
				for _, guard in guards do
					if now >= guardUntil and not guard.Dead then
						guard.Dead = true
						later(now + 313 / 60, function(at)
							addPiles(guard.X, guard.Z, 1, Lance.GUARD_PILE_SPIKES, 16, at)
						end)
					end
					if guard.Dead or now < guard.FreeAt then continue end
					local x, z, n = bestSpot(0, 0, GUARD_HUNT, 8, function(bx, bz)
						for _, other in guards do
							if other ~= guard and other.TX and (other.TX - bx) ^ 2 + (other.TZ - bz) ^ 2 < 12 ^ 2 then
								return true
							end
						end
						return false
					end)
					if not x or n == 0 then
						guard.FreeAt = now + 0.2
						continue
					end
					guard.TX, guard.TZ = x, z
					local distance = math.sqrt((x - guard.X) ^ 2 + (z - guard.Z) ^ 2)
					local fly = math.max(distance - 14, 0) / 20
					guard.X, guard.Z = x, z
					local blow = BLOWS[guard.Next]
					guard.Next = guard.Next % 3 + 1
					local start = now + fly
					guard.FreeAt = start + blow.Chain + 0.2
					local length = math.sqrt(x * x + z * z)
					local ux, uz = x / math.max(length, 1e-3), z / math.max(length, 1e-3)
					later(start + blow.Impact, function(at)
						local damage = {}
						local figure = abilities[3].GuardDamage * blow.Share
						for _, body in crowd do
							local pad = 1.2 + body.aim.z
							if blow.Side then
								for _, side in { -blow.Side, blow.Side } do
									local fx, fz = x + uz * side, z - ux * side
									if (body.x - fx) ^ 2 + (body.z - fz) ^ 2 <= (blow.Radius + pad) ^ 2 then
										damage[body] = figure
									end
								end
							else
								local along = (body.x - x) * ux + (body.z - z) * uz
								local across = math.abs((body.x - x) * uz - (body.z - z) * ux)
								if math.abs(along) <= blow.HalfDeep + pad and across <= blow.HalfWide + pad then
									damage[body] = figure
								end
							end
						end
						if next(damage) then deal("Doomsday", damage, at) end
					end)
				end
				if ray and now >= ray.At and now < ray.EndAt then
					local half = abilities[3].Radius + 1
					local ux, uz = ray.UX, ray.UZ
					local damage = {}
					for _, body in crowd do
						if ray.Struck[body] then continue end
						local along = body.x * ux + body.z * uz
						local across = math.abs(body.x * uz - body.z * ux)
						if along >= 2 and across <= half + body.aim.z then
							ray.Struck[body] = true
							damage[body] = abilities[3].Damage
						end
					end
					if next(damage) then
						deal("Doomsday", damage, now)
						for body in damage do
							if body.hp > 0 then
								body.curseUntil, body.curse = guardUntil, 6
							end
						end
					end
					-- Steered onto the thickest crowd, 40 degrees a second at most.
					local tx, tz = ux, uz
					if skill.Aim ~= "any" then
						tx, tz = centroid(80)
					end
					local angle = math.atan2(tz, tx) - math.atan2(uz, ux)
					angle = (angle + math.pi) % (2 * math.pi) - math.pi
					local turn = math.clamp(angle, -math.rad(40) * DT, math.rad(40) * DT)
					local a = math.atan2(uz, ux) + turn
					ray.UX, ray.UZ = math.cos(a), math.sin(a)
				end
				if ultOut and now >= guardUntil + 1 + 313 / 60 then ultOut = false end
			end

			------------------------------------------------------------------ Ultimates
			local function castUltimate(now)
				local ult = abilities[3]
				local kind = ult.Kind
				if kind == "OrbitalCannon" then
					local x, z, n = aimSpot(ult.Range, ult.Radius)
					if not x or n < LEAST * 2 then return false end
					orbital = {
						X = x,
						Z = z,
						TX = x,
						TZ = z,
						Count = n,
						LandAt = now + ult.TargetSeconds,
						NextTick = now + ult.TargetSeconds,
						NextLook = now,
						EndAt = now + ult.TargetSeconds + ult.Duration,
					}
				elseif kind == "MidnightRide" then
					if health > self.MaxHealth * 0.5 and count(0, 0, 40) < 10 then return false end
					later(now + 0.55, function()
						heal(self.MaxHealth)
					end)
					empowerUntil, empowerSlot, empowerCooldown = now + 0.55 + ult.Duration, 1, ult.EmpoweredCooldown
					later(empowerUntil, function()
						ultOut = false
					end)
				elseif kind == "Frenzy" then
					local x, z, n = aimSpot(ult.Range, ult.Radius)
					if not x or n < LEAST * 2 then return false end
					giantUntil = now + ult.FlightSeconds + ult.Duration
					empowerUntil, empowerSlot, empowerCooldown = giantUntil, 0, ult.EmpoweredCooldown
					health += math.floor(self.MaxHealth * ult.BonusHealth)
					maxHealth = self.MaxHealth + math.floor(self.MaxHealth * ult.BonusHealth)
					later(now + ult.FlightSeconds, function(at)
						local damage = around(x, z, ult.Radius + 1.5, ult.Damage, 0)
						deal("Frenzy", damage, at)
						ctx.ShoveOff(damage, x, z, studs(12))
					end)
					later(giantUntil, function()
						health = math.max(health - math.floor(self.MaxHealth * ult.BonusHealth), 1)
						maxHealth = self.MaxHealth
						ultOut = false
					end)
				elseif kind == "Awakening" then
					if count(0, 0, ult.Range) < LEAST * 2 then return false end
					empowerUntil, empowerSlot, empowerCooldown = now + ult.Duration, 1, ult.EmpoweredCooldown
					local any = false
					for index, statue in statues do
						if statue.Hp <= 0 then continue end
						statue.Hp = statue.Max
						statue.Awake = true
						statue.AwakeUntil = now + ult.Duration
						statue.NextSwoop = now + BEATS.WakeChain + AwakeTune.STAGGER * (index - 1)
						statue.PosX, statue.PosZ = statue.X, statue.Z
						for _, body in statue.Biters do
							if body.lure == statue then body.lure = nil end
						end
						table.clear(statue.Biters)
						any = true
					end
					if not any then
						local first = DataCore.Abilities.ById[abilities[1].Id]
						local ux, uz = centroid(40)
						local x, z = ux * 7, uz * 7
						dropStatue(now, x, z, AWAKE_DROP)
						local statue = statues[#statues]
						statue.Max = first.Health * damageScale
						statue.Awake = true
						statue.AwakeUntil = now + ult.Duration
						statue.NextSwoop = now + AWAKE_DROP + BEATS.WakeChain
						statue.PosX, statue.PosZ = x, z
					end
				elseif kind == "Doomsday" then
					if count(0, 0, 60) < LEAST * 2 then return false end
					guardUntil = now + Day.GUARD_AT + ult.Duration
					empowerUntil, empowerSlot, empowerCooldown = guardUntil, 1, ult.EmpoweredCooldown
					local ux, uz = aimWay(80)
					ray = { At = now + Day.RAY_AT, UX = ux, UZ = uz, Struck = {} }
					ray.EndAt = ray.At + Day.RAY_SECONDS - Day.RAY_COLLAPSE
					guards = {
						{ X = -8, Z = 0, FreeAt = now + Day.GUARD_AT, Next = 1 },
						{ X = 8, Z = 0, FreeAt = now + Day.GUARD_AT + Day.RISE_STAGGER, Next = 2 },
					}
				end
				charge = 0
				ultOut = true
				self.Casts[ult.Name] = (self.Casts[ult.Name] or 0) + 1
				return true
			end

			local wave = {}

			-- A gun hit: a class lays no marks (crowd.luau calls it for a worn set's).
			function wave.Hit(_body, _now) end

			function wave.Kill(body, now)
				if not ultOut and class then charge = math.min(charge + 1, abilities[3].ChargeKills) end
				if className == "Lich" and body == marked then
					local piles2 = if body.graspedAt and now - body.graspedAt <= 0.6
						then Doom.GRASPED_PILES
						else Doom.PILES
					addPiles(body.x, body.z, piles2, Lance.PILE_SPIKES, Doom.PILE_SECONDS, now)
					marked = nil
				end
			end

			function wave.Hurt(landed, now)
				if now < giantUntil then
					landed *= abilities[3].BlowsTaken
				end
				health -= landed
				lastHurtAt = now
				if health <= 0 then
					self.Downs += 1
					health = maxHealth
				end
				self.Hurt += landed
				return landed
			end

			function wave.Step(now)
				local dt = now - lastNow
				lastNow = now
				if now - lastHurtAt >= REGEN_DELAY and health < maxHealth then
					local back = math.min(REGEN_PER_SECOND * dt, maxHealth - health)
					health += back
					self.Regen += back
				end
				if not class then return end

				-- Gun damage in a giant's hands.
				gun.Damage = baseShot * (if now < giantUntil then multiplier(now) / (1 + self.DamageBonus) else 1)

				for index = #events, 1, -1 do
					local event = events[index]
					if now >= event.At then
						table.remove(events, index)
						event.Fn(now)
					end
				end

				-- Held, lured and cursed bodies.
				for _, body in crowd do
					local scale = 1
					if (body.foamUntil or 0) > now then
						scale *= body.brittle or 1
					end
					if body == marked then
						scale *= 1 + DebuffsCore.Tune.CURSE_PER_STACK * Doom.STACKS
					elseif (body.curseUntil or 0) > now then
						scale *= 1 + DebuffsCore.Tune.CURSE_PER_STACK * body.curse
					end
					body.takenScale = if scale ~= 1 then scale else nil
					local lure = body.lure
					if lure and lure.Hp and (lure.Hp <= 0 or lure.Awake) then
						body.lure, lure = nil, nil
					end
					if lure and lure.Held and now >= lure.Held then
						body.lure, lure = nil, nil
					end
					local isFoamed = (body.foamUntil or 0) > now
					body.carried = isFoamed or lure ~= nil
					if not lure or lure.Held then
						body.biteAt = nil
						continue
					end
					-- Walking to what lured it, queued behind a body already at it, then biting it.
					local dx, dz = lure.X - body.x, lure.Z - body.z
					local distance = math.sqrt(dx * dx + dz * dz)
					local reach = if lure.Hp then GargoyleCore.HALF + 1.5 else 2
					if distance > reach + 0.5 then
						if isFoamed then continue end
						local isQueued = false
						for _, other in crowd do
							if other == body or other.lure ~= lure then continue end
							local ox, oz = other.x - lure.X, other.z - lure.Z
							local nearer = ox * ox + oz * oz < distance * distance
							if nearer and (other.x - body.x) ^ 2 + (other.z - body.z) ^ 2 < SPACING * SPACING then
								isQueued = true
								break
							end
						end
						if isQueued then continue end
						local slow = if body.slowUntil and now < body.slowUntil then body.slowShare else 1
						local move = math.min(body.speed * slow * DT, distance - reach)
						body.x += dx / distance * move
						body.z += dz / distance * move
						continue
					end
					local attack = body.data.Attacks[1]
					if not body.biteAt then body.biteAt = now + attack.Delay end
					if now >= body.biteAt and not isFoamed then
						body.biteAt = now + attack.Delay + attack.Cooldown
						if lure.Hp then
							bite(lure, body, now)
						elseif lure.Blows and now >= lure.HurtAt then
							lure.Blows -= 1
							lure.HurtAt = now + 0.3
						end
					end
				end
				if className == "Human" then
					stepHuman(now)
					stepOrbital(now)
				elseif className == "Witch" then
					stepWitch(now)
				elseif className == "Minotaur" then
					stepMinotaur(now)
				elseif className == "Gargoyle" then
					stepGargoyle(now)
				elseif className == "Lich" then
					stepLich(now)
				end

				if not ultOut and charge >= abilities[3].ChargeKills then
					chargedAt = chargedAt or now
					if now - chargedAt >= skill.UltWait and castUltimate(now) then chargedAt = nil end
				end
			end

			return wave
		end

		return self
	end

	return Classes
end
