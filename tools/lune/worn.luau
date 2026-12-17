-- A worn set for the balance tools (PlanEquipment.md section 10): what each boss's whole set does in a wave
-- (crowd.luau's fight calls its hooks) and on a boss (run.luau), and the player's own health through it, so sets of
-- different roles are compared by what they carry a run to: a wave's seconds, the health its blows take, the downs.
-- The Tyrant is played on the game's numbers (TricksCore, its pieces' data). The Brood is played on BROOD, which holds
-- the game's numbers since its tricks were built (2026-12-04: TricksCore.TRICKS Impale, Bite, SilkTrail, the Queen's
-- Fangs' poison mark): change both together.
-- How a standing player plays a trick: a stomp the moment one is ready and a body is in its reach (a jump in place),
-- the roar when a blow leaves them under its share. A player who never moves lays no trail, so the Brood's silk is a
-- reach round them where the bodies chasing a moving player walk on it (SILK_REACH).
-- BROOD's numbers can be tried without an edit: BROOD="SILK_REACH=0,POISON_STRENGTH=0.002" in the environment.
--   local Worn = require("./worn")(H);  Worn.New("Tyrant") / Worn.New("Brood") / Worn.New(nil)
local process = require("@lune/process")

local DT = 0.05

-- The Spider Queen's Brood set, as the game has it (TricksCore.TRICKS Impale, Bite, SilkTrail; the user's changes of
-- 2026-12-04: the legs themselves stab, as far as a blade reaches, and bring a body gone down within their reach to the
-- Fangs, one at a time; running lays webs).
local BROOD = {
	-- Spider Legs: a stab every STAB_EVERY s at the nearest body whose near side is within STAB_RADIUS for STAB_SHARE
	-- of the gun's damage a second (TricksCore's STAB_GUN_SECONDS).
	STAB_EVERY = 0.4,
	STAB_RADIUS = 6.5,
	STAB_SHARE = 0.1,
	-- Every IMPALE_KILLS kills (IMPALE_KILLS_SET with the set) every body within IMPALE_RADIUS takes IMPALE_SHARE of
	-- the gun's damage a second, placed to put the set a little over the Tyrant (Balance.md section 11).
	IMPALE_KILLS = 20,
	IMPALE_KILLS_SET = 12,
	IMPALE_RADIUS = 12,
	IMPALE_SHARE = 0.4,
	-- Queen's Fangs: a body killed within BITE_RADIUS has its head taken by the legs and eaten, one every BITE_EAT s (a
	-- body killed meanwhile is let be): BITE_HEAL health back and BITE_STACK damage for BITE_SECONDS, at most
	-- BITE_MOST. Every hit of the gun poisons (with the set, every stab too). (Every body within 10, for 3 health and
	-- 3%, before: a quarter as many bites, each worth five times the health, keep the set's sustain.)
	BITE_RADIUS = 6.5,
	BITE_EAT = 1.1,
	BITE_HEAL = 18,
	BITE_STACK = 0.05,
	BITE_SECONDS = 5,
	BITE_MOST = 0.3,
	-- A poison stack's share of the body's max health a second (TDebuffMark.Strength). The plan gives none. A boss takes
	-- it on its whole health, so this is the number that moves a boss fight most (0.005 cut the Spider Queen's from
	-- 4:00 to 2:29 with the average hand).
	POISON_STRENGTH = 0.002,
	POISON_DAMAGE = 0.15, -- the Fangs' +15% poison damage
	-- Silk Boots: a body on the silk walks at 1 - SILK_SLOW for SILK_SECONDS (never a boss); bodies within SILK_REACH
	-- of the player stand for the ones on a moving player's trail (a guess: about the last second of their walk).
	SILK_SLOW = 0.4,
	SILK_SECONDS = 1.5,
	SILK_REACH = 15,
	DURATION = 0.2, -- the boots' +20% duration (the poison, the silk's slow)
}
for _, pair in string.split(process.env.BROOD or "", ",") do
	local key, value = string.match(pair, "^%s*([%w_]+)%s*=%s*([%d.]+)%s*$")
	if not key then continue end
	assert(BROOD[key] ~= nil, `BROOD has no {key}`)
	BROOD[key] = tonumber(value)
end
table.freeze(BROOD)

-- CharacterService's Tune: health back a second once nothing has hit for REGEN_DELAY. Keep them in step.
local REGEN_PER_SECOND = 5
local REGEN_DELAY = 4

return function(H)
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local TricksCore = H.require("ReplicatedStorage/GlobalShared/Core/TricksCore")
	local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
	local healthUpgrades = H.require("ReplicatedStorage/Shared/Utils/healthUpgrades")

	local TRICKS = TricksCore.TRICKS
	local GRACE = TricksCore.GRACE
	local TICK = DebuffsCore.Tune.TICK
	local POISON_MOST = DebuffsCore.Tune.POISON_MAX_STACKS
	local POISON_SECONDS = DebuffsCore.Tune.POISON_SECONDS * (1 + BROOD.DURATION)
	local SILK_SECONDS = BROOD.SILK_SECONDS * (1 + BROOD.DURATION)
	local BITE_MOST = math.floor(BROOD.BITE_MOST / BROOD.BITE_STACK + 0.5)

	-- What a set's pieces add up to: { [stat]: value }.
	local function statsOf(setName: string): { [string]: number }
		local sum = {}
		for _, item in DataCore.Equipment.Every do
			if item.Set ~= setName then continue end
			for _, stat in item.Stats or {} do
				sum[stat.Stat] = (sum[stat.Stat] or 0) + stat.Value
			end
		end
		return sum
	end

	local Worn = { BROOD = BROOD }

	-- A run's worn set (`setName` "Tyrant", "Brood", or nil for none): its totals over every wave it plays.
	function Worn.New(setName: string?)
		local stats = if setName == "Tyrant" then statsOf("Tyrant") else {}
		local self = {
			Name = setName or "none",
			MaxHealth = healthUpgrades.BASE + (stats.MaxHealth or 0),
			Shove = stats.Shove or 0,
			-- What run.luau's potions add: the share of a blow taken off, health back a second and a kill.
			Armor = 0,
			Regeneration = 0,
			Lifesteal = 0,
			-- Totals: health their blows took (after the set's own), health back (bites and the regen), downs.
			Hurt = 0,
			Healed = 0,
			Regen = 0,
			Downs = 0,
			-- What its tricks dealt, and how often they went off.
			Dealt = 0,
			Fired = {},
		}

		-- One wave's fight: crowd.luau's hooks (Hit, Kill, Hurt, Step) over its `ctx` (Crowd, Gun, Land, ShoveOff).
		function self.Begin(ctx)
			local crowd, gun = ctx.Crowd, ctx.Gun
			local shot = gun.Damage
			-- What a trick's blow is so many seconds of (TricksCore's GUN_SECONDS).
			local second = shot / gun.FireInterval
			if gun.Knockback then
				gun.Knockback *= 1 + self.Shove
			end
			local health, lastHurtAt, lastNow = self.MaxHealth, -math.huge, 0
			-- Tyrant
			local shieldUp, shieldGoneAt, burstDue = false, nil, false
			local stompAt, roarAt, roarUntil = 0, 0, -math.huge
			-- Brood
			local stabAt, kills, impaleDue, nextTickAt, eatFree = 0, 0, false, 0, 0
			local bites = {}

			local function fired(name)
				self.Fired[name] = (self.Fired[name] or 0) + 1
			end

			local function deal(damage)
				for _, taken in damage do
					self.Dealt += taken
				end
				ctx.Land(damage)
			end

			-- Every body within `radius` (the player's area blow's grace past it) for `share` of the shot.
			local function around(radius, share)
				local damage = {}
				for _, body in crowd do
					local far = radius + GRACE + body.aim.z
					if body.x * body.x + body.z * body.z <= far * far then damage[body] = second * share end
				end
				return damage
			end

			local function poison(body, now)
				if (body.poisonUntil or 0) <= now then body.poisonStacks = 0 end
				body.poisonStacks = math.min(body.poisonStacks + 1, POISON_MOST)
				body.poisonUntil = now + POISON_SECONDS
			end

			local function heal(amount)
				local back = math.min(amount, self.MaxHealth - health)
				health += back
				return back
			end

			local wave = {}

			-- A hit of the gun on a body that lives: its marks.
			function wave.Hit(body, now)
				if setName == "Brood" then poison(body, now) end
			end

			-- A body killed, by anything. Only noted: a blow dealt here would land inside the one being landed.
			function wave.Kill(body, now)
				if self.Lifesteal > 0 then
					self.Healed += heal(self.Lifesteal)
				end
				if setName ~= "Brood" then return end
				kills += 1
				if kills % BROOD.IMPALE_KILLS_SET == 0 then impaleDue = true end
				local far = BROOD.BITE_RADIUS
				if body.x * body.x + body.z * body.z > far * far then return end
				-- The legs eat one at a time, as it goes down: a body killed while they eat is let be.
				if now < eatFree then return end
				eatFree = now + BROOD.BITE_EAT
				fired("Bite")
				self.Healed += heal(BROOD.BITE_HEAL)
				if #bites >= BITE_MOST then table.remove(bites, 1) end
				bites[#bites + 1] = now + BROOD.BITE_SECONDS
			end

			-- A blow `landed` on the player (after the hurt window): what it takes, after the set's own.
			function wave.Hurt(landed, now)
				if shieldUp then
					shieldUp, shieldGoneAt, burstDue = false, now, true
					fired("Bone Shield")
					return 0
				end
				landed *= 1 - self.Armor
				if now < roarUntil then
					landed *= TRICKS.Roar.TAKEN
				end
				-- A blow at full health leaves 1 (CharacterService.Damage).
				health = if health >= self.MaxHealth then math.max(health - landed, 1) else health - landed
				lastHurtAt = now
				if health <= 0 then
					self.Downs += 1
					health = self.MaxHealth
				end
				if setName == "Tyrant" and health < self.MaxHealth * TRICKS.Roar.UNDER and now >= roarAt then
					roarAt = now + TricksCore.Recharge("Roar", "Tyrant")
					roarUntil = now + TRICKS.Roar.SECONDS
					fired("Roar")
					local shove = TRICKS.Roar.SHOVE * (1 + self.Shove)
					ctx.ShoveOff(around(TRICKS.Roar.RADIUS, 0), 0, 0, function()
						return shove
					end)
				end
				self.Hurt += landed
				return landed
			end

			local function stepTyrant(now)
				local shield = TRICKS.BoneShield
				if not shieldUp and now >= (if shieldGoneAt then shieldGoneAt + shield.GROW else shield.FIRST_GROW) then
					shieldUp = true
				end
				if burstDue then
					burstDue = false
					deal(around(shield.RADIUS, shield.GUN_SECONDS))
				end
				if now < stompAt then return end
				local stomp = TRICKS.Stomp
				local damage = around(stomp.RADIUS, stomp.GUN_SECONDS)
				if not next(damage) then return end
				stompAt = now + TricksCore.Recharge("Stomp", "Tyrant")
				fired("Stomp")
				deal(damage)
				local shove = stomp.SHOVE * (1 + self.Shove)
				ctx.ShoveOff(damage, 0, 0, function()
					return shove
				end)
				if TricksCore.StompGrowsShield("Tyrant") then shieldUp = true end
			end

			local function stepBrood(now)
				for index = #bites, 1, -1 do
					if bites[index] <= now then table.remove(bites, index) end
				end
				gun.Damage = shot * (1 + BROOD.BITE_STACK * #bites)

				if now >= stabAt then
					local target, best = nil, math.huge
					for _, body in crowd do
						local far = BROOD.STAB_RADIUS + body.aim.z
						local distanceSq = body.x * body.x + body.z * body.z
						if distanceSq <= far * far and distanceSq < best then
							target, best = body, distanceSq
						end
					end
					if target then
						stabAt = math.max(stabAt + BROOD.STAB_EVERY, now - DT)
						fired("Stab")
						poison(target, now) -- the set: the stabs carry the Fangs' poison
						deal({ [target] = second * gun.Damage / shot * BROOD.STAB_SHARE })
					end
				end

				if impaleDue then
					impaleDue = false
					local damage = around(BROOD.IMPALE_RADIUS, BROOD.IMPALE_SHARE * gun.Damage / shot)
					if next(damage) then
						fired("Impale")
						deal(damage)
						for body in damage do -- the set: silk under every body impaled
							if body.hp > 0 and not body.data.IsBoss then
								body.slowUntil, body.slowShare = now + SILK_SECONDS, 1 - BROOD.SILK_SLOW
							end
						end
					end
				end

				for _, body in crowd do
					if body.data.IsBoss then continue end
					local far = BROOD.SILK_REACH + body.aim.z
					if body.x * body.x + body.z * body.z <= far * far then
						body.slowUntil, body.slowShare = now + SILK_SECONDS, 1 - BROOD.SILK_SLOW
					end
				end

				if now < nextTickAt then return end
				nextTickAt = math.max(nextTickAt + TICK, now)
				local damage = {}
				for _, body in crowd do
					if (body.poisonUntil or 0) <= now then continue end
					local share = if body.data.IsBoss then DebuffsCore.Tune.POISON_BOSS_SHARE else 1
					damage[body] = BROOD.POISON_STRENGTH
						* body.poisonStacks
						* body.max
						* share
						* TICK
						* (1 + BROOD.POISON_DAMAGE)
						* gun.Damage
						/ shot
				end
				if next(damage) then deal(damage) end
			end

			function wave.Step(now)
				local dt = now - lastNow
				lastNow = now
				if now - lastHurtAt >= REGEN_DELAY then
					self.Regen += heal((REGEN_PER_SECOND + self.Regeneration) * dt)
				end
				if setName == "Tyrant" then
					stepTyrant(now)
				elseif setName == "Brood" then
					stepBrood(now)
				end
			end

			return wave
		end

		return self
	end

	-- What the set adds to a player's damage a second on a boss of `health`, holding `gun` (cards counted), `near`
	-- (within the tricks' reach) or at the guns' 20 to 45 studs. Its blows on the player are not counted.
	function Worn.BossDps(setName: string?, gun, health: number, near: boolean): number
		local second = gun.Damage / gun.FireInterval
		if setName == "Tyrant" then
			if not near then return 0 end
			-- A stomp each recharge and a shield's burst each time it grows: the boss's own blow rate is not modelled.
			return second * TRICKS.Stomp.GUN_SECONDS / TRICKS.Stomp.RECHARGE
				+ second * TRICKS.BoneShield.GUN_SECONDS / TRICKS.BoneShield.GROW
		end
		if setName == "Brood" then
			-- A gun that hits a body more than once a second holds every stack on it.
			local stacks = math.min(POISON_SECONDS / gun.FireInterval, POISON_MOST)
			local poisoned = BROOD.POISON_STRENGTH
				* stacks
				* health
				* DebuffsCore.Tune.POISON_BOSS_SHARE
				* (1 + BROOD.POISON_DAMAGE)
			return poisoned + (if near then second * BROOD.STAB_SHARE / BROOD.STAB_EVERY else 0)
		end
		return 0
	end

	return Worn
end
