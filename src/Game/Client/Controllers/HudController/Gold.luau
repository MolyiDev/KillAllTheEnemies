--!nonstrict
-- The run's Gold at the screen's bottom middle: a gold gloss slab, the lobby Gems counter's sibling, the coin inside
-- its left end and the count beside it in digits that roll like an odometer's (a digit that changes slides out and the
-- next slides in after it, up for Gold coming in and down for Gold spent). Coins land in the body all through a fight,
-- so the counter answers their RATE, never each one (UI.md 5j): while Gold pours in a light runs across the slab again
-- and again, faster and brighter the harder it pours, and the coin and the count swell with it. A run of landings is a
-- streak; once it goes quiet it is banked, and the counter strikes (a white flash, the coin and count punched, one
-- light across, and for a big one a ring and chips off the coin), as it does when a bought pack's last coin lands. Gold
-- spent squeezes the coin; a refusal shakes the slab under a red wash; at rest the light catches the coin now and then.
-- While bought abilities are held (Charges) it steps up over their row as a slim strip, so first person keeps its gun
-- in view, and comes back down to its full size once the last is used.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local CoinFlight = require(script.Parent.Parent.Parent.Utils.coinFlight)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font

-- At 1080, x from the screen's middle: the slab's size and how far over the screen's bottom it ends; the coin's middle
-- in the slab and its longer side (inside the slab's edge all round); the digits' left, right margin and size, and a
-- digit's width at that size until the font's own are measured.
local Layout = table.freeze({
	WIDTH = 300,
	HEIGHT = 80,
	BOTTOM = 24,
	COIN_X = 44,
	COIN = 60,
	TEXT_LEFT = 84,
	TEXT_RIGHT = 14,
	TEXT = 44,
	DIGIT = 25,
	SLOTS = 11,
})
-- The same over the bought abilities' row (its top is 136, its frames' 140), and how it gets there and back: on the
-- row's own spring, CLEAR seconds after the last one is used, once its slot has shrunk out of the way.
local Slim = table.freeze({
	WIDTH = 212,
	HEIGHT = 48,
	BOTTOM = 151,
	COIN_X = 30,
	COIN = 42,
	TEXT_LEFT = 58,
	TEXT_RIGHT = 10,
	TEXT = 32,
	PERIOD = 0.3,
	DAMPING = 0.85,
	CLEAR = 0.25,
})
-- The lettered digits' ink round them and their block's drop, which their windows and the coin make room for.
local DIGIT_INK = Lettered.InkOf(Layout.TEXT)
local DIGIT_DEEP = Lettered.DeepOf(Layout.TEXT)
-- Every character the count draws, measured for its width once the font is in; until then, guesses (Display's "1" and
-- "$" are narrower than its other digits, its comma narrower still).
local CHARACTERS = "0123456789$,"
local GUESSED = table.freeze({ ["1"] = 16, ["$"] = 22, [","] = 11 })
-- A digit's roll, in seconds, and the room above and below it in its window (px), so it slides fully out of sight.
local ROLL_SECONDS = 0.1
local ROLL_ROOM = 2

-- How hard Gold pours in: each frame with a landing adds FEED, the lot drains over DRAIN seconds and is eased in over
-- EASE, so a clump is a surge and not a step. Simulated at 60 fps with a kill's four coins on CoinsController's hangs:
-- a kill a second ripples between 0.1 and 0.35, three a second hold near 0.63, five or more near 0.92.
local Feed = table.freeze({
	FEED = 0.12,
	DRAIN = 0.45,
	EASE = 0.08,
	FLOOR = 0.005,
	-- Gold with no coins (a wave's pay) feeds at least this much while it rolls in.
	ROLLING = 0.6,
	-- What it does at full: the slab's, the coin's and the count's swell, and how much brighter the glow.
	SWELL = 0.03,
	COIN_SWELL = 0.12,
	COUNT_SWELL = 0.06,
	GLOW = 0.4,
	GLOW_REST = 0.62,
})

-- The light running across the slab while Gold pours in: crossings a second (SPEED, and SPEED_FED more at full feed),
-- and its strength at full.
local Light = table.freeze({
	SPEED = 0.7,
	SPEED_FED = 1.6,
	STRENGTH = 0.7,
})

-- A run of landings: banked once none has landed for QUIET seconds, or once it has run LONGEST (then the next landing
-- starts another). Its strike is BIG Gold's worth at full (a ring and chips from RING_FROM of that), never less than
-- SMALLEST.
local Streak = table.freeze({
	QUIET = 0.9,
	LONGEST = 5,
	BIG = 150,
	SMALLEST = 0.3,
	RING_FROM = 0.6,
})

-- A bought Gold pack strikes at full as its last coin lands (CoinFlight.Shower.LAST); its landings are its own until
-- TOTAL, not a streak.
local Pack = table.freeze({
	LAND = CoinFlight.Shower.LAST,
	TOTAL = CoinFlight.Shower.LAST + 0.7,
})

-- A strike, scaled by its size: the white wash and how long it fades, the slab's punch and the coin's, the light's
-- crossing, the ring (its own shape, growing RING_REACH px at RING_LINE), the chips (CHIPS of them across a fan in
-- degrees clockwise from the right, on the coin's open side, born past its edge and thrown REACH_MIN to REACH_MAX on
-- out, falling FALL px) and the twinkle, a beat after the landing.
local Strike = table.freeze({
	FLASH = 0.7,
	FLASH_SECONDS = 0.35,
	PUNCH = 0.08,
	COIN_PUNCH = 0.3,
	PUNCH_SECONDS = 0.3,
	SHEEN = 0.55,
	RING = 0.5,
	RING_REACH = 26,
	RING_LINE = 3,
	CHIPS = 10,
	CHIP_SECONDS = 0.7,
	FAN_FROM = 95,
	FAN_TO = 285,
	CHIP_BORN = 30,
	REACH_MIN = 34,
	REACH_MAX = 72,
	FALL = 16,
	CHIP_MIN = 8,
	CHIP_MAX = 14,
	CHIP_SPIN = 260,
	TWINKLE_DELAY = 0.08,
	SECONDS = 0.8,
})

-- The rest of its life: Gold spent squeezes the coin and dips the slab; a refusal shakes the slab JOLT px under a red
-- wash; at rest the light catches the coin every GLINT_EVERY seconds, a twinkle at its top right.
local Life = table.freeze({
	SQUEEZE = 0.2,
	SQUEEZE_SECONDS = 0.28,
	DIP = 0.03,
	JOLT = 8,
	DENIED_SECONDS = 0.45,
	DENIED_WASH = 0.65,
	DENIED_COLOR = Color3.fromRGB(230, 60, 72),
	GLINT_EVERY = 7,
	GLINT_SECONDS = 0.55,
	TWINKLE_AT = Vector2.new(0.74, 0.22),
	TWINKLE_ARM = 36,
	TWINKLE_WIDTH = 3,
	-- The count rolls toward a gain that came with no coins (a wave's pay) at this rate a second.
	ROLL_RATE = 10,
})

-- On low graphics the counter stands still under pouring Gold: its slab and count keep one size (a label is drawn anew at
-- each), its digits change in place and no light runs across; the coin still swells. 3 ms of a phone's frame in a fight
-- (performance/bench/LOOP.md, 2026-12-31).
local isStill = source(false)

local Gold = {}

-- Told by HudController, as the graphics change.
function Gold.SetLow(isLow: boolean)
	isStill(isLow)
end

-- How far it is from its full size at the screen's edge (0) to the slim strip over the abilities (1).
local slimmed = source(0)

-- `field` of the slab's layout as it stands now.
local function laid(field: string): number
	return Motion.Lerp((Layout :: any)[field], (Slim :: any)[field], slimmed())
end

-- Where the counter's top stands over the screen's bottom, for what must stay clear of it. It moves (Slim), so these
-- are asked for as they are used; read in a vide scope they run again as it does.
function Gold.Top(): number
	return laid("BOTTOM") + laid("HEIGHT")
end

-- The middle of the counter's right side, for what stands beside it.
function Gold.Right(): UDim2
	return UDim2.new(0.5, math.round(laid("WIDTH") / 2), 1, -math.round(laid("BOTTOM") + laid("HEIGHT") / 2))
end

-- The middle of the count along the slab's top, where a price leaves it.
function Gold.CountTop(): UDim2
	local middle = (laid("TEXT_LEFT") + laid("WIDTH") - laid("TEXT_RIGHT")) / 2 - laid("WIDTH") / 2
	return UDim2.new(0.5, math.round(middle), 1, -math.round(Gold.Top()))
end

-- How long a bought pack's show runs, for the clock.
Gold.PACK_SECONDS = Pack.TOTAL

export type TMemory = {
	-- The count as it rolls, the Gold it rolls toward, and the coins in the air last frame.
	Shown: number,
	Target: number,
	LastPending: number,
	Wanted: number,
	Fed: number,
	-- How far the running light has gone, in crossings.
	Light: number,
	LastLandAt: number,
	IsStreaking: boolean,
	StreakAt: number,
	StreakBase: number,
	PackAt: number,
	NextGlintAt: number,
}

function Gold.NewMemory(): TMemory
	return {
		Shown = 0,
		Target = 0,
		LastPending = 0,
		Wanted = 0,
		Fed = 0,
		Light = 0,
		LastLandAt = -math.huge,
		IsStreaking = false,
		StreakAt = -math.huge,
		StreakBase = 0,
		PackAt = -math.huge,
		NextGlintAt = -math.huge,
	}
end

function Gold.NewWallet(): Types.TWallet
	return {
		Clock = source(0),
		Fed = source(0),
		Light = source(0),
		StruckAt = source(-math.huge),
		StruckSize = source(0),
		SpentAt = source(-math.huge),
		GlintAt = source(-math.huge),
	}
end

-- Steps the counter one frame from what the server has said (`gold`) and the Gold still flying in as coins
-- (`pending`), writing the count and the wallet. Returns the UiClock time its gestures run to.
function Gold.Step(
	state: Types.THudState,
	memory: TMemory,
	gold: number,
	pending: number,
	now: number,
	dt: number
): number
	local wallet = state.Wallet
	-- Gold spent while coins fly can take it below zero.
	local target = math.max(gold - pending, 0)
	local hasLanded = target > memory.Target
	local spent = memory.Target - target
	local wasShown = memory.Shown
	memory.Target = target

	-- A coin landing puts its Gold on in one tick, so the count climbs coin by coin; Gold with no coins rolls.
	if target < memory.Shown or pending < memory.LastPending then
		memory.Shown = target
	else
		memory.Shown += (target - memory.Shown) * math.min(dt * Life.ROLL_RATE, 1)
		if target - memory.Shown < 0.5 then memory.Shown = target end
	end
	memory.LastPending = pending
	local shown = math.floor(memory.Shown)
	state.GoldShown(shown)

	if spent > 0 then
		wallet.SpentAt(now)
		-- The streak keeps what it brought: the count goes down under it.
		memory.StreakBase -= spent
	end

	-- A pack is a show of its own: a streak under way is dropped unbanked, and its landings are the pack's.
	local packAt = state.GoldPack.At()
	if packAt ~= memory.PackAt then
		memory.PackAt = packAt
		memory.IsStreaking = false
		wallet.StruckAt(packAt + Pack.LAND)
		wallet.StruckSize(1)
	end
	local isPackShowing = now - packAt < Pack.TOTAL

	if hasLanded then
		memory.Wanted = math.min(memory.Wanted + Feed.FEED, 1)
		memory.LastLandAt = now
		if not memory.IsStreaking and not isPackShowing then
			memory.IsStreaking = true
			memory.StreakAt = now
			memory.StreakBase = math.floor(wasShown)
		end
	end

	if memory.IsStreaking then
		local isQuiet = now - memory.LastLandAt > Streak.QUIET and shown == target
		if isQuiet or now - memory.StreakAt > Streak.LONGEST then
			memory.IsStreaking = false
			local amount = shown - memory.StreakBase
			if amount > 0 then
				wallet.StruckAt(now)
				wallet.StruckSize(math.clamp(amount / Streak.BIG, Streak.SMALLEST, 1))
			end
		end
	end

	if memory.Shown < target then memory.Wanted = math.max(memory.Wanted, Feed.ROLLING) end
	memory.Wanted *= math.exp(-dt / Feed.DRAIN)
	memory.Fed += (memory.Wanted - memory.Fed) * (1 - math.exp(-dt / Feed.EASE))
	if memory.Wanted < Feed.FLOOR and memory.Fed < Feed.FLOOR then
		memory.Wanted = 0
		memory.Fed = 0
	end
	wallet.Fed(math.round(memory.Fed * 100) / 100)
	if memory.Fed > 0 then
		memory.Light = (memory.Light + dt * (Light.SPEED + Light.SPEED_FED * memory.Fed)) % 1
		wallet.Light(memory.Light)
	end

	local isBusy = memory.Fed > 0 or memory.IsStreaking
	-- The light catches the coin only while nothing else is going on, and never on the first frame.
	if isBusy or now - wallet.StruckAt() < Strike.SECONDS or memory.NextGlintAt == -math.huge then
		memory.NextGlintAt = now + Life.GLINT_EVERY
	elseif now >= memory.NextGlintAt then
		memory.NextGlintAt = now + Life.GLINT_EVERY
		wallet.GlintAt(now)
	end

	return math.max(
		if isBusy then now + 0.1 else -math.huge,
		wallet.StruckAt() + Strike.SECONDS,
		packAt + Pack.TOTAL,
		state.GoldDeniedAt() + Life.DENIED_SECONDS,
		wallet.SpentAt() + Life.SQUEEZE_SECONDS,
		wallet.GlintAt() + Life.GLINT_SECONDS
	)
end

-- ============================== The pieces ==============================

-- The same throw for the same chip every time: 0 to 1.
local function scatter(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- A big strike's chips, thrown off the coin (its middle at `from` in the slab) as `travel` runs 0 to 1: born past its
-- edge, flying out against drag and falling a little, spinning, shrinking and fading to nothing. Across a fan on the
-- coin's open side, never over the count.
local function chips(travel: () -> number, isThrown: () -> boolean, from: () -> Vector2): { Frame }
	local pieces = table.create(Strike.CHIPS)
	for index = 1, Strike.CHIPS do
		local share = (index - 1 + (scatter(index, 1) - 0.5) * 0.8) / (Strike.CHIPS - 1)
		local angle = math.rad(Motion.Lerp(Strike.FAN_FROM, Strike.FAN_TO, share))
		local out = Vector2.new(math.cos(angle), math.sin(angle))
		local reach = Motion.Lerp(Strike.REACH_MIN, Strike.REACH_MAX, scatter(index, 2))
		local side = Motion.Lerp(Strike.CHIP_MIN, Strike.CHIP_MAX, scatter(index, 3))
		local spin = Strike.CHIP_SPIN * (2 * scatter(index, 4) - 1)
		local color = if index % 3 == 0
			then Palette.White
			elseif index % 3 == 1 then Palette.Gold
			else Theme.Color.GoldEdge
		pieces[index] = create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local t = travel()
				local at = from()
					+ out * (Strike.CHIP_BORN + reach * Motion.Out(t))
					+ Vector2.new(0, Strike.FALL * t * t)
				return UDim2.fromOffset(at.X, at.Y)
			end,
			Size = function()
				local shown = math.round(side * (1 - 0.5 * travel()))
				return UDim2.fromOffset(shown, shown)
			end,
			Rotation = function()
				return 45 + spin * travel()
			end,
			BackgroundColor3 = color,
			BackgroundTransparency = function()
				local t = travel()
				return t * t
			end,
			BorderSizePixel = 0,
			Visible = isThrown,
			ZIndex = 7,
		})
	end

	return pieces
end

-- The light catching the coin: a four-point twinkle, `amount` 0 to 1. Its arms taper to nothing at both ends and thin
-- as they shorten, so it goes out as a line and never as a dot.
local function twinkle(amount: () -> number): Frame
	local taper = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	local arms = table.create(2)
	for index = 1, 2 do
		local isAcross = index == 1
		arms[index] = create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local shown = amount()
				local length = math.round(Life.TWINKLE_ARM * shown)
				local width = math.max(1, math.round(Life.TWINKLE_WIDTH * shown))
				return if isAcross then UDim2.fromOffset(length, width) else UDim2.fromOffset(width, length)
			end,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			create("UIGradient")({ Rotation = if isAcross then 0 else 90, Transparency = taper }),
		})
	end

	return create("Frame")({
		Name = "Twinkle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(Life.TWINKLE_AT.X, Life.TWINKLE_AT.Y),
		Size = UDim2.fromOffset(Life.TWINKLE_ARM, Life.TWINKLE_ARM),
		BackgroundTransparency = 1,
		Visible = function()
			return amount() > 0
		end,
		-- Over the lettered coin (its layers 6 and 7).
		ZIndex = 10,
		arms,
	})
end

-- A layer of one colour over the slab, at its corner.
local function wash(name: string, color: Color3, transparency: () -> number, zIndex: number): Frame
	return create("Frame")({
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = zIndex,
		Visible = function()
			return transparency() < 0.99
		end,
		BackgroundTransparency = transparency,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
	})
end

-- The light running across the slab at `travel` (0 to 1, looping), as strong as `strength` (0 to 1): drawn only while
-- it has any.
local function band(travel: () -> number, strength: () -> number): Frame
	return create("Frame")({
		Name = "Band",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = 3,
		Visible = function()
			return strength() > 0
		end,
		BackgroundTransparency = function()
			return 1 - Light.STRENGTH * strength() * math.sin(math.pi * travel())
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIGradient")({
			-- A gradient turns in its frame's 0-1 space: this leans it 20 degrees on the wide slab.
			Rotation = math.deg(math.atan(math.tan(math.rad(20)) / (Layout.WIDTH / Layout.HEIGHT))),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.34, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.66, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = function()
				return Vector2.new(-1 + 2 * travel(), 0)
			end,
		}),
	})
end

-- One ring off the slab (`size`), its own shape growing by px as `ringed` runs 0 to 1.
local function ring(position: () -> UDim2, size: () -> UDim2, ringed: () -> number): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = function()
			local grow = math.round(Strike.RING_REACH * Motion.Out(ringed()))
			return size() + UDim2.fromOffset(2 * grow, 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			local t = ringed()
			return t > 0 and t < 1
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		create("UIStroke")({
			Color = Palette.Gold,
			Thickness = Strike.RING_LINE,
			Transparency = function()
				return 0.1 + 0.9 * ringed()
			end,
		}),
	})
end

type TWidths = { [string]: number }

local function widthOf(widths: TWidths, char: string): number
	if char == "" then return 0 end
	return widths[char] or Layout.DIGIT
end

-- Each of CHARACTERS' widths at the digits' size, as TextService measures it alone. Yields (the font is fetched first).
-- A measure carries the player's Text Size boost and the labels do not, so it asks for that much less.
local function measureWidths(): TWidths
	local params = Instance.new("GetTextBoundsParams")
	params.Font = Font.Display
	params.Size = math.max(1, Layout.TEXT - TextSizeBoost())
	params.Width = 100000
	local widths = {}
	for index = 1, #CHARACTERS do
		local char = string.sub(CHARACTERS, index, index)
		params.Text = char
		widths[char] = TextService:GetTextBoundsAsync(params).X
	end
	params:Destroy()

	return table.freeze(widths)
end

-- Where each character of `text` starts and how wide the lot is, at `widths`.
type TPlaces = { Lefts: { number }, Width: number }

local function placesOf(text: string, widths: TWidths): TPlaces
	local lefts = table.create(#text)
	local x = 0
	for index = 1, #text do
		lefts[index] = x
		-- An ink apart: at its own width the next digit's face sat inside this one's ("the 0 is a little inside the 6").
		x += widthOf(widths, string.sub(text, index, index)) + DIGIT_INK
	end

	return { Lefts = lefts, Width = x }
end

-- One character of the count in its window: the new one rolling in after the old as `char` changes, up or down as
-- `isUp` says at that moment. Two windows on one state, the blocks' and the faces': each in a row of its own, so no
-- digit's ink or block paints over its neighbour's face.
local function digitSlot(
	wallet: Types.TWallet,
	text: () -> string,
	places: () -> TPlaces,
	widths: () -> TWidths,
	index: number,
	isUp: () -> boolean
): (Frame, Frame)
	local char = derive(function(): string
		return string.sub(text(), index, index)
	end)
	local previous = source("")
	local changedAt = source(-math.huge)
	local direction = source(1)
	local last = vide.untrack(char)
	vide.effect(function()
		local now = char()
		vide.untrack(function()
			if now == last then return end
			vide.batch(function()
				previous(last)
				direction(if isUp() then 1 else -1)
				changedAt(wallet.Clock())
			end)
			last = now
		end)
	end)

	local rolled = derive(function(): number
		if isStill() then return 1 end
		return Motion.Decelerate(Motion.Progress(wallet.Clock(), changedAt(), ROLL_SECONDS))
	end)
	-- The window holds a digit's ink round it and its block under it; one rolling goes all the way out of it.
	local above = DIGIT_INK + ROLL_ROOM
	local below = DIGIT_INK + DIGIT_DEEP + ROLL_ROOM
	local travel = Layout.TEXT + above + below

	-- Worked out once for both rows.
	local place = derive(function(): UDim2
		-- A slot past the text's end keeps its last place while its character rolls out.
		return UDim2.fromOffset((places().Lefts[index] or places().Width) - DIGIT_INK, -above)
	end)
	local size = derive(function(): UDim2
		local measured = widths()
		local width = math.max(widthOf(measured, char()), widthOf(measured, previous()))
		return UDim2.fromOffset(width + 2 * DIGIT_INK + 2, Layout.TEXT + above + below)
	end)
	local isShown = derive(function(): boolean
		return char() ~= "" or rolled() < 1
	end)
	local old = derive(function(): string
		return if rolled() < 1 then previous() else ""
	end)
	local newPlace = derive(function(): UDim2
		return UDim2.fromOffset(DIGIT_INK, above + math.round((1 - rolled()) * travel * direction()))
	end)
	local oldPlace = derive(function(): UDim2
		return UDim2.fromOffset(DIGIT_INK, above + math.round(-rolled() * travel * direction()))
	end)

	local function digit(name: string, part: "Block" | "Face", shown: () -> string, at: () -> UDim2): Frame
		return Lettered.Words({
			Name = name,
			Text = shown,
			Size = Layout.TEXT,
			Color = Palette.Gold,
			Part = part,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = at,
			Visible = function()
				return shown() ~= ""
			end,
		})
	end

	local function window(part: "Block" | "Face"): Frame
		return create("Frame")({
			Name = `Digit{index}`,
			Position = place,
			Size = size,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Visible = isShown,
			digit("New", part, char, newPlace),
			digit("Old", part, old, oldPlace),
		})
	end

	return window("Block"), window("Face")
end

-- The count in rolling digits, from the slab's TEXT_LEFT, swelling with `scale` from its left and shrunk to fit past
-- seven digits (six on the slim strip).
local function digits(state: Types.THudState, scale: () -> number): Frame
	-- Which way the wheels last turned, up as Gold comes in and down as it is spent: worked out where the text is, so a
	-- slot whose character changes reads it already up to date.
	local lastShown = vide.untrack(state.GoldShown)
	local wentUp = true
	local text = derive(function(): string
		local shown = state.GoldShown()
		if shown ~= lastShown then
			wentUp = shown > lastShown
			lastShown = shown
		end
		return `${Components.Commas(shown)}`
	end)
	local function isUp(): boolean
		return wentUp
	end

	local widths = source(GUESSED :: TWidths)
	task.spawn(function()
		local ok, measured = pcall(measureWidths)
		if ok then widths(measured) end
	end)
	local places = derive(function(): TPlaces
		return placesOf(text(), widths())
	end)
	local fit = derive(function(): number
		local room = laid("WIDTH") - laid("TEXT_LEFT") - laid("TEXT_RIGHT")
		return math.min(laid("TEXT") / Layout.TEXT, room / math.max(places().Width, 1))
	end)

	local blocks = table.create(Layout.SLOTS)
	local faces = table.create(Layout.SLOTS)
	for index = 1, Layout.SLOTS do
		blocks[index], faces[index] = digitSlot(state.Wallet, text, places, widths, index, isUp)
	end

	return create("Frame")({
		Name = "Count",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return UDim2.new(0, math.round(laid("TEXT_LEFT")), 0.5, 0)
		end,
		Size = UDim2.fromOffset(Layout.WIDTH - Layout.TEXT_LEFT, Layout.TEXT),
		BackgroundTransparency = 1,
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				return fit() * scale()
			end,
		}),
		create("Frame")({
			Name = "Blocks",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 6,
			blocks,
		}),
		create("Frame")({
			Name = "Faces",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 7,
			faces,
		}),
	})
end

function Gold.Build(state: Types.THudState): Frame
	local wallet = state.Wallet
	local clock = wallet.Clock
	local fed = wallet.Fed

	-- Up over the bought abilities while any is held, and until the last one's slot is out of the way.
	local charges = state.Charges
	local hasHeld = false
	local emptiedAt = derive(function(): number
		if #charges.Abilities() > 0 then
			hasHeld = true
			return math.huge
		end
		return if hasHeld then vide.untrack(state.Now) else -math.huge
	end)
	local isOverRow = derive(function(): boolean
		if #charges.Abilities() > 0 then return true end
		-- Before the first is ever held it reads no clock.
		local at = emptiedAt()
		return at > -math.huge and state.Now() - at < Slim.CLEAR
	end)
	local stepped = Hand.Spring(function(): number
		return if isOverRow() then 1 else 0
	end, Slim.PERIOD, Slim.DAMPING)
	vide.effect(function()
		slimmed(stepped())
	end)

	local size = derive(function(): UDim2
		return UDim2.fromOffset(math.round(laid("WIDTH")), math.round(laid("HEIGHT")))
	end)
	local centre = derive(function(): UDim2
		return UDim2.new(0.5, 0, 1, -math.round(laid("BOTTOM") + laid("HEIGHT") / 2))
	end)
	local coinAt = derive(function(): Vector2
		return Vector2.new(math.round(laid("COIN_X")), math.round(laid("HEIGHT")) / 2)
	end)
	local coinSize = derive(function(): number
		return laid("COIN") / Layout.COIN
	end)

	-- Each gesture is derived, so it holds one value outside its own stretch and what hangs off it is written only while
	-- it moves.
	-- 1 at a strike, fading, scaled by its size: the flash's and the punch's.
	local function faded(seconds: number): () -> number
		return derive(function(): number
			local at = wallet.StruckAt()
			local now = clock()
			if now < at then return 0 end
			local k = Motion.Fade(now, at, seconds)
			return k * k * wallet.StruckSize()
		end)
	end
	local struck = faded(Strike.FLASH_SECONDS)
	local punched = faded(Strike.PUNCH_SECONDS)
	local sheen = derive(function(): number
		return Motion.Progress(clock(), wallet.StruckAt(), Strike.SHEEN)
	end)
	local isBig = derive(function(): boolean
		return wallet.StruckSize() >= Streak.RING_FROM
	end)
	local ringed = derive(function(): number
		return if isBig() then Motion.Progress(clock(), wallet.StruckAt(), Strike.RING) else 0
	end)
	local thrown = derive(function(): number
		return if isBig() then Motion.Progress(clock(), wallet.StruckAt(), Strike.CHIP_SECONDS) else 0
	end)
	local isThrown = derive(function(): boolean
		local t = thrown()
		return t > 0 and t < 1
	end)
	local glinted = derive(function(): number
		local now = clock()
		local glint = Motion.Bump(Motion.Progress(now, wallet.GlintAt(), Life.GLINT_SECONDS))
		local strike = Motion.Bump(Motion.Progress(now, wallet.StruckAt(), Life.GLINT_SECONDS, Strike.TWINKLE_DELAY))
		local amount = math.max(glint, strike)
		return if amount < 0.12 then 0 else amount
	end)
	local squeezed = derive(function(): number
		return Motion.Bump(Motion.Progress(clock(), wallet.SpentAt(), Life.SQUEEZE_SECONDS))
	end)
	local denied = derive(function(): number
		return Motion.Progress(clock(), state.GoldDeniedAt(), Life.DENIED_SECONDS)
	end)
	local jolt = derive(function(): number
		return math.round(Life.JOLT * Motion.Shake(denied(), state.GoldDeniedAt()))
	end)

	return create("Frame")({
		Name = "Gold",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return state.Phase() ~= "Ended"
		end,
		ring(centre, size, ringed),
		Components.Slab({
			Kind = "Gold",
			GlowTransparency = function()
				return Feed.GLOW_REST - math.max(Feed.GLOW * fed(), 0.5 * struck())
			end,
		}, {
			Name = "Slab",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return centre() + UDim2.fromOffset(jolt(), 0)
			end,
			Size = size,
			create("UIScale")({
				Scale = function()
					if isStill() then return 1 end
					return (1 + Feed.SWELL * fed() + Strike.PUNCH * punched()) * (1 - Life.DIP * squeezed())
				end,
			}),
			band(wallet.Light, function(): number
				return if isStill() then 0 else fed()
			end),
			Components.Sheen(sheen, 3, Layout.WIDTH / Layout.HEIGHT),
			wash("Flash", Palette.White, function()
				return 1 - Strike.FLASH * struck()
			end, 4),
			wash("Refused", Life.DENIED_COLOR, function()
				local k = 1 - denied()
				return 1 - Life.DENIED_WASH * k * k
			end, 4),
			chips(thrown, isThrown, coinAt),
			-- Lettered with the count beside it: the coin, its ink and its block inside the old coin's COIN, so all of it
			-- stays inside the slab's edge, the block's drop centred out.
			Lettered.Picture({
				Name = "Coin",
				Picture = EIcons.GoldCoin,
				Longest = Layout.COIN - 2 * DIGIT_INK - DIGIT_DEEP,
				LetterSize = Layout.TEXT,
				Color = Palette.Gold,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local at = coinAt()
					return UDim2.fromOffset(at.X, at.Y - DIGIT_DEEP / 2 * coinSize())
				end,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return (1 + Feed.COIN_SWELL * fed() + Strike.COIN_PUNCH * punched())
							* (1 - Life.SQUEEZE * squeezed())
							* coinSize()
					end,
				}),
				twinkle(glinted),
			}),
			digits(state, function()
				if isStill() then return 1 end
				return 1 + Feed.COUNT_SWELL * fed() + Strike.PUNCH * punched()
			end),
		}),
	})
end

return Gold
