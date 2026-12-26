--!strict
-- The clock every UI gesture is timed on (its stamps and the clock sources that draw them), and the PreRender that
-- runs every gesture under way. A frame longer than MAX_STEP counts as MAX_STEP: after a hitch (a phone's match
-- start, 3 s) a gesture goes on from where it was, never skipped or stranded at its start.
--
-- Real time stays on os.clock(): a countdown, an expiry, a window against another system's stamp. This clock falls
-- behind it by every hitch, so the two are never compared.
--
-- The gestures are stepped at most SetRate's times a second (GraphicsQualityController sets it by tier): every step
-- writes its ScreenGui, and a phone lays out each ScreenGui written in a frame again (performance/phone: 9 a frame in
-- a fight, ~1 ms each). Now() still moves every frame.
local RunService = game:GetService("RunService")
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)

local UiClock = {}

-- Down to 10 fps a gesture keeps its speed; a longer frame is taken as this (a clock of its own stepped by frame time
-- caps its step at it too).
UiClock.MAX_STEP = 0.1

-- os.clock() less every hitch's excess, read once a frame: every reader in a frame sees the same time.
local lost = 0
local lastFrame = os.clock()
local now = lastFrame
-- The gestures under way: each runs every frame until it answers false. One woken while they run (a clock's write
-- starting another gesture) waits in `woken` for the next frame: a key added during a traversal is undefined.
local steppers: { [(number) -> boolean]: boolean } = {}
local woken: { [(number) -> boolean]: boolean } = {}
-- The gesture running now, nil between two steps: still here on the next one when it raised an error.
local current: ((number) -> boolean)? = nil
-- Seconds between two steps (0: every frame), how much of the next has gone by, the slowest rate a low frame rate may
-- take it to (nil: it never follows the frame rate), and the frame time smoothed.
local interval = 0
local sinceStep = math.huge
local floorRate: number? = nil
local frameTime = 1 / 60
local hasStepped = true
-- Each gesture's MicroProfiler label, the script and line that started it, made once: a phone's dump names which
-- gestures its time goes to (weak: a gesture let go takes its label with it).
local labels: { [(number) -> boolean]: string } = setmetatable({}, { __mode = "k" }) :: any

function UiClock.Now(): number
	return now
end

-- Steps the gestures at most `hz` times a second; 0 steps them every frame. With `floorHz`, a frame rate under twice
-- `hz` steps them at half of it, never under `floorHz` (60 fps: 24 a second; 30 fps: 15; 20 fps: 10; 15 and 10 fps:
-- 8).
function UiClock.SetRate(hz: number, floorHz: number?)
	interval = if hz > 0 then 1 / hz else 0
	floorRate = floorHz
end

-- Whether the last PreRender stepped the gestures: a writer run every frame outside them (the HUD's update) writes
-- only then, to keep to the same rate.
function UiClock.HasStepped(): boolean
	return hasStepped
end

-- Another system's os.clock() stamp on this clock, to be drawn against a UI clock: exact for a stamp since the last
-- hitch, and an older one comes out as long ago as that hitch made it.
function UiClock.FromOs(at: number): number
	return at - lost
end

-- The label of the line that called Wake or Motion, which read it themselves: a live client inlines this, and a level
-- counted from in here is one off there (its dumps said "?:0").
local function labelOf(source: string?, line: number?): string
	return `UiClock {string.match(source or "?", "[^%.]+$")}:{line or 0}`
end

local function wake(stepper: (number) -> boolean)
	if current then
		woken[stepper] = true
	else
		steppers[stepper] = true
	end
end

-- Runs `stepper` with the clock every frame from the next one until it answers false. A stepper writes its clock
-- first and answers after, so its last write is at or past the end of what it draws.
function UiClock.Wake(stepper: (number) -> boolean)
	if not labels[stepper] then labels[stepper] = labelOf(debug.info(2, "sl")) end
	wake(stepper)
end

-- A clock source run while anything timed on it moves: the returned `stir(untilAt)` keeps it written every frame up
-- to `untilAt` (UiClock time) and once at or past it. A stir at or before the end already asked for wakes nothing:
-- that end is still being run to, or was written past.
function UiClock.Motion(clock: (number) -> any): (number) -> ()
	local untilAt = -math.huge
	local function step(at: number): boolean
		clock(at)
		return at < untilAt
	end
	labels[step] = labelOf(debug.info(2, "sl"))

	return function(at: number)
		if at <= untilAt then return end
		untilAt = at
		wake(step)
	end
end

RunService.PreRender:Connect(frameLabel("UiClock", function()
	local frame = os.clock()
	local gap = frame - lastFrame
	lastFrame = frame
	if gap > UiClock.MAX_STEP then
		lost += gap - UiClock.MAX_STEP
	end
	now = frame - lost

	-- The time left over carries, so 24 a second at 60 fps steps every 2 or 3 frames, never drifting.
	local step = math.min(gap, UiClock.MAX_STEP)
	frameTime += (step - frameTime) * 0.1
	local wait = interval
	if floorRate then wait = math.max(wait, math.min(frameTime * 2, 1 / floorRate)) end
	sinceStep += step
	hasStepped = sinceStep >= wait * 0.95
	if not hasStepped then return end
	sinceStep = if wait > 0 then math.min(math.max(sinceStep - wait, 0), wait) else 0

	-- A gesture that raised an error ended that step where it was, and is let go: kept, it would raise it every frame and
	-- hold up the rest. Those woken are taken in here, not after the loop, which an error never reaches the end of.
	if current then steppers[current] = nil end
	for stepper in woken do
		steppers[stepper] = true
	end
	table.clear(woken)

	for stepper in steppers do
		current = stepper
		debug.profilebegin(labels[stepper] or "UiClock ?")
		local isGoing = stepper(now)
		debug.profileend()
		if not isGoing then steppers[stepper] = nil end
	end
	current = nil
end))

return UiClock
