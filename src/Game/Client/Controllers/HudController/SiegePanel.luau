-- The Crystal Siege's panel (EventsController.Siege.Bar), up for the whole event (EventPanel): the time left draining
-- from a teal bar, the crystal's health in the players' bar (HealthBar) in its colours, GET ON A TURRET! (or a gunner's
-- count to the dome's burst) under it, and columns of this player's souls and the prize step they reach. Its per-frame
-- sync and its landing live here too (Sync, Started), so HudController's main chunk spends no local on it (it is at
-- Luau's 200-local limit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BarJuice = require(script.Parent.BarJuice)
local EventPanel = require(script.Parent.EventPanel)
local HealthBar = require(script.Parent.HealthBar)
local Types = require(script.Parent.Types)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local SiegeCore = require(ReplicatedStorage.Shared.Core.SiegeCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local Shared = EventPanel.Layout

-- How it ended: EventsController.Siege.EOutcome, not required here so the HUD's story builds this offline.
local EOutcome = table.freeze({
	Done = 0,
	Broken = 1,
	Recalled = 2,
	Gone = 3,
})

-- In px at 1080.
local Layout = table.freeze({
	TIME_TOP = 42,
	TIME_HEIGHT = 10,
	HEALTH_TOP = 66,
	HEALTH_HEIGHT = 20,
	HEALTH_CELLS = 10,
	-- GET ON A TURRET! under it (inside the room EventPanel leaves round it for its glow).
	HINT_SIZE = 20,
	HINT_GAP = 10,
	-- The prize's name at most this big (smaller still if it would leave its column).
	STEP_SIZES = table.freeze({ 30, 23, 30, 30, 20 }),
})

local Timing = table.freeze({
	-- A soul rolls the count up over ROLL, punched and struck white.
	ROLL = 0.3,
	COUNT_SCALE = 0.25,
	ICON_SCALE = 0.35,
	-- A step climbed: its name punched in from STEP_SCALE (or as big as its column holds), a ring off it, the panel flashed and its glyph bumped.
	STEP = 0.5,
	STEP_SCALE = 2,
	RING = 0.6,
	RING_GROWTH = 24,
	STEP_FLASH = 0.5,
	STEP_FLASH_STRENGTH = 0.45,
	STEP_GLYPH = 0.4,
	-- GET ON A TURRET! blinks this many times a second.
	HINT_BLINK = 1.6,
})

local CRYSTAL = SiegeCore.COLOR
local CRYSTAL_DEEP = SiegeCore.DEEP
local HURRY = Theme.Color.HealthLow
local BAR_BACK = Color3.fromRGB(14, 34, 40)

local SiegePanel = {}

-- The time bar's width: its fill is written in whole px.
SiegePanel.TIME_STEPS = EventPanel.ROW_WIDTH
SiegePanel.LEAVE_SECONDS = EventPanel.LEAVE_SECONDS
SiegePanel.MOTION_SECONDS = math.max(EventPanel.LANDING_SECONDS, Timing.RING, Timing.STEP)

-- Its health bar's colours: the crystal's deep teal round a dark well, its teal souring to amber (to red it passes
-- through a muddy grey).
local HEALTH_LOOK = table.freeze({
	Rim = Color3.fromRGB(16, 70, 74),
	Well = Color3.fromRGB(6, 16, 20),
	Full = CRYSTAL,
	Low = Color3.fromRGB(255, 170, 40),
	Given = Color3.fromRGB(210, 255, 240),
	Divider = Color3.fromRGB(4, 40, 40),
	Shine = 0.3,
}) :: HealthBar.TLook

-- Its health's chase, in a share of its whole (the drill's way).
local chase = BarJuice.NewChase(1)

local function whole(): number
	return 1
end

-- What the panel reads of EventsController.Siege.Bar (siegeShow.Bar).
export type TSeen = {
	IsUp: boolean,
	IsStanding: boolean,
	Health: number,
	EndsAt: number,
	StartsAt: number,
	Seconds: number,
	OwnSouls: number,
	Step: number,
	IsMounted: boolean,
	Outcome: number,
	OwnStep: number,
}

-- Its sources in the HUD's state (Types.TSiegeState).
function SiegePanel.NewState(): Types.TSiegeState
	return {
		At = source(-math.huge),
		EndedAt = source(-math.huge),
		Outcome = source(-1),
		Bar = BarJuice.NewTrack(),
		Time = source(1),
		IsStanding = source(false),
		IsMounted = source(false),
		ShieldLeft = source(0),
		Souls = source(0),
		SoulsFrom = source(0),
		SoulsAt = source(-math.huge),
		Step = source(1),
		StepAt = source(-math.huge),
	}
end

-- Over (EventsController.Siege.OnEnded): how, stamped. Returns the closing banner's kind and its count (this player's
-- Gold), nil for none (the run ended under it).
function SiegePanel.Ended(state: Types.THudState, outcome: number, gold: number, now: number): (string?, number)
	local panel = state.Siege
	local isGone = outcome == EOutcome.Gone
	panel.Outcome(outcome)
	panel.EndedAt(if isGone then now - SiegePanel.LEAVE_SECONDS else now)
	if isGone then return nil, 0 end
	if outcome == EOutcome.Broken then return "SiegeBroken", gold end
	if outcome == EOutcome.Recalled then return "SiegeGone", gold end
	return "SiegeDone", gold
end

-- Its landing: everything as it starts (EventsController.Siege.OnStarted).
function SiegePanel.Started(state: Types.THudState, seen: TSeen, now: number)
	local panel = state.Siege
	panel.At(now)
	panel.EndedAt(-math.huge)
	panel.Outcome(-1)
	panel.Time(1)
	BarJuice.Step(chase, seen.Health, 1, 0, now, true)
	BarJuice.Write(panel.Bar, chase, 0, seen.Health, now)
	panel.IsStanding(seen.IsStanding)
	panel.IsMounted(seen.IsMounted)
	panel.Souls(seen.OwnSouls)
	panel.SoulsFrom(seen.OwnSouls)
	panel.SoulsAt(-math.huge)
	panel.Step(seen.Step)
	panel.StepAt(-math.huge)
end

-- Once a frame while it runs (or with `isEnding`, as it ends): each change stamped for its gesture, the time in whole
-- px, the health chased as the player's is (BarJuice).
function SiegePanel.Sync(
	state: Types.THudState,
	seen: TSeen,
	now: number,
	dt: number,
	isEnding: boolean,
	stamp: (at: vide.Source<number>, now: number) -> (),
	stir: (untilAt: number) -> ()
)
	if not isEnding and (not seen.IsUp or seen.Outcome >= 0) then return end
	local panel = state.Siege
	local left = if seen.IsStanding
		then math.clamp((seen.EndsAt - TimeCore.GameClock) / math.max(seen.Seconds, 1), 0, 1)
		else 1
	local time = math.floor(left * SiegePanel.TIME_STEPS) / SiegePanel.TIME_STEPS
	if time ~= panel.Time() then panel.Time(time) end
	if seen.IsStanding ~= panel.IsStanding() then panel.IsStanding(seen.IsStanding) end
	if seen.IsMounted ~= panel.IsMounted() then panel.IsMounted(seen.IsMounted) end
	local shieldLeft = if seen.IsStanding then math.max(0, math.ceil(seen.StartsAt - TimeCore.GameClock)) else 0
	if shieldLeft ~= panel.ShieldLeft() then panel.ShieldLeft(shieldLeft) end
	local bite = BarJuice.Step(chase, seen.Health, 1, dt, now, false)
	if bite > 0 then stir(now + SiegePanel.MOTION_SECONDS) end
	BarJuice.Write(panel.Bar, chase, bite, seen.Health, now)
	if seen.OwnSouls ~= panel.Souls() then
		local rolled = Motion.Out(Progress(now, panel.SoulsAt(), Timing.ROLL))
		panel.SoulsFrom(math.round(Lerp(panel.SoulsFrom(), panel.Souls(), rolled)))
		stamp(panel.SoulsAt, now)
		panel.Souls(seen.OwnSouls)
	end
	local step = if seen.Outcome >= 0 then seen.OwnStep else seen.Step
	if step ~= panel.Step() then
		if step > panel.Step() then stamp(panel.StepAt, now) end
		panel.Step(step)
	end
end

-- Its health bar.
local function healthBar(state: Types.THudState): HealthBar.TBar
	return {
		Look = HEALTH_LOOK,
		Track = state.Siege.Bar,
		Max = whole,
		Cell = 1 / Layout.HEALTH_CELLS,
		MaxCells = Layout.HEALTH_CELLS,
	}
end

-- Whether its panel is up: the HUD draws the event panels' root only while one is.
function SiegePanel.IsUp(state: Types.THudState): boolean
	local panel = state.Siege
	return EventPanel.IsUp(state, panel.At(), panel.EndedAt())
end

-- From HudController, as DrillPanel.Build.
function SiegePanel.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local siege = state.Siege
	local clocks = EventPanel.Clocks(state, siege.At, siege.EndedAt)
	local isOver = clocks.IsOver
	local outcome = siege.Outcome
	local stepColor = derive(function(): Color3
		return SiegeCore.STEP_COLORS[siege.Step()] or CRYSTAL
	end)
	local accent = function(): Color3
		if not isOver() then return CRYSTAL end
		local how = outcome()
		if how == EOutcome.Broken then return HURRY end
		return stepColor()
	end
	local stepAge = derive(function(): number
		return math.min(state.Now() - siege.StepAt(), Timing.RING)
	end)
	local soulAge = derive(function(): number
		return math.min(state.Now() - siege.SoulsAt(), Timing.ROLL)
	end)
	local width = SiegePanel.TIME_STEPS
	local isRunning = function(): boolean
		return not isOver()
	end

	local timeBar = create("Frame")({
		Name = "Time",
		Position = UDim2.fromOffset(Shared.TEXT_LEFT, Layout.TIME_TOP),
		Size = UDim2.fromOffset(width, Layout.TIME_HEIGHT),
		BackgroundColor3 = BAR_BACK,
		BorderSizePixel = 0,
		ZIndex = 2,
		Visible = isRunning,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromOffset(math.round(width * siege.Time()), Layout.TIME_HEIGHT)
			end,
			BackgroundColor3 = function()
				return if siege.Time() < 0.2 then Palette.Gold else CRYSTAL
			end,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			create("UIGradient")({
				Color = ColorSequence.new(CRYSTAL_DEEP, Palette.White),
				Transparency = NumberSequence.new(0.35, 0),
			}),
		}),
	})

	local health = HealthBar.Draw(state, healthBar(state), {
		Name = "Health",
		Position = UDim2.fromOffset(Shared.TEXT_LEFT, Layout.HEALTH_TOP),
		Size = UDim2.fromOffset(width, Layout.HEALTH_HEIGHT),
		ZIndex = 2,
		Visible = isRunning,
	})

	local hint = Lettered.Words({
		Name = "Hint",
		Text = function()
			if siege.IsMounted() then
				return Translate.F("SHIELD DROPS IN {seconds}", { seconds = siege.ShieldLeft() })
			end
			return Translate.Mark("GET ON A TURRET!")
		end,
		Size = Layout.HINT_SIZE,
		Color = Palette.Gold,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, Layout.HINT_GAP),
		ZIndex = 3,
		Visible = function()
			if isOver() or not siege.IsStanding() then return false end
			if siege.IsMounted() then return siege.ShieldLeft() > 0 end
			return (state.Breath() * Timing.HINT_BLINK) % 1 < 0.65
		end,
	})

	local soulsColumn = EventPanel.Column(1, {
		EventPanel.Count(
			Components.Picture(EIcons.Shard, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Shared.COUNT_ICON),
				create("UIScale")({
					Scale = function()
						return 1 + Timing.ICON_SCALE * Motion.Bump(Progress(soulAge(), 0, Timing.ROLL))
					end,
				}),
			}),
			EventPanel.Number({
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Shared.COUNT_SIZE),
				AutomaticSize = Enum.AutomaticSize.X,
				TextColor3 = function()
					return CRYSTAL:Lerp(Palette.White, Motion.Fade(soulAge(), 0, Timing.ROLL))
				end,
				Text = function()
					local p = Motion.Out(Progress(soulAge(), 0, Timing.ROLL))
					return tostring(math.round(Lerp(siege.SoulsFrom(), siege.Souls(), p)))
				end,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.COUNT_SCALE * Motion.Bump(Progress(soulAge(), 0, Timing.ROLL))
					end,
				}),
			})
		),
		EventPanel.Label(Translate.Mark("CRYSTALS")),
	})

	-- Drawn on a count's label (never the engine's), so translated here.
	local stepName = derive(function(): string
		return Translate.T(SiegeCore.Tune.STEP_NAMES[siege.Step()] or "GOLD")
	end)
	local stepSize = derive(function(): number
		local most = Layout.STEP_SIZES[siege.Step()] or Shared.COUNT_SIZE
		return EventPanel.FitSize(stepName(), most, EventPanel.COLUMN_ROOM)
	end)
	local stepPunch = derive(function(): number
		return math.min(Timing.STEP_SCALE, EventPanel.MostScale(stepName(), stepSize(), EventPanel.COLUMN_ROOM))
	end)

	local prizeColumn = EventPanel.Column(2, {
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 1, 0, Shared.COUNT_TOP + Shared.COUNT_SIZE / 2),
			BackgroundTransparency = 1,
			Visible = function()
				return stepAge() < Timing.RING
			end,
			Size = function()
				local grown = math.round(Timing.RING_GROWTH * Motion.Out(Progress(stepAge(), 0, Timing.RING)))
				return UDim2.fromOffset(100 + grown * 2, 30 + grown * 2)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Thickness = 2,
				Color = stepColor,
				Transparency = function()
					return 1 - 0.9 * Motion.Fade(stepAge(), 0, Timing.RING)
				end,
			}),
		}),
		EventPanel.Number({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 1, 0, Shared.COUNT_TOP + Shared.COUNT_SIZE / 2),
			Size = UDim2.new(1, -2, 0, Shared.COUNT_SIZE),
			TextColor3 = function()
				return stepColor():Lerp(Palette.White, Motion.Fade(stepAge(), 0, Timing.STEP))
			end,
			Text = stepName,
			create("UIScale")({
				Scale = function()
					return Lerp(stepPunch(), 1, Motion.OutBack(Progress(stepAge(), 0, Timing.STEP)))
				end,
			}),
		}, stepSize),
		EventPanel.Label(Translate.Mark("PRIZE")),
	})

	return EventPanel.Build({
		Name = "SiegePanel",
		BarBottom = barBottom,
		ClearOfSquare = clearOfSquare,
		Picture = EIcons.SiegeCrystal,
		Title = Translate.Mark("DEFEND THE CRYSTAL"),
		Accent = accent,
		Word = function()
			local how = outcome()
			if how == EOutcome.Broken then return Translate.Mark("CRYSTAL SHATTERED") end
			if how == EOutcome.Recalled then return Translate.Mark("SIEGE CALLED OFF") end
			return Translate.Mark("CRYSTAL HELD!")
		end,
		WordColor = function()
			return if outcome() == EOutcome.Done then Palette.White else Palette.Lavender
		end,
		GlyphScale = function()
			return 1 + Timing.STEP_GLYPH * Motion.Bump(Progress(stepAge(), 0, Timing.STEP))
		end,
		Flash = function()
			local flash = Motion.Fade(stepAge(), 0, Timing.STEP_FLASH)
			return Timing.STEP_FLASH_STRENGTH * flash * flash
		end,
		FlashColor = stepColor,
		Children = { timeBar, health, hint },
		Columns = { soulsColumn, prizeColumn },
	}, clocks)
end

return SiegePanel
