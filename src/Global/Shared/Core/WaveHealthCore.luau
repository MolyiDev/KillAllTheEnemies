-- How much health a wave's bodies and its boss have, by the wave and the party. The arena's RoundCore plays by it (its numbers
-- are set in Balance.md section 9, with tools/lune/run.luau) and the lobby's index shows a boss by it: one place for both.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)

local WaveHealthCore = {}

-- A body's health by wave, in straight lines between these: slow until the second gun, then steeper on each gun's
-- stretch of the run, so every gun step is a jump in power that the waves then wear down until the next one. The waves
-- are the ones the steps are bought after (GunsCore.LADDER_PRICES), so move them together (Balance.md section 9).
local HEALTH = table.freeze({
	{ Round = 1, Scale = 1 },
	{ Round = 4, Scale = 1.45 },
	{ Round = 10, Scale = 3.3 },
	{ Round = 23, Scale = 12.5 },
	{ Round = 60, Scale = 64 },
})

-- How many times its wave's health a boss of the first two ways has, by wave, in straight lines between these: up to the
-- last gun's coming (GunsCore.LADDER_PRICES: about wave 17) nothing more, then enough that the first boss lasts against it;
-- past the last of these LATER_BOSS_HEALTH alone (Balance.md section 9).
local BOSS_HEALTH = table.freeze({
	{ Round = 16, Scale = 1 },
	{ Round = 20, Scale = 1.6 },
	{ Round = 40, Scale = 1.36 },
})

local Tune = table.freeze({
	-- Each extra player adds this share of a solo boss's health.
	BOSS_HEALTH_PER_EXTRA_PLAYER = 0.75,
	-- A boss has this many times more health, on top of its wave's, for every BOSS_EVERY waves past the BOSS_EVERY-th it
	-- comes in (none before it).
	LATER_BOSS_HEALTH = 1.36,
})

-- `lines` at `round`; past the last of its waves the last line goes on.
function WaveHealthCore.On(lines: { { Round: number, Scale: number } }, round: number): number
	local index = 2
	while index < #lines and round > lines[index].Round do
		index += 1
	end
	local from, to = lines[index - 1], lines[index]
	return from.Scale + (to.Scale - from.Scale) * (round - from.Round) / (to.Round - from.Round)
end

-- A body's health in `round`.
function WaveHealthCore.Of(round: number): number
	return WaveHealthCore.On(HEALTH, round)
end

-- How many times a solo boss's health a party of `playerCount` faces.
function WaveHealthCore.Party(playerCount: number): number
	return 1 + Tune.BOSS_HEALTH_PER_EXTRA_PLAYER * math.max(playerCount - 1, 0)
end

-- What a boss's summons take on `round`: the wave's and the party's.
function WaveHealthCore.Summons(round: number, playerCount: number): number
	return WaveHealthCore.Of(round) * WaveHealthCore.Party(playerCount)
end

-- What a boss come in `round` takes: its summons' scale, times BOSS_HEALTH's, and past its waves LATER_BOSS_HEALTH for
-- every BOSS_EVERY waves past the BOSS_EVERY-th. The wave's scale grows in a straight line while a player's damage grows faster (a gun step and the
-- cards), so on it alone every boss after the first would fall quicker than the one before (Balance.md section 9). By
-- the wave, not by the bosses before: a squad whose bosses come early meets more of them, never tougher ones.
function WaveHealthCore.Boss(round: number, playerCount: number): number
	local scale = WaveHealthCore.Summons(round, playerCount)
	if round <= BOSS_HEALTH[1].Round then return scale end
	if round < BOSS_HEALTH[#BOSS_HEALTH].Round then return scale * WaveHealthCore.On(BOSS_HEALTH, round) end
	return scale * Tune.LATER_BOSS_HEALTH ^ (round / MapsCore.BOSS_EVERY - 1)
end

return table.freeze(WaveHealthCore)
