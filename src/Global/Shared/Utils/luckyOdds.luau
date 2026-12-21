-- A draw by weight that luck tilts (ShopCore.Luck): the daily spins' prizes and a brew's rarities. An entry is any table
-- with a Weight, and IsLucky if luck favours it.

local luckyOdds = {}

-- Each entry's chance, 0 to 1: a lucky one `luck` times as likely as without, the rest giving up what they take.
-- Multiplying the lucky weights alone would fall short of it, as the total grows with them (1.7 times for a luck of 2).
function luckyOdds.Chances(entries: { any }, luck: number): { number }
	local total, lucky = 0, 0
	for _, entry in entries do
		total += entry.Weight
		if entry.IsLucky then
			lucky += entry.Weight
		end
	end

	local rest = (total - lucky * luck) / (total - lucky)
	local chances = table.create(#entries)
	for index, entry in entries do
		chances[index] = entry.Weight * (if entry.IsLucky then luck else rest) / total
	end

	return chances
end

-- The index `roll`, in [0, 1), lands on.
function luckyOdds.Pick(entries: { any }, luck: number, roll: number): number
	for index, chance in luckyOdds.Chances(entries, luck) do
		roll -= chance
		if roll < 0 then return index end
	end

	return #entries
end

return luckyOdds
