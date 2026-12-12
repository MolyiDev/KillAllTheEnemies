-- The Boulder Run (EventsService/Kinds/Boulder) on this client: the server's word handed to Utils/boulderRunShow,
-- which draws it, and the world it needs filled in (the camera's shake and lens punch, words and figures, coins thrown
-- to a player, players' bodies, the bodies it flattens batted away). Bar is what the HUD's boulder panel draws. Its
-- screen mark (EdgeMarkController) shows only to whoever it hunts, and only while it is out of their view.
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
local boulderRunShow = require(script.Parent.Parent.Parent.Parent.Utils.boulderRunShow)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local launches = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.launches)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local ServerNetworkEvents = Network.Server.Events
local LocalPlayer = Players.LocalPlayer

local Boulder = {}

-- (as it starts heaving up, or a player comes in on it): the HUD's panel.
Boulder.OnStarted = Signal.new()
-- (outcome (EOutcome), the Gold and the Gems its burst paid this player), as it ends.
Boulder.OnEnded = Signal.new()
Boulder.EOutcome = boulderRunShow.EOutcome
Boulder.Bar = boulderRunShow.Bar

-- Its screen mark: its key, its colour (the panel's) and about how tall it rolls (twice its radius, 7 at size 0 to
-- 12.6 at its biggest).
local MARK_KEY = "BoulderRun"
local MARK_COLOR = Color3.fromRGB(255, 150, 54)
local MARK_HEIGHT = 10

local lastFrameAt = os.clock()

local Context = boulderRunShow.Context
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
Context.RootOf = function(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end
-- The bodies it kills round where it rolled are thrown away from it whole, as a flip's landing throws them.
Context.Batted = function(at: Vector3)
	launches.Landed(at, nil)
end

ServerNetworkEvents.BoulderRise.On(
	function(feet: Vector3, rollsIn: number, cracksIn: number, kills: number, isShown: boolean)
		if not boulderRunShow.Rise(feet, rollsIn, cracksIn, kills, isShown) then return end
		EdgeMarkController.Add(MARK_KEY, {
			Picture = EIcons.Boulder,
			Accent = MARK_COLOR,
			ShowFrom = math.huge,
			Height = MARK_HEIGHT,
			Where = boulderRunShow.Top,
			IsWanted = function(): boolean
				return boulderRunShow.Bar.IsHunted
			end,
		})
		Boulder.OnStarted:Fire()
	end
)

ServerNetworkEvents.BoulderMove.On(boulderRunShow.Move)

ServerNetworkEvents.BoulderTarget.On(boulderRunShow.Target)

ServerNetworkEvents.BoulderSquash.On(boulderRunShow.Squash)

ServerNetworkEvents.BoulderHit.On(boulderRunShow.Hit)

ServerNetworkEvents.BoulderBump.On(boulderRunShow.Bump)

ServerNetworkEvents.BoulderSlam.On(boulderRunShow.Slam)

ServerNetworkEvents.BoulderCrack.On(boulderRunShow.Crack)

ServerNetworkEvents.BoulderEnded.On(
	function(outcome: number, feet: Vector3, takers: { Player }, golds: { number }, gems: { number })
		boulderRunShow.Ended(outcome, feet, takers, golds, gems)
		EdgeMarkController.End(MARK_KEY, if outcome == boulderRunShow.EOutcome.Burst then "Done" else "Gone")
		local bar = boulderRunShow.Bar
		Boulder.OnEnded:Fire(outcome, bar.OwnGold, bar.OwnGems)
	end
)

-- Once a frame from EventsController's step (PreRender).
function Boulder.Step()
	local now = os.clock()
	boulderRunShow.Step(now - lastFrameAt)
	lastFrameAt = now
end

return Boulder
