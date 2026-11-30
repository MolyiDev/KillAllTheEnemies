--!strict
-- The clock every UI gesture is timed on (its stamps and the clock sources that draw them), and the PreRender that
-- runs every gesture under way. A frame longer than MAX_STEP counts as MAX_STEP: after a hitch (a phone's match
-- start, 3 s) a gesture goes on from where it was, never skipped or stranded at its start.
--
-- Real time stays on os.clock(): a countdown, an expiry, a window against another system's stamp. This clock falls
-- behind it by every hitch, so the two are never compared.
local RunService = game:GetService("RunService")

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
local isStepping = false

function UiClock.Now(): number
	return now
end

-- Another system's os.clock() stamp on this clock, to be drawn against a UI clock: exact for a stamp since the last
-- hitch, and an older one comes out as long ago as that hitch made it.
function UiClock.FromOs(at: number): number
	return at - lost
end

local function wake(stepper: (number) -> boolean)
	if isStepping then
		woken[stepper] = true
	else
		steppers[stepper] = true
	end
end

-- Runs `stepper` with the clock every frame from the next one until it answers false. A stepper writes its clock
-- first and answers after, so its last write is at or past the end of what it draws.
function UiClock.Wake(stepper: (number) -> boolean)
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

	return function(at: number)
		if at <= untilAt then return end
		untilAt = at
		wake(step)
	end
end

RunService.PreRender:Connect(function()
	local frame = os.clock()
	local gap = frame - lastFrame
	lastFrame = frame
	if gap > UiClock.MAX_STEP then
		lost += gap - UiClock.MAX_STEP
	end
	now = frame - lost

	isStepping = true
	for stepper in steppers do
		if not stepper(now) then steppers[stepper] = nil end
	end
	isStepping = false

	for stepper in woken do
		steppers[stepper] = true
	end
	table.clear(woken)
end)

return UiClock
