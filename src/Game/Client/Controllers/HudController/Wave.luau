--!nonstrict
-- The top of the screen (UIMatt.md, In-Game HUD): the wave plate in the middle with the boss strip under it (BossBar),
-- and SKIP WAVE with its vote count and auto-skip on the right. Every rect is the designer's drawn one, at 1080. The
-- touch screen's view button between them is ours (ViewButton).
--
-- One plate carries the whole round. While a wave is fought it reads WAVE n (n of the wave its next pods come after, where a run
-- goes on past wave 20: Utils/escapeWords) and the boss strip hangs under it; when the
-- wave is cleared the title lifts out, the plate takes his NEXT WAVE IN plate's shape and words, the strip slides back
-- up behind it and his countdown square pops out below. When the countdown runs out the square is swallowed by the
-- plate, the next WAVE n drops in with a flash and rings, and the strip comes back down.
--
-- After a boss the same plate is the rest's: it takes the countdown's shape as for a countdown, REST rises into it and
-- the square counts the rest down (grey and breathing while the host has paused it). When the rest gives way to the
-- countdown, REST lifts out, NEXT WAVE IN rises in after it and the square stays, punched by its new number; while the
-- aircraft takes others home the square is swallowed and REST holds.
--
-- A story run that counts waves of its own (the tutorial, Utils/storyRun) has the same plate and nothing else: each wave
-- struck in as a wave is, harder and redder the nearer the boss's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local BossBar = require(script.Parent.BossBar)
local EmoteButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteButton)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local sceneBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.sceneBar)
local ViewButton = require(script.Parent.ViewButton)
local escapeWords = require(script.Parent.Parent.Parent.Utils.escapeWords)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local storyRun = require(script.Parent.Parent.Parent.Utils.storyRun)
local Types = require(script.Parent.Types)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Panel = Components.Panel
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- His drawn rects (outer, edge included) in px at 1920 x 1080; x is from the screen's centre for the middle pieces and
-- from its right edge for the skip block.
local Layout = table.freeze({
	TOP = 16,
	-- The WAVE plate, and his NEXT WAVE IN plate it turns into.
	PLATE = Vector2.new(380, 88),
	PREP_PLATE = Vector2.new(360, 56),
	TITLE_SIZE = 62,
	-- What a long title leaves of the plate, both sides together.
	TITLE_AIR = 36,
	CAPTION_SIZE = 28,
	REST_SIZE = 42,
	-- The countdown square, this far under the NEXT WAVE IN plate.
	COUNT = 98,
	COUNT_GAP = 15,
	COUNT_TEXT = 67,
	-- GO is ~1.32 x its text size wide, twice a digit: at 67 it ran edge to edge and its beat threw it past the square.
	-- At 50 it keeps about a digit's air, and its punch stays inside the face.
	GO_TEXT = 50,
	-- The skip block, x from the screen's right edge to each piece's left.
	SKIP = Vector2.new(546, 15),
	-- 12 px narrower than his 302, so it stands 20 off VOTES: at his 7, its brackets under the hand landed on VOTES.
	SKIP_SIZE = Vector2.new(290, 74),
	SKIP_TEXT = 29,
	SKIP_ICON = 13,
	-- On a pad the skip mark gives way to the button that skips.
	SKIP_PAD_KEY = 28,
	SKIP_GAP = 19,
	VOTES = Vector2.new(236, 16),
	VOTES_SIZE = Vector2.new(92, 72),
	VOTES_TEXT = 29,
	-- 4 px lower than his: SKIP WAVE's brackets reach 10 px down under a press.
	AUTO_TOP = 102,
	AUTO_HEIGHT = 52,
	AUTO_TEXT = 21,
	AUTO_LABEL = 20,
	-- On a pad the button that turns it stands before the word, which moves over for it.
	AUTO_PAD_KEY = 26,
	AUTO_PAD_GAP = 10,
	TRACK = Vector2.new(72, 35),
	TRACK_RIGHT = 21,
	KNOB = Vector2.new(32, 28),
	KNOB_INSET = 3,
})

-- The skip block's right edge (VOTES') from the screen's right.
local SKIP_BLOCK_RIGHT = Layout.VOTES.X - Layout.VOTES_SIZE.X
-- AUTO-SKIP is as wide as the two pieces over it. Keep it even: placed by its middle, an odd width lands on half a pixel.
local AUTO_WIDTH = Layout.SKIP.X - SKIP_BLOCK_RIGHT
-- The emotes' hand on a touch screen, STEP px right of the view button, each with its own reach for a finger: the view
-- button keeps the band's middle while it is WIDE, the two share it down to PAIR, and under that (a 16:9 phone, a 4:3
-- tablet) the hand stands under HEAL ALL's place (Items), over the fire button, this far from the screen's right and top.
local HandLayout = table.freeze({ STEP = 126, WIDE = 356, PAIR = 246, SIDE = Vector2.new(420, 511) })

-- His toggle's colours: a violet-edged track and a pale knob.
local TRACK_EDGE = Color3.fromRGB(110, 90, 180)
local TRACK_FACE = Color3.fromRGB(34, 28, 62)
local KNOB = Color3.fromRGB(152, 150, 172)
-- How far the knob leans toward the other side under the hand, as a share of its travel.
local KNOB_LEAN = 0.14

-- Seconds, each gesture timed from the phase change that starts it.
local Timing = table.freeze({
	-- The old title leaving, the new one arriving (after a beat, so the two never overlap).
	OUT = 0.22,
	IN = 0.42,
	IN_DELAY = 0.14,
	-- The plate changing shape for the countdown, and back once the square has been swallowed.
	RESHAPE = 0.32,
	COUNT_IN = 0.4,
	COUNT_IN_DELAY = 0.22,
	SLAM = 0.3,
	FLASH = 0.5,
	-- A shockwave's life.
	RING = 0.45,
	TICK = 0.34,
	SHEEN = 0.7,
	PUNCH = 0.3,
	-- A paused rest's number breathes this slowly.
	BREATH = 1.6,
	-- An event's bar stepping down out of the square's way as a countdown starts (ahead of COUNT_IN_DELAY).
	DROP = 0.28,
})

-- A story's waves on the plate, from the first to the boss's (LAST): how long a new number takes to land (short enough
-- for the stand's fastest, 0.6 s apart, to be read at rest), how far it drops and how big it comes in, how far the whole
-- plate is struck, its flash, and the plate's drop into place with the first.
local Story = table.freeze({
	LAST = TutorialCore.WAVES,
	IN = 0.2,
	DROP = 0.5,
	FROM = 1.12,
	FROM_LAST = 1.16,
	PUNCH = 0.05,
	PUNCH_LAST = 0.16,
	PUNCH_SECONDS = 0.26,
	FLASH = 0.35,
	FLASH_LAST = 0.8,
	ARRIVE = 0.45,
	-- A scene's top bar, a share of the screen (StationController/Overlay's), and the air under it.
	BAR = 0.1,
	BAR_GAP = 6,
})
-- The boss's wave: the landing's title's red (UI/GameTitle), which gave the rule.
local STORY_RED = Color3.fromRGB(255, 84, 70)

-- The countdown's last seconds each send a ring out.
local HOT_SECONDS = 3
-- A shockwave's line, and how far it grows past its element, in px.
local RING_LINE = 3
local RING_REACH = 20
-- The countdown's ring stops 2 px short of the NEXT WAVE IN plate above it.
local COUNT_RING_REACH = Layout.COUNT_GAP - RING_LINE - 2
-- An event's bar stands this far under the countdown's square (clear of its ring), so this far lower than its place.
local EVENT_GAP = 18
local COUNTING_DROP = Layout.TOP + Layout.PREP_PLATE.Y + Layout.COUNT_GAP + Layout.COUNT + EVENT_GAP - BossBar.TOP

local Wave = {}

-- One outline leaving an element. It grows by PIXELS at one weight (a UIScale fattens the line and runs a wide plate
-- off sideways), and it stays Visible: an element turned Visible is drawn at its last layout for a frame, which was the
-- ring at full reach. `at` is when it leaves, on `clock`; nil when it should not. `color` is the element's own.
local function shockwave(clock: () -> number, at: () -> number?, reach: number, color: Color3 | () -> Color3): Frame
	local life = function(): number
		local start = at()
		return if start then Progress(clock(), start, Timing.RING) else 1
	end

	return create("Frame")({
		Name = "Shockwave",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(reach * Motion.Out(life()))
			return UDim2.new(1, 2 * grow, 1, 2 * grow)
		end,
		BackgroundTransparency = 1,
		ZIndex = 0,
		create("UIStroke")({
			Color = color,
			Thickness = RING_LINE,
			LineJoinMode = Enum.LineJoinMode.Miter,
			-- Spent or not started: unseen. Otherwise it fades from 0.15 on the clock.
			Transparency = function()
				local t = life()
				return if t <= 0 or t >= 1 then 1 else Lerp(0.15, 1, t)
			end,
		}),
	})
end

-- ============================== The plate ==============================

-- The plate and its countdown square, and how far an event's bar standing through the countdown is lowered (BossBar).
local function plate(state: Types.THudState): ({ Instance }, () -> number)
	-- A story's fight has no countdown and waits for nobody.
	local isStory = storyRun.IsOn
	local phase = function(): string
		return if isStory() then "Fighting" else state.Phase()
	end
	local storyAge = function(): number
		return storyRun.Now() - storyRun.WaveAt()
	end
	-- 0 at the story's first wave to 1 at its boss's.
	local storyShare = derive(function(): number
		return math.clamp((storyRun.Wave() - 1) / (Story.LAST - 1), 0, 1)
	end)
	local isStoryBoss = function(): boolean
		return storyRun.Wave() >= Story.LAST
	end
	local storyFade = function(seconds: number): number
		local k = 1 - math.clamp(storyAge() / seconds, 0, 1)
		return k * k
	end
	local since = function(seconds: number, delay: number?): number
		return Progress(state.Now(), state.PhaseAt(), seconds, delay)
	end

	local isFromFight = function()
		return state.PreviousPhase() == "Fighting"
	end

	-- Out of a countdown or a rest: the plate already has the countdown's shape.
	local isFromPrep = function()
		local previous = state.PreviousPhase()
		return previous == "Preparing" or previous == "Resting"
	end

	local isFromRest = function()
		return state.PreviousPhase() == "Resting"
	end

	local isCounting = function()
		local current = phase()
		return current == "Preparing" or current == "Resting"
	end

	-- The wave being fought, held through the plate's change so the leaving title keeps its own number.
	local fightRound = 0
	local shownRound = derive(function()
		if isStory() then return storyRun.Wave() end
		if phase() == "Fighting" then fightRound = state.Round() end
		return fightRound
	end)

	-- 0 for the WAVE plate's shape, 1 for the NEXT WAVE IN plate's.
	local prepMix = function()
		if isStory() then return 0 end
		local current = phase()
		if isCounting() then
			if isFromPrep() then return 1 end
			return Motion.Out(since(Timing.RESHAPE, 0.04))
		end
		if current == "Fighting" and isFromPrep() then
			return 1 - Motion.Out(since(Timing.RESHAPE, Timing.SLAM * 0.5))
		end
		return 0
	end

	-- WAVE n: x is its drop, y its transparency, z its scale.
	local title = function(): Vector3
		if isStory() then
			local t = math.clamp(storyAge() / Story.IN, 0, 1)
			local from = if isStoryBoss() then Story.FROM_LAST else Story.FROM
			return Vector3.new(
				Lerp(-Layout.PLATE.Y * Story.DROP, 0, Motion.Out(t)),
				1 - math.min(t * 4, 1),
				Lerp(from, 1, Motion.Out(t))
			)
		end
		local current = phase()
		if current == "Fighting" then
			if not isFromPrep() and state.PreviousPhase() ~= "Waiting" then return Vector3.new(0, 0, 1) end
			local t = since(Timing.IN, Timing.SLAM * 0.6)
			return Vector3.new(
				Lerp(-Layout.PLATE.Y * 0.9, 0, Motion.OutBack(t)),
				1 - Motion.Out(math.min(t * 3, 1)),
				Lerp(1.35, 1, Motion.Out(t))
			)
		end
		if isCounting() and isFromFight() then
			local t = since(Timing.OUT)
			return Vector3.new(Lerp(0, -Layout.PLATE.Y * 0.7, Motion.InBack(t)), t, 1)
		end
		return Vector3.new(0, 1, 1)
	end

	-- NEXT WAVE IN: x its rise, y its transparency.
	local caption = function(): Vector2
		if isStory() then return Vector2.new(0, 1) end
		local current = phase()
		if current == "Preparing" then
			local t = since(Timing.IN, Timing.IN_DELAY)
			return Vector2.new(Lerp(Layout.PREP_PLATE.Y * 0.8, 0, Motion.Decelerate(t)), 1 - Motion.Out(t))
		end
		-- Into a fight, or into the console's rest opened over a countdown.
		if (current == "Fighting" or current == "Resting") and state.PreviousPhase() == "Preparing" then
			local t = since(Timing.OUT)
			return Vector2.new(Lerp(0, Layout.PREP_PLATE.Y * 0.7, Motion.InBack(t)), t)
		end
		return Vector2.new(0, 1)
	end

	-- REST: x its rise, y its transparency, z its scale. It rises in as NEXT WAVE IN does, a little big, and lifts out
	-- upward as NEXT WAVE IN rises in under it, so the words read as one ticker.
	local rest = function(): Vector3
		if isStory() then return Vector3.new(0, 1, 1) end
		local current = phase()
		if current == "Resting" then
			local t = since(Timing.IN, Timing.IN_DELAY)
			return Vector3.new(
				Lerp(Layout.PREP_PLATE.Y * 0.8, 0, Motion.Decelerate(t)),
				1 - Motion.Out(t),
				Lerp(1.25, 1, Motion.OutBack(t))
			)
		end
		if isFromRest() then
			local t = since(Timing.OUT)
			return Vector3.new(Lerp(0, -Layout.PREP_PLATE.Y * 0.7, Motion.InBack(t)), t, 1)
		end
		return Vector3.new(0, 1, 1)
	end

	-- WAITING FOR SQUAD: x its lift, y its transparency. It gives way as REST does.
	local waiting = function(): Vector2
		if isStory() then return Vector2.new(0, 1) end
		if phase() == "Waiting" then return Vector2.new(0, 0) end
		if state.PreviousPhase() ~= "Waiting" then return Vector2.new(0, 1) end
		local t = since(Timing.OUT)
		return Vector2.new(Lerp(0, -Layout.PREP_PLATE.Y * 0.7, Motion.InBack(t)), t)
	end

	local isPaused = function()
		return phase() == "Resting" and state.IsRestPaused()
	end

	-- The countdown square: x its scale, y how far it has risen into the plate.
	local count = function(): Vector2
		if isStory() then return Vector2.new(0, 0) end
		local current = phase()
		if current == "Preparing" then
			-- Out of a rest the square is already out: its new number punches it.
			if isFromRest() then return Vector2.new(1, 0) end
			return Vector2.new(Motion.OutBack(since(Timing.COUNT_IN, Timing.COUNT_IN_DELAY)), 0)
		end
		if current == "Resting" then
			if state.IsRestOpen() then
				return Vector2.new(Motion.OutBack(since(Timing.COUNT_IN, Timing.COUNT_IN_DELAY)), 0)
			end
			-- The rest is over and the aircraft is taking others home: swallowed by the plate, as a countdown is.
			local k = Motion.Accelerate(Progress(state.Now(), state.RestClosedAt(), Timing.SLAM))
			return Vector2.new(1 - k, k)
		end
		if current == "Fighting" and isFromPrep() then
			-- Swells, then is swallowed by the plate above it.
			local t = since(Timing.SLAM)
			if t < 0.3 then return Vector2.new(1 + 0.22 * Motion.Out(t / 0.3), 0) end
			local k = Motion.Accelerate((t - 0.3) / 0.7)
			return Vector2.new(1.22 * (1 - k), k)
		end
		return Vector2.new(0, 0)
	end

	-- Read off the count alone, not the phase: the last beat ("GO") is still playing when the wave starts, and a hot
	-- beat cut to a cool one mid-flight snaps its size.
	local isHot = function()
		return state.Countdown() <= HOT_SECONDS
	end

	-- A rest running out is not a start: no GO.
	local isGo = function()
		return state.Countdown() <= 0 and phase() ~= "Resting"
	end

	local beat = function(): number
		return Motion.Fade(state.Now(), state.CountdownAt(), Timing.TICK)
	end

	-- A white flash as a wave starts, a green one as one is cleared or a rest opens, a lighter one as a rest gives way to
	-- the countdown.
	local flash = function(): number
		if isStory() then return (if isStoryBoss() then Story.FLASH_LAST else Story.FLASH) * storyFade(Timing.FLASH) end
		local current = phase()
		if current == "Fighting" and isFromPrep() then
			return 0.65 * Motion.Fade(state.Now(), state.PhaseAt() + Timing.SLAM * 0.55, Timing.FLASH)
		end
		if isCounting() and isFromFight() then return 0.5 * Motion.Fade(state.Now(), state.PhaseAt(), Timing.FLASH) end
		if current == "Preparing" and isFromRest() then
			return 0.35 * Motion.Fade(state.Now(), state.PhaseAt() + Timing.IN_DELAY, Timing.FLASH)
		end
		return 0
	end

	-- The ring leaves as the square lands in the plate, as REST settles in it, and as NEXT WAVE IN takes over from it.
	local ringAt = function(): number?
		if isStory() then return nil end
		local current = phase()
		if current == "Fighting" and isFromPrep() then return state.PhaseAt() + Timing.SLAM * 0.55 end
		if current == "Resting" and isFromFight() then return state.PhaseAt() + Timing.IN_DELAY + Timing.IN * 0.5 end
		if current == "Preparing" and isFromRest() then return state.PhaseAt() + Timing.IN_DELAY end
		return nil
	end

	local beatRingAt = function(): number?
		return if isHot() then state.CountdownAt() else nil
	end

	local size = function(): Vector2
		return Layout.PLATE:Lerp(Layout.PREP_PLATE, prepMix())
	end

	-- The wave's pink, redder as a story's count nears its boss.
	local titleColor = derive(function(): Color3
		if not isStory() then return Palette.Pink end
		return Palette.Pink:Lerp(STORY_RED, storyShare() ^ 2)
	end)
	-- Under a scene's top bar while one has the HUD down, up to its place as that leaves; the first drops in from over it.
	local plateTop = function(): number
		if not isStory() then return Layout.TOP end
		local top = Layout.TOP
		local shown = UiFade.Shown()
		if shown < 1 then
			local under = sceneBar.Share(Story.BAR) * HudScreen.Size().Y + Story.BAR_GAP
			top = Lerp(math.max(under, top), top, shown)
		end
		if storyRun.Wave() ~= 1 then return top end
		local t = math.clamp(storyAge() / Story.ARRIVE, 0, 1)
		return top - Lerp(Layout.PLATE.Y * 0.6, 0, Motion.Decelerate(t))
	end

	local countTop = Layout.TOP + Layout.PREP_PLATE.Y + Layout.COUNT_GAP
	local plateFrame = Panel({ HasInsetLine = false }, {
		Name = "Plate",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			return UDim2.new(0.5, 0, 0, math.round(plateTop()))
		end,
		Size = function()
			local current = size()
			return UDim2.fromOffset(math.round(current.X), math.round(current.Y))
		end,
		ZIndex = 3,
		Visible = function()
			return phase() ~= "Ended"
		end,
		-- Struck by each wave of a story's, harder the nearer its boss's.
		create("UIScale")({
			Scale = function()
				if not isStory() then return 1 end
				return 1 + Lerp(Story.PUNCH, Story.PUNCH_LAST, storyShare() ^ 2) * storyFade(Story.PUNCH_SECONDS)
			end,
		}),

		-- The words slide inside the face and are cut at its edges. They are never hidden with Visible, only faded: a
		-- frame turned Visible is drawn where it last stood for a frame, which was where the old title left to.
		create("Frame")({
			Name = "Window",
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 2,
			Lettered.Words({
				Name = "Waiting",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.5, math.round(waiting().X))
				end,
				Size = Layout.CAPTION_SIZE,
				MaxWidth = Layout.PREP_PLATE.X - 24,
				Color = Palette.Lavender,
				Text = "WAITING FOR SQUAD",
				TextTransparency = function()
					return waiting().Y
				end,
			}),
			-- Lettered in the wave's pink.
			Lettered.Words({
				Name = "Title",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = Layout.TITLE_SIZE,
				-- With the escape's wave counted to, up to WAVE 119/120.
				MaxWidth = Layout.PLATE.X - Layout.TITLE_AIR,
				Position = function()
					return UDim2.new(0.5, 0, 0.5, math.round(title().X))
				end,
				TextTransparency = function()
					return title().Y
				end,
				Color = titleColor,
				IsVerbatim = true,
				Text = function()
					-- What it counts to is the story's to say, wherever the run is.
					if isStory() then
						return Translate.F("WAVE {wave}/{total}", { wave = shownRound(), total = Story.LAST })
					end
					return escapeWords.Wave(shownRound())
				end,
				create("UIScale")({
					Scale = function()
						return title().Z
					end,
				}),
			}),
			Lettered.Words({
				Name = "Caption",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.5, math.round(caption().X))
				end,
				Text = Translate.Mark("NEXT WAVE IN"),
				Size = Layout.CAPTION_SIZE,
				Color = Palette.Lavender,
				TextTransparency = function()
					return caption().Y
				end,
			}),
			Lettered.Words({
				Name = "Rest",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.5, math.round(rest().X))
				end,
				Text = function()
					return if isPaused() then Translate.Mark("PAUSED") else Translate.Mark("REST")
				end,
				Size = Layout.REST_SIZE,
				Color = function(): Color3
					return if isPaused() then Palette.Lavender else Palette.Green
				end,
				TextTransparency = function()
					return rest().Y
				end,
				create("UIScale")({
					Scale = function()
						return rest().Z
					end,
				}),
			}),
		}),

		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BorderSizePixel = 0,
			ZIndex = 4,
			BackgroundColor3 = function()
				return if isCounting() then Palette.Green else Palette.White
			end,
			BackgroundTransparency = function()
				return 1 - flash()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),

		shockwave(state.Now, ringAt, RING_REACH, Palette.Pink),
		shockwave(storyRun.Now, function(): number?
			return if isStory() then storyRun.WaveAt() else nil
		end, RING_REACH, titleColor),
	})

	-- His countdown square, under the NEXT WAVE IN plate.
	local countKind = derive(function(): string
		return if isPaused() then "Steel" else "Go"
	end)
	local countdown = Components.Slab({
		Kind = countKind,
	}, {
		Name = "Countdown",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local centre = countTop + Layout.COUNT / 2
			local plateCentre = Layout.TOP + Layout.PREP_PLATE.Y / 2
			return UDim2.new(0.5, 0, 0, math.round(Lerp(centre, plateCentre, count().Y)))
		end,
		Size = UDim2.fromOffset(Layout.COUNT, Layout.COUNT),
		ZIndex = 2,
		Visible = function()
			return count().X > 0.01
		end,
		create("UIScale")({
			Scale = function()
				return count().X
			end,
		}),
		create("Frame")({
			Name = "Beat",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 3,
			BackgroundTransparency = function()
				local k = beat()
				return 1 - (if isHot() then 0.5 else 0.3) * k * k
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		}),
		-- Lettered in its slab's colour, GO drawn smaller by its scale.
		Lettered.Words({
			Name = "Number",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Layout.COUNT_TEXT,
			Color = function(): Color3
				return Components.SlabColor(countKind())
			end,
			ZIndex = 4,
			IsVerbatim = true,
			Text = function()
				return if isGo() then Translate.T("GO") else tostring(state.Countdown())
			end,
			-- Paused, the number breathes.
			TextTransparency = function()
				if not isPaused() then return 0 end
				return 0.35 + 0.35 * math.sin(state.Breath() * 2 * math.pi / Timing.BREATH)
			end,
			create("UIScale")({
				Scale = function()
					local k = beat()
					local punch = if isHot() and not isGo() then 0.45 else 0.3
					return (if isGo() then Layout.GO_TEXT / Layout.COUNT_TEXT else 1) * (1 + punch * k * k)
				end,
			}),
		}),
		-- Each of the last seconds sends a ring out of the square.
		shockwave(state.Now, beatRingAt, COUNT_RING_REACH, function()
			return if isPaused() then Palette.Steel else Palette.Green
		end),
	})

	-- An event's bar stands through the countdown, under the square: it steps down ahead of the square as a countdown
	-- starts, and as the wave starts it rides the square's swell and follows it up into the plate. Derived: it reads the
	-- clock all fight long, and what reads it is worked out again only when it moves.
	local eventDrop = derive(function(): number
		if isCounting() then
			if not isFromFight() then return COUNTING_DROP end
			return COUNTING_DROP * Motion.Decelerate(since(Timing.DROP))
		end
		if phase() ~= "Fighting" or not isFromPrep() then return 0 end
		local square = count()
		local centre = Lerp(countTop + Layout.COUNT / 2, Layout.TOP + Layout.PREP_PLATE.Y / 2, square.Y)
		return math.max(centre + Layout.COUNT / 2 * square.X + EVENT_GAP - BossBar.TOP, 0)
	end)

	return { plateFrame, countdown }, eventDrop
end

-- ============================== Skip ==============================

-- His SKIP WAVE slab. It is grey and filling while it cools down (through the countdown and the wave's opening seconds)
-- and turns green, with a punch and a sweep of light, when the vote opens.
local function skipButton(state: Types.THudState, actions: Types.TActions, presence: () -> number): TextButton
	local isLive = state.CanSkip
	local hand = Hand.React("Operate", isLive)

	local punch = function()
		local k = Motion.Fade(state.Now(), state.SkipOpenedAt(), Timing.PUNCH)
		return 0.08 * k * k
	end

	local kind = function(): string
		return if isLive() then "Go" else "Off"
	end
	local color = function(): Color3
		return Components.SlabColor(kind())
	end

	return create("TextButton")({
		Name = "SkipWave",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -Layout.SKIP.X + Layout.SKIP_SIZE.X / 2, 0, Layout.SKIP.Y + Layout.SKIP_SIZE.Y / 2),
		Size = UDim2.fromOffset(Layout.SKIP_SIZE.X, Layout.SKIP_SIZE.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 2,
		Activated = function()
			hand.Commit()
			actions.VoteStart()
		end,
		hand.Events,
		Components.ButtonSounds,
		create("UIScale")({
			Scale = function()
				return presence() * (hand.Scale() + punch())
			end,
		}),
		Components.Slab({
			Kind = kind,
			GlowTransparency = function()
				if not isLive() then return 1 end
				return 0.6 - 0.3 * hand.Light()
			end,
			Brackets = hand.Rise,
			HasRimLight = false,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			-- The cooldown filling the grey face. Faded rather than hidden: turned Visible it would be drawn full for a
			-- frame, where it last stood.
			create("Frame")({
				Name = "Cooldown",
				Position = UDim2.fromOffset(3, 3),
				Size = UDim2.new(1, -6, 1, -6),
				BackgroundTransparency = 1,
				ZIndex = 2,
				create("Frame")({
					Size = function()
						return UDim2.fromScale(state.SkipProgress(), 1)
					end,
					BackgroundColor3 = Palette.Green,
					BorderSizePixel = 0,
					BackgroundTransparency = function()
						return if isLive() then 1 else 0.75
					end,
				}),
			}),
			Hand.WashLayer(hand, 3, 4),
			Components.Sheen(
				Hand.Sheen(hand, function()
					return Progress(state.Now(), state.SkipOpenedAt(), Timing.SHEEN)
				end),
				4
			),
		}),
		create("Frame")({
			Name = "Content",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			ZIndex = 5,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Layout.SKIP_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Lettered.Picture({
				Picture = EIcons.Skip,
				Longest = Layout.SKIP_ICON,
				LetterSize = Layout.SKIP_TEXT,
				Color = color,
				IsLetter = true,
				LayoutOrder = 1,
				Visible = function()
					return not Pad.IsActive()
				end,
			}),
			Components.PadGlyph(state.PadKeys.Skip, Layout.SKIP_PAD_KEY, { LayoutOrder = 1 }),
			Lettered.Words({
				LayoutOrder = 2,
				Text = Translate.Mark("SKIP WAVE"),
				Size = Layout.SKIP_TEXT,
				Color = color,
			}),
		}),
	}) :: TextButton
end

local function votes(state: Types.THudState, presence: () -> number): Frame
	local punch = function()
		local k = Motion.Fade(state.Now(), state.VotesAt(), Timing.PUNCH)
		return k * k
	end

	return Components.Plaque({
		Name = "Votes",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -Layout.VOTES.X + Layout.VOTES_SIZE.X / 2, 0, Layout.VOTES.Y + Layout.VOTES_SIZE.Y / 2),
		Size = UDim2.fromOffset(Layout.VOTES_SIZE.X, Layout.VOTES_SIZE.Y),
		create("UIScale")({
			Scale = presence,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Layout.VOTES_TEXT,
			ZIndex = 2,
			Color = function(): Color3
				return Palette.Green:Lerp(Palette.White, 0.5 * punch())
			end,
			IsVerbatim = true,
			Text = function()
				return `{state.Votes()}/{state.VotesNeeded()}`
			end,
			create("UIScale")({
				Scale = function()
					return 1 + 0.3 * punch()
				end,
			}),
		}),
	})
end

local function autoSkip(state: Types.THudState, actions: Types.TActions): TextButton
	local isOn = state.IsAutoSkip
	local hand = Hand.React("Operate")
	local presence = hudLocks.PresenceOf("AutoSkip")
	local knob = Hand.Spring(function()
		return if isOn() then 1 else 0
	end, 0.2, 0.72)
	-- Under the hand the knob leans toward the side a click would send it.
	local lean = function(): number
		return (if isOn() then -KNOB_LEAN else KNOB_LEAN) * hand.Rise()
	end

	-- Placed by its middle, so it grows from there.
	return create("TextButton")({
		Name = "AutoSkip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -Layout.SKIP.X + AUTO_WIDTH / 2, 0, Layout.AUTO_TOP + Layout.AUTO_HEIGHT / 2),
		Size = UDim2.fromOffset(AUTO_WIDTH, Layout.AUTO_HEIGHT),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Activated = function()
			hand.Commit()
			actions.ToggleAutoSkip()
		end,
		Visible = function()
			return hudLocks.Shown("AutoSkip")
		end,
		hand.Events,
		Components.ButtonSounds,
		create("UIScale")({
			Scale = function()
				return presence() * hand.Scale()
			end,
		}),
		Panel({
			Stroke = Palette.EdgePink,
			LitStroke = Palette.Pink,
			Lit = hand.Light,
			-- His dark drop shadow at rest, warming to a pink glow under the hand.
			Glow = function()
				return Color3.new():Lerp(Palette.Pink, hand.Light())
			end,
			GlowTransparency = function()
				return 0.6 - 0.15 * hand.Light()
			end,
			HasInsetLine = false,
		}, {
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3),
		}),
		Components.PadGlyph(state.PadKeys.AutoSkip, Layout.AUTO_PAD_KEY, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, Layout.AUTO_LABEL + Layout.AUTO_PAD_KEY / 2, 0.5, 0),
			ZIndex = 2,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				local shift = if Pad.IsActive() then Layout.AUTO_PAD_KEY + Layout.AUTO_PAD_GAP else 0
				return UDim2.new(0, Layout.AUTO_LABEL + shift, 0.5, 0)
			end,
			Size = Layout.AUTO_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 2,
			Color = function(): Color3
				return if isOn() then Palette.Green else Palette.Lavender
			end,
			Text = "AUTO-SKIP",
		}),
		create("Frame")({
			Name = "Track",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -Layout.TRACK_RIGHT, 0.5, 0),
			Size = UDim2.fromOffset(Layout.TRACK.X, Layout.TRACK.Y),
			BorderSizePixel = 0,
			ZIndex = 2,
			BackgroundColor3 = function()
				return TRACK_FACE:Lerp(Palette.GoBottom, math.clamp(knob(), 0, 1))
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			create("UIStroke")({
				Color = function()
					return TRACK_EDGE:Lerp(Palette.Green, math.clamp(knob(), 0, 1))
				end,
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			create("Frame")({
				Name = "Knob",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					local travel = Layout.TRACK.X - Layout.KNOB.X - 2 * Layout.KNOB_INSET
					return UDim2.new(0, math.round(Layout.KNOB_INSET + travel * (knob() + lean())), 0.5, 0)
				end,
				Size = UDim2.fromOffset(Layout.KNOB.X, Layout.KNOB.Y),
				BorderSizePixel = 0,
				BackgroundColor3 = function()
					return KNOB:Lerp(Palette.White, math.clamp(knob(), 0, 1))
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	}) :: TextButton
end

-- How far the skip block steps left for the top bar's right icons: on a phone they reached into the vote count.
local function skipShift(state: Types.THudState): number
	return math.max(0, state.TopbarRight() + Theme.EDGE - SKIP_BLOCK_RIGHT)
end

local function skipBlock(state: Types.THudState, actions: Types.TActions): Frame
	local presence = hudLocks.PresenceOf("Skip")
	return create("Frame")({
		Name = "Skip",
		Position = function()
			return UDim2.fromOffset(-skipShift(state), 0)
		end,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			local phase = state.Phase()
			return (phase == "Preparing" or phase == "Fighting") and hudLocks.Shown("Skip")
		end,
		skipButton(state, actions, presence),
		votes(state, presence),
		autoSkip(state, actions),
	})
end

-- Returns the top of the screen, and for the banners under it (Announce): how far an event's bar stands lowered, the
-- bar's bottom edge now, and the highest a piece may stand clear of the countdown's square (px at 1080 from the top);
-- and how far the piece under the plate reaches to each side of the middle (BossBar).
function Wave.Build(
	state: Types.THudState,
	actions: Types.TActions
): (Frame, () -> number, () -> number, () -> number, () -> number)
	local plateParts, eventDrop = plate(state)
	local bossWindow, barDrop, barBottom, barReach = BossBar.Build(state, eventDrop)
	local clearOfSquare = derive(function(): number
		return BossBar.TOP + eventDrop()
	end)
	-- A story run (the tutorial) has no waves to skip, nor a boss's bar (BossBar.Update); it may count waves of its own.
	local function isWaves(): boolean
		return not storyRun.IsOn()
	end
	-- The band between the widest plate and SKIP WAVE, as tall as SKIP WAVE, in px from the top left (ViewButton).
	local band = derive(function(): Rect
		local width = state.ScreenWidth()
		local top = Layout.SKIP.Y
		return Rect.new(
			width / 2 + Layout.PLATE.X / 2,
			top,
			width - Layout.SKIP.X - skipShift(state),
			top + Layout.SKIP_SIZE.Y
		)
	end)
	-- How far the view button gives way left for the hand.
	local viewShift = derive(function(): number
		local width = band().Width
		return if width >= HandLayout.PAIR and width < HandLayout.WIDE then HandLayout.STEP / 2 else 0
	end)
	local viewRoom = derive(function(): Rect
		local room, left = band(), Vector2.new(viewShift(), 0)
		return Rect.new(room.Min - left, room.Max - left)
	end)
	local handAt = derive(function(): UDim2
		local room = band()
		if room.Width < HandLayout.PAIR then return UDim2.new(1, -HandLayout.SIDE.X, 0, HandLayout.SIDE.Y) end
		local middle = (room.Min + room.Max) / 2
		return UDim2.fromOffset(math.round(middle.X - viewShift() + HandLayout.STEP), math.round(middle.Y))
	end)
	return create("Frame")({
		Name = "Wave",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("Frame")({
			Name = "Waves",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return isWaves() or storyRun.Wave() > 0
			end,
			plateParts,
			skipBlock(state, actions),
		}),
		-- Outside Waves: a story run's fights have a view to change too.
		create("Frame")({
			Name = "Views",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			-- Not through a scene that keeps the story's count up (UiFade.SetKept).
			Visible = function()
				return isWaves() or not UiFade.IsHidden()
			end,
			ViewButton.Build(state, actions, viewRoom),
		}),
		-- A story's HUD (the tutorial's) shows only what it teaches.
		EmoteButton.Build({
			Position = handAt,
			IsShown = function(): boolean
				local phase = state.Phase()
				return isWaves() and not state.IsDown() and phase ~= "Waiting" and phase ~= "Ended"
			end,
		}),
		bossWindow,
	}),
		barDrop,
		barBottom,
		clearOfSquare,
		barReach
end

return Wave
