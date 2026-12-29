--!nonstrict
-- A slot sold in the locker, one design for every kind (OUTFITS' cards, sold one after another, and the emote wheel's
-- diagonals, all for sale at once): one for sale is gold under a padlock with its price, and calls now and then (the
-- padlock rattles, a light crosses it); one that cannot be bought yet is dim; one only a level's reward opens is pink
-- under a padlock with that level, and is never sold. A slot bought breaks open in front of the player: the padlock
-- shakes, clicks and blows away, the card pops in gold with a flash, two rings and a burst of sparks and says
-- UNLOCKED!; the next slot takes the padlock. What each does once open is its owner's (Outfits, Emotes).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local padlock = require(script.Parent.Parent.Parent.Parent.Utils.padlock)
local Bits = require(script.Parent.Bits)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

export type TKind = "Open" | "Buy" | "Locked" | "Reward"

-- The sources of one kind of slot: what each is now, when each opened while the page was up (its padlock breaks then; a
-- slot open before is not in it), whether Roblox's dialog is up for one, and the call one for sale makes now and then.
export type TSale = {
	Now: () -> number,
	KindOf: (index: number) -> TKind,
	OpenedAt: () -> { [number]: number },
	IsBuying: () -> boolean,
	CallAt: () -> number,
}

export type TSlot = {
	Kind: () -> TKind,
	-- Seconds into its opening (negative before it starts), nil for a slot open before the page came up, and seconds since
	-- its pop, nil before it.
	Opening: () -> number?,
	Popped: () -> number?,
	-- 0 to 1: how far it has become the one for sale, which it does after the slot before it opens.
	Promoted: () -> number,
	-- Its colour while it is not open, or as it cools to `resting`.
	Accent: (resting: Color3) -> Color3,
	-- Its word while it is not open or has just opened, nil for its owner's.
	Title: () -> string?,
	-- The light crossing it on a call, nil at rest.
	Sheen: () -> number?,
	GlowLift: () -> number,
	Flash: () -> number,
	-- Its first ring's travel, nil when none is thrown.
	Ring: () -> number?,
	-- The padlock's turn, and the rattle a press gives it.
	Rattle: () -> number,
	Strike: () -> (),
}

-- In the card's picture box (a square `box` px a side), as shares of it: the padlock's middle and longer side, the price's
-- middle line under it; a slot after the one for sale, its dim padlock and the shade that dims it.
local Look = table.freeze({
	LOCK_Y = 70 / 168,
	LOCK = 86 / 168,
	PRICE_Y = 140 / 168,
	PRICE_TEXT = 26,
	ROBUX = 21,
	-- The least box with room for the rank's picture beside a level: a card's, never a slice of the wheel's.
	RANK_FROM = 120,
	DIM_LOCK = 56 / 168,
	DIM_TINT = Color3.fromRGB(120, 112, 160),
	DIM_TRANSPARENCY = 0.35,
	PALE_GOLD = Palette.Gold:Lerp(Palette.White, 0.45),
})

-- A slot bought opening, in seconds from its OpenedAt (EquipmentController stamps it LEAD after the answer, then
-- STAGGER apart for several at once): the padlock's shake and click and its blowing away (padlock), the price fading
-- at the click; the card's pop, flash, ring and sparks as the padlock goes, a second ring wider after the first; the
-- word UNLOCKED! held, the + growing in, the gold cooling to the slot's own colour; the next slot taking the padlock.
local Open = table.freeze({
	LEAD = 0.25,
	STAGGER = 0.4,
	CLICK = padlock.CLICK_SECONDS,
	PRICE_FADE = 0.15,
	POP = padlock.OPEN_SECONDS,
	KICK = 0.22,
	FLASH = 0.5,
	RING = 0.55,
	RING2_DELAY = 0.12,
	RING2 = 0.7,
	RING2_REACH = 48,
	GLOW = 0.45,
	GLOW_FADE = 0.9,
	PLUS = 0.4,
	WORD_UNTIL = 1.5,
	COOL_AT = 1.1,
	COOL = 0.5,
	PROMOTE = 0.75,
	PROMOTE_GROW = 0.42,
	SECONDS = 2.2,
})

-- A slot for sale's call (EquipmentController stamps it every few seconds while it is on show): its padlock swings this
-- far, a light crosses it and its glow lifts. A press on a padlock rattles it on a spring.
local Call = table.freeze({
	SECONDS = 0.7,
	DEGREES = 14,
	GLOW = 0.3,
	BUYING_GLOW = 0.28,
	LOCK_GROW = 0.1,
	RATTLE_PERIOD = 0.11,
	RATTLE_DAMPING = 0.22,
	RATTLE = 16,
})

-- The sparks off a card's outline (UI.md's particle rules): born this far outside its glow, flying out against drag
-- with a little fall, spinning, fading smoothly over a life of their own; their ways spread round the card with a
-- jitter, so no burst draws a shape.
local Spark = table.freeze({
	FROM = 22,
	REACH = NumberRange.new(40, 100),
	LIFE = NumberRange.new(0.55, 0.95),
	SIZE = NumberRange.new(7, 12),
	SPIN = 280,
	FALL = 30,
	JITTER = 0.45,
	OPEN_COUNT = 16,
})

local ForSale = {}

ForSale.Open = Open
ForSale.CALL_SECONDS = Call.SECONDS
-- The longest a spark lives.
ForSale.SPARK_SECONDS = Spark.LIFE.Max

-- A burst of `count` square sparks off the outline of a card `size` px in `colors`, `since` seconds after it was thrown
-- (nil: none). `seed` fixes each card's own scatter.
function ForSale.Sparks(since: () -> number?, colors: { Color3 }, count: number, seed: number, size: Vector2): { Frame }
	local random = Random.new(seed)
	local half = size / 2
	local pieces = table.create(count)
	for index = 1, count do
		local angle = (index - 1 + random:NextNumber(-Spark.JITTER, Spark.JITTER)) / count * 2 * math.pi
		local way = Vector2.new(math.cos(angle), math.sin(angle))
		local toEdge = math.min(half.X / math.max(math.abs(way.X), 1e-3), half.Y / math.max(math.abs(way.Y), 1e-3))
		local from = way * (toEdge + Spark.FROM)
		local reach = random:NextNumber(Spark.REACH.Min, Spark.REACH.Max)
		local life = random:NextNumber(Spark.LIFE.Min, Spark.LIFE.Max)
		local side = math.round(random:NextNumber(Spark.SIZE.Min, Spark.SIZE.Max))
		local spin = random:NextNumber(-1, 1) * Spark.SPIN
		local color = colors[random:NextInteger(1, #colors)]
		local function t(): number
			local seconds = since()
			return if seconds then math.clamp(seconds / life, 0, 1) else 1
		end

		pieces[index] = create("Frame")({
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local at = t()
				local out = from + way * reach * Motion.Decelerate(at) + Vector2.yAxis * Spark.FALL * at * at
				return UDim2.new(0.5, math.round(out.X), 0.5, math.round(out.Y))
			end,
			Size = UDim2.fromOffset(side, side),
			Rotation = function()
				return spin * Motion.Out(t())
			end,
			BackgroundColor3 = color,
			BackgroundTransparency = function()
				local at = t()
				return at * at
			end,
			BorderSizePixel = 0,
			Visible = derive(function(): boolean
				local seconds = since()
				return seconds ~= nil and seconds >= 0 and seconds < life
			end),
			ZIndex = 7,
		})
	end

	return pieces
end

-- One ring thrown off a card: its outline grown `reach` px off it and fading as `t` runs 0 to 1. Out of the renderer
-- at rest.
local function wideRing(t: () -> number, reach: number, color: () -> Color3): Frame
	return create("Frame")({
		Name = "WideRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(reach * Motion.Out(t()))
			return UDim2.new(1, 2 * grow, 1, 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = derive(function(): boolean
			local at = t()
			return at > 0 and at < 1
		end),
		create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		create("UIStroke")({ Color = color, Thickness = 2, Transparency = t }),
	})
end

-- Slot `index` of `sale`, as its card reads it. `strikePop`, if it has one, kicks the card's pop as it opens.
function ForSale.Slot(sale: TSale, index: number, strikePop: ((number) -> ())?): TSlot
	local kind = derive(function(): TKind
		return sale.KindOf(index)
	end)
	local function opening(): number?
		local at = sale.OpenedAt()[index]
		if not at or kind() ~= "Open" then return nil end
		return sale.Now() - at
	end
	local function popped(): number?
		local seconds = opening()
		if not seconds or seconds < Open.POP then return nil end
		return seconds - Open.POP
	end
	local function promoted(): number
		if kind() ~= "Buy" then return 0 end
		local before = sale.OpenedAt()[index - 1]
		if not before then return 1 end
		return Progress(sale.Now(), before + Open.PROMOTE, Open.PROMOTE_GROW)
	end
	-- 0 to 1 over a call.
	local function calling(): number
		return Progress(sale.Now(), sale.CallAt(), Call.SECONDS)
	end
	local rattle, strikeRattle = Hand.Kick(Call.RATTLE_PERIOD, Call.RATTLE_DAMPING)

	local hasPopped = derive(function(): boolean
		return popped() ~= nil
	end)
	if strikePop then
		vide.effect(function()
			if not hasPopped() then return end
			vide.untrack(function()
				strikePop(Open.KICK)
			end)
		end)
	end

	return {
		Kind = kind,
		Opening = opening,
		Popped = popped,
		Promoted = promoted,
		Accent = function(resting: Color3): Color3
			local current = kind()
			if current == "Locked" then return Palette.Grey end
			if current == "Reward" then return Palette.Pink end
			if current == "Buy" then return Palette.Grey:Lerp(Palette.Gold, promoted()) end
			local seconds = opening()
			if not seconds then return resting end
			return Palette.Gold:Lerp(resting, Progress(seconds, Open.COOL_AT, Open.COOL))
		end,
		Title = function(): string?
			local current = kind()
			if current == "Locked" then return "LOCKED" end
			if current == "Reward" then return "LEVEL REWARD" end
			if current == "Buy" then return if promoted() > 0 then "UNLOCK" else "LOCKED" end
			local seconds = opening()
			if seconds and seconds < Open.POP then return "UNLOCK" end
			if seconds and seconds < Open.WORD_UNTIL then return "UNLOCKED!" end
			return nil
		end,
		Sheen = function(): number?
			if kind() ~= "Buy" or promoted() < 1 then return nil end
			local t = calling()
			return if t < 1 then t else nil
		end,
		GlowLift = function(): number
			if kind() == "Buy" then
				local waiting = if sale.IsBuying() then Call.BUYING_GLOW else 0
				return (waiting + Call.GLOW * Motion.Bump(calling())) * promoted()
			end
			local since = popped()
			return if since then Open.GLOW * Motion.Fade(since, 0, Open.GLOW_FADE) else 0
		end,
		Flash = function(): number
			local since = popped()
			return if since then Motion.Fade(since, 0, Open.FLASH) else 0
		end,
		Ring = function(): number?
			local since = popped()
			return if since and since < Open.RING then Progress(since, 0, Open.RING) else nil
		end,
		Rattle = function(): number
			return rattle() + (if kind() == "Buy" then Call.DEGREES * Motion.Swing(calling()) else 0)
		end,
		Strike = function()
			strikeRattle(Call.RATTLE)
		end,
	}
end

-- What a slot not open shows in its card's picture, a square `box` px a side: the dim padlock of one past the one for sale,
-- fading out as the slot becomes it, and the padlock over `robux`, grown in as it takes it, broken open as it is
-- bought; over `level` for one only that level's reward opens. `rise` is the hand's on the card.
function ForSale.Lock(slot: TSlot, robux: number, level: number?, box: number, rise: () -> number): { Instance }
	-- Seconds into the padlock's opening (padlock.Build): 0 shut, past its end once gone.
	local function unlocking(): number
		if slot.Kind() ~= "Open" then return 0 end
		local seconds = slot.Opening()
		return if seconds then math.max(seconds, 0) else padlock.SECONDS
	end
	-- How far the price has faded as the padlock clicks open: 0 while it is for sale.
	local function priceFade(): number
		local seconds = slot.Opening()
		return if seconds then Progress(seconds, Open.CLICK, Open.PRICE_FADE) else 0
	end

	return {
		Components.Picture(EIcons.Lock, {
			Name = "DimLock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(math.round(Look.DIM_LOCK * box)),
			ImageColor3 = Look.DIM_TINT,
			ImageTransparency = function()
				-- Gone in the first part of the padlock's grow, which stands higher.
				return Look.DIM_TRANSPARENCY + (1 - Look.DIM_TRANSPARENCY) * math.min(slot.Promoted() * 3, 1)
			end,
			Rotation = slot.Rattle,
			Visible = function()
				local current = slot.Kind()
				return current == "Locked" or (current == "Buy" and slot.Promoted() < 1)
			end,
			ZIndex = 5,
		}),
		create("Frame")({
			Name = "ForSale",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				local current = slot.Kind()
				if current == "Reward" then return true end
				if current == "Buy" then return slot.Promoted() > 0 end
				return current == "Open" and slot.Opening() ~= nil and unlocking() < padlock.SECONDS
			end,
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return if slot.Kind() == "Buy" then Motion.OutBack(slot.Promoted()) else 1
				end,
			}),
			padlock.Build({
				Unlocking = unlocking,
				Turn = slot.Rattle,
				Grow = function(): number
					return Call.LOCK_GROW * rise()
				end,
				At = Vector2.new(box / 2, math.round(Look.LOCK_Y * box)),
				Longest = math.round(Look.LOCK * box),
				ZIndex = 5,
			}),
			create("Frame")({
				Name = "Price",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(box / 2, math.round(Look.PRICE_Y * box)),
				Size = UDim2.fromOffset(box, Look.PRICE_TEXT + 4),
				BackgroundTransparency = 1,
				Visible = function()
					return priceFade() < 1
				end,
				ZIndex = 5,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 6),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				if not level
					then Components.Icon("Robux", {
						LayoutOrder = 1,
						Size = Components.GlyphBox(Look.ROBUX),
						ImageColor3 = Palette.White,
						ImageTransparency = priceFade,
						ZIndex = 6,
					})
					elseif box >= Look.RANK_FROM then Components.Picture(EIcons.Rank, {
						LayoutOrder = 1,
						Size = Components.PictureBox(Look.PRICE_TEXT),
						ImageTransparency = priceFade,
						ZIndex = 6,
					})
					else nil,
				Bits.Label({
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Look.PRICE_TEXT),
					TextSize = Look.PRICE_TEXT,
					TextColor3 = Palette.White,
					TextTransparency = priceFade,
					AutoLocalize = false,
					Text = if level then Translate.F("LV {level}", { level = level }) else Components.Commas(robux),
					ZIndex = 6,
					create("UIStroke")({ Color = Palette.Ink, Transparency = 0.4, Thickness = 1.5 }),
				}),
			}),
		}),
	}
end

-- The gold sparks of a slot opening, off an outline `size` px.
function ForSale.OpenSparks(slot: TSlot, index: number, size: Vector2): { Frame }
	return ForSale.Sparks(slot.Popped, { Palette.Gold, Palette.White, Look.PALE_GOLD }, Spark.OPEN_COUNT, index, size)
end

-- The second ring and the sparks of a slot opening, over a card `size` px.
function ForSale.Burst(slot: TSlot, index: number, size: Vector2, accent: () -> Color3): { any }
	return {
		wideRing(function(): number
			local since = slot.Popped()
			return if since then Progress(since, Open.RING2_DELAY, Open.RING2) else 1
		end, Open.RING2_REACH, accent),
		ForSale.OpenSparks(slot, index, size),
	}
end

return ForSale
