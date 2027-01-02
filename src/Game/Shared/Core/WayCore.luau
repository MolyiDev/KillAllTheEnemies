-- What keeps the way to each boss short, whoever plays: a squad behind the pace has smaller waves, each body worth as much
-- more, and to the first boss the next wave comes while the last few of the one before still stand. Pure, for RoundService
-- and tools/lune/deepway.luau (Balance.md section 9, "Shorter waves").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)

local WayCore = {}

-- A run goes no slower than this to each boss (game seconds of its way; LATER_WAY_SECONDS past the last): past it the waves
-- come smaller. With the deep waves there is no limit past the last giant: those are meant to end the run. And no wave is
-- let grow past WAVE_SECONDS.
local WAY_SECONDS = table.freeze({ 360, 700, 900 })
local LATER_WAY_SECONDS = 1000
local DEEP_WAY_SECONDS = table.freeze({ 360, 900, 1000, 1000, 1000 })
local WAVE_SECONDS = 75
local LEAST_SHARE = 0.3
-- A wave is never cut under this many bodies: a handful on the whole map reads as a wave that failed to come.
local LEAST_BODIES = 10
-- A boss comes as his wave opens, with this share of its bodies, each worth as much more.
WayCore.BOSS_WAVE_SHARE = 0.5
-- To the first boss's wave, the next one's countdown starts with this share of the newest wave left to kill.
WayCore.EARLY_SHARE = 0.25

type TLine = { Round: number, Seconds: number }
-- What a whole wave takes the model's player alone, in straight lines between these: what a squad's own waves are set
-- against. To wave 20 tools/lune/run.luau's; past it deep.luau's, who buys relics, cards and weapon levels, with DeepCore's
-- tougher bodies (DEEP=1) and without: the median of eight runs, DEEP_WHOLE=1 WAVES=1 SKIP=0 PACE=1. Measure again after
-- changing a wave's health or its bodies. The steps down are the gun steps.
local OPENING: { TLine } = table.freeze({
	table.freeze({ Round = 1, Seconds = 5 }),
	table.freeze({ Round = 3, Seconds = 10 }),
	table.freeze({ Round = 4, Seconds = 6.5 }),
	table.freeze({ Round = 10, Seconds = 18 }),
	table.freeze({ Round = 11, Seconds = 10.5 }),
	table.freeze({ Round = 16, Seconds = 22 }),
	table.freeze({ Round = 17, Seconds = 11 }),
	table.freeze({ Round = 20, Seconds = 12.5 }),
})
local DEEP: { TLine } = table.freeze({
	table.freeze({ Round = 21, Seconds = 7.5 }),
	table.freeze({ Round = 25, Seconds = 15.5 }),
	table.freeze({ Round = 30, Seconds = 22.5 }),
	table.freeze({ Round = 40, Seconds = 28.5 }),
	table.freeze({ Round = 41, Seconds = 29 }),
	table.freeze({ Round = 50, Seconds = 37.5 }),
	table.freeze({ Round = 60, Seconds = 44 }),
	table.freeze({ Round = 61, Seconds = 44.5 }),
	table.freeze({ Round = 80, Seconds = 52 }),
	table.freeze({ Round = 81, Seconds = 60 }),
	table.freeze({ Round = 90, Seconds = 70 }),
	table.freeze({ Round = 101, Seconds = 73 }),
	table.freeze({ Round = 110, Seconds = 121 }),
	table.freeze({ Round = 120, Seconds = 249 }),
})
local PLAIN: { TLine } = table.freeze({
	table.freeze({ Round = 21, Seconds = 11 }),
	table.freeze({ Round = 25, Seconds = 11.5 }),
	table.freeze({ Round = 35, Seconds = 16.5 }),
	table.freeze({ Round = 40, Seconds = 18.5 }),
	table.freeze({ Round = 60, Seconds = 23 }),
	table.freeze({ Round = 80, Seconds = 26 }),
	table.freeze({ Round = 100, Seconds = 28.5 }),
	table.freeze({ Round = 120, Seconds = 31.5 }),
})

local function onLines(lines: { TLine }, round: number): number
	local index = 2
	while index < #lines and round > lines[index].Round do
		index += 1
	end
	local from, to = lines[index - 1], lines[index]
	local along = (round - from.Round) / (to.Round - from.Round)
	return math.max(from.Seconds + (to.Seconds - from.Seconds) * along, 1)
end

-- (bodies, health) times a wave's own: the surge after a stay, which only a run with the deep waves (`isDeep`) has.
function WayCore.Surge(round: number, isDeep: boolean): (number, number)
	if not isDeep then return 1, 1 end
	return DeepCore.Surge(round)
end

-- What wave `round` takes the model's player alone with its own number of bodies, its countdown apart.
function WayCore.ModelSeconds(round: number, isDeep: boolean): number
	if round <= DeepCore.BossWave(1) then return onLines(OPENING, round) end
	local _, surge = WayCore.Surge(round, isDeep)
	return onLines(if isDeep then DEEP else PLAIN, round) * surge
end

export type TWave = {
	Round: number,
	-- Its bodies, whole.
	Size: number,
	-- The boss the run is on its way to, and the game seconds of waves on that way so far.
	BossNumber: number,
	Seconds: number,
	-- How many times the model's seconds this squad's waves have lately taken.
	Pace: number,
	IsDeep: boolean,
}

-- The share of a wave's bodies that come: all of them (and the surge's) for who keeps the pace, less for who is behind it.
function WayCore.WaveShare(wave: TWave): number
	local round, pace, isDeep = wave.Round, wave.Pace, wave.IsDeep
	local surge = WayCore.Surge(round, isDeep)
	local share = math.min(WAVE_SECONDS / (pace * WayCore.ModelSeconds(round, isDeep)), surge)
	local limit = if isDeep
		then DEEP_WAY_SECONDS[wave.BossNumber]
		else WAY_SECONDS[wave.BossNumber] or LATER_WAY_SECONDS
	local bossRound = DeepCore.BossWave(wave.BossNumber)
	if limit and round <= bossRound then
		local fighting = 0
		for at = round, bossRound do
			fighting += pace * WayCore.ModelSeconds(at, isDeep) * WayCore.Surge(at, isDeep)
		end
		local left = limit - wave.Seconds - RoundCore.PREPARE_SECONDS * (bossRound - round + 1)
		share = math.min(share, left / fighting * surge)
	end

	return math.clamp(share, math.min(math.max(LEAST_SHARE, LEAST_BODIES / wave.Size), surge), surge)
end

-- Whether the countdown after wave `round` starts with `left` bodies still to kill, the newest wave having brought `size`.
function WayCore.OpensNext(round: number, left: number, size: number): boolean
	return round < DeepCore.BossWave(1) and left <= size * WayCore.EARLY_SHARE
end

return WayCore
