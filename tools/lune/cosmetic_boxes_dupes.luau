-- Headless check of the cosmetic boxes with duplicates in them (PlanCosmeticBoxes.md): what each rule costs to a first
-- Legendary and to the whole box, how often an opening is new, the longest run without anything new, and when three
-- players get there. Nothing of it is in the game yet. The Gems a day are tools/lune/economy.luau's, as cosmetic_boxes.luau's.
--   lune run tools/lune/cosmetic_boxes_dupes.luau
local TIERS = { "Common", "Rare", "Epic", "Legendary" }
local ROLLS = 20000
local BOXES = {
	{ Name = "12 pieces", Common = 5, Rare = 4, Epic = 2, Legendary = 1 },
	{ Name = "24 pieces", Common = 11, Rare = 7, Epic = 4, Legendary = 2 },
}
-- New: after this many openings in a row that gave nothing new, the next is new. Legendary: one not owned at the latest every
-- this many. Back: the Gems a duplicate pays.
local RULES = {
	{
		Name = "Ballarc's (new every 15)",
		Price = 2500,
		Weights = { 56, 28, 12, 4 },
		Every = 15,
		Legendary = 100,
		Owned = 0.85,
		Back = { 600, 600, 600, 600 },
	},
	{
		Name = "new after 5 / Leg. 40",
		Price = 2500,
		Weights = { 56, 28, 12, 4 },
		New = 5,
		Legendary = 40,
		Owned = 1,
		Back = { 500, 1000, 2500, 5000 },
	},
	{
		Name = "new after 4 / Leg. 30",
		Price = 2500,
		Weights = { 56, 28, 12, 4 },
		New = 4,
		Legendary = 30,
		Owned = 1,
		Back = { 500, 1000, 2500, 5000 },
	},
	{
		Name = "new after 3 / Leg. 30",
		Price = 2500,
		Weights = { 56, 28, 12, 4 },
		New = 3,
		Legendary = 30,
		Owned = 1,
		Back = { 500, 1000, 2500, 5000 },
	},
	{
		Name = "new after 3 / Leg. 25",
		Price = 2500,
		Weights = { 56, 28, 12, 4 },
		New = 3,
		Legendary = 25,
		Owned = 1,
		Back = { 500, 1000, 2500, 5000 },
	},
	{
		Name = "new after 2 / Leg. 20",
		Price = 3000,
		Weights = { 56, 28, 12, 4 },
		New = 2,
		Legendary = 20,
		Owned = 1,
		Back = { 500, 1000, 2500, 5000 },
	},
}
local PLAYERS = {
	{ Name = "casual", Gems = { 2520, 3705, 3863 } },
	{ Name = "regular", Gems = { 4499, 5607, 5807 } },
	{ Name = "good", Gems = { 5659, 6758, 7032 } },
}
local POWER_USED, POWER_ALL, SHARES = 123000, 379275, { 0.2, 0.6, 1 }

-- One box opened until all of it is owned: the net Gems after each opening, and what each was.
local function open(rule, box)
	local owned, left = {}, 0
	for t, tier in TIERS do
		owned[t] = 0
		left += box[tier]
	end
	local out, streak, since, opened = {}, 0, 0, 0
	while left > 0 do
		opened += 1
		since += 1
		local canLegend = owned[4] < box.Legendary
		local mustNew = if rule.Every then opened % rule.Every == 0 else streak >= rule.New
		local tier, isNew
		if since >= rule.Legendary and canLegend then
			tier, isNew = 4, true
		else
			local total = 0
			local weights = {}
			for t, name in TIERS do
				local w = rule.Weights[t]
				if mustNew and owned[t] >= box[name] then w = 0 end
				weights[t] = w
				total += w
			end
			local roll = math.random() * total
			for t, w in weights do
				if w == 0 then continue end
				tier = t
				roll -= w
				if roll < 0 then break end
			end
			local count = box[TIERS[tier]]
			local free = count - owned[tier]
			-- A Legendary is never a duplicate while one is left.
			isNew = mustNew or (tier == 4 and free > 0) or math.random() * (free + owned[tier] * rule.Owned) < free
		end
		if tier == 4 then since = 0 end
		if isNew then
			owned[tier] += 1
			left -= 1
			streak = 0
		else
			streak += 1
		end
		table.insert(out, { Tier = tier, IsNew = isNew, Back = if isNew then 0 else rule.Back[tier] })
	end
	return out
end
local function at(list, share)
	table.sort(list)
	return list[math.max(1, math.ceil(#list * share))]
end
for _, box in BOXES do
	print(`\n{box.Name}`)
	print(
		"rule                      price | 1st Legendary: mean, 9 in 10 | new in the first 6, 12 | dry run at most | whole box: openings mean, 9 in 10 | net Gems mean"
	)
	for _, rule in RULES do
		local first, wholes, net, new6, new12, dry = {}, {}, 0, 0, 0, 0
		local firstSum, wholeSum = 0, 0
		for roll = 1, ROLLS do
			local list = open(rule, box)
			local streak = 0
			for index, one in list do
				if one.Tier == 4 and not first[roll] then first[roll] = index end
				net += rule.Price - one.Back
				if one.IsNew then
					streak = 0
					if index <= 6 then
						new6 += 1
					end
					if index <= 12 then
						new12 += 1
					end
				else
					streak += 1
					dry = math.max(dry, streak)
				end
			end
			wholes[roll] = #list
			firstSum += first[roll]
			wholeSum += #list
		end
		print(
			string.format(
				"%-25s %5d | %5.1f %4d | %4.1f %5.1f | %3d | %6.1f %4d | %7d",
				rule.Name,
				rule.Price,
				firstSum / ROLLS,
				at(first, 0.9),
				new6 / ROLLS,
				new12 / ROLLS,
				dry,
				wholeSum / ROLLS,
				at(wholes, 0.9),
				net / ROLLS
			)
		)
	end
end
print(
	"\nDays, the first opening free: half have the 1st Legendary by, the whole box of 12 by, then the box of 24; openings by day 30, 90"
)
for _, index in { 3, 4, 5, 6 } do
	local rule = RULES[index]
	for _, player in PLAYERS do
		local days, opens30, opens90 = { {}, {}, {} }, {}, {}
		for life = 1, 1500 do
			local list = open(rule, BOXES[1])
			local small = #list
			table.move(open(rule, BOXES[2]), 1, 1000, small + 1, list)
			local purse, power, opened = rule.Price, 0, 0
			local first
			for day = 1, 720 do
				local gems = player.Gems[if day <= 7 then 1 elseif day <= 28 then 2 else 3]
				local share = if power < POWER_USED then SHARES[1] elseif power < POWER_ALL then SHARES[2] else SHARES[3]
				purse += gems * share
				power += gems * (1 - share)
				while purse >= rule.Price and opened < #list do
					opened += 1
					purse += list[opened].Back - rule.Price
					if list[opened].Tier == 4 and not first then
						first = day
						days[1][life] = day
					end
					if opened == small then days[2][life] = day end
					if opened == #list then days[3][life] = day end
				end
				if day == 30 then opens30[life] = opened end
				if day == 90 then opens90[life] = opened end
			end
			for k = 1, 3 do
				days[k][life] = days[k][life] or 999
			end
		end
		print(
			string.format(
				"%-24s %-8s | day %3d | day %3d | day %3d | %3d %3d",
				rule.Name,
				player.Name,
				at(days[1], 0.5),
				at(days[2], 0.5),
				at(days[3], 0.5),
				at(opens30, 0.5),
				at(opens90, 0.5)
			)
		)
	end
end
