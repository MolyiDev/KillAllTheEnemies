-- Covers the screen when this client is teleported (a pad's party into a run, a run back to the lobby, the AFK world
-- and back): the loading screen's squares close in over the game, its title deals in over where the player is going,
-- and a still copy of it becomes the teleport GUI that the next place's LoadingScreen.client picks up, so the place
-- change reads as one screen. Every teleport is started by the server, so the cover goes up on Player.OnTeleport.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local LoadingScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingScreen)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)

local Player = Players.LocalPlayer

local TeleportCoverController = {}

-- LoadingScreen.client's: over every screen the places draw, only the console's over it.
local DISPLAY_ORDER = 50_000

local gui: ScreenGui? = nil
local screen: LoadingScreen.TLoadingScreen? = nil
-- os.clock before which a teleport's cover waits (HoldUntil), and the cover waiting for it.
local holdUntil = 0
local heldCover: thread? = nil
-- What a teleport that leaves before its cover is up carries (plainGui, then the join's own screen).
local resting: ScreenGui? = nil
-- What a teleport would carry now, laid out again as the screen turns or is resized.
local carried: ScreenGui? = nil

local function screenGui(name: string): ScreenGui
	local made = Instance.new("ScreenGui")
	made.Name = name
	made.DisplayOrder = DISPLAY_ORDER
	made.IgnoreGuiInset = true
	made.ScreenInsets = Enum.ScreenInsets.None
	made.ResetOnSpawn = false
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return made
end

-- Hands the engine a copy of `made`, a still picture, fitted to the screen as it is now: a teleport that fails may take
-- what it was given.
local function give(made: ScreenGui)
	carried = made
	LoadingScreen.Fit(made, Workspace.CurrentCamera.ViewportSize)
	TeleportService:SetTeleportGui(made:Clone())
end

-- `made` is what a teleport carries until its cover is up.
local function rest(made: ScreenGui)
	resting = made
	give(made)
end

-- Until the join's screen is drawn: the screen's flat base rather than Roblox's default.
local function plainGui(): ScreenGui
	local plain = screenGui("LoadingPlain")
	local base = Instance.new("Frame")
	base.Name = "Base"
	base.Size = UDim2.fromScale(1, 1)
	base.BackgroundColor3 = LoadingScreen.BASE
	base.BorderSizePixel = 0
	base.Parent = plain
	return plain
end

-- The teleport carries a still copy of `from`, once its title is up and while `isStill` it is the one on the screen.
local function carry(from: LoadingScreen.TLoadingScreen, isStill: () -> boolean)
	task.spawn(function()
		from.WaitReady()
		if not isStill() then return end
		local snapshot = from.Snapshot()
		if snapshot then give(snapshot) end
	end)
end

-- The join's own screen kept as it stands once its title is up. A pad's launch holds its cover until the pods have
-- fallen, and its teleport may be gone by then: on the flat base alone, a phone showed nothing for 14 s.
local function keepJoiningAsync()
	while not LoadingGate.Screen and not LoadingGate.IsLifted do
		task.wait()
	end
	local joining = LoadingGate.Screen
	if not joining then return end
	joining.WaitReady()
	if LoadingGate.Screen ~= joining then return end
	local snapshot = joining.Snapshot()
	if snapshot then rest(snapshot) end
end

-- Puts the cover up over the game with `words` over the bar, and hands the teleport a still copy once its title is
-- up. A cover already up stays as it is. Gone before the join's own screen has lifted (a new player on to the tutorial),
-- that screen is the cover: a second one closed in over the same title.
function TeleportCoverController.Cover(words: string)
	if screen then return end
	local joining = LoadingGate.Screen
	if joining and not LoadingGate.IsLifted then
		carry(joining, function(): boolean
			return LoadingGate.Screen == joining
		end)
		return
	end
	-- Roblox draws the chat over the cover: on again as it leaves.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
	local made = screenGui("TeleportCover")
	made.Parent = Player:WaitForChild("PlayerGui")
	local current = LoadingScreen.new(made, { Mode = "Cover", Text = words })
	gui = made
	screen = current
	SoundsCore.SetHushed("Teleport", true)
	carry(current, function(): boolean
		return screen == current
	end)
end

-- A teleport starting before `osClock` puts its cover up only then: the lobby's launch sends its party on as the pods
-- drop, so the run's server boots under the fall, and the fall stays in view. 0 lets the next cover go up at once.
function TeleportCoverController.HoldUntil(osClock: number)
	holdUntil = osClock
end

-- A teleport that did not happen hands the game back: the cover leaves the way every loading screen does.
function TeleportCoverController.Uncover()
	if heldCover then
		task.cancel(heldCover)
		heldCover = nil
	end
	local current = screen
	local made = gui
	if not current or not made then return end
	screen = nil
	gui = nil
	SoundsCore.SetHushed("Teleport", false)
	if resting then rest(resting) end
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
	current.Leave(nil, function()
		made:Destroy()
	end)
end

local function wordsFor(placeId: number): string
	if placeId == EPlaceIds.Lobby then return Translate.Mark("RETURNING TO THE LOBBY") end
	-- The AFK world moving an idle player on to another of its servers.
	if placeId == game.PlaceId then return Translate.Mark("MOVING TO A NEW SERVER") end
	if placeId == EPlaceIds.Afk then return Translate.Mark("ENTERING THE AFK WORLD") end
	return Translate.Mark("ENTERING THE RUN")
end

TeleportCoverController.OnStart = function()
	rest(plainGui())
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		if carried then give(carried) end
	end)
	task.spawn(keepJoiningAsync)
	Player.OnTeleport:Connect(function(teleportState: Enum.TeleportState, placeId: number)
		if teleportState == Enum.TeleportState.RequestedFromServer or teleportState == Enum.TeleportState.Started then
			local waitSeconds = holdUntil - os.clock()
			if waitSeconds <= 0 then
				TeleportCoverController.Cover(wordsFor(placeId))
			elseif not heldCover then
				heldCover = task.delay(waitSeconds, function()
					heldCover = nil
					TeleportCoverController.Cover(wordsFor(placeId))
				end)
			end
		elseif teleportState == Enum.TeleportState.Failed then
			TeleportCoverController.Uncover()
		end
	end)
end

return Ignis.Register(TeleportCoverController)
