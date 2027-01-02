-- The achievements (AchievementsCore) in the lobby: the ACHIEVEMENTS tab of the orders screen, whose page this builds
-- (Page, and Stage over the whole screen) and OrdersController puts on its third tab. One's prizes wait from the
-- moment it is finished, wherever that is (AchievementsService), until its player looks at the tab: nothing is pressed,
-- the look itself gets them (Achievements.Seen, paid by the server from the save) and plays what happened since the
-- last (Parts.Replay, Play), the Gems flying into the HUD's counter and the XP into the level plate (prizeFlights),
-- both held back from the HUD (HeldGems, HeldXp) only while they fly. A weapon among them is then revealed out of its
-- medal (weaponReveal), over EQUIP or AWESOME!.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local WeaponsController = require(script.Parent.WeaponsController)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local Page = require(script.Page)
local Parts = require(script.Parts)
local Play = require(script.Play)
local Stage = require(script.Stage)
local Types = require(script.Types)
local Wall = require(script.Wall)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local heldPrizes = require(script.Parent.Parent.Utils.heldPrizes)
local prizeFlights = require(script.Parent.Parent.Utils.prizeFlights)
local weaponReveal = require(script.Parent.Parent.Utils.weaponReveal)

local ServerNetworkAchievements = NetworkMeta.Server.Achievements
local ClientNetworkAchievements = NetworkMeta.Client.Achievements
local ClientNetworkLoadout = NetworkMeta.Client.Loadout
local source = vide.source
local LIST = AchievementsCore.LIST

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- Payouts in the air at once: the staged ones take turns, and those struck on the wall share one.
	PAYOUTS = 3,
	-- Each tick of a run is this much higher than the last (about a whole tone).
	TICK_STEP = 0.12,
	-- From Epic up the rarity's own sound lands with the strike, both this many dB down: at full they pile up under
	-- 500 Hz, and a Mythic's come up to full (Assets/sounds/Review/PlaytestDec26/strike_rarity.py).
	STRUCK_DB = { Epic = -1, Legendary = -2, Mythic = -2 } :: { [string]: number },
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
	Finals = source({} :: { number }),
	Shares = source({} :: { [number]: number }),
	Picked = source(1),
	PickedAt = source(-math.huge),
	Replay = source(nil :: Types.TReplay?),
	Place = source({ At = Parts.Stage.MEDAL, Size = Parts.Wall.MEDAL }),
}

local stir = UiClock.Motion(state.Now)

-- How far each had got when the tab last showed it, by index (the server's, and this client's the moment it says so).
local seen: { number } = table.create(#LIST, 0)
-- The server's last word on it, which waits for a look's showing to end; and what this look has asked for.
local seenTold: { number }? = nil
local asked: { [number]: true } = {}
local isShown = false
-- Finished with their prizes still to get, for the HUD's and the tab's count, and the XP of them.
local unseenCount = source(0)
local waitingXp = source(0)
-- What the looks have asked for and is still to land, by index (heldPrizes), and how it flies.
local held = heldPrizes.New()
local flights = prizeFlights.New(held, Tune.PAYOUTS)
-- The State as the server last sent it.
local told: { Done: { number }, DoneAt: { number }, Progress: { number }, Seen: { number }, Finals: { number } }? = nil

local scaleOf: () -> number = function(): number
	return 1
end
local nextPayout = 1

local medals: { [number]: GuiObject } = {}
local stagePrizes: { [number]: GuiObject } = {}
local window: ScrollingFrame? = nil
local drop: () -> number = function(): number
	return 0
end
local play: Play.TPlay
-- The weapons this look gives a player who had none of them, by index, still to be revealed; whether one is out, what
-- sends it home unanswered, and whether its buttons can be pressed.
local won: { number } = {}
local isRevealing = false
local sendHome: (() -> ())? = nil
local isAsking = source(false)
-- When the one the tab was opened on is brought into view: once the wall is in.
local focusAt = math.huge

-- How many wait to be got, and the XP they will give. Reads a vide source, as every getter here.
function AchievementsController.UnseenCount(): number
	return unseenCount()
end

function AchievementsController.WaitingXp(): number
	return waitingXp()
end

function AchievementsController.DoneCount(): number
	local count = 0
	for _ in state.Done() do
		count += 1
	end

	return count
end

-- Whether the achievement named `name` is finished.
function AchievementsController.IsFinished(name: string): boolean
	return state.Done()[AchievementsCore.ByName[name].Id] == true
end

function AchievementsController.HeldGems(): number
	return held.Gems()
end

function AchievementsController.HeldXp(): number
	return held.Xp()
end

function AchievementsController.IsLandingGems(): boolean
	return flights.IsLandingGems()
end

-- Whether a weapon just won waits for EQUIP or AWESOME!. Reads a vide source.
function AchievementsController.IsAsking(): boolean
	return isAsking()
end

-- Sends it back to its medal, as AWESOME! does.
function AchievementsController.Dismiss()
	if sendHome then sendHome() end
end

-- Whether any prize is still in the air: the screen is drawn until it lands.
function AchievementsController.IsPayingOut(): boolean
	return flights.IsPayingOut()
end

-- Where the Gems fly to (the glyph on the HUD's counter) and the XP (the level plate's bar).
function AchievementsController.SetGemsTarget(glyph: GuiObject)
	flights.SetGemsTarget(glyph)
end

function AchievementsController.SetXpTarget(bar: GuiObject)
	flights.SetXpTarget(bar)
end

-- What is left of `kind` at `indexes` thrown out of `piece`, on the payout whose turn it is.
local function throw(kind: heldPrizes.TKind, indexes: { number }, piece: GuiObject?)
	local from = if piece and piece.Parent then piece.AbsolutePosition + piece.AbsoluteSize / 2 else nil
	flights.Throw(kind, indexes, nextPayout, from, UiClock.Now())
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

-- Counts what waits, as the State or a look changes it.
local function countUnseen()
	local count, xp = 0, 0
	for index, entry in LIST do
		if not Parts.IsUnseen(state.Done(), seen, index) then continue end
		count += 1
		xp += PrizesCore.AmountOf(entry.Prizes, "Xp")
	end
	unseenCount(count)
	waitingXp(xp)
end

-- Looks: the server pays what waits (the State it answers with says so), and until that is back the same is written
-- here, so a look taken again meanwhile does not play it twice.
local function ask()
	local isNews = false
	for index, entry in LIST do
		if not Parts.IsUnseen(state.Done(), seen, index) then continue end
		held.Ask(index, { index }, PrizesCore.AmountOf(entry.Prizes, "Gems"), PrizesCore.AmountOf(entry.Prizes, "Xp"))
		asked[index] = true
		local gun = AchievementsCore.GunOf(entry)
		if gun and not WeaponsController.Levels()[gun.Id] then
			table.insert(won, index)
			weaponReveal.Warm(gun)
		end
	end
	for index, count in state.Progress() do
		if seen[index] ~= count then
			seen[index] = count
			isNews = true
		end
	end
	countUnseen()
	if isNews then ClientNetworkAchievements.Seen.Fire() end
end

local CUES: { [Play.TCue]: (index: number, step: number) -> () } = {
	Fill = function(_, step: number)
		uiSounds.Tick(0.85 + Tune.TICK_STEP * step)
	end,
	Quick = function(_, step: number)
		uiSounds.Tick(0.85 + Tune.TICK_STEP * math.min(step, 8))
		SoundsCore.PlayUINamed("UI.Order", "StampDaily")
	end,
	Leave = function()
		uiSounds.Play("Deal")
	end,
	Charge = function(index: number, step: number)
		-- A hardest one's many ticks climb half as fast, to the same height.
		local climbed = if LIST[index].IsHardest then step // 2 else step
		uiSounds.Tick(0.85 + Tune.TICK_STEP * climbed)
	end,
	Rise = function()
		SoundsCore.PlayUINamed("UI.Achievements", "StageRises")
	end,
	-- Bigger than the match's card, which keeps its own Strike.
	Strike = function(index: number)
		local rarity = LIST[index].Rarity
		local db = Tune.STRUCK_DB[rarity]
		SoundsCore.PlayUINamed("UI.Achievements", "StageStrike", nil, if db then 10 ^ (db / 20) else nil)
		if db then uiSounds.Reward(rarity, db) end
	end,
	-- The name struck into the title: a lighter blow, and what its title's toast plays, but for one heard at the
	-- strike.
	Forge = function(index: number)
		local rarity = LIST[index].Rarity
		SoundsCore.PlayUINamed("UI.Order", "StampDaily")
		if not Tune.STRUCK_DB[rarity] then uiSounds.Reward(rarity) end
	end,
	Land = function(index: number)
		local rarity = LIST[index].Rarity
		if Tune.STRUCK_DB[rarity] then
			uiSounds.Play("Stamp")
		else
			uiSounds.Reward(rarity)
		end
	end,
}

-- Works out and starts the showing of what happened since the last look, its wave starting at `at`.
local function startReplay(at: number)
	local replay = Parts.Replay(state.Done(), state.Progress(), seen, at)
	state.Replay(replay)
	play.Start()
	stir(replay.EndsAt + Parts.Beat.TAIL)
	ask()
end

-- Takes the server's last word once nothing plays, and plays what has finished since this look asked. What it asked for
-- and was not given (the save took no write) waits for the next look.
local function catchUp()
	if play.IsPlaying() or isRevealing then return end
	if seenTold then seen = seenTold end
	seenTold = nil
	countUnseen()
	if not isShown then return end
	for index in LIST do
		if asked[index] or not Parts.IsUnseen(state.Done(), seen, index) then continue end
		-- The wall is already in.
		startReplay(UiClock.Now() - Parts.Beat.ENTER)
		return
	end
end

-- The wall brought to the medal at `index`.
local function follow(index: number)
	if not window or not window.Parent then return end
	Scrollbar.Follow(window, Wall.SpanOf(index, drop()))
end

-- Reveals the weapons the look gave, one after another, then takes the server's last word. One the server has not given
-- by now (its write failed) is not told.
local function revealWon()
	if not isShown then table.clear(won) end
	-- The tab shut and opened again with one still on its way home: the new look's own end comes back here.
	if isRevealing or play.IsPlaying() then return end
	local index = table.remove(won, 1)
	if not index then
		catchUp()
		return
	end
	local gun = AchievementsCore.GunOf(LIST[index]) :: TData.TGun
	if not WeaponsController.Levels()[gun.Id] then
		revealWon()
		return
	end

	isRevealing = true
	-- GOOBER's lesson takes every press but the one it asks for: no buttons then, and it goes back by itself.
	local canAsk = not vide.untrack(lobbyGuide.IsHeld)
	sendHome = weaponReveal.Play(gun, medals[index], function()
		sendHome = nil
		isRevealing = false
		isAsking(false)
		revealWon()
	end, {
		Choice = if canAsk
			then {
				Equip = function()
					ClientNetworkLoadout.Equip.Fire(gun.Id, 0)
				end,
				OnAsking = isAsking,
			}
			else nil,
	})
end

play = Play.New(state, {
	Sound = function(cue: Play.TCue, index: number, step: number)
		CUES[cue](index, step)
	end,
	Follow = follow,
	Locate = locate,
	Pay = function(index: number, order: number)
		local prize = LIST[index].Prizes[order]
		if order == #LIST[index].Prizes then nextPayout = nextPayout % Tune.PAYOUTS + 1 end
		-- Only what is counted flies to its counter: a cosmetic is owned already and only flashes.
		if not PrizesCore.IsCounted(prize.Kind) then return end
		throw(if prize.Kind == "Gems" then "Gems" else "Xp", { index }, stagePrizes[order])
	end,
	PayTogether = function(indexes: { number })
		local from = medals[indexes[#indexes]]
		throw("Gems", indexes, from)
		throw("Xp", indexes, from)
		nextPayout = nextPayout % Tune.PAYOUTS + 1
	end,
	Over = function()
		revealWon()
	end,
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

-- The tab picked or left, or the screen under it opened or shut (OrdersController): `isOn` whether it is the one on
-- show on a screen that is up. `name`: the one to have on the card, brought into view; the nearest to done without it.
function AchievementsController.SetShown(isOn: boolean, now: number, name: string?)
	if isOn == isShown then return end
	isShown = isOn
	table.clear(asked)
	if not isOn then
		state.LeftAt(now)
		stir(now + ScreenMotion.Timing.SETTLED)
		-- What had not left yet is let through: it was paid as the look began.
		play.Settle()
		AchievementsController.Dismiss()
		for index in LIST do
			held.LetThrough(index)
		end
		return
	end

	vide.batch(function()
		state.ShownAt(now)
		state.PickedAt(-math.huge)
		local entry = if name then AchievementsCore.ByName[name] else nil
		state.Picked(
			if entry then AchievementsCore.IndexOf[entry.Id] else Parts.Nearest(state.Done(), state.Progress())
		)
		focusAt = if entry then now + Parts.Beat.ENTER else math.huge
		startReplay(now)
	end)
end

-- The screen it is on opened or shut at `now`.
function AchievementsController.SetOpen(isOpen: boolean, now: number)
	state.IsOpen(isOpen)
	if isOpen then state.OpenedAt(now) end
end

-- The tab's page, for OrdersController/Screen's vide.switch.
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

-- The payouts' layers (prizeFlights.Build).
function AchievementsController.BuildPayouts(scale: () -> number, xpHeld: () -> number): { any }
	scaleOf = function(): number
		return vide.untrack(scale)
	end
	return flights.Build(scale, xpHeld)
end

AchievementsController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("AchievementsController", function()
		local now = UiClock.Now()
		if isShown then play.Step(now) end
		-- Held until the look is over: even an empty one lasts as long as the tab takes to come in, and a staged one scrolls
		-- the wall itself.
		if isShown and now >= focusAt and not play.IsPlaying() then
			focusAt = math.huge
			follow(state.Picked())
		end
		flights.Step(now)
	end))
end

ServerNetworkAchievements.Shares.On(function(shares: { number })
	local known = {}
	for index, share in shares do
		if share ~= UNKNOWN_SHARE then known[index] = share end
	end
	state.Shares(known)
end)

-- The server's last word onto the tab. While orders are switched off nothing is paid: what waits is not shown, and is
-- there once they are back on.
local function apply()
	local wire = told
	if not wire then return end
	local isOn = SwitchesCore.IsSystemOn(ESystems.Orders)
	local seenNow = if isOn then wire.Seen else wire.Progress
	local isDone, finishedAt = {}, {}
	for order, id in wire.Done do
		isDone[id] = true
		finishedAt[id] = wire.DoneAt[order]
	end
	local function isWaiting(index: number): boolean
		return Parts.IsUnseen(isDone, seenNow, index)
	end

	vide.batch(function()
		state.Done(isDone)
		state.DoneAt(finishedAt)
		state.Progress(wire.Progress)
		state.Finals(wire.Finals)
		if isOn then held.Settle(isWaiting) end
		seenTold = table.clone(seenNow)
		-- While a look plays, or a weapon of it is out, only the count: its end takes the rest.
		if play.IsPlaying() or isRevealing then
			countUnseen()
		else
			catchUp()
		end
	end)
end

ServerNetworkAchievements.State.On(
	function(done: { number }, doneAt: { number }, progress: { number }, seenNow: { number }, finals: { number })
		told = { Done = done, DoneAt = doneAt, Progress = progress, Seen = seenNow, Finals = finals }
		apply()
	end
)

SwitchesCore.Observe(apply)

return Ignis.Register(AchievementsController)
