--!nonstrict
-- GOOBER's loaners on the HUD (LoanerController, LoanerCore; PlanLoaner.md), on a root of their own (HudLoaner):
-- The mystery weapon, beside the wave plate all run long: the dark shape of the real next one, a question mark and the wave
-- it comes on. It lights up the wave before, and knocks while its wave is on and something else holds it back. As it is
-- sent down, the shape goes white and shoots off the top of the screen, where the capsule comes from.
-- The charge, in the boss strip's place while a loaner is in hand: its picture slams in as every announcement's does
-- (UI/BurstCard) at the moment the weapon slams into the hands, its name beside it, and its one bar fills. Whole until the
-- first shot, it runs down, goes pink and is struck once a second at the last, and breaks into pieces as it runs dry.
-- What GOOBER says of both is here too.
--
-- `New` steps it off what its owner hands it, so a story plays it with no controller.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EventPanel = require(script.Parent.EventPanel)
local Types = require(script.Parent.Types)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- GOOBER's own colour (UI/Radio/Goober), which every loaner has, and the blue the charge's card is baked in.
local BLUE = Color3.fromRGB(92, 222, 255)
local CARD_BLUE = Color3.fromRGB(89, 191, 255)

-- The charge's card, in px at 1080.
local Card = table.freeze({
	SIZE = Vector2.new(560, 92),
	-- The picture's box (its burst's is square, this wide) and its middle: it breaks out over the card's top and foot.
	PICTURE = 224,
	PICTURE_AT = Vector2.new(108, 44),
	-- The light it throws is a smaller one's: at its own size the rays crossed the wave plate's words.
	LIGHT = 130,
	WORDS_X = 222,
	WORDS_RIGHT = 20,
	NAME = 34,
	NAME_Y = 28,
	BAR_Y = 63,
	BAR_HEIGHT = 26,
	BAR_EDGE = 3,
	TIP = 4,
	TIP_GLOW = 84,
	SPARKS = 5,
	SPARK = 7,
	-- What stands under it keeps this far off its foot, which the picture passes.
	FOOT = 10,
})
local BAR_WIDTH = Card.SIZE.X - Card.WORDS_X - Card.WORDS_RIGHT
local BAR_STEPS = BAR_WIDTH - 2 * Card.BAR_EDGE

-- The mystery weapon, in px at 1080.
local Next = table.freeze({
	SIZE = Vector2.new(150, 88),
	-- Off the wave plate's left edge (Wave's PLATE), level with it.
	PLATE_HALF = 190,
	GAP = 18,
	TOP = 16,
	-- Where the top bar's icons take that place (a phone no wider than 16:9): its corner, beside the weapon card.
	ASIDE = Vector2.new(246, 410),
	-- The shape's box (GunPicture.FIT's shape) and its middle, the question mark and the wave under it. The mark stands
	-- beside the shape: over it, an axe and a spatula were the same dark spot, with nothing to guess from.
	SHAPE = Vector2.new(134, 70),
	SHAPE_X = 64,
	SHAPE_Y = 36,
	MARK = 40,
	MARK_X = 130,
	MARK_Y = 30,
	WAVE = 21,
	WAVE_Y = 73,
	WAVE_MOST = 136,
	-- Sent down: how far up the shape goes, off the screen's top from either place.
	RISE = 640,
	CROUCH = 12,
})

local Timing = table.freeze({
	-- The charge's card comes in this much bigger, for as long as it is news, and settles.
	BIG = 1.24,
	SETTLE_AT = 1.15,
	SETTLE = 0.4,
	-- And its rays go with that: fifteen seconds of them over the wave plate would hold every eye there.
	RAYS_OUT = 0.6,
	-- The bar pours full as the picture lands.
	FILL_AT = 0.1,
	FILL = 0.32,
	FULL_FLASH = 0.4,
	-- A light along the whole bar while it waits for its first shot, one every so often.
	READY_EVERY = 1.3,
	READY = 0.6,
	-- A square off the running end lives this long.
	SPARK = 0.5,
	-- Each of its last seconds: struck white, and shaken this many px.
	TICK = 0.32,
	SHAKE = 5,
	PUNCH = 0.06,
	TICK_HEAT = 0.4,
	-- Dry: white for a moment, then in pieces.
	CRACK = 0.07,
	PIECES = 0.95,
	-- Over with no charge spent (its player down, the run over).
	OUT = 0.22,
	-- The mystery weapon: in, lit, knocking, and sent down.
	NEXT_IN = 0.34,
	WAKE = 0.45,
	KNOCK = 0.42,
	KNOCK_PX = 4,
	SENT = 0.42,
	SWAP = 0.4,
})
-- A knock every so many seconds, the wave before and while its wave waits for it.
local KNOCK_EVERY = table.freeze({ 6, 1.8 })

-- Seconds after a loan's end: what GOOBER says of it, once their own weapon is back up, and the next shape. He waits so long
-- for another's line to be over before he lets it be.
local After = table.freeze({
	SAY = LoanerCore.DRY_SECONDS + 0.15,
	SAY_WAITS = 5,
	NEXT = LoanerCore.DRY_SECONDS + 1.1,
	NEXT_OVER = 0.4,
	-- The word that nothing else is told of around it (IsBusy).
	BUSY = 2.4,
})

-- One after the other, never the same twice running. A line whose words change needs its voice made again (UI/Radio/speak).
local COMING = table.freeze({
	Translate.Mark("Try this one! It <font color='#FFC13B'>won't last</font>!"),
	Translate.Mark("Special delivery! <font color='#FFC13B'>Use it quick</font>!"),
	Translate.Mark("Here comes a <font color='#FFC13B'>big one</font>! Make it count!"),
})
local DRY = table.freeze({
	Translate.Mark("Out of juice!\nI'll have another in <font color='#FFC13B'>{waves} waves</font>."),
	Translate.Mark("That's all it had!\nThe next one is <font color='#FFC13B'>{waves} waves</font> away."),
})
-- The next one's wave is the one after this, and with none coming.
local DRY_NEXT = Translate.Mark("Out of juice!\nI'll have another <font color='#FFC13B'>next wave</font>.")
local DRY_LAST = Translate.Mark("Out of juice!")
-- How long each stays once whole: the first is gone as the weapon lands.
local HOLD_COMING = 1.1
local HOLD_DRY = 2.4

local EWake = table.freeze({ Asleep = 0, Near = 1, Due = 2 })

local burstPower = ERarities.Legendary

local Loaner = {}

-- How long its going takes, for whoever stands under it.
Loaner.OUT_SECONDS = Timing.PIECES

-- What its owner knows (LoanerController's own fields) and does.
export type TWatch = {
	-- This player's loan (LoanerController.TLoan: times on `GameNow`), nil for none.
	Loan: () -> Types.TLoan?,
	Next: () -> { Gun: TData.TGun?, Wave: number },
	Charge: () -> number,
	-- TimeCore's match clock.
	GameNow: () -> number,
	-- Keeps the HUD's own clock (state.Now) running: the boss strip makes room off it.
	Stir: (untilAt: number) -> (),
	-- GOOBER says `text`, `voice` its words as its voice is named by. Returns the line's place among those said.
	Say: (text: string, mood: string, hold: number, voice: string) -> number,
	-- Line `id` goes, if it is still the one up.
	Hush: (id: number) -> (),
	IsSpeaking: () -> boolean,
	-- The HUD is out of sight or a screen is over it: nothing is said, and what is up goes.
	IsHidden: () -> boolean,
}

function Loaner.NewState(): Types.TLoanerState
	return {
		Clock = source(0),
		At = source(-math.huge),
		EndedAt = source(-math.huge),
		IsDry = source(false),
		Gun = source(nil),
		Charge = source(1),
		IsRunning = source(false),
		IsLow = source(false),
		TickAt = source(-math.huge),
		SentAt = source(-math.huge),
		Next = {
			Gun = source(nil),
			Wave = source(0),
			IsShown = source(false),
			At = source(-math.huge),
			IsReturn = source(false),
			SwappedAt = source(-math.huge),
			Wake = source(EWake.Asleep),
			WokeAt = source(-math.huge),
			KnockAt = source(-math.huge),
		},
	}
end

-- Whether the charge is in the strip's place, its pieces included.
local function isCardUp(state: Types.THudState): boolean
	local loaner = state.Loaner
	local at, endedAt = loaner.At(), loaner.EndedAt()
	if at == -math.huge or state.Phase() == "Ended" then return false end
	if endedAt < at then return true end
	return loaner.Clock() - endedAt < (if loaner.IsDry() then Timing.PIECES else Timing.OUT)
end

-- Whether anything of it is drawn: its root is off otherwise.
function Loaner.IsUp(state: Types.THudState): boolean
	local loaner = state.Loaner
	return loaner.Next.IsShown() or isCardUp(state) or loaner.Clock() - loaner.SentAt() < Timing.SENT
end

-- One HUD's: steps the state and says GOOBER's lines.
export type TLoaner = {
	-- One HUD step, `now` on UiClock.
	Step: (now: number) -> (),
	-- From one's fall until it has been told that it is over: the tag for a gun to buy and the first run's line wait.
	IsBusy: (now: number) -> boolean,
	-- From one's fall until its name has been read: no toast comes over that.
	IsArriving: (now: number) -> boolean,
}

function Loaner.New(state: Types.THudState, watch: TWatch): TLoaner
	local loaner = state.Loaner
	local coming = loaner.Next
	local stir = UiClock.Motion(loaner.Clock)
	-- The loan last seen, and how far it has got here.
	local seen: Types.TLoan? = nil
	local hasLanded, hasEnded = false, true
	local endedAt = -math.huge
	-- When the last one ran dry: the next shape's coming in is heard after that alone, never over a fallen player.
	local driedAt = -math.huge
	local nextFrom = -math.huge
	local ticks = 0
	local knockAt = math.huge
	-- The line waiting to be said, until when, and the one up.
	local waiting: { Text: () -> (string, string), Mood: string, Hold: number, From: number, Until: number }? = nil
	local saidId = 0
	local comingSaid, drySaid = 0, 0

	local function dryLine(): (string, string)
		local ahead = watch.Next()
		local waves = ahead.Wave - state.Round()
		if not ahead.Gun or waves <= 0 then return DRY_LAST, DRY_LAST end
		if waves == 1 then return DRY_NEXT, DRY_NEXT end
		drySaid += 1
		local line = DRY[(drySaid - 1) % #DRY + 1]
		return Translate.F(line, { waves = waves }), (string.gsub(line, "{waves}", tostring(waves)))
	end

	local function stepLine(now: number)
		if watch.IsHidden() then
			if saidId ~= 0 then watch.Hush(saidId) end
			saidId = 0
			-- What was not said by now is news no more once the HUD is back.
			waiting = nil
			return
		end
		local line = waiting
		if not line or now < line.From then return end
		if now > line.Until then
			waiting = nil
			return
		end
		if watch.IsSpeaking() and line.From ~= line.Until then return end
		waiting = nil
		local text, voice = line.Text()
		-- A voice's name has no line break in it.
		saidId = watch.Say(text, line.Mood, line.Hold, (string.gsub(voice, "\n", " ")))
	end

	-- The charge's card goes: in pieces, or with no word where it never ran dry.
	local function close(now: number, isDry: boolean)
		loaner.IsDry(isDry)
		loaner.Charge(0)
		loaner.EndedAt(now)
		stir(now + Timing.PIECES)
		watch.Stir(now + EventPanel.LEAVE_SECONDS + 1)
	end

	local function stepLoan(now: number)
		local loan = watch.Loan()
		if loan ~= seen then
			-- Another handed over it, or a run started over: nobody told that it ended.
			if hasLanded and not hasEnded then close(now, false) end
			seen = loan
			hasLanded, hasEnded = false, loan == nil or loan.EndedAt ~= nil
			if not loan or hasEnded then return end
			-- On its way: the shape goes up for it, and GOOBER says so over whatever he was saying.
			if coming.IsShown() then
				coming.IsShown(false)
				loaner.SentAt(now)
				stir(now + Timing.SENT)
			end
			comingSaid += 1
			local line = COMING[(comingSaid - 1) % #COMING + 1]
			waiting = {
				Text = function(): (string, string)
					return line, line
				end,
				Mood = "Glad",
				Hold = HOLD_COMING,
				From = now,
				Until = now,
			}
			return
		end
		if not loan or hasEnded then return end

		if loan.EndedAt then
			hasEnded = true
			endedAt = now
			local isDry = loan.Why == LoanerCore.EEnds.Dry
			nextFrom = now + (if isDry then After.NEXT else After.NEXT_OVER)
			if isDry then
				driedAt = now
				waiting = {
					Text = dryLine,
					Mood = "Wink",
					Hold = HOLD_DRY,
					From = now + After.SAY,
					Until = now + After.SAY + After.SAY_WAITS,
				}
			end
			if hasLanded then close(now, isDry) end
			return
		end

		local gameNow = watch.GameNow()
		-- So that the picture lands with the weapon.
		if not hasLanded then
			if gameNow < loan.HeldAt - BurstCard.Timing.FALL then return end
			hasLanded = true
			ticks = 0
			loaner.Gun(loan.Gun)
			loaner.Charge(1)
			loaner.IsRunning(false)
			loaner.IsLow(false)
			loaner.EndedAt(-math.huge)
			loaner.At(now)
			watch.Stir(now + EventPanel.LANDING_SECONDS)
		end

		-- In the steps the bar is drawn in, about a px each.
		loaner.Charge(math.ceil(watch.Charge() * BAR_STEPS) / BAR_STEPS)
		local endsAt = loan.EndsAt
		loaner.IsRunning(endsAt ~= nil)
		if endsAt then
			local left = math.max(0, math.ceil(endsAt - gameNow))
			local isLow = left <= LoanerCore.LOW_SECONDS
			loaner.IsLow(isLow)
			if isLow and left ~= ticks and left > 0 then
				ticks = left
				loaner.TickAt(now)
			end
		end
		-- The card moves all the while: the bar's end, its light, the rays behind the picture.
		stir(now + 0.5)
	end

	-- What the next one's wave says of it.
	local function wakeOf(wave: number): number
		local ahead = wave - state.Round()
		return if ahead <= 0 then EWake.Due elseif ahead == 1 then EWake.Near else EWake.Asleep
	end

	local function stepNext(now: number)
		local ahead = watch.Next()
		local phase = state.Phase()
		local isOnRun = phase == "Fighting" or phase == "Preparing" or phase == "Resting"
		local isShown = ahead.Gun ~= nil and hasEnded and isOnRun and now >= nextFrom
		if not isShown then
			if not coming.IsShown() then return end
			coming.IsShown(false)
			coming.Wake(EWake.Asleep)
			return
		end

		local wake = wakeOf(ahead.Wave)
		if not coming.IsShown() then
			-- After one ran dry it is what GOOBER is telling of; at a run's start it is only there.
			local isReturn = now - driedAt < After.SAY + After.SAY_WAITS
			coming.Gun(ahead.Gun)
			coming.Wave(ahead.Wave)
			coming.IsReturn(isReturn)
			coming.At(now)
			coming.IsShown(true)
			coming.Wake(wake)
			coming.WokeAt(-math.huge)
			knockAt = now + 1
			stir(now + 1)
			if isReturn then SoundsCore.PlayUINamed("Events.Loaner", "Next") end
			return
		end

		if coming.Gun() ~= ahead.Gun then
			coming.Gun(ahead.Gun)
			coming.SwappedAt(now)
			stir(now + Timing.SWAP)
		end
		coming.Wave(ahead.Wave)
		if coming.Wake() ~= wake then
			if wake > coming.Wake() then
				coming.WokeAt(now)
				knockAt = now + Timing.WAKE + 1
				stir(now + Timing.WAKE + 0.5)
			end
			coming.Wake(wake)
		end
		local every = KNOCK_EVERY[wake]
		if every and now >= knockAt then
			knockAt = now + every
			coming.KnockAt(now)
			stir(now + Timing.KNOCK)
		end
	end

	return {
		Step = function(now: number)
			stepLoan(now)
			stepNext(now)
			stepLine(now)
		end,
		IsBusy = function(now: number): boolean
			return not hasEnded or now - endedAt < After.BUSY
		end,
		IsArriving = function(now: number): boolean
			if hasEnded then return false end
			return not hasLanded or now - loaner.At() < Timing.SETTLE_AT
		end,
	}
end

-- ============================== The mystery weapon ==============================

local function mystery(state: Types.THudState): Frame
	local loaner = state.Loaner
	local coming = loaner.Next
	local clock = loaner.Clock
	-- Each gesture's age, held at its end so a still card works nothing out while the charge's clock runs.
	local function age(at: () -> number, seconds: number): () -> number
		return derive(function(): number
			return math.clamp(clock() - at(), 0, seconds)
		end)
	end
	local cameAge = age(coming.At, 1)
	local wokeAge = age(coming.WokeAt, 1)
	local knockAge = age(coming.KnockAt, Timing.KNOCK)
	local swapAge = age(coming.SwappedAt, Timing.SWAP)
	local sentAge = age(loaner.SentAt, Timing.SENT)
	local isSent = derive(function(): boolean
		return not coming.IsShown() and sentAge() < Timing.SENT
	end)

	-- 0 asleep to 1 lit.
	local lit = derive(function(): number
		if coming.Wake() == EWake.Asleep then return 0 end
		return Motion.Out(Progress(wokeAge(), 0, Timing.WAKE))
	end)
	-- Struck white: as it comes after a loaner, wakes, is swapped for another, and more softly by a knock.
	local flash = derive(function(): number
		if isSent() then return Motion.Out(math.min(sentAge() / 0.08, 1)) end
		local come = if coming.IsReturn() then BurstCard.Struck(cameAge(), 0.12, 0.4) else 0
		local woke = BurstCard.Struck(wokeAge(), 0, Timing.WAKE)
		local swapped = BurstCard.Struck(swapAge(), 0, Timing.SWAP)
		return math.max(come, woke, swapped, 0.35 * BurstCard.Struck(knockAge(), 0, Timing.KNOCK))
	end)
	local shapeColor = derive(function(): Color3
		return Palette.Steel:Lerp(BLUE, lit()):Lerp(Palette.White, flash())
	end)
	local scale = derive(function(): number
		if isSent() then return 1 - Motion.InBack(Progress(sentAge(), 0.12, Timing.SENT - 0.12)) end
		local come = Motion.OutBack(Progress(cameAge(), 0, Timing.NEXT_IN))
		return come * (1 + 0.12 * Motion.Bump(Progress(wokeAge(), 0, Timing.WAKE)))
	end)
	-- The wave plate's own side of it, unless the top bar's icons are there.
	local isAside = derive(function(): boolean
		local left = state.ScreenWidth() / 2 - Next.PLATE_HALF - Next.GAP - Next.SIZE.X
		return state.ScreenWidth() > 0 and left < state.TopbarLeft() + Theme.EDGE
	end)

	return create("Frame")({
		Name = "NextLoaner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			-- A knock from inside: out to one side and back, dying.
			local knock = math.round(Timing.KNOCK_PX * (1 + lit()) / 2 * Motion.Swing(knockAge() / Timing.KNOCK) * 1.6)
			if isAside() then
				local at = Next.ASIDE + Next.SIZE / 2
				return UDim2.fromOffset(at.X + knock, at.Y)
			end
			local x = -Next.PLATE_HALF - Next.GAP - Next.SIZE.X / 2
			return UDim2.new(0.5, x + knock, 0, Next.TOP + Next.SIZE.Y / 2)
		end,
		Size = UDim2.fromOffset(Next.SIZE.X, Next.SIZE.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return coming.IsShown() or isSent()
		end,
		create("Frame")({
			Name = "Plate",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = scale }),
			Components.DarkPlate({
				Glow = BLUE,
				GlowTransparency = function()
					return 0.92 - 0.42 * lit() - 0.3 * flash()
				end,
			}, { Size = UDim2.fromScale(1, 1) }),
			-- The light behind the shape: with it the shape is seen as a shape on the plate's dark.
			create("ImageLabel")({
				Name = "Light",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Next.SHAPE_X, Next.SHAPE_Y),
				Size = UDim2.fromOffset(180, 88),
				BackgroundTransparency = 1,
				Image = Icons.SHOWCASE,
				ImageRectOffset = Icons.ShowcaseCells.Glow.Offset,
				ImageRectSize = Icons.ShowcaseCells.Glow.Size,
				ImageColor3 = BLUE,
				ImageTransparency = function()
					return 0.66 - 0.26 * lit()
				end,
				ZIndex = 2,
			}),
			Lettered.Words({
				Name = "Wave",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Next.WAVE_Y),
				Size = Next.WAVE,
				MaxWidth = Next.WAVE_MOST,
				Color = function(): Color3
					return Palette.Lavender:Lerp(Palette.Gold, lit())
				end,
				IsVerbatim = true,
				Text = function()
					local wake = coming.Wake()
					if wake == EWake.Due then return Translate.T("INCOMING") end
					if wake == EWake.Near then return Translate.T("NEXT WAVE") end
					return Translate.F("WAVE {wave}", { wave = coming.Wave() })
				end,
				ZIndex = 6,
			}),
		}),
		create("Frame")({
			Name = "Shape",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				if not isSent() then return UDim2.fromOffset(Next.SHAPE_X, Next.SHAPE_Y) end
				-- A short crouch, then up and away.
				local t = sentAge() / Timing.SENT
				local rise = Next.RISE * Motion.Accelerate(t) - Next.CROUCH * Motion.Bump(t / 0.5)
				return UDim2.fromOffset(Next.SHAPE_X, Next.SHAPE_Y - math.round(rise))
			end,
			Size = UDim2.fromOffset(Next.SHAPE.X, Next.SHAPE.Y),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return if isSent() then 1.1 else scale()
				end,
			}),
			GunPicture.Gun(coming.Gun, {
				Fit = GunPicture.FIT,
				Lean = GunPicture.FIT_LEAN,
				Even = true,
				Rim = shapeColor,
				Tint = Palette.Ink,
				Wash = function(): number
					return if isSent() then flash() else 0
				end,
			}, { Size = UDim2.fromScale(1, 1) }),
		}),
		Lettered.Words({
			Name = "Mark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Next.MARK_X, Next.MARK_Y),
			Size = Next.MARK,
			Color = shapeColor,
			IsVerbatim = true,
			Text = "?",
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					-- Popped off as the shape goes up.
					if isSent() then return math.max(0, 1.5 - sentAge() / 0.12 * 1.5) end
					local knocked = 0.3 * Motion.Bump(knockAge() / Timing.KNOCK)
					local swapped = 0.5 * BurstCard.Struck(swapAge(), 0, Timing.SWAP)
					return scale() * (1 + knocked + swapped)
				end,
			}),
		}),
	})
end

-- ============================== The charge ==============================

type TPiece = { X: number, Y: number, W: number, H: number, VX: number, VY: number, Spin: number, Color: Color3 }
local GRAVITY = 1500
-- The card's face and the bar's empty well as they break, and what was left lit in it.
local BROKEN_FACE = Color3.fromRGB(92, 30, 78)
local BROKEN_BAR = Color3.fromRGB(16, 12, 32)
-- The card in pieces: where each stood on it and how it is thrown, the same every time.
local PIECES: { TPiece } = {}
do
	local random = Random.new(11)
	local function cut(x: number, y: number, w: number, h: number, color: Color3)
		local across = (x + w / 2) / Card.SIZE.X - 0.5
		table.insert(PIECES, {
			X = x + w / 2,
			Y = y + h / 2,
			W = w,
			H = h,
			VX = across * 760 + random:NextNumber(-70, 70),
			-- Mostly down: up, they crossed the wave plate's words.
			VY = random:NextNumber(-210, -40),
			Spin = random:NextNumber(-260, 260),
			Color = color,
		})
	end
	local widths = { 74, 112, 88, 66, 104, 116 }
	local x = 0
	for index, width in widths do
		local split = if index % 2 == 0 then 40 else 54
		cut(x, 0, width, split, BROKEN_FACE)
		cut(x + (if index % 2 == 0 then 8 else 0), split, width - 8, Card.SIZE.Y - split, BROKEN_FACE)
		x += width
	end
	local along = Card.WORDS_X
	for _, width in { 62, 88, 50, 74, 52 } do
		cut(along, Card.BAR_Y - Card.BAR_HEIGHT / 2, width, Card.BAR_HEIGHT, BROKEN_BAR)
		along += width
	end
	for index = 1, 14 do
		local px = 6 + index % 4 * 3
		local color = if index % 3 == 0 then Palette.White else Palette.Pink
		cut(Card.WORDS_X + (index - 1) * 24, Card.BAR_Y - px, px, px, color)
		local chip = PIECES[#PIECES]
		chip.VX *= 1.5
		chip.VY = random:NextNumber(-420, -120)
	end
end

local function pieceOf(piece: TPiece, since: () -> number): Frame
	return create("Frame")({
		Name = "Piece",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(piece.W, piece.H),
		Position = function()
			local t = math.max(since(), 0)
			return UDim2.fromOffset(
				math.round(piece.X + piece.VX * t),
				math.round(piece.Y + piece.VY * t + GRAVITY / 2 * t * t)
			)
		end,
		Rotation = function()
			return piece.Spin * math.max(since(), 0)
		end,
		BackgroundColor3 = piece.Color,
		BorderSizePixel = 0,
		ZIndex = if piece.Color == BROKEN_FACE then 2 else 3,
		BackgroundTransparency = function()
			return Progress(since(), 0.4, Timing.PIECES - Timing.CRACK - 0.4)
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		if piece.W < 20
			then nil
			else create("UIStroke")({
				-- White-hot along the break, cooling to the pink it ran out in.
				Color = function()
					return Palette.White:Lerp(Palette.Pink, Progress(since(), 0, 0.3))
				end,
				Thickness = 2,
				Transparency = function()
					return Progress(since(), 0.3, Timing.PIECES - Timing.CRACK - 0.3)
				end,
			}),
	})
end

-- The bar: `fill` 0 to 1 as drawn, `hot` its strike to white.
local function bar(
	state: Types.THudState,
	fill: () -> number,
	hot: () -> number,
	color: () -> Color3,
	since: () -> number
): Frame
	local loaner = state.Loaner
	local clock = loaner.Clock
	local isRunning = derive(function(): boolean
		return loaner.IsRunning() and loaner.EndedAt() < loaner.At()
	end)
	local function tipAt(): UDim2
		return UDim2.fromScale(fill(), 0.5)
	end

	local sparks = table.create(Card.SPARKS)
	for index = 1, Card.SPARKS do
		-- Which of its lives a square is in, and how far through it.
		local function life(): (number, number)
			local at = clock() / Timing.SPARK + index / Card.SPARKS
			return math.floor(at), at % 1
		end
		sparks[index] = create("Frame")({
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local turn, t = life()
				local side = ((turn * 7 + index * 3) % 5) / 2 - 1
				return UDim2.new(fill(), math.round(-6 + 46 * Motion.Out(t)), 0.5, math.round(side * (6 + 16 * t)))
			end,
			Size = function()
				local _, t = life()
				local px = math.round(Card.SPARK * (1 - t * t))
				return UDim2.fromOffset(px, px)
			end,
			BackgroundColor3 = function()
				return color():Lerp(Palette.White, 0.5)
			end,
			BorderSizePixel = 0,
			Visible = isRunning,
			ZIndex = 7,
		})
	end

	return create("Frame")({
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Card.WORDS_X + BAR_WIDTH / 2, Card.BAR_Y),
		Size = UDim2.fromOffset(BAR_WIDTH, Card.BAR_HEIGHT),
		BackgroundColor3 = Color3.fromRGB(10, 8, 22),
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
		Components.Border(5, {
			{ Name = "Rim", Px = 2, Color = Color3.fromRGB(5, 4, 12) },
			{ Name = "Gap", Px = 1, Color = Color3.fromRGB(10, 8, 22) },
		}, 6),
		create("Frame")({
			Name = "Track",
			Position = UDim2.fromOffset(Card.BAR_EDGE, Card.BAR_EDGE),
			Size = UDim2.new(1, -2 * Card.BAR_EDGE, 1, -2 * Card.BAR_EDGE),
			BackgroundTransparency = 1,
			create("Frame")({
				Name = "Fill",
				Size = function()
					return UDim2.fromScale(fill(), 1)
				end,
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 2,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				-- The gloss of the health bar: lit along the top, its full colour, deep at the foot.
				create("UIGradient")({
					Rotation = 90,
					Color = function()
						local full = color():Lerp(Palette.White, hot())
						return ColorSequence.new({
							ColorSequenceKeypoint.new(0, full:Lerp(Palette.White, 0.75)),
							ColorSequenceKeypoint.new(0.3, full:Lerp(Palette.White, 0.25)),
							ColorSequenceKeypoint.new(0.55, full),
							ColorSequenceKeypoint.new(1, full:Lerp(Color3.new(), 0.35 * (1 - hot()))),
						})
					end,
				}),
				-- Whole, it asks to be used: a light runs along it.
				Components.Sheen(function(): number
					if isRunning() or since() < Timing.SETTLE_AT then return 0 end
					return math.min((since() % Timing.READY_EVERY) / Timing.READY, 1)
				end, 3, BAR_WIDTH / Card.BAR_HEIGHT),
			}),
			create("Frame")({
				Name = "Tip",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = tipAt,
				Size = UDim2.new(0, Card.TIP, 1, 0),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 4,
				Visible = function()
					return fill() > 0.012
				end,
			}),
			create("ImageLabel")({
				Name = "TipLight",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = tipAt,
				Size = UDim2.fromOffset(Card.TIP_GLOW, Card.TIP_GLOW),
				BackgroundTransparency = 1,
				Image = Icons.SHOWCASE,
				ImageRectOffset = Icons.ShowcaseCells.Glow.Offset,
				ImageRectSize = Icons.ShowcaseCells.Glow.Size,
				ImageColor3 = color,
				-- Flickers as it burns.
				ImageTransparency = function()
					return if isRunning() then 0.35 + 0.12 * math.sin(clock() * 31) else 1
				end,
				ZIndex = 5,
			}),
			sparks,
		}),
	})
end

local function charge(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local loaner = state.Loaner
	local clock = loaner.Clock
	local isShown = derive(function(): boolean
		return isCardUp(state)
	end)
	-- Seconds since its picture landed (below 0 as it falls), and since it ended (-1 before).
	local since = derive(function(): number
		return if isShown() then clock() - loaner.At() - BurstCard.Timing.FALL else -1
	end)
	local ended = derive(function(): number
		if not isShown() or loaner.EndedAt() < loaner.At() then return -1 end
		return clock() - loaner.EndedAt()
	end)
	local isBroken = derive(function(): boolean
		return loaner.IsDry() and ended() >= Timing.CRACK
	end)
	local broken = derive(function(): number
		return if isBroken() then ended() - Timing.CRACK else -1
	end)
	local tick = derive(function(): number
		return if isShown() then BurstCard.Struck(clock(), loaner.TickAt(), Timing.TICK) else 0
	end)
	local color = derive(function(): Color3
		return if loaner.IsLow() then Palette.Pink else BLUE
	end)
	local fill = derive(function(): number
		return loaner.Charge() * Motion.Decelerate(Progress(since(), Timing.FILL_AT, Timing.FILL))
	end)
	-- In tenths: each repaints the bar's gradient.
	local hot = derive(function(): number
		local full = BurstCard.Struck(since(), Timing.FILL_AT + Timing.FILL, Timing.FULL_FLASH)
		return math.ceil(math.max(full, 0.8 * tick()) * 10) / 10
	end)

	local burst: BurstCard.TBurst = {
		Clock = clock,
		At = loaner.At,
		Fall = function(): number
			return BurstCard.Timing.FALL
		end,
		StrikeAt = function(): number
			return loaner.At() + BurstCard.Timing.FALL
		end,
		Accent = color,
		Power = burstPower,
		Picture = Card.PICTURE,
		PictureAt = Card.PICTURE_AT,
	}
	local light = table.clone(burst)
	light.Picture = Card.LIGHT
	local raysShown = derive(function(): number
		return if since() < 0 then 1 else 1 - Progress(since(), Timing.SETTLE_AT, Timing.RAYS_OUT)
	end)
	local room = BurstCard.RoomOf(Card.LIGHT)
	local unrolled = derive(function(): number
		return Motion.Decelerate(Progress(since(), 0, BurstCard.Timing.UNROLL))
	end)
	local heat = derive(function(): number
		if ended() >= 0 and loaner.IsDry() then return 1 end
		return math.max(BurstCard.Struck(since(), 0, BurstCard.Timing.HEAT), Timing.TICK_HEAT * tick())
	end)
	local faceSize = derive(function(): UDim2
		local from = Card.PICTURE_AT.X
		return UDim2.fromOffset(math.round(Lerp(from, Card.SIZE.X, unrolled())), Card.SIZE.Y)
	end)
	local slideX, slideFade = BurstCard.Slid(burst, 0)

	local grown = derive(function(): number
		return Lerp(Timing.BIG, 1, Motion.Out(Progress(since(), Timing.SETTLE_AT, Timing.SETTLE)))
	end)
	local top = derive(function(): number
		return math.round(math.max(barBottom() + EventPanel.Layout.GAP, clearOfSquare() + EventPanel.Layout.BRACKETS))
	end)
	-- As it stands: big, what is under it makes room for it, and comes back up as it settles.
	local function bottom(): number
		if not isShown() or loaner.EndedAt() >= loaner.At() then return 0 end
		return top() + math.round(Card.SIZE.Y * grown()) + Card.FOOT
	end

	return create("Frame")({
		Name = "LoanerCharge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local shake = math.round(Timing.SHAKE * tick() * math.sin(clock() * 70))
			local y = top() + Card.SIZE.Y * grown() / 2 + BurstCard.Dip(burst)
			return UDim2.new(0.5, shake, 0, math.round(y))
		end,
		Size = UDim2.fromOffset(Card.SIZE.X, Card.SIZE.Y),
		BackgroundTransparency = 1,
		Visible = isShown,
		create("UIScale")({
			Scale = function()
				local leaving = if loaner.IsDry() then 0 else Motion.InBack(Progress(ended(), 0, Timing.OUT))
				return grown() * (1 + Timing.PUNCH * tick()) * (1 - leaving)
			end,
		}),
		create("Frame")({
			Name = "Whole",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return not isBroken()
			end,
			Components.Card({
				Accent = function(): Color3
					return if loaner.IsLow() then Palette.Pink else CARD_BLUE
				end,
				IsStepped = true,
				Glow = color,
				GlowTransparency = function()
					return 0.45 - 0.4 * math.max(heat(), tick())
				end,
				Tint = 0.3,
				Edge = 2,
				Wide = true,
			}, {
				Name = "Card",
				Size = faceSize,
				Visible = function()
					return unrolled() > 0
				end,
				ZIndex = 2,
				BurstCard.Wash(color, 330),
			}),
			create("Frame")({
				Name = "Words",
				Size = faceSize,
				Visible = function()
					return unrolled() > 0
				end,
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 6,
				Lettered.Words({
					Name = "Name",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						return UDim2.fromOffset(Card.WORDS_X + slideX(), Card.NAME_Y)
					end,
					Size = Card.NAME,
					MaxWidth = BAR_WIDTH,
					TextXAlignment = Enum.TextXAlignment.Left,
					Color = color,
					Text = function(): string
						local gun = loaner.Gun()
						return if gun then string.upper(Translate.T(gun.Name)) else ""
					end,
					IsVerbatim = true,
					TextTransparency = slideFade,
					ZIndex = 5,
				}),
				bar(state, fill, hot, color, since),
				Components.Sheen(function(): number
					return Progress(since(), BurstCard.Timing.SHEEN, BurstCard.Timing.SHEEN_SECONDS)
				end, 7, Card.SIZE.X / Card.SIZE.Y),
				BurstCard.Heat(color, heat, 8),
			}),
			create("Frame")({
				Name = "Rays",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = function()
					return raysShown() > 0
				end,
				ZIndex = 3,
				Components.FadeGroup("Light", raysShown, {
					Position = UDim2.fromOffset(-room, -room),
					Size = UDim2.new(1, 2 * room, 1, 2 * room),
				}, {
					create("Frame")({
						Name = "Stage",
						Position = UDim2.fromOffset(room, room),
						Size = UDim2.new(1, -2 * room, 1, -2 * room),
						BackgroundTransparency = 1,
						BurstCard.Behind(light),
					}),
				}),
			}),
			BurstCard.Front(light),
		}),
		-- Thrown away with the weapon it is of: up off the breaking card, over, and down past it.
		create("Frame")({
			Name = "Thrown",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Position = function()
				local t = math.max(broken(), 0)
				return UDim2.new(0.5, math.round(-330 * t), 0.5, math.round(-260 * t + GRAVITY / 2 * t * t))
			end,
			BackgroundTransparency = 1,
			ZIndex = 9,
			BurstCard.Picture(burst, function(fade: () -> number)
				return GunPicture.Gun(loaner.Gun, {
					Fit = GunPicture.FIT,
					Lean = GunPicture.FIT_LEAN,
					Even = true,
					Rim = function(): Color3
						return color():Lerp(Palette.White, 0.35)
					end,
					Rotation = function()
						return -200 * math.max(broken(), 0)
					end,
					Tint = function(): Color3
						return Palette.White:Lerp(Color3.fromRGB(96, 92, 120), Progress(broken(), 0, 0.15))
					end,
					Transparency = function()
						return math.max(fade(), Progress(broken(), 0.4, Timing.PIECES - Timing.CRACK - 0.4))
					end,
				}, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, GunPicture.FIT.Y / GunPicture.FIT.X),
				})
			end),
		}),
		create("Frame")({
			Name = "Pieces",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = isBroken,
			ZIndex = 3,
			(function()
				local made = table.create(#PIECES)
				for index, piece in PIECES do
					made[index] = pieceOf(piece, broken)
				end
				return made
			end)(),
		}),
	}),
		bottom
end

-- The mystery weapon and the charge, and the charge's bottom edge while it stands (0 otherwise). `barBottom` and
-- `clearOfSquare` as an event panel's (HuntPanel.Build): the boss strip steps away for it as for one of those.
function Loaner.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): ({ Frame }, () -> number)
	local card, bottom = charge(state, barBottom, clearOfSquare)
	return { mystery(state), card }, bottom
end

return Loaner
