--!nonstrict
-- The panel a trip home ends on, over the black after the pod has climbed out of sight, in the results screen's look
-- (HudController/Results, its pieces Utils/resultParts): EXTRACTED stamped under the drop pod, the run on a green card
-- (the wave counted up and slammed down, the kills, the time, the bosses as the details panels' stats) and what it paid
-- on a blue one, each source of Gems a plate of its own that bursts its Gems into the total in turn (UI/GemPayout,
-- UI.md 5j), the last landing striking the gem; then PLAY AGAIN (a new run straight away) and LOBBY under the
-- countdown to the lobby. A mission done rolls for a piece of Bravo's armor on a strip between them (Utils/armorRoll),
-- once the Gems are in. The tutorial's (PlanTutorial.md 4) is the same panel: Bravo's four stamped ALIVE (each
-- their own live face, bravoFace's, relieved and then glad as the stamp lands), the crystal sample in the lab, and the
-- mission it leads to. Every picture by words is lettered with them (Lettered.Picture).
-- Drawing only, on UiClock; the owner closes it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local SegmentBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SegmentBar)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local StatParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.StatParts)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local escapeWords = require(script.Parent.escapeWords)
local armorRoll = require(script.Parent.armorRoll)
local resultParts = require(script.Parent.resultParts)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- Px at 1080, from the panel's corner (a card's pieces from the card's).
local Layout = table.freeze({
	PANEL_WIDTH = 1080,
	-- The tutorial's panel ends under its cards; the run's carries its buttons under them.
	PANEL_HEIGHT = 628,
	PANEL_HEIGHT_BUTTONS = 744,
	-- The header: the pod's middle and longer side, the title, RETURNING IN and its badge ending at the right, the rule
	-- under them all.
	POD = Vector2.new(66, 54),
	POD_SIZE = 76,
	TITLE = Vector2.new(116, 22),
	TITLE_SIZE = 60,
	RIGHT = 1046,
	RETURN_Y = 52,
	RETURN_SIZE = 20,
	RETURN_GAP = 14,
	BADGE_SIZE = 40,
	BADGE_TEXT = 24,
	RULE = Vector2.new(32, 104),
	RULE_WIDTH = 1016,

	-- The run's card on the left, the Gems' at the top right and three plates under it.
	LEFT = Vector2.new(32, 128),
	LEFT_SIZE = Vector2.new(400, 468),
	GEMS = Vector2.new(456, 128),
	GEMS_SIZE = Vector2.new(592, 200),
	ROWS_Y = 348,
	ROW = Vector2.new(592, 72),
	ROW_GAP = 16,

	-- The run's card: the wave in its middle, three stats over their lines under it (StatParts).
	WAVE_LABEL_Y = 40,
	WAVE_LABEL_SIZE = 23,
	WAVE_VALUE_Y = 118,
	WAVE_VALUE_SIZE = 110,
	STATS_X = 32,
	STATS_Y = 210,
	STAT_STEP = 82,

	-- The Gems' card: its label and the total at its top, the big gem and the count. The gem and the count are his
	-- results' pair (Longest 67 by letters 94), whose lettered under-layer is baked.
	GEMS_LABEL = Vector2.new(28, 30),
	GEMS_LABEL_SIZE = 22,
	TOTAL_SIZE = 24,
	GEM = Vector2.new(72, 124),
	GEM_SIZE = 67,
	GEMS_VALUE = Vector2.new(128, 124),
	GEMS_VALUE_SIZE = 94,

	-- A plate: its picture's middle and size, the caption, the amount ending at its right.
	ROW_ICON = Vector2.new(42, 36),
	ROW_ICON_SIZE = 42,
	ROW_LABEL_X = 80,
	ROW_LABEL_SIZE = 26,
	-- A plate with a line under its caption: both middles, and the line's letters.
	ROW_LABEL_UP = 24,
	ROW_NOTE_Y = 51,
	ROW_NOTE_SIZE = 20,
	ROW_VALUE_RIGHT = 566,
	ROW_VALUE_SIZE = 34,

	-- The buttons under the cards: his results' LOBBY, PLAY AGAIN and its count, at his sizes for their words.
	LOBBY = Vector2.new(32, 620),
	LOBBY_SIZE = Vector2.new(300, 100),
	AGAIN = Vector2.new(352, 620),
	AGAIN_SIZE = Vector2.new(566, 100),
	VOTES = Vector2.new(938, 620),
	VOTES_SIZE = Vector2.new(110, 100),
	-- The armor's strip, over the buttons: the panel grows by it and they go down by as much.
	ARMOR = Vector2.new(32, 620),
	ARMOR_ROOM = armorRoll.HEIGHT + 24,
	VOTES_VALUE_Y = 24,
	VOTES_VALUE_SIZE = 37,
	VOTES_LABEL_Y = 66,
	VOTES_LABEL_SIZE = 20,

	-- The tutorial: BRAVO FOUND over Bravo's four plates on the left card, the sample's card, the next mission's.
	BRAVO_Y = 46,
	BRAVO_SIZE = 38,
	TROOPERS_Y = 90,
	TROOPER = Vector2.new(368, 80),
	TROOPER_GAP = 14,
	-- The face's middle: its portrait (outlined) at two px a pixel.
	TROOPER_FACE = Vector2.new(44, 40),
	TROOPER_FACE_PIXEL = 2,
	TROOPER_NAME_X = 88,
	TROOPER_NAME_SIZE = 28,
	-- The stamp's middle, and its size: its word at 20 px, the least a word is drawn at.
	TROOPER_STAMP_X = 278,
	TROOPER_STAMP_SCALE = 0.84,
	SHARD = Vector2.new(104, 120),
	SHARD_SIZE = 112,
	-- The sample's words: ANALYZING and what for, from here.
	LAB_X = 200,
	LAB_WORD_Y = 92,
	LAB_WORD_SIZE = 36,
	LAB_LINE_Y = 138,
	LAB_LINE_SIZE = 22,
	LAB_LINE_GAP = 28,
	NEXT_SIZE = Vector2.new(592, 248),
	NEXT_LABEL = Vector2.new(28, 34),
	NEXT_LABEL_SIZE = 22,
	NEXT_WORD = Vector2.new(28, 98),
	NEXT_WORD_SIZE = 46,
	NEXT_LINE = Vector2.new(28, 146),
	NEXT_LINE_SIZE = 22,
	NEXT_BAR = Vector2.new(28, 190),
	NEXT_BAR_WIDTH = 330,
	NEXT_COUNT = Vector2.new(358, 34),
	-- The mission's trooper standing at the card's right, cut by its foot.
	NEXT_HERO = Vector2.new(494, 272),
	NEXT_HERO_SIZE = 244,

	-- The room round a dealt piece inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 48,
})

-- Each lettered picture's outline, as a share of its longer side (Lettered.Picture's Weight; build.py bakes each).
local Weights = table.freeze({
	POD = 75,
	SHARD = 40,
	HERO = 20,
})

-- Seconds from the panel going up.
local Timing = table.freeze({
	-- The pod is stamped down, EXTRACTED slams in after it, the countdown fades in.
	POD = 0.06,
	POD_IN = 0.3,
	POD_SCALE = 0.6,
	TITLE = 0.16,
	TITLE_SHINE = 0.35,
	SHINE = 1.1,
	RETURN = 0.3,
	-- The cards, plates and buttons dealt in the order they are read.
	LEFT = 0.2,
	GEMS = 0.28,
	ROWS = 0.36,
	ROW_STEP = 0.07,
	BUTTONS = 0.62,
	BUTTON_STEP = 0.06,
	-- The wave counts up and slams down; each stat counts after the one above it, its picture punching as it lands.
	WAVE_COUNT = 0.45,
	WAVE_SECONDS = 0.75,
	STATS_COUNT = 0.7,
	STAT_STEP = 0.14,
	STAT_SECONDS = 0.55,
	STAT_PUNCH = 0.3,
	CARD_SHEEN = 0.6,
	-- Each plate bursts its Gems this long after the one before it; the first this long after the panel.
	PAY = 1.05,
	PAY_STEP = 0.45,
	-- The armor's strip dealt, and its light setting off this long after the last plate pays: the Gems' strike is down.
	ARMOR = 0.58,
	ARMOR_ROLL = 1.95,
	-- A plate paying: its white wash.
	WASH = 0.35,
	-- The gem swells with how hard Gems land in it and strikes on the last: a white flash of it, one echo of its shape.
	PRESS_ADD = 0.18,
	PRESS_DRAIN = 0.35,
	PRESS_EASE = 0.08,
	PRESS_SWELL = 0.08,
	FLASH = 0.22,
	FLASH_GROW = 0.9,
	ECHO = 0.5,
	ECHO_GROW = 2.2,
	STRIKE_GLOW = 0.6,
	-- Once the strike is down, PLAY AGAIN catches the light now and then, asking.
	ASK_AFTER = 0.5,
	ASK_EVERY = 3.4,
	ASK_SHEEN = 0.8,
	-- The countdown: each second drops into its badge, and the last few swell it and tick, each higher.
	TICK = 0.2,
	TICK_DROP = 6,
	LAST_SECONDS = 5,
	LAST_SWELL = 0.14,
	LAST_CLIMB = 0.06,
	-- The count of votes swells as it changes.
	VOTE = 0.3,
	VOTE_SCALE = 0.2,
	-- The tutorial: the four stamped ALIVE in turn, the sample popping up and the lab at it, the mission dealt last.
	ALIVE = 0.7,
	ALIVE_STEP = 0.24,
	SHARD = 1.75,
	SHARD_IN = 0.32,
	LAB = 2.05,
	LAB_LINE_STEP = 0.12,
	-- The lab's scanner closing in round the shard once every SCAN_EVERY, and its dots, one more every DOT.
	SCAN_EVERY = 1.6,
	DOT = 0.4,
	NEXT_WORD = 2.5,
	-- How long the gestures' clock runs past the last of them.
	TAIL = 0.6,
	-- A burst thrown inside the panel: this share of the lobby's reach, so no Gem leaves it.
	PAY_REACH = 0.4,
})

local Colors = table.freeze({
	-- The run's card: green, its face a deep green where the Gems' is navy.
	RUN = Palette.Green,
	RUN_FACE = Color3.fromRGB(10, 30, 28),
	-- His results' Gems card and the gem's blue.
	GEMS = Color3.fromRGB(80, 166, 225),
	GEM = Color3.fromRGB(89, 191, 255),
	BOSSES = Color3.fromRGB(176, 142, 255),
	SHARD = Color3.fromRGB(70, 255, 150),
})

local extractedPanel = {}

-- Where the panel is mounted instead of a ScreenGui of its own: a story's stage (tools/uimatt/ExtractCard.story.luau).
extractedPanel.Host = nil :: Instance?

-- What the run paid this player and what it was, for Extracted.
export type TRun = {
	RunGems: number,
	-- Of them, those the Roblox friends in the run added (0: none there).
	FriendGems: number,
	Bonus: number,
	-- The bonus's share of the run's Gems (0.3: +30%).
	Share: number,
	Mission: number,
	-- The BOX SNACKS that came with it.
	Snacks: number?,
	-- The run's mission was not done as the pod took them home: its prize stayed behind.
	IsMissionLeft: boolean?,
	Wave: number,
	Kills: number,
	Seconds: number,
	Bosses: number,
	-- The player's Gems now, the bonus and the mission's already in them.
	TotalGems: number,
	-- The roll of a done mission for a piece of armor: the pieces there are, those owned before it and the one it gave.
	-- Nil with no mission done, or nothing left to win.
	Armor: { Pieces: { TData.TEquipment }, Owned: { [number]: boolean }, Won: TData.TEquipment? }?,
}

-- The run's panel: what its buttons do, `Set` what the server says of them (the os.clock the countdown ends at, nil
-- before it is heard; the votes for PLAY AGAIN of how many; whether this player is one), `Close` takes it away.
export type TPanel = {
	Set: (returnAt: number?, votes: number, needed: number, hasVoted: boolean) -> (),
	Close: () -> (),
}

export type TButtons = {
	PlayAgain: () -> (),
	Lobby: () -> (),
}

-- What every piece times itself off.
type TClock = {
	Elapsed: () -> number,
	-- 0 to 1 as a gesture `seconds` long runs from `delay` after the panel went up.
	Since: (delay: number, seconds: number) -> number,
	-- Keeps the gestures' clock running `seconds` more from now.
	Stir: (seconds: number) -> (),
}

-- The countdown to the lobby: the whole seconds left (nil before it is known), and when the last one ticked over (the
-- gestures' clock).
type TCountdown = {
	Seconds: () -> number?,
	TickAt: () -> number,
}

-- 1,240 as it is written; 12.4K past ten thousand, where the count would run into the card's edge.
local function amountOf(value: number): string
	if value < 10000 then return Components.Commas(value) end
	local unit, size = "K", 1000
	if value >= 999950 then
		unit, size = "M", 1000000
	end
	local tenths = math.floor(value / size * 10 + 0.5)
	return if tenths % 10 == 0 then `{tenths // 10}{unit}` else `{tenths // 10}.{tenths % 10}{unit}`
end

-- A piece dealt in at (x, y) of the panel: it drops into place and fades in from `delay`.
local function dealt(clock: TClock, name: string, at: Vector2, size: Vector2, delay: number, child: any): CanvasGroup
	local margin = Layout.MARGIN
	return create("CanvasGroup")({
		Name = name,
		Position = function()
			local drop = ScreenMotion.Timing.PIECE_DROP
				* (1 - Motion.Decelerate(clock.Since(delay, ScreenMotion.Timing.DEAL)))
			return UDim2.fromOffset(at.X - margin, at.Y - margin - math.round(drop))
		end,
		Size = UDim2.fromOffset(size.X + margin * 2, size.Y + margin * 2),
		BackgroundTransparency = 1,
		ZIndex = 2,
		GroupTransparency = function()
			return 1 - Motion.Out(clock.Since(delay, ScreenMotion.Timing.FADE))
		end,
		create("Frame")({
			Name = "Holder",
			Position = UDim2.fromOffset(margin, margin),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			child,
		}),
	})
end

-- The header: EXTRACTED under the drop pod, RETURNING IN and the seconds dropping into their badge at the other end.
local function header(clock: TClock, countdown: TCountdown): { Instance }
	local titleAt = function(): number
		return if clock.Elapsed() >= Timing.TITLE then Timing.TITLE else math.huge
	end
	local hidden = derive(function(): number
		if countdown.Seconds() == nil then return 1 end
		return 1 - Motion.Out(clock.Since(Timing.RETURN, 0.3))
	end)
	-- 1 as a second ticks over, falling to 0.
	local tick = function(): number
		return Motion.Fade(clock.Elapsed(), countdown.TickAt(), Timing.TICK)
	end

	return {
		Lettered.Picture({
			Name = "Pod",
			Picture = EIcons.DropPod,
			Longest = Layout.POD_SIZE,
			LetterSize = Layout.TITLE_SIZE,
			Weight = Weights.POD,
			Color = Palette.Green,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.POD.X, Layout.POD.Y),
			ZIndex = 2,
			ImageTransparency = function()
				return 1 - Motion.Out(clock.Since(Timing.POD, Timing.POD_IN * 0.6))
			end,
			create("UIScale")({
				Scale = function()
					return 1 + Timing.POD_SCALE * (1 - Motion.Decelerate(clock.Since(Timing.POD, Timing.POD_IN)))
				end,
			}),
		}),
		-- Lettered in green, slamming down from big as it lands and a light crossing it after.
		Lettered.Words({
			Name = "Title",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y + Layout.TITLE_SIZE / 2),
			Text = escapeWords.Left(),
			Size = Layout.TITLE_SIZE,
			Color = Palette.Green,
			TextXAlignment = Enum.TextXAlignment.Left,
			Clock = clock.Elapsed,
			SlamAt = titleAt,
			TextTransparency = function()
				return if clock.Elapsed() >= Timing.TITLE then 0 else 1
			end,
			Shine = function(): number
				return -1 + 2 * Motion.Out(clock.Since(Timing.TITLE_SHINE, Timing.SHINE))
			end,
			ZIndex = 2,
		}),
		Lettered.Words({
			Name = "Returning",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromOffset(Layout.RIGHT - Layout.BADGE_SIZE - Layout.RETURN_GAP, Layout.RETURN_Y),
			Size = Layout.RETURN_SIZE,
			Color = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTransparency = hidden,
			Text = "RETURNING IN",
			ZIndex = 2,
		}),
		-- The seconds are their own label over a wordless tag, so they can drop on each tick.
		Components.Tag({
			Accent = Palette.Green,
			IsInk = true,
			Text = "",
			Width = Layout.BADGE_SIZE,
			Height = Layout.BADGE_SIZE,
			Transparency = hidden,
		}, {
			Name = "Badge",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.RIGHT - Layout.BADGE_SIZE / 2, Layout.RETURN_Y),
			ClipsDescendants = true,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					local seconds = countdown.Seconds()
					if not seconds or seconds > Timing.LAST_SECONDS then return 1 end
					local swell = tick()
					return 1 + Timing.LAST_SWELL * swell * swell
				end,
			}),
			Lettered.Words({
				Name = "Seconds",
				ZIndex = 5,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.5, -math.round(Timing.TICK_DROP * tick()))
				end,
				Size = Layout.BADGE_TEXT,
				Color = Palette.Green,
				IsVerbatim = true,
				TextTransparency = function()
					return math.max(hidden(), 0.6 * tick())
				end,
				Text = function()
					return tostring(countdown.Seconds() or "")
				end,
			}),
		}),
		Heading.Rule({
			Width = Layout.RULE_WIDTH,
			Drawn = function()
				return Motion.Decelerate(clock.Since(Timing.TITLE, ScreenMotion.Timing.RULE))
			end,
		}, {
			Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
			ZIndex = 2,
		}),
	}
end

-- The panel, its header, its ScreenGui and the clock every piece reads, mounted with `build(clock, layer)` giving the
-- cards dealt onto it (`layer` is the screen-px layer above it, for what flies). `step(now)` runs every frame while it
-- is up; `returnAt()` is the os.clock the countdown ends at (nil while it is not known).
local function mount(spec: {
	Name: string,
	Order: number,
	Height: number,
	Length: number,
	ReturnAt: () -> number?,
	Build: (clock: TClock, flights: Frame) -> { any },
	Step: ((now: number) -> ())?,
}): () -> ()
	local gui: GuiBase
	local isUp = true
	local stopFitting: () -> ()
	local clock: TClock
	local secondsLeft, tickAt
	local openedAt = UiClock.Now()
	local unmount = vide.root(function()
		local now = source(openedAt)
		local stir = UiClock.Motion(now)
		stir(openedAt + spec.Length)
		clock = {
			Elapsed = function(): number
				return now() - openedAt
			end,
			Since = function(delay: number, seconds: number): number
				return Progress(now() - openedAt, delay, seconds)
			end,
			Stir = function(seconds: number)
				stir(UiClock.Now() + seconds)
			end,
		}
		secondsLeft = source(nil :: number?)
		tickAt = source(-math.huge)
		local countdown: TCountdown = { Seconds = secondsLeft, TickAt = tickAt }

		local flights = create("Frame")({
			Name = "Flights",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 20,
		})
		local scale = create("UIScale")({ Scale = 1 })
		local scaled = create("Frame")({
			Name = "Scaled",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			scale,
			-- The panel drops in and fades as one (a CanvasGroup, room round it for its glow); its cards are dealt onto it.
			create("Frame")({
				Name = "Holder",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.5, math.round(ScreenMotion.Drop(true, clock.Elapsed())))
				end,
				Size = UDim2.fromOffset(Layout.PANEL_WIDTH, spec.Height),
				BackgroundTransparency = 1,
				create("CanvasGroup")({
					Name = "Chrome",
					Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
					Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
					BackgroundTransparency = 1,
					GroupTransparency = function()
						return 1 - ScreenMotion.Shown(true, clock.Elapsed())
					end,
					Components.Panel({ Brackets = true, Tall = true }, {
						Name = "Panel",
						Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
						Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
						Components.Sheen(function()
							return ScreenMotion.Landed(true, clock.Elapsed())
						end, 3, Layout.PANEL_WIDTH / spec.Height),
					}),
				}),
				-- The header outside the panel's group: the countdown ticks on it all the while, and a write under a
				-- CanvasGroup draws the whole group again.
				header(clock, countdown),
				spec.Build(clock, flights),
			}),
		})
		local function fit()
			-- With the armor's strip it is taller than a small window at its scale.
			local s = HudScreen.FitMiddle(
				Vector2.new(Layout.PANEL_WIDTH, spec.Height),
				Theme.FitScale(Workspace.CurrentCamera.ViewportSize.Y)
			)
			scale.Scale = s
			scaled.Size = UDim2.fromScale(1 / s, 1 / s)
		end
		fit()
		stopFitting = Theme.OnScreenChanged(fit)

		local host = extractedPanel.Host
		gui = if host
			then create("Frame")({
				Name = spec.Name,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				scaled,
				flights,
			})
			else create("ScreenGui")({
				Name = spec.Name,
				ResetOnSpawn = false,
				DisplayOrder = spec.Order,
				IgnoreGuiInset = true,
				ScreenInsets = Enum.ScreenInsets.None,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				scaled,
				flights,
			})
		gui.Parent = host or Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end)

	-- The countdown in real seconds (os.clock: it is the server's), each second's tick on UiClock.
	UiClock.Wake(function(at: number): boolean
		if not isUp then return false end
		if spec.Step then spec.Step(at) end
		local returnAt = spec.ReturnAt()
		local seconds = if returnAt then math.max(0, math.ceil(returnAt - os.clock())) else nil
		if seconds ~= secondsLeft() then
			local before = secondsLeft()
			secondsLeft(seconds)
			if before and seconds and seconds < before then
				-- From the frame's own time: the gestures' clock may have stopped long before.
				tickAt(at - openedAt)
				clock.Stir(Timing.TICK + 0.05)
				if seconds > 0 and seconds <= Timing.LAST_SECONDS then
					SoundsCore.PlayUIClimb(
						"UI",
						"CountdownTick",
						1 + Timing.LAST_CLIMB * (Timing.LAST_SECONDS - seconds)
					)
				end
			end
		end
		return true
	end)

	return function()
		if not isUp then return end
		isUp = false
		stopFitting()
		gui:Destroy()
		unmount()
	end
end

-- The run's card: WAVE REACHED counted up and slammed down, then the kills, the time and the bosses counting in turn.
local function runCard(clock: TClock, run: TRun): Frame
	local landsAt = Timing.WAVE_COUNT + Timing.WAVE_SECONDS
	local counted = function(): number
		return Motion.Out(clock.Since(Timing.WAVE_COUNT, Timing.WAVE_SECONDS))
	end
	local punch = function(): number
		local since = clock.Elapsed() - landsAt
		if since < 0 then return 0 end
		return math.clamp(1 - since / 0.34, 0, 1)
	end
	-- A stat counting up from `index`'s turn, its picture punching as it lands.
	local function stat(index: number, spec: { [string]: any }): Frame
		local from = Timing.STATS_COUNT + (index - 1) * Timing.STAT_STEP
		local share = function(): number
			return Motion.Out(clock.Since(from, Timing.STAT_SECONDS))
		end
		return StatParts.Meter({
			Icon = spec.Icon,
			Caption = spec.Caption,
			Color = spec.Color,
			Value = function()
				return spec.Value(share())
			end,
			Punch = function()
				local since = clock.Elapsed() - from - Timing.STAT_SECONDS
				if since < 0 then return 0 end
				return Motion.Bump(since / Timing.STAT_PUNCH)
			end,
		}, {
			Name = spec.Name,
			Position = UDim2.fromOffset(Layout.STATS_X, Layout.STATS_Y + (index - 1) * Layout.STAT_STEP),
			Size = UDim2.fromOffset(Layout.LEFT_SIZE.X - Layout.STATS_X * 2, StatParts.Look.LINE_ROW_HEIGHT),
		})
	end

	return Components.Card({
		Accent = Colors.RUN,
		Tint = 0.5,
		Edge = 2,
		Tall = true,
		Face = Colors.RUN_FACE,
		GlowTransparency = function()
			local lit = punch()
			return Lerp(0.7, 0.35, lit * lit)
		end,
	}, {
		Name = "Run",
		Size = UDim2.fromScale(1, 1),
		resultParts.CardBrackets(),
		Lettered.Words({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.LEFT_SIZE.X / 2, Layout.WAVE_LABEL_Y),
			Size = Layout.WAVE_LABEL_SIZE,
			Color = Colors.RUN,
			Text = "WAVE REACHED",
			ZIndex = 2,
		}),
		Lettered.Words({
			Name = "Wave",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.LEFT_SIZE.X / 2, Layout.WAVE_VALUE_Y),
			Size = Layout.WAVE_VALUE_SIZE,
			Color = Colors.RUN,
			IsVerbatim = true,
			Clock = clock.Elapsed,
			SlamAt = function()
				return if clock.Elapsed() >= landsAt then landsAt else -math.huge
			end,
			Text = function()
				return tostring(math.round(run.Wave * counted()))
			end,
			ZIndex = 2,
		}),
		stat(1, {
			Name = "Kills",
			Icon = EIcons.Skull,
			Caption = "KILLS",
			Color = Palette.Pink,
			Value = function(share: number): string
				return Components.Commas(math.round(run.Kills * share))
			end,
		}),
		stat(2, {
			Name = "Time",
			Icon = EIcons.Stopwatch,
			Caption = "TIME SURVIVED",
			Color = Palette.Gold,
			Value = function(share: number): string
				local seconds = math.round(run.Seconds * share)
				return `{seconds // 60}:{string.format("%02d", seconds % 60)}`
			end,
		}),
		stat(3, {
			Name = "Bosses",
			Icon = EIcons.BossSigil,
			Caption = "BOSSES BEATEN",
			Color = Colors.BOSSES,
			Value = function(share: number): string
				return tostring(math.round(run.Bosses * share))
			end,
		}),
		resultParts.Sheen(function()
			return clock.Since(landsAt, Timing.CARD_SHEEN)
		end),
	})
end

-- One source of the run's Gems on a plate (RUN GEMS, the bonus, the mission): washed white as its Gems leave it.
local function payRow(clock: TClock, spec: { [string]: any }): Frame
	local isEmpty = spec.Amount <= 0
	local dim = if isEmpty then 0.55 else 0
	return Components.DarkPlate({}, {
		Name = spec.Name,
		Size = UDim2.fromScale(1, 1),
		Lettered.Picture({
			Name = "Picture",
			Picture = spec.Icon,
			Longest = Layout.ROW_ICON_SIZE,
			LetterSize = Layout.ROW_VALUE_SIZE,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = spec.Color,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.ROW_ICON.X, Layout.ROW_ICON.Y),
			ImageTransparency = dim,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					if isEmpty then return 1 end
					local u = clock.Since(spec.PayAt, Timing.WASH)
					return 1 + 0.25 * Motion.Bump(u)
				end,
			}),
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(
				Layout.ROW_LABEL_X,
				if spec.Note then Layout.ROW_LABEL_UP else Layout.ROW.Y / 2
			),
			Size = Layout.ROW_LABEL_SIZE,
			MaxWidth = 330,
			Color = spec.Color,
			TextXAlignment = Enum.TextXAlignment.Left,
			IsVerbatim = spec.IsVerbatim,
			Text = spec.Label,
			TextTransparency = dim,
			ZIndex = 4,
		}),
		if spec.Note
			then Lettered.Amount({
				Name = "Note",
				Lead = spec.NoteLead,
				Before = spec.NoteBefore,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.ROW_LABEL_X, Layout.ROW_NOTE_Y),
				Size = Layout.ROW_NOTE_SIZE,
				Color = Palette.Lavender,
				Text = spec.Note,
				ZIndex = 4,
			})
			else {},
		Lettered.Words({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromOffset(Layout.ROW_VALUE_RIGHT, Layout.ROW.Y / 2),
			Size = Layout.ROW_VALUE_SIZE,
			Color = spec.Color,
			TextXAlignment = Enum.TextXAlignment.Right,
			IsVerbatim = true,
			Text = `+{Components.Commas(spec.Amount)}`,
			TextTransparency = dim,
			Clock = clock.Elapsed,
			SlamAt = function()
				return if not isEmpty and clock.Elapsed() >= spec.PayAt then spec.PayAt else -math.huge
			end,
			ZIndex = 4,
		}),
		create("Frame")({
			Name = "Wash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = function()
				if isEmpty then return 1 end
				local u = clock.Since(spec.PayAt, Timing.WASH)
				return if u <= 0 or u >= 1 then 1 else 1 - 0.3 * (1 - u) * (1 - u)
			end,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
	})
end

-- PLAY AGAIN's count: his dark plate, the number swelling as it changes.
local function votesPlate(clock: TClock, votes: () -> string, votesAt: () -> number): Frame
	return Components.Panel({ Brackets = true, HasInsetLine = false }, {
		Name = "Votes",
		Size = UDim2.fromScale(1, 1),
		Lettered.Words({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, Layout.VOTES_VALUE_Y + Layout.VOTES_VALUE_SIZE / 2),
			Size = Layout.VOTES_VALUE_SIZE,
			Color = Palette.Green,
			IsVerbatim = true,
			ZIndex = 2,
			Text = votes,
			create("UIScale")({
				Scale = function()
					local swell = Motion.Fade(clock.Elapsed(), votesAt(), Timing.VOTE)
					return 1 + Timing.VOTE_SCALE * swell * swell
				end,
			}),
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, Layout.VOTES_LABEL_Y + Layout.VOTES_LABEL_SIZE / 2),
			Size = Layout.VOTES_LABEL_SIZE,
			Color = Palette.Lavender,
			Text = "VOTED",
			ZIndex = 2,
		}),
	})
end

-- The run's EXTRACTED panel, over the black the lift-off ends on, with `buttons`' PLAY AGAIN and LOBBY.
function extractedPanel.Extracted(run: TRun, order: number, buttons: TButtons): TPanel
	local isMissionLeft = run.IsMissionLeft == true
	-- The plates in the order they pay, each from when.
	local rows = {
		{
			Name = "RunGems",
			Icon = EIcons.Gem,
			Label = "RUN GEMS",
			Note = if run.FriendGems > 0 then `+{Components.Commas(run.FriendGems)}` else nil,
			NoteLead = EIcons.Gem,
			NoteBefore = "FRIEND BOOST",
			Color = Colors.GEM,
			Amount = run.RunGems,
		},
		{
			Name = "Bonus",
			Icon = EIcons.GemHeap,
			Label = escapeWords.Bonus(math.floor(run.Share * 100 + 0.5)),
			IsVerbatim = true,
			Color = Palette.Gold,
			Amount = run.Bonus,
		},
		{
			Name = "Mission",
			Icon = if isMissionLeft then EIcons.Warning else EIcons.WaveFlag,
			Label = if isMissionLeft
				then "MISSION NOT DONE"
				elseif run.Mission > 0 then "MISSION DONE"
				else "NO MISSION",
			Note = if (run.Snacks or 0) > 0 then `+{run.Snacks}` else nil,
			NoteLead = EIcons.BoxSnack,
			NoteBefore = "FIRST TIME",
			Color = if isMissionLeft then Palette.Gold else Palette.Green,
			Amount = run.Mission,
		},
	}
	local payAt = Timing.PAY
	local lastPay = 0
	for _, row in rows do
		row.PayAt = payAt
		if row.Amount > 0 then
			lastPay = payAt
			payAt += Timing.PAY_STEP
		end
	end

	local armor = run.Armor
	local below = Vector2.new(0, if armor then Layout.ARMOR_ROOM else 0)
	local height = Layout.PANEL_HEIGHT_BUTTONS + below.Y
	local roll: armorRoll.TRoll? = nil

	-- The player's Gems before what extracting just paid (the run's own were in them as each wave paid).
	local totalBefore = math.max(run.TotalGems - run.Bonus - run.Mission, 0)

	local earned = source(0)
	local total = source(totalBefore)
	local swell = source(0)
	local strikeAt = source(math.huge)
	local returnAt = source(nil :: number?)
	local votes = source("")
	local votesAt = source(-math.huge)
	local hasVoted = source(false)
	-- The light crossing PLAY AGAIN (0 to 1), written by the frame step only while it crosses: the gestures' clock is
	-- long stopped by then.
	local asking = source(0)
	local gem: Frame? = nil
	local payouts = {}
	local thrown = {}
	local score = uiSounds.NewScore()
	local pressure, shownPressure = 0, 0
	local openedAt = UiClock.Now()
	local lastStep = openedAt
	local stirOf: ((seconds: number) -> ())? = nil

	local function build(clock: TClock, flights: Frame): { any }
		stirOf = clock.Stir
		local scaleOf = function(): number
			return Theme.FitScale(Workspace.CurrentCamera.ViewportSize.Y)
		end
		local function gemCentre(): Vector2?
			if not gem then return nil end
			return gem.AbsolutePosition + gem.AbsoluteSize / 2
		end
		local struck = function(seconds: number): number
			local at = strikeAt()
			if at == math.huge then return 0 end
			return Progress(clock.Elapsed(), at, seconds)
		end

		local rowPieces = table.create(#rows)
		-- What the plates above this one pay, landed ahead of its own.
		local paidAbove = 0
		for index, row in rows do
			local before = paidAbove
			paidAbove += row.Amount
			local holder = payRow(clock, row)
			rowPieces[index] = dealt(
				clock,
				row.Name,
				Vector2.new(Layout.GEMS.X, Layout.ROWS_Y + (index - 1) * (Layout.ROW.Y + Layout.ROW_GAP)),
				Layout.ROW,
				Timing.ROWS + (index - 1) * Timing.ROW_STEP,
				holder
			)
			if row.Amount <= 0 then continue end
			local payout = GemPayout.Build(scaleOf, gemCentre, nil, nil, nil, Timing.PAY_REACH)
			payout.Layer.Parent = flights
			table.insert(payouts, payout)
			local picture = holder:FindFirstChild("Picture") :: GuiObject
			local isNew = row.Name ~= "RunGems"
			local isLast = row.PayAt == lastPay
			row.Throw = function(at: number)
				local origin = picture.AbsolutePosition + picture.AbsoluteSize / 2
				payout.Burst(origin, row.Amount, at, function(owed: number)
					earned(before + row.Amount - owed)
					if isNew then total(totalBefore + before - run.RunGems + row.Amount - owed) end
					pressure = math.min(pressure + Timing.PRESS_ADD, 1)
					if owed == 0 and isLast then
						strikeAt(clock.Elapsed())
						uiSounds.Reward("Legendary")
					end
				end)
			end
		end

		local gemsCard = Components.Card({
			Accent = Colors.GEMS,
			Tint = 0.5,
			Edge = 2,
			Wide = true,
			GlowTransparency = function()
				if strikeAt() == math.huge then return 0.7 end
				local lit = 1 - struck(Timing.STRIKE_GLOW)
				return Lerp(0.7, 0.3, lit * lit)
			end,
		}, {
			Name = "Gems",
			Size = UDim2.fromScale(1, 1),
			resultParts.CardBrackets(),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.GEMS_LABEL.X, Layout.GEMS_LABEL.Y),
				Size = Layout.GEMS_LABEL_SIZE,
				Color = Colors.GEM,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = "GEMS EARNED",
				ZIndex = 2,
			}),
			-- TOTAL and the player's Gems, climbing as what extracting paid lands.
			Lettered.Words({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromOffset(Layout.GEMS_SIZE.X - 28, Layout.GEMS_LABEL.Y),
				Size = Layout.TOTAL_SIZE,
				Color = Colors.GEM,
				TextXAlignment = Enum.TextXAlignment.Right,
				IsVerbatim = true,
				Text = function()
					return Translate.F("TOTAL  {gems}", { gems = Components.Commas(total()) })
				end,
				ZIndex = 2,
			}),
			create("Frame")({
				Name = "GemHolder",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.GEM.X, Layout.GEM.Y),
				Size = Components.PictureBox(Layout.GEM_SIZE),
				BackgroundTransparency = 1,
				ZIndex = 2,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.PRESS_SWELL * swell()
					end,
				}),
				Lettered.Picture({
					Name = "Gem",
					Picture = EIcons.Gem,
					Longest = Layout.GEM_SIZE,
					LetterSize = Layout.GEMS_VALUE_SIZE,
					Color = Colors.GEM,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 2,
				}),
				-- The strike: the gem goes white and throws one echo of its own shape.
				Components.Picture(EIcons.GemWhite, {
					Name = "Flash",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					ZIndex = 3,
					ImageTransparency = function()
						local u = struck(Timing.FLASH)
						return if u <= 0 or u >= 1 then 1 else Lerp(0.15, 1, u)
					end,
					create("UIScale")({
						Scale = function()
							return 1 + Timing.FLASH_GROW * Motion.Decelerate(struck(Timing.FLASH))
						end,
					}),
				}),
				Components.Picture(EIcons.GemWhite, {
					Name = "Echo",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					ZIndex = 1,
					ImageTransparency = function()
						local u = struck(Timing.ECHO)
						return if u <= 0 or u >= 1 then 1 else Lerp(0.55, 1, u)
					end,
					create("UIScale")({
						Scale = function()
							return 1 + Timing.ECHO_GROW * Motion.Decelerate(struck(Timing.ECHO))
						end,
					}),
				}),
			}),
			-- The count, held at what has landed, swelling as Gems pour in and slamming in on the last.
			create("Frame")({
				Name = "Earned",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.GEMS_VALUE.X, Layout.GEMS_VALUE.Y),
				BackgroundTransparency = 1,
				ZIndex = 2,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.PRESS_SWELL * 0.6 * swell()
					end,
				}),
				Lettered.Words({
					AnchorPoint = Vector2.new(0, 0.5),
					Size = Layout.GEMS_VALUE_SIZE,
					Color = Colors.GEM,
					TextXAlignment = Enum.TextXAlignment.Left,
					IsVerbatim = true,
					Clock = clock.Elapsed,
					SlamAt = function()
						local at = strikeAt()
						return if at == math.huge then -math.huge else at
					end,
					Text = function()
						return `+{amountOf(earned())}`
					end,
					ZIndex = 2,
				}),
			}),
			resultParts.Sheen(function()
				return struck(0.7)
			end),
		})
		gem = gemsCard:FindFirstChild("GemHolder", true) :: Frame

		if armor then
			local made = armorRoll.Build({
				Pieces = armor.Pieces,
				Owned = armor.Owned,
				Won = armor.Won,
				At = Layout.ARMOR,
				Panel = Vector2.new(Layout.PANEL_WIDTH, height),
				StartAt = lastPay + Timing.ARMOR_ROLL,
				OpenedAt = openedAt,
				Elapsed = clock.Elapsed,
			})
			made.AddSounds(score)
			roll = made
			clock.Stir(made.EndAt + Timing.TAIL)
		end

		return {
			dealt(clock, "Run", Layout.LEFT, Layout.LEFT_SIZE, Timing.LEFT, runCard(clock, run)),
			dealt(clock, "GemsCard", Layout.GEMS, Layout.GEMS_SIZE, Timing.GEMS, gemsCard),
			rowPieces,
			if roll
				then { dealt(clock, "Armor", Layout.ARMOR, armorRoll.SIZE, Timing.ARMOR, roll.Strip), roll.Reveal }
				else nil,
			dealt(
				clock,
				"LobbyButton",
				Layout.LOBBY + below,
				Layout.LOBBY_SIZE,
				Timing.BUTTONS,
				resultParts.LobbyButton(buttons.Lobby)
			),
			dealt(
				clock,
				"AgainButton",
				Layout.AGAIN + below,
				Layout.AGAIN_SIZE,
				Timing.BUTTONS + Timing.BUTTON_STEP,
				resultParts.SlabButton({
					Name = "PlayAgain",
					At = Vector2.zero,
					Size = Layout.AGAIN_SIZE,
					Kind = function()
						return if hasVoted() then "Off" else "Go"
					end,
					Icon = EIcons.Replay,
					IconSize = 33,
					Text = Translate.Mark("PLAY AGAIN"),
					TextSize = 38,
					Gap = 19,
					Activated = buttons.PlayAgain,
					IsLive = function()
						return not hasVoted()
					end,
					Light = asking,
				})
			),
			dealt(
				clock,
				"VotesPlate",
				Layout.VOTES + below,
				Layout.VOTES_SIZE,
				Timing.BUTTONS + Timing.BUTTON_STEP * 2,
				votesPlate(clock, votes, votesAt)
			),
		}
	end

	-- The opening's sounds in time; each plate's burst is heard from GemPayout.
	uiSounds.Play("OpenResults")
	score.Add(Timing.TITLE, function()
		uiSounds.Play("Stamp")
	end)
	for _, at in { Timing.LEFT, Timing.GEMS, Timing.ROWS, Timing.BUTTONS } do
		score.Add(at, function()
			uiSounds.Play("Deal")
		end)
	end

	uiSounds.AddCount(score, Timing.WAVE_COUNT, Timing.WAVE_SECONDS, run.Wave)
	score.Add(Timing.WAVE_COUNT + Timing.WAVE_SECONDS, function()
		uiSounds.Play("CountLand")
	end)

	local close = mount({
		Name = "Extracted",
		Order = order,
		Height = height,
		-- Past the last plate's Gems landing (GemPayout hands any left over at its deadline).
		Length = payAt + 1.6 + Timing.TAIL,
		ReturnAt = returnAt,
		Build = build,
		Step = function(at: number)
			local elapsed = at - openedAt
			score.Step(elapsed)
			for index, row in rows do
				if row.Throw and not thrown[index] and elapsed >= row.PayAt then
					thrown[index] = true
					row.Throw(at)
				end
			end

			for _, payout in payouts do
				payout.Step(at)
			end

			-- A smoothed pressure (UI.md 5j): a clump of landings is a surge, never a shiver per gem.
			local dt = math.max(at - lastStep, 0)
			lastStep = at
			pressure *= math.exp(-dt / Timing.PRESS_DRAIN)
			shownPressure += (pressure - shownPressure) * (1 - math.exp(-dt / Timing.PRESS_EASE))
			if shownPressure < 0.002 then shownPressure = 0 end
			local rounded = math.round(shownPressure * 100) / 100
			if rounded ~= swell() then swell(rounded) end

			-- From a moment after the strike (or the plates' last pay with none), a light crosses PLAY AGAIN now and then.
			local travel = 0
			if not hasVoted() then
				local from = if strikeAt() == math.huge then payAt + 1.6 else strikeAt()
				if roll then from = math.max(from, roll.EndAt) end
				local since = elapsed - from - Timing.ASK_AFTER
				if since > 0 then travel = math.clamp((since % Timing.ASK_EVERY) / Timing.ASK_SHEEN, 0, 1) end
			end
			if travel >= 1 then travel = 0 end
			if travel ~= asking() then asking(travel) end
		end,
	})

	return {
		Set = function(at: number?, count: number, needed: number, isVoted: boolean)
			if at ~= returnAt() then returnAt(at) end
			if isVoted ~= hasVoted() then hasVoted(isVoted) end
			local words = if needed > 0 then `{count}/{needed}` else ""
			if words == votes() then return end
			local isFirst = votes() == ""
			votes(words)
			if isFirst or not stirOf then return end
			votesAt(UiClock.Now() - openedAt)
			stirOf(Timing.VOTE + 0.05)
		end,
		Close = close,
	}
end

-- One of Bravo's four on the tutorial's left card, their live face `face` (bravoFace's portrait), stamped ALIVE at
-- `aliveAt`.
local function trooper(clock: TClock, name: string, face: ImageLabel?, at: Vector2, aliveAt: number): Frame
	local fall = function(): number
		return clock.Since(aliveAt, Stamp.Timing.FALL)
	end
	local struck = function(seconds: number): number
		return clock.Since(aliveAt + Stamp.Timing.FALL, seconds)
	end
	return create("Frame")({
		Name = name,
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(Layout.TROOPER.X, Layout.TROOPER.Y),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Components.DarkPlate({}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Face",
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.TROOPER_FACE.X, Layout.TROOPER_FACE.Y),
				Size = UDim2.fromOffset(
					bravoFace.OUTLINED.X * Layout.TROOPER_FACE_PIXEL,
					bravoFace.OUTLINED.Y * Layout.TROOPER_FACE_PIXEL
				),
				ZIndex = 4,
				face,
				create("UIScale")({
					Scale = function()
						local since = clock.Elapsed() - aliveAt - Stamp.Timing.FALL
						if since < 0 then return 1 end
						return 1 + 0.2 * Motion.Bump(since / 0.3)
					end,
				}),
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.TROOPER_NAME_X, Layout.TROOPER.Y / 2),
				Size = Layout.TROOPER_NAME_SIZE,
				Color = Colors.GEM,
				TextXAlignment = Enum.TextXAlignment.Left,
				-- A name.
				IsVerbatim = true,
				Text = name,
				ZIndex = 4,
			}),
			Stamp.Build({
				Text = "ALIVE",
				Fall = fall,
				Struck = struck,
				Scale = Layout.TROOPER_STAMP_SCALE,
				ZIndex = 6,
			}, {
				Position = UDim2.fromOffset(Layout.TROOPER_STAMP_X, Layout.TROOPER.Y / 2),
			}),
		}),
	})
end

-- The sample's card: the shard grows in, and the lab is at it, ANALYZING, its scanner round it, and what for: a
-- way to break the crystals (what the next mission needs).
local function sampleCard(clock: TClock): Frame
	local shardIn = function(): number
		return clock.Since(Timing.SHARD, Timing.SHARD_IN)
	end
	local landed = Timing.SHARD + Timing.SHARD_IN
	-- The scanner's brackets round the shard: closing in and opening again once every SCAN_EVERY from the lab's word.
	local scanning = function(): number
		local since = clock.Elapsed() - Timing.LAB
		if since < 0 then return 0 end
		return 0.5 - 0.5 * math.cos(2 * math.pi * since / Timing.SCAN_EVERY)
	end
	local function line(index: number, text: string): Frame
		local at = Timing.LAB + index * Timing.LAB_LINE_STEP
		return Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				local slide = 14 * (1 - Motion.Decelerate(clock.Since(at, 0.3)))
				return UDim2.fromOffset(
					Layout.LAB_X - math.round(slide),
					Layout.LAB_LINE_Y + (index - 1) * Layout.LAB_LINE_GAP
				)
			end,
			Size = Layout.LAB_LINE_SIZE,
			MaxWidth = Layout.GEMS_SIZE.X - Layout.LAB_X - 24,
			Color = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = text,
			TextTransparency = function()
				return 1 - Motion.Out(clock.Since(at, 0.3))
			end,
			ZIndex = 3,
		})
	end

	return Components.Card({
		Accent = Colors.RUN,
		Tint = 0.5,
		Edge = 2,
		Wide = true,
		Face = Colors.RUN_FACE,
		GlowTransparency = function()
			if clock.Elapsed() < landed then return 0.7 end
			local lit = 1 - clock.Since(landed, Timing.STRIKE_GLOW)
			return Lerp(0.7, 0.3, lit * lit)
		end,
	}, {
		Name = "Sample",
		Size = UDim2.fromScale(1, 1),
		resultParts.CardBrackets(),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.GEMS_LABEL.X, Layout.GEMS_LABEL.Y),
			Size = Layout.GEMS_LABEL_SIZE,
			Color = Colors.SHARD,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "CRYSTAL SAMPLE",
			ZIndex = 2,
		}),
		-- The shard grows out of nothing (a picture never fades in), throws one echo of itself, and the lab's scanner
		-- works round it.
		create("Frame")({
			Name = "ShardHolder",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.SHARD.X, Layout.SHARD.Y),
			Size = Components.PictureBox(Layout.SHARD_SIZE),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Visible = function()
				return shardIn() > ScreenMotion.SHOWN_FROM
			end,
			create("UIScale")({
				Scale = function()
					return Motion.Decelerate(shardIn())
				end,
			}),
			Lettered.Picture({
				Name = "Shard",
				Picture = EIcons.ShardTRex,
				Longest = Layout.SHARD_SIZE,
				LetterSize = Layout.LAB_WORD_SIZE,
				Weight = Weights.SHARD,
				Color = Colors.SHARD,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 3,
			}),
			-- The lab's scanner on it: his brackets, closing in round the shard and opening again.
			create("Frame")({
				Name = "Scanner",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.62, 0.92),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Components.Brackets(scanning, function(): number
					return 1 - 0.8 * Motion.Out(clock.Since(Timing.LAB, 0.3))
				end, 16),
			}),
		}),
		Components.Picture(EIcons.ShardTRex, {
			Name = "Echo",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.SHARD.X, Layout.SHARD.Y),
			Size = Components.PictureBox(Layout.SHARD_SIZE),
			ZIndex = 2,
			ImageTransparency = function()
				local u = clock.Since(landed, Timing.ECHO)
				return if u <= 0 or u >= 1 then 1 else Lerp(0.5, 1, u)
			end,
			create("UIScale")({
				Scale = function()
					return 1 + 0.8 * Motion.Decelerate(clock.Since(landed, Timing.ECHO))
				end,
			}),
		}),
		-- ANALYZING slams in gold, its dots counting on as the lab works.
		Lettered.Words({
			Name = "Analyzing",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.LAB_X, Layout.LAB_WORD_Y),
			Size = Layout.LAB_WORD_SIZE,
			Color = Palette.Gold,
			TextXAlignment = Enum.TextXAlignment.Left,
			IsVerbatim = true,
			Clock = clock.Elapsed,
			SlamAt = function()
				return if clock.Elapsed() >= Timing.LAB then Timing.LAB else math.huge
			end,
			TextTransparency = function()
				return if clock.Elapsed() >= Timing.LAB then 0 else 1
			end,
			Text = function()
				local dots = math.floor(math.max(clock.Elapsed() - Timing.LAB, 0) / Timing.DOT) % 4
				return Translate.T("ANALYZING") .. string.rep(".", dots)
			end,
			ZIndex = 3,
		}),
		line(1, "A WAY TO BREAK"),
		line(2, "THE CRYSTALS"),
	})
end

-- The next mission's card, in its own words and colour, the count at 0: the first of the way to Bravo.
local function nextCard(clock: TClock, mission: TData.TMission, dealtAt: number): Frame
	local accent = mission.Accent
	local wordAt = function(): number
		return if clock.Elapsed() >= Timing.NEXT_WORD then Timing.NEXT_WORD else math.huge
	end
	return Components.Card({ Accent = Colors.GEMS, Tint = 0.5, Edge = 2, Wide = true }, {
		Name = "Next",
		Size = UDim2.fromScale(1, 1),
		resultParts.CardBrackets(),
		-- One of the crystals to break, cut by the card's foot.
		create("Frame")({
			Name = "HeroWindow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 2,
			Lettered.Picture({
				Name = "Hero",
				Picture = EIcons.MeteorCrystal,
				Longest = Layout.NEXT_HERO_SIZE,
				LetterSize = Layout.NEXT_WORD_SIZE,
				Weight = Weights.HERO,
				Color = accent,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(Layout.NEXT_HERO.X, Layout.NEXT_HERO.Y),
				ImageTransparency = function()
					return 1 - Motion.Out(clock.Since(dealtAt + 0.15, 0.4))
				end,
				ZIndex = 2,
				create("UIScale")({
					Scale = function()
						return 1 + 0.08 * (1 - Motion.Decelerate(clock.Since(dealtAt + 0.15, 0.5)))
					end,
				}),
			}),
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.NEXT_LABEL.X, Layout.NEXT_LABEL.Y),
			Size = Layout.NEXT_LABEL_SIZE,
			Color = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "NEXT MISSION",
			ZIndex = 3,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromOffset(Layout.NEXT_COUNT.X, Layout.NEXT_COUNT.Y),
			Size = Layout.NEXT_LABEL_SIZE + 4,
			Color = accent,
			IsVerbatim = true,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = `0 / {mission.Count}`,
			ZIndex = 3,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.NEXT_WORD.X, Layout.NEXT_WORD.Y),
			Size = Layout.NEXT_WORD_SIZE,
			MaxWidth = Layout.NEXT_BAR_WIDTH + 40,
			Color = accent,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = table.concat(mission.Title, " "),
			Clock = clock.Elapsed,
			SlamAt = wordAt,
			TextTransparency = function()
				return if clock.Elapsed() >= Timing.NEXT_WORD then 0 else 1
			end,
			ZIndex = 3,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.NEXT_LINE.X, Layout.NEXT_LINE.Y),
			Size = Layout.NEXT_LINE_SIZE,
			MaxWidth = Layout.NEXT_BAR_WIDTH + 40,
			Color = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "THE FIRST STEP TO BRAVO",
			TextTransparency = function()
				return 1 - Motion.Out(clock.Since(Timing.NEXT_WORD + 0.15, 0.3))
			end,
			ZIndex = 3,
		}),
		SegmentBar.Build({
			Width = Layout.NEXT_BAR_WIDTH,
			Now = clock.Elapsed,
			Of = function()
				return mission.Count
			end,
			Count = function()
				return 0
			end,
			Goal = function()
				return 0
			end,
			TimeOf = function()
				return nil
			end,
			FullAt = function()
				return nil
			end,
			ZIndex = 3,
		}, {
			Position = UDim2.fromOffset(Layout.NEXT_BAR.X, Layout.NEXT_BAR.Y),
		}),
		resultParts.Sheen(function()
			return clock.Since(Timing.NEXT_WORD, Timing.CARD_SHEEN)
		end),
	})
end

-- Each of Bravo's four as the ALIVE stamp lands on them (bravoFace's moods, by trooper).
local GLAD = table.freeze({ "Glad", "Grin", "Glad", "Reassure" })

-- The tutorial's panel over the escape's black (PlanTutorial.md 4): Bravo found, all four alive, the crystal sample in
-- the lab, and `mission` next (BREAK THE CRYSTALS 0 / 6). `names` are Bravo's four, in the field's order; the countdown runs
-- the `leaveSeconds` to the lobby.
function extractedPanel.Tutorial(
	names: { string },
	mission: TData.TMission,
	order: number,
	leaveSeconds: number
): () -> ()
	local score = uiSounds.NewScore()
	local openedAt = UiClock.Now()
	local returnAt = os.clock() + leaveSeconds

	-- Each one's face, relieved as the panel comes up.
	local faces: { [number]: bravoFace.TPortrait } = {}
	for index, name in names do
		local who = bravoFace.Index(name)
		if not who then continue end
		bravoFace.SetStill(who, false)
		bravoFace.SetMood(who, "Relieved")
		local portrait = bravoFace.Portrait(who, true)
		portrait.Label.Size = UDim2.fromScale(1, 1)
		portrait.Label.ZIndex = 4
		faces[index] = portrait
	end

	local function build(clock: TClock): { any }
		local troopers = table.create(#names)
		for index, name in names do
			local at = Vector2.new(
				(Layout.LEFT_SIZE.X - Layout.TROOPER.X) / 2,
				Layout.TROOPERS_Y + (index - 1) * (Layout.TROOPER.Y + Layout.TROOPER_GAP)
			)
			local face = faces[index]
			troopers[index] = trooper(
				clock,
				name,
				if face then face.Label else nil,
				at,
				Timing.ALIVE + (index - 1) * Timing.ALIVE_STEP
			)
		end

		local squad = Components.Card({
			Accent = Colors.RUN,
			Tint = 0.5,
			Edge = 2,
			Tall = true,
			Face = Colors.RUN_FACE,
		}, {
			Name = "Bravo",
			Size = UDim2.fromScale(1, 1),
			resultParts.CardBrackets(),
			Lettered.Words({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.LEFT_SIZE.X / 2, Layout.BRAVO_Y),
				Size = Layout.BRAVO_SIZE,
				Color = Palette.Gold,
				Text = "BRAVO FOUND",
				ZIndex = 2,
			}),
			troopers,
			resultParts.Sheen(function()
				return clock.Since(Timing.ALIVE + Timing.ALIVE_STEP * #names, Timing.CARD_SHEEN)
			end),
		})

		return {
			dealt(clock, "Bravo", Layout.LEFT, Layout.LEFT_SIZE, Timing.LEFT, squad),
			dealt(clock, "Sample", Layout.GEMS, Layout.GEMS_SIZE, Timing.GEMS, sampleCard(clock)),
			dealt(
				clock,
				"Next",
				Vector2.new(Layout.GEMS.X, Layout.ROWS_Y),
				Layout.NEXT_SIZE,
				Timing.ROWS,
				nextCard(clock, mission, Timing.ROWS)
			),
		}
	end

	uiSounds.Play("OpenResults")
	score.Add(Timing.TITLE, function()
		uiSounds.Play("Stamp")
	end)
	for _, at in { Timing.LEFT, Timing.GEMS, Timing.ROWS } do
		score.Add(at, function()
			uiSounds.Play("Deal")
		end)
	end

	for index = 1, #names do
		score.Add(Timing.ALIVE + (index - 1) * Timing.ALIVE_STEP + Stamp.LANDS_AFTER, function()
			uiSounds.Play("Stamp")
			-- Alive, and glad of it: their own look.
			local face = faces[index]
			if face then bravoFace.SetMood(face.Index, GLAD[face.Index]) end
		end)
	end

	score.Add(Timing.SHARD + Timing.SHARD_IN, function()
		uiSounds.Reward("Epic")
	end)
	score.Add(Timing.LAB, function()
		uiSounds.Play("Stamp")
	end)
	score.Add(Timing.NEXT_WORD, function()
		uiSounds.Play("CountLand")
	end)

	-- The lab's scan and dots run until the panel is gone, and the faces live as long.
	local close = mount({
		Name = "TutorialResults",
		Order = order,
		Height = Layout.PANEL_HEIGHT,
		Length = math.max(Timing.NEXT_WORD + 1 + Timing.TAIL, leaveSeconds + 1),
		ReturnAt = function()
			return returnAt
		end,
		Build = build,
		Step = function(at: number)
			score.Step(at - openedAt)
			for _, face in faces do
				face.Step(at)
			end
		end,
	})
	return function()
		close()
		for _, face in faces do
			face.Destroy()
		end
		table.clear(faces)
	end
end

return extractedPanel
