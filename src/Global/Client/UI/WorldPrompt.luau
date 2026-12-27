--!nonstrict
-- The house look of a Custom-style ProximityPrompt (Roblox draws nothing for one): a dark plate over the prompt's part
-- with the key to press (a hand on a touch screen), the prompt's own words (ActionText over ObjectText, as each prompt
-- sets them in Studio) and a picture of what it gives hanging off its far end. Roblox still reads the prompt's key and
-- pad button itself; PromptController shows the plate for the prompts a system asks it to draw.
--
-- Every frame of it is a function of one timeline of stamps (TTimeline: shown, held, let go, gone through, hidden),
-- which the prompt's own events set, so tools/uimatt/Prompt.story.luau draws the game's plate from a script.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Pad = require(script.Parent.Pad)
local TextSizeBoost = require(script.Parent.TextSizeBoost)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(script.Parent.UiClock)
local WorldWords = require(script.Parent.WorldWords)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)
local uiSounds = require(script.Parent.Parent.Utils.uiSounds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

export type TTimeline = {
	-- The clock the plate is drawn on.
	Now: () -> number,
	ShownAt: () -> number,
	-- math.huge while up.
	HiddenAt: () -> number,
	-- math.huge while not held.
	HeldAt: () -> number,
	HoldSeconds: () -> number,
	-- -math.huge before any let go.
	ReleasedAt: () -> number,
	ReleasedFill: () -> number,
	-- math.huge until the prompt goes through.
	DoneAt: () -> number,
	-- -math.huge until what it asked for is refused, and when the plate began to open for the words that say so (one
	-- refused again while it stands open stays open).
	RefusedAt: () -> number,
	OpenedAt: () -> number,
	-- The events, each at a time on `Now`'s clock.
	Arrive: (at: number) -> (),
	Hold: (at: number, seconds: number) -> (),
	Release: (at: number) -> (),
	Trigger: (at: number) -> (),
	Refuse: (at: number) -> (),
	Leave: (at: number) -> (),
}
-- The prompt's words and keys, a picture (an EIcons name) if it gives one, how wide its words are (`Measure`),
-- and what a finger or the mouse on the plate does (Hold: true as it goes down, false as it lets go).
export type TSpec = {
	Title: string | () -> string,
	Sub: string | () -> string,
	-- A currency's picture (an EIcons name, or "Robux") before the words under the title, in its word's place: "250"
	-- after a coin.
	SubLead: string?,
	-- When its words last changed (they slide in again then); nil: they never do.
	ChangedAt: (() -> number)?,
	-- A price on its far end, in the world's lettering after `PriceLead` (an EIcons picture), in PriceRoom px kept for it
	-- (nil: none, or none now).
	Price: (() -> TPrice?)?,
	PriceLead: string?,
	PriceRoom: number?,
	-- Why it was just refused, in the place of the words under the title while it says it (nil: not now).
	Refusal: (() -> string?)?,
	-- How wide that is: past the room the words have, the plate opens for it, only while it is said.
	RefusalWidth: (() -> number)?,
	Key: Enum.KeyCode,
	PadKey: Enum.KeyCode,
	Picture: string?,
	-- A weapon in the picture's place, in its own box.
	Gun: (() -> TData.TGun?)?,
	WordsWidth: number,
	Hold: (isHeld: boolean) -> (),
}

-- Where a prompt's plate stands: under the thing the prompt is for on the screen, and kept inside the screen however
-- close or tilted the camera is (first person stands over the thing, and a plate over it went off the top). `Around` is
-- the thing's half height round its middle; `Centre` its middle in the space of the part the prompt hangs on (an
-- Attachment's part, the part itself, a Model's pivot), nil for the prompt's own point. A prompt's point is where its
-- reach is measured from, which need not be the thing's middle (a turret's seat). `MinWords` is the least room its
-- words take (px at 1080): a prompt whose words change while it shows (the stall's one BUY, gliding from good to good)
-- gives the widest it will say, so the plate never changes size.
-- `SubLead` is a currency's picture (an EIcons name, or "Robux") before its ObjectText, which is then the number alone.
-- `PriceRoom` keeps room on its far end for a price (WorldPrompt.SetPrice; the stall's goods'), after `PriceLead`.
export type TPlacement = {
	Around: number,
	Centre: Vector3?,
	MinWords: number?,
	SubLead: string?,
	PriceRoom: number?,
	PriceLead: string?,
}

-- A price on a plate's far end: its words and their colour, and whether it goes without its lead picture (a word: FREE).
export type TPrice = { Text: string, Accent: Color3, IsBare: boolean? }

local WorldPrompt = {}

-- Each prompt's price on its plate (SetPrice), kept while the prompt is.
local prices: { [ProximityPrompt]: (TPrice?) -> TPrice? } = setmetatable({}, { __mode = "k" }) :: any
-- The weapon each prompt gives (SetGun), the same way.
local guns: { [ProximityPrompt]: (TData.TGun?) -> TData.TGun? } = setmetatable({}, { __mode = "k" }) :: any

-- How wide each refusal's words are drawn, once measured, in the player's language.
local refusalWidths: { [string]: number } = {}
-- How each prompt whose plate is up is refused (Refuse).
local refusers: { [ProximityPrompt]: (word: string) -> () } = setmetatable({}, { __mode = "k" }) :: any

local WHITE = Palette.White
local REFUSED = Color3.fromRGB(255, 92, 84)
local GOLD = Palette.Gold
local GOLD_HOT = Color3.fromRGB(255, 236, 170)
local VIOLET = Palette.Violet
-- The light key's foot and how tall it stands on it (keyCap), and its gold once held.
local KEY_SHADE = Color3.fromRGB(120, 106, 160)
local GOLD_DEEP = Color3.fromRGB(168, 108, 14)
local KEY_FOOT = 6
local ECHO = Color3.fromRGB(190, 170, 255)
local BURST_COLOURS = table.freeze({ GOLD, GOLD_HOT, WHITE })
-- The top edge's front throws its sparks up, the bottom one's down.
local EDGE_SIDES = table.freeze({ -1, 1 })

-- Design px at 1080, drawn on the HUD's scale.
local Layout = table.freeze({
	HEIGHT = 100,
	KEY = 62,
	KEY_LEFT = 22,
	-- The hand in the key's place on a touch screen: this tall, the ring round its fingertip included.
	TAP = 82,
	WORDS_LEFT = 104,
	WORDS_RIGHT = 28,
	TITLE = 38,
	TITLE_Y = 36,
	SUB = 25,
	SUB_Y = 73,
	-- The picture before the words under the title: its longer side (Roblox's own mark's, a solid shape, less), its
	-- middle past the words' edge, and how far it moves them over.
	SUB_LEAD = 28,
	SUB_MARK = 24,
	SUB_LEAD_X = 14,
	SUB_LEAD_ROOM = 34,
	-- The picture hangs off the far end: this much of it over the words' room, its middle this far out and up.
	PICTURE = 104,
	PICTURE_OVER = 30,
	PICTURE_OUT = 6,
	PICTURE_UP = 6,
	-- A weapon in its place: its box, of GunPicture.FIT's shape, hung and placed the same way.
	GUN = Vector2.new(210, 110),
	GUN_OVER = 50,
	GUN_OUT = 26,
	-- A price on its far end: letters PRICE px, its lead picture PRICE_LEAD of them wide with its gap and air, each
	-- digit PRICE_DIGIT.
	PRICE = 40,
	PRICE_LEAD = 1.6,
	PRICE_DIGIT = 0.66,
	-- DarkPlate's corner, which the fuse and the echoes keep.
	CORNER = 5,
	-- The fade group's room round the plate, for its echoes, its thump and its sparks.
	ROOM = 110,
	-- A plate's top this far under its thing's drawn foot (TPlacement), and never nearer the screen's edge than EDGE.
	UNDER_GAP = 12,
	EDGE = 16,
	-- What a word measures when TextService cannot say, as a share of its size a letter.
	ADVANCE = 0.72,
})

-- The room a price of `digits` characters takes after its lead picture (TPlacement.PriceRoom).
function WorldPrompt.PriceRoom(digits: number): number
	return math.ceil(Layout.PRICE * (Layout.PRICE_LEAD + digits * Layout.PRICE_DIGIT))
end

local Timing = table.freeze({
	-- Arrival: the plate grows in from 0.6 and fades in; the key, the words and the picture follow it.
	IN = 0.3,
	FADE_IN = 0.16,
	OUT = 0.18,
	-- The arrival's echo, the sheen after it, and the sheen now and then while nobody holds it.
	RING_AT = 0.16,
	RING = 0.6,
	SHEEN_FIRST = 0.34,
	SHEEN = 0.55,
	SHEEN_EVERY = 4,
	-- The press goes in on the hold's first frames and out on the let go; a hold let go short drains back.
	PRESS = 0.07,
	RELEASE = 0.16,
	DRAIN = 0.3,
	-- Six ticks across a hold, each a little higher, and a pulse of the key on each.
	TICKS = 6,
	TICK_PULSE = 0.14,
	-- The tremble starts this far into the fill and grows to its reach at the end.
	TREMBLE_FROM = 0.55,
	TREMBLE_PX = 2.4,
	-- Gone through: the flash, the thump, the echo, then the plate stays charged this long and drains back.
	FLASH = 0.34,
	THUMP = 0.3,
	DONE_RING = 0.55,
	DONE_HOLD = 1,
	-- Refused: it shakes its head REFUSED_PX to a side and flushes red, and says why this long.
	REFUSED_SHAKE = 0.42,
	REFUSED_PX = 16,
	REFUSED_FLUSH = 0.7,
	REFUSED_WORD = 1.5,
	-- For a word longer than its own, the plate opens this fast and shuts again after it.
	REFUSED_OPEN = 0.12,
	REFUSED_SHUT = 0.2,
	-- A spark off a charge's front every this many seconds; the longest any spark lives.
	TRAIL_EVERY = 0.03,
	SPARK_LIFE = 0.7,
})

-- Counts each plate's render step, so two plates up at once never share a step's name.
local renderSteps = 0

-- ===== The timeline =====

-- 0 to 1: how full the hold is. Gone through, it stays full a while, then drains back.
function WorldPrompt.Fill(tl: TTimeline, t: number): number
	local doneAt = tl.DoneAt()
	if t >= doneAt then return 1 - Motion.Out(Progress(t, doneAt + Timing.DONE_HOLD, Timing.DRAIN)) end
	local heldAt = tl.HeldAt()
	if t >= heldAt then return math.clamp((t - heldAt) / tl.HoldSeconds(), 0, 1) end
	return tl.ReleasedFill() * (1 - Motion.Out(Progress(t, tl.ReleasedAt(), Timing.DRAIN)))
end

-- A timeline drawn on `now`; `stir(untilAt)` keeps that clock running until a gesture ends (UiClock.Motion's), none
-- for a clock that runs anyway.
function WorldPrompt.Timeline(now: () -> number, stir: ((number) -> ())?): TTimeline
	local keep = stir or function() end
	local tl
	tl = {
		Now = now,
		ShownAt = source(math.huge),
		HiddenAt = source(math.huge),
		HeldAt = source(math.huge),
		HoldSeconds = source(1),
		ReleasedAt = source(-math.huge),
		ReleasedFill = source(0),
		DoneAt = source(math.huge),
		RefusedAt = source(-math.huge),
		OpenedAt = source(-math.huge),
		Arrive = function(at: number)
			tl.ShownAt(at)
			keep(at + Timing.SHEEN_FIRST + Timing.SHEEN)
		end,
		-- Starts again from nothing each time, as Roblox's own hold does.
		Hold = function(at: number, seconds: number)
			tl.HoldSeconds(seconds)
			tl.DoneAt(math.huge)
			tl.ReleasedAt(-math.huge)
			tl.ReleasedFill(0)
			tl.HeldAt(at)
			keep(at + seconds + Timing.SPARK_LIFE)
		end,
		-- A let go after the prompt went through leaves the plate charged.
		Release = function(at: number)
			if tl.HeldAt() == math.huge then return end
			if at >= tl.DoneAt() then
				tl.HeldAt(math.huge)
				return
			end
			tl.ReleasedFill(WorldPrompt.Fill(tl, at))
			tl.ReleasedAt(at)
			tl.HeldAt(math.huge)
			keep(at + Timing.DRAIN + Timing.SPARK_LIFE)
		end,
		Trigger = function(at: number)
			-- It went through after all: no word of the press refused before it.
			tl.RefusedAt(-math.huge)
			tl.DoneAt(at)
			keep(at + Timing.DONE_HOLD + Timing.DRAIN)
		end,
		-- What charge it had drains back off it: nothing went through.
		Refuse = function(at: number)
			local fill = WorldPrompt.Fill(tl, at)
			tl.DoneAt(math.huge)
			tl.HeldAt(math.huge)
			tl.ReleasedFill(fill)
			tl.ReleasedAt(at)
			if at - tl.RefusedAt() >= Timing.REFUSED_WORD then tl.OpenedAt(at) end
			tl.RefusedAt(at)
			keep(at + Timing.REFUSED_WORD + Timing.REFUSED_SHUT)
		end,
		Leave = function(at: number)
			tl.HiddenAt(at)
			keep(at + Timing.OUT)
		end,
	}
	return tl
end

-- How wide `text` is drawn at `size` in `font`; an estimate when TextService cannot say (it throws on a failed
-- font load), so a plate is never left unmade. Yields.
local function measure(params: GetTextBoundsParams, text: string, size: number, font: Font): number
	-- As the line draws it, in the player's language.
	text = Translate.T(text)
	params.Text = text
	params.Font = font
	params.Size = math.max(1, size - TextSizeBoost())
	local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	return if ok then bounds.X else (utf8.len(text) or #text) * size * Layout.ADVANCE
end

-- How wide `title` and `sub` (after its picture when `hasSubLead`) are drawn at the plate's sizes. Yields.
function WorldPrompt.Measure(title: string, sub: string, hasSubLead: boolean?): number
	local params = Instance.new("GetTextBoundsParams")
	params.Width = 100000
	local titleWidth = measure(params, title, Layout.TITLE, Font.Display)
	local subWidth = measure(params, sub, Layout.SUB, Font.Display)
	if hasSubLead and sub ~= "" then
		subWidth += Layout.SUB_LEAD_ROOM
	end
	params:Destroy()
	return math.ceil(math.max(titleWidth, subWidth))
end

-- ===== The plate's motion, read off the timeline =====

-- How much wider the plate stands to say why it was refused, `extra` px at most.
local function openOf(tl: TTimeline, t: number, extra: number): number
	if extra <= 0 then return 0 end
	local open = Motion.Out(Progress(t, tl.OpenedAt(), Timing.REFUSED_OPEN))
	return extra * open * (1 - Motion.Out(Progress(t, tl.RefusedAt() + Timing.REFUSED_WORD, Timing.REFUSED_SHUT)))
end

-- 0 to 1: how far the hand has pressed it in. It pops back out as the prompt goes through.
local function pressOf(tl: TTimeline, t: number): number
	local doneAt = tl.DoneAt()
	if t >= doneAt then return 1 - Motion.Out(Progress(t, doneAt, 0.1)) end
	local heldAt = tl.HeldAt()
	if t >= heldAt then return Motion.Out(Progress(t, heldAt, Timing.PRESS)) end
	return 1 - Motion.Out(Progress(t, tl.ReleasedAt(), Timing.RELEASE))
end

local function isCharging(tl: TTimeline, t: number): boolean
	return t >= tl.HeldAt() and t < tl.DoneAt()
end

-- From the prompt going through until its charge starts draining back.
local function isDoneAt(tl: TTimeline, t: number): boolean
	local doneAt = tl.DoneAt()
	return t >= doneAt and t < doneAt + Timing.DONE_HOLD
end

local function opacityOf(tl: TTimeline, t: number): number
	return Motion.Out(Progress(t, tl.ShownAt(), Timing.FADE_IN)) * (1 - Progress(t, tl.HiddenAt(), Timing.OUT))
end

-- A piece growing in from `from` of its size `delay` after the plate arrives, and shrinking a little as it leaves.
local function arriveOf(tl: TTimeline, t: number, from: number, delay: number?, seconds: number?): number
	local grown = from + (1 - from) * Motion.Decelerate(Progress(t, tl.ShownAt(), seconds or Timing.IN, delay))
	return grown * (1 - 0.12 * Motion.Accelerate(Progress(t, tl.HiddenAt(), Timing.OUT)))
end

-- 0 to 1 and back over `seconds` from `at`, rising fast: a punch.
local function punchOf(t: number, at: number, seconds: number): number
	return Motion.Bump(Motion.Out(Progress(t, at, seconds)))
end

-- 1 at `at`, falling to 0 over `seconds`; 0 before `at` (Motion.Fade reads 1 there, for a stamp still to come).
local function flashOf(t: number, at: number, seconds: number): number
	if t < at then return 0 end
	return 1 - Progress(t, at, seconds)
end

-- A pulse on each of the hold's ticks, the full one excepted.
local function tickPulseOf(tl: TTimeline, t: number): number
	if not isCharging(tl, t) then return 0 end
	local hold = tl.HoldSeconds()
	local tick = math.floor((t - tl.HeldAt()) / hold * Timing.TICKS)
	if tick < 1 or tick >= Timing.TICKS then return 0 end
	return Motion.Bump(Progress(t, tl.HeldAt() + tick / Timing.TICKS * hold, Timing.TICK_PULSE))
end

-- The tremble's offset in px: none until the fill is well on, then growing to its end.
local function trembleOf(tl: TTimeline, t: number, fill: number): Vector2
	if not isCharging(tl, t) or fill < Timing.TREMBLE_FROM then return Vector2.zero end
	local share = (fill - Timing.TREMBLE_FROM) / (1 - Timing.TREMBLE_FROM)
	local reach = Timing.TREMBLE_PX * share * share
	return Vector2.new(reach * math.sin(t * math.pi * 2 * 23), 0.5 * reach * math.sin(t * math.pi * 2 * 31 + 1.3))
end

-- When the latest sheen began: just after the arrival, then every SHEEN_EVERY while nobody holds or has just let go.
local function sheenStartOf(tl: TTimeline, t: number): number
	local first = tl.ShownAt() + Timing.SHEEN_FIRST
	if t < first then return -math.huge end
	local start = first + math.floor((t - first) / Timing.SHEEN_EVERY) * Timing.SHEEN_EVERY
	if tl.HeldAt() <= t or tl.ReleasedAt() > start - 0.5 or t >= tl.DoneAt() then return -math.huge end
	return start
end

-- A Components.Sheen's travel: 1 at rest. The prompt going through sweeps it once more.
local function sheenOf(tl: TTimeline, t: number): number
	local doneAt = tl.DoneAt()
	if t >= doneAt then return Progress(t, doneAt, Timing.SHEEN, 0.06) end
	return Progress(t, sheenStartOf(tl, t), Timing.SHEEN)
end

-- ===== The plate's pieces =====
-- Every property that moves is bound to a derive of the clock, so it is written only on the frames its value changes:
-- the clock runs every frame of a hold, and most of the plate stands still through it.

-- Sparks: a pool of small squares, each a closed-form flight from its emission (thrown against drag under light
-- gravity, shrinking and fading smoothly), so any frame is drawn from the clock alone. Born outside what they fly off.
-- Returns the layer, `emit(spark)` and `draw(t)`.
local function sparks(count: number, zIndex: number): (Frame, (any) -> (), (number) -> ())
	local frames = table.create(count)
	local live = table.create(count)
	-- Which frames are shown, kept here: reading Visible back is an engine call a frame on every frame.
	local isShown = table.create(count, false)
	local slot = 1
	-- When the last spark emitted dies: past it, a frame draws nothing.
	local liveUntil = -math.huge
	local holder = create("Frame")({
		Name = "Sparks",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
	})
	for index = 1, count do
		frames[index] = create("Frame")({
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = zIndex,
			Parent = holder,
		})
	end

	local function emit(spark)
		live[slot] = spark
		frames[slot].BackgroundColor3 = spark.Color
		slot = slot % count + 1
		liveUntil = math.max(liveUntil, spark.At + spark.Life)
	end

	local function draw(t: number)
		if t > liveUntil + 0.1 then return end
		for index, frame in frames do
			local spark = live[index]
			local age = if spark then t - spark.At else -1
			if not spark or age < 0 or age > spark.Life then
				if isShown[index] then
					isShown[index] = false
					frame.Visible = false
				end
				continue
			end
			local drag = spark.Drag
			local travel = (1 - math.exp(-drag * age)) / drag
			local at = spark.From + spark.Velocity * travel + Vector2.new(0, spark.Gravity) * ((age - travel) / drag)
			local share = age / spark.Life
			local side = spark.Size * (1 - 0.55 * share)
			if not isShown[index] then
				isShown[index] = true
				frame.Visible = true
			end
			frame.Position = UDim2.fromOffset(at.X, at.Y)
			frame.Size = UDim2.fromOffset(side, side)
			frame.Rotation = spark.Spin * age
			frame.BackgroundTransparency = share * share
		end
	end

	return holder, emit, draw
end

-- A burst thrown out of a rect of `size` (centred at `middle`), each spark born just outside its edge.
local function burstFromRect(emit, rng: Random, t: number, middle: Vector2, size: Vector2, count: number)
	for index = 1, count do
		local angle = (index - 1 + rng:NextNumber(-0.35, 0.35)) / count * math.pi * 2
		local direction = Vector2.new(math.cos(angle), math.sin(angle))
		-- Where the ray from the middle leaves the rect, then a little further.
		local reach = math.min(
			if direction.X ~= 0 then size.X / 2 / math.abs(direction.X) else math.huge,
			if direction.Y ~= 0 then size.Y / 2 / math.abs(direction.Y) else math.huge
		)
		emit({
			At = t,
			From = middle + direction * (reach + 8),
			Velocity = direction * rng:NextNumber(170, 300) + Vector2.new(0, -40),
			Drag = 5.5,
			Gravity = 260,
			Life = rng:NextNumber(0.45, Timing.SPARK_LIFE),
			Size = rng:NextNumber(5, 8),
			Spin = rng:NextNumber(-400, 400),
			Color = BURST_COLOURS[rng:NextInteger(1, #BURST_COLOURS)],
		})
	end
end

-- Feeds the sparks from the timeline each frame the clock moves: two off the fronts every TRAIL_EVERY while charging,
-- and the burst as the prompt goes through.
local function feedSparks(tl: TTimeline, size: Vector2, emit, draw: (number) -> ())
	local rng = Random.new()
	local trailAt = math.huge
	local burstFor = math.huge
	vide.effect(function()
		local t = tl.Now()
		vide.untrack(function()
			local heldAt = tl.HeldAt()
			if heldAt == math.huge then
				trailAt = math.huge
			elseif trailAt == math.huge then
				trailAt = heldAt
			end
			while trailAt <= t and isCharging(tl, trailAt) do
				local x = WorldPrompt.Fill(tl, trailAt) * size.X
				for _, side in EDGE_SIDES do
					emit({
						At = trailAt,
						From = Vector2.new(x, if side < 0 then -6 else size.Y + 6),
						Velocity = Vector2.new(-rng:NextNumber(20, 90), side * rng:NextNumber(60, 150)),
						Drag = 4,
						Gravity = 160,
						Life = rng:NextNumber(0.3, 0.48),
						Size = rng:NextNumber(3.5, 5.5),
						Spin = rng:NextNumber(-300, 300),
						Color = if rng:NextNumber() < 0.35 then GOLD_HOT else GOLD,
					})
				end
				trailAt += Timing.TRAIL_EVERY
			end

			local doneAt = tl.DoneAt()
			if t >= doneAt and burstFor ~= doneAt then
				burstFor = doneAt
				burstFromRect(emit, rng, doneAt, size / 2, size, 18)
			end
			draw(t)
		end)
	end)
end

-- An outline thrown off the plate as `at` passes: it stands `growPx` further out on every side by its end, on the
-- plate's own corner, and thins and fades as it goes. Never a scale: scaled, a wide plate's outline ran six times as
-- far out at its ends as above and below it, and a corner grown with it read rounder than the plate.
local function echo(
	now: () -> number,
	at: () -> number,
	seconds: number,
	growPx: number,
	color: Color3,
	thickness: number
): Frame
	local share = derive(function(): number
		return Progress(now(), at(), seconds)
	end)

	return create("Frame")({
		Name = "Echo",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local out = 2 * growPx * Motion.Decelerate(share())
			return UDim2.new(1, out, 1, out)
		end,
		BackgroundTransparency = 1,
		Visible = derive(function(): boolean
			local value = share()
			return value > 0 and value < 1
		end),
		create("UICorner")({ CornerRadius = UDim.new(0, Layout.CORNER) }),
		create("UIStroke")({
			Color = color,
			Thickness = function()
				return thickness * (1 - 0.6 * share())
			end,
			Transparency = function()
				return share() ^ 0.8
			end,
		}),
	})
end

-- What to press: the key's Plaque on a keyboard, whose edge and letter `lit` (0 to 1) turns gold over a glow; the pad's
-- glyph on a pad; on a touch screen, where the plate itself is pressed, a tapping hand `lit` turns gold too.
local function keyCap(spec: TSpec, lit: () -> number, scale: () -> number, props): Frame
	local size = Layout.KEY
	local tint = derive(function(): Color3
		return WHITE:Lerp(GOLD, lit())
	end)
	-- The key's cap: a light key standing on its own foot, the first thing seen on the dark plate (an ink square on it was
	-- the last), sinking onto the foot as it is pressed.
	local function capY(): number
		return math.round((KEY_FOOT - 1) * lit())
	end

	return create("Frame")({
		Name = "Key",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = scale }),
		Components.Plaque({
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return not Pad.IsActive() and not Pad.IsTouch()
			end,
			create("UIShadow")({
				Name = "Glow",
				BlurRadius = UDim.new(0, 18),
				Color = GOLD,
				Offset = UDim2.new(),
				Spread = UDim2.new(),
				Transparency = function()
					return 1 - 0.75 * lit()
				end,
				ZIndex = -1,
			}),
			create("Frame")({
				Name = "Foot",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = function(): Color3
					return KEY_SHADE:Lerp(GOLD_DEEP, lit())
				end,
				BorderSizePixel = 0,
				ZIndex = 2,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
			create("Frame")({
				Name = "Cap",
				Position = function(): UDim2
					return UDim2.fromOffset(0, capY())
				end,
				Size = UDim2.new(1, 0, 1, -KEY_FOOT),
				BackgroundColor3 = tint,
				BorderSizePixel = 0,
				ZIndex = 3,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
				create("UIGradient")({
					Rotation = 90,
					Color = ColorSequence.new(WHITE, Color3.fromRGB(214, 206, 238)),
				}),
				create("TextLabel")({
					Name = "Letter",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = math.round(size * 0.62),
					-- A key's name, never translated.
					AutoLocalize = false,
					Text = Components.KeyLabel(spec.Key),
					TextColor3 = Palette.Ink,
					ZIndex = 4,
				}),
			}),
		}),
		Components.PadGlyph(spec.PadKey, size),
		Components.Picture(EIcons.Tap, {
			Name = "Tap",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(Layout.TAP),
			Visible = Pad.IsTouch,
			ImageColor3 = tint,
		}),
		props,
	})
end

-- How far in a line of the prompt's words is (0 to 1), from `Delay` after the plate arrives or its words last changed.
local function arrivalOf(tl: TTimeline, line): () -> number
	local changedAt = line.ChangedAt
	return derive(function(): number
		local from = tl.ShownAt()
		if changedAt then from = math.max(from, changedAt()) end
		return Progress(tl.Now(), from, 0.32, line.Delay)
	end)
end

-- A line of the prompt's words (`line`: Text, Size, Font, Color, Y, Width, Delay, and Lead, a picture before them, out
-- of the way while IsBare), sliding in from the left as it arrives.
local function words(tl: TTimeline, line): { Instance }
	local arrived = arrivalOf(tl, line)
	local lead = line.Lead
	local isBare = line.IsBare
	local function leadRoom(): number
		return if lead and not (isBare and isBare()) then Layout.SUB_LEAD_ROOM else 0
	end
	local function slide(): number
		return -20 * (1 - Motion.Decelerate(arrived()))
	end
	local function faded(): number
		return 1 - Motion.Out(math.min(arrived() / 0.6, 1))
	end
	local function said(): string
		local text = line.Text
		return if type(text) == "function" then text() else text
	end

	local label = create("TextLabel")({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.WORDS_LEFT + leadRoom() + slide(), line.Y)
		end,
		Size = UDim2.fromOffset(line.Width - (if lead then Layout.SUB_LEAD_ROOM else 0), line.Size),
		BackgroundTransparency = 1,
		FontFace = line.Font,
		TextSize = line.Size,
		TextColor3 = line.Color,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = faded,
		-- Translated here, as Measure measured it: the engine's own translation would draw words of another width.
		AutoLocalize = false,
		Text = function(): string
			return Translate.T(said())
		end,
		ZIndex = 10,
	})
	if not lead then return { label } end

	return {
		label,
		Components.Mark(lead, if Components.IsFlatMark(lead) then Layout.SUB_MARK else Layout.SUB_LEAD, WHITE, {
			Name = "Lead",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(Layout.WORDS_LEFT + Layout.SUB_LEAD_X + slide(), line.Y)
			end,
			ImageTransparency = faded,
			-- Never a coin with no number (a boss's chest is free to its player).
			Visible = function(): boolean
				return said() ~= "" and leadRoom() > 0
			end,
			ZIndex = 10,
		}),
	}
end

-- The prompt's action lettered (`line` as words' less Font, Color as its colour, its Y a number or a function of the
-- words), sliding in as a line does.
local function titleWords(tl: TTimeline, line): Frame
	local arrived = arrivalOf(tl, line)
	local y = line.Y

	return Lettered.Words({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			local at = if type(y) == "function" then y() else y
			return UDim2.fromOffset(Layout.WORDS_LEFT - 20 * (1 - Motion.Decelerate(arrived())), at)
		end,
		Size = line.Size,
		MaxWidth = line.Width,
		Color = line.Color,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = function()
			return 1 - Motion.Out(math.min(arrived() / 0.6, 1))
		end,
		Text = line.Text,
		ZIndex = 10,
	})
end

-- The face's charge: a gold light filling it from the key, brightest at its front.
local function charge(fill: () -> number, isCharged: () -> boolean): Frame
	return create("Frame")({
		Name = "Charge",
		Position = UDim2.fromOffset(2, 2),
		Size = function()
			local value = fill()
			return UDim2.new(value, -4 * value, 1, -4)
		end,
		Visible = isCharged,
		BackgroundColor3 = GOLD,
		BorderSizePixel = 0,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIGradient")({
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.93),
				NumberSequenceKeypoint.new(0.8, 0.84),
				NumberSequenceKeypoint.new(1, 0.62),
			}),
		}),
	})
end

-- The fuse: the edge lit gold behind both fronts, white-hot at them. A hard step in a UIGradient moved by its Offset,
-- so it runs along the top and bottom edges at once.
local function fuse(fill: () -> number, isCharged: () -> boolean): Frame
	return create("Frame")({
		Name = "Fuse",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = isCharged,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, Layout.CORNER) }),
		create("UIStroke")({
			Color = WHITE,
			Thickness = 3,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			create("UIGradient")({
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, GOLD),
					ColorSequenceKeypoint.new(0.46, GOLD),
					ColorSequenceKeypoint.new(0.5, WHITE),
					ColorSequenceKeypoint.new(1, WHITE),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.501, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Offset = function()
					return Vector2.new(fill() - 0.5, 0)
				end,
			}),
		}),
	})
end

-- The fronts' heads, riding the top and bottom edges while charging.
local function heads(fill: () -> number, isFront: () -> boolean): Frame
	local pieces = table.create(2)
	for index, edge in { 0, 1 } do
		pieces[index] = create("Frame")({
			Name = "Head",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromScale(fill(), edge)
			end,
			Size = UDim2.fromOffset(9, 9),
			Rotation = 45,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 9,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			create("UIShadow")({
				BlurRadius = UDim.new(0, 14),
				Color = GOLD,
				Offset = UDim2.new(),
				Spread = UDim2.fromOffset(4, 4),
				Transparency = 0.15,
				ZIndex = -1,
			}),
		})
	end

	return create("Frame")({
		Name = "Heads",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = isFront,
		ZIndex = 9,
		pieces,
	})
end

-- The price on a plate's far end, `width` by `height`, slamming in with the plate and as it changes.
local function priceWords(spec: TSpec, width: () -> number, height: number, tl: TTimeline): Frame
	local price = spec.Price :: () -> TPrice?
	local lettered = WorldWords.new({ Name = "Price", Size = Layout.PRICE, Lead = spec.PriceLead, ZIndex = 12 })
	lettered.Root.AnchorPoint = Vector2.new(1, 0.5)
	vide.effect(function()
		lettered.Root.Position = UDim2.fromOffset(width() - Layout.WORDS_RIGHT, height / 2)
	end)
	vide.effect(function()
		local current = price()
		local isGone = tl.HiddenAt() < math.huge
		vide.untrack(function()
			if not current or isGone then
				lettered.Hide()
				return
			end
			lettered.SetLead(not current.IsBare)
			lettered.Accent(current.Accent)
			lettered.Set(current.Text)
			lettered.Show()
		end)
	end)
	vide.cleanup(function()
		lettered.Destroy()
	end)
	return lettered.Root
end

-- The room what it gives takes on the plate's far end, past the words.
local function pictureRoomOf(hasPicture: boolean, hasGun: boolean): number
	if hasGun then return Layout.GUN.X - Layout.GUN_OVER end
	return if hasPicture then Layout.PICTURE - Layout.PICTURE_OVER else 0
end

-- The plate drawn from `tl`: grows in with its pieces one after another and one echo; waits still but for a sheen now
-- and then (the key only answers the hand); a hold presses it in, lights the key gold and runs two gold fronts from the
-- key along its top and bottom edges to meet at the far end, a charge filling the face behind them, sparks off the
-- fronts, a pulse on each tick and a tremble over the last part; let go short, it drains back; gone through, it
-- flashes, thumps, throws an echo and a burst of sparks, punches the key and the picture, and the brackets close round
-- it. Make it inside a vide root.
function WorldPrompt.Plate(spec: TSpec, tl: TTimeline): TextButton
	local now = tl.Now
	local height = Layout.HEIGHT
	local pictureRoom = pictureRoomOf(spec.Picture ~= nil, spec.Gun ~= nil)
	local priceRoom = if spec.Price then spec.PriceRoom or 0 else 0
	local width = Layout.WORDS_LEFT + spec.WordsWidth + Layout.WORDS_RIGHT + pictureRoom + priceRoom
	local hand = Hand.React("Operate")
	local sparkLayer, emit, drawSparks = sparks(64, 30)
	feedSparks(tl, Vector2.new(width, height), emit, drawSparks)

	-- What most pieces read, worked out once a frame.
	local fill = derive(function(): number
		return WorldPrompt.Fill(tl, now())
	end)
	local press = derive(function(): number
		return pressOf(tl, now())
	end)
	local isDone = derive(function(): boolean
		return isDoneAt(tl, now())
	end)
	local isCharged = derive(function(): boolean
		return fill() > 0
	end)
	local isFront = derive(function(): boolean
		local value = fill()
		return value > 0 and value < 1 and isCharging(tl, now())
	end)
	local lit = derive(function(): number
		return if isDone() then 1 else press()
	end)
	local flash = derive(function(): number
		return flashOf(now(), tl.DoneAt(), Timing.FLASH)
	end)
	local flush = derive(function(): number
		return flashOf(now(), tl.RefusedAt(), Timing.REFUSED_FLUSH)
	end)
	local openWidth = derive(function(): number
		local extra = if spec.RefusalWidth then spec.RefusalWidth() - spec.WordsWidth else 0
		return width + openOf(tl, now(), extra)
	end)
	local refusal = derive(function(): string?
		local isSaid = spec.Refusal and now() - tl.RefusedAt() < Timing.REFUSED_WORD
		return if isSaid and spec.Refusal then spec.Refusal() else nil
	end)
	-- What it gives comes in last, swells with the charge and is punched as the prompt goes through.
	local pictureScale = derive(function(): number
		local t = now()
		local swell = if isCharging(tl, t) then fill() else 0
		return arriveOf(tl, t, 0, 0.14, 0.32) * (1 + 0.1 * swell) * (1 + 0.28 * punchOf(t, tl.DoneAt(), 0.36))
	end)

	local body = create("Frame")({
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = derive(function(): UDim2
			local t = now()
			local offset = trembleOf(tl, t, fill())
			local refusedAt = tl.RefusedAt()
			local shake = Timing.REFUSED_PX * Motion.Shake(Progress(t, refusedAt, Timing.REFUSED_SHAKE), refusedAt)
			return UDim2.new(0.5, offset.X + shake, 0.5, offset.Y)
		end),
		Size = function()
			return UDim2.fromOffset(openWidth(), height)
		end,
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = derive(function(): number
				local t = now()
				return arriveOf(tl, t, 0.6)
					* hand.Scale()
					* (1 - 0.035 * press() + 0.03 * fill())
					* (1 + 0.07 * punchOf(t, tl.DoneAt(), Timing.THUMP))
			end),
		}),
		echo(now, function()
			return tl.ShownAt() + Timing.RING_AT
		end, Timing.RING, 22, ECHO, 3),
		echo(now, tl.DoneAt, Timing.DONE_RING, 30, GOLD, 4),
		Components.DarkPlate({
			Glow = function()
				return VIOLET:Lerp(GOLD, fill())
			end,
			GlowTransparency = derive(function(): number
				return math.clamp(0.7 - 0.35 * fill() - 0.3 * flashOf(now(), tl.DoneAt(), 0.5), 0, 1)
			end),
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
			Hand.WashLayer(hand, 2, Layout.CORNER),
			charge(fill, isCharged),
			fuse(fill, isCharged),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = WHITE,
				BorderSizePixel = 0,
				ZIndex = 6,
				Visible = derive(function(): boolean
					return flash() > 0
				end),
				BackgroundTransparency = function()
					return 1 - 0.55 * flash() ^ 1.6
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, Layout.CORNER) }),
			}),
			create("Frame")({
				Name = "Flush",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = REFUSED,
				BorderSizePixel = 0,
				ZIndex = 6,
				Visible = derive(function(): boolean
					return flush() > 0
				end),
				BackgroundTransparency = function()
					return 1 - 0.6 * flush()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, Layout.CORNER) }),
			}),
			Components.Sheen(
				derive(function(): number
					local glint = hand.Glint()
					return if glint < 1 then glint else sheenOf(tl, now())
				end),
				7,
				width / height
			),
		}),
		heads(fill, isFront),
		-- The brackets land on the plate as it arrives, brighten with the charge and close round it as it goes through.
		create("Frame")({
			Name = "Brackets",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 8,
			create("UIScale")({
				Scale = derive(function(): number
					return 1 + 0.16 * (1 - Motion.Decelerate(Progress(now(), tl.ShownAt(), 0.36, 0.05)))
				end),
			}),
			Components.Brackets(hand.Rise, function()
				return 0.6 - 0.4 * fill()
			end, nil, isDone),
		}),
		keyCap(
			spec,
			lit,
			derive(function(): number
				local t = now()
				return arriveOf(tl, t, 0.4, 0.07, 0.28)
					* (1 - 0.12 * press())
					* (1 + 0.07 * tickPulseOf(tl, t))
					* (1 + 0.2 * punchOf(t, tl.DoneAt(), 0.3))
			end),
			{
				Position = UDim2.fromOffset(Layout.KEY_LEFT + Layout.KEY / 2, height / 2),
				ZIndex = 10,
			}
		),
		titleWords(tl, {
			Text = spec.Title,
			ChangedAt = spec.ChangedAt,
			Size = Layout.TITLE,
			Color = Palette.Pink,
			-- Alone (no words under it) it stands in the plate's middle, never over an empty line.
			Y = function(): number
				local given = spec.Sub
				local sub = if type(given) == "function" then given() else given
				return if sub == "" and not refusal() then height / 2 else Layout.TITLE_Y
			end,
			Width = spec.WordsWidth,
			Delay = 0.1,
		}),
		words(tl, {
			Text = function(): string
				local given = spec.Sub
				return refusal() or if type(given) == "function" then given() else given
			end,
			Lead = spec.SubLead,
			IsBare = refusal,
			ChangedAt = spec.ChangedAt,
			Size = Layout.SUB,
			Font = Font.Display,
			Color = function(): Color3
				-- White on the flush, red as it clears.
				return if refusal() then REFUSED:Lerp(WHITE, flush()) else WHITE
			end,
			Y = Layout.SUB_Y,
			Width = spec.WordsWidth,
			Delay = 0.15,
		}),
		if spec.Gun
			then GunPicture.Gun(spec.Gun, {
				Fit = GunPicture.FIT,
				Lean = GunPicture.FIT_LEAN,
				Even = true,
				Rim = GunPicture.DARK_RIM,
			}, {
				Name = "Gun",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(
						openWidth() - Layout.GUN.X / 2 + Layout.GUN_OUT,
						height / 2 - Layout.PICTURE_UP
					)
				end,
				Size = UDim2.fromOffset(Layout.GUN.X, Layout.GUN.Y),
				ZIndex = 11,
				create("UIScale")({ Scale = pictureScale }),
			})
			elseif spec.Picture then Components.Picture(spec.Picture, {
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(
						openWidth() - Layout.PICTURE / 2 + Layout.PICTURE_OUT,
						height / 2 - Layout.PICTURE_UP
					)
				end,
				Size = UDim2.fromOffset(Layout.PICTURE, Layout.PICTURE),
				ZIndex = 11,
				create("UIScale")({ Scale = pictureScale }),
			})
			else nil,
		if spec.Price then priceWords(spec, openWidth, height, tl) else nil,
		sparkLayer,
	})

	return Components.Button({
		Name = "Press",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		-- Pressed by a finger only: under a mouse a button takes the wheel, and the camera would not zoom over it.
		Interactable = UserInputService.TouchEnabled,
		BackgroundTransparency = 1,
		-- Let go wherever the finger or the mouse ends up, on the plate or off it.
		InputBegan = function(input: InputObject)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
			-- Not a finger sliding in (the camera's, the thumbstick's), which fires InputBegan too.
			if input.UserInputState ~= Enum.UserInputState.Begin then return end
			spec.Hold(true)
			local watch: RBXScriptConnection
			watch = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				local state = input.UserInputState
				if state ~= Enum.UserInputState.End and state ~= Enum.UserInputState.Cancel then return end
				watch:Disconnect()
				spec.Hold(false)
			end)
		end,
		hand.Events,
		-- Drawn through a CanvasGroup only while it fades, with room round the plate for what it throws.
		Components.FadeGroup(
			"Fade",
			derive(function(): number
				return opacityOf(tl, now())
			end),
			{
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, 2 * Layout.ROOM, 1, 2 * Layout.ROOM),
			},
			{ body }
		),
	}) :: TextButton
end

-- The price on `prompt`'s plate's far end (nil: none now), for a prompt whose placement keeps room for one
-- (TPlacement.PriceRoom). Written only when it changes.
function WorldPrompt.SetPrice(prompt: ProximityPrompt, price: TPrice?)
	local current = prices[prompt]
	if not current then
		prices[prompt] = source(price)
		return
	end
	local old = current()
	if old == price or (old and price and old.Text == price.Text and old.Accent == price.Accent) then return end
	current(price)
end

-- `prompt`'s press refused on its plate, where the eye is (a word in the world stood behind the plate and its tip): it
-- shakes, flushes red and says `word` (source words) under its title, in the place of the press's flash and thump,
-- opened out for it when it is longer than the plate's own. Nothing for a prompt with no plate up.
function WorldPrompt.Refuse(prompt: ProximityPrompt, word: string)
	local refuse = refusers[prompt]
	if refuse then refuse(word) end
end

-- The weapon `prompt` gives, in the place of its plate's picture: set before the prompt first shows (its plate is laid
-- out with room for it), and again as it changes. Written only then.
function WorldPrompt.SetGun(prompt: ProximityPrompt, gun: TData.TGun)
	local current = guns[prompt]
	if not current then
		guns[prompt] = source(gun)
	elseif current() ~= gun then
		current(gun)
	end
end

-- What reads where the middle of `prompt`'s thing is now (TPlacement's Centre), by what the prompt sits on: decided
-- once, as a prompt's parent does not change while it shows. It reads nil with nowhere to be.
local function middleGetter(prompt: ProximityPrompt, centre: Vector3?): () -> Vector3?
	local offset = centre or Vector3.zero
	local host = prompt.Parent
	local hostPart = if host and host:IsA("Attachment") then host.Parent else host
	-- The part `centre` is given in, when it is.
	local centrePart: BasePart? = if centre and hostPart and hostPart:IsA("BasePart") then hostPart else nil
	return if centrePart
		then function()
			return centrePart.CFrame * offset
		end
		elseif host and host:IsA("Attachment") then function()
			return host.WorldPosition
		end
		elseif host and host:IsA("BasePart") then function()
			return host.Position
		end
		elseif host and host:IsA("Model") then function()
			return host:GetPivot() * offset
		end
		else function()
			return nil
		end
end

-- Where the middle of `prompt`'s thing is now.
function WorldPrompt.MiddleOf(prompt: ProximityPrompt, placement: TPlacement?): Vector3?
	return middleGetter(prompt, if placement then placement.Centre else nil)()
end

-- Draws `prompt`'s plate under its thing by `placement` (nil: under the prompt's own point), with `picture` (an EIcons
-- name) if it gives one. Yields while it measures the words. Returns the function that takes it down. It is a
-- ScreenGui placed under the thing each frame, not a BillboardGui: always-on-top billboards are drawn nearest last, so a
-- player's head tag in front of the prompt's part covered it, and a ScreenGui is drawn over every billboard.
function WorldPrompt.Show(prompt: ProximityPrompt, picture: string?, placement: TPlacement?): () -> ()
	local subLead = if placement then placement.SubLead else nil
	local wordsWidth = math.max(
		WorldPrompt.Measure(prompt.ActionText, prompt.ObjectText, subLead ~= nil),
		if placement then placement.MinWords or 0 else 0
	)
	local priceRoom = if placement then placement.PriceRoom else nil
	local price = if priceRoom then prices[prompt] else nil
	if priceRoom and not price then
		price = source(nil :: TPrice?)
		prices[prompt] = price
	end
	local gun = guns[prompt]
	local around = if placement then placement.Around else 0
	local centre = if placement then placement.Centre else nil
	-- The plate's half size in design px, for keeping it inside the screen.
	local half = Vector2.new(
		Layout.WORDS_LEFT
			+ wordsWidth
			+ Layout.WORDS_RIGHT
			+ pictureRoomOf(picture ~= nil, gun ~= nil)
			+ (priceRoom or 0),
		Layout.HEIGHT
	) / 2
	local now = source(UiClock.Now())
	local stir = UiClock.Motion(now)
	local tl = WorldPrompt.Timeline(now, stir)
	-- Its words as the prompt says them now, and when they last changed.
	local title = source(prompt.ActionText)
	local sub = source(prompt.ObjectText)
	local changedAt = source(-math.huge)
	local refusal = source(nil :: string?)
	local refusalWidth = source(0)
	local function refuse(word: string)
		refusal(word)
		refusalWidth(refusalWidths[word] or 0)
		tl.Refuse(UiClock.Now())
		if refusalWidths[word] then return end
		-- Its first time it is still to be measured, a frame or so away.
		task.spawn(function()
			local width = WorldPrompt.Measure("", word)
			refusalWidths[word] = width
			if refusal() == word then refusalWidth(width) end
		end)
	end
	refusers[prompt] = refuse
	local scale = source(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y))
	local at = source(UDim2.fromScale(0.5, 0.5))
	local isOnScreen = source(false)
	-- Roblox shows a prompt by the character's distance; the plate is only kept off a camera off somewhere else (a
	-- scene). The player's own zoom is never that: at 3 times the prompt's reach, a camera zoomed out from a 6.5-stud
	-- prompt drew nothing (the upgrade pod, 2026-12-11).
	local maxDistance = prompt.MaxActivationDistance
		+ math.max(prompt.MaxActivationDistance * 2, Players.LocalPlayer.CameraMaxZoomDistance)

	local middleOf = middleGetter(prompt, centre)

	local gui: ScreenGui
	local unmount = vide.root(function()
		local plate = WorldPrompt.Plate({
			Title = title,
			Sub = sub,
			SubLead = subLead,
			ChangedAt = changedAt,
			Price = price,
			PriceLead = if placement then placement.PriceLead else nil,
			PriceRoom = priceRoom,
			Refusal = refusal,
			RefusalWidth = refusalWidth,
			Key = prompt.KeyboardKeyCode,
			PadKey = prompt.GamepadKeyCode,
			Picture = picture,
			Gun = gun,
			WordsWidth = wordsWidth,
			-- A finger or the mouse on the plate, which Roblox's own prompt UI would have taken.
			Hold = function(isHeld: boolean)
				if isHeld then
					prompt:InputHoldBegin()
				else
					prompt:InputHoldEnd()
				end
			end,
		}, tl)
		plate.Position = UDim2.fromScale(0.5, 0.5)
		gui = create("ScreenGui")({
			Name = `WorldPrompt{prompt.Name}`,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			-- Placed in viewport px (WorldToViewportPoint), so the gui covers the whole viewport.
			ScreenInsets = Enum.ScreenInsets.None,
			-- Off while its thing is off the screen: an enabled ScreenGui is walked for every touch and laid out on a
			-- write, whatever it shows.
			Enabled = isOnScreen,
			create("Frame")({
				Name = "Root",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = at,
				Size = UDim2.fromOffset(1, 1),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = scale }),
				plate,
			}),
		})
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end)
	tl.Arrive(UiClock.Now())

	-- After the camera's own step, through the camera the frame is drawn with. It also keeps the clock running for the
	-- sheen now and then, and ticks the hold.
	local ticks = 0
	renderSteps += 1
	local stepName = `WorldPrompt{renderSteps}`
	local function step()
		local camera = Workspace.CurrentCamera
		local middle = middleOf()
		if not middle then
			isOnScreen(false)
			return
		end
		-- Under the thing's drawn foot, whatever the camera, and inside the screen. Only the thing's middle behind the
		-- camera hides it; a foot behind it (looking up at the thing from beside it) puts the plate at the screen's foot.
		local shown = camera:WorldToViewportPoint(middle)
		local isDrawn = shown.Z > 0 and (camera.CFrame.Position - middle).Magnitude <= maxDistance
		isOnScreen(isDrawn)
		if isDrawn then
			local foot = camera:WorldToViewportPoint(middle - Vector3.yAxis * around)
			local size = scale()
			local view = camera.ViewportSize
			-- The plate's middle stays this far from each edge, so all of it is inside the screen.
			local open = openOf(tl, UiClock.Now(), refusalWidth() - wordsWidth) / 2
			local rim = (half + Vector2.new(open, 0) + Vector2.one * Layout.EDGE) * size
			local isFootAhead = foot.Z > 0
			local x = math.clamp(if isFootAhead then foot.X else shown.X, rim.X, math.max(view.X - rim.X, rim.X))
			local y = math.clamp(
				if isFootAhead then foot.Y + (Layout.UNDER_GAP + half.Y) * size else view.Y,
				rim.Y,
				math.max(view.Y - rim.Y, rim.Y)
			)
			at(UDim2.fromOffset(math.round(x), math.round(y)))
		end

		local t = UiClock.Now()
		local sheenAt = sheenStartOf(tl, t)
		if t < sheenAt + Timing.SHEEN then stir(sheenAt + Timing.SHEEN) end
		if not isCharging(tl, t) then return end
		local tick = math.floor(WorldPrompt.Fill(tl, t) * Timing.TICKS)
		if tick <= ticks then return end
		ticks = tick
		if tick < Timing.TICKS then uiSounds.Count(tick - 1, Timing.TICKS, 2) end
	end
	RunService:BindToRenderStep(stepName, Enum.RenderPriority.Camera.Value + 2, frameLabel("WorldPrompt", step))

	local holdBegan = prompt.PromptButtonHoldBegan:Connect(function()
		if prompt.HoldDuration <= 0 then return end
		ticks = 0
		tl.Hold(UiClock.Now(), prompt.HoldDuration)
	end)
	local holdEnded = prompt.PromptButtonHoldEnded:Connect(function()
		tl.Release(UiClock.Now())
	end)
	local function retext()
		if title() == prompt.ActionText and sub() == prompt.ObjectText then return end
		local t = UiClock.Now()
		title(prompt.ActionText)
		sub(prompt.ObjectText)
		changedAt(t)
		stir(t + 0.6)
	end
	local actionChanged = prompt:GetPropertyChangedSignal("ActionText"):Connect(retext)
	local objectChanged = prompt:GetPropertyChangedSignal("ObjectText"):Connect(retext)
	local triggered = prompt.Triggered:Connect(function()
		-- Once whoever answers the press has: they may refuse it, before or after this listener.
		task.defer(function()
			local t = UiClock.Now()
			if tl.RefusedAt() >= t then return end
			tl.Trigger(t)
			-- It has no button, so it plays the click a button's press makes.
			if prompt.HoldDuration > 0 then SoundsCore.PlayClick() end
		end)
	end)

	local stopResize = Theme.OnScreenChanged(function()
		scale(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y))
	end)

	local isHidden = false
	return function()
		if isHidden then return end
		isHidden = true
		if refusers[prompt] == refuse then refusers[prompt] = nil end
		tl.Leave(UiClock.Now())
		stopResize()
		holdBegan:Disconnect()
		holdEnded:Disconnect()
		triggered:Disconnect()
		actionChanged:Disconnect()
		objectChanged:Disconnect()
		task.delay(Timing.OUT + 0.05, function()
			RunService:UnbindFromRenderStep(stepName)
			gui:Destroy()
			unmount()
		end)
	end
end

return WorldPrompt
