-- The run after wave 20 as RoundService plays it on a map that has it (DeepCore), for run.luau and deep.luau (DEEP=1): the
-- boss on every twentieth wave whatever the clock says, in the middle of it, the waves of a slow player smaller for the same
-- Gold, and what each stay makes of the waves and their Gems. Keep in step with RoundService's sizeForPace and deepNeeded.
return function(H, map: string)
	local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
	local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
	local isOn = require("@lune/process").env.DEEP == "1"
	assert(not isOn or DeepCore.HasMap(map), `DEEP=1 needs a map that has it, not {map}`)
	DeepCore.Forced = isOn
	-- DEEP_WHOLE=1: every wave whole, whatever the pace: what DeepCore's MODEL is measured on.
	local isWhole = require("@lune/process").env.DEEP_WHOLE == "1"
	-- RoundService's Tune.
	local PACE_FROM, PACE_KEPT = 4, 0.65

	local way = { IsOn = isOn, Share = 1 }
	local took, model = 0, 0

	-- The bodies of `round`'s wave that come of `count`, `seconds` into the way to boss `number`.
	function way.Size(round: number, count: number, number: number, seconds: number): number
		if not isOn or isWhole then return count end
		local share = DeepCore.Surge(round)
		if model > 0 then
			local pace = math.max(took / model, 0.1)
			share = DeepCore.WaveShare(round, number, seconds, pace, RoundCore.PREPARE_SECONDS)
		end
		local size = math.max(math.floor(count * share + 0.5), 1)
		way.Share = size / count
		return size
	end

	-- The wave took `fight` seconds, its countdown apart; `isBoss`: his was in it.
	function way.Took(round: number, fight: number, isBoss: boolean)
		if not isOn or round < PACE_FROM or isBoss then return end
		took = took * PACE_KEPT + fight
		model = model * PACE_KEPT + DeepCore.ModelSeconds(round) * way.Share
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
