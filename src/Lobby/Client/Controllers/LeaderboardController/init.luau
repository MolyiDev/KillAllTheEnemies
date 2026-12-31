-- The lobby's leaderboards on this client (LeaderboardsCore): the three boards in the LEADERBOARDS room drawn on their
-- screens (Board), their titles (Sign) and each board's #1 of all time on its plinth (Statue; the #1 donor's in the
-- room's middle, and the side statues in the grand look while one player is #1 on both), from what LeaderboardService
-- sends. A place without the boards (the AFK world) draws nothing.
--
-- Donating: TOP DONATORS' DONATE, and the prompt at the #1 donor's plinth, open the donate screen (Donate), one of the
-- lobby's screens; a card asks Roblox's purchase dialog for its tier. A donation granted in this lobby (Leaderboards.
-- Donated) rains money over the board and fountains it off the donor's plinth for everybody, says who gave what, and
-- plays the donor's own receipt (ShopController).
--
-- A board stands open with its rows settled: coming near plays no entrance and no sound (the user's, 2026-12-08: it
-- replayed every time they walked by). Only a pick deals the rows in, ticking as they land. Nothing on it moves while
-- nobody is near.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local NameMarksController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.NameMarksController)
local VipController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.VipController)
local HeadTagController = require(script.Parent.HeadTagController)
local LobbyController = require(script.Parent.LobbyController)
local ShopController = require(script.Parent.ShopController)
local WeaponsController = require(script.Parent.WeaponsController)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)
local Board = require(script.Board)
local Donate = require(script.Donate)
local Show = require(script.Show)
local Sign = require(script.Sign)
local Statue = require(script.Statue)
local Types = require(script.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)

local ServerNetworkLeaderboards = NetworkMeta.Server.Leaderboards

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source

local Tune = table.freeze({
	-- A board's clocks run with the camera this close to the room's middle, and stop past FAR.
	NEAR = 75,
	FAR = 95,
	ROOM = Vector3.new(-68, 8, -73),
	LOOK_SECONDS = 0.25,
	-- A board this far from the camera is one picture, and no more from this near (the user:
	-- near 20 studs, "you had to get closer" to read them anyway).
	PICTURE_FROM = 20,
	PICTURE_TO = 18,
	-- The rows that tick as they land, the first at TICK_PITCH and each a step higher.
	TICKS = 10,
	TICK_PITCH = 0.9,
	TICK_STEP = 0.05,
	-- How long a gesture keeps the clock written past its start.
	DEAL_RUN = 3,
	PICK_RUN = 2,
	CHANGE_RUN = 1.2,
	FOUND_RUN = 1.2,
	FIND_WAIT = 20,
	-- The donate screen: his 1920 x 1080 fitted whole, over the lobby's HUD and screens, under the receipt.
	DESIGN = Vector2.new(1920, 1080),
	DISPLAY_ORDER = 30,
	-- A purchase dialog never answered lets its card go after this long (real seconds).
	ASK_WAIT = 60,
	-- The prompt at the #1 donor's plinth: how near it shows.
	PROMPT_DISTANCE = 12,
	PROMPT = "DonatePrompt",
})

local ACCENTS = LeaderboardsCore.ACCENTS

type TView = {
	Board: Types.TBoard,
	Stir: (number) -> (),
	Statue: Statue.TStatue?,
	Window: ScrollingFrame?,
	-- The rows of the current deal that have ticked.
	Ticked: number,
	Screen: BasePart?,
	-- Its surfaces, each with the group its content stands in while it is one picture.
	Pictures: { [SurfaceGui]: CanvasGroup },
	IsPicture: boolean,
}

local LeaderboardController = {}

-- The time left between two boards as they are made.
local MOUNT_GAP_SECONDS = 0.2

local views: { [LeaderboardsCore.TStat]: TView } = {}
local isNear = false
local nextLookAt = 0
local nextSecondAt = 0

local function newBoard(stat: LeaderboardsCore.TStat): Types.TBoard
	local rows, own = {}, {}
	for index in LeaderboardsCore.PERIODS do
		rows[index] = source(nil :: { Types.TRow }?)
		own[index] = source(nil :: Types.TOwn?)
	end
	local slots = table.create(LeaderboardsCore.ROWS)
	for index = 1, LeaderboardsCore.ROWS do
		slots[index] = { Row = source(nil :: Types.TRow?), ChangedAt = source(-math.huge), From = source(0) }
	end
	return {
		Stat = stat,
		Accent = ACCENTS[stat],
		Now = source(UiClock.Now()),
		Period = source(1),
		PickedAt = source(-math.huge),
		DealtAt = source(-math.huge),
		Rows = rows,
		Own = own,
		Slots = slots,
		FoundAt = source(-math.huge),
		SecondsLeft = source(0),
	}
end

for _, stat in LeaderboardsCore.STATS do
	local board = newBoard(stat)
	views[stat] = {
		Board = board,
		Stir = UiClock.Motion(board.Now),
		Statue = nil,
		Window = nil,
		Ticked = 0,
		Screen = nil,
		Pictures = {},
		IsPicture = false,
	}
end

-- Puts the period on show into the row slots. A fresh deal (a pick) lands them all; otherwise a row whose player or number
-- changed is struck and counts from its old number.
local function fill(view: TView, isFresh: boolean)
	local board = view.Board
	local rows = board.Rows[board.Period()]()
	local now = UiClock.Now()
	local isChanged = false
	vide.batch(function()
		for index, slot in board.Slots do
			local new = if rows then rows[index] else nil
			local old = slot.Row()
			if not isFresh and old and new and (old.UserId ~= new.UserId or old.Value ~= new.Value) then
				slot.From(if old.UserId == new.UserId then old.Value else 0)
				slot.ChangedAt(now)
				isChanged = true
			elseif isFresh then
				slot.ChangedAt(-math.huge)
				slot.From(0)
			end
			slot.Row(new)
		end
	end)
	if isChanged then view.Stir(now + Tune.CHANGE_RUN) end
end

local function deal(view: TView, at: number)
	view.Board.DealtAt(at)
	view.Ticked = 0
	fill(view, true)
	view.Stir(at + Tune.DEAL_RUN)
	local window = view.Window
	if window then window.CanvasPosition = Vector2.zero end
end

-- The donate screen's sources, the stir of its clock, and when (real seconds) its purchase dialog was asked for.
local donate: Donate.TState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Asking = source(0),
	AskedAt = source(-math.huge),
	Thanked = source(0),
	ThankedAt = source(-math.huge),
	Total = source(0),
	Rank = source(0),
	Name = LocalPlayer.Name,
	Public = HeadTagController.Public(LocalPlayer),
	IsVip = function(): boolean
		return VipController.IsVip(LocalPlayer.UserId)
	end,
	Mark = function(): NameMarksCore.TMark?
		return NameMarksController.Of(LocalPlayer.UserId)
	end,
}
local stirDonate = UiClock.Motion(donate.Now)
local askedAt = 0
-- The money thrown in the room as a donation is granted, once TOP DONATORS is in.
local show: Show.TShow? = nil

-- Whether the donate screen is up. Reads a vide source, so a view that calls it follows it.
function LeaderboardController.IsDonateOpen(): boolean
	return donate.IsOpen()
end

function LeaderboardController.OpenDonate()
	if donate.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		donate.IsOpen(true)
		donate.ToggledAt(now)
		donate.Thanked(0)
	end)
	CameraController.SetMouseFreed("Donate", true)
	stirDonate(now + Donate.SETTLED)
end

function LeaderboardController.CloseDonate()
	if not donate.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		donate.IsOpen(false)
		donate.ToggledAt(now)
	end)
	CameraController.SetMouseFreed("Donate", false)
	stirDonate(now + Donate.LEAVE_SECONDS)
end

-- In place of whichever lobby screen is up, unless donating is switched off live.
local function askDonate()
	LobbyController.SwapTo(LeaderboardController.OpenDonate, LeaderboardController.IsDonateOpen, ESystems.Donations)
end

-- The tier pressed: Roblox's purchase dialog for it. One at a time; its card holds until the dialog closes.
local function askTier(index: number)
	local tier = DonationsCore.TIERS[index]
	if not tier or tier.ProductId == 0 or donate.Asking() ~= 0 then return end
	if LobbyController.IsClosed(ESystems.Donations) then return end
	local now = UiClock.Now()
	vide.batch(function()
		donate.Asking(index)
		donate.AskedAt(now)
	end)
	askedAt = os.clock()
	stirDonate(now + Donate.SETTLED)
	MarketplaceService:PromptProductPurchase(LocalPlayer, tier.ProductId)
end

-- What this player has given and where it puts them, as the all-time board says.
local function showStanding()
	local view = views.Donations
	local own = if view then view.Board.Own[1]() else nil
	if not own then return end
	vide.batch(function()
		if own.Value ~= donate.Total() then donate.Total(own.Value) end
		if own.Rank ~= donate.Rank() then donate.Rank(own.Rank) end
	end)
end

local actions: Types.TActions = {
	Donate = askDonate,
	Pick = function(board: Types.TBoard, period: number)
		if board.Period() == period then return end
		local view = views[board.Stat]
		local now = UiClock.Now()
		vide.batch(function()
			board.Period(period)
			board.PickedAt(now)
		end)
		deal(view, now)
		view.Stir(now + Tune.PICK_RUN)
	end,
	FindMe = function(board: Types.TBoard)
		local view = views[board.Stat]
		local now = UiClock.Now()
		board.FoundAt(now)
		view.Stir(now + Tune.FOUND_RUN)
		local rows = board.Rows[board.Period()]()
		local window = view.Window
		if not rows or not window then return end
		for index, row in rows do
			if index > LeaderboardsCore.ROWS then break end
			if row.UserId == LocalPlayer.UserId then
				local top, bottom = Board.RowSpan(index)
				Scrollbar.Follow(window, top, bottom)
				return
			end
		end
	end,
}

-- The board's surfaces drawn as one picture each, or piece by piece: the three boards are some 240 draws fewer as
-- pictures, 4 ms of a phone's frame at the spawn (performance/bench/LOOP.md, 2026-12-30), their small marks a little
-- harder.
local function drawAsPicture(view: TView, isOne: boolean)
	view.IsPicture = isOne
	for gui, group in view.Pictures do
		group.Visible = isOne
		local from, to = if isOne then gui else group, if isOne then group else gui
		for _, piece in from:GetChildren() do
			if piece ~= group then piece.Parent = to end
		end
	end
end

-- One board a look: the three in one frame held a phone for 0.1 s.
local function updatePictures(eye: Vector3)
	for _, view in views do
		local screen = view.Screen
		if not screen or not next(view.Pictures) then continue end
		local from = if view.IsPicture then Tune.PICTURE_TO else Tune.PICTURE_FROM
		local isPicture = (screen.Position - eye).Magnitude > from
		if isPicture == view.IsPicture then continue end
		drawAsPicture(view, isPicture)
		return
	end
end

-- Every board's own surfaces, once its parts are in.
local function mount(view: TView, parts: Instance)
	local board = view.Board
	local boardParts = parts:WaitForChild("Board", Tune.FIND_WAIT)
	local signParts = parts:WaitForChild("Sign", Tune.FIND_WAIT)
	local pedestal = parts:WaitForChild("Pedestal", Tune.FIND_WAIT)
	local screen = if boardParts then boardParts:WaitForChild("Screen", Tune.FIND_WAIT) else nil
	local face = if signParts then signParts:WaitForChild("Face", Tune.FIND_WAIT) else nil
	if not (screen and screen:IsA("BasePart")) then return end
	view.Screen = screen
	local canvas = Board.CanvasOf(screen)

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	-- Everything drawn is made inside one mount: vide's derives need its scope.
	vide.mount(function()
		local root, window = Board.Build(board, actions, canvas)
		view.Window = window
		local guis = {
			create("SurfaceGui")({
				Name = `LeaderboardBoard{board.Stat}`,
				Adornee = screen,
				Face = Enum.NormalId.Front,
				ResetOnSpawn = false,
				LightInfluence = 0,
				Brightness = 1.15,
				SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
				CanvasSize = canvas * Board.RESOLUTION,
				create("Frame")({
					Name = "Root",
					Size = UDim2.fromOffset(canvas.X, canvas.Y),
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = Board.RESOLUTION }),
					root,
				}),
			}),
		}
		if face and face:IsA("BasePart") then table.insert(guis, Sign.Build(board, face)) end
		if pedestal and pedestal:IsA("Model") then
			view.Statue = Statue.New(board.Stat, board.Accent, parts, pedestal)
			if view.Statue and view.Statue.Plate then table.insert(guis, view.Statue.Plate) end
		end
		for _, gui in guis do
			view.Pictures[gui] = create("CanvasGroup")({
				Name = "Picture",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = false,
				Parent = gui,
			})
		end
		return guis
	end, playerGui)

	local allTime = board.Rows[1]()
	if view.Statue and allTime then Statue.Show(view.Statue, allTime[1]) end
	if board.Stat ~= "Donations" then return end

	-- The money a donation throws, and the way to the donate screen at the #1 donor's plinth (made here, on this
	-- client: what it opens is this client's alone).
	local stand = if pedestal then pedestal:FindFirstChild("Stand") else nil
	show = Show.New(screen, if stand and stand:IsA("BasePart") then stand else nil)
	local plate = if pedestal then pedestal:FindFirstChild("Plate") else nil
	if not (plate and plate:IsA("BasePart")) then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Tune.PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = "Donate"
	prompt.ObjectText = LeaderboardsCore.TITLES.Donations
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Tune.PROMPT_DISTANCE
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Triggered:Connect(askDonate)
	prompt.Parent = plate
end

-- One player first on both all-time play boards stands on both side plinths in the grand look, both their numbers on
-- each plaque; otherwise each side statue is its own board's.
local function showDouble()
	local kills, wave = views.Kills, views.Wave
	local killsRows, waveRows = kills.Board.Rows[1](), wave.Board.Rows[1]()
	local killsFirst = if killsRows then killsRows[1] else nil
	local waveFirst = if waveRows then waveRows[1] else nil
	-- Both their numbers on each plaque while one player is first on both; nil: each statue its own board's number.
	local detail = nil
	if killsFirst and waveFirst and killsFirst.UserId == waveFirst.UserId then
		detail = Translate.F("{kills} KILLS  WAVE {wave}", {
			kills = Components.Commas(killsFirst.Value),
			wave = Components.Commas(waveFirst.Value),
		})
	end
	for _, view in { kills, wave } do
		local statue = view.Statue
		if not statue then continue end
		local rows = view.Board.Rows[1]()
		Statue.SetLook(statue, if detail then "Both" else view.Board.Stat, isNear)
		Statue.Show(statue, if rows then rows[1] else nil, detail)
	end
end

local function findParts(): Instance?
	local lobby = Workspace:WaitForChild("Lobby", 15)
	local map = lobby and lobby:WaitForChild("Map", 15)
	local buildings = map and map:WaitForChild("Buildings", 15)
	local building = buildings and buildings:WaitForChild("LEADERBOARDS", 15)
	return building and building:WaitForChild("Boards", 15)
end

-- The view whose screen is nearest the camera: the one whose rows tick.
local function nearest(eye: Vector3): TView?
	local best, bestDistance = nil, math.huge
	for _, view in views do
		local screen = view.Screen
		local distance = if screen then (screen.Position - eye).Magnitude else math.huge
		if distance < bestDistance then
			best, bestDistance = view, distance
		end
	end
	return best
end

local function tick(view: TView, now: number)
	local board = view.Board
	local rows = board.Rows[board.Period()]()
	local count = math.min(if rows then #rows else 0, Tune.TICKS)
	-- A deal that landed while nobody was near (or none yet) is over: its ticks are not played late, all in one frame.
	if now > board.DealtAt() + Tune.DEAL_RUN then
		view.Ticked = math.max(view.Ticked, count)
		return
	end

	while view.Ticked < count do
		local index = view.Ticked + 1
		if now < Board.LandedAt(board.DealtAt(), index) then return end
		view.Ticked = index
		uiSounds.Tick(Tune.TICK_PITCH + Tune.TICK_STEP * index)
	end
end

-- The donate screen's frame: its clock while it is up (the bills breathe) or leaving, a dialog that never answered let
-- go.
local function stepDonate()
	local now = UiClock.Now()
	if donate.IsOpen() then stirDonate(now + 0.5) end
	if donate.Asking() ~= 0 and os.clock() - askedAt > Tune.ASK_WAIT then donate.Asking(0) end
end

local function updateDonateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	donate.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

local function step(dt: number)
	local now = UiClock.Now()
	local clock = os.clock()
	local eye = Workspace.CurrentCamera.CFrame.Position
	if clock >= nextLookAt then
		nextLookAt = clock + Tune.LOOK_SECONDS
		local distance = (eye - Tune.ROOM).Magnitude
		if not isNear and distance < Tune.NEAR then
			isNear = true
		elseif isNear and distance > Tune.FAR then
			isNear = false
		end
		updatePictures(eye)
	end

	local stepDt = math.min(dt, UiClock.MAX_STEP)
	for _, view in views do
		if view.Statue then Statue.Step(view.Statue, clock, stepDt, isNear) end
	end
	if not isNear then return end

	if clock >= nextSecondAt then
		nextSecondAt = clock + 1
		local serverNow = Workspace:GetServerTimeNow()
		for _, view in views do
			local board = view.Board
			local period = LeaderboardsCore.PERIODS[board.Period()]
			local left = LeaderboardsCore.SecondsLeft(period, serverNow)
			-- Only the countdown reads it: the clock is not stirred for it, or every row would be worked out again.
			local seconds = if left == math.huge then 0 else math.ceil(left)
			if seconds ~= board.SecondsLeft() then board.SecondsLeft(seconds) end
		end
	end

	local ticking = nearest(eye)
	if ticking then tick(ticking, now) end
end

-- The view and period (1 AllTime, 2 Weekly, 3 Daily) of board `index` on the wire.
local function viewOf(index: number): (TView?, number)
	local stat = LeaderboardsCore.Board(index)
	return if stat then views[stat] else nil, (index - 1) % #LeaderboardsCore.PERIODS + 1
end

ServerNetworkLeaderboards.Board.On(function(index: number, userIds: { number }, names: { string }, values: { number })
	local view, periodIndex = viewOf(index)
	if not view then return end

	local rows = table.create(#userIds)
	for row, userId in userIds do
		rows[row] = { UserId = userId, Name = names[row] or "", Value = values[row] or 0 }
	end
	view.Board.Rows[periodIndex](rows)
	if view.Board.Period() == periodIndex then fill(view, false) end
	if periodIndex ~= 1 then return end
	if view.Statue then Statue.Show(view.Statue, rows[1]) end
	if view.Board.Stat ~= "Donations" then showDouble() end
end)

ServerNetworkLeaderboards.Own.On(function(index: number, rank: number, value: number)
	local view, periodIndex = viewOf(index)
	if not view then return end
	view.Board.Own[periodIndex]({ Rank = rank, Value = value })
	if view.Board.Stat == "Donations" and periodIndex == 1 then showStanding() end
end)

-- A donation granted in this lobby: the money in the room for everybody near, who gave what for everybody else, and
-- the donor's own card struck and their receipt.
ServerNetworkLeaderboards.Donated.On(function(userId: number, name: string, robux: number, total: number)
	local tier, tierIndex = DonationsCore.TierOf(robux)
	if show and isNear then
		Show.Play(show, robux)
		uiSounds.Reward(tier.Rarity)
	end
	if userId ~= LocalPlayer.UserId then
		LobbyController.ShowToast(
			Translate.F("{name} donated {robux} Robux. Thank you!", { name = name, robux = Components.Commas(robux) })
		)
		return
	end

	local now = UiClock.Now()
	vide.batch(function()
		donate.Thanked(tierIndex)
		donate.ThankedAt(now)
		donate.Total(math.max(donate.Total(), total))
	end)
	stirDonate(now + Donate.SETTLED)
	ShopController.Thank(robux, total)
end)

-- The donate screen, one of the lobby's screens (LobbyController.AddScreen), drawn only while up or leaving.
local function mountDonate()
	WeaponsController.DonateAsked:Connect(askDonate)
	LobbyController.AddScreen({ IsOpen = LeaderboardController.IsDonateOpen, Close = LeaderboardController.CloseDonate })
	PromptController.Draw(Tune.PROMPT, EIcons.DonateBill)
	GamepadController.Screen({
		IsOpen = LeaderboardController.IsDonateOpen,
		Close = LeaderboardController.CloseDonate,
		Bench = { Open = LeaderboardController.OpenDonate },
		First = GamepadController.FirstIn("Donate", { "Button", "Exit" }),
		Root = GamepadController.RootOf("Donate"),
		Gui = "Donate",
	})
	Kept.Mount(function()
		local isDrawn = vide.derive(function(): boolean
			return donate.IsOpen() or donate.Now() - donate.ToggledAt() < Donate.LEAVE_SECONDS
		end)
		return create("ScreenGui")({
			Name = "Donate",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			Donate.Build(donate, { Close = LeaderboardController.CloseDonate, Ask = askTier }),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), LeaderboardController.IsDonateOpen)

	RunService.PreRender:Connect(frameLabel("LeaderboardDonate", stepDonate))
	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateDonateScale)
	updateDonateScale()
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number)
		if userId ~= LocalPlayer.UserId or not DonationsCore.ByProduct[productId] then return end
		donate.Asking(0)
	end)
end

LeaderboardController.OnStart = function()
	-- The boards hang in a room of their own: made once the loading screen lifts, a moment apart, so none holds it up.
	LoadingGate.OnLifted(function()
		local parts = findParts()
		if not parts then return end
		for stat, view in views do
			local holder = parts:WaitForChild(stat, Tune.FIND_WAIT)
			if holder then mount(view, holder) end
			task.wait(MOUNT_GAP_SECONDS)
		end
		showDouble()
		RunService.Heartbeat:Connect(frameLabel("LeaderboardController", step))
	end)
	mountDonate()
end

return Ignis.Register(LeaderboardController)
