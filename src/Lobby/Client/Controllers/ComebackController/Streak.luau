--!nonstrict
-- The streak that slipped, on the WELCOME BACK screen: two weeks of the daily rewards, the one they are back in over the
-- one they left in, so a week back is straight up. Its flame stands on the day they left on, hops to the day it slipped
-- to and is struck white there, YOUR STREAK IS SAFE slammed over it, and the days it passed over light up to be won
-- again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local Cards = require(script.Parent.Parent.DailyRewardsController.Cards)
local Pieces = require(script.Parent.Pieces)
local Timing = require(script.Parent.Timing)
local burstPieces = require(script.Parent.Parent.Parent.Utils.burstPieces)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Open = Timing.Open
local LANDS = Timing.LANDS
local WEEK = DailyRewardsCore.WEEK
local CENTRE = Vector2.new(0.5, 0.5)

local Layout = table.freeze({
	SIZE = Vector2.new(1050, 226),
	TILE = Vector2.new(130, 84),
	PITCH = Vector2.new(141, 96),
	TOP = 27,
})
local LEFT = (Layout.SIZE.X - (WEEK - 1) * Layout.PITCH.X - Layout.TILE.X) / 2

local Streak = {}

-- The middle of day `day`'s tile on the card, the first of them day `first`.
local function tileAt(first: number, day: number): Vector2
	local column, row = (day - first) % WEEK, (day - first) // WEEK
	return Vector2.new(
		math.round(LEFT + column * Layout.PITCH.X + Layout.TILE.X / 2),
		Layout.TOP + row * Layout.PITCH.Y + Layout.TILE.Y / 2
	)
end

-- One day: claimed (dimmed, ticked), to come, or, once the flame is on it, today's (green). The days it hopped back over
-- open again one after another.
local function tile(open: () -> number, first: number, from: number, to: number, day: number): Frame
	local slot = (day - first) % WEEK + 1
	local row = (day - first) // WEEK + 1
	local accent = Cards.ACCENTS[slot]
	local at = tileAt(first, day)
	local dealtAt = Open.CARD + 0.1 + 0.025 * (slot + row)
	local isToday = day == to
	local gun = DailyRewardsCore.GunOf(day)
	local isPassed = day >= to and day < from
	local opensAt = if isToday then LANDS else LANDS + Open.AGAIN + Open.AGAIN_STEP * (day - to)
	local claimed = derive(function(): number
		if day < to then return 1 end
		if not isPassed then return 0 end
		return 1 - Progress(open(), opensAt, 0.16)
	end)
	local flash = derive(function(): number
		return if isPassed then Timing.Struck(open(), opensAt, 0.4) else 0
	end)
	local isGreen = derive(function(): boolean
		return isToday and open() >= LANDS
	end)

	return create("Frame")({
		Name = `Day{day}`,
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(Layout.TILE.X, Layout.TILE.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return open() > dealtAt
		end,
		ZIndex = if isToday then 5 else 4,
		create("UIScale")({
			Scale = function()
				local grown = Motion.Decelerate(Progress(open(), dealtAt, 0.26))
				return math.max(0.01, grown) * (1 + (if isToday then 0.18 else 0.1) * flash())
			end,
		}),
		Components.Card({
			Accent = function()
				if isGreen() then return Palette.Green end
				return accent:Lerp(Color3.fromRGB(70, 62, 100), 0.65 * claimed())
			end,
			Tint = function()
				return if isGreen() then 0.55 else 0.32 - 0.2 * claimed()
			end,
			Edge = 2,
			GlowTransparency = function()
				if isGreen() then return 0.25 end
				return math.min(1, 0.85 + 0.15 * claimed()) - 0.45 * flash()
			end,
		}, { Name = "Card", Size = UDim2.fromScale(1, 1) }),
		Lettered.Words({
			Name = "Number",
			Position = UDim2.fromOffset(10, 6),
			Text = tostring(day),
			IsVerbatim = true,
			Size = 26,
			Color = function()
				return if isGreen() then Palette.Green elseif claimed() > 0.5 then Palette.Lavender else accent
			end,
			ZIndex = 4,
		}),
		Components.Picture(if gun then gun.Icon else Cards.PICTURES[slot], {
			Name = "Picture",
			AnchorPoint = CENTRE,
			Position = UDim2.new(1, -46, 0.5, 2),
			Size = Components.PictureBox(60),
			ImageTransparency = function()
				return 0.65 * claimed()
			end,
			ZIndex = 3,
		}),
		if day < from
			then Lettered.Picture({
				Name = "Tick",
				Picture = EIcons.Check,
				Longest = 40,
				LetterSize = 26,
				IsLetter = true,
				Color = Palette.Green,
				AnchorPoint = CENTRE,
				Position = UDim2.new(1, -46, 0.5, 2),
				ImageTransparency = function()
					return 1 - claimed()
				end,
				ZIndex = 5,
			})
			else nil,
		-- The days to win again wear a white line.
		if isPassed and not isToday
			then create("Frame")({
				Name = "AgainLine",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
				create("UIStroke")({
					Color = Palette.White,
					Thickness = 2,
					Transparency = function()
						return 1 - 0.75 * (1 - claimed())
					end,
				}),
			})
			else nil,
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			Visible = function()
				return flash() > 0.01
			end,
			BackgroundTransparency = function()
				return 1 - 0.8 * flash()
			end,
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
		}),
	})
end

-- The streak's flame: dropped onto the day they left on, it gathers itself, hops up a week in a bow and is struck white
-- as it lands, burning in the day's own corner.
local function flame(open: () -> number, start: Vector2, goal: Vector2): { Instance }
	local perch = Vector2.new(-37, 15)
	local from, to = start + perch, goal + perch
	local function along(late: number): (number, Vector2)
		local t = Progress(open() - late, Open.HOP, Open.HOP_SECONDS)
		local at = from:Lerp(to, Motion.Out(t))
		local bow = math.sin(math.pi * t)
		return t, Vector2.new(at.X - 96 * bow, at.Y - 26 * bow)
	end
	local pieces: { Instance } = {}
	for index = 1, 6 do
		pieces[index] = create("Frame")({
			Name = "Spark",
			AnchorPoint = CENTRE,
			Position = function()
				local _, at = along(0.035 * index)
				return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
			end,
			Size = UDim2.fromOffset(26 - 3 * index, 26 - 3 * index),
			BackgroundColor3 = if index % 2 == 0 then Palette.White else Palette.Gold,
			BorderSizePixel = 0,
			Visible = function()
				local t = along(0.035 * index)
				return t > 0 and t < 1
			end,
			ZIndex = 10,
		})
	end
	pieces[7] = Lettered.Picture({
		Name = "Flame",
		Picture = EIcons.Hot,
		Longest = 54,
		LetterSize = 40,
		Color = Palette.Gold,
		Tint = function()
			local t = along(0)
			local lit = math.max(
				Timing.Struck(open(), Open.FLAME + 0.14, 0.3),
				Timing.Struck(open(), LANDS, 0.5),
				Motion.Bump(t)
			)
			return Palette.Gold:Lerp(Palette.White, lit)
		end,
		AnchorPoint = CENTRE,
		Position = function()
			local fall = 1 - Motion.Accelerate(Progress(open(), Open.FLAME, 0.14))
			local _, at = along(0)
			return UDim2.fromOffset(math.round(at.X), math.round(at.Y - 26 * fall))
		end,
		Visible = function()
			return open() > Open.FLAME
		end,
		ZIndex = 11,
		create("UIScale")({
			Scale = function()
				local t = along(0)
				return 1
					- 0.26 * Motion.Bump(Progress(open(), Open.HOP - Open.CROUCH, 0.22))
					+ 1 * Motion.Bump(t)
					+ 0.6 * Timing.Struck(open(), LANDS, 0.42)
					+ 1.3 * (1 - Motion.Accelerate(Progress(open(), Open.FLAME, 0.14)))
					+ 0.4 * Timing.Struck(open(), Open.FLAME + 0.14, 0.24)
			end,
		}),
	})
	return pieces
end

-- The words on the card's top edge: where they left, until the flame lands and SAFE is slammed over it.
local function words(open: () -> number, from: number): { Instance }
	local top = UDim2.new(0.5, 0, 0, 2)
	return {
		Stamp.Build({
			Text = Translate.F("YOU LEFT ON DAY {day}", { day = from }),
			AutoLocalize = false,
			IsHeader = true,
			Accent = Palette.Lavender,
			IsInk = true,
			Fall = function()
				if open() >= LANDS then return 0 end
				return Progress(open(), Open.CARD + 0.24, Stamp.Timing.FALL)
			end,
			Struck = function(seconds: number): number
				return Progress(open(), Open.CARD + 0.24 + Stamp.LANDS_AFTER, seconds)
			end,
			ZIndex = 8,
		}, { Position = top }),
		Stamp.Build({
			Text = "YOUR STREAK IS SAFE",
			IsHeader = true,
			Accent = Palette.Green,
			IsInk = true,
			Scale = 1.4,
			Fall = function()
				return Progress(open(), Timing.SAFE, Stamp.Timing.FALL)
			end,
			Struck = function(seconds: number): number
				return Progress(open(), Timing.SAFE + Stamp.LANDS_AFTER, seconds)
			end,
			ZIndex = 12,
		}, { Position = top }),
	}
end

-- The card, its middle at `center`: from day `from` to day `to`, a week before it.
function Streak.Build(open: () -> number, from: number, to: number, center: Vector2): Frame
	local first = (to - 1) // WEEK * WEEK + 1
	local tiles = table.create(2 * WEEK)
	for index = 1, 2 * WEEK do
		tiles[index] = tile(open, first, from, to, first + index - 1)
	end
	local goal = tileAt(first, to)

	return Pieces.WideCard({
		Name = "Streak",
		Accent = Palette.Green,
		Center = center,
		Size = Layout.SIZE,
		Since = open,
		BornAt = Open.CARD,
		ZIndex = 5,
		Content = {
			tiles,
			burstPieces.Burst({
				Since = open,
				At = LANDS,
				Center = goal,
				Size = 190,
				Color = Palette.Green,
				Chips = 26,
				Glow = 0.8,
				ZIndex = 9,
			}),
			flame(open, tileAt(first, from), goal),
			words(open, from),
		},
	})
end

return table.freeze(Streak)
