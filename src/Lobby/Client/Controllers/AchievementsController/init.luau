-- The achievements (AchievementsCore) in the lobby: the ACHIEVEMENTS tab of the missions screen, whose page this builds
-- (Page, and Stage over the whole screen) and QuestsController puts on its third tab. One pays the moment it is
-- finished, wherever that is (AchievementsService), so there is nothing to claim: the tab's first look after plays
-- what happened since the last (Parts.Replay, Play), the Gems flying into the HUD's counter and the XP into the level
-- plate, both held back from the HUD (HeldGems, HeldXp) from the moment the lobby learns of them until they land. Once
-- it has played the server is told (Achievements.Seen).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Page = require(script.Page)
local Parts = require(script.Parts)
local Play = require(script.Play)
local Stage = require(script.Stage)
local Types = require(script.Types)
local Wall = require(script.Wall)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkAchievements = NetworkMeta.Server.Achievements
local ClientNetworkAchievements = NetworkMeta.Client.Achievements
local source = vide.source
local LIST = AchievementsCore.LIST

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- Payouts in the air at once: the staged ones take turns, and those struck on the wall share one.
	PAYOUTS = 3,
	-- Each tick of a run is this much higher than the last (about a whole tone).
	TICK_STEP = 0.12,
	-- Ticks of Gems landing closer together than this are one.
	TICK_GAP = 0.035,
})

-- Achievements.Shares' word for one whose share is not known.
local UNKNOWN_SHARE = 65535

local AchievementsController = {}

local state: Types.TAchievementsState = {
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	OpenedAt = source(-math.huge),
	ShownAt = source(-math.huge),
	LeftAt = source(-math.huge),
	Done = source({} :: { [number]: boolean }),
	DoneAt = source({} :: { [number]: number }),
	Progress = source(table.create(#LIST, 0)),
	Shares = source({} :: { [number]: number }),
	Picked = source(1),
	PickedAt = source(-math.huge),
	Replay = source(nil :: Types.TReplay?),
	Place = source({ At = Parts.Stage.MEDAL, Size = Parts.Wall.MEDAL }),
}

local stir = UiClock.Motion(state.Now)

-- How far each had got when the tab last showed it, by index (the server's, and this client's the moment it says so).
local seen: { number } = table.create(#LIST, 0)
local isShown = false
-- Finished and not shown yet, for the HUD's and the tab's count.
local unseenCount = source(0)
-- What the HUD is held back by: each one's Gems and XP still to land, by index; and the ones whose prizes have left
-- this session, never held again whatever the next State says.
local owedGems: { [number]: number } = {}
local owedXp: { [number]: number } = {}
local settled: { [number]: true } = {}
local heldGems = source(0)
local heldXp = source(0)
local isLanding = source(false)
local isPayingOut = source(false)

local scaleOf: () -> number = function(): number
	return 1
end
local gemPayouts: { GemPayout.TPayout } = {}
local xpPayouts: { GemPayout.TPayout } = {}
-- Where each XP payout lands along the plate's bar: from and to, shares of it.
local xpRanges: { Vector2 } = table.create(Tune.PAYOUTS, Vector2.zero)
local nextPayout = 1
local gemsTarget: GuiObject? = nil
local xpTarget: GuiObject? = nil
local lastTickAt = -math.huge

local medals: { [number]: GuiObject } = {}
local stagePrizes: { [number]: GuiObject } = {}
local window: ScrollingFrame? = nil
local drop: () -> number = function(): number
	return 0
end
local play: Play.TPlay

-- How many were finished and not shown yet. Reads a vide source, as every getter here.
function AchievementsController.UnseenCount(): number
	return unseenCount()
end

function AchievementsController.DoneCount(): number
	local count = 0
	for _ in state.Done() do
		count += 1
	end

	return count
end

function AchievementsController.HeldGems(): number
	return heldGems()
end

function AchievementsController.HeldXp(): number
	return heldXp()
end

function AchievementsController.IsLandingGems(): boolean
	return isLanding()
end

-- Whether any prize is still in the air: the screen is drawn until it lands.
function AchievementsController.IsPayingOut(): boolean
	return isPayingOut()
end

-- Where the Gems fly to (the glyph on the HUD's counter) and the XP (the level plate's bar).
function AchievementsController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
end

function AchievementsController.SetXpTarget(bar: GuiObject)
	xpTarget = bar
end

local function tick()
	local now = os.clock()
	if now - lastTickAt < Tune.TICK_GAP then return end
	lastTickAt = now
	SoundsCore.PlayUINamed("UI.UpgradePick", "Tick")
end

local function hold()
	local gems, xp = 0, 0
	for _, amount in owedGems do
		gems += amount
	end
	for _, amount in owedXp do
		xp += amount
	end
	heldGems(gems)
	heldXp(xp)
end

-- `amount` of one kind thrown out of `from`, the HUD let have it as it lands (`take`, told how much has just landed).
-- Nowhere to fly, it is let through at once.
local function throw(isGems: boolean, amount: number, from: GuiObject?, take: (landed: number) -> ())
	if amount <= 0 then return end
	local payout = if isGems then gemPayouts[nextPayout] else xpPayouts[nextPayout]
	local target = if isGems then gemsTarget else xpTarget
	if not payout or not from or not from.Parent or not target or not target.Parent then
		take(amount)
		hold()
		return
	end

	if not isGems then
		-- Each piece lands where the bar's fill will have reached once it has; over a level, to the old level's end.
		local before = ProfileController.Level + (ProfileController.Xp - heldXp()) / PrizesCore.XP_PER_LEVEL
		local after = before + amount / PrizesCore.XP_PER_LEVEL
		local to = if math.floor(after) > math.floor(before) then 1 else after % 1
		xpRanges[nextPayout] = Vector2.new(before % 1, to)
	end
	local last = amount
	payout.Burst(from.AbsolutePosition + from.AbsoluteSize / 2, amount, UiClock.Now(), function(left: number)
		take(last - left)
		last = left
		hold()
		tick()
	end)
end

-- Lets `amount` of what the ones at `indexes` owe through, the first first.
local function takeFrom(owed: { [number]: number }, indexes: { number }, amount: number)
	for _, index in indexes do
		local left = owed[index]
		if not left then continue end
		local part = math.min(left, amount)
		owed[index] = if left > part then left - part else nil
		amount -= part
		if amount <= 0 then return end
	end
end

local function sumOf(owed: { [number]: number }, indexes: { number }): number
	local total = 0
	for _, index in indexes do
		total += owed[index] or 0
	end

	return total
end

-- The medal at `index` on the page's own 1920 x 1080.
local function locate(index: number): { At: Vector2, Size: number }?
	local medal = medals[index]
	local layer = if medal then medal:FindFirstAncestorWhichIsA("LayerCollector") else nil
	local root = if layer then layer:FindFirstChild("Root") :: GuiObject? else nil
	if not medal or not root then return nil end
	local scale = scaleOf()
	local middle = medal.AbsolutePosition + medal.AbsoluteSize / 2 - root.AbsolutePosition
	return { At = middle / scale, Size = medal.AbsoluteSize.X / scale }
end

-- Tells the server the tab has been seen, and writes the same here at once: a look taken again before its State comes
-- back would otherwise play it all again.
local function markSeen()
	local isNews = false
	for index, count in state.Progress() do
		if seen[index] ~= count then
			seen[index] = count
			isNews = true
		end
	end
	unseenCount(0)
	if isNews then ClientNetworkAchievements.Seen.Fire() end
end

local CUES: { [Play.TCue]: (index: number, step: number) -> () } = {
	Fill = function(_, step: number)
		SoundsCore.PlayUIClimb("UI.UpgradePick", "Tick", 0.85 + Tune.TICK_STEP * step)
	end,
	Quick = function(_, step: number)
		SoundsCore.PlayUIClimb("UI.UpgradePick", "Tick", 0.85 + Tune.TICK_STEP * math.min(step, 8))
		SoundsCore.PlayUINamed("UI.Quest", "StampDaily")
	end,
	Leave = function()
		SoundsCore.PlayUINamed("UI.UpgradePick", "Deal")
	end,
	Charge = function(index: number, step: number)
		-- A hardest one's many ticks climb half as fast, to the same height.
		local climbed = if LIST[index].IsHardest then step // 2 else step
		SoundsCore.PlayUIClimb("UI.UpgradePick", "Tick", 0.85 + Tune.TICK_STEP * climbed)
	end,
	Strike = function()
		SoundsCore.PlayUINamed("UI.Achievements", "Strike")
	end,
	-- The name struck into the title: a lighter blow, and what its title's toast plays.
	Forge = function(index: number)
		SoundsCore.PlayUINamed("UI.Quest", "StampDaily")
		SoundsCore.PlayUINamed("UI.UpgradePick", Theme.Rarities[LIST[index].Rarity].Pick)
	end,
	Land = function(index: number)
		SoundsCore.PlayUINamed("UI.UpgradePick", Theme.Rarities[LIST[index].Rarity].Pick)
	end,
}

play = Play.New(state, {
	Sound = function(cue: Play.TCue, index: number, step: number)
		CUES[cue](index, step)
	end,
	Follow = function(index: number)
		if not window or not window.Parent then return end
		Scrollbar.Follow(window, Wall.SpanOf(index, drop()))
	end,
	Locate = locate,
	Pay = function(index: number, order: number)
		local prize = LIST[index].Prizes[order]
		settled[index] = true
		local isGems = prize.Kind == "Gems"
		local owed = if isGems then owedGems else owedXp
		throw(isGems, owed[index] or 0, stagePrizes[order], function(landed: number)
			takeFrom(owed, { index }, landed)
		end)
		if order == #LIST[index].Prizes then nextPayout = nextPayout % Tune.PAYOUTS + 1 end
	end,
	PayTogether = function(indexes: { number })
		local from = medals[indexes[#indexes]]
		for _, index in indexes do
			settled[index] = true
		end
		for _, isGems in { true, false } do
			local owed = if isGems then owedGems else owedXp
			throw(isGems, sumOf(owed, indexes), from, function(landed: number)
				takeFrom(owed, indexes, landed)
			end)
		end
		nextPayout = nextPayout % Tune.PAYOUTS + 1
	end,
	Seen = markSeen,
})

local actions: Types.TAchievementsActions = {
	Pick = function(index: number)
		local now = UiClock.Now()
		-- A pad's press lands on the card under the stage: it is the stage's.
		if play.Skip(now) or state.Picked() == index then return end
		state.Picked(index)
		state.PickedAt(now)
		stir(now + ScreenMotion.Timing.SETTLED)
	end,
	Skip = function()
		play.Skip(UiClock.Now())
	end,
	MarkMedal = function(index: number, medal: GuiObject)
		medals[index] = medal
	end,
	MarkPrize = function(place: "Stage" | "Card", order: number, picture: GuiObject)
		if place == "Stage" then stagePrizes[order] = picture end
	end,
	MarkWindow = function(frame: ScrollingFrame)
		window = frame
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- Works out and starts the showing of what happened since the last look, its wave starting at `at`.
local function startReplay(at: number)
	local replay = Parts.Replay(state.Done(), state.Progress(), seen, at)
	state.Replay(replay)
	play.Start()
	stir(replay.EndsAt + Parts.Beat.TAIL)
end

-- The tab picked or left, or the screen under it opened or shut (QuestsController): `isOn` whether it is the one on
-- show on a screen that is up.
function AchievementsController.SetShown(isOn: boolean, now: number)
	if isOn == isShown then return end
	isShown = isOn
	if not isOn then
		state.LeftAt(now)
		stir(now + ScreenMotion.Timing.SETTLED)
		-- A look cut short is still a look: whatever had not left is let through.
		play.Settle()
		for index in LIST do
			if settled[index] or not state.Done()[LIST[index].Id] then continue end
			settled[index] = true
			owedGems[index], owedXp[index] = nil, nil
		end
		hold()
		return
	end

	vide.batch(function()
		state.ShownAt(now)
		state.PickedAt(-math.huge)
		state.Picked(Parts.Nearest(state.Done(), state.Progress()))
		startReplay(now)
	end)
end

-- The screen it is on opened or shut at `now`.
function AchievementsController.SetOpen(isOpen: boolean, now: number)
	state.IsOpen(isOpen)
	if isOpen then state.OpenedAt(now) end
end

-- The tab's page, for QuestsController/Screen's vide.switch.
function AchievementsController.BuildPage(place: Page.TPlace, present: () -> boolean): (Frame, number)
	drop = function(): number
		return math.round(vide.untrack(place.Lift) / 2)
	end
	stir(UiClock.Now() + ScreenMotion.Timing.SETTLED)
	return Page.Build(state, actions, place, present)
end

-- The moment's stage, over everything on the screen.
function AchievementsController.BuildStage(): { any }
	return Stage.Build(state, actions)
end

-- The payouts' layers, drawn in screen px over the screen's root. `scale` is the screen's.
function AchievementsController.BuildPayouts(scale: () -> number): { any }
	scaleOf = function(): number
		return vide.untrack(scale)
	end
	local layers = {}
	for order = 1, Tune.PAYOUTS do
		local gems = GemPayout.Build(scale, function(): Vector2?
			local glyph = gemsTarget
			if not glyph or not glyph.Parent then return nil end
			return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
		end)
		local xp = GemPayout.Build(scale, function(share: number): Vector2?
			local bar = xpTarget
			if not bar or not bar.Parent then return nil end
			local range = xpRanges[order]
			local size = bar.AbsoluteSize
			return bar.AbsolutePosition + Vector2.new(size.X * (range.X + (range.Y - range.X) * share), size.Y / 2)
		end, EIcons.Rank, "Reel")
		gemPayouts[order] = gems
		xpPayouts[order] = xp
		table.insert(layers, gems.Layer)
		table.insert(layers, xp.Layer)
	end

	return layers
end

-- Holds back from the HUD what every one finished and not shown yet has paid, as the State tells of it.
local function holdUnseen()
	local count = 0
	for index, entry in LIST do
		if not Parts.IsUnseen(state.Done(), seen, index) then
			owedGems[index], owedXp[index] = nil, nil
			-- Forgotten by a command, it may be finished again.
			if not state.Done()[entry.Id] then settled[index] = nil end
			continue
		end
		if settled[index] then continue end
		count += 1
		if owedGems[index] == nil then owedGems[index] = PrizesCore.AmountOf(entry.Prizes, "Gems") end
		if owedXp[index] == nil then owedXp[index] = PrizesCore.AmountOf(entry.Prizes, "Xp") end
	end
	unseenCount(count)
	hold()
end

AchievementsController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("AchievementsController", function()
		local now = UiClock.Now()
		if isShown then play.Step(now) end

		local isGemsBusy, isXpBusy = false, false
		for order, gems in gemPayouts do
			if gems.Step(now) then isGemsBusy = true end
			if xpPayouts[order].Step(now) then isXpBusy = true end
		end
		local isBusy = isGemsBusy or isXpBusy
		if isBusy ~= isPayingOut() then isPayingOut(isBusy) end
		if isGemsBusy ~= isLanding() then isLanding(isGemsBusy) end
	end))
end

ServerNetworkAchievements.Shares.On(function(shares: { number })
	local known = {}
	for index, share in shares do
		if share ~= UNKNOWN_SHARE then known[index] = share end
	end
	state.Shares(known)
end)

ServerNetworkAchievements.State.On(
	function(done: { number }, doneAt: { number }, progress: { number }, seenNow: { number })
		local isDone, finishedAt = {}, {}
		for order, id in done do
			isDone[id] = true
			finishedAt[id] = doneAt[order]
		end
		vide.batch(function()
			state.Done(isDone)
			state.DoneAt(finishedAt)
			state.Progress(progress)
			-- While its own look plays, what this client has seen is its own to say.
			if not play.IsPlaying() then seen = table.clone(seenNow) end
			holdUnseen()
			-- One finished while the tab is up: played on it, the wall already in.
			if isShown and not play.IsPlaying() and unseenCount() > 0 then
				startReplay(UiClock.Now() - Parts.Beat.ENTER)
			end
		end)
	end
)

return Ignis.Register(AchievementsController)
