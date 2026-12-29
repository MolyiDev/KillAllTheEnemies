-- The run's pacing, a player at a time (RoundService): how hard the fight is on them now (intensity, from the blows
-- they take, how near the crowd stands and a fall), and where their fight is in the cycle of build-up, peak and rest.
-- It changes what comes at a player and when, never what a body does: the wave pours slower round a player resting,
-- faster and in a surge round one the crowd has stopped troubling, and the last of a player's health holds more than it
-- shows. Never what a player has spent: only how they play. Tuned by the run's difficulty (Normal gives the most room,
-- Hell none). tools/lune/swarm.luau's DIRECTOR=1 runs it on a player with health.
local crowdTactics = require(script.Parent.crowdTactics)

local director = {}

export type TDirectorTune = {
	-- Intensity at which a build-up has peaked, the seconds the peak holds, then the rest's seconds and how fast the
	-- wave pours round a player resting (a share of its rate).
	PeakAt: number,
	PeakSeconds: number,
	RestSeconds: number,
	RestPour: number,
	-- A build-up under CalmBelow for CalmSeconds is a player the crowd is not troubling: the wave pours CalmPour times
	-- as fast round them, and after SurgeAfter seconds of it SurgeCount bodies climb out round them at once.
	CalmBelow: number,
	CalmSeconds: number,
	CalmPour: number,
	SurgeAfter: number,
	SurgeCount: number,
	-- What a blow takes below MercyBelow of a player's health counts MercyShare (the last of the bar holds more than it
	-- shows, as Doom's and Assassin's Creed's do): 1 for none.
	MercyBelow: number,
	MercyShare: number,
}

export type TPlayer = {
	Intensity: number,
	Phase: string,
	-- Game clock the peak or the rest ends at.
	PhaseUntil: number,
	-- Seconds the build-up has stayed calm, and the game clock the last surge came at.
	Calm: number,
	SurgedAt: number,
}

director.Tune = table.freeze({
	-- A blow adds HURT_WEIGHT times the share of the player's health it took, a fall FALL_INTENSITY.
	HURT_WEIGHT = 2.2,
	FALL_INTENSITY = 1.6,
	-- Bodies within NEAR_STUDS add up to NEAR_WEIGHT a second, all of it from NEAR_FULL bodies: under FADE, so a crowd
	-- that lands nothing only holds the intensity up; the blows make the peaks.
	NEAR_STUDS = 12,
	NEAR_FULL = 10,
	NEAR_WEIGHT = 0.06,
	-- Intensity fades this much a second, and never passes MAX.
	FADE = 0.16,
	MAX = 2,
	-- A rest still this intense at its end goes on, to at most this many times its seconds.
	REST_EASE_SHARE = 0.6,
	REST_LONGEST = 1.5,
	-- Seconds at least between two surges round a player.
	SURGE_GAP = 20,
})

local Tune = director.Tune

director.Phases = table.freeze({ Build = "Build", Peak = "Peak", Rest = "Rest" })
local Phases = director.Phases

-- By the run's difficulty (MapsCore.DIFFICULTIES): Normal rests long and often and keeps a deep mercy, Hell barely
-- rests, surges big and has none. Every difficulty still downs a player who keeps being hit.
director.ByDifficulty = table.freeze({
	Normal = table.freeze({
		PeakAt = 0.9,
		PeakSeconds = 3,
		RestSeconds = 7,
		RestPour = 0.25,
		CalmBelow = 0.25,
		CalmSeconds = 4,
		CalmPour = 1.5,
		SurgeAfter = 9,
		SurgeCount = 10,
		MercyBelow = 0.35,
		MercyShare = 0.5,
	}),
	Hard = table.freeze({
		PeakAt = 1.1,
		PeakSeconds = 4,
		RestSeconds = 5,
		RestPour = 0.4,
		CalmBelow = 0.3,
		CalmSeconds = 3.5,
		CalmPour = 1.6,
		SurgeAfter = 8,
		SurgeCount = 14,
		MercyBelow = 0.3,
		MercyShare = 0.65,
	}),
	Nightmare = table.freeze({
		PeakAt = 1.3,
		PeakSeconds = 5,
		RestSeconds = 4,
		RestPour = 0.55,
		CalmBelow = 0.35,
		CalmSeconds = 3,
		CalmPour = 1.8,
		SurgeAfter = 7,
		SurgeCount = 18,
		MercyBelow = 0.25,
		MercyShare = 0.8,
	}),
	Hell = table.freeze({
		PeakAt = 1.6,
		PeakSeconds = 6,
		RestSeconds = 2.5,
		RestPour = 0.75,
		CalmBelow = 0.4,
		CalmSeconds = 2.5,
		CalmPour = 2,
		SurgeAfter = 6,
		SurgeCount = 24,
		MercyBelow = 0,
		MercyShare = 1,
	}),
})

-- MapsCore's difficulties from the easiest on.
local ORDER = table.freeze({ "Normal", "Hard", "Nightmare", "Hell" })

-- The difficulty `steps` over `difficulty`, the hardest at most: what a stay after a boss makes of a run's (DeepCore).
function director.Raised(difficulty: string, steps: number): string
	local at = table.find(ORDER, difficulty)
	return if at and steps > 0 then ORDER[math.min(at + steps, #ORDER)] else difficulty
end

-- How the crowd round a player hunts in each phase (crowdTactics): the run's own; resting, the difficulty under it,
-- and on Normal none of it (it still walks in and swings, it only stops reading their run): the relief a rest gives
-- at the cap, where the wave has no room to pour slower; and round a player the crowd is not troubling (a calm
-- build-up), the difficulty over it, so it starts cutting them off.
local NO_TACTICS: crowdTactics.TTactics = table.freeze({
	SwingTimed = 0,
	SwingReach = 0,
	Lookahead = 0,
	AimAhead = 0,
	Cover = 0,
	EarlyWindupFrom = math.huge,
	ChargeLeadDeg = 0,
})
local EASED = table.freeze({
	Normal = NO_TACTICS,
	Hard = crowdTactics.Normal,
	Nightmare = crowdTactics.Hard,
	Hell = crowdTactics.Nightmare,
})
local SHARPENED = table.freeze({
	Normal = crowdTactics.Hard,
	Hard = crowdTactics.Nightmare,
	Nightmare = crowdTactics.Hell,
	Hell = crowdTactics.Hell,
})

function director.TacticsOf(player: TPlayer, tune: TDirectorTune, difficulty: string): crowdTactics.TTactics
	if player.Phase == Phases.Rest then return EASED[difficulty] or NO_TACTICS end
	if player.Phase == Phases.Build and player.Calm >= tune.CalmSeconds then
		return SHARPENED[difficulty] or crowdTactics.Hard
	end

	return crowdTactics[difficulty] or crowdTactics.Normal
end

function director.NewPlayer(): TPlayer
	return { Intensity = 0, Phase = Phases.Build, PhaseUntil = 0, Calm = 0, SurgedAt = -math.huge }
end

-- A blow that took `share` of the player's health.
function director.Hurt(player: TPlayer, share: number)
	player.Intensity = math.min(player.Intensity + share * Tune.HURT_WEIGHT, Tune.MAX)
end

-- The player went down.
function director.Fell(player: TPlayer)
	player.Intensity = math.min(player.Intensity + Tune.FALL_INTENSITY, Tune.MAX)
end

-- `dt` seconds on, at game clock `now`, with `near` bodies within NEAR_STUDS: the intensity, then the phase. Returns
-- true when a surge should come round the player now.
function director.Step(player: TPlayer, tune: TDirectorTune, dt: number, now: number, near: number): boolean
	local crowd = math.min(near / Tune.NEAR_FULL, 1) * Tune.NEAR_WEIGHT
	player.Intensity = math.clamp(player.Intensity + (crowd - Tune.FADE) * dt, 0, Tune.MAX)
	local intensity = player.Intensity

	if player.Phase == Phases.Peak then
		if now >= player.PhaseUntil then
			player.Phase = Phases.Rest
			player.PhaseUntil = now + tune.RestSeconds
		end
		return false
	end
	if player.Phase == Phases.Rest then
		local isEased = intensity < tune.PeakAt * Tune.REST_EASE_SHARE
		local isLong = now >= player.PhaseUntil + tune.RestSeconds * (Tune.REST_LONGEST - 1)
		if now >= player.PhaseUntil and (isEased or isLong) then
			player.Phase = Phases.Build
			player.Calm = 0
		end
		return false
	end

	if intensity >= tune.PeakAt then
		player.Phase = Phases.Peak
		player.PhaseUntil = now + tune.PeakSeconds
		player.Calm = 0
		return false
	end
	player.Calm = if intensity < tune.CalmBelow then player.Calm + dt else 0
	if player.Calm < tune.SurgeAfter or now - player.SurgedAt < Tune.SURGE_GAP then return false end
	player.Calm = 0
	player.SurgedAt = now

	return true
end

-- How fast the wave pours round the player, a share of its rate.
function director.Pour(player: TPlayer, tune: TDirectorTune): number
	if player.Phase == Phases.Rest then return tune.RestPour end
	if player.Phase == Phases.Build and player.Calm >= tune.CalmSeconds then return tune.CalmPour end
	return 1
end

-- Whether bodies may come up near the player (crowdFlow's ring): never while they rest.
function director.TakesBodiesUp(player: TPlayer): boolean
	return player.Phase ~= Phases.Rest
end

-- What is left of a blow of `amount` on a player with `current` of `max` health: the part of it that goes below
-- MercyBelow of the bar counts MercyShare.
function director.Mercy(tune: TDirectorTune, current: number, max: number, amount: number): number
	if tune.MercyShare >= 1 or max <= 0 then return amount end
	local line = max * tune.MercyBelow
	local after = current - amount
	if after >= line then return amount end
	local above = math.max(current - line, 0)

	return above + (amount - above) * tune.MercyShare
end

return table.freeze(director)
