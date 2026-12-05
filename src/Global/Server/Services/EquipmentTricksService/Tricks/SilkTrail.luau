-- The Silk Boots (TricksCore.TRICKS.SilkTrail): running lays a web every few studs where the wearer passes, and a body
-- on one walks slower for a moment. Every client is told where each web lies (Tricks.Fired) and draws it exactly as
-- wide as it slows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)

local SILK = TricksCore.TRICKS.SilkTrail

local Tune = table.freeze({
	-- An R6 root's middle over its feet, and how far under them the floor still counts as stood on.
	ROOT_HEIGHT = 3,
	FLOOR_SLACK = 1.2,
	-- The floor a web lies on is looked for this far under the root.
	FLOOR_LOOK = 6,
})

local STOOD_ON = -Vector3.yAxis * (Tune.ROOT_HEIGHT + Tune.FLOOR_SLACK)
local FLOOR_LOOK = -Vector3.yAxis * Tune.FLOOR_LOOK

-- The webs laid: where (on the floor) and when each goes, oldest first; where the last was laid; when the bodies are
-- looked at next.
type TState = { Webs: { Vector3 }, Gone: { number }, Last: Vector3?, CatchAt: number }

local SilkTrail = {}

local states: { [Player]: TState } = {}

function SilkTrail.Begin(wearer: Types.TWearer, now: number)
	local state = states[wearer.Player]
	if state then
		state.Last = nil
		return
	end
	states[wearer.Player] = { Webs = {}, Gone = {}, Last = nil, CatchAt = now }
end

-- The webs laid stay and run out on their clock; they catch bodies again once their wearer stands where tricks play.
function SilkTrail.End(_wearer: Types.TWearer) end

function SilkTrail.Forget(player: Player)
	states[player] = nil
end

function SilkTrail.Step(wearer: Types.TWearer, now: number)
	local field = Shared.Field
	local state = states[wearer.Player]
	if not field or not state then return end
	local longer = 1 + EquipmentService.StatOf(wearer.Player, "Duration")

	local webs, gone = state.Webs, state.Gone
	while gone[1] and gone[1] <= now do
		table.remove(gone, 1)
		table.remove(webs, 1)
	end

	local root = wearer.Root
	local velocity = root.AssemblyLinearVelocity
	local isRunning = Vector3.new(velocity.X, 0, velocity.Z).Magnitude >= SILK.MOVING
	local floor = if isRunning and field.Sight(root.Position, STOOD_ON)
		then field.Sight(root.Position, FLOOR_LOOK)
		else nil
	local last = state.Last
	if floor and (not last or ((floor.Position - last) * Vector3.new(1, 0, 1)).Magnitude >= SILK.WEB_EVERY) then
		state.Last = floor.Position
		table.insert(webs, floor.Position)
		table.insert(gone, now + SILK.SECONDS * longer)
		Shared.Fire(wearer, TricksCore.FIRED.Web, floor.Position)
	elseif not isRunning then
		-- Stopping and starting again lays the first web where the run starts.
		state.Last = nil
	end

	if now < state.CatchAt or #webs == 0 then return end
	state.CatchAt = now + SILK.CATCH_EVERY
	for _, at in webs do
		field.Slow(at, SILK.WEB_RADIUS, 1 - SILK.SLOW, SILK.SLOW_SECONDS * longer)
	end
end

return SilkTrail
