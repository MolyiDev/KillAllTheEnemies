-- The Rex Legs' stomp (TricksCore.TRICKS.Stomp): landing after a jump shakes the floor round its wearer. The client says
-- it landed (Tricks.Landed) and draws its own stomp at once; its word is the moment, checked against this side's own
-- look at the floor under the body each frame (the field's sight: the arena's floor, or the range's).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local ClientNetworkTricks = Network.Client.Tricks

local STOMP = TricksCore.TRICKS.Stomp

local Tune = table.freeze({
	-- An R6 root's middle over its feet, and how far under them the floor still counts as stood on.
	ROOT_HEIGHT = 3,
	FLOOR_SLACK = 0.9,
	-- The stomp lands on the floor found this far under the root (this side may still see the body over it).
	FLOOR_LOOK = 12,
	-- The client's word is taken this long after this side saw the body land, for a word slower than the body.
	LANDED_WINDOW = 0.8,
	-- Air time this side may count short of the client's (it looks once a frame, a beat behind).
	AIR_TOLERANCE = 0.6,
	-- A stomp is taken this much early against its recharge: the client counts it on its own clock.
	RECHARGE_TOLERANCE = 0.9,
})

local STOOD_ON = -Vector3.yAxis * (Tune.ROOT_HEIGHT + Tune.FLOOR_SLACK)
local FLOOR_LOOK = -Vector3.yAxis * Tune.FLOOR_LOOK

-- When the body last left the floor and landed, as this side saw it, and how long it was up.
type TState = { ReadyAt: number, IsAirborne: boolean, LeftAt: number, LandedAt: number, AirSeconds: number }

local Stomp = {}

local states: { [Player]: TState } = {}

function Stomp.Begin(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	if not state then
		state = { ReadyAt = now, IsAirborne = false, LeftAt = now, LandedAt = -math.huge, AirSeconds = 0 }
		states[wearer.Player] = state
	end
	state.IsAirborne = false
	Shared.Charged(wearer.Player, "Stomp", state.ReadyAt - now)
end

function Stomp.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	if state then state.IsAirborne = false end
end

function Stomp.Forget(player: Player)
	states[player] = nil
end

function Stomp.Step(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	local field = Shared.Field
	if not state or not field then return end
	local isAirborne = field.Sight(wearer.Root.Position, STOOD_ON) == nil
	if isAirborne == state.IsAirborne then return end
	state.IsAirborne = isAirborne
	if isAirborne then
		state.LeftAt = now
	else
		state.LandedAt = now
		state.AirSeconds = now - state.LeftAt
	end
end

-- The stomp, on the floor under the wearer: the client's word outruns the body's replication (0.18 s in Studio), so
-- this side may still see it in the air, and the match's blow reaches only bodies near its floor. Everybody draws it,
-- all but the wearer when `isExceptWearer` (its client drew its own).
local function stomp(wearer: Types.TWearer, state: TState, field: Types.TField, now: number, isExceptWearer: boolean)
	state.ReadyAt = now + STOMP.RECHARGE
	state.LandedAt = -math.huge
	local root = wearer.Root.Position
	local floor = field.Sight(root, FLOOR_LOOK)
	local feet = if floor then floor.Position else root - Vector3.yAxis * Tune.ROOT_HEIGHT
	Shared.Strike(wearer, feet, STOMP.RADIUS, STOMP.GUN_SECONDS, STOMP.SHOVE)
	Shared.Fire(wearer, TricksCore.FIRED.Stomp, feet, isExceptWearer)
	Shared.Charged(wearer.Player, "Stomp", STOMP.RECHARGE)
	Shared.OnStomp:Fire(wearer)
end

-- A stand-in for a landing, the console's: a stomp where the wearer stands, ready or not.
function Stomp.Force(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	local field = Shared.Field
	if not state or not field then return end
	stomp(wearer, state, field, now, false)
end

-- The guards: a wearer of a stomping piece whose body stands where tricks play and can act (no card being picked),
-- which this side saw leave the floor long enough ago (still up here, or landed just now), its stomp recharged.
ClientNetworkTricks.Landed.On(function(player: Player)
	local field = Shared.Field
	if not field or field.IsPaused() then return end
	local wearer = Shared.Wearers[player]
	local state = states[player]
	if not wearer or not state then return end
	local characterEntity = field.Standing(player)
	if characterEntity ~= wearer.CharacterEntity or not field.CanAct(player) then return end
	local now = field.Clock()
	local airSeconds = if state.IsAirborne
		then now - state.LeftAt
		elseif now - state.LandedAt <= Tune.LANDED_WINDOW then state.AirSeconds
		else 0
	if airSeconds < STOMP.AIR * Tune.AIR_TOLERANCE then return end
	if now < state.ReadyAt - STOMP.RECHARGE * (1 - Tune.RECHARGE_TOLERANCE) then
		-- Its client drew one it should not have: tell it when the real one is.
		Shared.Charged(player, "Stomp", state.ReadyAt - now)
		return
	end
	stomp(wearer, state, field, now, true)
end)

return Stomp
