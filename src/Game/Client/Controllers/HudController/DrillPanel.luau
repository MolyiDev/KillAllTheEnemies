-- The Gem Drill's panel (EventsController.Drill.Bar, fed by HudController's syncDrill): up for the whole event
-- (EventPanel), as the shower's is. Its row is the dig: a depth bar filling as it goes down with a gem on it for each
-- vein, lit and punched in with a ring as it is struck (the last, the jackpot, gold), and under it the drill's health
-- in a guarded thing's bar (HealthBar: cells, the bite left white, chips off its cut) painted as the drill is (its navy steel,
-- its yellow paint and floor warning's gold, souring to its alarm red); JAMMED! blinks by its name while it is bitten,
-- and FULL SPEED! stands there while it races to the bottom (every monster dead).
-- The same bar stands over the drill in the world while it digs (Overhead), easing in and out.
-- Its columns roll up the Gems and Gold it paid this player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EventPanel = require(script.Parent.EventPanel)
local HealthBar = require(script.Parent.HealthBar)
local Overhead = require(script.Parent.Overhead)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local Shared = EventPanel.Layout

-- How it ended: EventsController.Drill.EOutcome, not required here so the HUD's story builds this offline.
local EOutcome = table.freeze({
	Done = 0,
	Broken = 1,
	Recalled = 2,
	Gone = 3,
})

-- In px at 1080.
local Layout = table.freeze({
	-- The depth bar: its top and height, room at its right for the last vein's gem; the health bar under it, the
	-- players' overhead bar's height, and its cells.
	DEPTH_TOP = 42,
	DEPTH_HEIGHT = 10,
	DEPTH_RIGHT = 14,
	HEALTH_TOP = 66,
	HEALTH_HEIGHT = 20,
	HEALTH_CELLS = 10,
	-- A vein's gem on the depth bar, centred on its mark.
	GEM = 30,
	-- JAMMED! on the name's line, at its right end.
	JAM_SIZE = 18,
	-- The Gold and Gems, drawn smaller as they grow (MeteorPanel's).
	COUNT_SIZES = { [4] = 32, [5] = 26 },
	THOUSANDS = 100000,
})

local Timing = table.freeze({
	-- A vein struck: its gem punched in from this big, a ring off it; the panel's face flashed.
	VEIN = 0.45,
	VEIN_SCALE = 2.2,
	RING = 0.55,
	RING_GROWTH = 22,
	VEIN_FLASH = 0.45,
	VEIN_FLASH_STRENGTH = 0.4,
	VEIN_GLYPH = 0.35,
	-- JAMMED! blinks this many times a second.
	JAM_BLINK = 4,
	-- A new pay rolls up over ROLL, punched and struck white.
	ROLL = 0.45,
	COUNT_SCALE = 0.3,
	ICON_SCALE = 0.4,
})

local HURRY = Theme.Color.HealthLow
local GEM = Color3.fromRGB(80, 205, 255)
local GEM_DEEP = Color3.fromRGB(26, 84, 170)
local BAR_BACK = Color3.fromRGB(22, 30, 52)
local UNLIT = Color3.fromRGB(96, 110, 140)

local DrillPanel = {}

-- How many veins it has room for (EventsService/Kinds/Drill's VEINS).
DrillPanel.VEINS = 4
-- The depth bar's width: its fill is written in whole px.
DrillPanel.DEPTH_STEPS = EventPanel.ROW_WIDTH - Layout.DEPTH_RIGHT
DrillPanel.ROLL_SECONDS = Timing.ROLL
DrillPanel.LEAVE_SECONDS = EventPanel.LEAVE_SECONDS
DrillPanel.MOTION_SECONDS = math.max(EventPanel.LANDING_SECONDS, Timing.RING, Timing.VEIN)
-- The most studs off the camera its bar over it is drawn, and that bar's size in px: a little bigger than a player's,
-- for a big machine.
DrillPanel.OVERHEAD_STUDS = 260
DrillPanel.OVERHEAD_WIDTH = 236
DrillPanel.OVERHEAD_HEIGHT = 24

-- Its bar's colours: the frame's navy steel round a deep well, its paint's gold (upgradePodFx's warning GOLD) souring
-- to its alarm's red (gemDrillPieces.Palette.Alarm), lines shaded to a burnt umber, the paint lit along its top.
local HEALTH_LOOK = table.freeze({
	Rim = Color3.fromRGB(38, 46, 96),
	Well = Color3.fromRGB(10, 12, 30),
	Full = Color3.fromRGB(255, 190, 60),
	Low = Color3.fromRGB(255, 56, 56),
	Given = Color3.fromRGB(255, 236, 170),
	Divider = Color3.fromRGB(60, 26, 6),
	Shine = 0.3,
}) :: HealthBar.TLook

-- Its health is a share of its whole, so its bar is one unit long.
local function whole(): number
	return 1
end

-- Its health bar, the panel's and the one over it.
local function healthBar(state: Types.THudState): HealthBar.TBar
	return {
		Look = HEALTH_LOOK,
		Track = state.Drill.Bar,
		Max = whole,
		Cell = 1 / Layout.HEALTH_CELLS,
		MaxCells = Layout.HEALTH_CELLS,
	}
end

-- Its bar over it in the world while it digs, `offset` off the part it rides (gemDrillPieces.BAR_AT, which this does
-- not require, so the HUD's story builds it offline).
function DrillPanel.Overhead(state: Types.THudState, offset: Vector3): BillboardGui
	local drill = state.Drill
	return Overhead.Over(state, {
		Name = "DrillHealth",
		Adornee = drill.Heart,
		Offset = offset,
		MaxDistance = DrillPanel.OVERHEAD_STUDS,
		Width = DrillPanel.OVERHEAD_WIDTH,
		Height = DrillPanel.OVERHEAD_HEIGHT,
		IsUp = function()
			return drill.Heart() ~= nil and state.Phase() ~= "Ended"
		end,
		ShownAt = drill.HealthShownAt,
		HiddenAt = drill.HealthHiddenAt,
		Bar = function(props)
			return HealthBar.Draw(state, healthBar(state), props)
		end,
	})
end

local function countText(amount: number): string
	if amount >= Layout.THOUSANDS then return string.format("%dK", amount // 1000) end
	return tostring(amount)
end

local function countSize(amount: number): number
	local digits = if amount >= Layout.THOUSANDS then 4 else #tostring(amount)
	return Layout.COUNT_SIZES[digits] or Shared.COUNT_SIZE
end

-- Vein `index`'s gem on the depth bar.
local function veinGem(state: Types.THudState, index: number, isOver: () -> boolean): Frame
	local drill = state.Drill
	local width = DrillPanel.DEPTH_STEPS
	local x = Shared.TEXT_LEFT + math.round(width * index / DrillPanel.VEINS)
	local isLit = function(): boolean
		return drill.Struck() >= index
	end
	local isJackpot = index >= DrillPanel.VEINS
	-- Its own strike's age, held at its end (only the newest vein's gesture runs).
	local age = derive(function(): number
		if drill.Struck() ~= index then return Timing.RING end
		return math.min(state.Now() - drill.StruckAt(), Timing.RING)
	end)
	local litColor = if isJackpot then Palette.Gold else GEM

	return create("Frame")({
		Name = "Vein" .. index,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, Layout.DEPTH_TOP + Layout.DEPTH_HEIGHT / 2),
		Size = UDim2.fromOffset(Layout.GEM, Layout.GEM),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return not isOver()
		end,
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Visible = function()
				return isLit() and age() < Timing.RING
			end,
			Size = function()
				local grown = math.round(Timing.RING_GROWTH * Motion.Out(Progress(age(), 0, Timing.RING)))
				return UDim2.new(1, grown * 2, 1, grown * 2)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Thickness = 2,
				Color = litColor,
				Transparency = function()
					return 1 - 0.9 * Motion.Fade(age(), 0, Timing.RING)
				end,
			}),
		}),
		Components.Picture(EIcons.Gem, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(Layout.GEM),
			ImageColor3 = function()
				if not isLit() then return UNLIT end
				return if isJackpot then Palette.Gold else Palette.White
			end,
			ImageTransparency = function()
				return if isLit() then 0 else 0.35
			end,
			create("UIScale")({
				Scale = function()
					if not isLit() then return 0.8 end
					return Lerp(Timing.VEIN_SCALE, 1, Motion.OutBack(Progress(age(), 0, Timing.VEIN)))
				end,
			}),
		}),
	})
end

-- A column's count of a pay (`amount`, its roll's start `from` and stamp `at`), with its picture.
local function payColumn(
	state: Types.THudState,
	index: number,
	picture: string,
	label: string,
	color: Color3,
	amount: () -> number,
	from: () -> number,
	at: () -> number
): Frame
	local rollAge = derive(function(): number
		return math.min(state.Now() - at(), Timing.ROLL)
	end)
	return EventPanel.Column(index, {
		EventPanel.Count(
			Components.Picture(picture, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Shared.COUNT_ICON),
				create("UIScale")({
					Scale = function()
						return 1 + Timing.ICON_SCALE * Motion.Bump(Progress(rollAge(), 0, Timing.ROLL))
					end,
				}),
			}),
			EventPanel.Number({
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Shared.COUNT_SIZE),
				AutomaticSize = Enum.AutomaticSize.X,
				TextColor3 = function()
					return color:Lerp(Palette.White, Motion.Fade(rollAge(), 0, Timing.ROLL))
				end,
				Text = function()
					local p = Motion.Out(Progress(rollAge(), 0, Timing.ROLL))
					return countText(math.round(Lerp(from(), amount(), p)))
				end,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.COUNT_SCALE * Motion.Bump(Progress(rollAge(), 0, Timing.ROLL))
					end,
				}),
			}, function()
				return countSize(amount())
			end)
		),
		EventPanel.Label(label),
	})
end

-- Whether its panel is up: the HUD draws the event panels' root only while one is.
function DrillPanel.IsUp(state: Types.THudState): boolean
	local panel = state.Drill
	return EventPanel.IsUp(state, panel.At(), panel.EndedAt())
end

-- From HudController, as MeteorPanel.Build.
function DrillPanel.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local drill = state.Drill
	local clocks = EventPanel.Clocks(state, drill.At, drill.EndedAt)
	local isOver = clocks.IsOver
	local outcome = drill.Outcome
	local accent = function(): Color3
		if not isOver() then return GEM end
		local how = outcome()
		if how == EOutcome.Done then return Palette.Gold end
		if how == EOutcome.Broken then return HURRY end
		return Palette.Grey
	end
	local veinAge = derive(function(): number
		return math.min(state.Now() - drill.StruckAt(), Timing.VEIN_FLASH)
	end)
	local width = DrillPanel.DEPTH_STEPS

	local depthBar = create("Frame")({
		Name = "Depth",
		Position = UDim2.fromOffset(Shared.TEXT_LEFT, Layout.DEPTH_TOP),
		Size = UDim2.fromOffset(width, Layout.DEPTH_HEIGHT),
		BackgroundColor3 = BAR_BACK,
		BorderSizePixel = 0,
		ZIndex = 2,
		Visible = function()
			return not isOver()
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromOffset(math.round(width * drill.Depth()), Layout.DEPTH_HEIGHT)
			end,
			BackgroundColor3 = function()
				if drill.IsJammed() then return HURRY:Lerp(Palette.Gold, 0.4) end
				return GEM
			end,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			create("UIGradient")({
				Color = ColorSequence.new(GEM_DEEP, Palette.White),
				Transparency = NumberSequence.new(0.35, 0),
			}),
		}),
	})

	local health = HealthBar.Draw(state, healthBar(state), {
		Name = "Health",
		Position = UDim2.fromOffset(Shared.TEXT_LEFT, Layout.HEALTH_TOP),
		Size = UDim2.fromOffset(width, Layout.HEALTH_HEIGHT),
		ZIndex = 2,
		Visible = function()
			return not isOver()
		end,
	})

	local jammed = create("TextLabel")({
		Name = "Jammed",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(Shared.TEXT_LEFT + EventPanel.ROW_WIDTH, Shared.NAME_TOP),
		Size = UDim2.fromOffset(EventPanel.ROW_WIDTH, Layout.JAM_SIZE),
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextSize = Layout.JAM_SIZE,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = HURRY,
		Text = "JAMMED!",
		ZIndex = 3,
		Visible = function()
			if isOver() or not drill.IsJammed() then return false end
			return (state.Breath() * Timing.JAM_BLINK) % 1 < 0.6
		end,
	})

	local veins = table.create(DrillPanel.VEINS)
	for index = 1, DrillPanel.VEINS do
		veins[index] = veinGem(state, index, isOver)
	end

	local gemsColumn =
		payColumn(state, 1, EIcons.Gem, Translate.Mark("GEMS"), GEM, drill.Gems, drill.GemsFrom, drill.GemsAt)
	local goldColumn = payColumn(
		state,
		2,
		EIcons.GoldCoin,
		Translate.Mark("GOLD"),
		Palette.Gold,
		drill.Gold,
		drill.GoldFrom,
		drill.GoldAt
	)

	-- In JAMMED!'s place, lit for as long as it races to the bottom: why its bar is flying.
	local rushed = create("TextLabel")({
		Name = "Rushed",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(Shared.TEXT_LEFT + EventPanel.ROW_WIDTH, Shared.NAME_TOP),
		Size = UDim2.fromOffset(EventPanel.ROW_WIDTH, Layout.JAM_SIZE),
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextSize = Layout.JAM_SIZE,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Palette.Gold,
		Text = "FULL SPEED!",
		ZIndex = 3,
		Visible = function()
			return drill.IsRushed() and not isOver()
		end,
	})

	return EventPanel.Build({
		Name = "DrillPanel",
		BarBottom = barBottom,
		ClearOfSquare = clearOfSquare,
		Picture = EIcons.GemDrill,
		Title = Translate.Mark("GEM DRILL"),
		Accent = accent,
		Word = function()
			local how = outcome()
			if how == EOutcome.Done then return Translate.Mark("JACKPOT!") end
			if how == EOutcome.Broken then return Translate.Mark("DRILL DESTROYED") end
			return Translate.Mark("DRILL RECALLED")
		end,
		WordColor = function()
			return if outcome() == EOutcome.Done then Palette.White else Palette.Lavender
		end,
		GlyphScale = function()
			return 1 + Timing.VEIN_GLYPH * Motion.Bump(Progress(veinAge(), 0, Timing.VEIN))
		end,
		Flash = function()
			local vein = Motion.Fade(veinAge(), 0, Timing.VEIN_FLASH)
			return Timing.VEIN_FLASH_STRENGTH * vein * vein
		end,
		FlashColor = function()
			return if drill.Struck() >= DrillPanel.VEINS then Palette.Gold else GEM
		end,
		Children = { depthBar, health, jammed, rushed, veins },
		Columns = { gemsColumn, goldColumn },
	}, clocks)
end

return DrillPanel
