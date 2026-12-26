-- Guard the Drill (MissionsService/Kinds/Drill) on this client: the server's word handed to Utils/megaDrillShow, which
-- draws it, and the world it needs filled in (the camera's shake and lens punch, words and figures over it, coins thrown
-- to a player, the bodies standing in its ring). Its screen mark (EdgeMarkController) shows only from outside its ring,
-- and is jolted as it is bitten or breaks down. Out of its ring, arrows on the floor lead back into it (goalGuide). The
-- HUD reads Bar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local goalGuide = require(script.Parent.Parent.Parent.Parent.Utils.goalGuide)
local megaDrillShow = require(script.Parent.Parent.Parent.Parent.Utils.megaDrillShow)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local megaDrillTune = require(ReplicatedStorage.Shared.Utils.megaDrillTune)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkMissions = NetworkMeta.Server.Missions
local LocalPlayer = Players.LocalPlayer
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local MARK_KEY = "MegaDrill"
-- Its mark's height over its foot, up its gantry: over the crowd, and on a screen looking at it from its ring's edge.
local MARK_UP = Vector3.new(0, 8 * megaDrillTune.SCALE, 0)
-- The least time between two jolts of its mark, so a crowd's bites are not one long shake.
local MARK_HIT_SECONDS = 0.6
-- The arrows end this far inside its ring, whose rim its beat runs out to, and pour in this far up its hull.
local RING_IN = 4
-- Two studs out of the ring they are back: out there nothing fills it.
local RING_BACK = RING_IN + 2
local HULL_UP = Vector3.new(0, 4 * megaDrillTune.SCALE, 0)

local Drill = {}

Drill.Name = "Drill"
Drill.Bar = megaDrillShow.Bar
-- (), as one is let go; and once it is full (false: taken away).
Drill.OnStarted = Signal.new()
Drill.OnEnded = Signal.new()

local bar = megaDrillShow.Bar
local lastFrameAt = os.clock()
local markHitAt = -math.huge
-- Being in its ring is the whole mission: its place, as what the run asks of this player.
local goal = goalGuide.New({
	Priority = goalGuide.EPriority.Mission,
	Until = "Near",
	Back = RING_BACK,
	Beat = function(_, isLoud: boolean)
		if isLoud then EdgeMarkController.Hit(MARK_KEY) end
	end,
})

local Context = megaDrillShow.Context
Context.Shake = CameraController.Shake
Context.Punch = fovPunch.Punch
Context.Word = DamageNumbersController.ShowWord
Context.Gold = DamageNumbersController.ShowGold
Context.Throw = function(from: Vector3, amount: number, taker: Player)
	CoinsController.Throw(from, amount, false, "Fountain", taker)
end
Context.IsSelf = function(player: Player): boolean
	return player == LocalPlayer
end
Context.RootOf = function(): BasePart?
	local entity = getCharacterEntityFromPlayer(LocalPlayer)
	return if entity and World:has(entity, Tags.Alive) then World:get(entity, Components.HumanoidRootPart) else nil
end
Context.Roots = function(out: { BasePart })
	for _, root in CharactersQuery do
		table.insert(out, root)
	end
end

local function addMark(at: Vector3)
	local landing = at + MARK_UP
	EdgeMarkController.Add(MARK_KEY, {
		Picture = EIcons.MegaDrill,
		Accent = megaDrillShow.Palette.Fuel,
		ShowFrom = megaDrillTune.RING,
		Height = MARK_UP.Y,
		Where = function(): Vector3
			return landing
		end,
	})
end

local function hitMark()
	local now = os.clock()
	if now - markHitAt < MARK_HIT_SECONDS then return end
	markHitAt = now
	EdgeMarkController.Hit(MARK_KEY)
end

ServerNetworkMissions.DrillFalling.On(function(site: number, at: Vector3, seconds: number)
	megaDrillShow.Falling(site, at, seconds)
	addMark(at)
	goalGuide.Expect(goal, MARK_KEY, at)
	Drill.OnStarted:Fire()
end)

ServerNetworkMissions.DrillLanded.On(
	function(
		site: number,
		at: Vector3,
		fuel: number,
		health: number,
		isDown: boolean,
		bootLeft: number,
		isShown: boolean
	)
		if megaDrillShow.Landed(site, at, fuel, health, isDown, bootLeft, isShown) then
			addMark(at)
			Drill.OnStarted:Fire()
		end
		local ring = megaDrillTune.RING
		goalGuide.Stand(goal, MARK_KEY, at, ring - RING_IN, ring, at + HULL_UP)
	end
)

ServerNetworkMissions.DrillState.On(function(fuel: number, health: number, isDown: boolean, repairers: number)
	if health < bar.Places[2].Health and not isDown or isDown and not bar.IsDown then hitMark() end
	megaDrillShow.State(fuel, health, isDown, repairers)
end)

ServerNetworkMissions.DrillFuel.On(megaDrillShow.Fuel)

ServerNetworkMissions.DrillDone.On(
	function(outcome: number, takers: { Player }, golds: { number }, speed: number, reach: number)
		megaDrillShow.Done(outcome, takers, golds, speed, reach)
		EdgeMarkController.End(MARK_KEY, "Done")
		goalGuide.Drop(goal, MARK_KEY, true)
		Drill.OnEnded:Fire(true)
	end
)

-- Once a frame from MissionsController's step (PreRender).
function Drill.Step()
	local now = os.clock()
	megaDrillShow.Step(now - lastFrameAt)
	lastFrameAt = now
end

function Drill.Clear()
	local wasUp = bar.IsUp
	megaDrillShow.Clear()
	goalGuide.Drop(goal, MARK_KEY, false)
	if not wasUp then return end
	EdgeMarkController.End(MARK_KEY, "Gone")
	Drill.OnEnded:Fire(false)
end

return Drill
