--!nonstrict
-- The emote wheel, drawn from a state and a clock and nothing else: EmotesController/Wheel holds it over the match, the
-- locker shows it with its slots to fill, and tools/uimatt/EmoteWheel.story.luau films it. Its faces and where a slice's
-- picture and words stand are Assets/ui/emotes/art.py's (EmoteWheelArt); its motion is the approved mock-up's.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local EmoteButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteButton)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local EmoteWheelArt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteWheelArt)
local KeyWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.KeyWords)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette

-- One slot of the wheel. No Emote: an empty one. Not owned: it stands dark under a padlock with its goal. For sale: gold,
-- its padlock and its price its owner's to draw (the locker's).
export type TSlot = { Emote: TData.TEmote?, IsOwned: boolean, IsForSale: boolean? }

export type TSpec = {
	-- Clockwise from the top, 4 to 8 of them (EmotesCore.FREE_SLOTS to SLOTS). A new table on every change.
	Slots: () -> { TSlot },
	-- The slot pointed at, 0 for none.
	Picked: () -> number,
	-- The clock everything moves on (UiClock time): run it PICK_SECONDS after a pick changes, OPEN_SECONDS after OpenedAt
	-- and SHUT_SECONDS after LetGoAt; at rest it can stand.
	Now: () -> number,
	-- When it opened; -math.huge: it stands open, with no way in (the locker's).
	OpenedAt: () -> number,
	-- When it was let go, math.huge while it is up, and the slot played by that (0: none, all of them just leave).
	LetGoAt: () -> number,
	Played: () -> number,
	-- What stands in its middle: the mouse's dot, the pad's stick, the phone's X, or nothing.
	Hub: () -> "Dot" | "Stick" | "Close" | "None",
	-- A press on a slot, on its middle (0) or beside it inside its square (nil). None: it takes no input at all. Each
	-- slot has a button named Slot<n> for the pad's selection.
	Pressed: ((slot: number?) -> ())?,
	-- The slot pointed at lights whatever it holds (a slot to fill). Else a locked or empty one stays dark.
	LightsAll: boolean?,
	-- false: no names and no goals, each picture as big as its slice holds (a wheel drawn too small for words to be read).
	HasWords: boolean?,
}

-- The whole of it over a place's HUD: the world dark, the wheel, and under it what to do now.
export type TScreen = TSpec & {
	-- The screen's height in px: it is laid out at 1080.
	Height: () -> number,
	-- The key it is held by, on each: nil for none.
	Key: () -> Enum.KeyCode?,
	PadKey: () -> Enum.KeyCode?,
	-- Up without a key held (a tap opened it): a click or the key again picks.
	IsLatched: () -> boolean,
	-- The touch screen's hand button that opened it, drawn lit over the dark; nil for none.
	Button: () -> GuiObject?,
}

local EmoteWheel = {}

-- Its square's side, design px: scale it with a UIScale over it.
EmoteWheel.SIDE = 760
EmoteWheel.OPEN_SECONDS = 0.8
EmoteWheel.PICK_SECONDS = 0.5
EmoteWheel.SHUT_SECONDS = 0.5

local WHITE = Palette.White
local INK = Color3.fromRGB(13, 10, 28)
local DARK = Color3.fromRGB(10, 7, 24)
local PINK = Color3.fromRGB(255, 46, 139)
local VIOLET = Color3.fromRGB(140, 90, 255)
local HALO = Color3.fromRGB(150, 120, 255)
local GOLD = Palette.Gold
-- What a slice's resting face is multiplied by with nothing to play in it: a locked one's grey, and an empty one's.
local LOCKED_FACE = Color3.fromRGB(150, 160, 140)
local EMPTY_FACE = Color3.fromRGB(104, 111, 97)
local LOCKED_PICTURE = Color3.fromRGB(58, 50, 84)
local RING_OPEN = Color3.fromRGB(205, 180, 255)
local RING_GONE = Color3.fromRGB(255, 150, 200)

local Tune = table.freeze({
	-- Each slice comes in this long after the one before it, the last of them this long after the first.
	IN_AFTER = 0.03,
	IN_SPREAD = 0.12,
	-- How fast a slice warms as it is pointed at and cools after.
	HEAT = 34,
	-- The needle's turn and the middle's lean to the pick, and how far it leans.
	TURN = 28,
	LEAN = 30,
	LEAN_DOT = 46,
	LEAN_STICK = 16,
	LEAVE = 0.13,
	-- A frame longer than this counts as this: a clock that stood while nothing moved starts again where it was.
	MAX_STEP = 0.07,
	LOCK = 0.4,
	-- A slot for sale: how much gold lies on its face, and how much more as it is pointed at; and its glow's, the same.
	SALE_FACE = 0.12,
	SALE_FACE_HOT = 0.22,
	SALE_GLOW = 0.45,
	SALE_GLOW_HOT = 0.4,
	LEAST_WORDS = 20,
	-- Its size over a match, by a mouse or a stick and by a finger, and how dark the match under it goes, how fast.
	SIZE = 0.94,
	TOUCH_SIZE = 1.12,
	DARK = 0.5,
	DARK_IN = 0.1,
	DARK_OUT = 0.16,
	-- The middle and the slots' reach for a press, design px.
	HUB_REACH = 112,
	SLOT_BUTTON = 130,
})

-- A critically damped spring let go with a kick (BurstCard.Pop's kind): 0 to 1, over it once, home.
local function settle(u: number, w: number, kick: number): number
	return if u <= 0 then 0 else 1 - (1 + (w - kick) * u) * math.exp(-w * u)
end

local function clamp(x: number): number
	return math.clamp(x, 0, 1)
end

-- `words` on one line, or on the two evenest ones, for `room` px at `size`; and the widest line's width.
local function cut(words: string, size: number, room: number): (string, number)
	local whole = TextFit.Width(words, size)
	if whole <= room then return words, whole end
	local best, bestWidth = words, whole
	local at = string.find(words, " ", 1, true)
	while at do
		local first, second = string.sub(words, 1, at - 1), string.sub(words, at + 1)
		local width = math.max(TextFit.Width(first, size), TextFit.Width(second, size))
		if width < bestWidth then
			best, bestWidth = `{first}\n{second}`, width
		end
		at = string.find(words, " ", at + 1, true)
	end

	return best, bestWidth
end

-- The slot under `offset` (design px from the wheel's middle, y down) on a wheel of `count`: 0 on its middle, nil outside.
function EmoteWheel.SliceAt(offset: Vector2, count: number): number?
	local reach = offset.Magnitude
	if reach < Tune.HUB_REACH then return 0 end
	if reach > EmoteWheel.SIDE / 2 then return nil end
	local turn = math.atan2(offset.X, -offset.Y) / (2 * math.pi)
	return math.round(turn * count) % count + 1
end

local function piece(art: EmoteWheelArt.TWheel, cell: EmoteWheelArt.TPiece, name: string, zIndex: number): ImageLabel
	return create("ImageLabel")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, cell.At.X, 0.5, cell.At.Y),
		-- A share of the wheel's square, not px: a cell's size has a fraction, and an Offset drops it.
		Size = UDim2.fromScale(cell.Box.X / EmoteWheel.SIDE, cell.Box.Y / EmoteWheel.SIDE),
		BackgroundTransparency = 1,
		Image = art.Pages[cell.Page],
		ImageRectOffset = cell.Offset,
		ImageRectSize = cell.Size,
		ZIndex = zIndex,
	}) :: ImageLabel
end

local function whole(name: string, zIndex: number): (Frame, UIScale)
	local scale = create("UIScale")({}) :: UIScale
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		scale,
	}) :: Frame,
		scale
end

type TSlice = {
	Frame: Frame,
	Scale: UIScale,
	Rest: ImageLabel,
	Hot: ImageLabel,
	Flash: ImageLabel,
	Glow: ImageLabel,
	Halo: ImageLabel,
	Picture: ImageLabel,
	PictureScale: UIScale,
	Lock: ImageLabel,
	-- Nil on a wheel with no words.
	Words: TextLabel?,
	Stroke: UIStroke?,
	-- How warm it was as it was last pointed at or left, and when (this wheel's own clock).
	HeatFrom: number,
	TurnedAt: number,
	HotAt: number,
}

-- `slice` given its words: its emote's name, or what a locked one asks for.
local function addWords(slice: TSlice, slot: () -> TSlot, art: EmoteWheelArt.TWheel, place: EmoteWheelArt.TSlice)
	local words = derive(function(): { any }
		local held = slot()
		local emote = held.Emote
		if not emote then return { "", art.Words } end
		local text, width =
			cut(Translate.T(if held.IsOwned then emote.Title else emote.Goal), art.Words, place.WordsRoom)
		return {
			text,
			math.max(math.floor(art.Words * math.min(place.WordsRoom / math.max(width, 1), 1)), Tune.LEAST_WORDS),
		}
	end)
	local stroke = create("UIStroke")({
		Color = INK,
		Thickness = 2,
		LineJoinMode = Enum.LineJoinMode.Round,
	}) :: UIStroke
	slice.Stroke = stroke
	slice.Words = create("TextLabel")({
		Name = "Words",
		Parent = slice.Frame,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, place.WordsAt.X, 0.5, place.WordsAt.Y),
		Size = UDim2.fromOffset(place.WordsRoom + 40, math.ceil(art.Words * 2.5)),
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextSize = function(): number
			return words()[2]
		end,
		TextColor3 = function(): Color3
			return if slot().IsOwned then WHITE else Palette.Gold
		end,
		-- Cut into its lines here, in the player's language.
		AutoLocalize = false,
		Text = function(): string
			return words()[1]
		end,
		ZIndex = 7,
		stroke,
	}) :: TextLabel
end

local function sliceOf(spec: TSpec, art: EmoteWheelArt.TWheel, index: number): TSlice
	local place = art.Slices[index]
	local hasWords = spec.HasWords ~= false
	local at, longest = place.PictureAt, place.Picture
	if not hasWords then
		at, longest = place.BareAt, place.Bare
	end
	local slot = derive(function(): TSlot
		return spec.Slots()[index] or { Emote = nil, IsOwned = false }
	end)
	local middle = UDim2.new(0.5, at.X, 0.5, at.Y)
	local frame, scale = whole(`Slice{index}`, 2)
	local pictureScale = create("UIScale")({}) :: UIScale
	local slice: TSlice = {
		Frame = frame,
		Scale = scale,
		Glow = piece(art, place.Glow, "Glow", 1),
		Rest = piece(art, place.Rest, "Rest", 2),
		Hot = piece(art, place.Hot, "Hot", 3),
		Flash = piece(art, place.Flash, "Flash", 4),
		-- A soft light behind the hands: navy on navy.
		Halo = piece(art, art.Halo, "Halo", 5),
		Picture = Components.Picture(function(): string?
			local emote = slot().Emote
			return if emote then emote.Icon else nil
		end, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = Components.PictureBox(longest),
			ZIndex = 6,
			ImageColor3 = function(): Color3
				return if slot().IsOwned then WHITE else LOCKED_PICTURE
			end,
			pictureScale,
		}),
		PictureScale = pictureScale,
		Lock = Components.Picture(EIcons.Lock, {
			Name = "Lock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = Components.PictureBox(math.round(longest * Tune.LOCK + 6)),
			ZIndex = 7,
			Visible = function(): boolean
				local held = slot()
				return held.Emote ~= nil and not held.IsOwned
			end,
		}),
		Words = nil,
		Stroke = nil,
		HeatFrom = 0,
		TurnedAt = -10,
		HotAt = -10,
	}
	slice.Halo.Position = middle
	slice.Halo.Size = UDim2.fromOffset(longest * 1.7, longest * 1.7)
	for _, part in { slice.Glow, slice.Rest, slice.Hot, slice.Flash, slice.Halo, slice.Picture, slice.Lock } do
		part.Parent = frame
	end
	if hasWords then addWords(slice, slot, art, place) end

	return slice
end

-- What its middle holds; `gone` is how much of it is out of sight.
local function hubContent(kind: () -> string, gone: () -> number): () -> any
	return vide.switch(kind)({
		Dot = function()
			return create("Frame")({
				Name = "Dot",
				Size = UDim2.fromOffset(26, 26),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundColor3 = WHITE,
				BackgroundTransparency = gone,
				BorderSizePixel = 0,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			})
		end,
		Stick = function()
			return create("ImageLabel")({
				Name = "Stick",
				Size = UDim2.fromOffset(118, 118),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = function(): string
					Pad.Brand()
					return KeyImages.GetForPad(Enum.KeyCode.Thumbstick2)
				end,
				ImageTransparency = gone,
			})
		end,
		Close = function()
			return create("TextLabel")({
				Name = "Close",
				Size = UDim2.fromOffset(100, 100),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				AutoLocalize = false,
				Text = "X",
				FontFace = Theme.Font.Display,
				TextSize = 64,
				TextColor3 = Palette.Lavender,
				TextTransparency = gone,
			})
		end,
	})
end

local function buttons(spec: TSpec, art: EmoteWheelArt.TWheel, count: number): { any }
	local pressed = spec.Pressed :: (number?) -> ()
	local plate: TextButton
	plate = create("TextButton")({
		Name = "Press",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 20,
		Activated = function(input: InputObject)
			local size = plate.AbsoluteSize
			local from = Vector2.new(input.Position.X, input.Position.Y) - plate.AbsolutePosition - size / 2
			pressed(EmoteWheel.SliceAt(from * (EmoteWheel.SIDE / size.X), count))
		end,
	}) :: TextButton
	local list: { any } = { plate }
	for index, place in art.Slices do
		local at = if spec.HasWords == false then place.BareAt else place.PictureAt + Vector2.new(0, 14)
		table.insert(
			list,
			create("TextButton")({
				Name = `Slot{index}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, at.X, 0.5, at.Y),
				Size = UDim2.fromOffset(Tune.SLOT_BUTTON, Tune.SLOT_BUTTON),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "",
				ZIndex = 21,
				Activated = function()
					pressed(index)
				end,
			})
		)
	end

	return list
end

local function body(spec: TSpec, count: number): Frame
	local art = EmoteWheelArt[count]
	local slices: { TSlice } = table.create(count)
	for index = 1, count do
		slices[index] = sliceOf(spec, art, index)
	end

	-- The hub, its needle and what points, and the two rings thrown.
	local hubFrame, hubScale = whole("Hub", 8)
	local hub = piece(art, art.Hub, "Face", 9)
	local needleTurn = whole("Needle", 8)
	local needle = piece(art, art.Needle, "Tip", 1)
	needle.Parent = needleTurn
	local hubGone = vide.source(0)
	local inner = create("Frame")({
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(120, 120),
		BackgroundTransparency = 1,
		ZIndex = 11,
		hubContent(spec.Hub, hubGone),
	}) :: Frame
	hub.Parent, needleTurn.Parent, inner.Parent = hubFrame, hubFrame, hubFrame
	local ringBox = art.Ring.Box / EmoteWheel.SIDE
	local opened, thrown = piece(art, art.Ring, "RingOpen", 12), piece(art, art.Ring, "RingGone", 12)
	opened.ImageColor3, thrown.ImageColor3 = RING_OPEN, RING_GONE
	local function ring(image: ImageLabel, scale: number, alpha: number)
		image.Visible = alpha > 0
		if alpha <= 0 then return end
		image.Size = UDim2.fromScale(ringBox.X * scale, ringBox.Y * scale)
		image.ImageTransparency = 1 - alpha
	end

	-- Its own clock: the picks', which a clock let stand between two of them would make old.
	local clock, last = 0, vide.untrack(spec.Now)
	local point = vide.untrack(spec.Picked)
	local angleFrom, angleTo, angleAt = (point - 1) * 360 / count, (point - 1) * 360 / count, -10
	local leanFrom, leanAt = 0, -10
	if slices[point] then slices[point].HeatFrom = 1 end

	local function heatOf(slice: TSlice, isHot: boolean): number
		local goal = if isHot then 1 else 0
		return goal + (slice.HeatFrom - goal) * math.exp(-Tune.HEAT * (clock - slice.TurnedAt))
	end
	local function leanOf(): number
		local goal = if point > 0 then 1 else 0
		return goal + (leanFrom - goal) * math.exp(-Tune.LEAN * (clock - leanAt))
	end
	local function angleOf(): number
		return angleTo + (angleFrom - angleTo) * math.exp(-Tune.TURN * (clock - angleAt))
	end
	local function pointAt(target: number)
		local before, after = slices[point], slices[target]
		if before then
			before.HeatFrom, before.TurnedAt = heatOf(before, true), clock
		end
		if after then
			after.HeatFrom, after.TurnedAt, after.HotAt = heatOf(after, false), clock, clock
		end
		leanFrom, leanAt = leanOf(), clock
		if after then
			local from = angleOf()
			local want = (target - 1) * 360 / count
			angleFrom, angleTo, angleAt = from, from + (want - from + 180) % 360 - 180, clock
			-- From the middle there is nothing to turn: it comes out where it is wanted.
			if not before and leanFrom < 0.05 then angleFrom = angleTo end
		end
		point = target
	end

	vide.effect(function()
		local now, slots = spec.Now(), spec.Slots()
		-- The slot let go on stays the hot one while it leaves, whatever points after.
		local played, letGoAt = spec.Played(), spec.LetGoAt()
		local since = math.min(now - spec.OpenedAt(), 10)
		local gone = math.max(now - letGoAt, -1)
		local target = if gone >= 0 and played > 0 then played else spec.Picked()
		clock += math.clamp(now - last, 0, Tune.MAX_STEP)
		last = now
		if target ~= point then pointAt(if slices[target] then target else 0) end

		local leave = clamp(gone / Tune.LEAVE)
		for index, slice in slices do
			local held = slots[index]
			local isEmpty = held == nil or held.Emote == nil
			local isDark = isEmpty or not held.IsOwned
			local isHot = index == point
			local heat = heatOf(slice, isHot)
			local u = since - Tune.IN_AFTER - (index - 1) * Tune.IN_SPREAD / count
			local open = 0.3 + 0.7 * settle(u, 24, 58)
			local hop = clock - slice.HotAt
			local kick = if isHot then math.exp(-15 * hop) * math.sin(hop * 30) else 0
			local flash = if isHot then 0.55 * math.exp(-hop * 20) else 0
			if isDark and not spec.LightsAll then
				flash *= 0.3
			end
			if u >= 0 then flash = math.max(flash, 0.9 * math.exp(-u * 17)) end
			local grow, fade = 1, 1
			local isPlayed = gone >= 0 and index == played
			if isPlayed then
				grow = 1 + 0.2 * settle(gone, 20, 50)
				flash = math.exp(-gone * 9)
				fade = 1 - clamp((gone - 0.1) / 0.18)
			elseif gone >= 0 then
				grow, fade = 1 - 0.45 * leave ^ 2, 1 - leave
			end
			local seen = clamp(u / 0.07) * fade
			local lit = if isDark and not spec.LightsAll then 0 else heat
			local off = if isDark then 0.35 + 0.65 * lit else 1

			slice.Scale.Scale = math.max(open * grow * (1 + 0.04 * heat + 0.02 * kick), 0.001)
			slice.Frame.ZIndex = if isHot then 6 else 2
			slice.Rest.ImageTransparency = 1 - seen * (if isEmpty then 0.82 else 1)
			slice.Rest.ImageColor3 = if isEmpty then EMPTY_FACE elseif isDark then LOCKED_FACE else WHITE
			slice.Hot.ImageTransparency = 1 - seen * lit
			slice.Glow.ImageTransparency = 1
				- seen * (0.12 + 0.78 * heat) * off * (if isEmpty then 0.4 + 0.6 * lit else 1)
			slice.Glow.ImageColor3 = (if isDark then Palette.Lavender else VIOLET):Lerp(PINK, lit)
			slice.Flash.ImageTransparency = 1 - seen * flash
			slice.Flash.ImageColor3 = WHITE
			if held and held.IsForSale then
				slice.Hot.ImageTransparency = 1
				slice.Glow.ImageTransparency = 1 - seen * (Tune.SALE_GLOW + Tune.SALE_GLOW_HOT * heat)
				slice.Glow.ImageColor3 = GOLD
				slice.Flash.ImageTransparency = 1 - seen * math.max(flash, Tune.SALE_FACE + Tune.SALE_FACE_HOT * heat)
				slice.Flash.ImageColor3 = GOLD
			end
			slice.Halo.ImageTransparency = if isEmpty then 1 else 1 - seen * (0.62 - 0.1 * heat) * off
			slice.Halo.ImageColor3 = HALO:Lerp(WHITE, lit)
			slice.Picture.ImageTransparency = 1 - seen
			slice.Picture.Rotation = (if isDark then 0 else 9) * kick
			slice.PictureScale.Scale = (1 + (if isDark then 0.04 else 0.17) * heat + 0.13 * kick)
				* (if isPlayed then 1 + 0.3 * settle(gone, 18, 40) else 1)
			-- A padlock pointed at rattles: it is what says no.
			slice.Lock.ImageTransparency = 1 - seen
			slice.Lock.Rotation = 14 * kick
			local words, stroke = slice.Words, slice.Stroke
			if words and stroke then
				words.TextTransparency, stroke.Transparency = 1 - seen, 1 - seen
			end
		end

		-- The hub pops first; the needle and what points lean to the pick.
		local shown = clamp(since / 0.05) * (1 - leave)
		local kind = spec.Hub()
		local lean, angle = leanOf(), angleOf()
		hubFrame.Visible = kind ~= "None"
		hubScale.Scale = math.max(settle(since, 30, 74) * (1 - 0.5 * leave), 0.001)
		hub.ImageTransparency = 1 - shown
		vide.untrack(function()
			if hubGone() ~= 1 - shown then hubGone(1 - shown) end
		end)
		needleTurn.Rotation = angle
		needle.ImageTransparency = 1 - shown * lean * (if kind == "Close" then 0 else 1)
		local reach = if kind == "Stick" then Tune.LEAN_STICK elseif kind == "Dot" then Tune.LEAN_DOT else 0
		local way = Vector2.new(math.sin(math.rad(angle)), -math.cos(math.rad(angle))) * lean * reach
		inner.Position = UDim2.fromScale(0.5 + way.X / EmoteWheel.SIDE, 0.5 + way.Y / EmoteWheel.SIDE)

		-- A ring as it opens, a ring in the pick's pink as one is played.
		local a, b = clamp(since / 0.34), if played > 0 then clamp(gone / 0.36) else 0
		ring(opened, 0.35 + 0.85 * (1 - (1 - a) ^ 3), if a > 0 and a < 1 then (1 - a) ^ 1.4 else 0)
		ring(thrown, 0.9 + 0.55 * (1 - (1 - b) ^ 3), if b > 0 and b < 1 then (1 - b) ^ 1.3 else 0)
	end)

	local frames = table.create(count)
	for index, slice in slices do
		frames[index] = slice.Frame
	end
	return create("Frame")({
		Name = `Slices{count}`,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		frames,
		hubFrame,
		opened,
		thrown,
		if spec.Pressed then buttons(spec, art, count) else nil,
	}) :: Frame
end

-- The wheel, anchored on its middle and placed there: a SIDE square.
function EmoteWheel.Build(spec: TSpec): Frame
	local built: { [number]: () -> Frame } = {}
	for count in EmoteWheelArt do
		built[count] = function(): Frame
			return body(spec, count)
		end
	end

	return create("Frame")({
		Name = "Wheel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(EmoteWheel.SIDE, EmoteWheel.SIDE),
		BackgroundTransparency = 1,
		-- Built again as a slot is bought: each count's slices are shapes of their own.
		vide.switch(derive(function(): number
			return math.clamp(#spec.Slots(), 4, 8)
		end))(built),
	}) :: Frame
end

-- Fetches the sheets and the pictures of a wheel holding `layout` (emote Ids, 0 for an empty slot), or its first open
-- shows words with no slices under them (seen in Studio, 2026-12-24). Yields.
function EmoteWheel.Preload(layout: { number })
	local images: { [string]: true } = {}
	for _, page in EmoteWheelArt[math.clamp(#layout, 4, 8)].Pages do
		images[page] = true
	end
	for _, id in layout do
		local emote = DataCore.Emotes.ById[id]
		if emote then images[Icons.Pictures[emote.Icon].Image] = true end
	end
	local labels = {}
	for image in images do
		local label = Instance.new("ImageLabel")
		label.Image = image
		table.insert(labels, label)
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, labels)
end

-- How far the match under it has stepped back, 0 to 1: dark at once as it opens, and back as it goes.
function EmoteWheel.Share(now: number, openedAt: number, letGoAt: number): number
	return clamp((now - openedAt) / Tune.DARK_IN) * (1 - clamp((now - letGoAt) / Tune.DARK_OUT))
end

local function isBare(slots: { TSlot }): boolean
	for _, slot in slots do
		if slot.Emote then return false end
	end

	return true
end

-- What the pick is told as under the wheel (its key where a {key} says it: KeyWords), and whether it is one that plays.
local function told(spec: TScreen): (string, boolean)
	if isBare(spec.Slots()) then return Translate.T("EMPTY: FILL IT IN COSMETICS"), false end
	local kind = spec.Hub()
	if kind == "Close" then return Translate.T("TAP ONE"), false end
	local slot = spec.Slots()[spec.Picked()]
	if not slot then
		return Translate.T(if kind == "Stick" then "POINT WITH THE STICK" else "POINT WITH THE MOUSE"), false
	end
	local emote = slot.Emote
	if not emote then return Translate.T("EMPTY: FILL IT IN COSMETICS"), false end
	if not slot.IsOwned then return Translate.F("{goal} TO GET IT", { goal = Translate.T(emote.Goal) }), false end
	if not spec.IsLatched() then return Translate.T(emote.LetGo), true end
	-- A pad has nothing to click: the wheel's button again picks.
	return if kind == "Stick" then Translate.T("PRESS {key} TO PLAY IT") else Translate.T("CLICK TO PLAY IT"), true
end

-- What to do now, in one centred row.
local function foot(spec: TScreen, y: number): Frame
	local words = derive(function(): string
		return (told(spec))
	end)
	local isGold = derive(function(): boolean
		local _, plays = told(spec)
		return plays
	end)

	local row = KeyWords.Row({
		Text = words,
		Plain = function(): string
			return Translate.T("LET GO TO PLAY IT")
		end,
		Key = spec.Key,
		PadKey = spec.PadKey,
		Draw = KeyWords.Labels({
			Size = 26,
			Color = function(): Color3
				return if isGold() then Palette.Gold else WHITE
			end,
			Ink = INK,
			Thickness = 2.5,
		}),
		Row = {
			Name = "Foot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, y),
			Size = UDim2.fromOffset(900, 60),
			Visible = derive(function(): boolean
				local now = spec.Now()
				return now - spec.OpenedAt() >= 0.05 and now - spec.LetGoAt() < 0.1
			end),
		},
	})

	return row
end

-- The hand button that opened it, over the dark and lit, where its place's HUD has it.
local function litButton(spec: TScreen, share: () -> number): () -> any
	return vide.show(spec.Button, function()
		local button = spec.Button() :: GuiObject
		local frame: Frame
		frame = create("Frame")({
			Name = "LitButton",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(EmoteButton.SIDE, EmoteButton.SIDE),
			BackgroundTransparency = 1,
			Visible = function(): boolean
				return share() > 0
			end,
			-- Off the clock: where its layer stands is known only once it is in one.
			Position = function(): UDim2
				spec.Now()
				local layer = if frame then frame.Parent :: GuiObject? else nil
				local from = if layer then layer.AbsolutePosition else Vector2.zero
				local middle = button.AbsolutePosition + button.AbsoluteSize / 2 - from
				return UDim2.fromOffset(math.round(middle.X), math.round(middle.Y))
			end,
			create("UIScale")({ Scale = button.AbsoluteSize.X / EmoteButton.HIT }),
			EmoteButton.Face(share),
		}) :: Frame
		return frame
	end)
end

-- The whole screen of it, for a ScreenGui that covers the viewport.
function EmoteWheel.Screen(spec: TScreen): Frame
	local share = derive(function(): number
		return EmoteWheel.Share(spec.Now(), spec.OpenedAt(), spec.LetGoAt())
	end)
	-- A finger's is bigger than a mouse's.
	local isTouch = derive(function(): boolean
		return spec.Hub() == "Close"
	end)
	local scale = derive(function(): number
		return Theme.FitScale(spec.Height())
	end)
	local function sized(size: number): Frame
		return create("Frame")({
			Name = "Fitted",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("Frame")({
				Name = "Sized",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(EmoteWheel.SIDE, EmoteWheel.SIDE),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = size }),
				EmoteWheel.Build(spec),
			}),
			foot(spec, EmoteWheel.SIDE / 2 * size + 26),
		}) :: Frame
	end

	return create("Frame")({
		Name = "Emotes",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("Frame")({
			Name = "Dark",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = DARK,
			BorderSizePixel = 0,
			BackgroundTransparency = function(): number
				return 1 - Tune.DARK * share()
			end,
		}),
		litButton(spec, share),
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function(): UDim2
				return UDim2.fromScale(1 / scale(), 1 / scale())
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({ Scale = scale }),
			vide.switch(isTouch)({
				[true] = function()
					return sized(Tune.TOUCH_SIZE)
				end,
				[false] = function()
					return sized(Tune.SIZE)
				end,
			}),
		}),
	}) :: Frame
end

return table.freeze(EmoteWheel)
