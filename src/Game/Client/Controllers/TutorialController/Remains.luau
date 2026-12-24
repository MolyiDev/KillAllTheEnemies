-- The T-Rex's remains where the beam killed him (the user's, 2026-12-20: never taken away, left where the player killed
-- him): his body, once it lies still in its Death clip, swapped for his heap laid on the frame he fell on
-- (Utils/fossilHeap.Lay: the heap lies as his Death ends, broken as the wreck that fell: Wreck), kept there until the
-- story ends. The escape's last scene finds it there (BossesCore.FindHeap reads the heap where this client laid it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesController = require(script.Parent.Parent.EnemiesController)
local Eyes = require(script.Parent.Parent.StationController.Eyes)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Remains = {}

local Tune = table.freeze({
	-- His body is looked for this near the frame he was last seen at, a breath after his Death clip lies still.
	REACH = 30,
	SETTLE = 0.15,
	-- The bone chips thrown off as the light goes out of him, this far over the heap's middle.
	RATTLE_UP = 3,
	-- With none killed: how far off the pod his remains are tried, turned how, the floor looked for from this far over the
	-- pod's and how far off its height it may be under them.
	OUTS = table.freeze({
		TutorialCore.REMAINS_CLEAR + 4,
		TutorialCore.REMAINS_CLEAR + 16,
		TutorialCore.REMAINS_CLEAR + 30,
	}),
	LIES = table.freeze({ 0, math.pi, math.pi / 2, -math.pi / 2 }),
	LOOK = 14,
	LEVEL = 1.2,
})

local Bodies = EnemyWorld:query(Components.Data, Components.CFrame):with(Tags.Enemy):cached()
local TREX = DataCore.Enemies.ById[EEnemiesIds.TRex]
local TREX_BOSS = if TREX then TREX.Boss else nil

-- Game seconds from his kill to the swap: his Death clip played out (it runs on the game clock).
Remains.AFTER = (if TREX_BOSS and TREX_BOSS.DeathLength then TREX_BOSS.DeathLength else 4) + Tune.SETTLE

-- The T-Rex's body frame on this client now (his feet, turned as he stands), nil while he is not drawn.
function Remains.RexFrame(): CFrame?
	for _, data, frame in Bodies do
		if data.Id == EEnemiesIds.TRex and frame.Position.X <= 1e5 then return frame end
	end
	return nil
end

-- His remains laid on `frame` (where he fell): the heap shown and his lying body taken in the same frame, under a
-- shudder of bone and dust (the wreck that lies there in his body's place is its owner's to let go of). On a map with
-- no heap his body lies and sinks as any boss's.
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

-- Where his remains lie for a pod at `pod` with no T-Rex killed (`tutorial scene` at the escape): as far off it as a pod
-- is kept off them, before its door or round it, on the first floor open and level under the whole heap and round his
-- skull (rock or a crystal on none of it), else on the best there is.
function Remains.Beside(pod: CFrame): CFrame
	local on = Eyes.On()
	local best, bestBad = nil, math.huge
	for _, out in Tune.OUTS do
		for step = 0, 11 do
			local turn = (if step % 2 == 0 then 1 else -1) * math.ceil(step / 2) * math.pi / 6
			local spot = pod * CFrame.Angles(0, turn, 0) * Vector3.new(0, 0, -out)
			for _, yaw in Tune.LIES do
				local frame = CFrame.lookAt(spot, Vector3.new(pod.X, spot.Y, pod.Z)) * CFrame.Angles(0, yaw, 0)
				local bone = frame * BossesCore.HEAP_ROOT:Inverse()
				local bad = 0
				for x = -1.4, 1.4, 0.4 do
					for z = -1.4, 1.4, 0.4 do
						local at = bone * Vector3.new(x * BossesCore.HEAP_SIZE.X / 2, 0, z * BossesCore.HEAP_SIZE.Z / 2)
						local floor = Eyes.Floor(on, Vector3.new(at.X, spot.Y + Tune.LOOK, at.Z))
						if not floor or math.abs(floor - spot.Y) > Tune.LEVEL then
							bad += 1
						end
					end
				end
				if bad < bestBad then
					best, bestBad = frame, bad
				end
				if bad == 0 then return frame end
			end
		end
	end
	return best or CFrame.lookAt(pod * Vector3.new(0, 0, -Tune.OUTS[1]), pod.Position)
end

-- The story is over: the heap goes back to the pit (out of sight, as after any fall).
function Remains.Clear()
	if fossilHeap.Laid() then fossilHeap.Lay(nil) end
end

return Remains
