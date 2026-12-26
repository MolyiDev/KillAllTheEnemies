-- The Crusher (EventsService/Kinds/Crusher) on this client: the server's word handed to Utils/crusherShow, which draws
-- it, and the world it needs filled in (the camera's shake and lens punch, words and figures over it, coins thrown to a
-- player, the players' bodies pancaked). Bar is what the HUD's crusher panel draws. Its screen mark
-- (EdgeMarkController) shows while it is far or out of view, jolted as it arms; arrows on the floor lead to the edge of
-- its plate, never under it, until the player is by it (goalGuide).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CoinsController = require(script.Parent.Parent.Parent.CoinsController)
local EdgeMarkController = require(script.Parent.Parent.Parent.EdgeMarkController)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local crusherShow = require(script.Parent.Parent.Parent.Parent.Utils.crusherShow)
local goalGuide = require(script.Parent.Parent.Parent.Parent.Utils.goalGuide)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local crusherTune = require(ReplicatedStorage.Shared.Utils.crusherTune)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkEvents = Network.Server.Events
local LocalPlayer = Players.LocalPlayer

local Crusher = {}

-- (as it starts falling, or a player comes in on it): the HUD's panel.
Crusher.OnStarted = Signal.new()
-- (outcome (EOutcome), the Gold and the Gems it paid this player), as it ends.
Crusher.OnEnded = Signal.new()
Crusher.EOutcome = crusherShow.EOutcome
Crusher.Bar = crusherShow.Bar

-- Its screen mark: its key, and how far off the camera's focus it shows while on screen (it stands 52 studs tall).
local MARK_KEY = "Crusher"
local MARK_FROM = 70
-- The arrows end this far past its plate's corner; its beat runs out as far.
local GOAL_PAST = 6
local GOAL_STOP = crusherTune.Size.PLATE_HALF * math.sqrt(2) + GOAL_PAST
local GOAL_UP = Vector3.new(0, 4, 0)
local goal = goalGuide.New({ Priority = goalGuide.EPriority.Event, Until = "Near" })

local lastFrameAt = os.clock()
-- Its button (Data/Enemies/CrusherButton), an aim magnet while armed.
local BUTTON_ID = EEnemiesIds.CrusherButton
-- Whether it was armed last frame: arming jolts its mark.
local wasArmed = false

local Context = crusherShow.Context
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
Context.Pancake = function(player: Player, seconds: number): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	if not entity then return nil end
	BodyPoseController.Flatten(World:get(entity, Components.Model), seconds)
	return World:get(entity, Components.HumanoidRootPart)
end

-- Its mark, over its hull's top.
local function addMark(at: Vector3)
	local top = at + Vector3.yAxis * (crusherTune.Size.HULL_TOP + 1)
	EdgeMarkController.Add(MARK_KEY, {
		Picture = EIcons.Crusher,
		Accent = Theme.Palette.Gold,
		ShowFrom = MARK_FROM,
		Height = crusherTune.Size.HULL_TOP + 1,
		Where = function(): Vector3
			return top
		end,
	})
end

ServerNetworkEvents.CrusherFalling.On(function(at: Vector3, seconds: number)
	crusherShow.Falling(at, seconds)
	addMark(at)
	goalGuide.Expect(goal, MARK_KEY, at)
	Crusher.OnStarted:Fire()
end)

ServerNetworkEvents.CrusherCycle.On(
	function(at: Vector3, slams: number, total: number, armedIn: number, autoIn: number, isShown: boolean)
		local isNew = crusherShow.Cycle(at, slams, total, armedIn, autoIn, isShown)
		goalGuide.Stand(goal, MARK_KEY, at, GOAL_STOP, GOAL_STOP, at + GOAL_UP)
		if not isNew then return end
		addMark(at)
		Crusher.OnStarted:Fire()
	end
)

ServerNetworkEvents.CrusherCount.On(crusherShow.Count)

ServerNetworkEvents.CrusherTrigger.On(function(_, shooters: { Player }, seconds: number)
	crusherShow.Trigger(shooters[1], seconds)
end)

ServerNetworkEvents.CrusherImpact.On(crusherShow.Impact)

ServerNetworkEvents.CrusherEnded.On(function(outcome: number, gold: number, gems: number)
	crusherShow.Ended(outcome, gold, gems)
	EdgeMarkController.End(MARK_KEY, if outcome == crusherShow.EOutcome.Done then "Done" else "Gone")
	goalGuide.Drop(goal, MARK_KEY, false)
	Crusher.OnEnded:Fire(outcome, gold, gems)
end)

-- Once a frame from EventsController's step (PreRender).
function Crusher.Step()
	local now = os.clock()
	crusherShow.Step(now - lastFrameAt)
	lastFrameAt = now
	-- Armed, its button takes a shot aimed on it or near it, drawn round the press (TEnemy.IsAimMagnet).
	local isArmed = crusherShow.Bar.IsArmed
	WeaponController.Magnets[BUTTON_ID] = if isArmed then crusherShow.Blocks else nil
	if isArmed and not wasArmed then EdgeMarkController.Hit(MARK_KEY) end
	wasArmed = isArmed
end

return Crusher
