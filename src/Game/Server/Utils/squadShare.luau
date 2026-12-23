-- How a squad shares its kills (Balance.md section 9, "How a squad shares a run"): who has a part in a teammate's kill
-- (standing, and in the fight within FIGHT_SECONDS), and the Gold of it, which goes only to those BEHIND the killer; and
-- how many of the players a wave is sized for (Squad). Nothing else of a kill is shared: its shard and its order's count
-- are the killer's alone (each player of a squad kills what a solo player does: Balance.md).
-- **Gold is shared out, never made**: what the teammates are paid comes off the killer's own to the coin, and alone the
-- killer keeps it all. A leaf holding state on purpose: RoundService tells it who is up and pays what it owes, and
-- whoever deals a player's blow or heal tells it they fight (Fought).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local Tune = table.freeze({
	-- A teammate who has landed no blow and healed nobody for this many game seconds has no part in a kill.
	FIGHT_SECONDS = 12,
	-- A teammate has a part in a kill's Gold only while they have made less than this of what the killer has off kills
	-- this run: a weaker friend keeps all of their own kills and is held near this of the squad's best, who stays clearly
	-- ahead (the user's, 2026-12-22: at 0.9 a friend half as good ended with 88% of the best's Gold); players as good as
	-- each other keep their own.
	BEHIND = 0.6,
	-- The part of a kill's Gold that goes to the teammates behind, by how many there are, split evenly.
	-- A squad's wave brings 2, 3 and 4 times a solo one's bodies (RoundCore.GetSquadScale), so somebody who does all the
	-- killing still makes more than they would alone: never raise one past 1 - 1 / those.
	GOLD = table.freeze({ 0.2, 0.25, 0.3 }),
	-- A player counts toward the size of a wave (Squad) until they have landed no blow and healed nobody for this many
	-- game seconds, counted from when they were first seen: past a rest at the stall (StallCore.Tune.REST_SECONDS), so
	-- only somebody who stopped playing drops out, and an idle player brings the squad no bigger waves to farm.
	SQUAD_IDLE_SECONDS = 180,
})

local squadShare = {}

squadShare.Tune = Tune

-- TimeCore.GameClock of each player's last blow or heal.
local foughtAt: { [Player]: number } = {}
-- TimeCore.GameClock each player was first counted for a wave this run (Squad).
local seenAt: { [Player]: number } = {}
-- Those with a part in a kill now.
local fighters: { Player } = {}
-- Each player's Gold off kills this run, their part of teammates' in it and their own passives' never.
local made: { [Player]: number } = {}
-- The part of a coin the shares so far were rounded down by, and whose turn an odd coin is.
local carried = 0
local turn = 0
-- Gold off teammates' kills not paid yet.
local owed: { [Player]: number } = {}

-- `player` landed a blow or healed a teammate just now.
function squadShare.Fought(player: Player)
	foughtAt[player] = TimeCore.GameClock
end

-- How many of `players` a wave is sized for (RoundCore.GetCount): those who landed a blow or healed within
-- SQUAD_IDLE_SECONDS, or were first seen less than that ago; one at least.
function squadShare.Squad(players: { Player }): number
	local now = TimeCore.GameClock
	local count = 0
	for _, player in players do
		local seen = seenAt[player] or now
		seenAt[player] = seen
		local last = math.max(foughtAt[player] or seen, seen)
		if now - last < Tune.SQUAD_IDLE_SECONDS then
			count += 1
		end
	end

	return math.max(count, 1)
end

-- Who has a part in a kill from here on is counted again: Open, Add for each player standing.
function squadShare.Open()
	table.clear(fighters)
end

function squadShare.Add(player: Player)
	local at = foughtAt[player]
	if not at or TimeCore.GameClock - at > Tune.FIGHT_SECONDS then return end
	-- Somebody who came in part way starts level with whoever has made least, not a whole run behind.
	if not made[player] then
		local least = math.huge
		for _, gold in made do
			least = math.min(least, gold)
		end
		made[player] = if least == math.huge then 0 else least
	end
	table.insert(fighters, player)
end

-- Shares a kill worth `gold` whole coins: the part of each teammate behind is owed them, the killer's own returned.
function squadShare.Split(killer: Player, gold: number): number
	local own = made[killer] or 0
	made[killer] = own + gold
	local line = own * Tune.BEHIND
	local mates = 0
	for _, player in fighters do
		if player ~= killer and made[player] < line then
			mates += 1
		end
	end
	if mates == 0 then return gold end
	carried += gold * Tune.GOLD[math.min(mates, #Tune.GOLD)]
	-- The spare is for a sum of parts that falls a hair short of the whole coin it is.
	local shared = math.min(math.floor(carried + 1e-6), gold)
	if shared <= 0 then return gold end
	carried = math.max(carried - shared, 0)
	made[killer] = own + gold - shared

	local each = shared // mates
	local odd = shared % mates
	local index = 0
	for _, player in fighters do
		if player == killer or made[player] >= line then continue end
		-- The odd coins go round, on from whoever had the last one.
		local part = if (index - turn) % mates < odd then each + 1 else each
		index += 1
		if part <= 0 then continue end
		owed[player] = (owed[player] or 0) + part
		made[player] += part
	end
	turn = (turn + odd) % mates

	return gold - shared
end

-- What `player` is owed off teammates' kills since they were last paid, taken off the books.
function squadShare.Take(player: Player): number
	local gold = owed[player]
	if not gold then return 0 end
	owed[player] = nil
	return gold
end

-- `player` left: no part in anything from now, not at the next count.
function squadShare.Forget(player: Player)
	foughtAt[player] = nil
	seenAt[player] = nil
	owed[player] = nil
	made[player] = nil
	local index = table.find(fighters, player)
	if index then table.remove(fighters, index) end
end

-- The run is over: nothing owed, nobody in the fight.
function squadShare.Clear()
	table.clear(foughtAt)
	table.clear(seenAt)
	table.clear(owed)
	table.clear(made)
	squadShare.Open()
	carried, turn = 0, 0
end

return squadShare
