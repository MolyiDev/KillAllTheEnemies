-- When everything on the WELCOME BACK screen happens, in seconds from its opening or from the gift being taken, and the
-- few curves its pieces share.
local StarterPlayer = game:GetService("StarterPlayer")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)

local Timing = {}

local Open = table.freeze({
	DIM = 0.3,
	HEAD = 0.05,
	HEAD_FALL = 0.22,
	POWER = 0.26,
	BUBBLE = 0.52,
	TITLE = 0.72,
	CARD = 0.92,
	GOAL = 1.2,
	-- The flame drops onto the day they left on, and hops as he says it is safe.
	FLAME = 1.32,
	-- It gathers itself so long before.
	CROUCH = 0.2,
	HOP = 1.96,
	HOP_SECONDS = 0.44,
	-- The days it hopped back over open again one after another from its landing.
	AGAIN = 0.1,
	AGAIN_STEP = 0.05,
	-- What he says: both lines stay up, so neither is taken away before it is read.
	SAY = 1.3,
	SAY_GIFT = 2.6,
	-- He spits the prizes out one by one.
	SPIT = 2.84,
	SPIT_STEP = 0.14,
	FLIGHT = 0.36,
	BUTTON = 3.55,
	-- The last of it is over by now, a long language's second line typed out: the clock of the opening stops here, so
	-- the screen waiting for its press works none of it out again.
	SETTLED = 8,
})
Timing.Open = Open

-- From the gift taken: the Gems burst for the pill, the wheel and the flask leave for where they are kept, he waves,
-- his screen goes out, the lobby is back.
local Taken = table.freeze({
	GEMS = 0.12,
	WHEEL = 0.74,
	FLASK = 0.88,
	GO = 0.72,
	HOP = 0.03,
	HOP_SECONDS = 0.24,
	WAVE = 0.28,
	WAVE_SECONDS = 0.8,
	-- The next weapon's bar runs up with the Gems, and is there before the screen shuts.
	FILL = 0.42,
	FILL_SECONDS = 0.5,
	-- He gathers himself so long before his screen goes out.
	GATHER = 0.12,
	OFF = 1.1,
	OFF_STEP = 0.13,
	LEAVE = 1.12,
	LEAVE_SECONDS = 0.24,
	-- Everything has landed.
	OVER = 2.4,
})
Timing.Taken = Taken

-- When the flame lands on the day the streak is on.
Timing.LANDS = Open.HOP + Open.HOP_SECONDS
-- When YOUR STREAK IS SAFE starts to fall over it.
Timing.SAFE = Timing.LANDS - 0.02

-- When prize `index` lands on its card.
function Timing.PrizeLands(index: number): number
	return Open.SPIT + Open.FLIGHT + Open.SPIT_STEP * (index - 1)
end

-- When a prize of `kind` leaves its card for good.
function Timing.PrizeLeaves(kind: string): number
	if kind == "Gems" then return Taken.GEMS end
	return if kind == "Spins" then Taken.WHEEL else Taken.FLASK
end

-- 1 at `at` falling to 0 over `seconds`; 0 before it.
function Timing.Struck(since: number, at: number, seconds: number): number
	local t = since - at
	if t < 0 or t >= seconds then return 0 end
	local k = 1 - t / seconds
	return k * k
end

-- 0 to 1 a little past it and back: what comes in with a punch.
function Timing.Pop(since: number, at: number, seconds: number): number
	local t = Motion.Progress(since, at, seconds)
	return if t <= 0 then 0 else Motion.OutBack(t)
end

return table.freeze(Timing)
