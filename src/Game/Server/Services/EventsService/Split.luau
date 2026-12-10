-- An event's jackpot split by the damage each player dealt its body (the treasure bodies' kill, the Cursed Totem's
-- break): a player who never hit it gets nothing, one who did at least 1, and the killer (or, with none, the top
-- dealer) what rounding left. Damage from nobody (a hazard) is nobody's share; with no player's at all, everyone is
-- paid alike.
local Players = game:GetService("Players")

local Split = {}

function Split.ByDamage(pool: number, damage: { [Player]: number }, killer: Player?): { [Player]: number }
	local shares: { [Player]: number } = {}
	local players = Players:GetPlayers()
	local total = 0
	local top: Player? = nil
	for _, player in players do
		local dealt = damage[player] or 0
		total += dealt
		if dealt > 0 and (not top or dealt > (damage[top] or 0)) then top = player end
	end
	if total <= 0 then
		local each = math.floor(pool / math.max(#players, 1))
		for _, player in players do
			shares[player] = each
		end
		return shares
	end

	local paid = 0
	for _, player in players do
		local dealt = damage[player] or 0
		if dealt <= 0 then continue end
		local share = math.max(math.floor(pool * dealt / total), 1)
		shares[player] = share
		paid += share
	end

	local taker = if killer and shares[killer] then killer else top
	if taker then
		shares[taker] += math.max(pool - paid, 0)
	end

	return shares
end

return Split
