-- The run's way to its bosses as RoundService plays it (WayCore), for run.luau and deep.luau: the boss as every twentieth wave
-- opens, with half its bodies, the waves of a slow player smaller for the same Gold, the next countdown begun on the last few of a wave, and
-- with DEEP=1, on a map that has it, what each stay makes of the waves and their Gems (DeepCore). Keep in step with
-- RoundService's sizeForPace.
return function(H, map: string)
	local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
	local WayCore = H.require("ReplicatedStorage/Shared/Core/WayCore")
	local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
	local env = require("@lune/process").env
	local isOn = env.DEEP == "1"
	assert(not isOn or DeepCore.HasMap(map), `DEEP=1 needs a map that has it, not {map}`)
	DeepCore.Forced = isOn
	-- DEEP_WHOLE=1: every wave whole, whatever the pace, and none begun early: what WayCore's lines are measured on, and what
	-- TIME=0 (run.luau's) asks for.
	local isWhole = env.DEEP_WHOLE == "1" or env.TIME == "0"
	-- RoundService's Tune.
	local PACE_FROM, PACE_KEPT = 4, 0.65

	local way = { Share = 1 }
	local took, model = 0, 0
	-- The seconds of the last wave's end its next countdown ran beside.
	local early = 0

	-- The bodies of `round`'s wave that come of `count`, `seconds` into the way to boss `number`.
	function way.Size(round: number, count: number, number: number, seconds: number): number
		if isWhole then return count end
		local share = WayCore.Surge(round, isOn)
		if model > 0 then
			local pace = math.max(took / model, 0.1)
			share = WayCore.WaveShare({
				Round = round,
				Size = count,
				BossNumber = number,
				Seconds = seconds,
				Pace = pace,
				IsDeep = isOn,
			})
		end
		if way.IsBossWave(round, number) then
			share *= WayCore.BOSS_WAVE_SHARE
		end
		local size = math.max(math.floor(count * share + 0.5), 1)
		way.Share = size / count
		return size
	end

	-- What is left of `countdown` once the last wave's end has run beside it.
	function way.Countdown(countdown: number): number
		return math.max(countdown - early, 0)
	end

	-- The wave took `fight` seconds, its countdown apart; `isBoss`: his was in it.
	function way.Took(round: number, fight: number, isBoss: boolean)
		-- What was still standing of the wave before once its countdown was out is fought in this one's time.
		local left = math.max(early - RoundCore.PREPARE_SECONDS, 0)
		early = if not isWhole and WayCore.OpensNext(round, 0, 1) then fight * WayCore.EARLY_SHARE else 0
		if round < PACE_FROM or isBoss then return end
		took = took * PACE_KEPT + left + fight - early
		model = model * PACE_KEPT + WayCore.ModelSeconds(round, isOn) * way.Share
	end

	-- (health, damage) of its bodies and what its Gems are, times what they would be.
	function way.Scales(round: number): (number, number, number)
		if not isOn then return 1, 1, 1 end
		local health, damage = DeepCore.WaveScales(round)
		return health, damage, DeepCore.GemsScale(round)
	end

	-- Whether boss `number` comes in `round`, and past the last of them never.
	function way.IsBossWave(round: number, number: number): boolean
		return round == DeepCore.BossWave(number)
	end

	return way
end
