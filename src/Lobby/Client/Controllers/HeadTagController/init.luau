-- The head tags (UIMatt.md, Player Head Tag): over every character in the lobby, a BillboardGui with the player's
-- title, class, name, level, kills and best wave (Tag), from the figures the server sends everybody (Profile.Public).
-- It replaces Roblox's own name over the head, which is turned off on this client. A player standing in the shooting
-- range (RangeCore), on the grey floor at the leaderboards room (LeaderboardsCore), on a queue pad (PadsCore) or in the
-- black market's cave (LairCore) has no tag: it fades and shrinks away as they walk in and comes back as they walk
-- out. Every tag does the same while the classes or weapons page is up on this client, HEAD TAGS is off in the
-- settings (SettingsController) or this player is in the cave (a tag is drawn on top, through its rock), and this
-- player's own while they are in first person. A tag deals itself in each time it appears, and the light crosses it
-- every few seconds at rest. Its title moves only while the tag is drawn and near the camera, and stands still on the
-- Low graphics tier.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local SettingsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SettingsController)
local DonorsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DonorsController)
local NameMarksController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.NameMarksController)
local VipController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.VipController)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local LobbyController = require(script.Parent.LobbyController)
local Tag = require(script.Tag)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkProfile = NetworkMeta.Server.Profile

local LocalPlayer = Players.LocalPlayer
local create = vide.create
-- Called per tag every frame, so hoisted out of their modules.
local isInsideRange = RangeCore.IsInside
local isAtBoards = LeaderboardsCore.IsAtBoards
-- The AFK world's map has pads and a plaza where the lobby's leaderboards room stands.
local hasBoardsRoom = not AfkCore.IsAfkWorld()
local isOnPad = PadsCore.IsInParty
local isInLair = LairCore.IsInside
local progress = Motion.Progress
local accelerate = Motion.Accelerate
local decelerate = Motion.Decelerate

-- The tag's px a stud (the panel it replaced: 5.6 studs were 448 px with 24 of room), the tag in studs, how far
-- over the head's middle its figures' bottom stands (clear of a horned helm 1.6 tall), and so its middle, and how far
-- away it is still drawn.
local PX_PER_STUD = (448 + 2 * 24) / 5.6
local WIDTH_STUDS = Tag.BOX.X / PX_PER_STUD
local HEIGHT_STUDS = Tag.BOX.Y / PX_PER_STUD
local FOOT_STUDS = 1.8
local OFFSET = Vector3.new(0, FOOT_STUDS + (Tag.FOOT - Tag.BOX.Y / 2) / PX_PER_STUD, 0)
local MAX_DISTANCE = 70
-- A title moves only on a tag this near the camera (studs, times the graphics scale).
local TITLE_LIVE_DISTANCE = 40
-- Hidden (in the range, at the leaderboards room, on a pad, in the cave, a page up, or in first person) the tag goes in
-- HIDE_SECONDS, accelerating away; shown again it is back in SHOW_SECONDS, decelerating onto its size with no
-- overshoot. Gone, it is this share of its size.
local HIDE_SECONDS = 0.22
local SHOW_SECONDS = 0.32
local SHRUNK = 0.8
-- Seconds between the light's sweeps across a tag at rest, and how much more at random, so tags side by side never
-- sweep together.
local SWEEP_EVERY = 9
local SWEEP_JITTER = 4

type THeadTag = {
	-- What it draws and its gestures.
	View: Tag.TTag,
	Public: () -> Tag.TPublic?,
	Root: BasePart,
	-- This player's own head, which the PlayerModule fades with the body in first person; nil on anybody else's tag.
	OwnHead: BasePart?,
	Unmount: () -> (),
	-- In the range, on a pad, in the cave, a page up, switched off, or in first person.
	IsHidden: boolean,
	-- When the current fade (out while IsHidden, in otherwise) started, moved back on a turn mid-fade so the tag goes
	-- on from where it was.
	At: number,
	-- 1 shown, 0 gone.
	Shown: vide.Source<number>,
	-- Drawn last frame (shown and its figures in), so its arrival plays as it appears; whether it has ever arrived (its
	-- figures count up only the first time); when the light next crosses it.
	WasDrawn: boolean,
	HasArrived: boolean,
	NextSweep: number,
	-- The title's clock (written only while it moves) and whether its light and particles show.
	TitleClock: vide.Source<number>,
	IsTitleLive: vide.Source<boolean>,
}

local HeadTagController = {}

-- Each player's figures as the server last sent them, a source per player so a tag already up follows them.
local publics: { [Player]: vide.Source<Tag.TPublic?> } = {}
-- The tag over each character.
local tags: { [Model]: THeadTag } = {}
-- The queue pads, once the place has them (OnStart).
local padParts: { BasePart } = {}
-- This player's own body, while it has one: in the cave, every tag goes.
local ownRoot: BasePart? = nil

local function publicOf(player: Player): vide.Source<Tag.TPublic?>
	local public = publics[player]
	if not public then
		public = vide.source(nil :: Tag.TPublic?)
		publics[player] = public
	end
	return public
end

-- A player's figures as the server last sent them (nil until their profile has loaded), a source to follow: the one
-- listener for Profile.Public is here, and the player list reads them through this.
function HeadTagController.Public(player: Player): () -> Tag.TPublic?
	return publicOf(player)
end

-- The host choosing the party stands on it too, so this covers every party.
local function isOnAnyPad(position: Vector3): boolean
	for _, part in padParts do
		if isOnPad(part, position) then return true end
	end
	return false
end

-- A page up on this client, head tags switched off in the settings, or this player in the black market's cave.
local function isEveryTagHidden(): boolean
	if LobbyController.IsPageOpen() or not SettingsController.ShouldShowHeadTags then return true end
	return ownRoot ~= nil and isInLair(ownRoot.Position)
end

-- Whether a body's tag makes way where it stands, or because the body itself is fading out of a first-person view.
local function isHiddenAt(position: Vector3, ownHead: BasePart?): boolean
	if ownHead and ownHead.LocalTransparencyModifier > 0 then return true end
	return isInsideRange(position)
		or (hasBoardsRoom and isAtBoards(position))
		or isOnAnyPad(position)
		or isInLair(position)
end

local function mount(character: TCharacter.TCharacter, player: Player)
	local public = publicOf(player)
	local box = Tag.BOX
	local root = character.HumanoidRootPart
	local ownHead = if player == LocalPlayer then character.Head else nil
	if player == LocalPlayer then ownRoot = root end
	local isHidden = isEveryTagHidden() or isHiddenAt(root.Position, ownHead)
	local shown = vide.source(if isHidden then 0 else 1)
	local titleClock = vide.source(0)
	local isTitleLive = vide.source(false)
	local view: Tag.TTag

	local unmount = vide.root(function(destroy: () -> ())
		local scale = vide.source(1)
		-- Derived, so what they decide is written as a fade starts and ends, not every frame of it.
		local isMoving = vide.derive(function(): boolean
			local current = shown()
			return current > 0 and current < 1
		end)
		local isDrawn = vide.derive(function(): boolean
			return public() ~= nil and shown() > 0
		end)
		-- Both hold the tag at the Root's middle, so it shrinks from there. The tag fades as one picture only in the
		-- group, which re-renders every frame the camera moves, so it is there only while it fades.
		local still = create("Frame")({
			Name = "Still",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		})
		local fading = create("CanvasGroup")({
			Name = "Fading",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = isMoving,
			GroupTransparency = function()
				return 1 - shown()
			end,
			create("UIScale")({
				Scale = function()
					return Motion.Lerp(SHRUNK, 1, shown())
				end,
			}),
		})
		local billboard = create("BillboardGui")({
			Name = `HeadTag{player.UserId}`,
			Adornee = character.Head,
			Size = UDim2.fromScale(WIDTH_STUDS, HEIGHT_STUDS),
			-- Raised along the camera's up: raised in world space it drifts sideways off the head off the screen's middle.
			StudsOffset = OFFSET,
			MaxDistance = MAX_DISTANCE,
			AlwaysOnTop = true,
			LightInfluence = 0,
			ResetOnSpawn = false,
			Enabled = isDrawn,
			Parent = LocalPlayer:FindFirstChildOfClass("PlayerGui"),
			-- The tag is laid out in his px; this fits it to however big the billboard is drawn. The scale is read off
			-- Root, not Scaled, whose AbsoluteSize the UIScale itself changes.
			create("Frame")({
				Name = "Root",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				vide.changed("AbsoluteSize", function(size: Vector2)
					scale(size.X / box.X)
				end),
				still,
				fading,
			}),
		})
		local scaled = create("Frame")({
			Name = "Scaled",
			Size = UDim2.fromOffset(box.X, box.Y),
			BackgroundTransparency = 1,
			Parent = function()
				return if isMoving() then fading else still
			end,
			create("UIScale")({
				Scale = scale,
			}),
		})
		view = Tag.Build(player.Name, public, function()
			return VipController.IsVip(player.UserId)
		end, function()
			return NameMarksController.Of(player.UserId)
		end, function()
			return DonorsController.TierOf(player.UserId)
		end, titleClock, isTitleLive)
		view.Frame.Parent = scaled
		vide.cleanup(function()
			billboard:Destroy()
		end)
		return destroy
	end)

	tags[character] = {
		View = view,
		Public = public,
		Root = root,
		OwnHead = ownHead,
		Unmount = unmount,
		IsHidden = isHidden,
		At = -math.huge,
		Shown = shown,
		WasDrawn = false,
		HasArrived = false,
		NextSweep = math.huge,
		TitleClock = titleClock,
		IsTitleLive = isTitleLive,
	}
end

-- How shown a tag is `now`: going on its fade out while it is hidden, on its fade in otherwise.
local function shownBy(tag: THeadTag, now: number): number
	if tag.IsHidden then return 1 - accelerate(progress(now, tag.At, HIDE_SECONDS)) end
	return decelerate(progress(now, tag.At, SHOW_SECONDS))
end

-- Turns a tag's fade round at `now`, started back as far as its new curve needs to be where the old one had it.
local function turn(tag: THeadTag, now: number)
	local current = shownBy(tag, now)
	tag.IsHidden = not tag.IsHidden
	-- The inverses of 1 - t^3 and 1 - (1 - t)^3.
	local along = if tag.IsHidden then (1 - current) ^ (1 / 3) else 1 - (1 - current) ^ (1 / 3)
	local seconds = if tag.IsHidden then HIDE_SECONDS else SHOW_SECONDS
	tag.At = now - along * seconds
end

-- A source ignores a write of the value it holds, so a tag at rest costs its range and pad checks and nothing else.
-- Run before the frame is drawn, so a tag that appears this frame is told to arrive before it is first drawn.
local function nextSweep(now: number): number
	return now + SWEEP_EVERY + math.random() * SWEEP_JITTER
end

local function follow()
	local now = UiClock.Now()
	local isAllHidden = isEveryTagHidden()
	-- Titles step at the UI's rate, and not at all on the Low tier.
	local isTitleStep = UiClock.HasStepped() and GraphicsQualityController.Tier() > GraphicsQualityController.LOW
	local cameraAt = Workspace.CurrentCamera.CFrame.Position
	local liveDistance = TITLE_LIVE_DISTANCE * GraphicsQualityController.Scale()
	for _, tag in tags do
		local isHidden = isAllHidden or isHiddenAt(tag.Root.Position, tag.OwnHead)
		if isHidden ~= tag.IsHidden then turn(tag, now) end
		tag.Shown(shownBy(tag, now))

		local isDrawn = not tag.IsHidden and tag.Public() ~= nil
		if isDrawn and not tag.WasDrawn then
			-- Drawn whole from the start (its figures came while it stood shown), it still grows in as a whole.
			if tag.Shown() >= 1 then
				tag.At = now
				tag.Shown(0)
			end
			tag.View.Arrive(not tag.HasArrived)
			tag.HasArrived = true
			tag.NextSweep = nextSweep(now)
		elseif isDrawn and now >= tag.NextSweep then
			tag.View.Sweep()
			tag.NextSweep = nextSweep(now)
		end
		tag.WasDrawn = isDrawn

		local figures = tag.Public()
		local isLive = isDrawn
			and isTitleStep
			and figures ~= nil
			and figures.Title ~= 0
			and (tag.Root.Position - cameraAt).Magnitude < liveDistance
		if isTitleStep then tag.IsTitleLive(isLive) end
		if isLive then tag.TitleClock(now) end
	end
end

HeadTagController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then return end
	character.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	mount(character, player)
end :: TCharacterEvents.OnCharacterAdded

HeadTagController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	local tag = tags[character]
	if not tag then return end
	tags[character] = nil
	if tag.Root == ownRoot then ownRoot = nil end
	tag.Unmount()
end :: TCharacterEvents.OnCharacterRemoving

HeadTagController.OnPlayerDisconnected = function(player: Player)
	publics[player] = nil
end

ServerNetworkProfile.Public.On(
	function(
		player: Player,
		level: number,
		classId: number,
		kills: number,
		bestWave: number,
		gems: number,
		title: number
	)
		if not player or player.Parent ~= Players then return end
		publicOf(player)({
			Level = level,
			ClassId = classId,
			Kills = kills,
			BestWave = bestWave,
			Gems = gems,
			Title = title,
		})
	end
)

HeadTagController.OnStart = function()
	padParts = PadsCore.GetPads()
	RunService.PreRender:Connect(frameLabel("HeadTagController", follow))
end

return Ignis.Register(HeadTagController)
