-- The meteor shower's panel (EventsController.Meteor.Bar, fed by HudController's syncMeteor): up for the whole shower
-- (EventPanel), as the treasure hunt's is. The meteor streaks into its corner, and every meteor that comes down after
-- thumps the panel and its count. Its row holds a crystal for each one the shower brings: a silhouette while it is
-- still in the sky, punched in lit as it comes up, beating faster and faster over its fuse (drawn under it, running
-- red) as it waits to be mined, jolted at every chip, stamped with a gold check when mined out and burnt red when it
-- bursts. Its columns count the meteors still to come and roll up the Gold this player has mined from it.
-- Under a rock roof (IsRain) it is a rain of crystals: the same panel in a crystal's picture, dropped straight down into it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EventPanel = require(script.Parent.EventPanel)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local Shared = EventPanel.Layout

-- How a crystal's place stands: EventsController.Meteor.ESlot, not required here so the HUD's story builds this
-- offline.
local ESlot = table.freeze({
	Sky = 0,
	Standing = 1,
	Mined = 2,
	Burst = 3,
})

-- In px at 1080.
local Layout = table.freeze({
	-- A crystal each, this big, this far apart, from the name's left edge, its middle this far down; its fuse under it.
	CRYSTAL = 36,
	CRYSTAL_STEP = 42,
	CRYSTAL_MIDDLE = 57,
	FUSE_WIDTH = 28,
	FUSE_HEIGHT = 6,
	FUSE_TOP = 79,
	-- The mined check's size, at the crystal's lower right.
	CHECK = 20,
	-- The Gold mined, drawn smaller as it grows so it stays clear of its column's edges: at GOLD_SIZES[n] with n digits
	-- (COUNT_SIZE below four), and from GOLD_THOUSANDS up in thousands ("123K", at four digits' size).
	GOLD_SIZES = { [4] = 32, [5] = 26 },
	GOLD_THOUSANDS = 100000,
	-- The meteor streaks into its corner from this far up and right, GHOSTS of it trailing behind, each GHOST_LAG of the
	-- streak behind the one before, GHOST_SHRINK px smaller and GHOST_FADE more see-through (the first from
	-- GHOST_TRANSPARENCY).
	STREAK_FROM = Vector2.new(70, -60),
	RAIN_FROM = Vector2.new(0, -92),
	GHOSTS = 2,
	GHOST_LAG = 0.3,
	GHOST_SHRINK = 14,
	GHOST_TRANSPARENCY = 0.65,
	GHOST_FADE = 0.2,
	-- Every landing drops the panel this far and back.
	DROP = 4,
})

local Timing = table.freeze({
	-- The glyph's streak in, over the landing's punch.
	STREAK = 0.24,
	-- A meteor down: the panel and the count thumped, the glyph punched.
	LANDED = 0.28,
	LANDED_SCALE = 0.32,
	GLYPH_LANDED = 0.25,
	-- A crystal up (out of the sky): punched in from this big, a violet ring thrown off it.
	UP = 0.4,
	UP_SCALE = 1.8,
	-- Mined out: punched in from this big with a gold ring, the check popped in a beat later, the face flashed gold and
	-- the glyph punched.
	MINED = 0.45,
	MINED_SCALE = 2,
	CHECK_DELAY = 0.12,
	CHECK = 0.32,
	MINED_FLASH = 0.45,
	MINED_FLASH_STRENGTH = 0.45,
	MINED_GLYPH = 0.35,
	-- Burst: shaken this far, swollen then shrunk to LOST_SCALE, a red ring and a red flash.
	BURST = 0.4,
	BURST_SHAKE = 5,
	BURST_SCALE = 1.35,
	LOST_SCALE = 0.78,
	BURST_FLASH = 0.4,
	BURST_FLASH_STRENGTH = 0.3,
	-- Each gesture's ring, and how far it grows.
	RING = 0.55,
	RING_GROWTH = 26,
	-- A chip off it: a jolt and a small white ring.
	STEP = 0.26,
	STEP_SCALE = 0.25,
	STEP_RING_GROWTH = 12,
	-- Standing, it beats from BEAT_FROM to BEAT_TO times a second over its fuse, swelling BEAT_SCALE, and in the last
	-- SHIVER of its fuse it shivers up to SHIVER_PX each way at SHIVER_RATE radians a second. Its fuse turns from violet
	-- at FUSE_REDDENS of it left to red FUSE_RED_OVER later.
	BEAT_FROM = 0.8,
	BEAT_TO = 3.4,
	FUSE_SECONDS = 13,
	BEAT_SCALE = 0.09,
	SHIVER = 0.3,
	SHIVER_PX = 2,
	SHIVER_RATE = 47,
	FUSE_REDDENS = 0.55,
	FUSE_RED_OVER = 0.4,
	-- The Gold mined rolls up to its new number over ROLL, punched and struck white, its coin bumped.
	ROLL = 0.45,
	GOLD_SCALE = 0.3,
	COIN_SCALE = 0.4,
})

local HURRY = Theme.Color.HealthLow
-- A crystal still in the sky: a grey silhouette of one (the hunt's buried chest's), and one burst: broken dark.
local SKY_CRYSTAL = Color3.fromRGB(128, 120, 160)
local LOST_CRYSTAL = Color3.fromRGB(150, 50, 70)
local FUSE_BACK = Color3.fromRGB(40, 32, 66)

local MeteorPanel = {}

-- How many crystals it has room for (EventsService/Kinds/Meteor's CRYSTALS_MOST).
MeteorPanel.SLOTS = 6
-- The fuse is written in this many steps (whole px of its bar).
MeteorPanel.FUSE_STEPS = Layout.FUSE_WIDTH
-- How long the Gold mined rolls up to a new number.
MeteorPanel.ROLL_SECONDS = Timing.ROLL
-- How long it stays after the shower's end: the closing banner lands as it goes.
MeteorPanel.LEAVE_SECONDS = EventPanel.LEAVE_SECONDS
-- How long each gesture runs, for the HUD's clock.
MeteorPanel.MOTION_SECONDS = math.max(EventPanel.LANDING_SECONDS, Timing.RING, Timing.CHECK_DELAY + Timing.CHECK)

-- The Gold mined as its column draws it, and at what size.
local function goldText(gold: number): string
	if gold >= Layout.GOLD_THOUSANDS then return string.format("%dK", gold // 1000) end
	return tostring(gold)
end

local function goldSize(gold: number): number
	local digits = if gold >= Layout.GOLD_THOUSANDS then 4 else #tostring(gold)
	return Layout.GOLD_SIZES[digits] or Shared.COUNT_SIZE
end

-- One crystal's place in the row: `index` from the left.
local function crystalSlot(state: Types.THudState, index: number, isOver: () -> boolean): Frame
	local shower = state.Meteor
	local slot = shower.Slots[index]
	local middleX = Shared.TEXT_LEFT + (index - 1) * Layout.CRYSTAL_STEP + Layout.CRYSTAL / 2
	local isStanding = function(): boolean
		return slot.State() == ESlot.Standing
	end
	-- Each gesture's age, held at its end.
	local age = derive(function(): number
		return math.min(state.Now() - slot.At(), Timing.RING)
	end)
	local stepAge = derive(function(): number
		return math.min(state.Now() - slot.StepAt(), Timing.STEP)
	end)
	-- Seconds it has stood, on the clock that runs while a crystal stands.
	local stood = function(): number
		return math.max(state.Breath() - slot.At(), 0)
	end
	-- Its beat, 0 to 1, quickening steadily over its fuse (a chirp, so the beat never jumps as it quickens).
	local beat = function(): number
		local t = stood()
		local climb = (Timing.BEAT_TO - Timing.BEAT_FROM) / Timing.FUSE_SECONDS
		local phase = 2 * math.pi * (Timing.BEAT_FROM * t + 0.5 * climb * t * t)
		return 0.5 - 0.5 * math.cos(phase)
	end
	local ringColor = function(): Color3
		local slotState = slot.State()
		if slotState == ESlot.Mined then return Palette.Gold end
		if slotState == ESlot.Burst then return HURRY end
		return Palette.Violet
	end
	-- The newest gesture's ring: a chip's small white one over its state's.
	local isChipRing = function(): boolean
		return slot.StepAt() > slot.At() and stepAge() < Timing.STEP
	end

	return create("Frame")({
		Name = "Crystal" .. index,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local x = middleX
			if slot.State() == ESlot.Burst then
				x += math.round(Timing.BURST_SHAKE * Motion.Shake(Progress(age(), 0, Timing.BURST), slot.At()))
			elseif isStanding() then
				local shiver = 1 - math.clamp(slot.Fuse() / Timing.SHIVER, 0, 1)
				if shiver > 0 then
					x += math.round(Timing.SHIVER_PX * shiver * math.sin(stood() * Timing.SHIVER_RATE))
				end
			end
			return UDim2.fromOffset(x, Layout.CRYSTAL_MIDDLE)
		end,
		Size = UDim2.fromOffset(Layout.CRYSTAL, Layout.CRYSTAL),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return index <= shower.Crystals() and not isOver()
		end,
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = function()
				return isChipRing() or (slot.State() ~= ESlot.Sky and age() < Timing.RING)
			end,
			Size = function()
				local p, growth = Progress(age(), 0, Timing.RING), Timing.RING_GROWTH
				if isChipRing() then
					p, growth = Progress(stepAge(), 0, Timing.STEP), Timing.STEP_RING_GROWTH
				end
				local grown = math.round(growth * Motion.Out(p))
				return UDim2.new(1, grown * 2, 1, grown * 2)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Thickness = 2,
				Color = function()
					return if isChipRing() then Palette.White else ringColor()
				end,
				Transparency = function()
					if isChipRing() then return 1 - 0.9 * Motion.Fade(stepAge(), 0, Timing.STEP) end
					return 1 - 0.9 * Motion.Fade(age(), 0, Timing.RING)
				end,
			}),
		}),
		Components.Picture(EIcons.MeteorCrystal, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(Layout.CRYSTAL),
			ImageColor3 = function()
				local slotState = slot.State()
				if slotState == ESlot.Sky then return SKY_CRYSTAL end
				if slotState == ESlot.Burst then return LOST_CRYSTAL end
				return Palette.White
			end,
			ImageTransparency = function()
				local slotState = slot.State()
				if slotState == ESlot.Sky then return 0.3 end
				if slotState == ESlot.Burst then return 0.4 end
				return 0
			end,
			create("UIScale")({
				Scale = function()
					local slotState = slot.State()
					if slotState == ESlot.Sky then return 1 end
					if slotState == ESlot.Standing then
						local up = Lerp(Timing.UP_SCALE, 1, Motion.OutBack(Progress(age(), 0, Timing.UP)))
						local chip = 1 + Timing.STEP_SCALE * Motion.Bump(Progress(stepAge(), 0, Timing.STEP))
						return up * chip * (1 + Timing.BEAT_SCALE * beat())
					end
					if slotState == ESlot.Mined then
						return Lerp(Timing.MINED_SCALE, 1, Motion.OutBack(Progress(age(), 0, Timing.MINED)))
					end
					local p = Progress(age(), 0, Timing.BURST)
					return Lerp(Timing.BURST_SCALE, Timing.LOST_SCALE, Motion.Decelerate(p))
				end,
			}),
		}),
		-- Mined: a gold check stamped on its lower right a beat after its punch.
		Components.Picture(EIcons.Check, {
			Name = "Check",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -2, 1, -4),
			Size = Components.PictureBox(Layout.CHECK),
			ImageColor3 = Palette.Gold,
			ZIndex = 2,
			Visible = function()
				return slot.State() == ESlot.Mined
			end,
			create("UIScale")({
				Scale = function()
					return Motion.OutBack(Progress(age(), Timing.CHECK_DELAY, Timing.CHECK))
				end,
			}),
		}),
		-- Its fuse, running out and red while it stands.
		create("Frame")({
			Name = "Fuse",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, Layout.FUSE_TOP - Layout.CRYSTAL_MIDDLE + Layout.CRYSTAL / 2),
			Size = UDim2.fromOffset(Layout.FUSE_WIDTH, Layout.FUSE_HEIGHT),
			BackgroundColor3 = FUSE_BACK,
			BorderSizePixel = 0,
			Visible = isStanding,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			create("Frame")({
				Name = "Fill",
				Size = function()
					return UDim2.fromOffset(math.round(Layout.FUSE_WIDTH * slot.Fuse()), Layout.FUSE_HEIGHT)
				end,
				BackgroundColor3 = function()
					local red = (Timing.FUSE_REDDENS - slot.Fuse()) / Timing.FUSE_RED_OVER
					return Palette.Violet:Lerp(HURRY, math.clamp(red, 0, 1))
				end,
				BorderSizePixel = 0,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	})
end

-- Whether its panel is up: the HUD draws the event panels' root only while one is.
function MeteorPanel.IsUp(state: Types.THudState): boolean
	local panel = state.Meteor
	return EventPanel.IsUp(state, panel.At(), panel.EndedAt())
end

-- From HudController, as HuntPanel.Build.
function MeteorPanel.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local shower = state.Meteor
	local clocks = EventPanel.Clocks(state, shower.At, shower.EndedAt)
	local elapsed, isOver = clocks.Elapsed, clocks.IsOver
	local isAllMined = derive(function(): boolean
		local count = shower.Crystals()
		if count <= 0 then return false end
		for index = 1, math.min(count, MeteorPanel.SLOTS) do
			if shower.Slots[index].State() ~= ESlot.Mined then return false end
		end
		return true
	end)
	local accent = function(): Color3
		if not isOver() then return Palette.Violet end
		if isAllMined() then return Palette.Gold end
		return if shower.Gold() > 0 then Palette.Violet else Palette.Grey
	end
	-- Each gesture's age, held at its end.
	local landedAge = derive(function(): number
		return math.min(state.Now() - shower.LandedAt(), Timing.LANDED)
	end)
	local minedAge = derive(function(): number
		return math.min(state.Now() - shower.MinedAt(), Timing.MINED_FLASH)
	end)
	local lostAge = derive(function(): number
		return math.min(state.Now() - shower.LostAt(), Timing.BURST_FLASH)
	end)
	local goldAge = derive(function(): number
		return math.min(state.Now() - shower.GoldAt(), Timing.ROLL)
	end)
	local streak = function(): number
		return Motion.Accelerate(Progress(elapsed(), 0, Timing.STREAK))
	end

	local crystals = table.create(MeteorPanel.SLOTS)
	for index = 1, MeteorPanel.SLOTS do
		crystals[index] = crystalSlot(state, index, isOver)
	end

	local streakFrom = function(): Vector2
		return if shower.IsRain() then Layout.RAIN_FROM else Layout.STREAK_FROM
	end
	-- What comes down, by the map's roof: a meteor, or a crystal.
	local falling = function(): string
		return if shower.IsRain() then EIcons.MeteorCrystal else EIcons.Meteor
	end

	-- Ghosts of the meteor along its streak, gone as it lands.
	local ghosts = table.create(Layout.GHOSTS)
	for index = 1, Layout.GHOSTS do
		local lag = index * Layout.GHOST_LAG
		ghosts[index] = Components.Picture(falling, {
			Name = "Ghost" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local p = math.max(streak() - lag, 0)
				local away = streakFrom() * (1 - p)
				return UDim2.fromOffset(math.round(Shared.GLYPH.X + away.X), math.round(Shared.GLYPH.Y + away.Y))
			end,
			Size = Components.PictureBox(Shared.PICTURE_SIZE - Layout.GHOST_SHRINK * index),
			ImageTransparency = Layout.GHOST_TRANSPARENCY + Layout.GHOST_FADE * (index - 1),
			ZIndex = 1,
			Visible = function()
				return elapsed() < Timing.STREAK
			end,
		})
	end

	local incomingColumn = EventPanel.Column(1, {
		EventPanel.Count(
			Components.Picture(falling, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Shared.COUNT_ICON),
			}),
			EventPanel.Number({
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Shared.COUNT_SIZE),
				AutomaticSize = Enum.AutomaticSize.X,
				TextColor3 = function()
					if shower.Landed() >= shower.Meteors() then return Palette.Grey end
					local k = Motion.Fade(landedAge(), 0, Timing.LANDED)
					return Palette.Gold:Lerp(Palette.White, k)
				end,
				Text = function()
					return tostring(math.max(shower.Meteors() - shower.Landed(), 0))
				end,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.LANDED_SCALE * Motion.Bump(Progress(landedAge(), 0, Timing.LANDED))
					end,
				}),
			})
		),
		EventPanel.Label(Translate.Mark("INCOMING")),
	})

	local goldColumn = EventPanel.Column(2, {
		EventPanel.Count(
			Components.Picture(EIcons.GoldCoin, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Shared.COUNT_ICON),
				create("UIScale")({
					Scale = function()
						return 1 + Timing.COIN_SCALE * Motion.Bump(Progress(goldAge(), 0, Timing.ROLL))
					end,
				}),
			}),
			EventPanel.Number({
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Shared.COUNT_SIZE),
				AutomaticSize = Enum.AutomaticSize.X,
				TextColor3 = function()
					local k = Motion.Fade(goldAge(), 0, Timing.ROLL)
					return Palette.Gold:Lerp(Palette.White, k)
				end,
				Text = function()
					local p = Motion.Out(Progress(goldAge(), 0, Timing.ROLL))
					return goldText(math.round(Lerp(shower.GoldFrom(), shower.Gold(), p)))
				end,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.GOLD_SCALE * Motion.Bump(Progress(goldAge(), 0, Timing.ROLL))
					end,
				}),
			}, function()
				return goldSize(shower.Gold())
			end)
		),
		EventPanel.Label(Translate.Mark("GOLD MINED")),
	})

	return EventPanel.Build({
		Name = "MeteorPanel",
		BarBottom = barBottom,
		ClearOfSquare = clearOfSquare,
		Picture = function()
			return if shower.IsRain() then EIcons.MeteorCrystal else EIcons.MeteorShower
		end,
		Title = function()
			return if shower.IsRain() then Translate.Mark("CRYSTAL RAIN") else Translate.Mark("METEOR SHOWER")
		end,
		Accent = accent,
		Word = function()
			if isAllMined() then return Translate.Mark("ALL MINED!") end
			return if shower.IsRain() then Translate.Mark("RAIN OVER") else Translate.Mark("SHOWER OVER")
		end,
		WordColor = function()
			return if isAllMined() then Palette.White else Palette.Lavender
		end,
		GlyphOffset = function()
			local away = streakFrom() * (1 - streak())
			return Vector2.new(math.round(away.X), math.round(away.Y))
		end,
		GlyphScale = function()
			local landed = 1 + Timing.LANDED_SCALE * Motion.Bump(Progress(landedAge(), 0, Timing.GLYPH_LANDED))
			local mined = 1 + Timing.MINED_GLYPH * Motion.Bump(Progress(minedAge(), 0, Timing.MINED))
			return landed * mined
		end,
		Drop = function()
			return math.round(Layout.DROP * Motion.Bump(Progress(landedAge(), 0, Timing.LANDED)))
		end,
		Flash = function()
			local mined = Motion.Fade(minedAge(), 0, Timing.MINED_FLASH)
			local lost = Motion.Fade(lostAge(), 0, Timing.BURST_FLASH)
			return math.max(Timing.MINED_FLASH_STRENGTH * mined * mined, Timing.BURST_FLASH_STRENGTH * lost * lost)
		end,
		FlashColor = function()
			return if shower.LostAt() > shower.MinedAt() then HURRY else Palette.Gold
		end,
		Children = { ghosts, crystals },
		Columns = { incomingColumn, goldColumn },
	}, clocks)
end

return MeteorPanel
