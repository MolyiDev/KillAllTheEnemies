--!nonstrict
-- GOOBER's lesson on the first piece a boss gave: he has the player put it on, open COSMETICS and take its look off there,
-- or keep it, for the one thing players missed: a piece's power and its look are apart. Then he gives his own head, a
-- cosmetic to put on. Only what he lights answers, and he goes into the ? by the panel (HowToGear). init.luau owns the page:
-- it tells this what was pressed and answered, and does what it asks for (THost). It starts from any of the screen's
-- three tabs, and left half way he picks up from what the save holds (EquipmentCore.GuideOf).
-- Every moment is in seconds since it began; one that waits on a press is math.huge until then.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local speak = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Asks = require(script.Parent.Parent.Parent.Utils.gooberLesson.Asks)
local Goober = require(script.Parent.Parent.Parent.Utils.gooberLesson.Goober)
local Plate = require(script.Parent.Parent.Parent.Utils.gooberLesson.Plate)
local Stage = require(script.Parent.Parent.Parent.Utils.gooberLesson.Stage)
local Timeline = require(script.Parent.Parent.Parent.Utils.gooberLesson.Timeline)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Bits = require(script.Parent.Locker.Bits)
local HowToGear = require(script.Parent.HowToGear)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local EGuide = EquipmentCore.EGuide
local EGuideTold = EquipmentCore.EGuideTold
local PRIZE = EquipmentCore.LookByName[EquipmentCore.LESSON_PRIZE]
local PRIZE_WHITE = EIcons.LookGooberHeadWhite

local Tune = table.freeze({
	-- From the page coming up: he falls in once its panels have, and his screen comes on.
	FALL = 0.45,
	POWER = 0.68,
	FIRST = 1.15,
	-- His second line after his first: past the longest first one (its voice, 1.5 s).
	SECOND = 1.6,
	-- From a line to the button it asks for.
	LIT = 0.15,
	-- From EQUIP answered to his line: the piece falls on and the avatar cheers with nothing dimmed. The same as the look
	-- comes off.
	WORN = 1.15,
	-- From COSMETICS pressed: the avatar slides over and the locker deals its cards in.
	LOCKER = 0.95,
	MOVE = 0.42,
	-- From the last of two lines to what comes after them.
	STAND = 2.3,
	-- His last ones, before he leaves on his own.
	LAST = 4,
	-- An EQUIP or a gift never answered this long, and the player is let go.
	UNANSWERED = 8,
	LOOK_EVERY = 0.1,
	HUSH = 0.2,
	OVER = 1.3,
	PLATE_IN = 0.25,
	PLATE_OUT = 0.2,
})

local HEAD = Vector2.new(144, 108)
-- Where EXIT stands, which is away while he teaches: between EQUIPMENT's two panels, and the rail and the locker's.
local EQUIPMENT_PLACE = table.freeze({
	At = Vector2.new(648, 990),
	Size = HEAD,
	Bubble = Vector2.new(1040, 990),
	Room = Vector2.new(600, 124),
})
local PLACES: { [string]: Goober.TPlace } = table.freeze({
	Classes = EQUIPMENT_PLACE,
	Equipment = EQUIPMENT_PLACE,
	Cosmetics = table.freeze({
		At = Vector2.new(380, 990),
		Size = HEAD,
		Bubble = Vector2.new(810, 990),
		Room = Vector2.new(700, 124),
	}),
})
-- How far right of the screen's middle his calls may reach: up to EQUIPMENT's right panel, and inside the locker's.
local CALL_RIGHT = table.freeze({ Look = 380, Card = 900 })
local LINE_SIZE = 34
local LINE_Y = 25
-- Over his bubble's right end, clear of the line from his face: over it on COSMETICS, whose cards stand high.
local SKIP_AT: { [string]: Vector2 } = table.freeze({
	Classes = Vector2.new(1210, 824),
	Equipment = Vector2.new(1210, 824),
	Cosmetics = Vector2.new(1030, 730),
})
-- The gift: him big on the left with his lines under him, what he gives on the right.
local GIFT = table.freeze({
	PLACE = table.freeze({
		At = Vector2.new(500, 440),
		Size = Vector2.new(400, 300),
		Bubble = Vector2.new(500, 720),
		Room = Vector2.new(700, 124),
		IsUnder = true,
	}),
	-- Low enough that what is written over it is clear of a phone's Gems counter.
	MIDDLE = Vector2.new(1290, 445),
	SIZE = 430,
	-- His face as it leaves it, and its card's picture as it lands, as shares of SIZE.
	FROM = 0.5,
	TO = 0.4,
	CAPTION_Y = -254,
	CAPTION = 42,
	NAME_Y = 262,
	NAME = 76,
	LINE_Y = 336,
	LINE = 36,
	LINE_GAP = 46,
	MAX_WIDTH = 900,
	DARK = 0.88,
	-- Where it lands while its card is nowhere: the locker's grid.
	HOME = Vector2.new(1530, 480),
})
-- Over the locker's foot, whose WORN is what the player is asked about.
local FOOT_AT = Bits.Layout.PANEL
	+ Vector2.new(
		Bits.Layout.PANEL_SIZE.X / 2,
		Bits.Layout.PANEL_SIZE.Y - Bits.Layout.FOOT_FROM_BOTTOM + Bits.Layout.FOOT.Y / 2
	)

-- The panel stands further out on a wide screen. Reads a vide source.
local function footAt(): Vector2
	return FOOT_AT + Vector2.new(pageSpread.Spread(), 0)
end

local GOLD = '<font color="#FFC13B">'
local SAYS = table.freeze({
	InHere = Translate.Mark("Everything you wear is in here."),
	GearFirst = Translate.Mark(`Your {GOLD}gear</font> first!`),
	Won = Translate.Mark("You beat a boss for this!"),
	Equip = Translate.Mark(`{GOLD}Equip it</font> to use its power.`),
	Stronger = Translate.Mark("Now you're stronger!"),
	Look = Translate.Mark(`Your {GOLD}look</font> is changed in here.`),
	TakeOff = Translate.Mark("Don't like how it looks? Take it off."),
	KeepPower = Translate.Mark(`{GOLD}You keep its power!</font>`),
	Gone = Translate.Mark("Only the look is gone."),
	StillOn = Translate.Mark(`{GOLD}The power is still on!</font>`),
	Kept = Translate.Mark("Good choice, Commander!"),
	AnyTime = Translate.Mark(`Change your {GOLD}look</font> here any time.`),
	Saved = Translate.Mark("I saved you a gift!"),
	SavedIn = Translate.Mark(`It's in {GOLD}COSMETICS</font>.`),
	OneMore = Translate.Mark("One more thing, Commander..."),
	WearHead = Translate.Mark(`{GOLD}Wear my head!</font>`),
	PutOn = Translate.Mark("Put it on, Commander!"),
	InThere = Translate.Mark("Look, it's you in there!"),
	JustLooks = Translate.Mark(`Cosmetics are {GOLD}just for looks</font>.`),
})

-- What the page does for it.
export type THost = {
	State: Types.TEquipmentState,
	-- The classes screen's own, and what it is drawn at.
	Gui: ScreenGui,
	Scale: () -> number,
	-- Puts a pad's selection on `button`.
	Select: (button: GuiObject) -> (),
	Stir: (seconds: number) -> (),
	-- The server is told how far it got (EquipmentCore.EGuideTold).
	Tell: (told: number) -> (),
	-- Given up on without a word: it is owed still, and not begun again this visit.
	LetGo: () -> (),
	-- Asks whether to skip it for good, `run` if so (LessonSkipController); whether that is up.
	AskSkip: (isGiven: boolean, run: () -> ()) -> (),
	IsAsking: () -> boolean,
	-- `run` on a pad's `key` until what it returns is called.
	PushKey: (key: Enum.KeyCode, run: () -> ()) -> () -> (),
	-- Picks the lesson's piece on EQUIPMENT.
	ShowPiece: () -> (),
	-- Puts the locker on the slot that draws look `lookId`, or on one of its place that draws none.
	ShowLook: (lookId: number) -> (),
	-- The card that takes look `lookId` off, in sight on the locker's grid: its name and the look it is.
	CardOf: (lookId: number) -> (string, number),
}

export type TGuide = {
	-- Whether a press (an action's name or "Page", and what it was on) is the one asked for now.
	Allows: (press: string, on: any) -> boolean,
	-- The press asked for went through.
	Pressed: (press: string, on: any) -> (),
	-- EQUIP was answered: put on, or refused.
	Answered: (isWorn: boolean) -> (),
	-- SKIP TUTORIAL pressed from anywhere (the pad's B).
	Leave: () -> (),
	-- One frame. False once it is over, for its owner to destroy it.
	Step: () -> boolean,
	Destroy: () -> (),
}

local Guide = {}

-- Fetched before he comes: the white twin his gift is struck in, drawn nowhere else.
function Guide.Warm()
	Reveal.Warm({ PRIZE.Cosmetic.Icon, PRIZE_WHITE })
end

-- `item` is the boss's piece, `begunAt` where the player is with the lesson (EGuide), `startPage` the tab they are on.
function Guide.New(host: THost, item: any, begunAt: number, startPage: string): TGuide
	local state = host.State
	local look = EquipmentCore.LookOfPiece[item.Id]
	local page = startPage
	-- His prize is theirs already.
	local isGiven = begunAt == EGuide.Prize
	local start = UiClock.Now()
	local function since(): number
		return state.Now() - start
	end
	local function clock(): number
		return UiClock.Now() - start
	end

	local stage = Stage.New(host.Gui, "EquipmentGuide", host.Scale, since)
	local goober: Goober.TGoober
	local asks = Asks.New({
		Clock = clock,
		Stage = stage,
		Face = function(): GuiObject
			return goober.Head
		end,
		Select = host.Select,
	})
	-- When he goes into the ?.
	local toHelpAt = source(math.huge)
	local skipAt = source(SKIP_AT[page])
	local isLeaving, isOver = false, false
	local overAt = math.huge

	-- ---------- What is still to come ----------

	local timeline = Timeline.New(host.IsAsking)
	local on = timeline.On
	local function play(cue: string)
		SoundsCore.PlayUINamed("UI.Welcome", cue)
	end

	-- Two lines, the second joining the first; `after` as the second starts.
	local function say(at: number, first: Goober.TSaying, second: string, after: () -> ())
		on(at, function()
			goober.Say({ Text = first.Text, Mood = first.Mood, Sign = first.Sign, Size = LINE_SIZE, Y = -LINE_Y })
		end)
		on(at + Tune.SECOND, function()
			goober.Say({ Text = second, Mood = first.Mood, Size = LINE_SIZE, Y = LINE_Y, IsAdded = true })
		end)
		on(at + Tune.SECOND + Tune.LIT, after)
	end

	-- ---------- The ways out ----------

	-- Each up from `From` to `To`.
	type TPlate = { From: (number?) -> number, To: (number?) -> number }
	local function plate(): TPlate
		return { From = source(math.huge), To = source(math.huge) }
	end
	local plates = { Skip = plate(), Keep = plate() }
	local releaseKeep: (() -> ())? = nil
	local function raise(name: string)
		vide.batch(function()
			plates[name].To(math.huge)
			plates[name].From(clock())
		end)
	end
	local function lower(name: string)
		local t = clock()
		if plates[name].To() > t then plates[name].To(t) end
	end
	local function lowerKeep()
		lower("Keep")
		if releaseKeep then releaseKeep() end
		releaseKeep = nil
	end
	local function lowerAll()
		lower("Skip")
		lowerKeep()
	end
	local function shownOf(name: string): () -> number
		local spec = plates[name]
		return derive(function(): number
			local t = since()
			return Progress(t, spec.From(), Tune.PLATE_IN) * (1 - Progress(t, spec.To(), Tune.PLATE_OUT))
		end)
	end

	-- ---------- Its end ----------

	-- The middle of a button on the screen, nil while it is not drawn.
	local function middleOf(name: string): Vector2?
		local button = stage.Find(name)
		if not button then return nil end
		local middle = button.AbsolutePosition + button.AbsoluteSize / 2 - stage.Under.AbsolutePosition
		return middle / vide.untrack(host.Scale)
	end

	-- Into the ?, or into EQUIPMENT's tab from CLASSES, which has none.
	local function goHome(at: number)
		if isLeaving then return end
		isLeaving = true
		timeline.Clear()
		asks.Clear()
		lowerAll()
		on(at, function()
			goober.Hush()
		end)
		on(at + Tune.HUSH, function()
			local t = clock()
			local seat = PLACES[page]
			local home = if page == "Classes"
				then middleOf("Tab2") or HowToGear.ButtonAt("Equipment")
				else HowToGear.ButtonAt(page :: Types.TMode)
			toHelpAt(t)
			goober.MoveTo({ At = home, Size = Vector2.new(32, 24), Bubble = seat.Bubble, Room = seat.Room }, Tune.MOVE)
			play("Hop")
			state.HowToShownAt(start + t + Tune.MOVE - 0.02)
			on(t + Tune.MOVE, function()
				goober.Leave()
				stage.Burst(
					stage.Over,
					clock(),
					{ Center = home, Size = 130, Color = Palette.Green, Chips = 20, Glow = 0.8, ZIndex = 61 }
				)
				uiSounds.Unlock()
			end)
			overAt = t + Tune.MOVE + Tune.OVER
		end)
	end

	local function letGo()
		if isLeaving then return end
		host.LetGo()
		goHome(clock())
	end

	local function askSkip()
		if isLeaving then return end
		host.AskSkip(isGiven, function()
			if isLeaving or isOver then return end
			host.Tell(EGuideTold.Skipped)
			goHome(clock())
		end)
	end

	-- ---------- His gift ----------

	local function sayLast(at: number)
		say(at, { Text = SAYS.InThere, Mood = "Wow", Sign = "Star" }, SAYS.JustLooks, function() end)
		on(at + Tune.SECOND + Tune.LAST, function()
			goHome(clock())
		end)
	end

	-- Card `name` of the locker's grid, which answers for look `lookId`, `word` under it.
	local function askCard(name: string, lookId: number, word: string)
		asks.Ask({
			Press = "PressLook",
			On = lookId,
			Name = name,
			Color = Palette.Green,
			Call = {
				Word = word,
				IsBelow = true,
				Right = CALL_RIGHT.Card + pageSpread.Spread(),
				PadKey = Asks.Key(Enum.KeyCode.ButtonA),
			},
		})
	end

	local function askWear(at: number)
		on(at, function()
			goober.Say({ Text = SAYS.PutOn, Mood = "Glad", Sign = "Star", Size = LINE_SIZE })
		end)
		on(at + Tune.LIT, function()
			askCard(`Look{PRIZE.Id}`, PRIZE.Id, Translate.Mark("WEAR IT"))
			raise("Skip")
		end)
	end

	-- Out of his face, named, and into its card on the locker's HEAD.
	local function showPrize(leaveAt: number, endAt: number)
		-- On his own layer, under him: the Gems counter stands over the screen's, and stayed lit in the dark.
		stage.Show(stage.Over, endAt, function()
			return {
				create("Frame")({
					Name = "Prize",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 50,
					Reveal.Build({
						Clock = since,
						OpenedAt = start,
						LeaveAt = leaveAt,
						Rarity = PRIZE.Cosmetic.Rarity,
						Picture = PRIZE.Cosmetic.Icon,
						White = PRIZE_WHITE,
						Caption = Translate.Mark("A GIFT FROM GOOBER"),
						Name = Translate.T(string.upper(PRIZE.Cosmetic.Name)),
						Lines = { { Text = Translate.T(Translate.Mark("COSMETIC")), Color = Palette.Lavender } },
						From = function(): Vector2
							return GIFT.PLACE.At
						end,
						To = function(): Vector2
							return middleOf(`Look{PRIZE.Id}`) or GIFT.HOME
						end,
						FromScale = GIFT.FROM,
						ToScale = GIFT.TO,
						Middle = function(): Vector2
							return GIFT.MIDDLE
						end,
						Size = GIFT.SIZE,
						CaptionY = GIFT.CAPTION_Y,
						CaptionSize = GIFT.CAPTION,
						NameY = GIFT.NAME_Y,
						NameSize = GIFT.NAME,
						LineY = GIFT.LINE_Y,
						LineSize = GIFT.LINE,
						LineGap = GIFT.LINE_GAP,
						MaxWidth = GIFT.MAX_WIDTH,
						Dark = "Room",
						DarkAlpha = GIFT.DARK,
					}),
				}),
			}
		end)
	end

	local function gift()
		local t = clock()
		isGiven = true
		if EquipmentCore.SlotWith(state.Dress().Slots, PRIZE.Id) then
			-- Put on by themselves meanwhile.
			lower("Skip")
			host.Tell(EGuideTold.Over)
			sayLast(t)
			return
		end

		local leaveAt = t + Tune.MOVE + Tune.SECOND
		local times = Reveal.Times(leaveAt, PRIZE.Cosmetic.Rarity)
		-- The reveal cannot wait under the skip's question.
		lower("Skip")
		goober.Hush()
		goober.MoveTo(GIFT.PLACE, Tune.MOVE)
		play("Hop")
		host.ShowLook(PRIZE.Id)
		showPrize(leaveAt, times.EndAt)
		say(t + Tune.MOVE, { Text = SAYS.OneMore, Mood = "Wink" }, SAYS.WearHead, function() end)
		on(leaveAt, function()
			uiSounds.Play("Throw")
		end)
		on(times.ArriveAt, function()
			uiSounds.Reward(PRIZE.Cosmetic.Rarity)
			goober.Feel("Wow", "Star")
		end)
		on(times.HomeAt, function()
			goober.Hush()
			goober.MoveTo(PLACES.Cosmetics, Tune.MOVE)
			play("Hop")
		end)
		on(times.EndAt, function()
			uiSounds.Play("CountLand")
			stage.Burst(stage.Under, clock(), {
				Center = middleOf(`Look{PRIZE.Id}`) or GIFT.HOME,
				Size = 200,
				Color = Theme.Rarities[PRIZE.Cosmetic.Rarity].Accent,
				Chips = 18,
				Glow = 0.7,
				ZIndex = 9,
			})
		end)
		askWear(times.EndAt + Tune.LIT)
	end

	-- His prize is given once it is there, asked for until `untilAt`.
	local function awaitGift(untilAt: number)
		local t = clock()
		if state.OwnedLooks()[PRIZE.Id] then
			gift()
		elseif t >= untilAt or state.GuideStage() == EGuide.None then
			-- No answer, or switched off.
			goHome(t)
		else
			on(t + Tune.LOOK_EVERY, function()
				awaitGift(untilAt)
			end)
		end
	end
	-- The look is told apart from the power: his prize is asked for, and given from `at` on.
	local function finishLook(at: number)
		host.Tell(EGuideTold.Taught)
		on(at, function()
			awaitGift(at + Tune.UNANSWERED)
		end)
	end

	local function keep()
		if isLeaving then return end
		asks.Clear()
		lowerKeep()
		local t = clock()
		say(t + Tune.HUSH, { Text = SAYS.Kept, Mood = "Wink", Sign = "Star" }, SAYS.AnyTime, function() end)
		finishLook(t + Tune.HUSH + Tune.SECOND + Tune.STAND)
	end

	-- ---------- The drawing ----------

	local release = vide.root(function()
		goober = Goober.New({
			Since = since,
			Place = PLACES[page],
			FallAt = Tune.FALL,
			PowerAt = Tune.POWER,
			Turn = function(): number
				return -26 * Motion.Bump(Progress(since(), toHelpAt(), Tune.MOVE))
			end,
		})
		goober.Root.Parent = stage.Over
		Plate.Build({
			Name = "Skip",
			Word = Plate.SKIP,
			At = skipAt,
			Shown = shownOf("Skip"),
			Press = askSkip,
		}).Parent =
			stage.Over
		Plate.Build({
			Name = "KeepLook",
			Word = "KEEP IT ON",
			At = footAt,
			Size = Bits.Layout.FOOT,
			TextSize = 32,
			Color = Palette.White,
			Shown = shownOf("Keep"),
			IsCover = true,
			PadKey = Enum.KeyCode.ButtonY,
			Press = keep,
		}).Parent =
			stage.Over
	end)

	-- ---------- What he asks for ----------

	-- Leads to EQUIPMENT from another tab.
	local function askGear(at: number)
		say(at, { Text = SAYS.InHere, Mood = "Wink" }, SAYS.GearFirst, function()
			asks.Ask({ Press = "Page", On = "Equipment", Name = "Tab2", Color = Palette.Green, IsKey = true })
		end)
	end

	local function askEquip(at: number)
		say(at, { Text = SAYS.Won, Mood = "Glad", Sign = "Star" }, SAYS.Equip, function()
			asks.Ask({
				Press = "Press",
				Name = "Slab",
				Color = Palette.Green,
				Call = { Word = Translate.Mark("EQUIP IT"), IsAbove = true },
				IsKey = true,
			})
		end)
	end

	local function askLocker(at: number)
		local first: Goober.TSaying = if isGiven
			then { Text = SAYS.Saved, Mood = "Glad", Sign = "Star" }
			else { Text = SAYS.Stronger, Mood = "Wow", Sign = "Check" }
		say(at, first, if isGiven then SAYS.SavedIn else SAYS.Look, function()
			asks.Ask({
				Press = "Page",
				On = "Cosmetics",
				Name = "Tab3",
				Color = Palette.Green,
				Call = {
					Word = Translate.Mark("YOUR LOOK"),
					IsBelow = true,
					-- With a pad's or a touch screen's key by it, it ran over the right panel.
					Right = CALL_RIGHT.Look + pageSpread.Spread(),
					PadKey = Asks.Key(Enum.KeyCode.ButtonR1),
				},
				IsKey = true,
			})
		end)
	end

	local function askLook(at: number)
		say(at, { Text = SAYS.TakeOff, Mood = "Determined" }, SAYS.KeepPower, function()
			local name, lookId = host.CardOf(look.Id)
			askCard(name, lookId, Translate.Mark("TAKE THE LOOK OFF"))
			raise("Keep")
			releaseKeep = host.PushKey(Enum.KeyCode.ButtonY, keep)
		end)
	end

	-- What is taught on EQUIPMENT: its power, unless the piece is on already.
	local function teachGear(at: number)
		if begunAt == EGuide.Owed then
			askEquip(at)
		else
			askLocker(at)
		end
	end

	-- On COSMETICS: the piece's look, unless a full set of slots left it off and there is none to take off, or the gift.
	local function teachLook(at: number)
		if isGiven then
			on(at, gift)
		elseif EquipmentCore.SlotWith(state.Dress().Slots, look.Id) then
			host.ShowLook(look.Id)
			askLook(at)
		else
			finishLook(at)
		end
	end

	vide.batch(function()
		state.ExitAway(1)
		state.HowToShownAt(math.huge)
	end)
	on(Tune.FALL + 0.2, function()
		play("Arrive")
	end)
	on(Tune.FIRST - 0.2, function()
		raise("Skip")
	end)
	if page == "Equipment" then
		teachGear(Tune.FIRST)
	elseif page == "Cosmetics" and begunAt ~= EGuide.Owed then
		teachLook(Tune.FIRST)
	else
		-- A tab at a time, as a pad's shoulders turn them.
		askGear(Tune.FIRST)
	end

	-- ---------- What it answers ----------

	local guide = {}

	guide.Allows = asks.Allows

	function guide.Pressed(press: string, target: any)
		if not guide.Allows(press, target) then return end
		local t = clock()
		asks.Take()
		asks.Clear()
		goober.Hush()
		if press == "Press" then
			on(t + Tune.UNANSWERED, letGo)
		elseif press == "Page" then
			page = target
			skipAt(SKIP_AT[page])
			play("Hop")
			goober.MoveTo(PLACES[page], Tune.MOVE)
			if page == "Cosmetics" then
				teachLook(t + Tune.LOCKER)
			else
				host.ShowPiece()
				teachGear(t + Tune.LOCKER)
			end
		elseif isGiven then
			lower("Skip")
			host.Tell(EGuideTold.Over)
			sayLast(t + Tune.WORN)
		else
			lowerKeep()
			say(t + Tune.WORN, { Text = SAYS.Gone, Mood = "Glad" }, SAYS.StillOn, function()
				goober.Feel("Wow", "Check")
			end)
			finishLook(t + Tune.WORN + Tune.SECOND + Tune.STAND)
		end
	end

	function guide.Answered(isPutOn: boolean)
		if isLeaving or isOver then return end
		-- The wait for an answer is over.
		timeline.Drop(letGo)
		if isPutOn then
			askLocker(clock() + Tune.WORN)
		else
			letGo()
		end
	end

	function guide.Leave()
		local t = clock()
		if t >= plates.Skip.From() + Tune.PLATE_IN and t < plates.Skip.To() then askSkip() end
	end

	function guide.Step(): boolean
		if isOver then return false end
		host.Stir(0.5)
		local t = clock()
		if timeline.Step(t) and not asks.Step(t) then letGo() end
		goober.Step(t)
		stage.Step(t)
		local away = math.clamp(1 - Motion.OutBack(Progress(t, toHelpAt() + Tune.MOVE + 0.12, 0.34)), -0.2, 1)
		if state.ExitAway() ~= away then state.ExitAway(away) end

		return t < overAt
	end

	function guide.Destroy()
		if isOver then return end
		isOver = true
		speak.Hush()
		if releaseKeep then releaseKeep() end
		asks.Destroy()
		release()
		stage.Destroy()
		vide.batch(function()
			state.ExitAway(0)
			-- Left half way: the ? is there all the same.
			if state.HowToShownAt() == math.huge then state.HowToShownAt(-math.huge) end
		end)
	end

	return guide :: any
end

return Guide
