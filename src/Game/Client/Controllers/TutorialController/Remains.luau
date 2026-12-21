-- The T-Rex's remains where the beam killed him (the user's, 2026-12-20: never taken away, left where the player killed
-- him): his body, once it lies still in its Death clip, swapped for the fossil heap laid on the frame he fell on
-- (Utils/fossilHeap.Lay: the heap lies as his Death ends), kept there until the story ends. The escape's last scene
-- finds it there (BossesCore.FindHeap reads the heap where this client laid it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Remains = {}

local Tune = table.freeze({
	-- His body is looked for this near the frame he was last seen at, a breath after his Death clip lies still.
	REACH = 30,
	SETTLE = 0.15,
	-- The bone chips thrown off as the light goes out of him, this far over the heap's middle.
	RATTLE_UP = 3,
})

local Bodies = EnemyWorld:query(Components.Data, Components.CFrame):with(Tags.Enemy):cached()
local TREX = DataCore.Enemies.ById[EEnemiesIds.TRex]
local TREX_BOSS = if TREX then TREX.Boss else nil

-- Game seconds from his kill to the swap: his Death clip played out (it runs on the game clock).
Remains.AFTER = (if TREX_BOSS and TREX_BOSS.DeathLength then TREX_BOSS.DeathLength else 4) + Tune.SETTLE

-- The T-Rex's body frame on this client now (his feet, turned as he stands), nil while he is not drawn.
function Remains.RexFrame(): CFrame?
	for _, data, frame in Bodies do
		if data.Id ~= EEnemiesIds.TRex or frame.Position.X > 1e5 then continue end
		return frame
	end
	return nil
end

-- His remains laid on `frame` (where he fell): the heap shown and his lying body taken in the same frame, under a
-- shudder of bone and dust. On a map with no heap his body lies and sinks as any boss's.
function Remains.Lay(frame: CFrame)
	fossilHeap.Lay(frame)
	local laid = fossilHeap.Laid()
	if not laid then return end
	EnemiesController.TakeCorpse(frame.Position, Tune.REACH)

	local middle = laid.Position
	trexFx.Rattle(middle + Vector3.yAxis * Tune.RATTLE_UP)
	local floor, normal, color = trexFx.FloorUnder(middle)
	if floor then trexFx.Footfall(floor, normal, color, 1) end
end

-- The story is over: the heap goes back to the pit (out of sight, as after any fall).
function Remains.Clear()
	if fossilHeap.Laid() then fossilHeap.Lay(nil) end
end

return Remains
