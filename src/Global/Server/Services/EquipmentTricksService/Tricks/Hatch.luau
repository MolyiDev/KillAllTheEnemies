-- The Egg Sac (TricksCore.TRICKS.Hatch): the wearer's kills fill it, and full, with a monster near, it hatches: a few
-- spiderlings that each run at a body no other is on, hold on to it and bite it in time, go to the next as it falls,
-- and burst at the end of their lives. They are no enemies: here one is a place, a body and two clocks, and every
-- client runs and draws it by the word it is told (Shared.Fire). The sac fills again once all are gone. Its kills are
-- kept between the wearer's lives, and let go with the run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local HATCH = TricksCore.TRICKS.Hatch
local FIRED = TricksCore.FIRED

local Tune = table.freeze({
	ROOT_HEIGHT = 3,
	-- With nothing to hunt one looks again this often, and so does a full sac with nothing to hatch for.
	LOOK_EVERY = 0.3,
	-- Where it holds on to a body: this high of its chest at the most, and this much of its half width out, on the side
	-- it came from (one at the wearer's height, on the back of nothing).
	HOLD_HIGH = 3.4,
	HOLD_OUT = 0.85,
	-- A body whose shape is not known.
	CHEST = 2.6,
	HALF = 1,
})

-- One hatchling: when it is born, where it is, the body it hunts (nil: none), when it is on it, its next bite, when it
-- looks for another, when it swells and when it bursts (nil: not swelling).
type THatchling = {
	Which: number,
	BornAt: number,
	IsBorn: boolean,
	At: Vector3,
	Target: any,
	OnAt: number,
	BiteAt: number,
	LookAt: number,
	BurstsAt: number?,
	IsStaying: boolean,
}

-- The kills toward the next hatching, the share of them last told, when a full sac looks for a monster again, and the
-- young out.
type TState = { Kills: number, Told: number, LookAt: number, Brood: { THatchling } }

local Hatch = {}

local states: { [Player]: TState } = {}

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = { Kills = 0, Told = -1, LookAt = 0, Brood = {} }
		states[player] = state
	end
	return state
end

-- Everybody hears how full the sac is, a step at a time.
local function tell(wearer: Types.TWearer, state: TState)
	local fill = math.floor(state.Kills / HATCH.KILLS * HATCH.FILL_STEPS) / HATCH.FILL_STEPS
	if fill == state.Told then return end
	state.Told = fill
	Shared.Fire(wearer, FIRED.SacFill, Vector3.new(fill, 0, 0))
end

local function feetOf(wearer: Types.TWearer): Vector3
	return wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
end

function Hatch.Begin(wearer: Types.TWearer, _now: number)
	local state = stateOf(wearer.Player)
	state.Told = -1
	tell(wearer, state)
end

-- The hatchlings go with their wearer. One still standing has left where tricks play, or taken the sac off: drawn full
-- again.
function Hatch.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if state and #state.Brood > 0 then
		table.clear(state.Brood)
		Shared.Fire(wearer, FIRED.HatchlingsGone, Vector3.zero)
	end
	local field = Shared.Field
	if field and field.Standing(wearer.Player) then Shared.Fire(wearer, FIRED.SacFill, Vector3.new(-1, 0, 0)) end
end

function Hatch.Forget(player: Player)
	states[player] = nil
end

function Hatch.Killed(wearer: Types.TWearer, _at: Vector3, isOwn: boolean, _now: number)
	if not isOwn then return end
	local state = stateOf(wearer.Player)
	-- What its own young kill never fills it: they are its wearer's blows.
	if #state.Brood > 0 then return end
	state.Kills = math.min(state.Kills + 1, HATCH.KILLS)
end

-- The console's: full, so it hatches at the next step with a monster near.
function Hatch.Force(wearer: Types.TWearer)
	stateOf(wearer.Player).Kills = HATCH.KILLS
end

local function hatch(wearer: Types.TWearer, state: TState, now: number)
	state.Kills = 0
	-- The hatching says it is empty.
	state.Told = 0
	for which = 1, HATCH.COUNT do
		local bornAt = now + HATCH.WINDUP + (which - 1) * HATCH.EGG_EVERY
		state.Brood[which] = {
			Which = which,
			BornAt = bornAt,
			IsBorn = false,
			At = Vector3.zero,
			Target = nil,
			OnAt = 0,
			BiteAt = 0,
			LookAt = 0,
			BurstsAt = nil,
			IsStaying = false,
		}
	end
	Shared.Fire(wearer, FIRED.SacHatch, wearer.Root.Position)
end

-- The nearest body to `one` that no other of its brood is on, else one they share: it runs at it. None: it stays by its
-- wearer.
local function hunt(wearer: Types.TWearer, state: TState, one: THatchling, field: Types.TField, now: number)
	local home = feetOf(wearer)
	if (one.At - home).Magnitude > HATCH.LEASH then one.At = home end
	local taken = {}
	for _, other in state.Brood do
		if other ~= one and other.Target ~= nil then taken[other.Target] = true end
	end

	local target, feet, aim = field.Nearest(one.At, HATCH.HUNT, taken)
	if target == nil then
		target, feet, aim = field.Nearest(one.At, HATCH.HUNT)
	end
	if target == nil or not feet then
		one.Target = nil
		one.At = home
		one.LookAt = now + Tune.LOOK_EVERY
		if one.IsStaying then return end
		one.IsStaying = true
		Shared.Fire(wearer, FIRED.HatchlingStays + one.Which - 1, home)
		return
	end

	local away = Vector3.new(one.At.X - feet.X, 0, one.At.Z - feet.Z)
	local out = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	local hold = out * (if aim then aim.z else Tune.HALF) * Tune.HOLD_OUT
		+ Vector3.yAxis * math.min(if aim then aim.x else Tune.CHEST, Tune.HOLD_HIGH)
	one.Target = target
	one.IsStaying = false
	one.OnAt = now + TricksCore.LeapSeconds(away.Magnitude)
	one.BiteAt = one.OnAt
	Shared.Fire(wearer, FIRED.HatchlingRuns + one.Which - 1, hold, nil, field.IdOf(target))
end

-- One step of a hatchling; true once it is gone.
local function step(wearer: Types.TWearer, state: TState, one: THatchling, field: Types.TField, now: number): boolean
	if now < one.BornAt then return false end
	if not one.IsBorn then
		one.IsBorn = true
		one.At = feetOf(wearer)
		hunt(wearer, state, one, field, now)
		return false
	end

	local feet = if one.Target ~= nil then field.FeetOf(one.Target) else nil
	-- Once on its body it is where that is; until then, where it set out from.
	if feet and now >= one.OnAt then one.At = feet end
	if one.BurstsAt then
		if now < one.BurstsAt then return false end
		Shared.Strike(wearer, one.At, HATCH.RADIUS, HATCH.GUN_SECONDS, 0)
		return true
	end
	if now >= one.BornAt + HATCH.LIFE then
		one.BurstsAt = now + HATCH.POP
		Shared.Fire(wearer, FIRED.HatchlingPops + one.Which - 1, Vector3.zero)
		return false
	end

	if feet then
		if now < one.BiteAt then return false end
		one.BiteAt = math.max(one.BiteAt + HATCH.BITE_EVERY, now)
		local damage = field.GunDamage(wearer.Player) * HATCH.BITE_GUN_SECONDS
		if damage > 0 then field.StrikeOne(wearer, one.Target, damage) end
	elseif one.Target ~= nil or now >= one.LookAt then
		hunt(wearer, state, one, field, now)
	end
	return false
end

function Hatch.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end
	local brood = state.Brood
	if #brood > 0 then
		-- One's burst can end the wearer's run of tricks (a kill that ends the match), and so the brood: read again
		-- each time.
		for index = #brood, 1, -1 do
			local one = brood[index]
			if one and step(wearer, state, one, field, now) then table.remove(brood, index) end
		end
		return
	end

	tell(wearer, state)
	if state.Kills < HATCH.KILLS or now < state.LookAt or not field.CanAct(wearer.Player) then return end
	state.LookAt = now + Tune.LOOK_EVERY
	if field.Nearest(feetOf(wearer), HATCH.HUNT) ~= nil then hatch(wearer, state, now) end
end

return Hatch
