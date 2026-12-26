-- The Gem Drill (EventsService/Kinds/Drill) on this client: the server's word handed to Utils/gemDrillShow, which draws
-- it, and the world it needs filled in (the camera's shake and lens punch, words and figures over it, coins thrown to a
-- player, this player's body). Bar is what the HUD's drill panel draws. Its screen mark (EdgeMarkController) shows
-- only while it is far or out of view: near and on screen, its own health bar stands over it. Arrows on the floor lead
-- to it until the player is by it (goalGuide).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local gemDrillPieces = require(script.Parent.Parent.Parent.Parent.Utils.gemDrillPieces)
local gemDrillShow = require(script.Parent.Parent.Parent.Parent.Utils.gemDrillShow)
local goalGuide = require(script.Parent.Parent.Parent.Parent.Utils.goalGuide)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkEvents = Network.Server.Events
local LocalPlayer = Players.LocalPlayer

local Drill = {}

-- (as it starts falling, or a player comes in on it): the HUD's panel.
Drill.OnStarted = Signal.new()
-- (outcome (EOutcome), the Gold and the Gems it paid this player), as it ends.
Drill.OnEnded = Signal.new()
Drill.EOutcome = gemDrillShow.EOutcome
Drill.Bar = gemDrillShow.Bar

-- Its screen mark: its key, its colour (the panel's gem blue), how far off the camera's focus it shows while on screen,
-- and the point it marks over its health bar, off the drill's heart (its foot that far under it).
local MARK_KEY = "GemDrill"
local MARK_COLOR = Color3.fromRGB(80, 205, 255)
local MARK_FROM = 60
local MARK_AT = gemDrillPieces.BAR_AT + Vector3.new(0, 3, 0)

-- The arrows end GOAL_STOP studs off it, near enough to keep the crowd from it, and its beat runs out GOAL_RING.
local GOAL_STOP = 20
local GOAL_RING = 20
local GOAL_UP = Vector3.new(0, 6, 0)
local goal = goalGuide.New({ Priority = goalGuide.EPriority.Event, Until = "Near" })

local lastFrameAt = os.clock()
-- Whether it was jammed last frame: a jam jolts its mark.
local wasJammed = false

local Context = gemDrillShow.Context
Context.Shake = CameraController.Shake
Context.Punch = fovPunch.Punch
Context.Word = DamageNumbersController.ShowWord
Context.Gold = DamageNumbersController.ShowGold
Context.Gems = DamageNumbersController.ShowGems
Context.Throw = function(from: Vector3, amount: number, isGem: boolean, taker: Player)
	CoinsController.Throw(from, amount, isGem, "Fountain", taker)
end
Context.IsSelf = function(player: Player): boolean
	return player == LocalPlayer
end
Context.RootOf = function(): BasePart?
	local entity = getCharacterEntityFromPlayer(LocalPlayer)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

-- Its mark, over its health bar (where it will land, until it is drawn).
local function addMark(at: Vector3)
	local landing = at + MARK_AT
	EdgeMarkController.Add(MARK_KEY, {
		Picture = EIcons.GemDrill,
		Accent = MARK_COLOR,
		ShowFrom = MARK_FROM,
		Height = MARK_AT.Y,
		Where = function(): Vector3
			local heart = gemDrillShow.Bar.Heart
			return if heart then heart.CFrame * MARK_AT else landing
		end,
	})
end

ServerNetworkEvents.DrillFalling.On(function(at: Vector3, yaw: number, seconds: number)
	gemDrillShow.Falling(at, yaw, seconds)
	addMark(at)
	goalGuide.Expect(goal, MARK_KEY, at)
	Drill.OnStarted:Fire()
end)

ServerNetworkEvents.DrillLanded.On(
	function(
		at: Vector3,
		yaw: number,
		depth: number,
		rate: number,
		health: number,
		veinCount: number,
		veins: number,
		bootLeft: number,
		isShown: boolean
	)
		if gemDrillShow.Landed(at, yaw, depth, rate, health, veinCount, veins, bootLeft, isShown) then
			addMark(at)
			Drill.OnStarted:Fire()
		end
		goalGuide.Stand(goal, MARK_KEY, at, GOAL_STOP, GOAL_RING, at + GOAL_UP)
	end
)

ServerNetworkEvents.DrillProgress.On(gemDrillShow.Progress)

ServerNetworkEvents.DrillVein.On(gemDrillShow.Vein)

ServerNetworkEvents.DrillEnded.On(function(outcome: number, gold: number, gems: number)
	gemDrillShow.Ended(outcome, gold, gems)
	local EOutcome = gemDrillShow.EOutcome
	EdgeMarkController.End(
		MARK_KEY,
		if outcome == EOutcome.Done then "Done" elseif outcome == EOutcome.Broken then "Lost" else "Gone"
	)
	goalGuide.Drop(goal, MARK_KEY, outcome == EOutcome.Done)
	Drill.OnEnded:Fire(outcome, gold, gems)
end)

-- Once a frame from EventsController's step (PreRender).
function Drill.Step()
	local now = os.clock()
	gemDrillShow.Step(now - lastFrameAt)
	lastFrameAt = now
	local isJammed = gemDrillShow.Bar.IsJammed
	if isJammed and not wasJammed then EdgeMarkController.Hit(MARK_KEY) end
	wasJammed = isJammed
end

return Drill
