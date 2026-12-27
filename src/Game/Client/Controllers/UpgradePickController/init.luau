--!nonstrict
-- The run upgrades on this client (UpgradesService deals the hands and applies the picks): the server's word about the
-- upgrade pod handed to Utils/upgradePodShow, which draws it, its prompts' presses turned into requests, the marker over
-- it mounted, the way to it shown while it holds a hand for this player (its screen mark, and Utils/goalGuide's
-- arrows), and what the run's picks add up to (GetStat).
-- The server decides what is in a hand and which card was taken; nothing is shown as taken before it says so.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local EdgeMarkController = require(script.Parent.EdgeMarkController)
local MatchController = require(script.Parent.MatchController)
local clearWords = require(script.Parent.Parent.Utils.clearWords)
local goalGuide = require(script.Parent.Parent.Utils.goalGuide)
local upgradePodPieces = require(script.Parent.Parent.Utils.upgradePodPieces)
local upgradePodShow = require(script.Parent.Parent.Utils.upgradePodShow)
local cannotAfford = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannotAfford)
local domeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.domeFx)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TData = require(ReplicatedStorage.Types.TData)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkUpgrades = Network.Server.Upgrades
local ClientNetworkUpgrades = Network.Client.Upgrades
local LocalPlayer = Players.LocalPlayer
local UPGRADES = DataCore.Upgrades.ById

local create = vide.create
local source = vide.source

local UpgradePickController = {}

local Tune = table.freeze({
	-- How long a slam of the marker's seconds runs (Lettered's landing and cooling).
	MARKER_SLAM = 0.4,
	-- The arrows to the pod end this far off its middle, a step from its vases, and pour in this far up it; its beat
	-- runs out to GOAL_RING.
	GOAL_STOP = 10,
	GOAL_RING = 15,
	GOAL_UP = Vector3.new(0, 5, 0),
	-- Its words stand this many studs over its beacon and reach this many px over their middle; its screen mark stands
	-- on top of them, and in view it folds away nearer than MARK_FROM.
	WORDS_UP = 3.2,
	WORDS_TOP = 28,
	-- Their box, WORDS_BOX px with their foot on its own; they fold away over WORDS_FOLD seconds as the HUD or a nearer
	-- vase's name comes over them (clearWords), and back out as it goes.
	WORDS_BOX = Vector2.new(240, 84),
	WORDS_TEXT = 30,
	WORDS_HEIGHT = 66,
	WORDS_FOLD = 0.14,
	MARK_FROM = 40,
})

-- What the run's picks add up to, by upgrade id.
local stats: { [number]: number } = {}
local selfRoot: BasePart? = nil
local lastFrameAt = os.clock()
local MARK_KEY = "UpgradePod"
-- The pod as what the run asks of this player, and where it stands while it does.
local goal = goalGuide.New({
	Priority = goalGuide.EPriority.Pod,
	Until = "Near",
	Beat = function(_, isLoud: boolean)
		if isLoud then EdgeMarkController.Hit(MARK_KEY) end
	end,
})
local goalAt: Vector3? = nil
-- Where the marker's words are on the screen, and whether nothing covers them.
local words = clearWords.New()
local areWordsClear = source(true)

-- What the run's picks of `upgradeId` add up to; 0 with none.
function UpgradePickController.GetStat(upgradeId: number): number
	return stats[upgradeId] or 0
end

-- A pick: (who, the face, the rarity it was taken at, whether the server picked). Face 0: the hand was taken back.
function UpgradePickController.Resolve(player: Player, index: number, rarity: number, isAuto: boolean)
	local isOwn = player == LocalPlayer
	if isOwn then
		local hand = upgradePodShow.Hand()
		local card = if hand then hand.Cards[index] else nil
		local data = if card then UPGRADES[card.Id] else nil
		if card and data then stats[card.Id] = (stats[card.Id] or 0) + UpgradesCore.Amount(data, rarity) end
		upgradePodShow.ClearHand()
		if not card then return end
		uiSounds.Reward(rarity)
	end
	if index > 0 then upgradePodShow.Fly(if isOwn then nil else player, index, rarity, isAuto) end
end

-- A face's prompt held through: its card asked for, or a redeal (refused here when the Gold is short; the server
-- checks it again).
local function onTriggered(face: upgradePodShow.TFace)
	local hand = upgradePodShow.Hand()
	if not hand then return end
	if face.Index == upgradePodPieces.DIE_FACE then
		if MatchController.Gold < hand.RerollPrice then
			uiSounds.Play("Back")
			WorldPrompt.Refuse(face.Prompt, Translate.Mark("NOT ENOUGH GOLD"))
			cannotAfford("Reroll")
			return
		end
		ClientNetworkUpgrades.Reroll.Fire()
		return
	end
	if not face.Card then return end
	upgradePodShow.Ask(face.Index)
	ClientNetworkUpgrades.Pick.Fire(face.Index)
end

-- Its mark, as the missions' and the events' have: over its words from afar, on the screen's edge while it is out of
-- view, hurried over its last seconds before the rest is picked for them.
local function addMark(at: Vector3)
	local marker = upgradePodShow.Marker
	local beacon = marker.Adornee()
	if not beacon then return end
	EdgeMarkController.Add(MARK_KEY, {
		Picture = EIcons.KindUpgrade,
		Accent = Theme.Palette.Gold,
		ShowFrom = Tune.MARK_FROM,
		Height = beacon.Position.Y - at.Y + Tune.WORDS_UP,
		Where = function(): Vector3
			-- The words are as many px at any distance: how many studs of the view that is where they stand.
			local camera = Workspace.CurrentCamera
			local frame = camera.CFrame
			local from = beacon.Position
			local depth = math.max((from - frame.Position):Dot(frame.LookVector), 0)
			local studs = 2 * depth * math.tan(math.rad(camera.FieldOfView / 2)) / camera.ViewportSize.Y
			return from + frame.UpVector * (Tune.WORDS_UP + Tune.WORDS_TOP * studs)
		end,
		Alarm = function(): number?
			return if marker.IsHot() then nil else marker.Seconds()
		end,
	})
end

local function markerText(): string
	return Translate.F("x{count} UPGRADES", { count = upgradePodShow.Marker.Owed() })
end

local function stepWords()
	local marker = upgradePodShow.Marker
	local beacon = marker.Adornee()
	if not beacon or marker.Owed() <= 0 then
		clearWords.Lift(words)
		areWordsClear(true)
		return
	end
	local middle = beacon.Position + Workspace.CurrentCamera.CFrame.UpVector * Tune.WORDS_UP
	local width = TextFit.Width(markerText(), Tune.WORDS_TEXT)
	areWordsClear(clearWords.Place(words, middle, -Tune.WORDS_BOX.Y / 2, width, Tune.WORDS_HEIGHT))
end

local function endGoal(outcome: "Done" | "Gone")
	goalAt = nil
	goalGuide.Drop(goal, MARK_KEY, false)
	EdgeMarkController.End(MARK_KEY, outcome)
end

-- The way to the pod is shown while it stands with a hand for this player, through every one of them.
local function stepGoal()
	local at = upgradePodShow.Waiting()
	if at == goalAt then return end
	if at then
		goalAt = at
		goalGuide.Stand(goal, MARK_KEY, at, Tune.GOAL_STOP, Tune.GOAL_RING, at + Tune.GOAL_UP)
		addMark(at)
	else
		endGoal("Done")
	end
end

ServerNetworkUpgrades.PodCalled.On(
	function(at: Vector3, yaw: number, seconds: number, hotSeconds: number, podSeconds: number)
		endGoal("Gone")
		upgradePodShow.Call(at, yaw, seconds, hotSeconds, podSeconds)
		goalGuide.Expect(goal, MARK_KEY, at)
	end
)

ServerNetworkUpgrades.PodGone.On(function()
	upgradePodShow.Gone()
	endGoal("Gone")
end)

ServerNetworkUpgrades.Offer.On(upgradePodShow.SetHand)

ServerNetworkUpgrades.Picked.On(UpgradePickController.Resolve)

-- Set from the console or a potion: the sum itself, not a pick.
ServerNetworkUpgrades.Stat.On(function(upgradeId: number, amount: number)
	stats[upgradeId] = amount
end)

ServerNetworkUpgrades.Passive.On(function(player: Player, name: string, value: number)
	wornEquipment.SetConsole(player, name :: TData.TPassive, value)
end)

ServerNetworkUpgrades.Reset.On(function()
	table.clear(stats)
	upgradePodShow.ClearHand()
end)

UpgradePickController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

UpgradePickController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

UpgradePickController.OnStart = function()
	-- The match's abilities are paid from the run's Gold and shaped by its cards.
	AbilityController.SetField({
		CanCast = function(): boolean
			return true
		end,
		Gold = function(): number
			return MatchController.Gold
		end,
		Stat = UpgradePickController.GetStat,
		IsQuick = false,
	})

	local context = upgradePodShow.Context
	context.Shake = function(magnitude: number, roughness: number, seconds: number)
		CameraController.Shake(magnitude, roughness, seconds)
	end
	context.Punch = fovPunch.Punch
	context.Rumble = GamepadController.Rumble
	context.DrawPrompt = PromptController.Draw
	context.RootOf = function(player: Player?): BasePart?
		if not player then return selfRoot end
		local characterEntity = getCharacterEntityFromPlayer(player)
		return if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
	end
	domeFx.Warm()
	upgradePodShow.Init(onTriggered)

	local marker = upgradePodShow.Marker
	vide.mount(function()
		local guis = {}
		-- Its marker, lettered on no plate as the world's prices are: the hands it holds for this player, and while hot
		-- the seconds it stays hot, each of its last slamming in again; cooled, the seconds left.
		local now = source(UiClock.Now())
		local stir = UiClock.Motion(now)
		local slamAt = source(-math.huge)
		local lastPunch = 0
		vide.effect(function()
			local punch = marker.Punch()
			if punch > lastPunch then
				local at = UiClock.Now()
				slamAt(at)
				stir(at + Tune.MARKER_SLAM)
			end
			lastPunch = punch
		end)
		-- 0 folded away to 1 whole.
		local foldedAt = source(-math.huge)
		vide.effect(function()
			areWordsClear()
			local at = UiClock.Now()
			foldedAt(at)
			stir(at + Tune.WORDS_FOLD)
		end)
		local unfolded = vide.derive(function(): number
			local u = Motion.Progress(now(), foldedAt(), Tune.WORDS_FOLD)
			return if areWordsClear() then Motion.Decelerate(u) else 1 - Motion.Accelerate(u)
		end)
		guis[#guis + 1] = create("BillboardGui")({
			Name = "UpgradePodMarker",
			Adornee = marker.Adornee,
			ResetOnSpawn = false,
			AlwaysOnTop = true,
			LightInfluence = 0,
			Size = UDim2.fromOffset(Tune.WORDS_BOX.X, Tune.WORDS_BOX.Y),
			-- Raised along the camera's up: raised in world space it drifts sideways off the pod off the screen's middle.
			StudsOffset = Vector3.new(0, Tune.WORDS_UP, 0),
			MaxDistance = 500,
			Enabled = function()
				return marker.Owed() > 0 and unfolded() > 0.02
			end,
			create("Frame")({
				Name = "Words",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = unfolded }),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 6),
				}),
				Lettered.Words({
					Text = markerText,
					Size = Tune.WORDS_TEXT,
					Color = Theme.Palette.Gold,
					IsLeaning = true,
					LayoutOrder = 1,
				}),
				create("Frame")({
					Name = "Hot",
					LayoutOrder = 2,
					Size = UDim2.fromOffset(0, 30),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundTransparency = 1,
					Visible = marker.IsHot,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 4),
					}),
					Lettered.Picture({
						Picture = EIcons.Hot,
						Longest = 30,
						LetterSize = 26,
						Color = upgradePodPieces.Palette.Hot,
						IsLeaning = true,
						IsLetter = true,
						LayoutOrder = 1,
					}),
					Lettered.Words({
						Text = function()
							return Translate.F("HOT {seconds}", { seconds = marker.Seconds() })
						end,
						Size = 26,
						Color = upgradePodPieces.Palette.Hot,
						IsLeaning = true,
						Clock = now,
						SlamAt = slamAt,
						LayoutOrder = 2,
					}),
				}),
				Lettered.Words({
					-- A time alone.
					IsVerbatim = true,
					Text = function()
						return `{marker.Seconds()}s`
					end,
					Size = 26,
					Color = Theme.Palette.Grey,
					IsLeaning = true,
					LayoutOrder = 3,
					Visible = function()
						return not marker.IsHot()
					end,
				}),
			}),
		})

		return guis
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("UpgradePickController", function()
		local now = os.clock()
		local dt = now - lastFrameAt
		lastFrameAt = now
		vide.batch(function()
			upgradePodShow.Step(dt)
			stepWords()
		end)
		stepGoal()
	end))
end

return Ignis.Register(UpgradePickController)
