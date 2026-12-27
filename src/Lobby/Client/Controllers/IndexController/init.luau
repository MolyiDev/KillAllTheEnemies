-- The index screen (UIMatt.md, Index): every enemy type by page, each one found shown in its own rig and the rest as
-- silhouettes, and the picked one on a stage with what it does and how many this player has killed. IndexService sends
-- what is found; the lobby's INDEX card opens it. While it is up the world behind is blurred and heard under water.
--
-- A type found in a run and not shown yet is held unknown (Hidden) until its page is on show, then revealed one after
-- another (RevealAt), each with its sound, and the server is told so it is not revealed again. The run's events met (the
-- EVENTS page), the relics found (the RELICS page) and the passives taken (the PASSIVES page, drawn as relics:
-- Parts.PASSIVE_IDS) are revealed the same way, an event on the stage in its own jackpot's sound. The POTIONS page reads
-- the recipes found off MutationController, which owns Mutation.Sync; a recipe new there wears NEW once its page is on
-- show, and the lab is told it has been seen.
--
-- Each discovery pays once, by itself as its page comes up, or with CLAIM ALL for the pages not on show (Claims); the
-- INDEX card's "!" stays up until all of it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local BlurController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BlurController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local AchievementsController = require(script.Parent.AchievementsController)
local MutationController = require(script.Parent.MutationController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Claims = require(script.Claims)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Types = require(script.Types)
local TData = require(ReplicatedStorage.Types.TData)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkIndex = NetworkMeta.Server.Index
local ClientNetworkIndex = NetworkMeta.Client.Index
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local ENEMIES = DataCore.Enemies.ById
local EVENTS = DataCore.Events.ById
-- Every relic and passive record (Parts.RELICS_BY_ID: a passive's Id is past Parts.PASSIVE_IDS).
local RELICS = Parts.RELICS_BY_ID

local Tune = table.freeze({
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- Above the lobby's HUD, under the settings screen.
	DISPLAY_ORDER = 5,
	-- It is drawn this long after it is shut, for its way out.
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a stamp: the longest gesture is shorter.
	MOTION_SECONDS = 2.2,
	-- A page's reveals start once its cards are dealt, this long after it comes up, one this long after another.
	REVEAL_DELAY = 0.75,
	REVEAL_STAGGER = 0.5,
	-- Each unlock of a page's run sounds this much higher than the one before (about a semitone), as the coins climb,
	-- up to the cap.
	UNLOCK_STEP = 0.06,
	UNLOCK_MAX_STEPS = 8,
})

local IndexController = {}

local firstMonster = Parts.CATEGORIES[1].Enemies[1]
local RECIPES = DataCore.Potions.All
local EVENT_LIST = DataCore.Events.All
local RELIC_LIST = Parts.CATEGORIES[Parts.RELICS].Relics :: { TData.TRelic }
-- The pages in the order an open looks through them for something to reveal.
local REVEAL_ORDER = { 1, 2, Parts.EVENTS, Parts.RELICS, Parts.PASSIVES, Parts.POTIONS }

local state: Types.TIndexState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Category = source(1),
	CategoryAt = source(-math.huge),
	Selected = source(if firstMonster then firstMonster.Id else 0),
	SelectedAt = source(-math.huge),
	Kills = source({} :: { [number]: number }),
	Hidden = source({} :: { [number]: boolean }),
	RevealAt = source({} :: { [number]: number }),
	Unread = source({} :: { [number]: boolean }),
	PokedAt = source(-math.huge),
	SelectedPotion = source(if RECIPES[1] then RECIPES[1].Id else 0),
	Potions = source({} :: { [number]: Types.TFoundPotion }),
	PotionsRevealAt = source({} :: { [number]: number }),
	PotionsUnread = source({} :: { [number]: boolean }),
	SelectedEvent = source(if EVENT_LIST[1] then EVENT_LIST[1].Id else 0),
	EventsMet = source({} :: { [number]: number }),
	EventsCompleted = source({} :: { [number]: number }),
	EventsHidden = source({} :: { [number]: boolean }),
	EventsRevealAt = source({} :: { [number]: number }),
	EventsUnread = source({} :: { [number]: boolean }),
	SelectedRelic = source(if RELIC_LIST[1] then RELIC_LIST[1].Id else 0),
	RelicsFound = source({} :: { [number]: number }),
	RelicsHidden = source({} :: { [number]: boolean }),
	RelicsRevealAt = source({} :: { [number]: number }),
	RelicsUnread = source({} :: { [number]: boolean }),
	IsPaying = function(): boolean
		return Switched.IsSystemOn(ESystems.IndexPrizes)
	end,
	Claimed = source(nil :: { [number]: boolean }?),
	Strikes = source({} :: { [number]: number }),
	IsAskingAll = source(false),
	Unstruck = source(0),
	Pulse = source(UiClock.Now()),
	IsFinished = AchievementsController.IsFinished,
}

local stir = UiClock.Motion(state.Now)
-- Reveal sounds still to play: each one's moment and its sound.
local dueSounds: { { At: number, Play: () -> () } } = {}

-- Each page's pick, by its key.
local SELECTED: { [number]: Types.Source<number> } = {
	state.Selected,
	state.Selected,
	state.SelectedEvent,
	state.SelectedPotion,
	state.SelectedRelic,
	state.SelectedRelic,
}
-- What each page still holds hidden for its reveal; a recipe is the lab's to call new (firstNew).
local HIDDEN: { [number]: Types.Source<{ [number]: boolean }> } = {
	[1] = state.Hidden,
	[2] = state.Hidden,
	[Parts.EVENTS] = state.EventsHidden,
	[Parts.RELICS] = state.RelicsHidden,
	[Parts.PASSIVES] = state.RelicsHidden,
}
-- Each page's NEW marks.
local UNREAD: { [number]: Types.Source<{ [number]: boolean }> } = {
	state.Unread,
	state.Unread,
	state.EventsUnread,
	state.PotionsUnread,
	state.RelicsUnread,
	state.RelicsUnread,
}

-- Takes NEW off `id` of page `key`.
local function markRead(key: number, id: number)
	local marks = UNREAD[key]
	if not marks()[id] then return end
	local unread = table.clone(marks())
	unread[id] = nil
	marks(unread)
end

local claims = Claims.New(state, {
	Ask = function(page: number)
		ClientNetworkIndex.Claim.Fire(page)
	end,
	LevelAndXp = function(): (number, number)
		return ProfileController.Level, ProfileController.Xp
	end,
	Stir = stir,
	UnreadOf = function(key: number): { [number]: boolean }
		return UNREAD[key]()
	end,
	Read = markRead,
})
-- Whether any prize waits on another page: CLAIM ALL's calling light runs only then.
local isAnyWaiting = false

IndexController.HeldGems = claims.HeldGems
IndexController.HeldXp = claims.HeldXp
IndexController.IsLandingGems = claims.IsLandingGems
IndexController.SetGemsTarget = claims.SetGemsTarget
IndexController.SetXpTarget = claims.SetXpTarget

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function IndexController.IsOpen(): boolean
	return state.IsOpen()
end

-- How many types found in runs, events met, relics and passives found and recipes found in the lab are still to be
-- shown found or paid: the INDEX card calls while there are any. Reads vide sources.
function IndexController.NewCount(): number
	local count = 0
	for _ in state.Hidden() do
		count += 1
	end
	for _ in state.EventsHidden() do
		count += 1
	end
	for _ in state.RelicsHidden() do
		count += 1
	end
	for _, found in MutationController.Found() do
		if found.IsNew then
			count += 1
		end
	end
	for key in Parts.CATEGORIES do
		count += (Parts.ReadyOf(state, key))
	end

	return count
end

-- Stamps a gesture's start and keeps Now ticking for it. `at` may be a moment still to come.
local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Tune.MOTION_SECONDS)
end

local function isFound(enemyId: number): boolean
	return state.Kills()[enemyId] ~= nil and not state.Hidden()[enemyId]
end

-- The first record of page `key` still to be shown found, or nil.
local function firstNew(key: number): any
	local hidden = if HIDDEN[key] then HIDDEN[key]() else {}
	local potions = if key == Parts.POTIONS then state.Potions() else {}
	for _, record in Parts.RecordsOf(Parts.CATEGORIES[key]) do
		local potion = potions[record.Id]
		if hidden[record.Id] or (potion and potion.IsNew) then return record end
	end

	return nil
end

-- Puts `id` of page `key` on the stage without a sound: a page coming up picks for the hand.
local function choose(key: number, id: number)
	local selected = SELECTED[key]
	if selected() == id then return end
	vide.batch(function()
		selected(id)
		stamp(state.SelectedAt, UiClock.Now())
	end)
end

-- Page `key`'s first on the stage: what is still to be revealed before the rest.
local function showFirst(key: number)
	local record = firstNew(key) or Parts.RecordsOf(Parts.CATEGORIES[key])[1]
	if record then choose(key, record.Id) end
end

-- When the page on show's reveals start: once its cards are dealt, or now for one found while it is already up.
local function revealStart(): number
	return math.max(math.max(state.ToggledAt(), state.CategoryAt()) + Tune.REVEAL_DELAY, UiClock.Now())
end

-- Queues the sounds of reveal `order` (from 0) of a run starting at `start`, and returns its moment: its padlock's
-- click, higher for each reveal before it, and its `rarity` (Epic at least) as it comes through.
local function queueReveal(start: number, order: number, rarity: string): number
	local at = start + Tune.REVEAL_STAGGER * order
	local speed = 1 + Tune.UNLOCK_STEP * math.min(order, Tune.UNLOCK_MAX_STEPS)
	table.insert(dueSounds, {
		At = at + Parts.Timing.REVEAL_CLICK,
		Play = function()
			SoundsCore.PlayUINamed("UI.Shared", "Stamp", speed)
		end,
	})
	table.insert(dueSounds, {
		At = at + Parts.REVEAL_LIT,
		Play = function()
			uiSounds.Reveal(rarity)
		end,
	})

	return at
end

-- Reveals the page on show's hidden discoveries, one after another, and tells the server.
local function revealPage()
	if not state.IsOpen() then return end
	local category = Parts.CATEGORIES[state.Category()]
	local hidden = table.clone(state.Hidden())
	local revealAt = table.clone(state.RevealAt())
	local unread = table.clone(state.Unread())
	local start = revealStart()
	local ids = {}
	local count = 0
	for _, enemy in category.Enemies do
		local id = enemy.Id
		if not hidden[id] then continue end
		revealAt[id] = queueReveal(start, count, if enemy.IsBoss then "Legendary" else "Epic")
		hidden[id] = nil
		unread[id] = true
		count += 1
		ids[count] = id
	end
	if count == 0 then return end

	vide.batch(function()
		state.Hidden(hidden)
		state.RevealAt(revealAt)
		state.Unread(unread)
	end)
	stir(start + Tune.REVEAL_STAGGER * count + Parts.REVEAL_SECONDS + Tune.MOTION_SECONDS)
	ClientNetworkIndex.Seen.Fire(ids)
end

-- With the EVENTS page on show, its events met and not shown yet are revealed as revealPage reveals enemies (a rare one
-- sounds as a boss does), and the one on the stage sounds its own jackpot as it comes through.
local function revealEvents()
	if not state.IsOpen() or state.Category() ~= Parts.EVENTS then return end
	local hidden = table.clone(state.EventsHidden())
	local revealAt = table.clone(state.EventsRevealAt())
	local unread = table.clone(state.EventsUnread())
	local start = revealStart()
	local selected = state.SelectedEvent()
	local ids = {}
	local count = 0
	for _, event in EVENT_LIST do
		local id = event.Id
		if not hidden[id] then continue end
		revealAt[id] = queueReveal(start, count, if event.Rarity == "Rare" then "Legendary" else "Epic")
		if id == selected then
			local sounds = event.Sounds
			table.insert(dueSounds, {
				At = revealAt[id] + Parts.REVEAL_LIT,
				Play = function()
					SoundsCore.PlayUINamed(sounds.Group, sounds.Reveal)
				end,
			})
		end
		hidden[id] = nil
		unread[id] = true
		count += 1
		ids[count] = id
	end
	if count == 0 then return end

	vide.batch(function()
		state.EventsHidden(hidden)
		state.EventsRevealAt(revealAt)
		state.EventsUnread(unread)
	end)
	stir(start + Tune.REVEAL_STAGGER * count + Parts.REVEAL_SECONDS + Tune.MOTION_SECONDS)
	ClientNetworkIndex.EventsSeen.Fire(ids)
end

-- With the RELICS or the PASSIVES page on show, its relics (or passives) found and not shown yet are revealed as
-- revealPage reveals enemies (a Legendary one sounds as a boss does).
local function revealRelics()
	if not state.IsOpen() or not Parts.IsRelicPage(state.Category()) then return end
	local list = Parts.CATEGORIES[state.Category()].Relics or {}
	local hidden = table.clone(state.RelicsHidden())
	local revealAt = table.clone(state.RelicsRevealAt())
	local unread = table.clone(state.RelicsUnread())
	local start = revealStart()
	local ids = {}
	local count = 0
	for _, relic in list do
		local id = relic.Id
		if not hidden[id] then continue end
		revealAt[id] = queueReveal(start, count, if relic.Rarity == ERarities.Legendary then "Legendary" else "Epic")
		hidden[id] = nil
		unread[id] = true
		count += 1
		ids[count] = id
	end
	if count == 0 then return end

	vide.batch(function()
		state.RelicsHidden(hidden)
		state.RelicsRevealAt(revealAt)
		state.RelicsUnread(unread)
	end)
	stir(start + Tune.REVEAL_STAGGER * count + Parts.REVEAL_SECONDS + Tune.MOTION_SECONDS)
	if state.Category() ~= Parts.PASSIVES then
		ClientNetworkIndex.RelicsSeen.Fire(ids)
		return
	end
	for index, id in ids do
		ids[index] = id - Parts.PASSIVE_IDS
	end
	ClientNetworkIndex.PassivesSeen.Fire(ids)
end

-- With the POTIONS page on show, the recipes the lab calls new are revealed as revealPage reveals enemies, wear NEW on
-- their cards as they do, and the lab is told they have been seen (its Found then calls them not new, and the INDEX
-- card's count drops).
local function revealPotions()
	if not state.IsOpen() or state.Category() ~= Parts.POTIONS then return end
	local found = state.Potions()
	local unread = table.clone(state.PotionsUnread())
	local revealAt = table.clone(state.PotionsRevealAt())
	local start = revealStart()
	local ids = {}
	local count = 0
	for _, recipe in RECIPES do
		local id = recipe.Id
		local entry = found[id]
		if not entry or not entry.IsNew or revealAt[id] then continue end
		revealAt[id] = queueReveal(start, count, "Epic")
		unread[id] = true
		count += 1
		ids[count] = id
	end
	if count == 0 then return end

	vide.batch(function()
		state.PotionsUnread(unread)
		state.PotionsRevealAt(revealAt)
	end)
	stir(start + Tune.REVEAL_STAGGER * count + Parts.REVEAL_SECONDS + Tune.MOTION_SECONDS)
	MutationController.MarkSeen(ids)
end

local function pickCategory(key: number)
	if state.Category() == key then return end
	vide.batch(function()
		state.Category(key)
		stamp(state.CategoryAt, UiClock.Now())
		-- A page's words come in again even when its pick is the one already on the stage.
		stamp(state.SelectedAt, UiClock.Now())
		showFirst(key)
	end)
	revealPage()
	revealEvents()
	revealRelics()
	revealPotions()
end

-- The page `step` tabs on from the one up, round past the end (the pad's shoulders).
function IndexController.TurnTab(step: number)
	if not state.IsOpen() then return end
	pickCategory((state.Category() - 1 + step) % #Parts.CATEGORIES + 1)
end

-- The page an open comes up on: one with something to reveal, else one with a prize waiting; nil for the one it was
-- left on.
local function pageToOpen(): number?
	for _, key in REVEAL_ORDER do
		if firstNew(key) then return key end
	end
	if (Parts.ReadyOf(state, state.Category())) > 0 then return nil end
	for key in Parts.CATEGORIES do
		if (Parts.ReadyOf(state, key)) > 0 then return key end
	end

	return nil
end

function IndexController.Open()
	if state.IsOpen() then return end
	vide.batch(function()
		state.IsOpen(true)
		stamp(state.ToggledAt, UiClock.Now())
		local key = pageToOpen()
		if not key then return end
		state.Category(key)
		state.CategoryAt(UiClock.Now())
		showFirst(key)
	end)
	revealPage()
	revealEvents()
	revealRelics()
	revealPotions()
	SoundsCore.SetMuffled("Index", true)
	BlurController.SetBlurred("Index", true)
end

function IndexController.Close()
	if not state.IsOpen() then return end
	state.IsOpen(false)
	stamp(state.ToggledAt, UiClock.Now())
	SoundsCore.SetMuffled("Index", false)
	BlurController.SetBlurred("Index", false)
end

-- An enemy's own voice from its sound group, nothing when it has none.
local function voice(enemyId: number, line: "Idle" | "Attack")
	local enemy = ENEMIES[enemyId]
	local sounds = if enemy then enemy.Sounds else nil
	local name = if sounds then sounds[line] else nil
	if sounds and name then SoundsCore.PlayUINamed(sounds.Group, name) end
end

-- The hand picks `id` of page `key`: its NEW comes off. Whether it was not the pick already.
local function pick(key: number, id: number): boolean
	markRead(key, id)
	if SELECTED[key]() == id then return false end
	choose(key, id)
	SoundsCore.PlayClick()
	return true
end

local actions: Types.TIndexActions = {
	Close = IndexController.Close,
	PickCategory = pickCategory,
	-- A found enemy greets the pick in its own voice.
	Select = function(enemyId: number)
		if pick(1, enemyId) and isFound(enemyId) then voice(enemyId, "Idle") end
	end,
	SelectEvent = function(eventId: number)
		pick(Parts.EVENTS, eventId)
	end,
	SelectRelic = function(relicId: number)
		pick(Parts.RELICS, relicId)
	end,
	SelectPotion = function(recipeId: number)
		pick(Parts.POTIONS, recipeId)
	end,
	Poke = function()
		stamp(state.PokedAt, UiClock.Now())
		if state.Category() == Parts.POTIONS then
			if Parts.IsPotionShown(state, state.SelectedPotion()) then
				SoundsCore.PlayClick()
			else
				uiSounds.Play("Back")
			end
			return
		end
		if Parts.IsRelicPage(state.Category()) then
			-- A found one answers with its rarity's note: short, as it may be poked again and again.
			local relic = RELICS[state.SelectedRelic()]
			if relic and Parts.IsRelicShown(state, relic.Id) then
				uiSounds.RarityStep(relic.Rarity)
			else
				uiSounds.Play("Back")
			end
			return
		end
		if state.Category() == Parts.EVENTS then
			local event = EVENTS[state.SelectedEvent()]
			if event and Parts.IsEventShown(state, event.Id) then
				SoundsCore.PlayUINamed(event.Sounds.Group, event.Sounds.Poke)
			else
				uiSounds.Play("Back")
			end
			return
		end
		local enemyId = state.Selected()
		if isFound(enemyId) then
			voice(enemyId, "Attack")
		else
			uiSounds.Play("Back")
		end
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
	ClaimAll = claims.ClaimAll,
	MarkGlyph = claims.MarkGlyph,
	MarkWindow = claims.MarkWindow,
}

-- The server's word on the relics found (or, `isPassives`, the passives taken: their upgrade Ids), as Sync's on the
-- enemies. It replaces only its own kind's entries: the two share the relics' state (Parts.PASSIVE_IDS).
local function syncRelics(ids: { number }, found: { number }, isNew: { boolean }, isPassives: boolean)
	local offset = if isPassives then Parts.PASSIVE_IDS else 0
	local function isOwn(id: number): boolean
		return (id > Parts.PASSIVE_IDS) == isPassives
	end
	local byId, hidden = {}, {}
	for id, times in state.RelicsFound() do
		if not isOwn(id) then byId[id] = times end
	end
	for id in state.RelicsHidden() do
		if not isOwn(id) then hidden[id] = true end
	end
	local revealAt, unread = table.clone(state.RelicsRevealAt()), table.clone(state.RelicsUnread())
	for index, dataId in ids do
		local id = dataId + offset
		if not RELICS[id] then continue end
		byId[id] = found[index]
		if not isNew[index] then continue end
		hidden[id] = true
		revealAt[id] = nil
		unread[id] = nil
	end

	vide.batch(function()
		state.RelicsFound(byId)
		state.RelicsHidden(hidden)
		state.RelicsRevealAt(revealAt)
		state.RelicsUnread(unread)
	end)
	revealRelics()
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

-- Plays each reveal's sound on its moment; one whose screen shut before it is dropped.
local function playDueSounds(now: number)
	for index = #dueSounds, 1, -1 do
		local due = dueSounds[index]
		if now < due.At then continue end
		table.remove(dueSounds, index)
		if state.IsOpen() then due.Play() end
	end
end

IndexController.OnStart = function()
	-- On a pad: the selection on its first card as it opens, B shuts it, LB / RB turn its tabs. The tabs stand in a
	-- column, so they wear no LB / RB pictures: beside it they read as nothing.
	GamepadController.Screen({
		IsOpen = IndexController.IsOpen,
		Close = IndexController.Close,
		Bench = { Open = IndexController.Open, Pages = #Parts.CATEGORIES },
		First = GamepadController.FirstIn("Index", { "*Window>", "Exit" }),
		Prev = function()
			IndexController.TurnTab(-1)
		end,
		Next = function()
			IndexController.TurnTab(1)
		end,
		Root = GamepadController.RootOf("Index"),
		Gui = "Index",
		Keys = {
			{ Key = Enum.KeyCode.ButtonX, Button = { "ClaimAll" }, Press = claims.ClaimAll },
		},
	})
	vide.mount(function()
		-- The lab's recipes found, copied in so the screen's pieces read only this state. One new while its page is on
		-- show wears NEW at once; that is deferred, as telling the lab writes the Found this effect follows, and vide
		-- refuses a write to a source whose effect is running.
		vide.effect(function()
			local found = MutationController.Found()
			vide.untrack(function()
				state.Potions(found)
				task.defer(revealPotions)
			end)
		end)

		-- Drawn only while it is up, still leaving, or its Gems are still in the air: shut, the screen costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS or claims.IsPayingOut()
		end)
		vide.effect(function()
			isAnyWaiting = Parts.ElsewhereGems(state) > 0
		end)

		return create("ScreenGui")({
			Name = "Index",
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
				Kept.Show(isDrawn, function(): { any }
					return Screen.Build(state, actions)
				end),
			}),
			claims.Layers(),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.PreRender:Connect(frameLabel("IndexController", function()
		local now = UiClock.Now()
		if #dueSounds > 0 then playDueSounds(now) end
		if isAnyWaiting and state.IsOpen() then state.Pulse(now) end
		claims.Step(now)
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

-- The server's word on what is found and what is still to be shown found. A Sync comes as the profile loads and after
-- an `index` console command; a type it calls new is hidden again even if this screen revealed it, so its reveal
-- plays once more. The screen's own reveals reach the server (Seen) before any later command's Sync.
ServerNetworkIndex.Sync.On(function(enemyIds: { number }, kills: { number }, isNew: { boolean })
	local byId, hidden = {}, {}
	local revealAt, unread = table.clone(state.RevealAt()), table.clone(state.Unread())
	for index, enemyId in enemyIds do
		-- One the index does not show (a treasure body, shown as its event) is never held for a reveal.
		if not ENEMIES[enemyId] or not Parts.IsShown(enemyId) then continue end
		byId[enemyId] = kills[index]
		if not isNew[index] then continue end
		hidden[enemyId] = true
		revealAt[enemyId] = nil
		unread[enemyId] = nil
	end

	vide.batch(function()
		state.Kills(byId)
		state.Hidden(hidden)
		state.RevealAt(revealAt)
		state.Unread(unread)
	end)
	revealPage()
end)

-- The server's word on the run's events met, as Sync's on the enemies.
ServerNetworkIndex.EventsSync.On(
	function(eventIds: { number }, met: { number }, completed: { number }, isNew: { boolean })
		local byId, completedById, hidden = {}, {}, {}
		local revealAt, unread = table.clone(state.EventsRevealAt()), table.clone(state.EventsUnread())
		for index, eventId in eventIds do
			if not EVENTS[eventId] then continue end
			byId[eventId] = met[index]
			completedById[eventId] = completed[index]
			if not isNew[index] then continue end
			hidden[eventId] = true
			revealAt[eventId] = nil
			unread[eventId] = nil
		end

		vide.batch(function()
			state.EventsMet(byId)
			state.EventsCompleted(completedById)
			state.EventsHidden(hidden)
			state.EventsRevealAt(revealAt)
			state.EventsUnread(unread)
		end)
		revealEvents()
	end
)

ServerNetworkIndex.RelicsSync.On(function(relicIds: { number }, found: { number }, isNew: { boolean })
	syncRelics(relicIds, found, isNew, false)
end)

ServerNetworkIndex.PassivesSync.On(function(upgradeIds: { number }, found: { number }, isNew: { boolean })
	syncRelics(upgradeIds, found, isNew, true)
end)

ServerNetworkIndex.ClaimedSync.On(function(pages: { number }, dataIds: { number })
	local claimed = {}
	for index, key in pages do
		claimed[Parts.PrizeKey(key, Parts.RecordId(key, dataIds[index]))] = true
	end
	state.Claimed(claimed)
end)

ServerNetworkIndex.Claimed.On(claims.Answer)

return Ignis.Register(IndexController)
