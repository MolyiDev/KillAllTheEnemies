-- "3 ENEMIES LEFT" under whatever stands in the middle at the top (the boss strip, an event's bar or panel, a banner, the
-- countdown's square) while the wave's last few are still to kill (Rounds.Remaining), never with a boss up or on its way
-- (the count then holds the boss). Lettered on the world beside the Exterminator's crosshair, in the pink of the house:
-- it slams in white-hot and cools and the crosshair locks on; each kill slams the count again, bumps the crosshair and
-- flashes the words; the last kill pops it away white. No ring off the crosshair (the user's, 2026-12-19). Its per-frame
-- sync lives here, so HudController's main chunk spends no local on it (it is at Luau's 200-local limit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- It shows at this many left or fewer: always one digit, so the count's slot never changes width.
local MOST = 3

-- In px at 1080.
local Layout = table.freeze({
	-- Its row's middle this far under what stands over it: the strip's or a panel's bottom edge, the countdown's square,
	-- a banner's brackets.
	GAP = 16,
	-- Its height, the room its row is placed by.
	HEIGHT = 50,
	COUNT_SIZE = 44,
	-- One digit and its ink, its slam growing about its middle.
	COUNT_SLOT = 36,
	WORDS_SIZE = 28,
	PICTURE = 48,
	ROW_GAP = 6,
	-- The box it fades in as one (a CanvasGroup clips): the row, with room for the crosshair locking on.
	BOX = Vector2.new(480, 90),
})

-- Seconds, each gesture timed from the stamp that starts it.
local Timing = table.freeze({
	-- Landing: the row from SLAM_SCALE over SLAM (Lettered's own), white cooling over COOL; the crosshair from LOCK_SCALE,
	-- a beat behind it, over LOCK.
	SLAM = 0.2,
	SLAM_SCALE = 1.6,
	COOL = 0.35,
	LOCK = 0.3,
	LOCK_DELAY = 0.06,
	LOCK_SCALE = 1.35,
	-- A kill: the crosshair bumped by this share, the words struck this far to white, cooling with the count.
	BUMP = 0.3,
	BUMP_SCALE = 0.28,
	KILL_HOT = 0.7,
	-- Going: the last kill flashes it white and pops it away bigger, anything else (a boss, the wave grown again, a
	-- down, the run's end) takes it away small.
	CLEAR = 0.32,
	CLEAR_SCALE = 1.3,
	OUT = 0.22,
	OUT_SCALE = 0.85,
})

-- How long its clock runs on past its going: the longest way out.
local LEAVE_SECONDS = math.max(Timing.CLEAR, Timing.OUT)
-- The longest a landing's or a kill's gesture runs.
local GESTURE_SECONDS = math.max(Timing.SLAM, Timing.COOL, Timing.LOCK + Timing.LOCK_DELAY, Timing.BUMP)
-- How long the place it stands at takes to follow what stands over it (a banner, a panel landing): a movement, no
-- overshoot.
local FOLLOW_PERIOD = 0.24

local EnemiesLeft = {}

-- The last count Sync read: the cue greets the count falling to MOST, never a count read for the first time (a late
-- joiner, a reload).
local lastSeen = 0

-- The count's slam, timed on its kill's age (Build's `struck`), starts at 0.
local function atStart(): number
	return 0
end

-- Its sources in the HUD's state (Types.TEnemiesLeftState).
function EnemiesLeft.NewState(): Types.TEnemiesLeftState
	return {
		Count = source(0),
		IsShown = source(false),
		At = source(-math.huge),
		CountAt = source(-math.huge),
		LeftAt = source(-math.huge),
		IsCleared = source(false),
	}
end

-- Whether it is drawn: up, or still on its way out. The HUD draws its root, which holds nothing else, only while it is.
function EnemiesLeft.IsUp(state: Types.THudState): boolean
	local left = state.EnemiesLeft
	return left.IsShown() or state.Now() - left.LeftAt() < LEAVE_SECONDS
end

-- Once a frame. `remaining` is every body still to kill across the open waves (MatchController.Remaining) and
-- `isBossOn` whether a boss is up or on its way, when that count holds it.
function EnemiesLeft.Sync(
	state: Types.THudState,
	remaining: number,
	isBossOn: boolean,
	now: number,
	stamp: (at: vide.Source<number>, now: number) -> ()
)
	local left = state.EnemiesLeft
	local phase = state.Phase()
	local isFought = phase == "Fighting" or phase == "Preparing"
	local isShown = isFought and not isBossOn and remaining > 0 and remaining <= MOST
	local wasSeen = lastSeen
	lastSeen = remaining

	if isShown and not left.IsShown() then
		left.IsShown(true)
		left.Count(remaining)
		left.CountAt(-math.huge)
		stamp(left.At, now)
		if wasSeen > MOST then uiSounds.Play("Stamp", -2) end
		return
	end
	if isShown then
		if remaining == left.Count() then return end
		left.Count(remaining)
		stamp(left.CountAt, now)
		return
	end
	if not left.IsShown() then return end
	left.IsShown(false)
	left.IsCleared(isFought and remaining == 0)
	stamp(left.LeftAt, now)
end

-- `below` is the bottom edge of what stands in the middle over it (the strip, the bar, an event's panel), `clearOfSquare`
-- the highest the countdown's square leaves free and `bannerBelow` a banner's bottom edge while one stands there (0
-- otherwise). Returns it, and its own bottom edge while it is up (0 otherwise).
function EnemiesLeft.Build(
	state: Types.THudState,
	below: () -> number,
	clearOfSquare: () -> number,
	bannerBelow: () -> number
): (Frame, () -> number)
	local left = state.EnemiesLeft
	-- Each gesture's age, held at its end so a still label works nothing out while the HUD's clock runs for others.
	local landed = derive(function(): number
		return math.min(state.Now() - left.At(), GESTURE_SECONDS)
	end)
	local struck = derive(function(): number
		return math.min(state.Now() - left.CountAt(), GESTURE_SECONDS)
	end)
	local gone = derive(function(): number
		if left.IsShown() then return 0 end
		return math.min(state.Now() - left.LeftAt(), LEAVE_SECONDS)
	end)

	-- White on landing and as the last kill takes it, struck toward it by a kill, cooling to its colours, in tenths
	-- (each step repaints the letters' gradients). The count cools from its own slam besides (Lettered).
	local hot = derive(function(): number
		if not left.IsShown() and left.IsCleared() then return 1 end
		local heat =
			math.max(Motion.Fade(landed(), 0, Timing.COOL), Timing.KILL_HOT * Motion.Fade(struck(), 0, Timing.COOL))
		return math.ceil(heat * 10) / 10
	end)
	local color = function(): Color3
		return Palette.Pink:Lerp(Palette.White, hot())
	end
	local transparency = derive(function(): number
		if left.IsShown() then return 0 end
		local seconds = if left.IsCleared() then Timing.CLEAR else Timing.OUT
		return Motion.Accelerate(Progress(gone(), 0, seconds))
	end)
	local scale = function(): number
		local arriving = Lerp(Timing.SLAM_SCALE, 1, Motion.Decelerate(Progress(landed(), 0, Timing.SLAM)))
		if left.IsShown() then return arriving end
		if left.IsCleared() then
			return arriving * Lerp(1, Timing.CLEAR_SCALE, Motion.Decelerate(Progress(gone(), 0, Timing.CLEAR)))
		end
		return arriving * Lerp(1, Timing.OUT_SCALE, Motion.Accelerate(Progress(gone(), 0, Timing.OUT)))
	end

	-- Where its middle stands: under the lowest of what stands over it, following it as it moves (a banner or a panel
	-- landing over it), placed there at once as it comes. Held while it is not up (on its way out too), so the strip and
	-- the countdown moving all match move nothing here.
	local held = 0
	local target = function(): number
		if not left.IsShown() then return held end
		local top = math.max(below(), clearOfSquare(), bannerBelow())
		held = math.round(top + Layout.GAP + Layout.HEIGHT / 2)
		return held
	end
	local middle = Hand.Spring(target, FOLLOW_PERIOD)
	local function bottom(): number
		return if left.IsShown() then target() + Layout.HEIGHT / 2 else 0
	end
	vide.effect(function()
		left.At()
		vide.untrack(function()
			middle(target())
		end)
	end)

	local picture = create("Frame")({
		Name = "Crosshair",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(Layout.PICTURE, Layout.PICTURE),
		BackgroundTransparency = 1,
		Lettered.Picture({
			Picture = EIcons.ZombieTarget,
			Longest = Layout.PICTURE,
			LetterSize = Layout.COUNT_SIZE,
			Color = Palette.Pink,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					local locked = Lerp(
						Timing.LOCK_SCALE,
						1,
						Motion.Decelerate(Progress(landed(), 0, Timing.LOCK, Timing.LOCK_DELAY))
					)
					return locked * (1 + Timing.BUMP_SCALE * Motion.Bump(Progress(struck(), 0, Timing.BUMP)))
				end,
			}),
		}),
	})

	local count = create("Frame")({
		Name = "Count",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(Layout.COUNT_SLOT, Layout.HEIGHT),
		BackgroundTransparency = 1,
		Lettered.Words({
			Text = function()
				return tostring(left.Count())
			end,
			Size = Layout.COUNT_SIZE,
			Color = color,
			Clock = struck,
			SlamAt = atStart,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 2,
		}),
	})

	local words = Lettered.Words({
		Name = "Words",
		LayoutOrder = 3,
		Text = function()
			return if left.Count() == 1 then Translate.Mark("ENEMY LEFT") else Translate.Mark("ENEMIES LEFT")
		end,
		Size = Layout.WORDS_SIZE,
		Color = color,
		ZIndex = 2,
	})

	local row = create("Frame")({
		Name = "Row",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, Layout.HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Layout.ROW_GAP),
		}),
		picture,
		count,
		words,
	})

	-- Faded as one: lettered pieces faded each on its own show their ink and blocks through their faces. The scale is
	-- outside the group, which would clip it.
	return create("Frame")({
		Name = "EnemiesLeft",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.new(0.5, 0, 0, middle())
		end,
		Size = UDim2.fromOffset(Layout.BOX.X, Layout.BOX.Y),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = scale }),
		Components.FadeGroup("Fade", function(): number
			return 1 - transparency()
		end, { Size = UDim2.fromScale(1, 1) }, { row }),
	}),
		bottom
end

return EnemiesLeft
