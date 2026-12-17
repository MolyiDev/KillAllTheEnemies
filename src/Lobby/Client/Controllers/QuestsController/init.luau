-- The missions screen (QuestsCore's boards, called MISSIONS on screen): the daily and weekly boards, opened from the
-- lobby's MISSIONS card. A mission pays the moment it is finished in a match (QuestProgressService), so there is
-- nothing to claim here: the first look at a board replays what happened since the last (Parts.Replay), its bars
-- filling, each mission finished since stamped COMPLETE and its prizes flashing, the Gems flying into the HUD's
-- counter and the XP into the level plate's bar (GemPayout). Until then both are held back from the HUD (HeldGems,
-- HeldXp), from the moment the lobby learns of them, so the counter climbs only as they land. Once a board's replay has
-- played the server is told it was seen (Quests.Seen). While it is up the world behind is blurred and heard under
-- water.
--
-- Its third tab is the achievements', which AchievementsController owns whole: this tells it when it is on show and
-- counts what it holds back with the missions' own, so the lobby asks one controller.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local AchievementsController = require(script.Parent.AchievementsController)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Types = require(script.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local NetworkMetaTypes = require(ReplicatedStorage.Types.NetworkMetaTypes)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkQuests = NetworkMeta.Server.Quests
local ClientNetworkQuests = NetworkMeta.Client.Quests
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create

type TWireBoard = NetworkMetaTypes.Server_Quests_QuestBoard
-- One beat of a replay: a card dealt in, a stamp landing, a prize paid, the board told seen.
type TJob = {
	At: number,
	Kind: "Deal" | "Stamp" | "Prize" | "Seen",
	Board: number,
	Slot: number,
	Order: number,
}

local Tune = table.freeze({
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- Above the lobby's HUD, under the level plate and the Gems counter (7): they stay lit over the dim, so what a
	-- mission pays is seen landing in them.
	DISPLAY_ORDER = 5,
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a replay's last beat: the flights and the last flash.
	TAIL_SECONDS = 2.4,
	-- Ticks closer together than this are one tick: a fill and five cards' Gems land over each other.
	TICK_GAP = 0.035,
})

-- A board's stamp, by board.
local STAMP_SOUNDS = table.freeze({ "StampDaily", "StampWeekly" })

local QuestsController = {}

local state: Types.TQuestsState = {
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
}

local stir = UiClock.Motion(state.Now)

-- What the HUD is held back by: each paid mission's Gems and XP not shown yet, by board then slot, and whether Gems
-- are landing in the counter right now.
local owedGems: { { [number]: number } } = { {}, {} }
local owedXp: { { [number]: number } } = { {}, {} }
-- The mission Id each slot's prizes began paying out for this session: a board's next State still says unseen until
-- the server has the Seen, and they are never held again.
local settled: { { [number]: number } } = { {}, {} }
local heldGems = source(0)
local heldXp = source(0)
local isLanding = source(false)

-- The beats still to play, soonest first, and the boards whose replay has been told seen this open.
local jobs: { TJob } = {}
local isToldSeen = { false, false }
-- The prize pictures each card's payout flies out of, by board, slot and prize order.
local pictures: { { [number]: { [number]: GuiObject } } } = { {}, {} }
-- One Gems and one XP payout a slot, shared by the two boards.
local gemPayouts: { GemPayout.TPayout } = {}
local xpPayouts: { GemPayout.TPayout } = {}
-- Where each slot's XP lands along the plate's bar: from and to, shares of the bar.
local xpRanges: { Vector2 } = table.create(QuestsCore.BOARD_SIZE, Vector2.zero)
local gemsTarget: GuiObject? = nil
local xpTarget: GuiObject? = nil
local lastTickAt = -math.huge
-- The whole count each filling card showed last frame, by slot: a change ticks.
local shownCounts: { number } = table.create(QuestsCore.BOARD_SIZE, 0)

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function QuestsController.IsOpen(): boolean
	return state.IsOpen()
end

-- How many missions on both boards, and achievements, were finished and not shown yet: the MISSIONS card wears the
-- count. Reads a vide source.
function QuestsController.UnseenCount(): number
	local count = AchievementsController.UnseenCount()
	for _, view in state.Boards() do
		count += Parts.UnseenCount(view)
	end

	return count
end

-- The Gems the screen's missions and achievements paid that are still to fly to the HUD's counter: it shows that many
-- fewer. Reads a vide source.
function QuestsController.HeldGems(): number
	return heldGems() + AchievementsController.HeldGems()
end

-- The XP they paid that is still to fly to the level plate. Reads a vide source.
function QuestsController.HeldXp(): number
	return heldXp() + AchievementsController.HeldXp()
end

-- Whether their Gems are landing in the counter now. Reads a vide source.
function QuestsController.IsLandingGems(): boolean
	return isLanding() or AchievementsController.IsLandingGems()
end

-- Where the Gems fly to: the glyph on the HUD's Gems counter.
function QuestsController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
	AchievementsController.SetGemsTarget(glyph)
end

-- Where the XP flies to: the level plate's bar.
function QuestsController.SetXpTarget(bar: GuiObject)
	xpTarget = bar
	AchievementsController.SetXpTarget(bar)
end

local function secondsLeftOf(board: number): number
	local view = state.Boards()[board]
	return if view then math.max(0, math.ceil(view.EndsAt - os.clock())) else 0
end

-- Tells the HUD what is still held back.
local function hold()
	local gems, xp = 0, 0
	for board = 1, #QuestsCore.BOARDS do
		for _, amount in owedGems[board] do
			gems += amount
		end
		for _, amount in owedXp[board] do
			xp += amount
		end
	end
	heldGems(gems)
	heldXp(xp)
end

-- Lets a slot's prizes through to the HUD at once (the screen shut, another board up).
local function letThrough(board: number, slot: number)
	owedGems[board][slot] = nil
	owedXp[board][slot] = nil
end

local function tick()
	local now = os.clock()
	if now - lastTickAt < Tune.TICK_GAP then return end
	lastTickAt = now
	SoundsCore.PlayUINamed("UI.UpgradePick", "Tick")
end

-- The beats of `replay` (board `board`), in order.
local function schedule(board: number, replay: Types.TReplay)
	local Beat = Parts.Beat
	if replay.IsNew then
		for slot = 1, QuestsCore.BOARD_SIZE do
			local at = replay.DealAt + Beat.DEAL_DELAY + Beat.DEAL_STAGGER * (slot - 1)
			table.insert(jobs, { At = at, Kind = "Deal", Board = board, Slot = slot, Order = 0 })
		end
	end
	for slot, at in replay.StampAt do
		table.insert(jobs, { At = at + Stamp.LANDS_AFTER, Kind = "Stamp", Board = board, Slot = slot, Order = 0 })
		local quest = QuestsCore.ById[replay.Ids[slot]]
		for order in if quest then quest.Prizes else {} do
			table.insert(
				jobs,
				{ At = Parts.PrizeAt(at, order), Kind = "Prize", Board = board, Slot = slot, Order = order }
			)
		end
	end
	table.insert(jobs, { At = replay.EndsAt, Kind = "Seen", Board = board, Slot = 0, Order = 0 })
	table.sort(jobs, function(a: TJob, b: TJob): boolean
		return a.At < b.At
	end)
	stir(replay.EndsAt + Tune.TAIL_SECONDS)
end

-- Whether two boards hold the same missions in the same order.
local function isSameDeal(ids: { number }, others: { number }): boolean
	if #ids ~= #others then return false end
	for slot, id in ids do
		if others[slot] ~= id then return false end
	end

	return true
end

-- Starts board `board`'s replay at `at`, unless it has one for the missions on it now.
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
	isToldSeen[board] = false
	schedule(board, replay)
end

-- The Gems or XP of prize `order` on a stamped card on show, thrown out of its picture; nowhere to fly, let through.
local function pay(job: TJob, now: number)
	local view = state.Boards()[job.Board]
	local quest = if view then QuestsCore.ById[view.Ids[job.Slot]] else nil
	local prize = if quest then quest.Prizes[job.Order] else nil
	if not prize then return end
	local isGems = prize.Kind == "Gems"
	local isXp = prize.Kind == "Xp"
	if not isGems and not isXp then
		tick()
		return
	end

	local owed = if isGems then owedGems[job.Board] else owedXp[job.Board]
	local amount = owed[job.Slot]
	if not amount or amount <= 0 then return end
	local payout = if isGems then gemPayouts[job.Slot] else xpPayouts[job.Slot]
	local target = if isGems then gemsTarget else xpTarget
	local bySlot = pictures[job.Board][job.Slot]
	local picture = if bySlot then bySlot[job.Order] else nil
	-- A payout still flying another card's is settled by the new burst (GemPayout), never left owing.
	local canFly = payout ~= nil and picture ~= nil and picture.Parent ~= nil and target ~= nil and target.Parent ~= nil
	if not canFly then
		owed[job.Slot] = nil
		hold()
		return
	end

	if isXp then
		-- Each piece lands where the bar's fill will have reached once it has; over a level, the old level's bar to its
		-- end.
		local before = ProfileController.Level + (ProfileController.Xp - heldXp()) / PrizesCore.XP_PER_LEVEL
		local after = before + amount / PrizesCore.XP_PER_LEVEL
		local to = if math.floor(after) > math.floor(before) then 1 else after % 1
		xpRanges[job.Slot] = Vector2.new(before % 1, to)
	end
	local from = picture.AbsolutePosition + picture.AbsoluteSize / 2
	payout.Burst(from, amount, now, function(left: number)
		owed[job.Slot] = if left > 0 then left else nil
		hold()
		tick()
	end)
end

-- Tells the server board `board` has been seen, and writes the same here at once: a look opened again before its
-- State comes back would otherwise deal and replay it again.
local function markSeen(board: number)
	local views = state.Boards()
	local view = views[board]
	if not Parts.HasNews(view) then return end
	ClientNetworkQuests.Seen.Fire(board)

	local seen = table.clone(view)
	seen.Seen = table.clone(view.Progress)
	local updated = table.clone(views)
	updated[board] = seen
	state.Boards(updated)
end

-- Plays every beat due by `now`; with the screen shut, every beat left, silently (its prizes let through).
local function playJobs(now: number)
	local isOpen = state.IsOpen()
	while jobs[1] and (not isOpen or now >= jobs[1].At) do
		local job = table.remove(jobs, 1) :: TJob
		local isShown = isOpen and state.Board() == job.Board
		if job.Kind == "Deal" then
			if isShown then SoundsCore.PlayUINamed("UI.UpgradePick", "Deal") end
		elseif job.Kind == "Stamp" then
			if isShown then SoundsCore.PlayUINamed("UI.Quest", STAMP_SOUNDS[job.Board] or "StampDaily") end
		elseif job.Kind == "Prize" then
			-- Its count is the payout's from now on, whatever the next State says.
			local view = state.Boards()[job.Board]
			if view then settled[job.Board][job.Slot] = view.Ids[job.Slot] end
			if isShown then
				pay(job, now)
			else
				letThrough(job.Board, job.Slot)
				hold()
			end
		elseif not isToldSeen[job.Board] then
			isToldSeen[job.Board] = true
			markSeen(job.Board)
		end
	end
end

-- A tick as each filling bar on show reaches another whole count.
local function tickFills(now: number)
	local replay = state.Replays()[state.Board()]
	local view = state.Boards()[state.Board()]
	if not replay or not view then return end
	local t = (now - replay.FillAt) / Parts.Beat.FILL
	if t < 0 or t > 1.05 then return end
	for slot in view.Ids do
		local progress = view.Progress[slot] or 0
		local from = math.min(replay.From[slot] or progress, progress)
		if from >= progress then continue end
		local shown = math.floor(from + (progress - from) * Parts.FillCurve(t) + 1e-6)
		if shown ~= shownCounts[slot] then
			shownCounts[slot] = shown
			tick()
		end
	end
end

-- The tab a look opens on: the one on show, unless only another has news; the missions' before the achievements', whose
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

function QuestsController.Open()
	if state.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsOpen(true)
		state.ToggledAt(now)
		state.OpenedAt(now)
		state.Replays({})
		state.Board(boardToShow())
		state.SecondsLeft(secondsLeftOf(state.Board()))
		AchievementsController.SetOpen(true, now)
		AchievementsController.SetShown(state.Board() == Parts.ACHIEVEMENTS, now)
		startReplay(state.Board(), now)
	end)
	table.clear(shownCounts)
	stir(now + Screen.OPEN_SECONDS)
	SoundsCore.SetMuffled("Quests", true)
	BlurController.SetBlurred("Quests", true)
end

function QuestsController.Close()
	if not state.IsOpen() then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(now)
		AchievementsController.SetOpen(false, now)
		AchievementsController.SetShown(false, now)
	end)
	-- What was still to play is let through and told seen: a look cut short is still a look.
	playJobs(now)
	stir(now + Tune.LEAVE_SECONDS)
	SoundsCore.SetMuffled("Quests", false)
	BlurController.SetBlurred("Quests", false)
end

local actions: Types.TQuestsActions = {
	Close = QuestsController.Close,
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
	MarkPrize = function(board: number, slot: number, order: number, picture: GuiObject)
		local bySlot = pictures[board][slot]
		if not bySlot then
			bySlot = {}
			pictures[board][slot] = bySlot
		end
		bySlot[order] = picture
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- The tab `step` on from the one up, round past the end (the pad's shoulders).
function QuestsController.TurnTab(step: number)
	if not state.IsOpen() then return end
	actions.PickBoard((state.Board() - 1 + step) % Parts.ACHIEVEMENTS + 1)
end

-- Holds back from the HUD the Gems and XP of every mission paid and not shown yet, as the State tells of it.
local function holdUnseen(views: { Types.TBoardView })
	for board, view in views do
		for slot, id in view.Ids do
			if settled[board][slot] == id then continue end
			settled[board][slot] = nil
			local quest = QuestsCore.ById[id]
			if not quest or not Parts.IsUnseenPaid(view, slot) then
				owedGems[board][slot] = nil
				owedXp[board][slot] = nil
				continue
			end
			-- Already flying or held: its count is the payout's.
			if owedGems[board][slot] == nil then
				local gems = PrizesCore.AmountOf(quest.Prizes, "Gems")
				owedGems[board][slot] = if gems > 0 then gems else nil
			end
			if owedXp[board][slot] == nil then
				local xp = PrizesCore.AmountOf(quest.Prizes, "Xp")
				owedXp[board][slot] = if xp > 0 then xp else nil
			end
		end
	end
	hold()
end

-- The newest State onto the screen. A board dealt again while the screen is up replays as new.
local function apply(wires: { TWireBoard })
	local now = os.clock()
	local views = table.create(#QuestsCore.BOARDS)
	for board, wire in wires do
		views[board] = {
			Ids = wire.Ids,
			Progress = wire.Progress,
			Claimed = wire.Claimed,
			Seen = wire.Seen,
			EndsAt = now + wire.SecondsLeft,
		}
	end

	vide.batch(function()
		state.Boards(views)
		state.SecondsLeft(secondsLeftOf(state.Board()))
		holdUnseen(views)
		if state.IsOpen() then startReplay(state.Board(), UiClock.Now()) end
	end)
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

QuestsController.OnStart = function()
	-- On a pad: the selection on its first card as it opens, B shuts it, LB / RB turn its tabs.
	GamepadController.Screen({
		IsOpen = QuestsController.IsOpen,
		Close = QuestsController.Close,
		Bench = { Open = QuestsController.Open },
		First = GamepadController.FirstIn("Quests", { "Quest1", "Achievement1", "Exit" }),
		-- The cards under the selection go with their tab: it lands on the new one's first.
		Refocus = function(): number
			return state.Board()
		end,
		Prev = function()
			QuestsController.TurnTab(-1)
		end,
		Next = function()
			QuestsController.TurnTab(1)
		end,
		Root = GamepadController.RootOf("Quests"),
		Gui = "Quests",
		Tabs = { First = "Tab1", Last = "Tab3" },
	})
	local isPayingOut = source(false)
	vide.mount(function()
		-- Drawn only while it is up, still leaving, or its prizes are still in the air: shut, it costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen()
				or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
				or isPayingOut()
				or AchievementsController.IsPayingOut()
		end)
		local layers = table.create(2 * QuestsCore.BOARD_SIZE)
		for slot = 1, QuestsCore.BOARD_SIZE do
			local gems = GemPayout.Build(state.Scale, function(): Vector2?
				local glyph = gemsTarget
				if not glyph or not glyph.Parent then return nil end
				return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
			end)
			-- As a spin's XP: each piece lands where the fill will have reached once it has.
			local xp = GemPayout.Build(state.Scale, function(share: number): Vector2?
				local bar = xpTarget
				if not bar or not bar.Parent then return nil end
				local range = xpRanges[slot]
				local head = range.X + (range.Y - range.X) * share
				local size = bar.AbsoluteSize
				return bar.AbsolutePosition + Vector2.new(size.X * head, size.Y / 2)
			end, EIcons.Rank, "Reel")
			gemPayouts[slot] = gems
			xpPayouts[slot] = xp
			table.insert(layers, gems.Layer)
			table.insert(layers, xp.Layer)
		end

		return create("ScreenGui")({
			Name = "Quests",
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
			layers,
			AchievementsController.BuildPayouts(state.Scale),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("QuestsController", function()
		local now = UiClock.Now()
		if jobs[1] then playJobs(now) end
		if state.IsOpen() then
			local left = secondsLeftOf(state.Board())
			if left ~= state.SecondsLeft() then state.SecondsLeft(left) end
			tickFills(now)
		end

		local isGemsBusy, isXpBusy = false, false
		for slot = 1, QuestsCore.BOARD_SIZE do
			local gems, xp = gemPayouts[slot], xpPayouts[slot]
			if gems and gems.Step(now) then isGemsBusy = true end
			if xp and xp.Step(now) then isXpBusy = true end
		end
		local isBusy = isGemsBusy or isXpBusy
		if isBusy ~= isPayingOut() then isPayingOut(isBusy) end
		if isGemsBusy ~= isLanding() then isLanding(isGemsBusy) end
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

ServerNetworkQuests.State.On(function(daily: TWireBoard, weekly: TWireBoard)
	apply({ daily, weekly })
end)

return Ignis.Register(QuestsController)
