-- The orders screen (OrdersCore's boards, called ORDERS on screen): the daily and weekly boards, opened from the
-- lobby's ORDERS card. An order's prizes wait from the moment it is finished in a match (OrderProgressService) until
-- its player looks at its board here: nothing is pressed, the look itself gets them (Orders.Seen, paid by the server
-- from the save) and replays what happened since the last one (Parts.Replay), the bars filling, each order finished
-- since stamped COMPLETE and its prizes flashing, the Gems flying into the HUD's counter and the XP into the level
-- plate's bar (prizeFlights), held back from the HUD (HeldGems, HeldXp) only while they fly. While it is up the world
-- behind is blurred and heard under water.
--
-- Its third tab is the achievements', which AchievementsController owns whole: this tells it when it is on show and
-- counts what waits and what flies with the orders' own, so the lobby asks one controller.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local AchievementsController = require(script.Parent.AchievementsController)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Types = require(script.Types)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local NetworkMetaTypes = require(ReplicatedStorage.Types.NetworkMetaTypes)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local heldPrizes = require(script.Parent.Parent.Utils.heldPrizes)
local prizeFlights = require(script.Parent.Parent.Utils.prizeFlights)

local ServerNetworkOrders = NetworkMeta.Server.Orders
local ClientNetworkOrders = NetworkMeta.Client.Orders
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create

type TWireBoard = NetworkMetaTypes.Server_Orders_OrderBoard
-- One beat of a replay: a card dealt in, a stamp landing, a prize thrown (slot EARLIER: Nth 1 its Gems, 2 its XP).
type TJob = {
	At: number,
	Kind: "Deal" | "Stamp" | "Prize",
	Board: number,
	Slot: number,
	Nth: number,
}

local Tune = table.freeze({
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- Above the lobby's HUD, under the level plate and the Gems counter (7): they stay lit over the dim, so what a
	-- order pays is seen landing in them.
	DISPLAY_ORDER = 5,
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a replay's last beat: the flights and the last flash.
	TAIL_SECONDS = 2.4,
	-- Ticks closer together than this are one: five bars fill over each other.
	TICK_GAP = 0.035,
	-- About how many a filling plays: they climb over all of it (uiSounds.Count).
	TICKS = 14,
})

-- The slot of what orders of earlier boards pay, all together.
local EARLIER = OrdersCore.BOARD_SIZE + 1
-- Where that flies from: the middle of the words that say so, on his 1920 x 1080 (Screen's Info).
local EARLIER_FROM = Vector2.new(1640, 171)

-- A board's stamp, by board.
local STAMP_SOUNDS = table.freeze({ "StampDaily", "StampWeekly" })

local OrdersController = {}

local state: Types.TOrdersState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	OpenedAt = source(-math.huge),
	Board = source(1),
	BoardAt = source(-math.huge),
	Boards = source({} :: { Types.TBoardView }),
	SecondsLeft = source(0),
	Replays = source({} :: { [number]: Types.TReplay }),
	EarlierGot = source({} :: { [number]: number }),
}

local stir = UiClock.Motion(state.Now)

-- What the looks have asked for and is still to land, by keyOf (heldPrizes), and how it flies: a payout a slot and one
-- for the earlier boards' orders, shared by the two boards.
local held = heldPrizes.New()
local flights = prizeFlights.New(held, EARLIER)
-- The boards as the server last told them.
local told: { TWireBoard }? = nil

-- The beats still to play, soonest first.
local jobs: { TJob } = {}
-- The prize pictures each card's payout flies out of, by board, slot and prize order.
local pictures: { { [number]: { [number]: GuiObject } } } = { {}, {} }

-- The whole count each filling card showed last frame, by slot (none yet: what it fills from): a change ticks. And when
-- one last did.
local shownCounts: { [number]: number } = {}
local lastTickAt = -math.huge

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function OrdersController.IsOpen(): boolean
	return state.IsOpen()
end

-- How many orders and achievements wait to be got: the ORDERS card wears the count. Reads a vide source.
function OrdersController.UnseenCount(): number
	local count = AchievementsController.UnseenCount()
	for _, view in state.Boards() do
		count += Parts.UnseenCount(view)
	end

	return count
end

-- The XP they will give. Reads a vide source.
function OrdersController.WaitingXp(): number
	local xp = AchievementsController.WaitingXp()
	for _, view in state.Boards() do
		for slot, id in view.Ids do
			if Parts.IsWaiting(view, slot) then
				xp += PrizesCore.AmountOf(OrdersCore.ById[id].Prizes, "Xp")
			end
		end
		for _, id in view.Earlier do
			xp += PrizesCore.AmountOf(OrdersCore.ById[id].Prizes, "Xp")
		end
	end

	return xp
end

-- The Gems the screen's orders and achievements have paid that are still in the air to the HUD's counter: it shows that
-- many fewer. Reads a vide source.
function OrdersController.HeldGems(): number
	return held.Gems() + AchievementsController.HeldGems()
end

-- The XP they have paid that is still in the air to the level plate. Reads a vide source.
function OrdersController.HeldXp(): number
	return held.Xp() + AchievementsController.HeldXp()
end

-- Whether their Gems are landing in the counter now. Reads a vide source.
function OrdersController.IsLandingGems(): boolean
	return flights.IsLandingGems() or AchievementsController.IsLandingGems()
end

-- Where the Gems fly to: the glyph on the HUD's Gems counter.
function OrdersController.SetGemsTarget(glyph: GuiObject)
	flights.SetGemsTarget(glyph)
	AchievementsController.SetGemsTarget(glyph)
end

-- Where the XP flies to: the level plate's bar.
function OrdersController.SetXpTarget(bar: GuiObject)
	flights.SetXpTarget(bar)
	AchievementsController.SetXpTarget(bar)
end

local function secondsLeftOf(board: number): number
	local view = state.Boards()[board]
	return if view then math.max(0, math.ceil(view.EndsAt - os.clock())) else 0
end

-- A slot's place in `held`: each board has its own.
local function keyOf(board: number, slot: number): number
	return board * 10 + slot
end

-- The beats of `replay` (board `board`), in order.
local function schedule(board: number, replay: Types.TReplay)
	local Beat = Parts.Beat
	if replay.IsNew then
		for slot = 1, OrdersCore.BOARD_SIZE do
			local at = replay.DealAt + Beat.DEAL_DELAY + Beat.DEAL_STAGGER * (slot - 1)
			table.insert(jobs, { At = at, Kind = "Deal", Board = board, Slot = slot, Nth = 0 })
		end
	end
	if state.EarlierGot()[board] then
		for nth = 1, 2 do
			table.insert(
				jobs,
				{ At = Parts.EarlierAt(replay), Kind = "Prize", Board = board, Slot = EARLIER, Nth = nth }
			)
		end
	end
	for slot, at in replay.StampAt do
		table.insert(jobs, { At = at + Stamp.LANDS_AFTER, Kind = "Stamp", Board = board, Slot = slot, Nth = 0 })
		local order = OrdersCore.ById[replay.Ids[slot]]
		for nth in if order then order.Prizes else {} do
			table.insert(jobs, { At = Parts.PrizeAt(at, nth), Kind = "Prize", Board = board, Slot = slot, Nth = nth })
		end
	end
	table.sort(jobs, function(a: TJob, b: TJob): boolean
		return a.At < b.At
	end)
	stir(replay.EndsAt + Tune.TAIL_SECONDS)
end

-- Whether two boards hold the same orders in the same places.
local function isSameDeal(ids: { number }, others: { number }): boolean
	if #ids ~= #others then return false end
	for slot, id in ids do
		if others[slot] ~= id then return false end
	end

	return true
end

-- Looks at board `board`: the server pays what waits on it (the State it answers with says so), and until that is back
-- the same is written here, so a look opened again meanwhile does not play it twice.
local function ask(board: number, view: Types.TBoardView, replay: Types.TReplay)
	for slot = 1, EARLIER do
		held.Drop(keyOf(board, slot))
	end
	for slot in replay.StampAt do
		local id = view.Ids[slot]
		local prizes = OrdersCore.ById[id].Prizes
		held.Ask(keyOf(board, slot), { id }, PrizesCore.AmountOf(prizes, "Gems"), PrizesCore.AmountOf(prizes, "Xp"))
	end
	if view.Earlier[1] then
		local gems, xp = 0, 0
		for _, id in view.Earlier do
			gems += PrizesCore.AmountOf(OrdersCore.ById[id].Prizes, "Gems")
			xp += PrizesCore.AmountOf(OrdersCore.ById[id].Prizes, "Xp")
		end
		held.Ask(keyOf(board, EARLIER), view.Earlier, gems, xp)
	end
	ClientNetworkOrders.Seen.Fire(board)

	local seen = table.clone(view)
	seen.Seen = table.clone(view.Progress)
	seen.Earlier = {}
	local updated = table.clone(state.Boards())
	updated[board] = seen
	state.Boards(updated)
end

-- Starts board `board`'s replay at `at`, unless it has one for the orders on it now.
local function startReplay(board: number, at: number)
	local view = state.Boards()[board]
	if not view then return end
	local replays = state.Replays()
	local current = replays[board]
	if current and isSameDeal(current.Ids, view.Ids) then return end

	local replay = Parts.Replay(view, at)
	local updated = table.clone(replays)
	updated[board] = replay
	state.Replays(updated)
	local got = table.clone(state.EarlierGot())
	got[board] = if view.Earlier[1] then #view.Earlier else nil
	state.EarlierGot(got)
	-- What the orders it had before were still to play goes with them.
	for index = #jobs, 1, -1 do
		if jobs[index].Board == board then table.remove(jobs, index) end
	end
	schedule(board, replay)
	if Parts.HasNews(view) then ask(board, view, replay) end
end

-- Where a prize flies from: its picture on the card, or for the ones of earlier boards the words that say so. nil: off
-- the screen.
local function fromOf(job: TJob): Vector2?
	if job.Slot == EARLIER then
		local viewport = Workspace.CurrentCamera.ViewportSize
		return viewport / 2 + (EARLIER_FROM - Tune.DESIGN / 2) * state.Scale()
	end
	local bySlot = pictures[job.Board][job.Slot]
	local picture = if bySlot then bySlot[job.Nth] else nil
	if not picture or not picture.Parent then return nil end
	return picture.AbsolutePosition + picture.AbsoluteSize / 2
end

-- The Gems or XP of prize `nth` on a stamped card on show, thrown out of its picture; nowhere to fly, let through.
local function pay(job: TJob, now: number)
	local isEarlier = job.Slot == EARLIER
	local view = state.Boards()[job.Board]
	local order = if view and not isEarlier then OrdersCore.ById[view.Ids[job.Slot]] else nil
	local prize = if order then order.Prizes[job.Nth] else nil
	if not prize and not isEarlier then return end
	local isGems = if prize then prize.Kind == "Gems" else job.Nth == 1
	local isXp = if prize then prize.Kind == "Xp" else job.Nth == 2
	if not isGems and not isXp then return end

	flights.Throw(if isGems then "Gems" else "Xp", { keyOf(job.Board, job.Slot) }, job.Slot, fromOf(job), now)
end

-- Plays every beat due by `now`; with the screen shut, every beat left, silently (its prizes let through).
local function playJobs(now: number)
	local isOpen = state.IsOpen()
	while jobs[1] and (not isOpen or now >= jobs[1].At) do
		local job = table.remove(jobs, 1) :: TJob
		local isShown = isOpen and state.Board() == job.Board
		if job.Kind == "Deal" then
			if isShown then uiSounds.Play("Deal") end
		elseif job.Kind == "Stamp" then
			if isShown then SoundsCore.PlayUINamed("UI.Order", STAMP_SOUNDS[job.Board] or "StampDaily") end
		elseif isShown then
			pay(job, now)
		else
			held.LetThrough(keyOf(job.Board, job.Slot))
		end
	end
end

-- A tick as each filling bar on show reaches another whole count, higher the fuller they are.
local function tickFills(now: number)
	local replay = state.Replays()[state.Board()]
	local view = state.Boards()[state.Board()]
	if not replay or not view then return end
	local t = (now - replay.FillAt) / Parts.Beat.FILL
	if t < 0 or t > 1.05 then return end
	local share = Parts.FillCurve(t)
	for slot in view.Ids do
		local progress = view.Progress[slot] or 0
		local from = math.min(replay.From[slot] or progress, progress)
		if from >= progress then continue end
		local shown = math.floor(from + (progress - from) * share + 1e-6)
		if shown == (shownCounts[slot] or math.floor(from)) then continue end
		shownCounts[slot] = shown
		if now - lastTickAt < Tune.TICK_GAP then continue end
		lastTickAt = now
		uiSounds.Count(share * (Tune.TICKS - 1), Tune.TICKS)
	end
end

-- The tab a look opens on: the one on show, unless only another has news; the orders' before the achievements', whose
-- moments are the bigger.
local function boardToShow(): number
	local board = state.Board()
	local views = state.Boards()
	if Parts.HasNews(views[board]) then return board end
	for index, view in views do
		if Parts.UnseenCount(view) > 0 then return index end
	end

	return if AchievementsController.UnseenCount() > 0 then Parts.ACHIEVEMENTS else board
end

-- `achievement`: the Name of one to open on, in the ACHIEVEMENTS tab, whatever else has news.
function OrdersController.Open(achievement: string?)
	if state.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsOpen(true)
		state.ToggledAt(now)
		state.OpenedAt(now)
		state.Replays({})
		state.Board(if achievement then Parts.ACHIEVEMENTS else boardToShow())
		state.SecondsLeft(secondsLeftOf(state.Board()))
		AchievementsController.SetOpen(true, now)
		AchievementsController.SetShown(state.Board() == Parts.ACHIEVEMENTS, now, achievement)
		startReplay(state.Board(), now)
	end)
	table.clear(shownCounts)
	stir(now + Screen.OPEN_SECONDS)
	SoundsCore.SetMuffled("Orders", true)
	BlurController.SetBlurred("Orders", true)
end

function OrdersController.Close()
	if not state.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(now)
		AchievementsController.SetOpen(false, now)
		AchievementsController.SetShown(false, now)
	end)
	-- What was still to play is let through: it was paid as the look began.
	playJobs(now)
	stir(now + Tune.LEAVE_SECONDS)
	SoundsCore.SetMuffled("Orders", false)
	BlurController.SetBlurred("Orders", false)
end

local actions: Types.TOrdersActions = {
	Close = OrdersController.Close,
	PickBoard = function(board: number)
		if state.Board() == board then return end
		local now = UiClock.Now()
		vide.batch(function()
			state.Board(board)
			state.BoardAt(now)
			state.SecondsLeft(secondsLeftOf(board))
			AchievementsController.SetShown(board == Parts.ACHIEVEMENTS, now)
			startReplay(board, now)
		end)
		table.clear(shownCounts)
		stir(now + Screen.OPEN_SECONDS)
	end,
	MarkPrize = function(board: number, slot: number, nth: number, picture: GuiObject)
		local bySlot = pictures[board][slot]
		if not bySlot then
			bySlot = {}
			pictures[board][slot] = bySlot
		end
		bySlot[nth] = picture
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- The tab `step` on from the one up, round past the end (the pad's shoulders).
function OrdersController.TurnTab(step: number)
	if not state.IsOpen() then return end
	actions.PickBoard((state.Board() - 1 + step) % Parts.ACHIEVEMENTS + 1)
end

-- The newest State onto the screen. A board dealt again while the screen is up replays as new. While orders are
-- switched off nothing is paid: what waits is not shown, and is there once they are back on.
local function apply()
	local wires = told
	if not wires then return end
	local isOn = SwitchesCore.IsSystemOn(ESystems.Orders)
	local now = os.clock()
	local views = table.create(#OrdersCore.BOARDS)
	local size = OrdersCore.BOARD_SIZE
	for board, wire in wires do
		views[board] = {
			Ids = table.move(wire.Ids, 1, size, 1, {}),
			Progress = table.move(wire.Progress, 1, size, 1, {}),
			Claimed = table.move(wire.Claimed, 1, size, 1, {}),
			Seen = if wire.Seen then table.move(wire.Seen, 1, size, 1, {}) else nil,
			-- After the board's own.
			Earlier = table.move(wire.Ids, size + 1, #wire.Ids, 1, {}),
			EndsAt = now + wire.SecondsLeft,
		}
		if isOn then continue end
		views[board].Seen = views[board].Progress
		views[board].Earlier = {}
	end
	local waiting = {}
	for _, view in views do
		for slot, id in view.Ids do
			if Parts.IsWaiting(view, slot) then waiting[id] = true end
		end
		for _, id in view.Earlier do
			waiting[id] = true
		end
	end

	local function isWaiting(id: number): boolean
		return waiting[id] == true
	end

	vide.batch(function()
		state.Boards(views)
		state.SecondsLeft(secondsLeftOf(state.Board()))
		if isOn then held.Settle(isWaiting) end
		if state.IsOpen() then startReplay(state.Board(), UiClock.Now()) end
	end)
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

OrdersController.OnStart = function()
	-- On a pad: the selection on its first card as it opens, B shuts it, LB / RB turn its tabs.
	GamepadController.Screen({
		IsOpen = OrdersController.IsOpen,
		Close = OrdersController.Close,
		Bench = {
			Open = function()
				OrdersController.Open()
			end,
		},
		First = GamepadController.FirstIn("Orders", { "Order1", "Achievement1", "Exit" }),
		-- The cards under the selection go with their tab: it lands on the new one's first.
		Refocus = function(): number
			return state.Board()
		end,
		Prev = function()
			OrdersController.TurnTab(-1)
		end,
		Next = function()
			OrdersController.TurnTab(1)
		end,
		Root = GamepadController.RootOf("Orders"),
		Gui = "Orders",
		Tabs = { First = "Tab1", Last = "Tab3" },
	})
	-- Over it, a weapon won waiting for its answer: A on AWESOME!, EQUIP on its left, B as AWESOME!. LB / RB turn nothing
	-- here, or they took the selection back to the screen under it.
	local function stay() end
	GamepadController.Screen({
		Name = "AchievementPrize",
		IsOpen = AchievementsController.IsAsking,
		Close = AchievementsController.Dismiss,
		First = GamepadController.FirstIn("Reveal", { "Continue" }),
		Prev = stay,
		Next = stay,
		Root = GamepadController.RootOf("Reveal"),
	})
	Kept.Mount(function()
		-- Drawn only while it is up, still leaving, or its prizes are still in the air: shut, it costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen()
				or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
				or flights.IsPayingOut()
				or AchievementsController.IsPayingOut()
		end)

		return create("ScreenGui")({
			Name = "Orders",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			-- His 1920 x 1080, scaled whole into the middle of the screen.
			create("Frame")({
				Name = "Root",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = state.Scale }),
				Screen.Build(state, actions, AchievementsController),
			}),
			flights.Build(state.Scale, OrdersController.HeldXp),
			AchievementsController.BuildPayouts(state.Scale, OrdersController.HeldXp),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), state.IsOpen, true)

	RunService.PreRender:Connect(frameLabel("OrdersController", function()
		local now = UiClock.Now()
		if jobs[1] then playJobs(now) end
		if state.IsOpen() then
			local left = secondsLeftOf(state.Board())
			if left ~= state.SecondsLeft() then state.SecondsLeft(left) end
			tickFills(now)
		end

		flights.Step(now)
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

ServerNetworkOrders.State.On(function(daily: TWireBoard, weekly: TWireBoard)
	told = { daily, weekly }
	apply()
end)

SwitchesCore.Observe(apply)

return Ignis.Register(OrdersController)
