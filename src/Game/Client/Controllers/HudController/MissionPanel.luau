-- The run's mission on the HUD (MissionsController): a plate beside the HEALTH card from the run's start to the
-- mission's end, its picture, its name and how many are done of its count. It lands with a flash, is punched and throws a
-- ring for each one done, and turns green once it is all done. While a stage is on the map it opens downward on its two
-- bars, each the players' (HealthBar) in its own colours: a pair of crystals' health; or the drill's fuel and its health,
-- each beside its picture, over a line that says what to do about it now (the whole of its teaching); or the breaker's key, a cell a
-- piece, then what is left to hold for as it opens a crystal; or while the T-Rex is
-- out, the one piece of armor he can be cracked of, over the same kind of line, which says how it went as he goes under
-- and is held to be read. It is apart from the run's events,
-- whose panels keep their place under the wave: any of them can be up with it. Its per-frame sync lives here too, so
-- HudController's main chunk spends no local on it (it is at Luau's 200-local limit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BarJuice = require(script.Parent.BarJuice)
local HealthBar = require(script.Parent.HealthBar)
local Types = require(script.Parent.Types)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- In px at 1080.
local Layout = table.freeze({
	-- The goal: its left and top (clear of the HEALTH card's brackets, level with its top), its size, and its pieces.
	GOAL = Vector2.new(246, 214),
	GOAL_SIZE = Vector2.new(250, 84),
	GOAL_PICTURE = 62,
	GOAL_PICTURE_X = 44,
	GOAL_TEXT_LEFT = 86,
	GOAL_LABEL_TOP = 14,
	GOAL_LABEL_SIZE = 20,
	GOAL_COUNT_MIDDLE = 56,
	GOAL_COUNT_SIZE = 36,
	-- The pair's bars, one under the other, SIDE in from its edges, and how much they open it by.
	BAR_TOPS = table.freeze({ 88, 114 }),
	BAR_HEIGHT = 20,
	BAR_CELLS = 10,
	BAR_SIDE = 14,
	-- The drill's: its bars in from its left past their pictures (this big, about this x), and its word under them.
	ICON = 30,
	ICON_X = 29,
	ICON_BAR_LEFT = 50,
	WORD_MIDDLE = 152,
	WORD_SIZE = 20,
	WORD_OPEN_HEIGHT = 90,
	-- One bar's word, under it, and how much the two open it by.
	ONE_WORD_MIDDLE = 126,
	ONE_WORD_OPEN_HEIGHT = 62,
})

local Timing = table.freeze({
	-- The goal landing: from this big, white over FLASH, one ring.
	IN = 0.26,
	IN_SCALE = 1.35,
	FLASH = 0.35,
	RING = 0.55,
	RING_GROWTH = 34,
	-- One more done: the count punched from this big, the picture bumped, a ring.
	COUNT = 0.42,
	COUNT_SCALE = 1.8,
	PICTURE_BUMP = 0.35,
	-- All done, it stays this long in green, then goes.
	DONE_HOLD = 5,
	OUT = 0.3,
	-- Opening on a pair, and closing once both are broken and their emptied bars have been seen.
	OPEN = 0.24,
	CLOSE_HOLD = 0.9,
	-- One whose word says how it went is held to be read.
	READ_HOLD = 2.2,
	CLOSE = 0.2,
	-- The drill's word changed: struck white and punched from this big.
	WORD = 0.4,
	WORD_SCALE = 1.25,
})

local CRYSTAL = Color3.fromRGB(226, 110, 255)

-- What the drill's plate says to do: kill in its ring; get into it; be seen mending it; get back to one broken down.
local EWord = table.freeze({
	Stay = 0,
	GetIn = 1,
	Repairing = 2,
	GoRepair = 3,
	-- The T-Rex's: which piece to crack, that it cracked, or that he went under with it whole. By the piece's number in
	-- BossesCore.ARMOR, from these on.
	Crack = 10,
	Cracked = 20,
	Gone = 30,
	-- Rescue Bravo's (Kinds/Bravo's EWord): the key's carriers, the opening, and who is out, by their number, from 50 on.
	Carriers = 40,
	Hold = 41,
	Freed = 50,
	-- The crystals'.
	Shoot = 60,
})
local REX_GREEN = Color3.fromRGB(74, 235, 120)
local AMBER = Color3.fromRGB(255, 193, 59)
local BREAKER_BLUE = Color3.fromRGB(89, 191, 255)
local WORDS = table.freeze({
	[EWord.Stay] = table.freeze({ Text = "STAY IN THE RING", Color = Color3.fromRGB(255, 193, 59) }),
	[EWord.GetIn] = table.freeze({ Text = "GET IN THE RING", Color = Palette.White }),
	[EWord.Repairing] = table.freeze({ Text = "REPAIRING", Color = Palette.Green }),
	[EWord.GoRepair] = table.freeze({ Text = "GET CLOSE TO REPAIR", Color = Color3.fromRGB(255, 92, 92) }),
	[EWord.Crack + 1] = table.freeze({ Text = "CRACK ITS TAIL", Color = AMBER }),
	[EWord.Crack + 2] = table.freeze({ Text = "CRACK ITS BACK", Color = AMBER }),
	[EWord.Crack + 3] = table.freeze({ Text = "CRACK ITS HEAD", Color = AMBER }),
	[EWord.Cracked + 1] = table.freeze({ Text = "TAIL CRACKED!", Color = REX_GREEN }),
	[EWord.Cracked + 2] = table.freeze({ Text = "BACK CRACKED!", Color = REX_GREEN }),
	[EWord.Cracked + 3] = table.freeze({ Text = "HEAD CRACKED!", Color = REX_GREEN }),
	[EWord.Gone] = table.freeze({ Text = "IT WILL BE BACK", Color = Palette.White }),
	[EWord.Shoot] = table.freeze({ Text = "SHOOT THE CRYSTALS", Color = AMBER }),
	[EWord.Carriers] = table.freeze({ Text = "KILL THE BLUE ONES", Color = BREAKER_BLUE }),
	[EWord.Hold] = table.freeze({ Text = "HOLD THEM OFF", Color = AMBER }),
	[EWord.Freed + 1] = table.freeze({ Text = "REYES IS FREE!", Color = Palette.Green }),
	[EWord.Freed + 2] = table.freeze({ Text = "KANE IS FREE!", Color = Palette.Green }),
	[EWord.Freed + 3] = table.freeze({ Text = "MIRA IS FREE!", Color = Palette.Green }),
	[EWord.Freed + 4] = table.freeze({ Text = "DOC IS FREE!", Color = Palette.Green }),
}) :: { [number]: { Text: string, Color: Color3 } }

-- The banner's words for each piece cracked.
local CRACKED = table.freeze({
	Translate.Mark("TAIL CRACKED"),
	Translate.Mark("BACK CRACKED"),
	Translate.Mark("HEAD CRACKED"),
})

local MissionPanel = {}

-- How long its clock runs on past a pair's end, at the longest, and for any one gesture.
MissionPanel.LEAVE_SECONDS = Timing.CLOSE_HOLD + Timing.CLOSE
MissionPanel.CLOSE_SECONDS = Timing.READ_HOLD + Timing.CLOSE
MissionPanel.MOTION_SECONDS = math.max(Timing.OPEN, Timing.RING, Timing.COUNT)
-- How long the goal's clock runs once all is done: until it has gone.
MissionPanel.DONE_SECONDS = Timing.DONE_HOLD + Timing.OUT

-- A crystal's bar: violet round a dark well, souring to pink.
local HEALTH_LOOK = table.freeze({
	Rim = Color3.fromRGB(74, 34, 110),
	Well = Color3.fromRGB(18, 8, 30),
	Full = CRYSTAL,
	Low = Color3.fromRGB(255, 92, 170),
	Given = Color3.fromRGB(246, 220, 255),
	Divider = Color3.fromRGB(58, 14, 84),
	Shine = 0.3,
}) :: HealthBar.TLook

-- The drill's: its fuel amber, its health the repair's green souring to red.
local FUEL_LOOK = table.freeze({
	Rim = Color3.fromRGB(104, 58, 12),
	Well = Color3.fromRGB(30, 16, 6),
	Full = Color3.fromRGB(255, 176, 48),
	Low = Color3.fromRGB(255, 150, 36),
	Given = Color3.fromRGB(255, 236, 178),
	Divider = Color3.fromRGB(110, 48, 8),
	Shine = 0.3,
}) :: HealthBar.TLook
local REPAIR_LOOK = table.freeze({
	Rim = Color3.fromRGB(16, 74, 44),
	Well = Color3.fromRGB(8, 24, 18),
	Full = Color3.fromRGB(82, 224, 132),
	Low = Color3.fromRGB(255, 74, 74),
	Given = Color3.fromRGB(206, 255, 222),
	Divider = Color3.fromRGB(14, 78, 44),
	Shine = 0.3,
}) :: HealthBar.TLook

-- The T-Rex's armor: the green of his crystal, paling to white as it is about to crack.
local ARMOR_LOOK = table.freeze({
	Rim = Color3.fromRGB(16, 78, 40),
	Well = Color3.fromRGB(6, 24, 14),
	Full = REX_GREEN,
	Low = Color3.fromRGB(206, 255, 170),
	Given = Color3.fromRGB(214, 255, 224),
	Divider = Color3.fromRGB(12, 84, 42),
	Shine = 0.3,
}) :: HealthBar.TLook

-- The breaker's key: its blue, a cell a piece.
local KEY_LOOK = table.freeze({
	Rim = Color3.fromRGB(20, 62, 116),
	Well = Color3.fromRGB(8, 16, 34),
	Full = BREAKER_BLUE,
	Low = BREAKER_BLUE,
	Given = Color3.fromRGB(206, 236, 255),
	Divider = Color3.fromRGB(12, 44, 96),
	Shine = 0.3,
}) :: HealthBar.TLook

-- Each mission's plate, by its data's Name: its picture, its bars' looks and cells, each bar's picture, its word's middle
-- (nil: no word), how much it opens by, and how long it is held open past its stage's end.
type TPlate = {
	Picture: string,
	Bars: { { Look: HealthBar.TLook, Cells: number, Icon: string? } },
	Word: number?,
	Open: number,
	Hold: number,
}
local PLATES: { [string]: TPlate } = table.freeze({
	Crystals = {
		Picture = EIcons.MeteorCrystal,
		Bars = {
			{ Look = HEALTH_LOOK, Cells = Layout.BAR_CELLS },
			{ Look = HEALTH_LOOK, Cells = Layout.BAR_CELLS },
		},
		Word = Layout.WORD_MIDDLE,
		Open = Layout.WORD_OPEN_HEIGHT,
		Hold = Timing.CLOSE_HOLD,
	},
	Drill = {
		Picture = EIcons.MegaDrill,
		Bars = {
			{ Look = FUEL_LOOK, Cells = 8, Icon = EIcons.EnergyBolt },
			{ Look = REPAIR_LOOK, Cells = Layout.BAR_CELLS, Icon = EIcons.UpgradeArmor },
		},
		Word = Layout.WORD_MIDDLE,
		Open = Layout.WORD_OPEN_HEIGHT,
		Hold = Timing.CLOSE_HOLD,
	},
	Bravo = {
		Picture = EIcons.BravoHead,
		Bars = {
			{ Look = KEY_LOOK, Cells = 3, Icon = EIcons.EnergyBolt },
		},
		Word = Layout.ONE_WORD_MIDDLE,
		Open = Layout.ONE_WORD_OPEN_HEIGHT,
		Hold = Timing.READ_HOLD,
	},
	TRex = {
		Picture = EIcons.CrystalTRex,
		Bars = {
			{ Look = ARMOR_LOOK, Cells = Layout.BAR_CELLS, Icon = EIcons.UpgradeArmor },
		},
		Word = Layout.ONE_WORD_MIDDLE,
		Open = Layout.ONE_WORD_OPEN_HEIGHT,
		Hold = Timing.READ_HOLD,
	},
})

-- What it reads of MissionsController.State, and of its stage's bar (MissionsController.Stage).
export type TGoalSeen = { Id: number, Done: number, NextRound: number, IsDone: boolean }
export type TPairSeen = {
	IsUp: boolean,
	Places: { { State: number, Health: number } },
	IsDown: boolean?,
	Repairers: number?,
	IsInRing: boolean?,
	Piece: number?,
	Stand: number?,
	Rescue: number?,
}

local chases = { BarJuice.NewChase(1), BarJuice.NewChase(1) }

local function whole(): number
	return 1
end

-- What the plate says now: Bravo's own word, the T-Rex's by his piece and how he stands (Kinds/TRex's EStand), the
-- drill's by its ring, else the crystals'.
local function wordOf(seen: TPairSeen): number
	if seen.Rescue then return seen.Rescue end
	local piece = seen.Piece
	if piece then
		if seen.Stand == 2 then return EWord.Gone end
		return (if seen.Stand == 1 then EWord.Cracked else EWord.Crack) + piece
	end
	if seen.IsInRing == nil then return EWord.Shoot end
	if seen.IsDown then return if seen.IsInRing then EWord.Repairing else EWord.GoRepair end
	return if seen.IsInRing then EWord.Stay else EWord.GetIn
end

-- Its sources in the HUD's state (Types.TMissionState).
function MissionPanel.NewState(): Types.TMissionState
	return {
		Id = source(0),
		GoalAt = source(-math.huge),
		Done = source(0),
		DoneAt = source(-math.huge),
		IsDone = source(false),
		FinishedAt = source(-math.huge),
		At = source(-math.huge),
		EndedAt = source(-math.huge),
		Bars = { BarJuice.NewTrack(), BarJuice.NewTrack() },
		Word = source(EWord.GetIn),
		WordAt = source(-math.huge),
	}
end

-- The banner that says what a stage asks as it comes on (EventKinds), nil for one that comes with a show of its own.
function MissionPanel.GoalKind(seen: TPairSeen): string?
	local word = wordOf(seen)
	if word == EWord.Shoot then return "GoalCrystals" end
	if word == EWord.Carriers then return "GoalBravo" end
	return if seen.IsInRing ~= nil then "GoalDrill" else nil
end

-- What the banner says of a stage just ended: the piece the T-Rex was cracked of, nil for any other end.
function MissionPanel.CrackedName(seen: TPairSeen): string?
	return if seen.Piece and seen.Stand == 1 then CRACKED[seen.Piece] else nil
end

-- Whether its plate is up (Build's Visible): the HUD draws the event panels' root only while one is.
function MissionPanel.IsUp(state: Types.THudState): boolean
	local panel = state.Mission
	local phase = state.Phase()
	if panel.Id() == 0 or phase == "Ended" or phase == "Waiting" then return false end
	return not panel.IsDone() or state.Now() - panel.FinishedAt() < MissionPanel.DONE_SECONDS
end

-- A stage comes (MissionsController.OnStageStarted): everything as it starts.
function MissionPanel.Started(state: Types.THudState, seen: TPairSeen, now: number)
	local panel = state.Mission
	panel.At(now)
	panel.EndedAt(-math.huge)
	for index, place in seen.Places do
		BarJuice.Step(chases[index], place.Health, 1, 0, now, true)
		BarJuice.Write(panel.Bars[index], chases[index], 0, place.Health, now)
	end
	panel.Word(wordOf(seen))
	panel.WordAt(-math.huge)
end

-- The pair is over, both broken, or taken away with the run (`isBroken` false): then it goes at once.
function MissionPanel.Ended(state: Types.THudState, isBroken: boolean, now: number)
	state.Mission.EndedAt(if isBroken then now else now - MissionPanel.CLOSE_SECONDS)
end

-- Once a frame: each change stamped for its gesture. `isEnding`: the pair's last word, read as it ends.
function MissionPanel.Sync(
	state: Types.THudState,
	goal: TGoalSeen,
	pair: TPairSeen,
	now: number,
	dt: number,
	isEnding: boolean,
	stamp: (at: vide.Source<number>, now: number) -> (),
	stir: (untilAt: number) -> ()
)
	local panel = state.Mission
	if goal.Id ~= panel.Id() then
		panel.Id(goal.Id)
		panel.Done(goal.Done)
		panel.DoneAt(-math.huge)
		panel.IsDone(goal.IsDone)
		panel.FinishedAt(if goal.IsDone then -math.huge else math.huge)
		if goal.Id ~= 0 then stamp(panel.GoalAt, now) end
	end
	if goal.Done ~= panel.Done() then
		if goal.Done > panel.Done() then stamp(panel.DoneAt, now) end
		panel.Done(goal.Done)
	end
	if goal.IsDone ~= panel.IsDone() then
		panel.IsDone(goal.IsDone)
		panel.FinishedAt(if goal.IsDone then now else math.huge)
		if goal.IsDone then stir(now + MissionPanel.DONE_SECONDS) end
	end

	-- The T-Rex's piece empties after the blow that cracked it, and Bravo's word says who is out, on the plate held open to
	-- be read.
	local isHeld = (pair.Piece ~= nil or pair.Rescue ~= nil) and now - panel.EndedAt() < MissionPanel.CLOSE_SECONDS
	if not isEnding and not pair.IsUp and not isHeld then return end
	local word = wordOf(pair)
	if word ~= panel.Word() then
		panel.Word(word)
		stamp(panel.WordAt, now)
	end
	for index, place in pair.Places do
		local bite = BarJuice.Step(chases[index], place.Health, 1, dt, now, false)
		if bite > 0 then stir(now + MissionPanel.MOTION_SECONDS) end
		BarJuice.Write(panel.Bars[index], chases[index], bite, place.Health, now)
	end
end

-- A plate's two bars, each past its picture where it has one, and its word's line. Laid for it open.
local function drawBars(state: Types.THudState, plate: TPlate, isOpen: () -> boolean): { Instance }
	local panel = state.Mission
	local made: { Instance } = {}
	for index, bar in plate.Bars do
		local left = if bar.Icon then Layout.ICON_BAR_LEFT else Layout.BAR_SIDE
		table.insert(
			made,
			HealthBar.Draw(state, {
				Look = bar.Look,
				Track = panel.Bars[index],
				Max = whole,
				Cell = 1 / bar.Cells,
				MaxCells = bar.Cells,
			}, {
				Name = `Health{index}`,
				Position = UDim2.fromOffset(left, Layout.BAR_TOPS[index]),
				Size = UDim2.fromOffset(Layout.GOAL_SIZE.X - left - Layout.BAR_SIDE, Layout.BAR_HEIGHT),
				ZIndex = 2,
				Visible = isOpen,
			})
		)
		if not bar.Icon then continue end
		table.insert(
			made,
			Components.Picture(bar.Icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.ICON_X, Layout.BAR_TOPS[index] + Layout.BAR_HEIGHT / 2),
				Size = Components.PictureBox(Layout.ICON),
				Visible = isOpen,
				ZIndex = 3,
			})
		)
	end
	local wordMiddle = plate.Word
	if not wordMiddle then return made end

	local struck = derive(function(): number
		return math.min(state.Now() - panel.WordAt(), Timing.WORD)
	end)
	table.insert(
		made,
		create("TextLabel")({
			Name = "Word",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.GOAL_SIZE.X / 2, wordMiddle),
			Size = UDim2.fromOffset(Layout.GOAL_SIZE.X - 16, Layout.WORD_SIZE + 4),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.Display,
			TextSize = Layout.WORD_SIZE,
			TextColor3 = function()
				return (WORDS[panel.Word()] or WORDS[EWord.Stay]).Color:Lerp(
					Palette.White,
					Motion.Fade(struck(), 0, Timing.WORD)
				)
			end,
			Text = function()
				return (WORDS[panel.Word()] or WORDS[EWord.Stay]).Text
			end,
			Visible = isOpen,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return Lerp(Timing.WORD_SCALE, 1, Motion.Decelerate(Progress(struck(), 0, Timing.WORD)))
				end,
			}),
		}) :: Instance
	)
	return made
end

function MissionPanel.Build(state: Types.THudState): Frame
	local panel = state.Mission
	local data = derive(function()
		return DataCore.Missions.ById[panel.Id()]
	end)
	local count = derive(function(): number
		local mission = data()
		return if mission then mission.Count else 0
	end)
	local accent = derive(function(): Color3
		if panel.IsDone() then return Palette.Green end
		local mission = data()
		return if mission then mission.Accent else CRYSTAL
	end)
	local landed = derive(function(): number
		return math.min(state.Now() - panel.GoalAt(), Timing.RING)
	end)
	-- Its newest gesture's age: one more done, or all of it.
	local age = derive(function(): number
		local at = math.max(panel.DoneAt(), if panel.IsDone() then panel.FinishedAt() else -math.huge)
		return math.min(state.Now() - at, Timing.RING)
	end)
	local leaving = derive(function(): number
		if not panel.IsDone() then return 0 end
		return Motion.Accelerate(Progress(state.Now() - panel.FinishedAt(), Timing.DONE_HOLD, Timing.OUT))
	end)
	local plate = derive(function(): TPlate
		local mission = data()
		return if mission then PLATES[mission.Name] or PLATES.Crystals else PLATES.Crystals
	end)
	-- How far it stands open on a pair's bars.
	local opened = derive(function(): number
		local now, at, endedAt = state.Now(), panel.At(), panel.EndedAt()
		if at == -math.huge then return 0 end
		local open = Motion.Decelerate(Progress(now - at, 0, Timing.OPEN))
		if endedAt < at then return open end
		return open * (1 - Motion.Accelerate(Progress(now - endedAt, plate().Hold, Timing.CLOSE)))
	end)
	local height = derive(function(): number
		return Layout.GOAL_SIZE.Y + 2 * math.round(plate().Open / 2 * opened())
	end)
	local function isOpen(): boolean
		return opened() > 0
	end
	-- Built for the mission the run has: a run takes one on once, and the console another.
	local bars = vide.show(function()
		return panel.Id() ~= 0
	end, function()
		return vide.switch(plate)({
			[PLATES.Crystals] = function()
				return drawBars(state, PLATES.Crystals, isOpen)
			end,
			[PLATES.Drill] = function()
				return drawBars(state, PLATES.Drill, isOpen)
			end,
			[PLATES.Bravo] = function()
				return drawBars(state, PLATES.Bravo, isOpen)
			end,
			[PLATES.TRex] = function()
				return drawBars(state, PLATES.TRex, isOpen)
			end,
		})
	end)
	local size = Layout.GOAL_SIZE
	local ringShare = function(): number
		return Progress(math.min(landed(), age()), 0, Timing.RING)
	end

	return create("Frame")({
		Name = "MissionGoal",
		-- About its left middle, where it is aligned: it grows toward the fight, never over the cards.
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.GOAL.X, Layout.GOAL.Y + height() / 2)
		end,
		Size = function()
			return UDim2.fromOffset(size.X, height())
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return MissionPanel.IsUp(state)
		end,
		create("UIScale")({
			Scale = function()
				return Lerp(Timing.IN_SCALE, 1, Motion.Decelerate(Progress(landed(), 0, Timing.IN))) * (1 - leaving())
			end,
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grown = 2 * math.round(Timing.RING_GROWTH * Motion.Out(ringShare()))
				return UDim2.new(1, grown, 1, grown)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ringShare() < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			create("UIStroke")({ Thickness = 2, Color = accent, Transparency = ringShare }),
		}),
		Components.Panel({
			Stroke = accent,
			Glow = accent,
			GlowTransparency = 0.6,
			Brackets = true,
			HasInsetLine = false,
		}, {
			Size = UDim2.fromScale(1, 1),
			-- Its bars are laid for it open: cut off at its edge while it opens and closes.
			create("Frame")({
				Name = "Bars",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 2,
				bars,
			}),
			Components.Picture(function()
				return plate().Picture
			end, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.GOAL_PICTURE_X, size.Y / 2),
				Size = Components.PictureBox(Layout.GOAL_PICTURE),
				ZIndex = 2,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.PICTURE_BUMP * Motion.Bump(Progress(age(), 0, Timing.COUNT))
					end,
				}),
			}),
			create("TextLabel")({
				Name = "Label",
				Position = UDim2.fromOffset(Layout.GOAL_TEXT_LEFT, Layout.GOAL_LABEL_TOP),
				Size = UDim2.fromOffset(size.X - Layout.GOAL_TEXT_LEFT - 10, Layout.GOAL_LABEL_SIZE),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.Display,
				TextSize = Layout.GOAL_LABEL_SIZE,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = accent,
				Text = function()
					local mission = data()
					return if mission then mission.CountLabel else ""
				end,
				ZIndex = 2,
			}),
			create("TextLabel")({
				Name = "Count",
				-- About its left middle: the punch grows it along its own line.
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.GOAL_TEXT_LEFT, Layout.GOAL_COUNT_MIDDLE),
				Size = UDim2.fromOffset(size.X - Layout.GOAL_TEXT_LEFT - 10, Layout.GOAL_COUNT_SIZE),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.Display,
				TextSize = Layout.GOAL_COUNT_SIZE,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutoLocalize = false,
				TextColor3 = function()
					return Palette.White:Lerp(accent(), Motion.Fade(age(), 0, Timing.COUNT))
				end,
				Text = function()
					return if panel.IsDone() then Translate.T("DONE!") else `{panel.Done()} / {count()}`
				end,
				ZIndex = 2,
				create("UIScale")({
					Scale = function()
						return Lerp(Timing.COUNT_SCALE, 1, Motion.OutBack(Progress(age(), 0, Timing.COUNT)))
					end,
				}),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 4,
				BackgroundTransparency = function()
					local born = Motion.Fade(landed(), 0, Timing.FLASH)
					local struck = Motion.Fade(age(), 0, Timing.FLASH)
					return 1 - math.max(0.95 * born * born, 0.5 * struck * struck)
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	})
end

return MissionPanel
