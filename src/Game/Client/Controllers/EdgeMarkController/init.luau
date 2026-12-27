-- Marks on the screen for the things the run's events ask the squad to find: one ScreenGui every system shares, each
-- mark standing over its thing while it is on screen and pinned to the screen's edge, pointing at it, while it is not.
-- A system adds a mark (Add), jolts it (Hit) and ends it (End); this places them after the camera's step each frame
-- and shows each only while its spec says it helps. The look and every gesture are Mark's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local Mark = require(script.Mark)
local Types = require(script.Types)

local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- What a pinned mark keeps clear of: the HUD's columns at the sides, in px at 1080 at the HUD's scale (UPGRADES and
	-- the Gold packs end 286 in from the left, ABILITIES and HEAL ALL start 357 in from the right: measured in a
	-- playtest), and shares of the screen at the top (the strip and the boss bar) and the bottom (the Gold over the bought
	-- abilities, 199 px at 1080; on a touch screen the thumbstick and jump button, within the bottom quarter: UI.md,
	-- "Phones, round 2").
	LEFT_CLEAR = 300,
	RIGHT_CLEAR = 370,
	TOP = 0.2,
	BOTTOM = 0.2,
	TOUCH_BOTTOM = 0.25,
	-- Pinned, a mark follows its spot this fast (seconds to close about two thirds of the gap): a thing passing
	-- behind the camera moves its spot across the screen in one frame, and the mark slides there. On screen it is
	-- exact, unless it is still catching up from further than CATCH_UP px (at 1080).
	FOLLOW = 0.07,
	CATCH_UP = 40,
	TURN = 0.05,
	-- Two marks that would lie over each other stand this far apart (px at 1080, side by side or one over the other): along
	-- the box's sides the later one steps up or down, anywhere else to a side.
	APART = Vector2.new(98, 116),
	-- On screen and nearer than its ShowFrom (SHOW_FROM unless it says) to the camera's focus it folds away over FOLD
	-- seconds (the thing is right there), and comes back, arriving again, past HYSTERESIS more.
	SHOW_FROM = 18,
	HYSTERESIS = 6,
	FOLD = 0.2,
	-- Its last seconds are ticked from this many left.
	ALARM_FROM = 5,
	-- The HUD's floating numbers draw at -3 and its calm root at -2: a mark is over the world's numbers and under the
	-- HUD's panels.
	DISPLAY_ORDER = -2,
	STEP_NAME = "EdgeMarks",
})

local NEVER = -math.huge

-- A mark's own state beside its view: what was asked for, the last point it had, where it was drawn and which way it
-- pointed, how far it is unfolded (0 to 1), whether its thing counts as close, and the last whole second it ticked.
type TEntry = {
	Spec: Types.TSpec,
	View: Types.TView,
	LastWorld: Vector3?,
	At: Vector2?,
	-- How far it stands aside from there for another mark.
	Aside: Vector2,
	Angle: number?,
	Fold: number,
	IsClose: boolean,
	LastAlarm: number,
}

-- What every mark shares in a frame: the camera, its focus, the screen's middle, the box a pinned mark's middle keeps
-- inside (its middle and half size), the screen's diagonal, the HUD's scale, the step and the time.
type TFrame = {
	Camera: Camera,
	Focus: Vector3,
	Middle: Vector2,
	BoxMiddle: Vector2,
	BoxHalf: Vector2,
	Diagonal: number,
	Scale: number,
	Dt: number,
	Now: number,
}

local EdgeMarkController = {}

-- The marks' clocks, written only on the UI's steps (UiClock.HasStepped): the gestures' only while one runs, and once
-- past its end; the brackets' breath on every step. Where the marks stand follows the camera every frame.
local now = source(UiClock.Now())
local breath = source(UiClock.Now())
local wasMoving = false
local hudScale = source(1)
-- What vide draws: every mark's view by its key.
local views = source({} :: { [any]: Types.TView })
local entries: { [any]: TEntry } = {}
local count = 0
local lastStep = UiClock.Now()
local isBound = false
-- Refilled each frame (step) rather than made anew, as are the keys of the marks that have gone.
local frame: TFrame = {
	Camera = Workspace.CurrentCamera,
	Focus = Vector3.zero,
	Middle = Vector2.zero,
	BoxMiddle = Vector2.zero,
	BoxHalf = Vector2.one,
	Diagonal = 0,
	Scale = 1,
	Dt = 0,
	Now = 0,
}
local gone: { any } = {}
-- Where the marks placed so far this frame stand, refilled each frame.
local stood: { Vector2 } = {}

local function remove(key: any)
	if not entries[key] then return end
	entries[key] = nil
	count -= 1
	local shown = table.clone(views())
	shown[key] = nil
	views(shown)
end

-- The share of the gap to its target a value closes in `dt`, closing about two thirds of it each `seconds`.
local function follow(dt: number, seconds: number): number
	return 1 - math.exp(-dt / seconds)
end

-- `angle` turned toward `target` by `share` of the shorter way round.
local function turnToward(angle: number, target: number, share: number): number
	local gap = (target - angle + math.pi) % (2 * math.pi) - math.pi
	return angle + gap * share
end

-- The view's whole seconds left before its thing is lost (-1: no hurry, 0: going), ticked on each new one.
local function stepAlarm(entry: TEntry, at: number)
	local alarm = entry.Spec.Alarm
	local left = if alarm then alarm() else nil
	local whole = -1
	if left then
		if left <= 0 then
			whole = 0
		elseif left <= Tune.ALARM_FROM then
			whole = math.ceil(left)
		end
	end
	if whole > 0 and whole ~= entry.LastAlarm then entry.View.TickAt(at) end
	entry.LastAlarm = whole
	entry.View.Alarm(whole)
end

-- Whether the foot of a thing `height` studs tall under `world` is on the screen: close by, a tall thing's top is over
-- the view while it fills it.
local function isBaseInView(world: Vector3, height: number?): boolean
	if not height then return false end
	local base = frame.Camera:WorldToViewportPoint(world - Vector3.yAxis * height)
	local viewport = frame.Middle * 2
	return base.Z > 0 and base.X >= 0 and base.X <= viewport.X and base.Y >= 0 and base.Y <= viewport.Y
end

-- `at` stepped off the mark standing at `other` by `apart`, the way it already leans (`lean`), or the other way where that is
-- out of the box (`middle`, `half`): one axis of it.
local function stepOff(at: number, other: number, apart: number, lean: number, middle: number, half: number): number
	local way = if lean ~= 0 then math.sign(lean) elseif at < other then -1 else 1
	local stepped = other + way * apart
	return if math.abs(stepped - middle) <= half then stepped else other - way * apart
end

-- How far a mark at `at`, standing `lean` aside so far, must stand aside of those in `stood`.
local function asideOf(at: Vector2, lean: Vector2): Vector2
	local apart = Tune.APART * frame.Scale
	local middle, half = frame.BoxMiddle, frame.BoxHalf
	local isAtSide = math.abs(at.X - middle.X) >= half.X - 1
	local spot = at
	for _ = 1, #stood do
		local isClear = true
		for _, other in stood do
			local gap = spot - other
			if math.abs(gap.X) >= apart.X - 0.5 or math.abs(gap.Y) >= apart.Y - 0.5 then continue end
			isClear = false
			spot = if isAtSide
				then Vector2.new(spot.X, stepOff(spot.Y, other.Y, apart.Y, lean.Y, middle.Y, half.Y))
				else Vector2.new(stepOff(spot.X, other.X, apart.X, lean.X, middle.X, half.X), spot.Y)
			break
		end
		if isClear then break end
	end
	return spot - at
end

-- Where `entry`'s mark stands this frame, which way it points, and whether it shows.
local function place(entry: TEntry)
	local world = entry.Spec.Where()
	if world then entry.LastWorld = world end
	world = entry.LastWorld
	if not world then return end

	local view = entry.View
	local point = frame.Camera:WorldToViewportPoint(world)
	local spot = Vector2.new(point.X, point.Y)
	-- Behind the camera the projection comes out mirrored through the screen's middle: turned back and pushed far past
	-- the edge, so the mark pins on the side the thing is on.
	local isBehind = point.Z < 0
	if isBehind then
		local away = frame.Middle - spot
		if away.Magnitude < 1 then away = Vector2.yAxis end
		spot = frame.Middle + away.Unit * frame.Diagonal
	end

	-- On screen it stands over the thing; off it, on the box's edge along the way from the box's middle.
	local wanted = spot - Vector2.new(0, Mark.Layout.LIFT * frame.Scale)
	local fromMiddle = wanted - frame.BoxMiddle
	local over = math.max(math.abs(fromMiddle.X) / frame.BoxHalf.X, math.abs(fromMiddle.Y) / frame.BoxHalf.Y)
	local isPinned = isBehind or over > 1
	local isHeld = over > 1 and entry.Spec.IsUpright == true and not isBehind and isBaseInView(world, entry.Spec.Height)
	if isHeld then
		-- Straight in from where it would stand, each way by itself: over the thing, or beside it at its height.
		isPinned = math.abs(fromMiddle.X) > frame.BoxHalf.X
		wanted = frame.BoxMiddle + fromMiddle:Max(-frame.BoxHalf):Min(frame.BoxHalf)
	elseif over > 1 then
		wanted = frame.BoxMiddle + fromMiddle / over
	end

	local last = entry.At
	local isEased = last ~= nil and (isPinned or (wanted - last).Magnitude > Tune.CATCH_UP * frame.Scale)
	local at: Vector2 = if last and isEased then last:Lerp(wanted, follow(frame.Dt, Tune.FOLLOW)) else wanted
	entry.At = at

	local distance = (world - frame.Focus).Magnitude
	local spec = entry.Spec
	local showFrom = spec.ShowFrom or Tune.SHOW_FROM
	local isInView = not isPinned or (not isBehind and isBaseInView(world, spec.Height))
	entry.IsClose = isInView and distance < showFrom + (if entry.IsClose then Tune.HYSTERESIS else 0)
	local isShown = not entry.IsClose
		and (spec.IsPinnable ~= false or not isPinned)
		and (not spec.IsWanted or spec.IsWanted())
	-- An ended mark that was showing plays its end whole: what ended it (a pod sat in) often unwants it too.
	if view.EndedAt() > NEVER then isShown = entry.Fold > 0 end
	-- Folded away, it comes back as it first came, whole at once and arriving; it goes shrinking over FOLD.
	local fold = entry.Fold
	if isShown and fold <= 0 and view.EndedAt() == NEVER then
		view.AddedAt(frame.Now)
		fold = 1
	else
		fold = math.clamp(fold + (if isShown then 1 else -1) * frame.Dt / Tune.FOLD, 0, 1)
	end
	local wasOut = entry.Fold > 0
	entry.Fold = fold
	if fold > 0 then
		local aside = asideOf(at, entry.Aside)
		entry.Aside = if wasOut then entry.Aside:Lerp(aside, follow(frame.Dt, Tune.FOLLOW)) else aside
		if entry.Aside.Magnitude < 0.5 then entry.Aside = Vector2.zero end
		table.insert(stood, at + aside)
		at += entry.Aside
	end

	local toward = spot - at
	local angle = entry.Angle
	-- Held under its top, it still points down at the thing.
	if isHeld and not isPinned then toward = Vector2.yAxis end
	if toward.Magnitude >= 1 then
		local target = math.atan2(toward.Y, toward.X)
		angle = if angle then turnToward(angle, target, follow(frame.Dt, Tune.TURN)) else target
	end
	entry.Angle = angle

	view.Position(at)
	if angle then view.Angle(angle) end
	view.IsPinned(isPinned)
	view.Presence(fold * fold)
end

-- Every mark's step, inside one batch: the gone ones listed, the rest ticked and placed, then the clocks.
local function stepMarks()
	local at = frame.Now
	local hasStepped = UiClock.HasStepped()
	local isMoving = false
	hudScale(frame.Scale)
	table.clear(stood)
	for key, entry in entries do
		local view = entry.View
		local endedAt = view.EndedAt()
		if endedAt > NEVER and at - endedAt >= Mark.LeaveSeconds(view.Outcome()) then
			table.insert(gone, key)
			continue
		end
		if endedAt == NEVER then stepAlarm(entry, at) end
		place(entry)
		if hasStepped and not isMoving then isMoving = Mark.IsMoving(view, at) end
	end

	if not hasStepped then return end
	breath(at)
	if isMoving or wasMoving then now(at) end
	wasMoving = isMoving
end

-- Once a frame while there are marks (bind).
local function step()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local at = UiClock.Now()
	local dt = math.min(at - lastStep, UiClock.MAX_STEP)
	lastStep = at

	local viewport = camera.ViewportSize
	local scale = Theme.HudScale(viewport.Y)
	local reach = Mark.Layout.REACH * scale
	local left, right = Tune.LEFT_CLEAR * scale + reach, viewport.X - Tune.RIGHT_CLEAR * scale - reach
	local under = if Pad.IsTouch() then Tune.TOUCH_BOTTOM else Tune.BOTTOM
	local top, bottom = viewport.Y * Tune.TOP + reach, viewport.Y * (1 - under) - reach
	frame.Camera = camera
	frame.Focus = camera.Focus.Position
	frame.Middle = viewport / 2
	frame.BoxMiddle = Vector2.new(left + right, top + bottom) / 2
	frame.BoxHalf = Vector2.new(math.max(right - left, 2), math.max(bottom - top, 2)) / 2
	frame.Diagonal = viewport.Magnitude
	frame.Scale = scale
	frame.Dt = dt
	frame.Now = at
	vide.batch(stepMarks)

	if #gone == 0 then return end
	for _, key in gone do
		remove(key)
	end
	table.clear(gone)
	if count > 0 then return end
	isBound = false
	RunService:UnbindFromRenderStep(Tune.STEP_NAME)
end

-- Places the marks after the camera's step (a world point drawn on the screen is projected through the camera the
-- frame is drawn with), only while there are any.
local function bind()
	if isBound then return end
	isBound = true
	lastStep = UiClock.Now()
	RunService:BindToRenderStep(
		Tune.STEP_NAME,
		Enum.RenderPriority.Camera.Value + 2,
		frameLabel("EdgeMarkController", step)
	)
end

-- Shows a mark for `key` (anything a system names its thing by), replacing one it already has.
function EdgeMarkController.Add(key: any, spec: Types.TSpec)
	local at = UiClock.Now()
	local view: Types.TView = {
		Picture = spec.Picture,
		Accent = spec.Accent,
		Now = now,
		Breath = breath,
		Scale = hudScale,
		Position = source(Vector2.zero),
		Angle = source(math.pi / 2),
		IsPinned = source(false),
		Presence = source(0),
		Alarm = source(-1),
		AddedAt = source(at),
		HitAt = source(NEVER),
		TickAt = source(NEVER),
		EndedAt = source(NEVER),
		Outcome = source("Gone" :: Types.TOutcome),
	}
	if not entries[key] then
		count += 1
	end
	entries[key] = {
		Spec = spec,
		View = view,
		LastWorld = nil,
		At = nil,
		Aside = Vector2.zero,
		Angle = nil,
		Fold = 0,
		IsClose = false,
		LastAlarm = -1,
	}
	local shown = table.clone(views())
	shown[key] = view
	views(shown)
	bind()
end

-- Jolts `key`'s mark: its thing was hurt.
function EdgeMarkController.Hit(key: any)
	local entry = entries[key]
	if not entry or entry.View.EndedAt() > NEVER then return end
	-- Hit after hit restarts its punch: at most one a punch's length, or a stream of blows only shakes it.
	local at = UiClock.Now()
	if at - entry.View.HitAt() < Mark.Timing.HIT then return end
	entry.View.HitAt(at)
end

-- Ends `key`'s mark, drawn as `outcome` says, and takes it off once it has gone.
function EdgeMarkController.End(key: any, outcome: Types.TOutcome)
	local entry = entries[key]
	if not entry or entry.View.EndedAt() > NEVER then return end
	vide.batch(function()
		entry.View.Outcome(outcome)
		entry.View.EndedAt(UiClock.Now())
	end)
end

EdgeMarkController.OnStart = function()
	vide.mount(function()
		local hasMarks = vide.derive(function(): boolean
			return next(views()) ~= nil
		end)
		return create("ScreenGui")({
			Name = "EdgeMarks",
			ResetOnSpawn = false,
			DisplayOrder = Tune.DISPLAY_ORDER,
			-- Full screen, so its px are the viewport's the camera projects into.
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Enabled = function()
				return hasMarks() and UiFade.IsUp()
			end,
			UiFade.Group({
				vide.values(views, Mark.Build),
			}),
		})
	end, Players.LocalPlayer:WaitForChild("PlayerGui"))
end

return Ignis.Register(EdgeMarkController)
