-- The War Horn (EquipmentTricksService/Tricks): its wearer's kills fill it; full, with a monster near, it blows, the front shoving each body
-- as it gets to it, and its wearer attacks faster until its last mark is out. The kills are kept between lives and let go with the run.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HornCore = require(ReplicatedStorage.GlobalShared.Core.HornCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local CALL = TricksCore.TRICKS.WarCall
local FIRED = TricksCore.FIRED

local Tune = table.freeze({
	ROOT_HEIGHT = 3,
	-- Full, it looks for a monster this often.
	LOOK_EVERY = 0.15,
	-- The faster attacks are allowed this long past the rally: its wearer hears of the blow a trip late, so their own end is late too,
	-- and their last shots would be refused.
	RATE_LATE = 0.4,
})

-- The kills in it and the last step told; the blow on its way or the rally on: when it blew, where its front started, what it has shoved.
type TState = {
	Kills: number,
	Told: number,
	BlowAt: number?,
	Center: Vector3,
	Struck: { [any]: any },
	IsRallied: boolean,
	-- When the faster attacks are let go of, after a rally.
	RateUntil: number?,
	LookAt: number,
}

local WarCall = {}

local states: { [Player]: TState } = {}

local function stateOf(player: Player): TState
	local state = states[player]
	if not state then
		state = {
			Kills = 0,
			Told = -1,
			BlowAt = nil,
			Center = Vector3.zero,
			Struck = {},
			IsRallied = false,
			RateUntil = nil,
			LookAt = 0,
		}
		states[player] = state
	end
	return state
end

local function tell(wearer: Types.TWearer, state: TState)
	local step = math.floor(state.Kills / CALL.KILLS * CALL.FILL_STEPS)
	if step == state.Told then return end
	state.Told = step
	Shared.Fire(wearer, FIRED.HornFill, Vector3.new(step / CALL.FILL_STEPS, 0, 0))
end

function WarCall.Begin(wearer: Types.TWearer, _now: number)
	local state = stateOf(wearer.Player)
	state.Told = -1
	tell(wearer, state)
end

function WarCall.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if not state then return end
	if (state.IsRallied or state.RateUntil) and Shared.Field then Shared.Field.Rate(wearer.Player, 0) end
	state.BlowAt, state.IsRallied, state.RateUntil = nil, false, nil
	Shared.Fire(wearer, FIRED.HornFill, Vector3.new(-1, 0, 0))
end

function WarCall.Forget(player: Player)
	states[player] = nil
end

function WarCall.Killed(wearer: Types.TWearer, _at: Vector3, isOwn: boolean, _now: number)
	local state = stateOf(wearer.Player)
	if not isOwn or state.BlowAt then return end
	state.Kills = math.min(state.Kills + 1, CALL.KILLS)
end

-- The console's: full now.
function WarCall.Force(wearer: Types.TWearer, _now: number)
	local state = stateOf(wearer.Player)
	if not state.BlowAt then state.Kills = CALL.KILLS end
end

local function feetOf(wearer: Types.TWearer): Vector3
	return wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
end

-- The blow on its way (`since` under 0), its front running, then the rally to its end.
local function run(wearer: Types.TWearer, state: TState, since: number, now: number)
	local field = Shared.Field
	if since < 0 then return end
	if not state.IsRallied then
		state.IsRallied, state.RateUntil = true, nil
		state.Center = feetOf(wearer)
		field.Rate(wearer.Player, CALL.RATE)
	end
	-- The server's front runs the grace ahead of the one drawn, and past its reach.
	if since * CALL.SPEED < CALL.RADIUS + 6 then
		field.Wave(
			wearer,
			state.Center,
			HornCore.FrontAt(since) + TricksCore.GRACE,
			HornCore.ShoveAt,
			CALL.HOP,
			state.Struck
		)
	end
	if since < CALL.SECONDS then return end

	state.RateUntil = now + Tune.RATE_LATE
	table.clear(state.Struck)
	state.BlowAt, state.IsRallied, state.Kills = nil, false, 0
	tell(wearer, state)
end

function WarCall.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end
	if state.RateUntil and now >= state.RateUntil then
		state.RateUntil = nil
		field.Rate(wearer.Player, 0)
	end
	if state.BlowAt then
		run(wearer, state, now - state.BlowAt, now)
		return
	end

	tell(wearer, state)
	if state.Kills < CALL.KILLS or now < state.LookAt or not field.CanAct(wearer.Player) then return end
	state.LookAt = now + Tune.LOOK_EVERY
	if field.Crowd(feetOf(wearer), CALL.NEAR) < 1 then return end
	state.BlowAt = now + CALL.WINDUP
	Shared.Fire(wearer, FIRED.HornBlow, wearer.Root.Position)
end

return WarCall
