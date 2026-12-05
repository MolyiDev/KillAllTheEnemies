-- The Queen's Fangs (TricksCore.TRICKS.Bite): a body going down within the Spider Legs' reach of the wearer, by
-- anybody's blow, has its head speared off by a leg and brought to the fangs, which swallow it whole, while the fangs
-- are free (one at a time: a body going down while they eat is let be); when they shut on it, health comes back and a
-- stack of damage for a few seconds. Without the legs only a body going down right at the fangs is eaten. Their poison
-- is the piece's Marks (every hit of every weapon), laid by the weapons themselves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local BITE = TricksCore.TRICKS.Bite

local Tune = table.freeze({
	-- A body this far above or below the wearer's root is on another floor: not eaten.
	RISE = 8,
})

-- When the next may be eaten, the snaps still to land, when each stack runs out, and the damage it adds now.
type TState = {
	FreeAt: number,
	Snaps: { number },
	Stacks: { number },
	Boost: number,
}

local Bite = {}

local states: { [Player]: TState } = {}
local MOST = math.floor(BITE.MOST / BITE.STACK + 0.5)

-- Whether the wearer has the legs that bring a head to the fangs.
local function hasLegs(wearer: Types.TWearer): boolean
	return table.find(wearer.Tricks, "Impale") ~= nil
end

function Bite.Begin(wearer: Types.TWearer, now: number)
	if states[wearer.Player] then return end
	states[wearer.Player] = { FreeAt = now, Snaps = {}, Stacks = {}, Boost = 0 }
end

function Bite.End(wearer: Types.TWearer)
	local state = states[wearer.Player]
	states[wearer.Player] = nil
	local field = Shared.Field
	if state and state.Boost ~= 0 and field then field.Boost(wearer.Player, 0) end
end

-- Eaten as it goes down, so every client spears the head where the body fell (its ragdoll's, or out of its burst).
function Bite.Killed(wearer: Types.TWearer, at: Vector3, _isOwn: boolean, now: number)
	local state = states[wearer.Player]
	if not state or now < state.FreeAt then return end
	local offset = at - wearer.Root.Position
	if math.abs(offset.Y) > Tune.RISE then return end
	local legs = hasLegs(wearer)
	local reach = if legs then BITE.RADIUS else BITE.RADIUS_ALONE
	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat:Dot(flat) > reach * reach then return end

	state.FreeAt = now + (if legs then BITE.EAT else BITE.EAT_ALONE)
	table.insert(state.Snaps, now + (if legs then BITE.SNAP else BITE.SNAP_ALONE))
	Shared.Fire(wearer, TricksCore.FIRED.Bite, at)
end

function Bite.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end

	-- The fangs shut on what the legs brought: the meal lands.
	local snaps = state.Snaps
	while snaps[1] and snaps[1] <= now do
		table.remove(snaps, 1)
		field.Heal(wearer.Player, BITE.HEAL)
		if #state.Stacks >= MOST then table.remove(state.Stacks, 1) end
		table.insert(state.Stacks, now + BITE.SECONDS)
	end

	local stacks = state.Stacks
	while stacks[1] and stacks[1] <= now do
		table.remove(stacks, 1)
	end
	local boost = #stacks * BITE.STACK
	if boost == state.Boost then return end
	state.Boost = boost
	field.Boost(wearer.Player, boost)
end

return Bite
