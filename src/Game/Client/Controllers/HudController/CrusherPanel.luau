-- The Crusher's panel (EventsController.Crusher.Bar): up for the whole event (EventPanel), as the drill's is. Its row is
-- the press: its charge bar filling gold, then armed, red and running out as its own slam nears, SHOOT IT! blinking by
-- its name; under it a pip for each slam, lit and punched in as it lands, and the monsters under its plate now,
-- counted in its world label's colours (white for a few, gold toward a full slam, red past it) and punched as the count
-- climbs; a big slam flashes the panel. Its columns roll up the Gold and Gems it paid this player. Its sync, its start
-- and its end are here, called by HudController (whose main chunk is at its local limit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local crusherTune = require(ReplicatedStorage.Shared.Utils.crusherTune)
local EventPanel = require(script.Parent.EventPanel)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local Shared = EventPanel.Layout

-- How it ended: EventsController.Crusher.EOutcome, not required here so the HUD's story builds this offline.
local EOutcome = table.freeze({
	Done = 0,
	Recalled = 1,
	Gone = 2,
})

-- In px at 1080.
local Layout = table.freeze({
	-- The charge bar: its top and height; the pips under it, each this big and this far apart, and the count at the
	-- row's right end.
	BAR_TOP = 42,
	BAR_HEIGHT = 10,
	PIP_TOP = 64,
	PIP = 18,
	PIP_GAP = 7,
	COUNT_TOP = 58,
	COUNT_SIZE = 28,
	-- SHOOT IT! on the name's line, at its right end.
	SHOOT_SIZE = 18,
	-- The Gold and Gems, drawn smaller as they grow (MeteorPanel's).
	PAY_SIZES = { [4] = 32, [5] = 26 },
	THOUSANDS = 100000,
})

local Timing = table.freeze({
	-- A slam's pip punched in from this big, a ring off it; a slam paying a full one's share flashes the panel.
	PIP = 0.4,
	PIP_SCALE = 2.2,
	RING = 0.5,
	RING_GROWTH = 18,
	SLAM_FLASH = 0.45,
	SLAM_FLASH_STRENGTH = 0.45,
	SLAM_GLYPH = 0.4,
	-- The count punched as it climbs.
	COUNT = 0.25,
	COUNT_SCALE = 0.35,
	-- SHOOT IT! blinks this many times a second.
	SHOOT_BLINK = 4,
	-- A new pay rolls up over ROLL, punched and struck white.
	ROLL = 0.45,
	ROLL_SCALE = 0.3,
	ICON_SCALE = 0.4,
})

local GOLD = Palette.Gold
local HOT = Color3.fromRGB(255, 56, 56)
local GEM = Color3.fromRGB(80, 205, 255)
local BAR_BACK = Color3.fromRGB(22, 30, 52)
local UNLIT = Color3.fromRGB(60, 66, 92)
local CHARGE_STEPS = 48
local MOST_SLAMS = 6

local CrusherPanel = {}

CrusherPanel.ROLL_SECONDS = Timing.ROLL
CrusherPanel.LEAVE_SECONDS = EventPanel.LEAVE_SECONDS
CrusherPanel.MOTION_SECONDS = math.max(EventPanel.LANDING_SECONDS, Timing.RING, Timing.SLAM_FLASH)

-- Its sources, in HudController's state as Crusher.
function CrusherPanel.NewState(): Types.TCrusherState
	return {
		At = source(-math.huge),
		EndedAt = source(-math.huge),
		Outcome = source(-1),
		Charge = source(0),
		IsArmed = source(false),
		ArmedLeft = source(1),
		Count = source(0),
		CountAt = source(-math.huge),
		Slams = source(0),
		SlamsTotal = source(crusherTune.Timing.SLAMS),
		SlamAt = source(-math.huge),
		LastCount = source(0),
		Gold = source(0),
		GoldFrom = source(0),
		GoldAt = source(-math.huge),
		Gems = source(0),
		GemsFrom = source(0),
		GemsAt = source(-math.huge),
	}
end

-- What it reads of EventsController.Crusher.Bar (crusherShow.Bar).
export type TSeen = {
	IsUp: boolean,
	Count: number,
	LastCount: number,
	Slams: number,
	SlamsTotal: number,
	Charge: number,
	IsArmed: boolean,
	ArmedLeft: number,
	OwnGold: number,
	OwnGems: number,
	Outcome: number,
}

-- From `seen`, each change stamped for its gesture; its charge in steps. Read only while it runs (or with `isEnding`,
-- as it ends). Returns whether it is armed (its word blinks on the HUD's breath).
function CrusherPanel.Sync(
	state: Types.THudState,
	seen: TSeen,
	now: number,
	isEnding: boolean,
	stamp: (at: vide.Source<number>, now: number) -> ()
): boolean
	if not isEnding and (not seen.IsUp or seen.Outcome >= 0) then return false end
	local panel = state.Crusher
	-- A pay rolled on from the number showing, even mid-roll.
	local function roll(amount: number, shown: vide.Source<number>, from: vide.Source<number>, at: vide.Source<number>)
		if amount == shown() then return end
		local rolled = Motion.Out(Progress(now, at(), Timing.ROLL))
		from(math.round(Lerp(from(), shown(), rolled)))
		stamp(at, now)
		shown(amount)
	end

	panel.Charge(math.floor(seen.Charge * CHARGE_STEPS) / CHARGE_STEPS)
	panel.IsArmed(seen.IsArmed)
	panel.ArmedLeft(math.ceil(seen.ArmedLeft * CHARGE_STEPS) / CHARGE_STEPS)
	panel.SlamsTotal(math.min(seen.SlamsTotal, MOST_SLAMS))
	if seen.Count ~= panel.Count() then
		if seen.Count > panel.Count() then stamp(panel.CountAt, now) end
		panel.Count(seen.Count)
	end
	if seen.Slams ~= panel.Slams() then
		if seen.Slams > panel.Slams() then stamp(panel.SlamAt, now) end
		panel.Slams(seen.Slams)
		panel.LastCount(seen.LastCount)
	end
	roll(seen.OwnGold, panel.Gold, panel.GoldFrom, panel.GoldAt)
	roll(seen.OwnGems, panel.Gems, panel.GemsFrom, panel.GemsAt)

	return seen.IsArmed
end

-- It started (falling, or a player came in on it): the panel lands, showing it as it stands.
function CrusherPanel.Started(state: Types.THudState, seen: TSeen, now: number)
	local panel = state.Crusher
	panel.At(now)
	panel.EndedAt(-math.huge)
	panel.Outcome(-1)
	panel.CountAt(-math.huge)
	panel.SlamAt(-math.huge)
	panel.Slams(seen.Slams)
	panel.LastCount(math.max(seen.LastCount, 0))
	panel.Gold(seen.OwnGold)
	panel.GoldFrom(seen.OwnGold)
	panel.GoldAt(-math.huge)
	panel.Gems(seen.OwnGems)
	panel.GemsFrom(seen.OwnGems)
	panel.GemsAt(-math.huge)
end

-- It ended as `outcome` says (`isGone`: the run ended under it, gone at once), paying this player `gold` and
-- `gems`: the closing banner's kind and its first count, the Gold (nil when gone).
function CrusherPanel.Ended(
	state: Types.THudState,
	outcome: number,
	gold: number,
	gems: number,
	now: number
): (string?, number)
	local panel = state.Crusher
	local isGone = outcome == EOutcome.Gone
	panel.Outcome(outcome)
	panel.IsArmed(false)
	panel.EndedAt(if isGone then now - CrusherPanel.LEAVE_SECONDS else now)
	if isGone then return nil, 0 end
	if outcome == EOutcome.Recalled then return "CrusherGone", 0 end
	return if gold + gems > 0 then "CrusherDone" else "CrusherNone", gold
end

local function payText(amount: number): string
	if amount >= Layout.THOUSANDS then return string.format("%dK", amount // 1000) end
	return tostring(amount)
end

local function paySize(amount: number): number
	local digits = if amount >= Layout.THOUSANDS then 4 else #tostring(amount)
	return Layout.PAY_SIZES[digits] or Shared.COUNT_SIZE
end

-- Its count's colour: white for a few, gold toward a full slam, hot red past it (crusherShow's label's).
local function countColor(count: number): Color3
	local share = crusherTune.Share(count)
	if share >= 1 then return HOT:Lerp(Palette.White, 0.15) end
	return Palette.White:Lerp(GOLD, math.clamp(share * 1.6, 0, 1))
end

-- Slam `index`'s pip.
local function pip(state: Types.THudState, index: number, isOver: () -> boolean): Frame
	local crusher = state.Crusher
	local isLit = function(): boolean
		return crusher.Slams() >= index
	end
	-- Its own slam's age, held at its end (only the newest pip's gesture runs).
	local age = derive(function(): number
		if crusher.Slams() ~= index then return Timing.RING end
		return math.min(state.Now() - crusher.SlamAt(), Timing.RING)
	end)

	return create("Frame")({
		Name = "Pip" .. index,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Shared.TEXT_LEFT + (index - 1) * (Layout.PIP + Layout.PIP_GAP) + Layout.PIP / 2,
			Layout.PIP_TOP + Layout.PIP / 2
		),
		Size = UDim2.fromOffset(Layout.PIP, Layout.PIP),
		BackgroundColor3 = function()
			return if isLit() then GOLD else UNLIT
		end,
		BorderSizePixel = 0,
		ZIndex = 3,
		Visible = function()
			return not isOver() and index <= crusher.SlamsTotal()
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIScale")({
			Scale = function()
				if not isLit() then return 1 end
				return Lerp(Timing.PIP_SCALE, 1, Motion.OutBack(Progress(age(), 0, Timing.PIP)))
			end,
		}),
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
				Color = GOLD,
				Transparency = function()
					return 1 - 0.9 * Motion.Fade(age(), 0, Timing.RING)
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
					return payText(math.round(Lerp(from(), amount(), p)))
				end,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.ROLL_SCALE * Motion.Bump(Progress(rollAge(), 0, Timing.ROLL))
					end,
				}),
			}, function()
				return paySize(amount())
			end)
		),
		EventPanel.Label(label),
	})
end

-- Whether its panel is up: the HUD draws the event panels' root only while one is.
function CrusherPanel.IsUp(state: Types.THudState): boolean
	local panel = state.Crusher
	return EventPanel.IsUp(state, panel.At(), panel.EndedAt())
end

-- From HudController, as DrillPanel.Build.
function CrusherPanel.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local crusher = state.Crusher
	local clocks = EventPanel.Clocks(state, crusher.At, crusher.EndedAt)
	local isOver = clocks.IsOver
	local outcome = crusher.Outcome
	local accent = function(): Color3
		if not isOver() then return GOLD end
		return if outcome() == EOutcome.Done then GOLD else Palette.Grey
	end
	local slamAge = derive(function(): number
		return math.min(state.Now() - crusher.SlamAt(), Timing.SLAM_FLASH)
	end)
	local countAge = derive(function(): number
		return math.min(state.Now() - crusher.CountAt(), Timing.COUNT)
	end)
	local isBig = derive(function(): boolean
		return crusherTune.Share(crusher.LastCount()) >= 1
	end)
	local width = EventPanel.ROW_WIDTH

	local chargeBar = create("Frame")({
		Name = "Charge",
		Position = UDim2.fromOffset(Shared.TEXT_LEFT, Layout.BAR_TOP),
		Size = UDim2.fromOffset(width, Layout.BAR_HEIGHT),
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
				local share = if crusher.IsArmed() then crusher.ArmedLeft() else crusher.Charge()
				return UDim2.fromOffset(math.round(width * share), Layout.BAR_HEIGHT)
			end,
			BackgroundColor3 = function()
				return if crusher.IsArmed() then HOT else GOLD
			end,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			create("UIGradient")({
				Color = ColorSequence.new(Color3.fromRGB(150, 90, 30), Palette.White),
				Transparency = NumberSequence.new(0.3, 0),
			}),
		}),
	})

	local shoot = create("TextLabel")({
		Name = "Shoot",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(Shared.TEXT_LEFT + width, Shared.NAME_TOP),
		Size = UDim2.fromOffset(width, Layout.SHOOT_SIZE),
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextSize = Layout.SHOOT_SIZE,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = HOT,
		Text = "SHOOT IT!",
		ZIndex = 3,
		Visible = function()
			if isOver() or not crusher.IsArmed() then return false end
			return (state.Breath() * Timing.SHOOT_BLINK) % 1 < 0.6
		end,
	})

	-- Right of the pips, drawn smaller for a big crowd rather than over them, and its punch (grown from its right edge,
	-- toward the pips) only as far as its room.
	local countText = derive(function(): string
		return Translate.F("×{count} UNDER", { count = crusher.Count() })
	end)
	local countRoom = derive(function(): number
		return width - crusher.SlamsTotal() * (Layout.PIP + Layout.PIP_GAP) - Layout.PIP_GAP
	end)
	local countSize = derive(function(): number
		return EventPanel.FitSize(countText(), Layout.COUNT_SIZE, countRoom())
	end)
	local countPunch = derive(function(): number
		return math.min(Timing.COUNT_SCALE, EventPanel.MostScale(countText(), countSize(), countRoom()) - 1)
	end)

	local count = create("TextLabel")({
		Name = "Under",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromOffset(Shared.TEXT_LEFT + width, Layout.COUNT_TOP + Layout.COUNT_SIZE / 2),
		Size = UDim2.fromOffset(width, Layout.COUNT_SIZE),
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextSize = countSize,
		TextXAlignment = Enum.TextXAlignment.Right,
		AutoLocalize = false,
		TextColor3 = function()
			return countColor(crusher.Count())
		end,
		Text = countText,
		ZIndex = 3,
		Visible = function()
			return not isOver()
		end,
		create("UIScale")({
			Scale = function()
				return 1 + countPunch() * Motion.Bump(Progress(countAge(), 0, Timing.COUNT))
			end,
		}),
	})

	local pips = table.create(MOST_SLAMS)
	for index = 1, MOST_SLAMS do
		pips[index] = pip(state, index, isOver)
	end

	local goldColumn = payColumn(
		state,
		1,
		EIcons.GoldCoin,
		Translate.Mark("GOLD"),
		GOLD,
		crusher.Gold,
		crusher.GoldFrom,
		crusher.GoldAt
	)
	local gemsColumn =
		payColumn(state, 2, EIcons.Gem, Translate.Mark("GEMS"), GEM, crusher.Gems, crusher.GemsFrom, crusher.GemsAt)

	return EventPanel.Build({
		Name = "CrusherPanel",
		BarBottom = barBottom,
		ClearOfSquare = clearOfSquare,
		Picture = EIcons.Crusher,
		Title = Translate.Mark("CRUSHER"),
		Accent = accent,
		Word = function()
			return if outcome() == EOutcome.Done
				then Translate.Mark("ALL CRUSHED!")
				else Translate.Mark("CRUSHER RECALLED")
		end,
		WordColor = function()
			return if outcome() == EOutcome.Done then Palette.White else Palette.Lavender
		end,
		GlyphScale = function()
			return 1 + Timing.SLAM_GLYPH * Motion.Bump(Progress(slamAge(), 0, Timing.PIP))
		end,
		Flash = function()
			if not isBig() then return 0 end
			local slam = Motion.Fade(slamAge(), 0, Timing.SLAM_FLASH)
			return Timing.SLAM_FLASH_STRENGTH * slam * slam
		end,
		FlashColor = function()
			return GOLD
		end,
		Children = { chargeBar, shoot, count, pips },
		Columns = { goldColumn, gemsColumn },
	}, clocks)
end

return CrusherPanel
