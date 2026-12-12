-- Who dealt an event's body what (the kinds' leaf, Kinds/*): the player behind a blow, each player's share of its
-- health, the two who took the most (its bar on the boss strip), and its jackpot split by that damage.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)

local Shares = {}

-- The player whose character dealt a blow, nil for a blow from nobody (a hazard) or a character already gone.
function Shares.PlayerOf(inflictorEntity: jecs.Entity<any>?): Player?
	if not inflictorEntity or not World:contains(inflictorEntity) then return nil end
	return getPlayerFromCharacterEntity(inflictorEntity)
end

-- The share of `maxHealth` that `player` took off it, 0 to 1 (0 for nobody).
function Shares.Of(damage: { [Player]: number }, maxHealth: number, player: Player?): number
	if not player or maxHealth <= 0 then return 0 end
	return math.min((damage[player] or 0) / maxHealth, 1)
end

-- The two players still in the run who took the most off it, nil where there is none.
function Shares.Top(damage: { [Player]: number }): (Player?, Player?)
	local first: Player?, second: Player? = nil, nil
	local firstDamage, secondDamage = 0, 0
	for player, dealt in damage do
		if player.Parent == nil then continue end
		if dealt > firstDamage then
			second, secondDamage = first, firstDamage
			first, firstDamage = player, dealt
		elseif dealt > secondDamage then
			second, secondDamage = player, dealt
		end
	end

	return first, second
end

-- An event's jackpot split by the damage each player dealt its body: a player who never hit it gets nothing, one who
-- did at least 1, and the killer (or, with none, the top dealer) what rounding left. Damage from nobody (a hazard) is
-- nobody's share; with no player's at all, everyone is paid alike.
function Shares.ByDamage(pool: number, damage: { [Player]: number }, killer: Player?): { [Player]: number }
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

return Shares
