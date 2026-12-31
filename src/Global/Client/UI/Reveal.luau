--!nonstrict
-- Something won, shown to whoever won it: its picture bursts out of the card it was won on, is struck white in the middle
-- with rays, a ring and chips, is named with what it does, and flies to where it is kept. One look and one gesture for
-- every prize worth stopping for (a boss's equipment and a weapon won in the lobby: UI/RevealScreen; a mission's armor: Utils/armorRoll),
-- bigger the rarer it is. Drawing only, on its owner's clock; nothing of it takes a press.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hang = require(script.Parent.Hang)
local Icons = require(script.Parent.Icons)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Showcase = require(script.Parent.Showcase)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- A soft round light (white, tinted).
local SOFT = "rbxassetid://131076345923453"
-- The shade behind a prize over a match, each soft light's size as shares of the picture. It falls away fast from its
-- middle: two of them, the inner one behind the picture and its words, or the words stood in full daylight on a bright map.
local SHADES: { Vector2 } = table.freeze({ Vector2.new(4.6, 3.3), Vector2.new(2.9, 2.2) })
local NO_SHADES: { Vector2 } = table.freeze({})

local Timing = table.freeze({
	-- Out of its card to the middle.
	LEAVE = 0.34,
	-- From its arrival there.
	FLASH = 0.45,
	GLOW = 0.7,
	PUNCH = 0.4,
	PUNCH_SCALE = 0.42,
	RING = 0.6,
	RING_STEP = 0.13,
	CHIPS = 0.95,
	NAME = 0.16,
	LINE = 0.42,
	LINE_STEP = 0.12,
	-- Home again.
	HOME = 0.36,
	SWAY = 3.2,
	SWAY_RISE = 12,
	-- Its tilt is on a clock of its own, growing in over SWAY_IN (UI/Hang).
	SWAY_TILT = 4.2,
	SWAY_DEG = 3,
	SWAY_IN = 1.2,
	-- The bow of both flights, as a share of the picture.
	LIFT = 0.14,
})

-- How much each rarity throws, by its name: chips, rings, how strong the flash of its colour round it, how big its rays
-- (a share of the picture), and how long it stays (seconds).
type TPower = { Chips: number, Rings: number, Glow: number, Rays: number, Hold: number }
local POWER: { [string]: TPower } = table.freeze({
	Common = table.freeze({ Chips = 16, Rings = 1, Glow = 0.3, Rays = 1.6, Hold = 2 }),
	Uncommon = table.freeze({ Chips = 20, Rings = 1, Glow = 0.4, Rays = 1.7, Hold = 2.1 }),
	Rare = table.freeze({ Chips = 26, Rings = 1, Glow = 0.5, Rays = 1.8, Hold = 2.3 }),
	Epic = table.freeze({ Chips = 34, Rings = 2, Glow = 0.65, Rays = 2, Hold = 2.6 }),
	Legendary = table.freeze({ Chips = 44, Rings = 2, Glow = 0.8, Rays = 2.2, Hold = 2.8 }),
	Mythic = table.freeze({ Chips = 56, Rings = 3, Glow = 1, Rays = 2.4, Hold = 3 }),
})

type TChip = { X: number, Y: number, Size: number, Late: number, Color: number }
-- The chips' throw, the same every time: a picture, not a roll. Dealt round the circle by the golden angle, so the first
-- of them are spread as evenly as all. X, Y and Size are shares of the picture.
local THROW: { TChip } = table.create(POWER.Mythic.Chips)
do
	local random = Random.new(11)
	for index = 1, POWER.Mythic.Chips do
		local angle = index * 2.39996 + random:NextNumber(-0.2, 0.2)
		local reach = random:NextNumber(0.56, 0.98)
		THROW[index] = {
			X = math.cos(angle) * reach,
			Y = math.sin(angle) * reach * 0.82,
			Size = random:NextInteger(3, 7) * 0.006,
			Late = random:NextNumber(0, 0.12),
			Color = random:NextNumber(),
		}
	end
end

local Reveal = {}

-- From setting off for home to being there.
Reveal.HOME_SECONDS = Timing.HOME

-- `Lead`: a currency's picture before a line that is an amount (Lettered.Amount).
export type TLine = { Text: string, Color: Color3, Lead: string? }

-- Every length and place in the px of the frame it is parented to.
export type TSpec = {
	-- Seconds, on the owner's clock, and UiClock's time at its 0.
	Clock: () -> number,
	OpenedAt: number,
	-- When the picture leaves its card.
	LeaveAt: number,
	-- When it sets off for home (nil: once its rarity's seconds are over). math.huge while nobody has said: it hangs
	-- there, named and lit, until it is told.
	HomeAt: (() -> number)?,
	Rarity: string,
	-- EIcons pictures: it, and its white twin (nil: it is never struck white).
	Picture: string,
	White: string?,
	-- How far the picture is turned the whole way (degrees; nil: level).
	Lean: number?,
	-- Marked by its owner (Translate.Mark).
	Caption: string,
	-- In the player's language already.
	Name: string,
	Lines: { TLine },
	-- Where it comes from and goes to (its middle), and how big it is drawn at each, as a share of Size.
	From: () -> Vector2,
	To: () -> Vector2,
	FromScale: number,
	ToScale: number,
	-- The picture's middle and the side of its box; the words' middles under (or over) that middle, and their letters.
	Middle: () -> Vector2,
	Size: number,
	CaptionY: number,
	CaptionSize: number,
	NameY: number,
	NameSize: number,
	LineY: number,
	LineSize: number,
	LineGap: number,
	MaxWidth: number,
	-- The dark behind it: over everything ("Room": 0 to 1, how dark), or a soft shade behind it alone ("Shade").
	Dark: "Room" | "Shade",
	DarkAlpha: number,
}

export type TTimes = { ArriveAt: number, HomeAt: number, EndAt: number }

-- When one of `rarity` leaving at `leaveAt` strikes, sets off home and is there.
function Reveal.Times(leaveAt: number, rarity: string): TTimes
	local arriveAt = leaveAt + Timing.LEAVE
	local homeAt = arriveAt + POWER[rarity].Hold
	return { ArriveAt = arriveAt, HomeAt = homeAt, EndAt = homeAt + Timing.HOME }
end

-- Fetches what `pictures` (EIcons names) are drawn from, ahead of a reveal that may come: its white twin is drawn nowhere
-- else, and the first one struck nothing white, still on its way.
function Reveal.Warm(pictures: { string })
	local images = table.create(#pictures)
	for index, name in pictures do
		images[index] = Icons.Pictures[name].Image
	end
	if #images == 0 then return end
	task.spawn(function()
		ContentProvider:PreloadAsync(images)
	end)
end

function Reveal.Build(spec: TSpec): Frame
	local clock = spec.Clock
	local power = POWER[spec.Rarity]
	local accent = Theme.Rarities[spec.Rarity].Accent
	local size = spec.Size
	local leaveAt = spec.LeaveAt
	local times = Reveal.Times(leaveAt, spec.Rarity)
	local arriveAt = times.ArriveAt
	local homeAt = spec.HomeAt or function(): number
		return times.HomeAt
	end

	-- 0 to 1 as a gesture `seconds` long runs from `at`.
	local function since(at: number, seconds: number): number
		return Progress(clock(), at, seconds)
	end
	-- 1 at `at` falling to 0 over `seconds`; 0 before it.
	local function struck(at: number, seconds: number): number
		local t = clock() - at
		if t < 0 or t >= seconds then return 0 end
		local k = 1 - t / seconds
		return k * k
	end

	local isUp = derive(function(): boolean
		local t = clock()
		return t >= leaveAt and t < homeAt() + Timing.HOME
	end)
	-- How far the picture is from its card, 0 on it to 1 in the middle; then how far still to go home.
	local away = derive(function(): number
		if clock() < homeAt() then return Motion.Decelerate(since(leaveAt, Timing.LEAVE)) end
		return 1 - Motion.Accelerate(since(homeAt(), Timing.HOME))
	end)
	-- What stands round it in the middle: there from the strike, gone as it leaves.
	local shown = derive(function(): number
		if clock() < arriveAt then return 0 end
		return 1 - since(homeAt() - 0.12, 0.2)
	end)
	local hidden = derive(function(): number
		return 1 - shown()
	end)
	local function under(y: number): () -> UDim2
		return function(): UDim2
			local middle = spec.Middle()
			return UDim2.fromOffset(middle.X, middle.Y + y)
		end
	end
	local centre = under(0)

	local rays, front = Showcase.Build({
		Look = Showcase.Looks.Prize,
		Diameter = math.round(size * power.Rays),
		Floor = 0,
		FloorSize = nil,
		Accent = function()
			return accent
		end,
		Shown = shown,
		CheeredAt = function()
			return if clock() >= arriveAt then spec.OpenedAt + arriveAt else -math.huge
		end,
		IsActive = isUp,
	}, { Position = centre, ZIndex = 3 }, { Position = centre, ZIndex = 6 })

	local rings = table.create(power.Rings)
	for index = 1, power.Rings do
		local at = arriveAt + Timing.RING_STEP * (index - 1)
		rings[index] = create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = centre,
			Size = function()
				local side = math.round(size * (0.6 + 1.05 * Motion.Decelerate(since(at, Timing.RING))))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				local t = since(at, Timing.RING)
				return t > 0 and t < 1
			end,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
			create("UIStroke")({
				Color = accent:Lerp(Palette.White, 0.4),
				Thickness = 6,
				Transparency = function()
					return since(at, Timing.RING)
				end,
			}),
		})
	end

	local chips = table.create(power.Chips)
	for index = 1, power.Chips do
		local chip = THROW[index]
		local color = if chip.Color < 0.5 then accent elseif chip.Color < 0.8 then Palette.White else Palette.Gold
		local flown = derive(function(): number
			return since(arriveAt + chip.Late, Timing.CHIPS)
		end)
		chips[index] = create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				-- Thrown against drag, then falling.
				local t = flown()
				local out = size * (1 - math.exp(-5 * t))
				local middle = spec.Middle()
				return UDim2.fromOffset(
					math.round(middle.X + chip.X * out),
					math.round(middle.Y + chip.Y * out + 0.44 * size * t * t)
				)
			end,
			Size = function()
				local side = math.round(chip.Size * size * (1 - flown() ^ 3))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Visible = function()
				local t = flown()
				return t > 0 and t < 1
			end,
			ZIndex = 5,
		})
	end

	local lines = table.create(#spec.Lines)
	for index, line in spec.Lines do
		local at = arriveAt + Timing.LINE + Timing.LINE_STEP * (index - 1)
		local place = under(spec.LineY + spec.LineGap * (index - 1))
		local lettered: (any) -> Frame = if line.Lead then Lettered.Amount else Lettered.Words
		lines[index] = lettered({
			Name = "Line",
			Lead = line.Lead,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local rise = 1 - Motion.Decelerate(since(at, 0.3))
				return place() + UDim2.fromOffset(0, math.round(16 * rise))
			end,
			Text = line.Text,
			IsVerbatim = true,
			Size = spec.LineSize,
			MaxWidth = spec.MaxWidth,
			Color = line.Color,
			TextTransparency = function()
				return math.max(hidden(), 1 - since(at, 0.2))
			end,
			ZIndex = 8,
		})
	end

	local white = spec.White
	local place = {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}
	local isRoom = spec.Dark == "Room"

	local reaches = if isRoom then NO_SHADES else SHADES
	local shades = table.create(#reaches)
	for index, reach in reaches do
		shades[index] = create("ImageLabel")({
			Name = "Dark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = under(math.round(size * 0.24)),
			Size = UDim2.fromOffset(math.round(size * reach.X), math.round(size * reach.Y)),
			BackgroundTransparency = 1,
			Image = SOFT,
			ImageColor3 = Color3.fromRGB(6, 3, 16),
			ImageTransparency = function()
				return 1 - spec.DarkAlpha * math.clamp(away() * 1.4, 0, 1)
			end,
		})
	end

	return create("Frame")({
		Name = "Reveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = isUp,
		if isRoom
			then create("Frame")({
				Name = "Dark",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(4000, 4000),
				BackgroundColor3 = Color3.fromRGB(6, 3, 16),
				BorderSizePixel = 0,
				BackgroundTransparency = function()
					return 1 - spec.DarkAlpha * math.clamp(away() * 1.4, 0, 1)
				end,
			})
			else shades,
		-- The strike lights the room round it in its colour.
		create("ImageLabel")({
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = centre,
			Size = UDim2.fromOffset(size * 3, size * 3),
			BackgroundTransparency = 1,
			Image = SOFT,
			ImageColor3 = accent,
			ImageTransparency = function()
				return 1 - power.Glow * struck(arriveAt, Timing.GLOW)
			end,
			ZIndex = 2,
		}),
		rays,
		front,
		rings,
		chips,
		Hang.Build({
			Name = "Prize",
			At = function(): Vector2
				local k = away()
				local from = if clock() < homeAt() then spec.From() else spec.To()
				local at = from:Lerp(spec.Middle(), k)
				-- A bow over the way: thrown up out of its card, and dropped into where it goes.
				local lift = Timing.LIFT * size * math.sin(math.pi * k)
				return Vector2.new(math.round(at.X), math.round(at.Y - lift))
			end,
			Side = size,
			Since = function(): number
				return clock() - arriveAt
			end,
			Rise = Timing.SWAY_RISE,
			RiseSeconds = Timing.SWAY,
			Tilt = Timing.SWAY_DEG,
			TiltSeconds = Timing.SWAY_TILT,
			TiltIn = Timing.SWAY_IN,
			Lean = spec.Lean,
			-- Eased off as it sets out for home, so it leaves from where it hangs.
			Share = function(): number
				local k = shown()
				return k * k * (3 - 2 * k)
			end,
			ZIndex = 7,
		}, {
			create("UIScale")({
				Scale = function()
					local small = if clock() < homeAt() then spec.FromScale else spec.ToScale
					return Lerp(small, 1, away()) * (1 + Timing.PUNCH_SCALE * struck(arriveAt, Timing.PUNCH))
				end,
			}),
			Components.Picture(spec.Picture, place),
			if white
				then Components.Picture(white, {
					Name = "White",
					place,
					ZIndex = 2,
					ImageTransparency = function()
						return if clock() < arriveAt then 0 else 1 - struck(arriveAt, Timing.FLASH)
					end,
				})
				else nil,
		}),
		Lettered.Words({
			Name = "Caption",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = under(spec.CaptionY),
			Text = spec.Caption,
			Size = spec.CaptionSize,
			MaxWidth = spec.MaxWidth,
			Color = Palette.Gold,
			TextTransparency = hidden,
			ZIndex = 8,
		}),
		Lettered.Words({
			Name = "Name",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = under(spec.NameY),
			Text = spec.Name,
			IsVerbatim = true,
			Size = spec.NameSize,
			MaxWidth = spec.MaxWidth,
			Color = accent,
			Clock = clock,
			SlamAt = function()
				local at = arriveAt + Timing.NAME
				return if clock() >= at then at else -math.huge
			end,
			TextTransparency = function()
				return if clock() < arriveAt + Timing.NAME then 1 else hidden()
			end,
			ZIndex = 8,
		}),
		lines,
	})
end

return Reveal
