-- The Fossil Plate's bone shield (TricksCore.TRICKS.BoneShield): a plate grown over the back takes the next blow whole
-- and bursts into shards round its wearer; another grows a while after.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local SHIELD = TricksCore.TRICKS.BoneShield

local Tune = table.freeze({
	-- The shards shove what they leave standing this far.
	SHOVE = 5,
	-- The chest over the root, where the shards burst from, and the root over the feet.
	CHEST = 0.5,
	ROOT_HEIGHT = 3,
})

type TState = { IsUp: boolean, GrowAt: number }

local BoneShield = {}

local states: { [Player]: TState } = {}

function BoneShield.Begin(wearer: Types.TWearer, now: number)
	local state = { IsUp = false, GrowAt = now + SHIELD.FIRST_GROW }
	states[wearer.Player] = state
	Shared.Charged(wearer.Player, "BoneShield", SHIELD.FIRST_GROW)
end

-- A plate still up goes with its wearer: every client lets its bubble go.
function BoneShield.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	states[wearer.Player] = nil
	if state and state.IsUp then Shared.Fire(wearer, TricksCore.FIRED.ShieldGone, wearer.Root.Position) end
end

-- One grows now if none is up (a whole Tyrant set's stomp).
function BoneShield.Grow(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	if state and not state.IsUp then state.GrowAt = now end
end

function BoneShield.Step(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	if not state or state.IsUp or now < state.GrowAt then return end
	state.IsUp = true
	Shared.Fire(wearer, TricksCore.FIRED.ShieldGrown, wearer.Root.Position)
	Shared.Charged(wearer.Player, "BoneShield", 0)
end

function BoneShield.Guard(wearer: Types.TWearer, amount: number, from: Vector3?, now: number): number
	local state = states[wearer.Player]
	if not state or not state.IsUp then return amount end

	state.IsUp = false
	state.GrowAt = now + SHIELD.GROW
	local chest = wearer.Root.Position + Vector3.yAxis * Tune.CHEST
	local feet = wearer.Root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT
	Shared.Strike(wearer, feet, SHIELD.RADIUS, SHIELD.GUN_SECONDS, Tune.SHOVE)
	-- Where the blow came from, so the plate breaks on that side.
	Shared.Fire(wearer, TricksCore.FIRED.ShieldBurst, if from then Vector3.new(from.X, chest.Y, from.Z) else chest)
	Shared.Charged(wearer.Player, "BoneShield", SHIELD.GROW)
	return 0
end

return BoneShield
