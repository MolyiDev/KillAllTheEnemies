-- The lobby's player list (Board, Row), in place of Roblox's own, which DefaultRobloxUI turns off with the rest of the
-- CoreGui: everybody in the server with their level and Gems, from the figures the server sends everybody
-- (Profile.Public, through HeadTagController), placed by level and then Gems, at the screen's top right. Tab folds it,
-- as Tab toggles Roblox's, and walking into the shooting range folds it out of the abilities' way. A row's ADD FRIEND and INSPECT open Roblox's own prompts; nothing else is asked of anyone.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local DonorsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DonorsController)
local NameMarksController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.NameMarksController)
local VipController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.VipController)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local EmoteToastController = require(script.Parent.EmoteToastController)
local HeadTagController = require(script.Parent.HeadTagController)
local LobbyController = require(script.Parent.LobbyController)
local RangeController = require(script.Parent.RangeController)
local StarterPackController = require(script.Parent.StarterPackController)
local TitleToastController = require(script.Parent.TitleToastController)
local TrialsController = require(script.Parent.TrialsController)
local Board = require(script.Board)
local Parts = require(script.Parts)
local Types = require(script.Types)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local source = vide.source

local PlayerListController = {}

local state: Types.TPlayerListState = {
	Now = source(UiClock.Now()),
	Entries = source({} :: { Types.TEntry }),
	PageScale = LobbyController.PageScale,
	PageTop = LobbyController.PageTop,
	TopReach = LobbyController.TopReach,
	IsCovered = LobbyController.IsCovered,
	EnteredAt = LobbyController.EnteredAt,
	Away = LobbyController.Away,
	Landing = LobbyController.Landing,
	-- The lobby's cards on the right, a title won's toast, an emote's and a free trial's, which stand where the gift's does, and the
	-- Starter Pack's badge.
	RightCardTop = function(): number?
		local top = LobbyController.RightCardTop()
		if TitleToastController.IsShowing() then
			top = if top then math.min(top, TitleToastController.TOP) else TitleToastController.TOP
		end
		if EmoteToastController.IsShowing() then
			top = if top then math.min(top, EmoteToastController.TOP) else EmoteToastController.TOP
		end
		if TrialsController.IsShowing() then
			top = if top then math.min(top, TrialsController.TOP) else TrialsController.TOP
		end
		if StarterPackController.IsStanding() then
			top = if top then math.min(top, StarterPackController.TOP) else StarterPackController.TOP
		end
		return top
	end,
	RightMargin = LobbyController.RightMargin,
	IsFolded = source(false),
	FoldedAt = source(-math.huge),
	Picked = source(0),
	PickedAt = source(-math.huge),
	Unpicked = source(0),
}

-- Now is written only while something moves, so the board at rest redraws nothing.
local stir = UiClock.Motion(state.Now)

-- Every row in slot order (state.Entries' list), each player's own with what follows their figures, whether the
-- order needs working out again, and what the lobby's cover and entrance last were.
local entries: { Types.TEntry } = {}
local byPlayer: { [Player]: { Entry: Types.TEntry, Unfollow: () -> () } } = {}
local isOrderStale = false
-- The rows that had figures as the order was last worked out: only they can climb (a newcomer placed high, or figures
-- arriving, is not a climb).
local ranked: { [Types.TEntry]: boolean } = {}
-- When the first row of a player gone has closed and can be dropped (UiClock time; math.huge while none is closing).
local dropAt = math.huge
local wasCovered = false
local wasEntered = false
-- Whether the local player stood in the shooting range at the last step, and whether walking in folded the board
-- (walking out opens it again then, unless Tab has turned it since).
local wasInRange = false
local isFoldedForRange = false
-- How far down the screen the folded board reaches, as RangeController was last told.
local foldedBottom = -1

local function entryOf(userId: number): Types.TEntry?
	for _, entry in entries do
		if entry.UserId == userId then return entry end
	end
	return nil
end

local function isHere(entry: Types.TEntry): boolean
	return entry.LeftAt() == math.huge
end

local function unpick(now: number)
	if state.Picked() == 0 then return end
	vide.batch(function()
		state.Unpicked(state.Picked())
		state.Picked(0)
		state.PickedAt(now)
	end)
	stir(now + Parts.SETTLE_SECONDS)
end

local actions: Types.TPlayerListActions = {
	Fold = function()
		local now = UiClock.Now()
		-- Turned mid-way, it goes back from where it stands rather than from the end.
		local done = math.clamp((now - state.FoldedAt()) / Parts.Timing.FOLD, 0, 1)
		unpick(now)
		vide.batch(function()
			state.IsFolded(not state.IsFolded())
			state.FoldedAt(now - (1 - done) * Parts.Timing.FOLD)
		end)
		stir(now + Parts.SETTLE_SECONDS)
	end,
	Pick = function(userId: number)
		local entry = entryOf(userId)
		if not entry or entry.IsSelf or not isHere(entry) then return end
		local now = UiClock.Now()
		if state.Picked() == userId then
			unpick(now)
			return
		end

		vide.batch(function()
			state.Unpicked(state.Picked())
			state.Picked(userId)
			state.PickedAt(now)
		end)
		stir(now + Parts.SETTLE_SECONDS)
	end,
	AddFriend = function(userId: number)
		local entry = entryOf(userId)
		local player = Players:GetPlayerByUserId(userId)
		if not entry or not player or entry.IsFriend() then return end
		-- Roblox asks the player to confirm before it sends anything.
		local ok, err = pcall(StarterGui.SetCore, StarterGui, "PromptSendFriendRequest", player)
		if not ok then
			warn("[PlayerListController] PromptSendFriendRequest failed:", err)
			return
		end
		entry.RequestedAt(UiClock.Now())
	end,
	Inspect = function(userId: number)
		local ok, err = pcall(GuiService.InspectPlayerFromUserId, GuiService, userId)
		if not ok then warn("[PlayerListController] InspectPlayerFromUserId failed:", err) end
	end,
}

-- The Gems a row shows at `now`, partway through a roll (Row's curve).
local function gemsShown(entry: Types.TEntry, now: number): number
	local from = entry.GemsFrom()
	return from + (entry.Gems() - from) * Motion.Out(Motion.Progress(now, entry.GemsAt(), Parts.Timing.ROLL))
end

local function applyFigures(entry: Types.TEntry, level: number, gems: number)
	local now = UiClock.Now()
	vide.batch(function()
		if not entry.HasFigures() then
			entry.Level(level)
			entry.Gems(gems)
			entry.GemsFrom(gems)
			entry.HasFigures(true)
			return
		end
		if level > entry.Level() then entry.LevelAt(now) end
		entry.Level(level)
		if gems ~= entry.Gems() then
			entry.GemsFrom(math.floor(gemsShown(entry, now) + 0.5))
			entry.GemsAt(now)
			entry.Gems(gems)
		end
	end)
	isOrderStale = true
	stir(now + Parts.SETTLE_SECONDS)
end

-- Whether `a` stands above `b`: figures first, then level, Gems, name.
local function isAbove(a: Types.TEntry, b: Types.TEntry): boolean
	if a.HasFigures() ~= b.HasFigures() then return a.HasFigures() end
	if a.Level() ~= b.Level() then return a.Level() > b.Level() end
	if a.Gems() ~= b.Gems() then return a.Gems() > b.Gems() end
	if a.Name ~= b.Name then return a.Name < b.Name end
	return a.UserId < b.UserId
end

-- Puts the players here in order, the rows of those leaving held in their slots while they close, and stamps a climb
-- on every row that passed one that stood above it.
local function reorder(now: number)
	isOrderStale = false

	local here: { Types.TEntry } = {}
	local count = 0
	for _, entry in entries do
		if not isHere(entry) then continue end
		count += 1
		here[count] = entry
	end
	table.sort(here, isAbove)

	local before: { [Types.TEntry]: number } = {}
	for _, entry in entries do
		before[entry] = entry.Place()
	end
	local after: { [Types.TEntry]: number } = {}
	for place, entry in here do
		after[entry] = place
	end
	local ordered = table.clone(here)
	for index, entry in entries do
		if isHere(entry) then continue end
		table.insert(ordered, math.min(index, #ordered + 1), entry)
	end

	local isChanged = #ordered ~= #entries
	for index, entry in ordered do
		if entries[index] ~= entry then isChanged = true end
	end

	vide.batch(function()
		for place, entry in here do
			local was = before[entry]
			if ranked[entry] and place < was then
				for other, otherWas in before do
					if otherWas < was and ranked[other] and (after[other] or 0) > place then
						entry.ClimbedAt(now)
						break
					end
				end
			end
			entry.Place(place)
		end
		for slot, entry in ordered do
			entry.Slot(slot)
		end
		table.clear(ranked)
		for _, entry in here do
			ranked[entry] = entry.HasFigures()
		end
		if isChanged then
			entries = ordered
			state.Entries(ordered)
		end
	end)
	if isChanged then stir(now + Parts.SETTLE_SECONDS) end
end

-- Drops the rows of players gone once they have closed, and notes when the next closing one will be.
local function dropGone(now: number)
	dropAt = math.huge
	local kept = {}
	for _, entry in entries do
		local doneAt = entry.LeftAt() + Parts.LEAVE_SECONDS
		if now >= doneAt then continue end
		table.insert(kept, entry)
		if entry.LeftAt() < math.huge then dropAt = math.min(dropAt, doneAt) end
	end

	entries = kept
	state.Entries(kept)
	isOrderStale = true
end

local function step()
	local now = UiClock.Now()
	local isCovered = LobbyController.IsCovered()
	local isEntered = now >= LobbyController.EnteredAt()
	-- A screen over the lobby slides the board away (on the lobby's clock) and shuts any drawer; the lobby opening
	-- deals its rows in on this one.
	if isCovered ~= wasCovered then
		wasCovered = isCovered
		if isCovered then unpick(now) end
	end
	if isEntered ~= wasEntered then
		wasEntered = isEntered
		stir(now + Parts.SETTLE_SECONDS)
	end

	-- In the range the abilities' cards stand where the board does (RangeController's column): it folds out of their
	-- way, and the column stands under its header and brackets, in screen px.
	local pageScale = state.PageScale()
	local bottom = (Parts.Top(state.TopReach(), pageScale) + Parts.Layout.HEADER + Components.BRACKET.OUTSET)
		* pageScale
	if bottom ~= foldedBottom then
		foldedBottom = bottom
		RangeController.SetBoardBottom(bottom)
	end
	local isInRange = RangeController.IsInside()
	if isInRange ~= wasInRange then
		wasInRange = isInRange
		if isInRange and not state.IsFolded() then
			actions.Fold()
			isFoldedForRange = true
		elseif not isInRange and isFoldedForRange then
			isFoldedForRange = false
			if state.IsFolded() then actions.Fold() end
		end
	end

	if now >= dropAt then dropGone(now) end
	if isOrderStale then reorder(now) end
end

PlayerListController.OnPlayerConnected = function(player: Player)
	if byPlayer[player] then return end
	local now = UiClock.Now()
	local userId = player.UserId
	-- Those here as the lobby opens are dealt in with the board; a newcomer's row opens with a flash.
	local isNewcomer = now >= LobbyController.EnteredAt()
	local entry: Types.TEntry = {
		UserId = userId,
		Name = player.DisplayName,
		IsSelf = player == LocalPlayer,
		HasFigures = source(false),
		Level = source(0),
		Gems = source(0),
		GemsFrom = source(0),
		GemsAt = source(-math.huge),
		LevelAt = source(-math.huge),
		ClimbedAt = source(-math.huge),
		JoinedAt = source(if isNewcomer then now else -math.huge),
		LeftAt = source(math.huge),
		Place = source(#entries + 1),
		Slot = source(#entries + 1),
		IsVip = function(): boolean
			return VipController.IsVip(userId)
		end,
		Mark = function(): NameMarksCore.TMark?
			return NameMarksController.Of(userId)
		end,
		DonorTier = function(): number
			return DonorsController.TierOf(userId)
		end,
		IsFriend = source(false),
		RequestedAt = source(-math.huge),
	}

	local public = HeadTagController.Public(player)
	local unfollow = vide.root(function(destroy)
		vide.effect(function()
			local figures = public()
			if not figures then return end
			vide.untrack(function()
				applyFigures(entry, figures.Level, figures.Gems)
			end)
		end)
		return destroy
	end)
	byPlayer[player] = { Entry = entry, Unfollow = unfollow }

	entries = table.clone(entries)
	table.insert(entries, entry)
	state.Entries(entries)
	isOrderStale = true
	stir(now + Parts.SETTLE_SECONDS)

	if entry.IsSelf then return end
	-- Read once, on arrival: Player.FriendStatusChanged is RobloxScript only, so a friendship made here never shows.
	task.spawn(function()
		local ok, isFriend = pcall(LocalPlayer.IsFriendsWith, LocalPlayer, userId)
		if ok and isFriend then entry.IsFriend(true) end
	end)
end :: TPlayerEvents.OnPlayerConnected

PlayerListController.OnPlayerDisconnected = function(player: Player)
	local held = byPlayer[player]
	if not held then return end
	byPlayer[player] = nil
	held.Unfollow()

	local now = UiClock.Now()
	if state.Picked() == held.Entry.UserId then unpick(now) end
	held.Entry.LeftAt(now)
	dropAt = math.min(dropAt, now + Parts.LEAVE_SECONDS)
	isOrderStale = true
	stir(now + Parts.LEAVE_SECONDS + Parts.SETTLE_SECONDS)
end :: TPlayerEvents.OnPlayerDisconnected

PlayerListController.OnStart = function()
	vide.mount(function()
		return Board.Build(state, actions)
	end, LocalPlayer:WaitForChild("PlayerGui"))

	UserInputService.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
		if isProcessed or input.KeyCode ~= Enum.KeyCode.Tab then return end
		if LobbyController.IsCovered() then return end
		isFoldedForRange = false
		actions.Fold()
	end)
	RunService.Heartbeat:Connect(frameLabel("PlayerListController", step))
end

return Ignis.Register(PlayerListController)
