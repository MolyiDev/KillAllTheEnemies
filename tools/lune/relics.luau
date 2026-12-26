-- What each relic is worth (PlanRelics.md, Balance.md section 19): every relic at 1, 3 and 6 copies, played beside the free
-- guns on waves of the Assault Rifle's stretch and the Minigun's, and beside a Rocket Launcher (few hard shots, where the
-- guns are many light ones). For each: how many times as fast the waves go, the share of the health a standing player
-- still loses (blows less what it heals back), and how many times as fast a boss falls. On its rules as
-- RelicsService/Kinds deals them; what is the player's alone to use (Gold, abilities, walking, defenses, a downing) is
-- listed, not played.
--   lune run tools/lune/relics.luau "$PWD" [relic] [field=value ...]
-- A field is a relic's Numbers' or its first stat's (Value, PerCopy, Strength, Share, ...), to try it unwritten.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local RelicsCore = H.require("ReplicatedStorage/GlobalShared/Core/RelicsCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local UpgradesCore = H.require("ReplicatedStorage/GlobalShared/Core/UpgradesCore")
local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")
local Crowd = require("./crowd")(H)
local Score = require("./score")(H, Crowd)

local SEEDS = 4
local COPIES = { 1, 3, 6 }
-- UpgradesCore.LIFESTEAL_KILLS: the kills a second that heal.
local LIFESTEAL_KILLS = 2
-- Each gun with its waves, and the boss (wave, health) it meets.
local STRETCHES = {
	{ Gun = "Assault Rifle", Waves = { 12, 18 }, BossWave = 20 },
	{ Gun = "Minigun", Waves = { 26, 36 }, BossWave = 40 },
	{ Gun = "Rocket Launcher", Waves = { 26, 36 }, BossWave = 40 },
}
-- RelicsService/Kinds' Proc and Club: the most bodies of one volley a chance is rolled for.
local MOST_ROLLS = 6
-- What a relic the tool cannot play asks for, by its first stat or its kind.
local PLAYED_ELSEWHERE = {
	WalkSpeed = "walking",
	JackpotChance = "Gold",
	DefenseHealth = "defenses",
	Haste = "abilities",
	UltimateCharge = "the ultimate",
	MaxHealth = "20 health a copy",
}
local KIND_ELSEWHERE = {
	Purse = "Gold",
	Lantern = "abilities",
	Candle = "a downing",
	Idol = "the ultimate",
	Fleas = "a fire or a poison",
	Hoard = "Gold held",
	Brimstone = "a fire",
}

local only = process.args[2]
local tuned = {}
for index = 3, #process.args do
	local field, value = string.match(process.args[index], "^(%w+)=([%d.%-]+)$")
	assert(field, `not field=value: {process.args[index]}`)
	tuned[field] = tonumber(value)
end

local function relicOf(base)
	if not only or base.Name ~= only then return base end
	local relic = table.clone(base)
	if base.Numbers then
		relic.Numbers = table.clone(base.Numbers)
		for field, value in tuned do
			relic.Numbers[field] = value
		end
	else
		relic.Stats = { table.clone(base.Stats[1]) }
		for field, value in tuned do
			relic.Stats[1][field] = value
		end
	end
	return relic
end

local guns = {}
for _, gun in DataCore.Weapons.Every do
	guns[gun.Name] = gun
end

-- The bodies a solo run has killed before `round`.
local function killsBy(round: number): number
	local kills = 0
	for wave = 1, round - 1 do
		kills += RoundCore.GetCount(wave, 1)
	end
	return kills
end

-- A relic's hooks in a wave (crowd.luau's, as worn.luau's sets).
local function holding(relic, copies: number, round: number)
	local self = { Name = relic.Name, Net = 0 }
	local numbers = relic.Numbers or {}
	local kind = relic.Kind
	local number = if relic.Numbers then RelicsCore.Number(relic, copies) else 0
	local stats = RelicsCore.Sum({}, {})
	for _, stat in relic.Stats or {} do
		stats[stat.Stat] = RelicsCore.Amount(stat.Value, stat.PerCopy, copies, stat.Most)
	end
	self.Stats = stats
	self.Growth = if kind == "Tally" then killsBy(round) // (numbers.Every or 500) * number else 0

	function self.Begin(ctx)
		local random = H.Random.new(round * 31 + copies)
		local queue = {}
		local cooledAt, shellAt = -math.huge, 0
		local health, maxHealth = 100 + (stats.MaxHealth or 0), 100 + (stats.MaxHealth or 0)
		local shot = ctx.Gun.Damage
		local second = shot / ctx.Gun.FireInterval
		-- RelicsService's Shared.Bank: what the hits since the last proc dealt.
		local owed, hitAt = 0, 0
		local kegKills, kegBlasts = 0, 0
		local wave = {}

		local function near(x, z, radius, except)
			local out = {}
			for _, body in ctx.Crowd do
				if body == except or body.hp <= 0 then continue end
				local dx, dz = body.x - x, body.z - z
				local distance = dx * dx + dz * dz
				if distance <= radius * radius then out[#out + 1] = { Body = body, Distance = distance } end
			end
			table.sort(out, function(a, b)
				return a.Distance < b.Distance
			end)
			return out
		end

		-- A burst on the next step: `damage`, or `share` of each body's health.
		local function later(x, z, radius, damage, most, except, share)
			queue[#queue + 1] =
				{ X = x, Z = z, Radius = radius, Damage = damage, Most = most, Except = except, Share = share }
		end

		if stats.FreshDamage then
			wave.Scale = function(body)
				return if body.hp >= body.max then 1 + stats.FreshDamage else 1
			end
		end

		local healsLeft, healedAt = LIFESTEAL_KILLS, 0
		function wave.Hit() end

		function wave.Volley(volley, now)
			if kind == "Proc" or kind == "Club" then
				local rolls = 0
				for _, hit in volley do
					if rolls >= MOST_ROLLS then break end
					if hit.Body.hp <= 0 then continue end
					rolls += 1
					if random:NextNumber() >= number then continue end
					if kind == "Club" then
						ctx.Land({ [hit.Body] = hit.Taken * ((numbers.Scale or 10) - 1) })
					else
						ctx.Lay(
							hit.Body,
							{ Debuff = relic.Debuff, Strength = numbers.Strength },
							math.max(second, hit.Taken)
						)
					end
				end
				return
			end
			if kind ~= "Arc" and kind ~= "BlastRounds" then return end
			if now - hitAt > (numbers.Cooldown or 0) then owed = 0 end
			owed += volley[1].Taken
			hitAt = now
			if now - cooledAt < (numbers.Cooldown or 0) then return end
			local first = nil
			for _, hit in volley do
				if hit.Body.hp > 0 then
					first = hit
					break
				end
			end
			if not first then return end
			cooledAt = now
			local banked = owed
			owed = 0
			if kind == "Arc" then
				local most = math.floor(number)
				later(first.Body.x, first.Body.z, numbers.Radius, banked * numbers.Share, most, first.Body)
			else
				later(first.Body.x, first.Body.z, numbers.Radius, banked * number)
			end
		end

		function wave.Kill(body, now)
			if kind == "Bomb" and random:NextNumber() < number then
				later(body.x, body.z, numbers.Radius, body.max * numbers.Share)
			end
			-- A Boom Barrel's own explosions, the big one every few of them (a Blast weapon's, counted too, are left out).
			if kind == "Keg" then
				kegKills += 1
				if kegKills >= numbers.Kills then
					kegKills = 0
					later(body.x, body.z, numbers.KillRadius, body.max)
					kegBlasts += 1
					if kegBlasts >= math.floor(number) then
						kegBlasts = 0
						later(
							body.x,
							body.z,
							math.max(numbers.KillRadius * 1.5, numbers.Radius),
							body.max * (numbers.Scale - 1)
						)
					end
				end
			end
			if stats.Lifesteal then
				-- UpgradesService's limit on the kills that heal.
				healsLeft = math.min(healsLeft + math.max(now - healedAt, 0) * LIFESTEAL_KILLS, LIFESTEAL_KILLS)
				healedAt = now
				local back = if healsLeft >= 1 then math.min(stats.Lifesteal, maxHealth - health) else 0
				if back > 0 then
					healsLeft -= 1
				end
				health += back
				self.Net -= back
			end
		end

		function wave.Hurt(landed, now)
			if kind == "Shell" and now >= shellAt then
				shellAt = now + number
				return 0
			end
			landed *= 1 - math.min(stats.Armor or 0, UpgradesCore.MAX_ARMOR)
			if kind == "Thorns" and now - cooledAt >= numbers.Cooldown then
				cooledAt = now
				later(0, 0, numbers.Radius, nil, nil, nil, number)
			end
			health -= landed
			self.Net += landed
			if health <= 0 then health = maxHealth end
			return landed
		end

		function wave.Step()
			if kind == "Tusk" then
				ctx.Gun.Damage = shot * (1 + math.clamp(math.floor((1 - health / maxHealth) * 10) / 10, 0, 1) * number)
			end
			if #queue == 0 then return end
			local due = queue
			queue = {}
			for _, burst in due do
				local damage = {}
				for index, found in near(burst.X, burst.Z, burst.Radius, burst.Except) do
					if burst.Most and index > burst.Most then break end
					damage[found.Body] = burst.Damage or found.Body.max * burst.Share
				end
				if next(damage) then ctx.Land(damage) end
			end
		end

		return wave
	end

	return self
end

-- What a relic's crit chance makes of every shot on average.
local function critTimes(stats): number
	local tune = GunsCore.Tune
	local more = tune.CRIT_MULTIPLIER - 1
	return (1 + (tune.CRIT_CHANCE + (stats.CritChance or 0)) * more) / (1 + tune.CRIT_CHANCE * more)
end

-- `gun` with the stats a relic adds to every shot.
local function gunWith(gun, held)
	local stats = held.Stats
	return Score.Grown(gun, (1 + (stats.Damage or 0) + held.Growth) * critTimes(stats), 1 + (stats.FireRate or 0))
end

-- How many times `dps`, what `gun` deals a boss of `bossHealth` a second, a relic makes it.
local function bossTimes(relic, copies: number, held, gun, dps: number, bossHealth: number): number
	local numbers = relic.Numbers or {}
	local number = if relic.Numbers then RelicsCore.Number(relic, copies) else 0
	local stats = held.Stats
	local times = (1 + (stats.Damage or 0) + held.Growth)
		* (1 + (stats.FireRate or 0))
		* (1 + (stats.BossDamage or 0))
		* critTimes(stats)
	if relic.Kind == "Club" then return times * (1 + number * (numbers.Scale - 1)) end
	if relic.Kind == "BlastRounds" then return times * (1 + number) end
	if relic.Kind == "Proc" then
		local laid = number / gun.FireInterval
		if relic.Debuff == "Burn" then
			local lit = 1 - math.exp(-laid * DebuffsCore.Tune.BURN_SECONDS)
			return times + numbers.Strength * lit
		end
		if relic.Debuff == "Poison" then
			local tune = DebuffsCore.Tune
			local stacks = math.min(laid * tune.POISON_SECONDS, tune.POISON_MAX_STACKS)
			-- Kept up on a boss, a Poison Flower's is fully grown.
			local grown = 1 + (stats.PoisonRamp or 0)
			return times + numbers.Strength * stacks * tune.POISON_BOSS_SHARE * grown * bossHealth / dps
		end
	end
	return times
end

local rarityNames = {}
for name, rarity in ERarities do
	rarityNames[rarity] = name
end
local relics = {}
for _, relic in DataCore.Relics.All do
	if not only or relic.Name == only then relics[#relics + 1] = relicOf(relic) end
end
table.sort(relics, function(a, b)
	if a.Rarity ~= b.Rarity then return a.Rarity < b.Rarity end
	return a.Id < b.Id
end)

local nothing = { Name = "none", Rarity = 0 }
local boss = RoundCore.GetBoss(1, "Baseplate", DataCore.Enemies.ById)
local function measure(relic, copies: number, stretch): (number, number, number)
	local seconds, net = 0, 0
	for _, round in stretch.Waves do
		local held = holding(relic, copies, round)
		local gun = gunWith(Score.WithCards(Score.Shape(guns[stretch.Gun]), round), held)
		for seed = 1, SEEDS do
			seconds += Crowd.Wave(gun, round, RoundCore.GetCount(round, 1), seed, held)
		end
		net += held.Net
	end
	local held = holding(relic, copies, stretch.BossWave)
	local gun = Score.WithCards(Score.Shape(guns[stretch.Gun]), stretch.BossWave)
	local bossHealth = boss.BaseMaxHealth * RoundCore.GetBossHealthScale(stretch.BossWave, 1)
	return seconds, net, bossTimes(relic, copies, held, gun, Score.BossDps(gun), bossHealth)
end

local header = { string.format("%-28s", "") }
for _, stretch in STRETCHES do
	header[#header + 1] = string.format("%-44s", `{stretch.Gun}, waves {table.concat(stretch.Waves, " and ")}`)
end
print(table.concat(header, " | "))
print(string.rep(" ", 31) .. string.rep("copies 1 / 3 / 6: faster, hurt, boss faster    ", #STRETCHES))
local base = {}
for index, stretch in STRETCHES do
	base[index] = { measure(nothing, 0, stretch) }
end
for _, relic in relics do
	local stat = if relic.Stats then relic.Stats[1].Stat else nil
	local elsewhere = if stat then PLAYED_ELSEWHERE[stat] else KIND_ELSEWHERE[relic.Kind]
	local row = { string.format("%-10s %-17s", rarityNames[relic.Rarity], relic.Name) }
	if elsewhere then
		print(`{row[1]} | not played here: {elsewhere}`)
		continue
	end
	for index, stretch in STRETCHES do
		local faster, hurt, bosses = {}, {}, {}
		for _, copies in COPIES do
			local seconds, net, times = measure(relic, copies, stretch)
			faster[#faster + 1] = string.format("%.2f", base[index][1] / seconds)
			hurt[#hurt + 1] = string.format("%.0f%%", 100 * net / math.max(base[index][2], 1))
			bosses[#bosses + 1] = string.format("%.2f", times)
		end
		row[#row + 1] = string.format(
			"%s  %-14s  %s",
			table.concat(faster, " "),
			table.concat(hurt, " "),
			table.concat(bosses, " ")
		)
	end
	print(table.concat(row, " | "))
end
