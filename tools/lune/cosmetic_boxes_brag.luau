-- Headless check of the cosmetic boxes' rules when many are opened at once and a Legendary is something to brag of
-- (PlanCosmeticBoxes.md 5): for each rule, what the box of 12 costs, how long nothing new comes, and what share of the players owns the
-- Legendary by day 7, 30, 60 and 90. Nothing of it is in the game. Gems a day: tools/lune/economy.luau's regular.
--   lune run tools/lune/cosmetic_boxes_brag.luau
local TIERS = { "Common", "Rare", "Epic", "Legendary" }
local COUNTS = { 5, 4, 2, 1 }
local LIVES = 6000
local GEMS = { 4499, 5607, 5807 }
local POWER_USED, POWER_ALL, SHARES = 123000, 379275, { 0.2, 0.6, 1 }
-- New: after this many owned in a row the next is new, of the tiers up to Upto only. Legendary: a bar this
-- long since the last, an opening filling 1 of it and a duplicate Fill.
local RULES = {
	{
		Name = "what was filmed: 2,500, new 3, Leg 4% by 25",
		Price = 2500,
		Weights = { 56, 28, 12, 4 },
		New = 3,
		Upto = 4,
		Legendary = 25,
		Back = { 500, 1000, 2500, 5000 },
	},
	{
		Name = "A 1,000, no new promise, Leg 1% by 100",
		Price = 1000,
		Weights = { 62, 28, 9, 1 },
		New = 1e9,
		Upto = 3,
		Legendary = 100,
		Back = { 100, 250, 750, 2500 },
	},
	{
		Name = "B 1,000, new after 10 up to a Rare, Leg 1% by 100",
		Price = 1000,
		Weights = { 62, 28, 9, 1 },
		New = 10,
		Upto = 2,
		Legendary = 100,
		Back = { 100, 250, 750, 2500 },
	},
	{
		Name = "C 1,000, one bar of 100, a duplicate fills 2",
		Price = 1000,
		Weights = { 62, 28, 9, 1 },
		New = 1e9,
		Upto = 2,
		Legendary = 100,
		Fill = 2,
		Back = { 100, 250, 750, 2500 },
	},
	{
		Name = "D 1,000, one bar of 120, a duplicate fills 2",
		Price = 1000,
		Weights = { 62, 28, 9, 1 },
		New = 1e9,
		Upto = 2,
		Legendary = 120,
		Fill = 2,
		Back = { 100, 250, 750, 2500 },
	},
	{
		Name = "E 1,000, bar 100 fills 2, Epic 6%",
		Price = 1000,
		Weights = { 64, 29, 6, 1 },
		New = 1e9,
		Upto = 2,
		Legendary = 100,
		Fill = 2,
		Back = { 100, 250, 750, 2500 },
	},
	{
		Name = "F 1,000, bar 120 fills 2, Epic 6%",
		Price = 1000,
		Weights = { 64, 29, 6, 1 },
		New = 1e9,
		Upto = 2,
		Legendary = 120,
		Fill = 2,
		Back = { 100, 250, 750, 2500 },
	},
}
math.randomseed(11)
local function open(rule)
	local owned, left, streak, since, out = { 0, 0, 0, 0 }, 12, 0, 0, {}
	while left > 0 and #out < 3000 do
		local tier, isNew, isPromise
		local mustNew = false
		if streak >= rule.New then
			for t = 1, rule.Upto do
				if owned[t] < COUNTS[t] then mustNew = true end
			end
		end
		if since >= rule.Legendary - 1 and owned[4] < 1 then
			tier, isNew, isPromise = 4, true, true
		else
			local total, weights = 0, {}
			for t = 1, 4 do
				weights[t] = if mustNew and (t > rule.Upto or owned[t] >= COUNTS[t]) then 0 else rule.Weights[t]
				total += weights[t]
			end
			local roll = math.random() * total
			for t = 1, 4 do
				if weights[t] == 0 then continue end
				tier = t
				roll -= weights[t]
				if roll < 0 then break end
			end
			isNew = mustNew or math.random() * COUNTS[tier] < COUNTS[tier] - owned[tier]
		end
		since = if tier == 4 then 0 else since + (if isNew then 1 else rule.Fill or 1)
		if isNew then
			owned[tier] += 1
			left -= 1
			streak = 0
		else
			streak += 1
		end
		table.insert(out, { Tier = tier, IsNew = isNew, IsPromise = isPromise })
	end
	return out
end
local function at(list, share)
	table.sort(list)
	return list[math.max(1, math.ceil(#list * share))]
end
for _, rule in RULES do
	local firsts, wholes, dries, nets, early, promised = {}, {}, {}, 0, 0, 0
	local days, own, opened30 = {}, { [7] = 0, [30] = 0, [60] = 0, [90] = 0 }, {}
	for life = 1, LIVES do
		local list = open(rule)
		local streak, dry, net = 0, 0, 0
		for index, one in list do
			net += rule.Price - (if one.IsNew then 0 else rule.Back[one.Tier])
			if one.IsNew then
				streak = 0
				if index <= 10 then
					early += 1
				end
			else
				streak += 1
				dry = math.max(dry, streak)
			end
			if one.Tier == 4 and not firsts[life] then
				firsts[life] = index
				if one.IsPromise then
					promised += 1
				end
			end
		end
		wholes[life], dries[life] = #list, dry
		nets += net
		local purse, power, opened, legend = rule.Price, 0, 0, nil
		for day = 1, 400 do
			local gems = GEMS[if day <= 7 then 1 elseif day <= 28 then 2 else 3]
			local share = if power < POWER_USED then SHARES[1] elseif power < POWER_ALL then SHARES[2] else SHARES[3]
			purse += gems * share
			power += gems * (1 - share)
			while purse >= rule.Price and opened < #list do
				opened += 1
				local one = list[opened]
				purse -= rule.Price - (if one.IsNew then 0 else rule.Back[one.Tier])
				if one.Tier == 4 and not legend then legend = day end
			end
			if day == 30 then opened30[life] = opened end
			if opened >= #list then
				days[life] = day
				break
			end
		end
		days[life] = days[life] or 400
		opened30[life] = opened30[life] or #list
		for day in own do
			if legend and legend <= day then
				own[day] += 1
			end
		end
	end
	local spent = 0
	for t = 1, 4 do
		spent += rule.Weights[t] / 100 * rule.Back[t]
	end
	print(`\n{rule.Name}`)
	print(
		string.format(
			"  Legendary: half by %d, 9 in 10 by %d, %.0f%% only at the promise | new in the first 10: %.1f | longest dry run: half %d, 1 in 10 over %d",
			at(firsts, 0.5),
			at(firsts, 0.9),
			promised / LIVES * 100,
			early / LIVES,
			at(dries, 0.5),
			at(dries, 0.9)
		)
	)
	print(
		string.format(
			"  all 12: %d openings (9 in 10 by %d), %d Gems, day %d | openings by day 30: %d | a duplicate pays %.0f on average (%.0f%%)",
			at(wholes, 0.5),
			at(wholes, 0.9),
			nets / LIVES,
			at(days, 0.5),
			at(opened30, 0.5),
			spent,
			spent / rule.Price * 100
		)
	)
	print(
		string.format(
			"  own the Legendary by day 7 / 30 / 60 / 90: %.0f%% %.0f%% %.0f%% %.0f%%",
			own[7] / LIVES * 100,
			own[30] / LIVES * 100,
			own[60] / LIVES * 100,
			own[90] / LIVES * 100
		)
	)
end
