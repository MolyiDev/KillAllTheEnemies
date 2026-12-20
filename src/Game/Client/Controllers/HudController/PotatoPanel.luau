-- The Hot Potato's panel (EventsController.Potato.Bar, fed by HudController's syncPotato): up for the whole event
-- (EventPanel), as the drill's is. Its row says who holds the bomb (YOU HAVE IT! PASS IT! in red for its holder, a
-- teammate's name for the rest, who it is falling on while it falls), over a fuse strip that flashes red on every beep
-- and glows hotter as its end nears, never a number of seconds; its glyph thumps and its face flashes on each beep,
-- harder as it heats. Its columns count the passes (punched in as one lands) and, once it goes off, the monsters it
-- took. Its mark over the bomb (Marker) shows every teammate where it is through walls: the bomb thumping with its
-- beeps and its holder's name; its holder has it over their own head and sees none.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local EventPanel = require(script.Parent.EventPanel)
local Overhead = require(script.Parent.Overhead)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local Shared = EventPanel.Layout

-- How it ended: EventsController.Potato.EOutcome, not required here so the HUD's story builds this offline.
local EOutcome = table.freeze({
	Blew = 0,
	Spared = 1,
	Defused = 2,
	Gone = 3,
})

-- In px at 1080.
local Layout = table.freeze({
	-- Who holds it: its line's middle and size; the fuse strip under it, its cells and the gap between them.
	HOLDER_MIDDLE = 52,
	HOLDER_SIZE = 22,
	FUSE_TOP = 72,
	FUSE_HEIGHT = 10,
	FUSE_CELLS = 14,
	FUSE_GAP = 4,
	-- The mark over the bomb: the bomb's picture over its holder's name.
	MARK_WIDTH = 170,
	MARK_HEIGHT = 78,
	MARK_PICTURE = 46,
	MARK_NAME = 20,
})

local Timing = table.freeze({
	-- A beep: the glyph thumped over BEEP by BEEP_GLYPH (and BEEP_GLYPH_HOT more as hot as it gets), the face flashed
	-- BEEP_FLASH (BEEP_FLASH_HOT more), the fuse strip lit over BEEP_STRIP.
	BEEP = 0.16,
	BEEP_GLYPH = 0.12,
	BEEP_GLYPH_HOT = 0.3,
	BEEP_FLASH = 0.06,
	BEEP_FLASH_HOT = 0.28,
	BEEP_STRIP = 0.2,
	-- A pass: its count punched in from PASS_SCALE over PASS, struck white.
	PASS = 0.4,
	PASS_SCALE = 1.9,
	-- The kills roll up over ROLL, punched.
	ROLL = 0.6,
	COUNT_SCALE = 0.3,
	-- YOU HAVE IT! swells by HOLDER_SWELL on a beep.
	HOLDER_SWELL = 0.05,
})

-- Its own colours: the bomb's hot orange, its beep's red, its belt dark between beeps.
local ACCENT = Color3.fromRGB(255, 92, 48)
local BEEP_RED = Color3.fromRGB(255, 52, 40)
local STRIP_COLD = Color3.fromRGB(60, 18, 26)
local STRIP_HOT = Color3.fromRGB(255, 150, 50)

local PotatoPanel = {}

PotatoPanel.LEAVE_SECONDS = EventPanel.LEAVE_SECONDS
PotatoPanel.ROLL_SECONDS = Timing.ROLL
PotatoPanel.MOTION_SECONDS = math.max(EventPanel.LANDING_SECONDS, Timing.PASS, Timing.ROLL)
-- How long a beep's gestures run: the HUD's clock runs that long after each.
PotatoPanel.BEEP_SECONDS = math.max(Timing.BEEP, Timing.BEEP_STRIP)
-- How many steps its heat is written in (its colours change only on a step).
PotatoPanel.HEAT_STEPS = 10

-- What the panel reads of EventsController.Potato.Bar (not required here, so the HUD's story builds this offline).
export type TSeen = {
	IsUp: boolean,
	IsFalling: boolean,
	Holder: Player?,
	IsSelfHolder: boolean,
	Passes: number,
	BeepAt: number,
	Heat: number,
	Bomb: BasePart?,
	Kills: number,
	Outcome: number,
}

-- The panel and mark from `seen` (HudController, once a frame and at its start and end), each change stamped for its
-- gesture through the HUD's `stamp`, each beep keeping its clock running over the thump through `stir`, the heat in
-- whole steps. Read only while it runs, or with `isEnding` as it ends.
function PotatoPanel.Sync(
	state: Types.THudState,
	seen: TSeen,
	now: number,
	isEnding: boolean,
	stamp: (at: vide.Source<number>, now: number) -> (),
	stir: (untilAt: number) -> ()
)
	if not isEnding and (not seen.IsUp or seen.Outcome >= 0) then return end
	local potato = state.Potato
	local holder = seen.Holder
	potato.IsFalling(seen.IsFalling)
	potato.Holder(if holder then holder.DisplayName else "")
	potato.IsSelfHolder(seen.IsSelfHolder)
	potato.Bomb(seen.Bomb)
	potato.Heat(math.floor(seen.Heat * PotatoPanel.HEAT_STEPS) / PotatoPanel.HEAT_STEPS)
	if seen.Passes ~= potato.Passes() then
		if seen.Passes > potato.Passes() then stamp(potato.PassedAt, now) end
		potato.Passes(seen.Passes)
	end
	if seen.BeepAt > -math.huge then
		local beepAt = UiClock.FromOs(seen.BeepAt)
		if beepAt > potato.BeepAt() then
			potato.BeepAt(beepAt)
			stir(beepAt + PotatoPanel.BEEP_SECONDS)
		end
	end
	if seen.Kills ~= potato.Kills() then
		local rolled = Motion.Out(Progress(now, potato.KillsAt(), Timing.ROLL))
		potato.KillsFrom(math.round(Lerp(potato.KillsFrom(), potato.Kills(), rolled)))
		stamp(potato.KillsAt, now)
		potato.Kills(seen.Kills)
	end
end

-- Seconds since its last beep, held once the beep's gesture is over.
local function beepAgeOf(state: Types.THudState)
	local potato = state.Potato
	return derive(function(): number
		return math.min(state.Now() - potato.BeepAt(), PotatoPanel.BEEP_SECONDS)
	end)
end

-- How hot it is, 0 to 1 (its last moment's white-hot counted as full).
local function heatShare(state: Types.THudState): number
	return math.min(state.Potato.Heat(), 1)
end

-- Its mark over the bomb in the world, for everybody but its holder: the bomb thumping with its beeps over its holder's
-- name (the world's lettering, flushing red on each beep), seen through walls at any distance.
function PotatoPanel.Marker(state: Types.THudState): BillboardGui
	local potato = state.Potato
	local beepAge = beepAgeOf(state)
	local function isUp(): boolean
		if potato.Bomb() == nil or state.Phase() == "Ended" then return false end
		return not potato.IsSelfHolder() and potato.Outcome() < 0
	end
	return Overhead.Over(state, {
		Name = "PotatoMark",
		Adornee = potato.Bomb,
		Offset = Vector3.new(0, 2.6, 0),
		Width = Layout.MARK_WIDTH,
		Height = Layout.MARK_HEIGHT,
		IsUp = isUp,
		Bar = function(props)
			local holder = WorldWords.new({
				Name = "Holder",
				Size = Layout.MARK_NAME,
				MaxWidth = Layout.MARK_WIDTH,
				IsVerbatim = true,
			})
			holder.Accent(ACCENT)
			holder.Root.AnchorPoint = Vector2.new(0.5, 1)
			holder.Root.Position = UDim2.fromScale(0.5, 1)
			vide.effect(function()
				holder.Set(potato.Holder())
			end)
			vide.effect(function()
				if isUp() then
					holder.Show()
				else
					holder.Hide()
				end
			end)
			-- Its beeps quicken as it heats: each flushes the name red, however fast they come.
			vide.effect(function()
				potato.BeepAt()
				holder.Flush(BEEP_RED)
			end)
			-- A frame on: vide unparents the mark after its cleanups.
			vide.cleanup(function()
				task.defer(holder.Destroy)
			end)

			local bombBox = Components.PictureBox(Layout.MARK_PICTURE)
			return create("Frame")({
				Name = "Mark",
				BackgroundTransparency = 1,
				props,
				Components.Picture(EIcons.HotPotato, {
					Name = "Bomb",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0, bombBox.Y.Offset / 2),
					Size = bombBox,
					ImageColor3 = function()
						local lit = Motion.Fade(beepAge(), 0, Timing.BEEP)
						return Palette.White:Lerp(BEEP_RED, lit * 0.6)
					end,
					create("UIScale")({
						Scale = function()
							local thump = Timing.BEEP_GLYPH + Timing.BEEP_GLYPH_HOT * heatShare(state)
							return 1 + thump * Motion.Bump(Progress(beepAge(), 0, Timing.BEEP))
						end,
					}),
				}),
				holder.Root,
			})
		end,
	})
end

local function fallingOn(name: string): string
	return Translate.F("FALLING ON {name}", { name = name })
end

local function hasIt(name: string): string
	return Translate.F("{name} HAS IT", { name = name })
end

-- The fuse strip's cell `index`: dark between beeps, lit red on one (from its middle out), warmer as it heats.
local function fuseCell(state: Types.THudState, index: number, beepAge: () -> number, isOver: () -> boolean): Frame
	local potato = state.Potato
	local width = EventPanel.ROW_WIDTH
	local cell = (width - Layout.FUSE_GAP * (Layout.FUSE_CELLS - 1)) / Layout.FUSE_CELLS
	local x = math.round((index - 1) * (cell + Layout.FUSE_GAP))
	local fromMiddle = math.abs((index - 0.5) / Layout.FUSE_CELLS - 0.5) * 2
	return create("Frame")({
		Name = "Cell" .. index,
		Position = UDim2.fromOffset(Shared.TEXT_LEFT + x, Layout.FUSE_TOP),
		Size = UDim2.fromOffset(math.round(cell), Layout.FUSE_HEIGHT),
		BorderSizePixel = 0,
		ZIndex = 2,
		Visible = function()
			return not isOver() and not potato.IsFalling()
		end,
		BackgroundColor3 = function()
			local base = STRIP_COLD:Lerp(STRIP_HOT, heatShare(state) * (1 - fromMiddle * 0.5))
			-- The beep's light runs out from the middle.
			local lit = Motion.Fade(beepAge() - fromMiddle * 0.05, 0, Timing.BEEP_STRIP)
			return base:Lerp(Palette.White, lit * 0.35):Lerp(BEEP_RED, lit * 0.5)
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
	})
end

-- A column's count with its picture: `amount` rolled up from `from` since `at` (the kills, all at once), or with no
-- `from` punched in from big at `at` (the passes, one at a time).
local function countColumn(
	state: Types.THudState,
	index: number,
	picture: string,
	label: string,
	amount: () -> number,
	from: (() -> number)?,
	at: () -> number,
	seconds: number
): Frame
	local age = derive(function(): number
		return math.min(state.Now() - at(), seconds)
	end)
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
					if not from then return tostring(amount()) end
					local p = Motion.Out(Progress(age(), 0, seconds))
					return tostring(math.round(Lerp(from(), amount(), p)))
				end,
				create("UIScale")({
					Scale = function()
						if from then return 1 + Timing.COUNT_SCALE * Motion.Bump(Progress(age(), 0, seconds)) end
						return Lerp(Timing.PASS_SCALE, 1, Motion.OutBack(Progress(age(), 0, seconds)))
					end,
				}),
			})
		),
		EventPanel.Label(label),
	})
end

-- Whether its panel is up: the HUD draws the event panels' root only while one is.
function PotatoPanel.IsUp(state: Types.THudState): boolean
	local panel = state.Potato
	return EventPanel.IsUp(state, panel.At(), panel.EndedAt())
end

-- From HudController, as DrillPanel.Build.
function PotatoPanel.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local potato = state.Potato
	local clocks = EventPanel.Clocks(state, potato.At, potato.EndedAt)
	local isOver = clocks.IsOver
	local outcome = potato.Outcome
	local beepAge = beepAgeOf(state)
	local accent = function(): Color3
		if not isOver() then return ACCENT end
		local how = outcome()
		if how == EOutcome.Blew then return BEEP_RED end
		if how == EOutcome.Spared then return Palette.Gold end
		return Palette.Grey
	end

	-- With room for its swell on a beep: a long name drawn smaller, and cut short past that.
	local holderRoom = EventPanel.ROW_WIDTH / (1 + Timing.HOLDER_SWELL)
	local holderText = derive(function(): string
		if potato.IsSelfHolder() then
			return if potato.IsFalling()
				then Translate.T("INCOMING... ON YOU!")
				else Translate.T("YOU HAVE IT! PASS IT!")
		end
		local format = if potato.IsFalling() then fallingOn else hasIt
		return EventPanel.Named(format, string.upper(potato.Holder()), holderRoom)
	end)

	local holder = create("TextLabel")({
		Name = "Holder",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(Shared.TEXT_LEFT, Layout.HOLDER_MIDDLE),
		Size = UDim2.fromOffset(EventPanel.ROW_WIDTH, Layout.HOLDER_SIZE),
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = EventPanel.Fit(holderText, Layout.HOLDER_SIZE, holderRoom),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoLocalize = false,
		ZIndex = 2,
		Visible = function()
			return not isOver()
		end,
		TextColor3 = function()
			if not potato.IsSelfHolder() or potato.IsFalling() then return Palette.White end
			return BEEP_RED:Lerp(Palette.White, Motion.Fade(beepAge(), 0, Timing.BEEP) * 0.5)
		end,
		Text = holderText,
		create("UIScale")({
			Scale = function()
				if not potato.IsSelfHolder() then return 1 end
				return 1 + Timing.HOLDER_SWELL * Motion.Bump(Progress(beepAge(), 0, Timing.BEEP))
			end,
		}),
	})

	local cells = table.create(Layout.FUSE_CELLS)
	for index = 1, Layout.FUSE_CELLS do
		cells[index] = fuseCell(state, index, beepAge, isOver)
	end

	local passes = countColumn(
		state,
		1,
		EIcons.HotPotato,
		Translate.Mark("PASSES"),
		potato.Passes,
		nil,
		potato.PassedAt,
		Timing.PASS
	)
	local kills = countColumn(
		state,
		2,
		EIcons.MonsterHorde,
		Translate.Mark("KILLED"),
		potato.Kills,
		potato.KillsFrom,
		potato.KillsAt,
		Timing.ROLL
	)

	return EventPanel.Build({
		Name = "PotatoPanel",
		BarBottom = barBottom,
		ClearOfSquare = clearOfSquare,
		Picture = EIcons.HotPotato,
		Title = Translate.Mark("HOT POTATO"),
		Accent = accent,
		Word = function()
			local how = outcome()
			if how == EOutcome.Blew then return Translate.Mark("BOOM!") end
			if how == EOutcome.Spared then return Translate.Mark("SPARED!") end
			return Translate.Mark("DEFUSED")
		end,
		WordColor = function()
			return if outcome() == EOutcome.Defused then Palette.Lavender else Palette.White
		end,
		GlyphScale = function()
			if isOver() then return 1 end
			local thump = Timing.BEEP_GLYPH + Timing.BEEP_GLYPH_HOT * heatShare(state)
			return 1 + thump * Motion.Bump(Progress(beepAge(), 0, Timing.BEEP))
		end,
		Flash = function()
			if isOver() then return 0 end
			local lit = Motion.Fade(beepAge(), 0, Timing.BEEP)
			return (Timing.BEEP_FLASH + Timing.BEEP_FLASH_HOT * heatShare(state)) * lit * lit
		end,
		FlashColor = function()
			return BEEP_RED
		end,
		Children = { holder, cells },
		Columns = { passes, kills },
	}, clocks)
end

return PotatoPanel
