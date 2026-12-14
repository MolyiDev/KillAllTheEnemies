-- The lobby's leaderboards on this client (LeaderboardsCore): the two boards in the LEADERBOARDS room drawn on their
-- screens (Board), their titles (Sign), each board's #1 of all time on its plinth and, in the room's middle, whoever is
-- #1 of all time on both (Statue), from what LeaderboardService sends. A place without the boards (the AFK world) draws
-- nothing.
--
-- A board stands open with its rows settled: coming near plays no entrance and no sound (the user's, 2026-12-08: it
-- replayed every time they walked by). Only a pick deals the rows in, ticking as they land. Nothing on it moves while
-- nobody is near.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Board = require(script.Board)
local Sign = require(script.Sign)
local Statue = require(script.Statue)
local Types = require(script.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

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
})

local ACCENTS = LeaderboardsCore.ACCENTS

type TView = {
	Board: Types.TBoard,
	Stir: (number) -> (),
	Sign: Sign.TSign,
	Statue: Statue.TStatue?,
	Window: ScrollingFrame?,
	-- The rows of the current deal that have ticked.
	Ticked: number,
	Screen: BasePart?,
}

local LeaderboardController = {}

local views: { [LeaderboardsCore.TStat]: TView } = {}
-- Whoever is #1 of all time on both boards, in the room's middle (Boards.Both).
local grand: Statue.TStatue? = nil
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
		Sign = Sign.New(),
		Statue = nil,
		Window = nil,
		Ticked = 0,
		Screen = nil,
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

local actions: Types.TActions = {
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

	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	-- Everything drawn is made inside one mount: vide's derives need its scope.
	vide.mount(function()
		local root, window = Board.Build(board, actions)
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
				CanvasSize = Board.CANVAS * Board.RESOLUTION,
				create("Frame")({
					Name = "Root",
					Size = UDim2.fromOffset(Board.CANVAS.X, Board.CANVAS.Y),
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = Board.RESOLUTION }),
					root,
				}),
			}),
		}
		if face and face:IsA("BasePart") then table.insert(guis, Sign.Build(board, view.Sign, face)) end
		if pedestal and pedestal:IsA("Model") then
			view.Statue = Statue.New(board.Stat, board.Accent, parts, pedestal)
			if view.Statue and view.Statue.Plate then table.insert(guis, view.Statue.Plate) end
		end
		return guis
	end, playerGui)

	local allTime = board.Rows[1]()
	if view.Statue and allTime then Statue.Show(view.Statue, allTime[1]) end
end

-- The #1 ON BOTH plaque: the one player first on both all-time boards, and both their numbers. The server stands the
-- statue itself; this is only what its plaque reads.
local function showGrand()
	if not grand then return end
	local kills, wave = views.Kills.Board.Rows[1](), views.Wave.Board.Rows[1]()
	local killsFirst, waveFirst = if kills then kills[1] else nil, if wave then wave[1] else nil
	if not (killsFirst and waveFirst and killsFirst.UserId == waveFirst.UserId) then
		Statue.Show(grand, nil)
		return
	end
	local detail = `{Components.Commas(killsFirst.Value)} KILLS  WAVE {Components.Commas(waveFirst.Value)}`
	Statue.Show(grand, killsFirst, detail)
end

local function mountGrand(holder: Instance)
	local pedestal = holder:WaitForChild("Pedestal", Tune.FIND_WAIT)
	if not (pedestal and pedestal:IsA("Model")) then return end
	vide.mount(function()
		grand = Statue.New("Both", ACCENTS.Both, holder, pedestal)
		return if grand and grand.Plate then { grand.Plate } else {}
	end, LocalPlayer:WaitForChild("PlayerGui"))
	showGrand()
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
		SoundsCore.PlayUIClimb("UI.UpgradePick", "Tick", Tune.TICK_PITCH + Tune.TICK_STEP * index)
	end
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
	end

	local stepDt = math.min(dt, UiClock.MAX_STEP)
	for _, view in views do
		if view.Statue then Statue.Step(view.Statue, clock, stepDt, isNear) end
	end
	if grand then Statue.Step(grand, clock, stepDt, isNear) end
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
	for _, view in views do
		Sign.Step(view.Sign, clock)
		if view == ticking then tick(view, now) end
	end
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
	if periodIndex == 1 and view.Statue then Statue.Show(view.Statue, rows[1]) end
	if periodIndex == 1 then showGrand() end
end)

ServerNetworkLeaderboards.Own.On(function(index: number, rank: number, value: number)
	local view, periodIndex = viewOf(index)
	if not view then return end
	view.Board.Own[periodIndex]({ Rank = rank, Value = value })
end)

LeaderboardController.OnStart = function()
	task.spawn(function()
		local parts = findParts()
		if not parts then return end
		for stat, view in views do
			local holder = parts:WaitForChild(stat, Tune.FIND_WAIT)
			if holder then mount(view, holder) end
		end
		local both = parts:WaitForChild("Both", Tune.FIND_WAIT)
		if both then mountGrand(both) end
		RunService.Heartbeat:Connect(frameLabel("LeaderboardController", step))
	end)
end

return Ignis.Register(LeaderboardController)
