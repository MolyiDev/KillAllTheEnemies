-- The bursts of lava that come up under players from the second stage on: each warned, one at a time to somebody in the
-- fight, a little ahead of where they run. The state is the caller's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)

local Tune = DeepCore.Burst

-- One lands on the run this much of its warning ahead, and up to WIDE studs off.
local AHEAD = 0.45
local WIDE = 3
-- Its floor is looked for from this far over the feet.
local LOOK = 3

-- `IsOut`: for one who keeps off the platforms of a giant's fight (Tide), and for nobody on one.
export type TBurst = { Id: number, At: Vector3, LandsAt: number, IsOut: boolean? }
export type TBursts = { NextAt: number, LastId: number, Coming: { TBurst } }

local Bursts = {}

function Bursts.New(): TBursts
	return { NextAt = 0, LastId = 0, Coming = {} }
end

-- The next one waits its whole time from `now`: a wave's run, a boss or a rest has just ended.
function Bursts.Hold(bursts: TBursts, now: number, stage: number)
	local every = Tune.EVERY[stage] or 0
	bursts.NextAt = math.max(bursts.NextAt, now + math.min(every, Tune.FIRST))
end

-- One that lands on the floor at `at` after its warning. Returns it, to be told.
function Bursts.Add(bursts: TBursts, now: number, at: Vector3, isOut: boolean?): TBurst
	bursts.LastId = bursts.LastId % 65535 + 1
	local burst: TBurst = { Id = bursts.LastId, At = at, LandsAt = now + Tune.WARNING, IsOut = isOut }
	table.insert(bursts.Coming, burst)
	return burst
end

-- One more under the player whose feet are at `feet` and who will be at `ahead` when it is this far on, when it is time.
-- Returns it, to be told.
function Bursts.Next(
	bursts: TBursts,
	now: number,
	stage: number,
	pick: () -> (vector?, ((seconds: number) -> vector)?),
	random: Random
): TBurst?
	local every = Tune.EVERY[stage] or 0
	if every <= 0 or now < bursts.NextAt then return nil end
	bursts.NextAt = now + every * random:NextNumber(0.85, 1.15)
	local feet, aheadOf = pick()
	if not feet or not aheadOf then return nil end
	local ahead = aheadOf(Tune.WARNING * AHEAD)
	local x = ahead.x + random:NextNumber(-WIDE, WIDE)
	local z = ahead.z + random:NextNumber(-WIDE, WIDE)
	local y = ArenaCore.GetFloorY(x, z, feet.y + LOOK)
	-- Off the map or over a drop: this one is not seen.
	if not y or math.abs(y - feet.y) > Tune.HEIGHT then return nil end
	return Bursts.Add(bursts, now, Vector3.new(x, y, z))
end

-- Those that come up by `now`, taken off the list.
function Bursts.Due(bursts: TBursts, now: number): { TBurst }
	local due: { TBurst } = {}
	for index = #bursts.Coming, 1, -1 do
		if now < bursts.Coming[index].LandsAt then continue end
		table.insert(due, table.remove(bursts.Coming, index) :: TBurst)
	end
	return due
end

-- Whether feet at `at` are in one.
function Bursts.IsIn(burst: TBurst, at: vector): boolean
	local dx, dz = at.x - burst.At.X, at.z - burst.At.Z
	local up = at.y - burst.At.Y
	return dx * dx + dz * dz <= Tune.RADIUS * Tune.RADIUS and up >= -Tune.HEIGHT and up <= Tune.HEIGHT
end

return table.freeze(Bursts)
