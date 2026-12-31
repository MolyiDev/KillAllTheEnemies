-- The daily screen's DAILY page (UIMatt.md, Daily Rewards): the 28-day streak by week, and claiming today's reward
-- (DailyRewardsService decides; this asks and shows). DailyController owns the screen round it and shows the page
-- (SetShown) and builds it into its gui (BuildPage).
--
-- A claim is shown in the order it is paid: the card winds up while the server is asked, lets go on the answer, and
-- its Gems fly into the HUD's Gems pill (GemPayout), which holds what is still in the air (HeldGems) and takes each slice
-- as it lands. A top prize is revealed between the two (weaponReveal), waits there for EQUIP or AWESOME!, and its card is
-- let go as it slams back in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Screen = require(script.Screen)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local weaponReveal = require(StarterPlayer.StarterPlayerScripts.Client.Utils.weaponReveal)
local Types = require(script.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkDailyRewards = NetworkMeta.Server.DailyRewards
local ClientNetworkDailyRewards = NetworkMeta.Client.DailyRewards
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local ClientNetworkLoadout = NetworkMeta.Client.Loadout
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- The screen is his 1920 x 1080, fitted inside the viewport whole.
	DESIGN = Vector2.new(1920, 1080),
	-- It is drawn this long after it is hidden, for its way out.
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- How long the clock keeps ticking after a stamp: the longest gesture is shorter.
	MOTION_SECONDS = 2.4,
	-- A card the page was sent to pings again this long after its first, and the clock runs to here.
	FOCUS_SECONDS = 3,
	-- While today's reward waits on the screen, the light crosses its card this often.
	CALL_EVERY = 2.6,
	-- A claim has been shown this long after its card has settled, its Gems landed: the beat to take it in.
	SHOWN_AFTER = 0.35,
})

-- A day's reward let go, by its place in the week: the small days, the big two (Cards' pink), a week's pile. A gun is
-- heard by its reveal.
local DAY_RARITIES = table.freeze({ "Rare", "Rare", "Rare", "Rare", "Epic", "Epic", "Legendary" })

local DailyRewardsController = {}

local state: Types.TDailyState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	CallAt = source(-math.huge),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Day = source(1),
	IsClaimable = source(false),
	OwnedPrizes = source({} :: { [number]: boolean }),
	NextDayAt = source(math.huge),
	SecondsLeft = source(0),
	Week = source(1),
	WeekFrom = source(1),
	WeekAt = source(-math.huge),
	IsPending = source(false),
	PressedAt = source(-math.huge),
	ClaimedDay = source(0),
	ClaimedAt = source(-math.huge),
	ClaimedGems = source(0),
	ClaimedTop = source(0),
	IsTopOut = source(false),
	ReadyAt = source(-math.huge),
	FocusDay = source(0),
	Refused = source(0),
	RefusedAt = source(-math.huge),
}

-- The Gems the profile holds that are still in the air, whether they are landing in the pill right now, and whether
-- any are still flying (the page stays drawn for them).
local heldGems = source(0)
local isLanding = source(false)
local isPayingOut = source(false)
-- The day a streak put back by days away would be on, 0 for none (DailyRewardsCore.SlippedFrom).
local slippedFrom = source(0)
-- How many claims have finished showing: the daily screen moves on after each.
local claimsShown = source(0)

local stir = UiClock.Motion(state.Now)
-- The newest State, applied at once unless a claim is waiting on its answer (that State is the claim's own, and is
-- applied with it).
local latest: { Day: number, IsClaimable: boolean, SecondsLeft: number, Owned: { number }, Slipped: number }? = nil
-- A top prize as it is drawn on its day's card, by the day's place in the week (what it is revealed out of), and one to
-- reveal and when.
local topPicture: ((slot: number) -> GuiObject?)? = nil
local revealTop: DailyRewardsCore.TTop? = nil
local revealAt = math.huge
-- Sends the prize being revealed back to its card unanswered, nil with none out; and whether its buttons can be pressed.
local sendHome: (() -> ())? = nil
local isAsking = source(false)
-- A claim's let-go, still to come: its moment, and the impact its stamp makes.
local releaseAt = math.huge
local impactAt = math.huge
-- The moment today's card pings, for its sound.
local pingAt = math.huge
-- A week's last day claimed: the moment the screen turns to the next week, and that week.
local turnAt = math.huge
local turnWeek = 1
-- When the claim showing now is over, its Gems still to land.
local shownAt = math.huge
local nextCall = math.huge
local payout: GemPayout.TPayout? = nil
local glyphs: { GuiObject } = {}
local gemsTarget: GuiObject? = nil

-- Whether today's reward waits to be claimed. Reads a vide source.
function DailyRewardsController.IsClaimable(): boolean
	return state.IsClaimable()
end

-- The day of the streak he is on. Reads a vide source.
function DailyRewardsController.Day(): number
	return state.Day()
end

-- Whether days away have put the streak back a week, and it has not been claimed since. Reads a vide source.
function DailyRewardsController.HasSlipped(): boolean
	return slippedFrom() > 0
end

-- Whether a claim's Gems are still flying to the pill: the page is drawn until they have landed. Reads a vide source.
function DailyRewardsController.IsPayingOut(): boolean
	return isPayingOut()
end

-- The Gems a claim paid that are still flying to the HUD's pill: the pill shows that many fewer. Reads a vide source.
function DailyRewardsController.HeldGems(): number
	return heldGems()
end

-- Whether a claimed prize is out of its card, being revealed: the screen under it turns no page. Reads a vide source.
function DailyRewardsController.IsRevealing(): boolean
	return state.IsTopOut()
end

-- Whether that prize waits for EQUIP or AWESOME!. Reads a vide source.
function DailyRewardsController.IsAsking(): boolean
	return isAsking()
end

-- AWESOME!: the prize goes back to its card, not put on.
function DailyRewardsController.Dismiss()
	if sendHome then sendHome() end
end

-- How many claims have finished showing (the card settled, the week turned, the Gems landed). Reads a vide source, so
-- an effect on it runs once each claim is over.
function DailyRewardsController.ClaimsShown(): number
	return claimsShown()
end

-- Whether a claim's Gems are landing in the pill now. Reads a vide source.
function DailyRewardsController.IsLandingGems(): boolean
	return isLanding()
end

-- Where the Gems fly to: the glyph on the HUD's Gems pill.
function DailyRewardsController.SetGemsTarget(glyph: GuiObject)
	gemsTarget = glyph
end

-- A day's place in its week.
local function slotOf(day: number): number
	return (day - 1) % DailyRewardsCore.WEEK + 1
end

local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Tune.MOTION_SECONDS)
end

-- The week of the next reward: today's, or tomorrow's once today's is claimed, so a finished week shows the one coming
-- (after day 28 the cycle starts over tomorrow, and its week 1 would read as all claimed today).
local function nextWeek(): number
	local day = state.Day()
	if state.IsClaimable() or day == DailyRewardsCore.DAYS then return DailyRewardsCore.WeekOf(day) end
	return DailyRewardsCore.WeekOf(day + 1)
end

local function showWeek(week: number)
	vide.batch(function()
		state.WeekFrom(state.Week())
		state.Week(week)
		stamp(state.WeekAt, UiClock.Now())
	end)
end

-- The next time the page is shown, it opens on `day`'s week and points at its card (a gun's day, from the weapons
-- screen).
function DailyRewardsController.Focus(day: number)
	state.FocusDay(day)
end

-- Puts the page on show or takes it off. Shown, it comes in `delay` seconds from now (a stamp in the future: the
-- other page clears first), on the week of the day it was sent to (Focus) or of the next reward.
function DailyRewardsController.SetShown(isShown: boolean, delay: number?)
	if state.IsOpen() == isShown then return end
	if not isShown then
		local now = UiClock.Now()
		-- One batch, as the open is: in between, the page reads as shut long ago (day 7's ribbon left, then slapped in
		-- again as the page faded).
		vide.batch(function()
			state.IsOpen(false)
			state.FocusDay(0)
			-- Taken off before it came in: it stays out, rather than showing up to fade.
			stamp(state.ToggledAt, if now < state.ToggledAt() then -math.huge else now)
		end)
		-- What is still out would wait for its answer over the lobby.
		DailyRewardsController.Dismiss()
		return
	end

	local focus = state.FocusDay()
	local week = if focus > 0 then DailyRewardsCore.WeekOf(focus) else nextWeek()
	local at = UiClock.Now() + (delay or 0)
	for slot = 1, DailyRewardsCore.WEEK do
		local top = DailyRewardsCore.TopOf((week - 1) * DailyRewardsCore.WEEK + slot)
		if top then weaponReveal.Warm(top) end
	end
	vide.batch(function()
		state.IsOpen(true)
		stamp(state.ToggledAt, at)
		-- Today's card pings once it has been dealt in, and is called once the page has settled.
		stamp(state.ReadyAt, at)
		pingAt = at + Screen.PingAfter(slotOf(state.Day()))
		-- The focused card's second ping comes later than any stamp's motion: the clock is kept going for it.
		if focus > 0 then stir(at + Tune.FOCUS_SECONDS) end
		nextCall = at + Tune.CALL_EVERY
		state.Week(week)
		state.WeekFrom(week)
		state.WeekAt(-math.huge)
	end)
end

local function refuse(which: number)
	vide.batch(function()
		state.Refused(which)
		stamp(state.RefusedAt, UiClock.Now())
	end)
	uiSounds.Play("Back")
end

local actions: Types.TDailyActions = {
	-- Checked here only to answer at once: the server checks it again.
	Claim = function()
		if state.IsPending() or not state.IsClaimable() then return end
		vide.batch(function()
			state.IsPending(true)
			stamp(state.PressedAt, UiClock.Now())
		end)
		ClientNetworkDailyRewards.Claim.Fire()
	end,
	PickWeek = function(week: number)
		if week == state.Week() then return end
		showWeek(week)
	end,
	Refuse = refuse,
}
lobbyGuide.Guard(actions :: any, {})

-- Claims today's reward, as its card's press does (the benchmark's).
function DailyRewardsController.Claim()
	actions.Claim()
end

-- The week `step` on from the one on show, held at the ends (the pad's triggers).
function DailyRewardsController.TurnWeek(step: number)
	if not state.IsOpen() or state.IsTopOut() then return end
	actions.PickWeek(math.clamp(state.Week() + step, 1, DailyRewardsCore.WEEKS))
end

local function apply()
	local current = latest
	if not current then return end
	local owned = {}
	for _, day in current.Owned do
		owned[day] = true
	end

	-- A new day come up while the screen is up (midnight): its card pings, on its own week.
	local isNewlyReady = current.IsClaimable and (not state.IsClaimable() or state.Day() ~= current.Day)
	state.Day(current.Day)
	state.IsClaimable(current.IsClaimable)
	slippedFrom(current.Slipped)
	if isNewlyReady and state.IsOpen() then
		stamp(state.ReadyAt, UiClock.Now())
		pingAt = UiClock.Now()
		local week = DailyRewardsCore.WeekOf(current.Day)
		if state.Week() ~= week then showWeek(week) end
	end
	state.OwnedPrizes(owned)
	state.NextDayAt(os.clock() + current.SecondsLeft)
end

-- The answer let go: the burst, its sound, and the Gems into the air.
local function release(now: number)
	releaseAt = math.huge
	impactAt = now + Screen.IMPACT_SECONDS
	local gems = state.ClaimedGems()
	local slot = slotOf(state.ClaimedDay())
	-- A gun was heard as it was revealed.
	if state.ClaimedTop() == 0 then uiSounds.Reward(DAY_RARITIES[slot]) end
	local glyph = glyphs[slot]
	if gems <= 0 or not payout or not glyph or not state.IsOpen() then
		heldGems(0)
		return
	end

	local from = glyph.AbsolutePosition + glyph.AbsoluteSize / 2
	payout.Burst(from, gems, now, function(owed: number)
		heldGems(owed)
		isLanding(owed > 0)
	end)
end

-- The claim lets go of its card at `at`, and everything after it follows from there.
local function letGo(at: number)
	local day = state.ClaimedDay()
	releaseAt = at
	state.ClaimedAt(at)
	stir(at + Screen.CLAIM_SECONDS + Tune.MOTION_SECONDS)
	shownAt = at + Screen.CLAIM_SECONDS + Tune.SHOWN_AFTER
	-- A week's last day: once the card has settled, the screen turns to the week coming, so it reads as going on.
	if day % DailyRewardsCore.WEEK ~= 0 or day >= DailyRewardsCore.DAYS then return end
	turnAt = at + Screen.TURN_SECONDS
	turnWeek = DailyRewardsCore.WeekOf(day + 1)
	shownAt = math.max(shownAt, turnAt + Screen.WINK_AFTER_TURN_SECONDS + Tune.SHOWN_AFTER)
end

-- Puts `top` on: a gun in its tier, in its own look; a piece or a cosmetic on the body. The server checks it is owned.
-- Heard as it lands on its card (RevealScreen).
local function equip(top: DailyRewardsCore.TTop)
	if top.Kind == "Gun" then
		ClientNetworkLoadout.Equip.Fire(top.Id, 0)
	else
		ClientNetworkEquipment.PutOn.Fire({ EquipmentCore.LookByName[top.Name].Id })
	end
end

-- Takes `top` out of its card (`picture`), shows it, and lets go of the claim as it is back.
local function reveal(top: DailyRewardsCore.TTop, picture: GuiObject)
	state.IsTopOut(true)
	-- GOOBER's lesson takes every press but the one it asks for: no buttons then, and it goes back by itself.
	local canAsk = not vide.untrack(lobbyGuide.IsHeld)
	sendHome = weaponReveal.Play(top, picture, function()
		sendHome = nil
		vide.batch(function()
			state.IsTopOut(false)
			letGo(UiClock.Now())
		end)
	end, {
		Choice = if canAsk
			then {
				Equip = function()
					equip(top)
				end,
				OnAsking = isAsking,
			}
			else nil,
	})
end

-- Whether the page is on show. Reads a vide source.
function DailyRewardsController.IsShown(): boolean
	return state.IsOpen()
end

-- The page, for the shell to scale and cut (his 1920 x 1080, standing `lift` px under its own place), and the layer
-- its Gems fly in; built once inside the daily screen's vide root.
function DailyRewardsController.BuildPage(lift: () -> number): (Frame, Instance)
	-- Drawn only while it is on show, still leaving, or its Gems are still in the air: hidden, it costs nothing.
	local isDrawn = vide.derive(function(): boolean
		return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS or isPayingOut()
	end)
	local built = GemPayout.Build(state.Scale, function(): Vector2?
		local glyph = gemsTarget
		if not glyph or not glyph.Parent then return nil end
		return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
	end)
	payout = built
	local children, cardGlyphs, packPiece = Screen.Build(state, actions, lift)
	glyphs = cardGlyphs
	topPicture = packPiece

	return create("Frame")({
		Name = "DailyRewards",
		Size = UDim2.fromOffset(Tune.DESIGN.X, Tune.DESIGN.Y),
		BackgroundTransparency = 1,
		Visible = isDrawn,
		children,
	}),
		built.Layer
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

DailyRewardsController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("DailyRewardsController", function()
		local now = UiClock.Now()
		local top = revealTop
		if top and now >= revealAt then
			revealTop = nil
			local picture = if topPicture and state.IsOpen() then topPicture(slotOf(state.ClaimedDay())) else nil
			if picture then
				reveal(top, picture)
			else
				letGo(now)
			end
		end
		if now >= releaseAt then release(now) end
		if now >= impactAt then
			impactAt = math.huge
			uiSounds.Play("Stamp")
		end
		if now >= pingAt then
			pingAt = math.huge
			if state.IsOpen() and state.IsClaimable() then uiSounds.RarityStep("Rare") end
		end
		if now >= turnAt then
			turnAt = math.huge
			if state.IsOpen() and state.Week() == turnWeek - 1 then showWeek(turnWeek) end
		end

		local isUp = state.IsOpen() or now - state.ToggledAt() < Tune.LEAVE_SECONDS
		if isUp then
			local left = math.max(0, math.ceil(state.NextDayAt() - os.clock()))
			if left ~= state.SecondsLeft() then state.SecondsLeft(left) end
			-- The call keeps the clock ticking only while its light crosses, so a screen waiting redraws nothing between.
			if now >= nextCall and state.IsClaimable() and not state.IsPending() then
				nextCall = now + Tune.CALL_EVERY
				state.CallAt(now)
				stir(now + Screen.CALL_SECONDS)
			end
		end

		local current = payout
		local isBusy = current ~= nil and current.Step(now)
		if isBusy ~= isPayingOut() then isPayingOut(isBusy) end
		if now >= shownAt and not isBusy then
			shownAt = math.huge
			claimsShown(claimsShown() + 1)
		end
	end))

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	updateScale()
end

ServerNetworkDailyRewards.State.On(
	function(day: number, isClaimable: boolean, secondsLeft: number, owned: { number }, slipped: number)
		latest = { Day = day, IsClaimable = isClaimable, SecondsLeft = secondsLeft, Owned = owned, Slipped = slipped }
		if state.IsPending() then return end
		vide.batch(apply)
	end
)

-- Always after the State it changed (DailyRewardsService), so `latest` is the claim's own.
ServerNetworkDailyRewards.Claimed.On(function(day: number, gems: number, topId: number)
	local now = UiClock.Now()
	vide.batch(function()
		state.IsPending(false)
		apply()
		if day == 0 then
			refuse(state.Day())
			return
		end

		-- The Gems are the profile's already: the pill holds them back until they land.
		heldGems(gems)
		state.ClaimedDay(day)
		state.ClaimedGems(gems)
		state.ClaimedTop(topId)
		local woundAt = math.max(now, state.PressedAt() + Screen.WIND_UP_SECONDS)
		local top = if topId ~= 0 then DailyRewardsCore.TopOf(day) else nil
		if not top or not state.IsOpen() then
			letGo(woundAt)
			return
		end
		-- A top prize is revealed first: its card stays wound until it slams back in, whenever that is, and is let go by it.
		revealTop, revealAt = top, woundAt
		state.ClaimedAt(math.huge)
	end)
end)

return Ignis.Register(DailyRewardsController)
