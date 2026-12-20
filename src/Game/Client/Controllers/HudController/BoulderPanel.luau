-- The Boulder Run's panel (EventsController.Boulder.Bar, fed by Sync from HudController): up for the whole event
-- (EventPanel), as the drill's is. Its row says who the boulder hunts (IT'S AFTER YOU! RUN! in red, throbbing, for its
-- target; a teammate's name for the rest; IT'S STUNNED! in gold, punched in, while a slam has it), with the seconds before it cracks at the name line's end, over a row of its
-- size steps lit one by one as it grows (each punched in, the last gold). Its columns count the monsters it flattened
-- (rolled up as they come) and its size.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EventPanel = require(script.Parent.EventPanel)
local Types = require(script.Parent.Types)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local Shared = EventPanel.Layout

-- How it ended: EventsController.Boulder.EOutcome, not required here so the HUD's story builds this offline.
local EOutcome = table.freeze({
	Burst = 0,
	Crumbled = 1,
	Gone = 2,
})

-- In px at 1080.
local Layout = table.freeze({
	-- Who it hunts: its line's middle and size; the seconds left at the name line's end.
	HUNT_MIDDLE = 52,
	HUNT_SIZE = 22,
	SECONDS_SIZE = 20,
	-- Its size steps under it: its top, height and the gap between them (BoulderRunCore's STEPS of them).
	STEPS_TOP = 72,
	STEPS_HEIGHT = 10,
	STEPS_GAP = 4,
})

local Timing = table.freeze({
	-- Hunted: the line throbs THROB times a second, swells by HUNTED_SWELL over HUNTED (as far as its row allows) and
	-- the panel's face is flashed HUNT_FLASH as it turns to this player. Stunned by a slam, the line swells the same
	-- way and the face is flashed gold.
	THROB = 3,
	HUNT_FLASH = 0.5,
	HUNTED = 0.5,
	HUNTED_SWELL = 0.25,
	-- A step grown: its cell punched in from STEP_SCALE over STEP, the glyph thumped GROW_GLYPH.
	STEP = 0.4,
	STEP_SCALE = 2.2,
	GROW_GLYPH = 0.4,
	-- The kills roll up over ROLL, punched.
	ROLL = 0.5,
	COUNT_SCALE = 0.3,
})

-- Its own colours: its molten core's orange, the hunted red, its cells cold and lit.
local ACCENT = Color3.fromRGB(255, 150, 54)
local HUNTED = Color3.fromRGB(255, 64, 48)
local CELL_COLD = Color3.fromRGB(58, 52, 56)
local CELL_LIT = Color3.fromRGB(255, 150, 54)

local BoulderPanel = {}

-- How many size steps it has room for (BoulderRunCore's STEPS).
BoulderPanel.STEPS = 9
BoulderPanel.LEAVE_SECONDS = EventPanel.LEAVE_SECONDS
BoulderPanel.MOTION_SECONDS = math.max(EventPanel.LANDING_SECONDS, Timing.STEP, Timing.ROLL, Timing.HUNTED)

-- What the panel reads of EventsController.Boulder.Bar (not required here, so the HUD's story builds this offline).
export type TSeen = {
	IsUp: boolean,
	CracksAt: number,
	Kills: number,
	Steps: number,
	Target: Player?,
	IsHunted: boolean,
	HuntedAt: number,
	IsStunned: boolean,
	StunnedAt: number,
	OwnGold: number,
	OwnGems: number,
	Outcome: number,
}

-- The panel from `seen` (HudController, once a frame and at its start and end), each change stamped for its gesture
-- through the HUD's `stamp`, a turn to this player keeping the clock running through `stir`. Read only while it runs,
-- or with `isEnding` as it ends. Returns whether this player is hunted (its line throbs).
function BoulderPanel.Sync(
	state: Types.THudState,
	seen: TSeen,
	now: number,
	isEnding: boolean,
	stamp: (at: vide.Source<number>, now: number) -> (),
	stir: (untilAt: number) -> ()
): boolean
	if not isEnding and (not seen.IsUp or seen.Outcome >= 0) then return false end
	local boulder = state.Boulder
	local target = seen.Target
	local name = if target then target.DisplayName else ""
	if name ~= boulder.Target() then boulder.Target(name) end
	if seen.IsHunted ~= boulder.IsHunted() then
		boulder.IsHunted(seen.IsHunted)
		if seen.IsHunted then
			boulder.HuntedAt(UiClock.FromOs(seen.HuntedAt))
			stir(now + Timing.HUNTED)
		end
	end
	if seen.IsStunned ~= boulder.IsStunned() then
		boulder.IsStunned(seen.IsStunned)
		if seen.IsStunned then
			boulder.StunnedAt(UiClock.FromOs(seen.StunnedAt))
			stir(now + Timing.HUNTED)
		end
	end
	local left = math.max(math.ceil(seen.CracksAt - TimeCore.GameClock), 0)
	if left ~= boulder.Left() then boulder.Left(left) end
	if seen.Steps ~= boulder.Steps() then
		if seen.Steps > boulder.Steps() then stamp(boulder.GrewAt, now) end
		boulder.Steps(seen.Steps)
	end
	if seen.Kills ~= boulder.Kills() then
		local rolled = Motion.Out(Progress(now, boulder.KillsAt(), Timing.ROLL))
		boulder.KillsFrom(math.round(Lerp(boulder.KillsFrom(), boulder.Kills(), rolled)))
		stamp(boulder.KillsAt, now)
		boulder.Kills(seen.Kills)
	end

	return seen.IsHunted and not isEnding
end

-- Step `index`'s cell, lit once it has grown that far, the newest punched in.
local function stepCell(state: Types.THudState, index: number, isOver: () -> boolean): Frame
	local boulder = state.Boulder
	local width = EventPanel.ROW_WIDTH
	local count = BoulderPanel.STEPS
	local cell = (width - Layout.STEPS_GAP * (count - 1)) / count
	local x = math.round((index - 1) * (cell + Layout.STEPS_GAP))
	local isLast = index >= count
	local age = derive(function(): number
		if boulder.Steps() ~= index then return Timing.STEP end
		return math.min(state.Now() - boulder.GrewAt(), Timing.STEP)
	end)
	return create("Frame")({
		Name = "Step" .. index,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Shared.TEXT_LEFT + x + math.round(cell / 2),
			Layout.STEPS_TOP + Layout.STEPS_HEIGHT / 2
		),
		Size = UDim2.fromOffset(math.round(cell), Layout.STEPS_HEIGHT),
		BorderSizePixel = 0,
		ZIndex = 2,
		Visible = function()
			return not isOver()
		end,
		BackgroundColor3 = function()
			if boulder.Steps() < index then return CELL_COLD end
			local lit = if isLast then Palette.Gold else CELL_LIT
			return lit:Lerp(Palette.White, Motion.Fade(age(), 0, Timing.STEP) * 0.7)
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		create("UIScale")({
			Scale = function()
				if boulder.Steps() < index then return 1 end
				return Lerp(Timing.STEP_SCALE, 1, Motion.OutBack(Progress(age(), 0, Timing.STEP)))
			end,
		}),
	})
end

-- A column's count: `text` of it (rolled from `from` since `at` when given) with its picture, drawn smaller when it
-- would not fit beside it. Fitted to the amount, never the number rolling up to it, so its size holds through a roll.
local function countColumn(
	state: Types.THudState,
	index: number,
	picture: string,
	label: string,
	text: (shown: number) -> string,
	amount: () -> number,
	from: (() -> number)?,
	at: () -> number,
	seconds: number
): Frame
	local age = derive(function(): number
		return math.min(state.Now() - at(), seconds)
	end)
	local textSize = EventPanel.Fit(function(): string
		return text(amount())
	end, Shared.COUNT_SIZE, EventPanel.COUNT_ROOM)
	return EventPanel.Column(index, {
		EventPanel.Count(
			Components.Picture(picture, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Shared.COUNT_ICON),
			}),
			EventPanel.Number({
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Shared.COUNT_SIZE),
				AutomaticSize = Enum.AutomaticSize.X,
				TextColor3 = function()
					return ACCENT:Lerp(Palette.White, Motion.Fade(age(), 0, seconds))
				end,
				Text = function()
					if not from then return text(amount()) end
					local p = Motion.Out(Progress(age(), 0, seconds))
					return text(math.round(Lerp(from(), amount(), p)))
				end,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.COUNT_SCALE * Motion.Bump(Progress(age(), 0, seconds))
					end,
				}),
			}, textSize)
		),
		EventPanel.Label(label),
	})
end

local function chasing(name: string): string
	return Translate.F("CHASING {name}", { name = name })
end

local function plain(shown: number): string
	return tostring(shown)
end

local function sized(shown: number): string
	return `{shown + 1}/{BoulderPanel.STEPS + 1}`
end

-- Whether its panel is up: the HUD draws the event panels' root only while one is.
function BoulderPanel.IsUp(state: Types.THudState): boolean
	local panel = state.Boulder
	return EventPanel.IsUp(state, panel.At(), panel.EndedAt())
end

-- From HudController, as DrillPanel.Build.
function BoulderPanel.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local boulder = state.Boulder
	local clocks = EventPanel.Clocks(state, boulder.At, boulder.EndedAt)
	local isOver = clocks.IsOver
	local outcome = boulder.Outcome
	local huntedAge = derive(function(): number
		return math.min(state.Now() - boulder.HuntedAt(), Timing.HUNTED)
	end)
	local stunnedAge = derive(function(): number
		return math.min(state.Now() - boulder.StunnedAt(), Timing.HUNTED)
	end)
	local grewAge = derive(function(): number
		return math.min(state.Now() - boulder.GrewAt(), Timing.STEP)
	end)
	local accent = function(): Color3
		if not isOver() then return if boulder.IsHunted() then HUNTED else ACCENT end
		return if outcome() == EOutcome.Burst then Palette.Gold else Palette.Grey
	end

	local huntText = derive(function(): string
		if boulder.IsStunned() then return Translate.T("IT'S STUNNED!") end
		if boulder.IsHunted() then return Translate.T("IT'S AFTER YOU! RUN!") end
		local name = boulder.Target()
		if name == "" then
			return if boulder.Left() <= 0 then Translate.T("IT'S CRACKING...") else Translate.T("ROLLING ON...")
		end
		return EventPanel.Named(chasing, string.upper(name), EventPanel.ROW_WIDTH)
	end)
	-- A long name drawn smaller (cut short past that), and the swell as it turns on you grown only as far as the row.
	local huntSize = EventPanel.Fit(huntText, Layout.HUNT_SIZE, EventPanel.ROW_WIDTH)
	local huntSwell = derive(function(): number
		return math.min(Timing.HUNTED_SWELL, EventPanel.MostScale(huntText(), huntSize(), EventPanel.ROW_WIDTH) - 1)
	end)

	local hunt = create("TextLabel")({
		Name = "Hunt",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(Shared.TEXT_LEFT, Layout.HUNT_MIDDLE),
		Size = UDim2.fromOffset(EventPanel.ROW_WIDTH, Layout.HUNT_SIZE),
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = huntSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoLocalize = false,
		ZIndex = 2,
		Visible = function()
			return not isOver()
		end,
		TextColor3 = function()
			if boulder.IsStunned() then return Palette.Gold end
			if not boulder.IsHunted() then return Palette.White end
			local throb = 0.5 + 0.5 * math.sin(state.Breath() * Timing.THROB * 2 * math.pi)
			return HUNTED:Lerp(Palette.White, throb * 0.35)
		end,
		Text = huntText,
		create("UIScale")({
			Scale = function()
				local age = if boulder.IsStunned() then stunnedAge() else huntedAge()
				return 1 + huntSwell() * Motion.Bump(Progress(age, 0, Timing.HUNTED))
			end,
		}),
	})

	local seconds = create("TextLabel")({
		Name = "Seconds",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(Shared.TEXT_LEFT + EventPanel.ROW_WIDTH, Shared.NAME_TOP),
		Size = UDim2.fromOffset(EventPanel.ROW_WIDTH, Layout.SECONDS_SIZE),
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = Layout.SECONDS_SIZE,
		TextXAlignment = Enum.TextXAlignment.Right,
		AutoLocalize = false,
		TextColor3 = function()
			return if boulder.Left() <= 5 then HUNTED else Palette.White
		end,
		Text = function()
			return `{boulder.Left()}s`
		end,
		ZIndex = 3,
		Visible = function()
			return not isOver()
		end,
	})

	local cells = table.create(BoulderPanel.STEPS)
	for index = 1, BoulderPanel.STEPS do
		cells[index] = stepCell(state, index, isOver)
	end

	local kills = countColumn(
		state,
		1,
		EIcons.MonsterHorde,
		Translate.Mark("FLATTENED"),
		plain,
		boulder.Kills,
		boulder.KillsFrom,
		boulder.KillsAt,
		Timing.ROLL
	)
	local size = countColumn(
		state,
		2,
		EIcons.Boulder,
		Translate.Mark("SIZE"),
		sized,
		boulder.Steps,
		nil,
		boulder.GrewAt,
		Timing.STEP
	)

	return EventPanel.Build({
		Name = "BoulderPanel",
		BarBottom = barBottom,
		ClearOfSquare = clearOfSquare,
		Picture = EIcons.Boulder,
		Title = Translate.Mark("BOULDER RUN"),
		Accent = accent,
		Word = function()
			return if outcome() == EOutcome.Burst then Translate.Mark("IT BURST!") else Translate.Mark("IT CRUMBLED")
		end,
		WordColor = function()
			return if outcome() == EOutcome.Burst then Palette.White else Palette.Lavender
		end,
		GlyphScale = function()
			return 1 + Timing.GROW_GLYPH * Motion.Bump(Progress(grewAge(), 0, Timing.STEP))
		end,
		Flash = function()
			if isOver() then return 0 end
			local lit = Motion.Fade(math.min(huntedAge(), stunnedAge()), 0, Timing.HUNTED)
			return Timing.HUNT_FLASH * lit * lit
		end,
		FlashColor = function()
			return if stunnedAge() < huntedAge() then Palette.Gold else HUNTED
		end,
		Children = { hunt, seconds, cells },
		Columns = { kills, size },
	}, clocks)
end

return BoulderPanel
