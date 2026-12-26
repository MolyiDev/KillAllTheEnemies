-- A worn set for the balance tools (PlanEquipment.md section 10): what each boss's whole set does in a wave
-- (crowd.luau's fight calls its hooks) and on a boss (run.luau), and the player's own health through it, so sets of
-- different roles are compared by what they carry a run to: a wave's seconds, the health its blows take, the downs.
-- Both are played on the game's numbers (TricksCore, the pieces' data), but for the silk's reach.
-- How a standing player plays a trick: a stomp the moment one is ready and a body is in its reach (a jump in place),
-- the roar when a blow leaves them under its share. A player who never moves lays no trail, so the Brood's silk is a
-- reach round them where the bodies chasing a moving player walk on it (SILK_REACH).
-- The Brood's numbers can be tried without an edit: BROOD="SILK_REACH=0,POISON_STRENGTH=0.002" in the environment, and the
-- Tyrant's by their trick: TYRANT="BoneShield.GROW=12,Stomp.GUN_SECONDS=1.2".
--   local Worn = require("./worn")(H);  Worn.New("Tyrant") / Worn.New("Brood") / Worn.New(nil)
local process = require("@lune/process")

local DT = 0.05

-- CharacterService's Tune: health back a second once nothing has hit for REGEN_DELAY. Keep them in step.
local REGEN_PER_SECOND = 5
local REGEN_DELAY = 4
-- UpgradesCore.LIFESTEAL_KILLS: the kills a second that heal.
local LIFESTEAL_KILLS = 2

return function(H)
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local TricksCore = H.require("ReplicatedStorage/GlobalShared/Core/TricksCore")
	local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
	local healthUpgrades = H.require("ReplicatedStorage/Shared/Utils/healthUpgrades")

	local TRICKS = {}
	for _, trick in { "Roar", "BoneShield", "Stomp" } do
		TRICKS[trick] = table.clone(TricksCore.TRICKS[trick])
	end
	for _, pair in string.split(process.env.TYRANT or "", ",") do
		local trick, key, value = string.match(pair, "^%s*(%a+)%.([%u_]+)%s*=%s*([%d.]+)%s*$")
		if not trick then continue end
		assert(TRICKS[trick] and TRICKS[trick][key] ~= nil, `the Tyrant has no {trick}.{key}`)
		TRICKS[trick][key] = tonumber(value)
	end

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

	-- The Brood's, as the game has them: the legs' stabs and Impale, the Fangs' bite and poison, the silk's slow. A body
	-- on the silk stands for one on a moving player's trail: SILK_REACH is a guess (about the last second of their walk).
	local impale, bite, silk = TricksCore.TRICKS.Impale, TricksCore.TRICKS.Bite, TricksCore.TRICKS.SilkTrail
	local broodStats = statsOf("Brood")
	local BROOD = {
		STAB_EVERY = impale.STAB_EVERY,
		STAB_RADIUS = impale.STAB_RADIUS,
		STAB_SHARE = impale.STAB_GUN_SECONDS,
		IMPALE_KILLS = impale.KILLS,
		IMPALE_RADIUS = impale.RADIUS,
		IMPALE_SHARE = impale.GUN_SECONDS,
		BITE_RADIUS = bite.RADIUS,
		BITE_EAT = bite.EAT,
		BITE_HEAL = bite.HEAL,
		BITE_STACK = bite.STACK,
		BITE_SECONDS = bite.SECONDS,
		BITE_MOST = bite.MOST,
		-- A boss takes it on its whole health, so this is the number that moves a boss fight most.
		POISON_STRENGTH = H.require("ReplicatedStorage/Data/Equipment/QueensFangs").Marks[1].Debuff.Strength,
		POISON_DAMAGE = broodStats.PoisonDamage or 0,
		SILK_SLOW = silk.SLOW,
		SILK_SECONDS = silk.SLOW_SECONDS,
		SILK_REACH = 15,
		DURATION = broodStats.Duration or 0,
	}
	for _, pair in string.split(process.env.BROOD or "", ",") do
		local key, value = string.match(pair, "^%s*([%w_]+)%s*=%s*([%d.]+)%s*$")
		if not key then continue end
		assert(BROOD[key] ~= nil, `the Brood has no {key}`)
		BROOD[key] = tonumber(value)
	end
	table.freeze(BROOD)

	local GRACE = TricksCore.GRACE
	local TICK = DebuffsCore.Tune.TICK
	local POISON_MOST = DebuffsCore.Tune.POISON_MAX_STACKS
	local POISON_SECONDS = DebuffsCore.Tune.POISON_SECONDS * (1 + BROOD.DURATION)
	local SILK_SECONDS = BROOD.SILK_SECONDS * (1 + BROOD.DURATION)
	local BITE_MOST = math.floor(BROOD.BITE_MOST / BROOD.BITE_STACK + 0.5)

	local Worn = {}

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
			-- UpgradesService's limit on the kills that heal (UpgradesCore.LIFESTEAL_KILLS).
			local healsLeft, healedAt = LIFESTEAL_KILLS, 0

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
					healsLeft = math.min(healsLeft + math.max(now - healedAt, 0) * LIFESTEAL_KILLS, LIFESTEAL_KILLS)
					healedAt = now
					local back = if healsLeft >= 1 then heal(self.Lifesteal) else 0
					if back > 0 then
						healsLeft -= 1
					end
					self.Healed += back
				end
				if setName ~= "Brood" then return end
				kills += 1
				if kills % BROOD.IMPALE_KILLS == 0 then impaleDue = true end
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
					roarAt = now + TRICKS.Roar.RECHARGE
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
				stompAt = now + TRICKS.Stomp.RECHARGE
				fired("Stomp")
				deal(damage)
				local shove = stomp.SHOVE * (1 + self.Shove)
				ctx.ShoveOff(damage, 0, 0, function()
					return shove
				end)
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
						deal({ [target] = second * gun.Damage / shot * BROOD.STAB_SHARE })
					end
				end

				if impaleDue then
					impaleDue = false
					local damage = around(BROOD.IMPALE_RADIUS, BROOD.IMPALE_SHARE * gun.Damage / shot)
					if next(damage) then
						fired("Impale")
						deal(damage)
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
