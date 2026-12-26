--!nonstrict
-- The potions taken, told on one card over the Gold counter: each one's bottle slams down, its stopper flies off, it is
-- drunk in gulps, and its drops fly into what it gives; then the empty bottle is tossed away and the next one slams in, the
-- best one last. A bottle drunk in the world a moment ago (the trader's) lands with its drink in and gives at once: what
-- the body has just done is not done again.
--
-- UI/BurstCard's pieces and gesture, on its owner's clock (MutationController): one set of them, turned to each potion.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local BottlePlaces = require(script.Parent.BottlePlaces)

local create = vide.create
local derive = vide.derive
local Progress = Motion.Progress
local WHITE = Color3.new(1, 1, 1)

export type TDrunk = { Recipe: number, Rarity: number }
-- What is told at once: the potions, how long they last (source words) and whether they were drunk in the world already.
export type TTold = { List: { TDrunk }, Lasts: string, IsFromHand: boolean }

-- One potion's turn, its times in seconds from the card's coming, its places in px of the card.
type TStep = {
	Icon: string?,
	Rarity: number,
	Look: any,
	Name: string,
	Kind: string,
	Width: number,
	Come: number,
	Strike: number,
	-- Its drinking, never (math.huge) when the body has done it.
	Open: number,
	Drink: number,
	Drained: number,
	-- Struck with all its rarity has, as its last drop lands.
	Power: number,
	-- Tossed away for the next one: left empty.
	IsTossed: boolean,
	Colors: { Color3 },
	Lines: { TLine },
}
type TLine = {
	Icon: string,
	Text: string,
	Size: number,
	Room: number,
	Spot: Vector2,
	Color: Color3,
	Launch: number,
	Land: number,
}
export type TPlan = { Steps: { TStep }, LeaveAt: number }

export type TSpec = {
	Clock: () -> number,
	-- When the card came, what it tells and how many seconds after it came it leaves.
	At: () -> number,
	Plan: () -> TPlan,
	LeaveAt: () -> number,
	-- Px its foot stands over the screen's bottom.
	Bottom: () -> number,
}

-- In px at 1080.
local Layout = table.freeze({
	HEIGHT = 158,
	LEAST = 470,
	PICTURE = 214,
	PICTURE_AT = Vector2.new(98, 66),
	WORDS_X = 214,
	WORDS_RIGHT = 28,
	NAME_Y = 46,
	NAME = 44,
	-- The widest a name is drawn.
	NAME_ROOM = 640,
	-- What it gives: one under another, or in two columns for more than two.
	LINE_Y = 89,
	LINE_STEP = 39,
	LINE_ICON = 40,
	LINE_GAP = 8,
	COLUMN_GAP = 22,
	-- A longer language's line is drawn smaller past this, down to TEXT_LEAST.
	LINE_ROOM = 380,
	TEXT_LEAST = 18,
	-- The room round the card in the group that fades it: its rays, its stopper's flight and the tossed bottle.
	ROOM = 280,
	WASH = 460,
})

local Timing = table.freeze({
	FALL = BurstCard.Timing.FALL,
	-- From the strike: the stopper off, the first gulp; a gulp's length and how many.
	OPEN = 0.23,
	DRINK = 0.33,
	GULP = 0.145,
	GULPS = 3,
	-- A drop's way into what it gives, and the light after the last.
	FLIGHT = 0.45,
	POWER = 0.04,
	-- How long it stays from there: before the next one, the last of several, and one alone.
	NEXT = 0.7,
	LAST = 1.8,
	ALONE = 2.6,
	-- It strains before it opens; the stopper's flight; the bottle's white before the light, and out of it.
	STRAIN = 0.14,
	STOPPER = 0.85,
	WHITEN = 0.12,
	WHITE = 0.42,
	TOSS = 0.38,
	UNROLL = 0.24,
	LINE = 0.24,
	-- From its landing until nothing of a line moves: past its picture's pop, the longest of it.
	SETTLED = 13 * BurstCard.Timing.POP,
})

local MOST_LINES = 4
local MOST_DROPS = 36
local LINE_DROPS = 12
local FIZZ = 16

local PotionCard = {}

-- Seconds it takes to leave.
PotionCard.LEAVE = 0.3

-- The drops' and the fizz's throws, the same every time: a picture, not a roll.
type TDropThrow = { Out: Vector2, Bow: number, Size: number, Pale: number, IsWhite: boolean, From: number, To: Vector2 }
type TFizzThrow = { Way: Vector2, Size: number, Seconds: number, IsWhite: boolean }
local DROPS: { TDropThrow } = table.create(MOST_DROPS)
local FIZZES: { TFizzThrow } = table.create(FIZZ)
do
	local random = Random.new(31)
	for index = 1, MOST_DROPS do
		local angle = math.rad(random:NextNumber(-62, 62))
		local out = Vector2.new(math.sin(angle), -math.cos(angle)) * random:NextNumber(46, 118)
		DROPS[index] = {
			Out = out,
			Bow = (if out.X > 0 then -1 else 1) * random:NextNumber(0.12, 0.3),
			Size = random:NextInteger(9, 17),
			Pale = random:NextNumber(0, 0.25),
			IsWhite = index % 5 == 0,
			From = random:NextNumber(-7, 7),
			To = Vector2.new(random:NextNumber(-8, 8), random:NextNumber(-8, 8)),
		}
	end
	for index = 1, FIZZ do
		local angle = math.rad(random:NextNumber(-50, 50))
		FIZZES[index] = {
			Way = Vector2.new(math.sin(angle), -math.cos(angle)) * random:NextNumber(260, 620),
			Size = random:NextInteger(7, 14),
			Seconds = random:NextNumber(0.42, 0.68),
			IsWhite = index % 4 == 0,
		}
	end
end

local iconPop = BurstCard.Pop(0.5, 1.28)
local CENTRE = Vector2.new(0.5, 0.5)

-- What stands while nothing has been told yet.
PotionCard.NOTHING = table.freeze({
	LeaveAt = 0,
	Steps = {
		{
			Icon = nil,
			Rarity = 1,
			Look = Theme.Rarities.Common,
			Name = "",
			Kind = "",
			Width = Layout.LEAST,
			Come = 0,
			Strike = math.huge,
			Open = math.huge,
			Drink = math.huge,
			Drained = math.huge,
			Power = math.huge,
			IsTossed = false,
			Colors = { WHITE, WHITE },
			Lines = {},
		},
	},
}) :: TPlan

-- The lines of what a potion gives, placed, and the px they end at.
local function linesOf(drunk: TDrunk, scale: number): ({ TLine }, number)
	local potion = DataCore.Potions.ById[drunk.Recipe]
	local effects = PotionsCore.Effects(potion, drunk.Rarity)
	-- Each in its own shard's colour.
	local colors = {}
	for _, shardId in potion.Shards do
		local shard = DataCore.Shards.ById[shardId]
		for _ in shard.Upgrades do
			table.insert(colors, shard.Color)
		end
	end

	local across = if #effects > 2 then 2 else 1
	local lines, widths = table.create(#effects), { 0, 0 }
	for index, effect in effects do
		local text = PotionsCore.Describe(effect, Translate.T)
		local size = Sentence.Size(text, Layout.LINE_ROOM, 1, Layout.TEXT_LEAST, scale)
		-- One line whatever it stands beside; the measure is at the sentence's own size.
		local room = math.min(math.ceil(Sentence.Width(text, 1e4, scale, 1e4) * size / Sentence.SIZE), Layout.LINE_ROOM)
		local column = (index - 1) % across + 1
		widths[column] = math.max(widths[column], Layout.LINE_ICON + Layout.LINE_GAP + room)
		lines[index] = {
			Icon = DataCore.Upgrades.ById[effect.Upgrade].Icon,
			Text = text,
			Size = size,
			Room = room,
			Spot = Vector2.zero,
			Color = colors[index],
			Launch = 0,
			Land = 0,
		}
	end
	for index, line in lines do
		local column = (index - 1) % across + 1
		local left = Layout.WORDS_X + (if column == 2 then widths[1] + Layout.COLUMN_GAP else 0)
		local row = (index - 1) // across
		line.Spot = Vector2.new(left + Layout.LINE_ICON / 2, Layout.LINE_Y + Layout.LINE_STEP * row)
	end

	return lines, Layout.WORDS_X + widths[1] + (if across == 2 then Layout.COLUMN_GAP + widths[2] else 0)
end

-- A card's header: the rarity, and which potion of how many or how long it lasts.
local function headerOf(step: () -> TStep): BurstCard.THeader
	return {
		Text = function(): string
			return step().Look.Text
		end,
		Kind = function(): string
			return step().Kind
		end,
		Accent = function(): Color3
			return step().Look.Accent
		end,
		IsInk = function(): boolean
			return step().Look.IsInk
		end,
	}
end

-- Every moment of telling `told`, the rarest last, on a screen drawn at `scale`; nil when no potion of it is known.
function PotionCard.Plan(told: TTold, scale: number): TPlan?
	local list = {}
	for _, drunk in told.List do
		if DataCore.Potions.ById[drunk.Recipe] then table.insert(list, drunk) end
	end
	if #list == 0 then return nil end
	table.sort(list, function(a, b)
		return a.Rarity < b.Rarity
	end)

	local steps = table.create(#list)
	local come = 0
	for index, drunk in list do
		local potion = DataCore.Potions.ById[drunk.Recipe]
		local lines, right = linesOf(drunk, scale)
		local strike = come + Timing.FALL
		local drink = strike + Timing.DRINK
		local last = if told.IsFromHand then 0 else drink + Timing.GULPS * Timing.GULP
		for number, line in lines do
			-- Out of the bottle as it lands, or a gulp's share at a time.
			local gulp = (number - 1) * Timing.GULPS // #lines
			line.Launch = if told.IsFromHand then strike + 0.03 + 0.04 * (number - 1) else drink + gulp * Timing.GULP
			line.Land = line.Launch + Timing.FLIGHT + 0.05 * ((number - 1) % 2)
			last = math.max(last, line.Land)
		end
		local step: TStep = {
			Icon = potion.Icon,
			Rarity = drunk.Rarity,
			Look = Theme.RaritiesByNumber[drunk.Rarity] or Theme.Rarities.Common,
			Name = string.upper(potion.Name),
			Kind = if #list == 1
				then told.Lasts
				else Translate.F("POTION {number} / {count}", { number = index, count = #list }),
			Width = 0,
			Come = come,
			Strike = strike,
			Open = if told.IsFromHand then math.huge else strike + Timing.OPEN,
			Drink = if told.IsFromHand then math.huge else drink,
			Drained = if told.IsFromHand then math.huge else drink + Timing.GULPS * Timing.GULP,
			Power = last + Timing.POWER,
			IsTossed = index < #list and not told.IsFromHand,
			Colors = { DataCore.Shards.ById[potion.Shards[1]].Color, DataCore.Shards.ById[potion.Shards[2]].Color },
			Lines = lines,
		}
		local header = BurstCard.HeaderWidth(headerOf(function()
			return step
		end))
		local name = math.min(TextFit.Width(Translate.T(step.Name), Layout.NAME), Layout.NAME_ROOM)
		local width = math.max(right, Layout.WORDS_X + math.max(name, header)) + Layout.WORDS_RIGHT
		-- Even, so its middle is a whole px and it never shivers as it widens.
		step.Width = math.max(2 * math.ceil(width / 2), Layout.LEAST)
		steps[index] = step
		come = step.Power + Timing.NEXT
	end

	local stay = if #list == 1 then Timing.ALONE else Timing.LAST
	return { Steps = steps, LeaveAt = steps[#steps].Power + stay }
end

local function playToss()
	uiSounds.Play("Throw", -5)
end

-- Adds what `plan` sounds like, told from `at` on its owner's clock, to `score`. The stopper and the gulps are the
-- trader's own bottles': the same thing happening.
function PotionCard.AddSounds(score: uiSounds.TScore, plan: TPlan, at: number)
	for index, step in plan.Steps do
		score.Add(at + step.Strike, function()
			uiSounds.Play("Deal")
		end)
		score.Add(at + step.Power, function()
			uiSounds.Reward(step.Rarity, -2)
		end)
		-- The last one tossed.
		if index > 1 then score.Add(at + step.Come, playToss) end
		if step.Open == math.huge then continue end
		-- A little higher at each potion.
		score.Add(at + step.Open, function()
			SoundsCore.PlayUINamed("Stall", "DrinkPop", 0.95 + 0.07 * index, 0.89)
		end)
		for gulp = 1, Timing.GULPS do
			score.Add(at + step.Drink + (gulp - 1) * Timing.GULP, function()
				SoundsCore.PlayUINamed("Stall", `DrinkGulp{gulp}`, 0.95 + 0.06 * index)
			end)
		end
	end
end

-- Draws every picture `told` is told with in `holder`, too faint and small to see, for as long as they are kept: the engine
-- has a picture ready only while something on the screen draws it (fetched ahead and let go, or held by a hidden label, the
-- opened bottle was missing for its first 0.4 s: measured in Studio, 2026-12-26).
function PotionCard.Hold(told: TTold, holder: Instance): { ImageLabel }
	local seen, labels = {}, {}
	local function add(name: string)
		local picture = Icons.Pictures[name]
		if not picture or seen[picture.Image] then return end
		seen[picture.Image] = true
		local label = Instance.new("ImageLabel")
		-- Over a px whatever the HUD's scale: under one it may not be drawn at all.
		label.Size = UDim2.fromOffset(4, 4)
		label.BackgroundTransparency = 1
		label.ImageTransparency = 0.99
		label.Image = picture.Image
		label.Parent = holder
		table.insert(labels, label)
	end
	for _, drunk in told.List do
		local potion = DataCore.Potions.ById[drunk.Recipe]
		if not potion then continue end
		for _, name in { "", "Silhouette", "Open", "Empty", "Stopper" } do
			add(potion.Icon .. name)
		end
		for _, effect in PotionsCore.Effects(potion, drunk.Rarity) do
			add(DataCore.Upgrades.ById[effect.Upgrade].Icon)
		end
	end

	return labels
end

-- Whether every picture held is ready to be drawn.
function PotionCard.IsReady(labels: { ImageLabel }): boolean
	for _, label in labels do
		if not label.IsLoaded then return false end
	end
	return true
end

function PotionCard.LetGo(labels: { ImageLabel })
	for _, label in labels do
		label:Destroy()
	end
	table.clear(labels)
end

-- How full a step's bottle is at `now`, 1 to 0, a gulp at a time.
local function levelOf(step: TStep, now: number): number
	local gone = (now - step.Drink) / Timing.GULP
	if gone <= 0 then return 1 end
	if gone >= Timing.GULPS then return 0 end
	local gulp = math.floor(gone)
	local part = math.min((gone - gulp) / 0.75, 1)
	return 1 - (gulp + part * part * (3 - 2 * part)) / Timing.GULPS
end

-- 1 as each gulp starts, falling to 0.
local function gulpOf(step: TStep, now: number): number
	local gone = (now - step.Drink) / Timing.GULP
	if gone < 0 or gone >= Timing.GULPS then return 0 end
	return (1 - gone % 1) ^ 2
end

-- Where its opened pictures have their pieces; nil before anything is told.
local function placesOf(step: TStep): BottlePlaces.TPlaces?
	return if step.Icon then BottlePlaces[step.Icon] else nil
end

local function mouthOf(step: TStep): Vector2
	local place = placesOf(step)
	if not place or step.Open == math.huge then return Layout.PICTURE_AT end
	return Layout.PICTURE_AT + (place.Mouth - CENTRE) * Layout.PICTURE
end

-- One of a step's opened pictures, filling the bottle's frame.
local function piece(step: () -> TStep, name: string, zIndex: number, props: { [any]: any }): ImageLabel
	return Components.Picture(function(): string?
		local icon = step().Icon
		return if icon then icon .. name else nil
	end, {
		Name = name,
		AnchorPoint = CENTRE,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = zIndex,
		props,
	})
end

-- Shows a picture only under the drink's surface, which tilts as it sloshes.
local function surface(step: () -> TStep, clock: () -> number): UIGradient
	-- Apart from the gradient that reads it: a sequence is made only while it goes down.
	local level = derive(function(): number
		return levelOf(step(), clock())
	end)

	return create("UIGradient")({
		Rotation = derive(function(): number
			local current, now = step(), clock()
			local since = now - current.Strike
			if since < 0 or now >= current.Drained then return 90 end
			local landed = 13 * math.exp(-3.2 * since) * math.sin(since * 17)
			return 90 + landed + 9 * gulpOf(current, now) * math.sin((now - current.Drink) * 22)
		end),
		Transparency = function(): NumberSequence
			local place = placesOf(step())
			if not place then return NumberSequence.new(0) end
			local y = math.clamp(place.Foot + (place.Top - place.Foot) * level(), 0.01, 0.99)
			return NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(y - 0.002, 1),
				NumberSequenceKeypoint.new(y, 0),
				NumberSequenceKeypoint.new(1, 0),
			})
		end,
	})
end

-- The bottle, filling its frame: its own icon until it is opened, then the open one with its drink over empty glass; struck
-- by the light, it stands whole again unless it is to be tossed.
local function bottle(step: () -> TStep, clock: () -> number, fade: () -> number): Frame
	local isOpen = derive(function(): boolean
		local current, now = step(), clock()
		return now >= current.Open and (current.IsTossed or now < current.Power)
	end)
	local isWet = derive(function(): boolean
		return isOpen() and clock() < step().Drained
	end)
	local flown = derive(function(): number
		return Progress(clock(), step().Open, Timing.STOPPER)
	end)

	-- A frame of its own: the picture's own scale (BurstCard) is on the one it fills, and the engine takes one a frame.
	return create("Frame")({
		Name = "Bottle",
		AnchorPoint = CENTRE,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = derive(function(): number
				local current, now = step(), clock()
				if now < current.Open then
					local strain = Progress(now, current.Open - Timing.STRAIN, Timing.STRAIN)
					return 1 - 0.09 * strain * strain
				end
				return 1 + 0.13 * BurstCard.Struck(now, current.Open, 0.24) - 0.07 * gulpOf(current, now)
			end),
		}),
		create("Frame")({
			Name = "Shut",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return not isOpen()
			end,
			BurstCard.Icon(function(): string?
				return step().Icon
			end, fade),
		}),
		piece(step, "Empty", 1, { Visible = isOpen }),
		piece(step, "Open", 2, { Visible = isWet, surface(step, clock) }),
		-- Thrown up and out, spinning, falling again, gone before it lands.
		piece(step, "Stopper", 5, {
			Visible = function()
				return flown() > 0 and flown() < 1
			end,
			Position = function()
				local place = placesOf(step())
				local from = if place then place.Stopper else CENTRE
				local t = flown() * Timing.STOPPER
				return UDim2.fromScale(from.X - 1.05 * t, from.Y - 2.9 * t + 3.4 * t * t)
			end,
			Rotation = function()
				return -527 * flown()
			end,
			ImageTransparency = function()
				return Progress(flown(), 0.72, 0.28)
			end,
		}),
		piece(step, "Silhouette", 6, {
			ImageTransparency = derive(function(): number
				local current, now = step(), clock()
				local landed = 0.95 * BurstCard.Struck(now, current.Strike, 0.26)
				if current.IsTossed then return 1 - (if now < current.Open then landed else 0) end
				if now >= current.Power then return 1 - BurstCard.Struck(now, current.Power, Timing.WHITE) end
				local rising = Progress(now, current.Power - Timing.WHITEN, Timing.WHITEN)
				return 1 - math.max(rising * rising, if now < current.Open then landed else 0)
			end),
		}),
	})
end

-- The last bottle, thrown over the shoulder as the next one falls.
local function tossed(step: () -> TStep?, clock: () -> number): Frame
	local gone = derive(function(): number
		local current = step()
		return if current then Progress(clock(), current.Power + Timing.NEXT, Timing.TOSS) else 0
	end)

	return create("Frame")({
		Name = "Tossed",
		AnchorPoint = CENTRE,
		Position = function()
			local t = gone()
			local at = Layout.PICTURE_AT
			return UDim2.fromOffset(math.round(at.X - 330 * t), math.round(at.Y - 300 * t + 330 * t * t))
		end,
		Size = UDim2.fromOffset(Layout.PICTURE, Layout.PICTURE),
		Rotation = function()
			return -300 * gone()
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return gone() > 0 and gone() < 1
		end,
		ZIndex = 7,
		create("UIScale")({
			Scale = function()
				return 1 - 0.55 * gone()
			end,
		}),
		Components.Picture(function(): string?
			local current = step()
			if not current or not current.Icon then return nil end
			return if current.IsTossed then `{current.Icon}Empty` else current.Icon
		end, {
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			ImageTransparency = function()
				return Progress(gone(), 0.75, 0.25)
			end,
		}),
	})
end

-- The fizz as the stopper goes: up out of the mouth, falling back, shrinking away.
local function fizz(step: () -> TStep, clock: () -> number, index: number): Frame
	local throw = FIZZES[index]
	local life = derive(function(): number
		return Progress(clock(), step().Open, throw.Seconds)
	end)

	return create("Frame")({
		Name = "Fizz",
		AnchorPoint = CENTRE,
		BorderSizePixel = 0,
		BackgroundColor3 = function()
			return (if throw.IsWhite then WHITE else step().Colors[index % 2 + 1]):Lerp(WHITE, 0.15)
		end,
		Visible = function()
			return life() > 0 and life() < 1
		end,
		Position = function()
			local t = life() * throw.Seconds
			local drag = (1 - math.exp(-4 * t)) / 4
			local from = mouthOf(step())
			return UDim2.fromOffset(
				math.round(from.X + throw.Way.X * drag),
				math.round(from.Y + throw.Way.Y * drag + 480 * t * t)
			)
		end,
		Size = function()
			local side = math.max(3, math.round(throw.Size * (1 - life() ^ 3)))
			return UDim2.fromOffset(side, side)
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
	})
end

-- One drop of what it gives: thrown out of the mouth, hanging, then pulled into its line faster and faster.
local HANG = 0.36
local HANG_DRAG = 1 - math.exp(-4.5)
local function drop(step: () -> TStep, clock: () -> number, index: number): Frame
	local throw = DROPS[index]
	-- The line it flies to: each of them an even share of the drops, LINE_DROPS at the most.
	local function lineOf(current: TStep): (TLine?, number)
		local share = math.min(LINE_DROPS, MOST_DROPS // math.max(#current.Lines, 1))
		return current.Lines[(index - 1) // share + 1], (index - 1) % share
	end
	local life = derive(function(): number
		local line, order = lineOf(step())
		if not line then return 0 end
		local late = 0.022 * order
		return Progress(clock(), line.Launch + late, line.Land - line.Launch - 0.35 * late)
	end)
	local color = derive(function(): Color3
		local line = lineOf(step())
		if not line or throw.IsWhite then return WHITE end
		return line.Color:Lerp(WHITE, throw.Pale)
	end)

	return create("Frame")({
		Name = "Drop",
		AnchorPoint = CENTRE,
		BorderSizePixel = 0,
		Visible = function()
			return life() > 0 and life() < 1
		end,
		Position = function()
			local t = life()
			local current = step()
			local line = lineOf(current)
			if t <= 0 or t >= 1 or not line then return UDim2.new() end
			local from = mouthOf(current) + Vector2.new(throw.From, 0)
			local at
			if t < HANG then
				at = from + throw.Out * ((1 - math.exp(-4.5 * t / HANG)) / HANG_DRAG)
			else
				local hang, to = from + throw.Out, line.Spot + throw.To
				local way = to - hang
				local dist = way.Magnitude
				local along = way / dist
				local s = (t - HANG) / (1 - HANG)
				at = Motion.Curve(
					hang,
					hang + throw.Out.Unit * math.min(110, 0.3 * dist),
					to - along * (0.35 * dist) + Vector2.new(-along.Y, along.X) * (throw.Bow * dist),
					to,
					s * s * (0.6 + 0.4 * s)
				)
			end
			return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
		end,
		Size = function()
			local t = life()
			local grown = Motion.OutBack(math.min(t / 0.14, 1)) * (1 - 0.55 * math.clamp((t - 0.7) / 0.3, 0, 1))
			local side = math.max(3, math.round(throw.Size * grown))
			return UDim2.fromOffset(side, side)
		end,
		BackgroundColor3 = function()
			return color():Lerp(WHITE, 0.75 * life() ^ 4)
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIStroke")({
			Color = function()
				return color():Lerp(Color3.new(), 0.55)
			end,
			Thickness = 1.5,
			Transparency = 0.25,
		}),
	})
end

-- What it gives, line `index`: its picture lands under a flare of the drink, its sentence slides out of it.
local function effectLine(step: () -> TStep, clock: () -> number, index: number): { Instance }
	local line = derive(function(): TLine?
		return step().Lines[index]
	end)
	-- Seconds since it landed, still once it has settled: it stays far longer than it comes in.
	local since = derive(function(): number
		local current = line()
		return if current then math.clamp(clock() - current.Land, -1, Timing.SETTLED) else -1
	end)
	local isIn = derive(function(): boolean
		return since() >= 0
	end)
	local function place(x: number): UDim2
		local current = line()
		local spot = if current then current.Spot else Vector2.zero
		return UDim2.fromOffset(spot.X + x, spot.Y)
	end
	local flare = derive(function(): number
		return BurstCard.Struck(since(), 0, 0.4)
	end)
	local slid = derive(function(): number
		return Progress(since(), 0, Timing.LINE)
	end)
	local glow = Icons.ShowcaseCells.Glow

	return {
		create("ImageLabel")({
			Name = "Flare",
			AnchorPoint = CENTRE,
			Position = function()
				return place(0)
			end,
			Size = UDim2.fromOffset(2.6 * Layout.LINE_ICON, 2.6 * Layout.LINE_ICON),
			BackgroundTransparency = 1,
			Image = Icons.SHOWCASE,
			ImageRectOffset = glow.Offset,
			ImageRectSize = glow.Size,
			ImageColor3 = function()
				local current = line()
				return if current then current.Color:Lerp(WHITE, 0.3) else WHITE
			end,
			ImageTransparency = function()
				return 1 - 0.9 * flare()
			end,
			ZIndex = 7,
		}),
		create("Frame")({
			Name = "Effect",
			AnchorPoint = CENTRE,
			Position = function()
				return place(0)
			end,
			Size = UDim2.fromOffset(Layout.LINE_ICON, Layout.LINE_ICON),
			BackgroundTransparency = 1,
			Visible = isIn,
			ZIndex = 8,
			create("UIScale")({
				Scale = derive(function(): number
					return iconPop(math.max(since(), 0))
				end),
			}),
			Components.Picture(function(): string?
				local current = line()
				return if current then current.Icon else nil
			end, {
				AnchorPoint = CENTRE,
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.LINE_ICON),
			}),
		}),
		create("TextLabel")({
			Name = "Line",
			Sentence.Props,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return place(Layout.LINE_ICON / 2 + Layout.LINE_GAP - math.round(26 * (1 - Motion.Decelerate(slid()))))
			end,
			Size = function()
				local current = line()
				-- A few px over its measure: never cut or wrapped by a rounding.
				return UDim2.fromOffset(if current then current.Room + 12 else 0, Layout.LINE_ICON)
			end,
			TextWrapped = false,
			TextSize = function()
				local current = line()
				return if current then current.Size else Sentence.SIZE
			end,
			TextTransparency = function()
				return 1 - math.min(2 * slid(), 1)
			end,
			Text = function(): string
				local current = line()
				return if current then Sentence.Rich(current.Text) else ""
			end,
			ZIndex = 8,
		}),
	}
end

local function rangeOf(count: number, make: (number) -> any): { any }
	local made = table.create(count)
	for index = 1, count do
		made[index] = make(index)
	end
	return made
end

function PotionCard.Build(spec: TSpec): Frame
	-- Seconds since it came, still once it has gone (its owner's clock runs for its chip too).
	local clock = derive(function(): number
		return math.clamp(spec.Clock() - spec.At(), 0, spec.LeaveAt() + PotionCard.LEAVE)
	end)
	local leaving = derive(function(): number
		return Progress(clock(), spec.LeaveAt(), PotionCard.LEAVE)
	end)
	local isUp = derive(function(): boolean
		return clock() > 0 and leaving() < 1
	end)
	-- Whose bottle it is, from its coming; and whose card, from its strike.
	local function lastOf(moment: "Come" | "Strike"): () -> number
		return derive(function(): number
			local now, last = clock(), 1
			for index, step in spec.Plan().Steps do
				if now >= step[moment] then last = index end
			end
			return last
		end)
	end
	local bottleTurn, cardTurn = lastOf("Come"), lastOf("Strike")
	-- The plan may have changed under a turn worked out before it (vide.batch).
	local function stepOf(turn: () -> number): () -> TStep
		return derive(function(): TStep
			local steps = spec.Plan().Steps
			return steps[turn()] or steps[1]
		end)
	end
	local fallen, step = stepOf(bottleTurn), stepOf(cardTurn)

	local function burstOf(current: () -> TStep): BurstCard.TBurst
		local function isPowered(): boolean
			return clock() >= current().Power
		end
		return {
			Clock = clock,
			At = function(): number
				return current().Come
			end,
			Fall = function(): number
				return Timing.FALL
			end,
			-- Struck twice: as it lands, quietly, and as its last drop does, with all its rarity has.
			StrikeAt = derive(function(): number
				return if isPowered() then current().Power else current().Strike
			end),
			Accent = function(): Color3
				return current().Look.Accent
			end,
			Power = derive(function(): number
				return if isPowered() then current().Rarity else 1
			end),
			Picture = Layout.PICTURE,
			PictureAt = Layout.PICTURE_AT,
		}
	end
	local burst = burstOf(step)

	local isStruck = derive(function(): boolean
		return clock() >= step().Strike
	end)
	local unrolled = derive(function(): number
		return Motion.Decelerate(Progress(clock(), step().Strike, Timing.UNROLL))
	end)
	local heat = derive(function(): number
		return BurstCard.Struck(clock(), burst.StrikeAt(), BurstCard.Timing.HEAT)
	end)
	-- The card's width, turning from the last potion's to this one's; its face shoots out from behind the first bottle.
	local width = derive(function(): number
		local current = step()
		local before = spec.Plan().Steps[cardTurn() - 1]
		if not before then return current.Width end
		return 2 * math.round((before.Width + (current.Width - before.Width) * unrolled()) / 2)
	end)
	local face = derive(function(): UDim2
		local from = if cardTurn() == 1 then Layout.PICTURE_AT.X else width()
		return UDim2.fromOffset(math.round(from + (width() - from) * unrolled()), Layout.HEIGHT)
	end)
	local opened = derive(function(): number
		local at = step().Strike + BurstCard.Timing.HEADER
		return Motion.Decelerate(Progress(clock(), at, BurstCard.Timing.HEADER_SECONDS))
	end)
	local nameSlide, nameFade = BurstCard.Slid(burst, 0)

	return create("Frame")({
		Name = "Potions",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.new(0.5, 0, 1, math.round(BurstCard.Dip(burst) - spec.Bottom()))
		end,
		Size = function()
			return UDim2.fromOffset(width(), Layout.HEIGHT)
		end,
		BackgroundTransparency = 1,
		Visible = isUp,
		Components.FadeGroup("Potions", function(): number
			return 1 - leaving()
		end, {
			Position = UDim2.fromOffset(-Layout.ROOM, -Layout.ROOM),
			Size = UDim2.new(1, 2 * Layout.ROOM, 1, 2 * Layout.ROOM),
		}, {
			create("Frame")({
				Name = "Stage",
				Position = function()
					local lift = math.round(BurstCard.Timing.LIFT * Motion.Accelerate(leaving()))
					return UDim2.fromOffset(Layout.ROOM, Layout.ROOM - lift)
				end,
				Size = UDim2.new(1, -2 * Layout.ROOM, 1, -2 * Layout.ROOM),
				BackgroundTransparency = 1,
				Components.Card({
					Accent = burst.Accent,
					GlowTransparency = function()
						return 0.45 - 0.4 * heat()
					end,
					Tint = 0.16,
					Wide = true,
				}, {
					Name = "Card",
					Size = face,
					Visible = isStruck,
					ZIndex = 2,
					BurstCard.Wash(burst.Accent, Layout.WASH),
				}),
				create("Frame")({
					Name = "Words",
					Size = face,
					Visible = isStruck,
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 6,
					Lettered.Words({
						Name = "Name",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							return UDim2.fromOffset(Layout.WORDS_X + nameSlide(), Layout.NAME_Y)
						end,
						Size = Layout.NAME,
						Color = burst.Accent,
						MaxWidth = Layout.NAME_ROOM,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTransparency = nameFade,
						ZIndex = 7,
						Text = function()
							return step().Name
						end,
					}),
					rangeOf(MOST_LINES, function(index)
						return effectLine(step, clock, index)
					end),
					Components.Sheen(function(): number
						return Progress(clock(), step().Power + 0.14, BurstCard.Timing.SHEEN_SECONDS)
					end, 9, Layout.LEAST / Layout.HEIGHT),
					BurstCard.Heat(burst.Accent, heat, 10),
				}),
				BurstCard.Behind(burst),
				BurstCard.Front(burst),
				tossed(function(): TStep?
					return spec.Plan().Steps[bottleTurn() - 1]
				end, clock),
				BurstCard.Picture(burstOf(fallen), function(fade)
					return bottle(fallen, clock, fade)
				end),
				create("Frame")({
					Name = "HeaderHolder",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Visible = isStruck,
					ZIndex = 9,
					BurstCard.Header(headerOf(step), opened, Vector2.new(Layout.WORDS_X - 4, 1)),
				}),
				create("Frame")({
					Name = "Drops",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 10,
					rangeOf(FIZZ, function(index)
						return fizz(step, clock, index)
					end),
					rangeOf(MOST_DROPS, function(index)
						return drop(step, clock, index)
					end),
				}),
			}),
		}),
	})
end

return PotionCard
