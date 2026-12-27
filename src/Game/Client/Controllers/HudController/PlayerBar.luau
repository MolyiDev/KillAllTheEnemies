--!nonstrict
-- A player's health bar: over your head (Overhead), over a squadmate's (Teammates) and in first person's corner
-- (Hotbar). The look of the game's buttons (Components.GLOSS): a lit top, a deep foot, a light in its glass, going from
-- green through gold to pink as it empties. The bars of things the squad keeps alive are HealthBar's.
-- It is cut into parts of one bought HEALTH each (healthUpgrades.GAIN), so its parts tell how far it is upgraded: every
-- part has the bar's own corners at its top and foot and a line as thick as the rim between it and the next.
-- What moves, on BarJuice's chase: a blow leaves the bite white hot, cooling to an ember as it burns back, and throws
-- sparks off it; health given back runs a light along the bar and sends up plus signs; under a third it breathes; a
-- bought level lands as a white part at its end that turns gold, then into health.
-- Everything inside is a plain rectangle under the rim, whose own corners cut it: no piece can end square at an end of
-- the bar, and nothing needs a clipping window.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local healthUpgrades = require(ReplicatedStorage.Shared.Utils.healthUpgrades)
local BarJuice = require(script.Parent.BarJuice)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local untrack = vide.untrack
local GLOSS = Components.GLOSS
local WHITE = Theme.Palette.White

-- What is outside two rounded corners that meet (Assets/ui/health_bar/corners.png), white: CORNERS_RADIUS px corners.
local CORNERS = "rbxassetid://117275879115957"
local CORNERS_RADIUS = 16
local SOFT = "rbxassetid://131076345923453"

-- The bar's corner and rim, and the corner the rim leaves inside it, which every part takes.
local CORNER = 6
local RIM = 2
local PART_CORNER = CORNER - RIM
-- The line between two parts, as thick as the rim.
local SEAM = RIM
-- Health a part. What is left over at the end (worn pieces add 25 or 30) is a part of its own from LEAST up: any less is
-- drawn with the part before it.
local PART = healthUpgrades.GAIN
local LEAST = PART / 2
local MOST_PARTS = math.ceil(
	(healthUpgrades.BASE + healthUpgrades.GAIN * healthUpgrades.MAX_LEVEL + EquipmentCore.MOST_MAX_HEALTH) / PART
)

local INK = Color3.fromRGB(4, 3, 12)
local WELL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(8, 6, 20)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 15, 42)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(38, 29, 74)),
})
-- Where a face's ramp has its middle colour.
local FACE_MIDDLE = 0.42
-- The bite cools from white to an ember: its top and foot.
local EMBER_TOP = Color3.fromRGB(255, 172, 74)
local EMBER_FOOT = Color3.fromRGB(214, 44, 60)
local SPARK = Color3.fromRGB(255, 160, 66)
-- A new part goes from gold to green through these: the two mixed straight are olive.
local LIME = table.freeze({
	Top = Color3.fromRGB(232, 255, 186),
	Mid = Color3.fromRGB(188, 246, 104),
	Bottom = Color3.fromRGB(98, 190, 72),
})

-- Seconds. LEVEL is a landed level's whole show, over before its clock stops (HealthUpgrade.Timing.TOTAL).
local EMBER_SECONDS = 0.5
local BREATH_SECONDS = 1.05
local SHEEN_SECONDS = 0.55
local LEVEL_SECONDS = 1.35
-- How many steps the breath, a bite's cooling and a spark's take.
local BREATH_STEPS = 16
local EMBER_STEPS = 8
local SPARK_STEPS = 6
local THUMP = 0.1
local THUMP_SECONDS = 0.45
local ECHO_SECONDS = 0.5
local ECHO_REACH = 18
-- The plus signs of a heal: how many and how long each climbs, the wait between two, and the drag on them.
local PLUS = table.freeze({ OWN = 5, MATE = 2, PER_SHARE = 9, LIFE = 0.85, WAIT = 0.07, SPEED = 52, DRAG = 1.4 })
local PLUS_SECONDS = PLUS.LIFE + PLUS.OWN * PLUS.WAIT

local PlayerBar = {}

-- The share of its health a bar starts to breathe under.
PlayerBar.LOW = 0.34
-- How long the clock must run past the last blow or heal.
PlayerBar.MOTION_SECONDS = PLUS_SECONDS
-- And past a landed level: a little over its show, so its last frame is drawn.
PlayerBar.LEVEL_SECONDS = LEVEL_SECONDS + 0.2

-- What one bar draws: its size in px, its track (stepped by its owner through BarJuice), its whole length in health, the
-- health it grows to as a bought level lands in it, and seconds since the last one did (PlayerBar.Landed: negative on
-- its way). IsShown is for a bar that can be out of sight (your own by the view, a squadmate's off the
-- screen): then it hears of no blow or level.
export type TBar = {
	Width: number,
	Height: number,
	Track: Types.TBarTrack,
	Max: () -> number,
	MaxHealth: () -> number,
	Landed: () -> number,
	IsShown: (() -> boolean)?,
	IsMate: boolean?,
}

-- Whether a body with `health` of `max` breathes: state.Breath runs while one does.
function PlayerBar.IsLow(health: number, max: number): boolean
	return health > 0 and health < max * PlayerBar.LOW
end

local function smooth(from: number, to: number, x: number): number
	local t = math.clamp((x - from) / (to - from), 0, 1)
	return t * t * (3 - 2 * t)
end

-- 1 at a gesture's start, falling away over `seconds`; 0 before it.
local function pulse(age: number, seconds: number): number
	if age < 0 then return 0 end
	local k = math.max(1 - age / seconds, 0)
	return k * k
end

-- Green, gold, then pink: each held through its own stretch of the bar, as green faded straight into pink is grey.
local function tone(share: number, key: string): Color3
	local low = GLOSS.Pink[key]:Lerp(GLOSS.Gold[key], smooth(0.24, 0.36, share))
	return low:Lerp(GLOSS.Go[key], smooth(0.5, 0.64, share))
end

local function ramp(top: Color3, middle: Color3, foot: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(FACE_MIDDLE, middle),
		ColorSequenceKeypoint.new(1, foot),
	})
end

-- `k` (0 to 1) in `count` steps: a fade nobody can tell from a smooth one, written far fewer times.
local function stepped(k: number, count: number): number
	return math.round(k * count) / count
end

-- Seconds since `at`, held at `seconds`, where it stops reading the clock until `at` moves.
local function since(clock: () -> number, at: () -> number, seconds: number): () -> number
	return derive(function(): number
		local from = at()
		if untrack(clock) - from >= seconds then return seconds end
		return math.clamp(clock() - from, 0, seconds)
	end)
end

local function sparkColor(t: number): Color3
	local age = stepped(t, SPARK_STEPS)
	return WHITE:Lerp(SPARK, smooth(0, 0.35, age)):Lerp(EMBER_FOOT, smooth(0.45, 1, age))
end

-- The light along a face's top.
local function lip(): Frame
	return Components.Hairline(1, WHITE, 0.2, { Name = "Lip", Size = UDim2.new(1, 0, 0, 1), ZIndex = 2 })
end

-- The plus signs a heal sends up from the stretch it gave.
local function pluses(state: Types.THudState, bar: TBar, track: Types.TBarTrack): { Frame }
	local age = since(state.Now, track.GivenAt, PLUS_SECONDS)
	local most = if bar.IsMate then PLUS.MATE else PLUS.OWN
	local made = table.create(most)
	for index = 1, most do
		-- Its size, how thick its strokes are and how far each arm stands out of the upright one, in whole px.
		local side = bar.Height * (0.36 + 0.16 * (index * 0.618 % 1))
		local thick = math.max(math.round(side / 3), 2)
		local arm = math.max(math.round((side - thick) / 2), 1)
		-- 0 to 1 over its climb: 0 before it, and for one this heal is too small for.
		local climb = derive(function(): number
			if index > math.max(math.ceil(track.Given() * PLUS.PER_SHARE), 2) then return 0 end
			return math.clamp((age() - index * PLUS.WAIT) / PLUS.LIFE, 0, 1)
		end)
		local transparency = function(): number
			local t = climb()
			return 1 - smooth(0, 0.08, t) * (1 - smooth(0.6, 1, t))
		end
		local function stroke(x: number, width: number, height: number): Frame
			return create("Frame")({
				Name = "Plus",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x, 0),
				Size = UDim2.fromOffset(width, height),
				BackgroundColor3 = GLOSS.Go.Edge,
				BackgroundTransparency = transparency,
				BorderSizePixel = 0,
			})
		end
		made[index] = create("Frame")({
			Name = "PlusHolder",
			BackgroundTransparency = 1,
			ZIndex = 8,
			Visible = function()
				local t = climb()
				return t > 0 and t < 1
			end,
			Position = function()
				local rise = PLUS.SPEED * (1 - math.exp(-PLUS.DRAG * climb() * PLUS.LIFE)) / PLUS.DRAG
				local along = track.GivenTo() - track.Given() * ((index * 0.382 + 0.2) % 1)
				return UDim2.new(along, 0, 0, -math.round(RIM + side / 2 + rise))
			end,
			-- Three pieces that never overlap: see-through as they fade, a cross of two shows its middle twice.
			stroke(0, thick, thick + 2 * arm),
			stroke(-(thick + arm) / 2, arm, thick),
			stroke((thick + arm) / 2, arm, thick),
		})
	end
	return made
end

-- Seconds since a level landed (`at`), for TBar.Landed. Derived, so the bar is not worked out again on the frames the
-- clock runs for something else.
function PlayerBar.Landed(clock: () -> number, at: () -> number): () -> number
	return derive(function(): number
		return math.min(clock() - at(), LEVEL_SECONDS)
	end)
end

-- Your own bar, `width` by `height` px.
function PlayerBar.Own(
	state: Types.THudState,
	width: number,
	height: number,
	isShown: () -> boolean,
	props: { [any]: any }
): Frame
	local vital = state.Vital
	return PlayerBar.Build(state, {
		Width = width,
		Height = height,
		Track = state.HealthTrack,
		Max = state.BarMax,
		MaxHealth = state.MaxHealth,
		Landed = PlayerBar.Landed(vital.Clock, vital.LandAt),
		IsShown = isShown,
	}, props)
end

function PlayerBar.Build(state: Types.THudState, bar: TBar, props: { [any]: any }): Frame
	local barMax, isShown = bar.Max, bar.IsShown
	local track, levelAge = bar.Track, bar.Landed
	if isShown then
		track = BarJuice.WhileShown(track, isShown)
		levelAge = derive(function(): number
			return if isShown() then bar.Landed() else LEVEL_SECONDS
		end)
	end
	local innerWidth, innerHeight = bar.Width - 2 * RIM, bar.Height - 2 * RIM

	-- Derived: every piece reads these, and they are worked out once a change. Lengths are whole px.
	local share = derive(function(): number
		local max = barMax()
		return if max > 0 then math.clamp(track.Fill() / max, 0, 1) else 0
	end)
	local fillWidth = derive(function(): number
		return math.round(innerWidth * share())
	end)
	local ghostWidth = derive(function(): number
		local max = barMax()
		local ghost = if max > 0 then math.clamp(track.Ghost() / max, 0, 1) else 0
		return math.max(math.round(innerWidth * ghost), fillWidth())
	end)
	local face = derive(function(): ColorSequence
		return ramp(tone(share(), "Top"), tone(share(), "Mid"), tone(share(), "Bottom"))
	end)
	local mid = derive(function(): Color3
		return tone(share(), "Mid")
	end)

	local flash, flare = BarJuice.Lights(state, track)
	local hitAge = since(state.Now, track.HitAt, EMBER_SECONDS)
	-- How far the last bite has cooled, 0 to 1.
	local ember = derive(function(): number
		return stepped(smooth(0.05, EMBER_SECONDS, hitAge()), EMBER_STEPS)
	end)
	local healed = since(state.Now, track.GivenAt, SHEEN_SECONDS)
	local isLow = derive(function(): boolean
		return PlayerBar.IsLow(share(), 1) and (not isShown or isShown())
	end)
	-- 0 at rest; under PlayerBar.LOW, up and back once a breath.
	local breath = derive(function(): number
		if not isLow() then return 0 end
		local depth = 1 - smooth(0.26, PlayerBar.LOW, share())
		return stepped(depth * (0.5 - 0.5 * math.cos(state.Breath() * 2 * math.pi / BREATH_SECONDS)), BREATH_STEPS)
	end)
	-- The health the parts are told by: a level's new part is there from the frame it lands, while the bar still grows.
	local wholeMax = derive(function(): number
		return if levelAge() >= 0 then bar.MaxHealth() else barMax()
	end)
	local seams = table.create(MOST_PARTS - 1)
	for index = 1, MOST_PARTS - 1 do
		local at = function(): number
			return math.round(innerWidth * index * PART / math.max(barMax(), 1))
		end
		seams[index] = create("ImageLabel")({
			Name = "Seam",
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Image = CORNERS,
			ImageColor3 = INK,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(CORNERS_RADIUS, CORNERS_RADIUS, CORNERS_RADIUS + 2, 2 * CORNERS_RADIUS),
			SliceScale = PART_CORNER / CORNERS_RADIUS,
			Size = UDim2.new(0, 2 * PART_CORNER + SEAM, 1, 0),
			ZIndex = 5,
			Position = function()
				return UDim2.fromOffset(at(), 0)
			end,
			Visible = function()
				return index * PART <= wholeMax() - LEAST and at() + PART_CORNER < innerWidth
			end,
			Components.Hairline(SEAM, INK, 0, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.new(0, SEAM, 1, 0),
			}, true),
		})
	end

	-- The light crossing the health: where it is, 0 to 1, as health comes back or a level lands.
	local sheen = derive(function(): number
		local age = levelAge()
		return (if age >= 0 and age < SHEEN_SECONDS then age else healed()) / SHEEN_SECONDS
	end)

	-- The part a level just added: whether it is showing, and where it starts (at the last seam).
	local isNewPartUp = derive(function(): boolean
		return levelAge() >= 0 and levelAge() < LEVEL_SECONDS
	end)
	local newPartFrom = derive(function(): number
		local health = PART * math.floor((wholeMax() - LEAST) / PART)
		return math.round(innerWidth * math.min(health / math.max(barMax(), 1), 1))
	end)
	-- White as it lands, gold, then what the health is.
	local function hue(key: string): Color3
		local age = levelAge()
		local cool = smooth(0.7, 1.3, age)
		local gold = WHITE:Lerp(GLOSS.Gold[key], smooth(0.12, 0.4, age))
		return gold:Lerp(LIME[key], math.min(cool * 2, 1)):Lerp(tone(share(), key), math.max(cool * 2 - 1, 0))
	end
	-- The ring a landed level throws off the bar: 0 to 1 as it runs out.
	local echo = derive(function(): number
		return math.clamp(levelAge() / ECHO_SECONDS, 0, 1)
	end)

	return create("Frame")({
		Name = "PlayerBar",
		-- Its thump grows it from here.
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(bar.Width, bar.Height),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Components.Corner(CORNER),
		create("UIGradient")({ Rotation = 90, Color = WELL }),
		create("UIScale")({
			Scale = function()
				return 1 + THUMP * pulse(levelAge(), THUMP_SECONDS)
			end,
		}),
		create("UIShadow")({
			BlurRadius = UDim.new(0, 14),
			Color = mid,
			Transparency = function()
				return 0.62 - 0.35 * breath() - 0.3 * flash()
			end,
		}),
		create("Frame")({
			Name = "Echo",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 0,
			Visible = function()
				return echo() > 0 and echo() < 1
			end,
			Size = function()
				local reach = 2 * math.round(ECHO_REACH * Motion.Decelerate(echo()))
				return UDim2.new(1, reach, 1, reach)
			end,
			Components.Corner(CORNER),
			create("UIStroke")({
				Color = GLOSS.Gold.Edge,
				Thickness = 3,
				Transparency = function()
					return smooth(0.15, 1, echo())
				end,
			}),
		}),
		create("Frame")({
			Name = "Ghost",
			Position = UDim2.fromOffset(RIM, RIM),
			Size = function()
				return UDim2.fromOffset(ghostWidth(), innerHeight)
			end,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 2,
			Visible = function()
				return ghostWidth() > fillWidth()
			end,
			create("UIGradient")({
				Rotation = 90,
				Color = function()
					local top, foot = GLOSS.Go.Edge, GLOSS.Go.Top
					if not track.IsHealing() then
						local k = ember()
						top, foot = WHITE:Lerp(EMBER_TOP, k), WHITE:Lerp(EMBER_FOOT, k)
					end
					return ramp(top, top:Lerp(foot, 0.4), foot)
				end,
			}),
		}),
		create("Frame")({
			Name = "Fill",
			Position = UDim2.fromOffset(RIM, RIM),
			Size = function()
				return UDim2.fromOffset(fillWidth(), innerHeight)
			end,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 3,
			create("UIGradient")({ Rotation = 90, Color = face }),
			create("Frame")({
				Name = "Glass",
				Size = UDim2.fromScale(1, 0.62),
				BackgroundColor3 = WHITE,
				BorderSizePixel = 0,
				create("UIGradient")({
					Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.5),
						NumberSequenceKeypoint.new(0.45, 0.78),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
			}),
			lip(),
			create("Frame")({
				Name = "Wash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = WHITE,
				BorderSizePixel = 0,
				ZIndex = 3,
				BackgroundTransparency = function()
					return 1 - math.min(0.85 * flash() + 0.8 * pulse(levelAge(), 0.4), 1)
				end,
			}),
			create("Frame")({
				Name = "Sheen",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = WHITE,
				BorderSizePixel = 0,
				ZIndex = 4,
				Visible = function()
					return sheen() > 0 and sheen() < 1
				end,
				create("UIGradient")({
					Rotation = 14,
					Offset = function()
						return Vector2.new(1.4 * sheen() - 0.7, 0)
					end,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.35, 1),
						NumberSequenceKeypoint.new(0.5, 0.25),
						NumberSequenceKeypoint.new(0.65, 1),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
			}),
		}),
		-- Up or not is asked first, so a blow writes nothing on it between levels.
		create("Frame")({
			Name = "NewPart",
			Position = function()
				return UDim2.fromOffset(RIM + newPartFrom(), RIM)
			end,
			Size = function()
				if not isNewPartUp() then return UDim2.new() end
				return UDim2.fromOffset(math.max(fillWidth() - newPartFrom(), 0), innerHeight)
			end,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 4,
			Visible = function()
				return isNewPartUp() and fillWidth() > newPartFrom()
			end,
			create("UIGradient")({
				Rotation = 90,
				Color = function()
					if not isNewPartUp() then return WELL end
					return ramp(hue("Top"), hue("Mid"), hue("Bottom"))
				end,
			}),
			lip(),
		}),
		create("Frame")({
			Name = "Inside",
			Position = UDim2.fromOffset(RIM, RIM),
			Size = UDim2.fromOffset(innerWidth, innerHeight),
			BackgroundTransparency = 1,
			ZIndex = 5,
			seams,
		}),
		Components.Border(CORNER, {
			{
				Name = "Rim",
				Px = RIM,
				Color = function()
					return INK:Lerp(WHITE, 0.5 * flash()):Lerp(GLOSS.Pink.Mid, 0.75 * breath())
				end,
			},
		}, 6),
		-- What a blow and a heal throw, and the light on the cut: over the rim.
		create("Frame")({
			Name = "Over",
			Position = UDim2.fromOffset(RIM, RIM),
			Size = UDim2.fromOffset(innerWidth, innerHeight),
			BackgroundTransparency = 1,
			ZIndex = 9,
			-- On the cut, while a blow's light lasts.
			create("Frame")({
				Name = "CutLight",
				BackgroundTransparency = 1,
				Visible = function()
					return flare() > 0
				end,
				Position = function()
					return if flare() > 0 then UDim2.new(0, fillWidth(), 0.5, 0) else UDim2.new()
				end,
				create("ImageLabel")({
					Name = "Bloom",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Image = SOFT,
					ImageColor3 = function()
						return if flare() > 0 then mid():Lerp(WHITE, 0.35) else WHITE
					end,
					ImageTransparency = function()
						return 1 - 0.8 * flare()
					end,
					Size = function()
						local k = flare()
						return UDim2.fromOffset(innerHeight * (1 + 2.2 * k), innerHeight * (1.2 + 2.6 * k))
					end,
				}),
				create("Frame")({
					Name = "Line",
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = WHITE,
					BackgroundTransparency = function()
						return 1 - flare()
					end,
					BorderSizePixel = 0,
					Size = function()
						return UDim2.fromOffset(3, innerHeight * (1 + 0.75 * flare()))
					end,
					ZIndex = 2,
					Components.Corner(2),
				}),
			}),
			BarJuice.Chips(state, track, {
				PerBlow = if bar.IsMate then 3 else 5,
				SharePerChip = 0.025,
				Size = if bar.IsMate then 4 else 6,
				SpeedMin = 80,
				SpeedMax = 200,
				Gravity = 90,
				Life = 0.5,
				IsAcrossBite = true,
				Paint = sparkColor,
			}),
			pluses(state, bar, track),
		}),
		props,
	})
end

return PlayerBar
