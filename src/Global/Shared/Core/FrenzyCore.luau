-- Frenzy as both sides keep it (PlanAbilities.md, Minotaur): a huge leap its caster grows through, a landing that
-- breaks the floor, and the frenzy after it. The server lands and times it on these numbers
-- (AbilityService/Kinds/Frenzy); the caster's own client flies the leap and every client draws it
-- (AbilityController/Kinds/Frenzy). No engine object at load.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local FrenzyCore = {}

FrenzyCore.Tune = table.freeze({
	-- The leap's top is APEX_SHARE of its length over its ends, never under APEX_MIN nor over APEX_MOST; a leap is
	-- never shorter than LEAP_MIN (pressed at the feet, it goes up and comes down ahead).
	APEX_SHARE = 0.3,
	APEX_MIN = 10,
	APEX_MOST = 17,
	LEAP_MIN = 6,
	-- In the air the landing can be steered STEER studs a second.
	STEER = 16,
	-- The body grows from GROW_FROM of the flight to GROW_TO of it, and shrinks back in SHRINK_SECONDS at the end.
	GROW_FROM = 0.12,
	GROW_TO = 0.92,
	SHRINK_SECONDS = 0.7,
	-- The landing: dealt GRACE past its drawn radius on the caster's floor (HEIGHT); survivors shoved SHOVE studs out
	-- of it and thrown up at TOSS studs a second.
	GRACE = 1.5,
	HEIGHT = 9,
	SHOVE = 12,
	TOSS = 44,
})
local Tune = FrenzyCore.Tune

-- How high over its ends a leap `distance` long goes.
function FrenzyCore.Apex(distance: number): number
	return math.clamp(distance * Tune.APEX_SHARE, Tune.APEX_MIN, Tune.APEX_MOST)
end

-- A leap's height over the line between its ends at `share` of its flight (0 to 1).
function FrenzyCore.Rise(share: number, apex: number): number
	return 4 * apex * share * (1 - share)
end

-- How grown the body is at `share` of the flight: 0 its own size, 1 the frenzy's.
function FrenzyCore.Growth(share: number): number
	local t = math.clamp((share - Tune.GROW_FROM) / (Tune.GROW_TO - Tune.GROW_FROM), 0, 1)
	return t * t * (3 - 2 * t)
end

-- The body's size at `growth`, times its own.
function FrenzyCore.Size(ability: TData.TAbility, growth: number): number
	return 1 + ((ability.Size or 1) - 1) * growth
end

return FrenzyCore
