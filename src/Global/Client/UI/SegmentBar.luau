--!nonstrict
-- A count toward a goal drawn as the boss's bar and the way to it are: the goal cut into parts (one a count up to 10,
-- else 5), each filled flat with a lighter strip over its top, a pale trail running ahead of the fill while it climbs
-- and a white head block at its end. A part that fills is struck: a white flash, one ring in its own shape grown off
-- it, chips thrown off it. Full, a light runs along the parts and they go green. The missions' bars.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(script.Parent.Motion)
local QuestLook = require(script.Parent.QuestLook)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

local SegmentBar = {}

SegmentBar.HEIGHT = 16

local Look = table.freeze({
	GAP = 4,
	CORNER = 2,
	TRACK = Color3.fromRGB(40, 32, 66),
	-- The lighter strip over the fill's top share.
	STRIP = 0.4,
	STRIP_LIGHT = 0.32,
	TRAIL_LIGHT = 0.7,
	TRAIL = 0.45,
	HEAD = 4,
	CHIPS = 4,
	CHIP = 5,
	CHIP_LIGHT = 0.35,
})

local Timing = table.freeze({
	FLASH = 0.28,
	FLASH_PEAK = 0.9,
	RING = 0.4,
	RING_REACH = 10,
	RING_LINE = 2,
	-- The light along the parts once full, a part this far after the one before, each this long.
	RUN_STEP = 0.05,
	RUN = 0.3,
	-- A chip's flight: out against drag, falling, fading over its last half.
	CHIP_LIFE = 0.65,
	CHIP_DRAG = 4,
	CHIP_FALL = 260,
	CHIP_SPIN = 400,
})
SegmentBar.Timing = Timing

export type TSpec = {
	Width: number,
	Now: () -> number,
	-- The goal (the whole), the count shown (may run between whole ones) and where the fill is going.
	Of: () -> number,
	Count: () -> number,
	Goal: () -> number,
	-- When the fill reached `count` on this showing (nil: it did not, here): a part is struck when it fills.
	TimeOf: (count: number) -> number?,
	-- When it became full on this showing (nil: not here).
	FullAt: () -> number?,
	ZIndex: number?,
}

-- How many parts a goal is cut into.
function SegmentBar.PartsOf(goal: number): number
	return if goal <= 10 then math.max(goal, 1) else 5
end

-- A punch that falls back with no overshoot: 1 at `at`, gone `length` later.
local function punch(now: number, at: number?, length: number): number
	if not at then return 0 end
	local t = (now - at) / length
	if t < 0 or t > 1 then return 0 end
	return (1 - t) * (1 - t)
end

-- One square chip thrown off a struck part (`index` gives it its own angle and speed), from `at` px in the part.
local function chip(spec: TSpec, struckAt: () -> number?, at: () -> Vector2, index: number, zIndex: number): Frame
	local angle = math.rad(-90 + ((index * 53) % 120 - 60))
	local speed = 160 + (index * 37) % 140
	local function age(): number?
		local born = struckAt()
		if not born then return nil end
		local t = spec.Now() - born
		return if t >= 0 and t < Timing.CHIP_LIFE then t else nil
	end

	return create("Frame")({
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = QuestLook.BAR_FILLING:Lerp(Palette.White, Look.CHIP_LIGHT),
		BorderSizePixel = 0,
		ZIndex = zIndex + 4,
		Size = UDim2.fromOffset(Look.CHIP, Look.CHIP),
		Visible = function()
			return age() ~= nil
		end,
		Position = function()
			local t = age() or 0
			local from = at()
			local reach = speed / Timing.CHIP_DRAG * (1 - math.exp(-Timing.CHIP_DRAG * t))
			return UDim2.fromOffset(
				from.X + math.cos(angle) * reach,
				from.Y + math.sin(angle) * reach + Timing.CHIP_FALL * t * t
			)
		end,
		Rotation = function()
			return (age() or 0) * Timing.CHIP_SPIN * (if index % 2 == 0 then 1 else -1)
		end,
		BackgroundTransparency = function()
			return math.clamp(((age() or 0) / Timing.CHIP_LIFE - 0.5) / 0.5, 0, 1)
		end,
	})
end

-- The house bars' fill: flat, a lighter strip along its top.
local function twoTone(color: () -> Color3): UIGradient
	return create("UIGradient")({
		Rotation = 90,
		Color = function()
			local base = color()
			local light = base:Lerp(Palette.White, Look.STRIP_LIGHT)
			return ColorSequence.new({
				ColorSequenceKeypoint.new(0, light),
				ColorSequenceKeypoint.new(Look.STRIP, light),
				ColorSequenceKeypoint.new(Look.STRIP + 0.01, base),
				ColorSequenceKeypoint.new(1, base),
			})
		end,
	})
end

-- The bar, its top left placed by `props`.
function SegmentBar.Build(spec: TSpec, props: { [any]: any }?): Frame
	local zIndex = spec.ZIndex or 4
	local height = SegmentBar.HEIGHT
	local parts = derive(function(): number
		return SegmentBar.PartsOf(spec.Of())
	end)
	local partWidth = derive(function(): number
		local count = parts()
		return (spec.Width - (count - 1) * Look.GAP) / count
	end)
	local color = derive(function(): Color3
		return if spec.Count() >= spec.Of() then QuestLook.BAR_FULL else QuestLook.BAR_FILLING
	end)
	local indexes = derive(function(): { number }
		local list = table.create(parts())
		for index = 1, parts() do
			list[index] = index
		end
		return list
	end)

	local pieces = vide.indexes(indexes, function(_, index: number)
		local function leftOf(): number
			return (index - 1) * (partWidth() + Look.GAP)
		end
		-- How full this part is at `value`, 0 to 1.
		local function fillOf(value: number): number
			return math.clamp(value / spec.Of() * parts() - (index - 1), 0, 1)
		end
		local function struckAt(): number?
			return spec.TimeOf(index / parts() * spec.Of())
		end
		local function runAt(): number?
			local full = spec.FullAt()
			return if full then full + Timing.RUN_STEP * (index - 1) else nil
		end
		local chips = table.create(Look.CHIPS)
		for k = 1, Look.CHIPS do
			chips[k] = chip(spec, struckAt, function(): Vector2
				return Vector2.new(partWidth() * k / (Look.CHIPS + 1), 2)
			end, index * Look.CHIPS + k, zIndex)
		end

		return create("Frame")({
			Name = `Part{index}`,
			Position = function()
				return UDim2.fromOffset(math.round(leftOf()), 0)
			end,
			Size = function()
				return UDim2.fromOffset(math.round(partWidth()), height)
			end,
			BackgroundColor3 = Look.TRACK,
			BorderSizePixel = 0,
			ZIndex = zIndex,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
			create("Frame")({
				Name = "Trail",
				Size = function()
					return UDim2.fromScale(fillOf(spec.Goal()), 1)
				end,
				BackgroundColor3 = QuestLook.BAR_FILLING:Lerp(Palette.White, Look.TRAIL_LIGHT),
				BackgroundTransparency = function()
					return if spec.Goal() > spec.Count() + 1e-3 then Look.TRAIL else 1
				end,
				BorderSizePixel = 0,
				ZIndex = zIndex,
				create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
			}),
			create("Frame")({
				Name = "Fill",
				Size = function()
					return UDim2.fromScale(fillOf(spec.Count()), 1)
				end,
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = zIndex + 1,
				create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
				twoTone(color),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = zIndex + 2,
				-- The clock is read only for a part struck or lit on this showing: a bar at rest follows no tick.
				BackgroundTransparency = function()
					local struck, run = struckAt(), runAt()
					if not struck and not run then return 1 end
					local now = spec.Now()
					local strike = math.max(punch(now, struck, Timing.FLASH), punch(now, run, Timing.RUN))
					return 1 - Timing.FLASH_PEAK * strike
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
			}),
			-- The ring a struck part throws: its own shape grown by px on every side.
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = zIndex + 3,
				Visible = function()
					local at = struckAt()
					if not at then return false end
					local t = (spec.Now() - at) / Timing.RING
					return t > 0 and t < 1
				end,
				Size = function()
					local at = struckAt()
					local t = if at then Progress(spec.Now(), at, Timing.RING) else 0
					local px = 2 * math.round(Timing.RING_REACH * Motion.Out(t))
					return UDim2.new(1, px, 1, px)
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER + 2) }),
				create("UIStroke")({
					Color = function()
						return color():Lerp(Palette.White, 0.4)
					end,
					Thickness = Timing.RING_LINE,
					Transparency = function()
						local at = struckAt()
						local t = if at then Progress(spec.Now(), at, Timing.RING) else 1
						return 0.1 + 0.9 * t
					end,
				}),
			}),
			chips,
		})
	end)

	return create("Frame")({
		Name = "Bar",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(spec.Width, height),
		ZIndex = zIndex,
		pieces,
		-- The head: a white block at the fill's end while it is part way.
		create("Frame")({
			Name = "Head",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = zIndex + 3,
			Size = UDim2.fromOffset(Look.HEAD, height + 4),
			Visible = function()
				local share = spec.Count() / spec.Of()
				return share > 0 and share < 1
			end,
			Position = function()
				local count = parts()
				local share = spec.Count() / spec.Of()
				local part = math.min(math.floor(share * count), count - 1)
				local inPart = share * count - part
				return UDim2.fromOffset(math.round(part * (partWidth() + Look.GAP) + inPart * partWidth()), height / 2)
			end,
		}),
		props,
	})
end

return SegmentBar
