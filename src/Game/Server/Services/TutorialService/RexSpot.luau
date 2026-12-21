-- Where the tutorial's T-Rex bursts out of the floor (PlanTutorial.md section 3; TutorialService's aimRex asks until he
-- breaks it): right before a commander who may be running, on floor he fits on, nothing of the map between them.
-- A plain module: it keeps nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Field = require(script.Parent.Field)
local Foot = require(ServerScriptService.Server.Utils.navFoot)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)

local flat = Field.Flat

local RexSpot = {}

local Tune = table.freeze({
	-- How far from them he comes up, the first of these with room (the user's, 2026-12-20: "really close, like the
	-- mockup", whose T-Rex is 1.8 times this one's size).
	NEAR = table.freeze({ 27, 24, 30, 21 }),
	-- Looked for from where they look, this many steps of this angle either way.
	TRIES = 11,
	TURN = math.rad(15),
	-- Never nearer than this to where he went down: looked for from his own side, he came up where he dove (the
	-- user's, 2026-12-20).
	AWAY = 18,
	-- The floor open round him, the first of these there is.
	ROOMS = table.freeze({ 7, 2 }),
	-- The passes in turn: on their level and seen all the way; then with something in the way; then on floor up to RISE
	-- over or under theirs (on the stairs none is level, and he never came).
	PASSES = table.freeze({
		table.freeze({ Rise = 3, IsSeen = true }),
		table.freeze({ Rise = 3, IsSeen = false }),
		table.freeze({ Rise = 16, IsSeen = false }),
	}),
	-- Seen all the way: LANE past a crystal's foot either side of the line between them, from BEHIND them (the Cannon
	-- scene's lens), and the sight to these heights of him, clear.
	LANE = 2.5,
	BEHIND = 9,
	SEEN = table.freeze({ 5, 12 }),
	-- A place is kept while it is this far from where they will be, and before them.
	KEEP = NumberRange.new(23, 31),
	-- Somebody on the run (this many studs of it still to come) is given this much room from where they are now: half a
	-- second of it straight at him leaves about 18.
	RUN = 2,
	RUN_LEAST = 29,
})

export type TAsk = {
	Crystals: { Field.TCrystal },
	-- The commander's feet now, on the floor, and where they will be as he comes up (RunTo).
	Feet: vector,
	Ahead: vector,
	-- The way they look across the floor.
	Look: vector,
	-- Where he went down.
	DownAt: vector,
}

-- Where a commander at `feet` will be `seconds` on at the `velocity` they have now, on floor all the way: stopped by a
-- wall, an edge or a crystal as they would be.
function RexSpot.RunTo(feet: vector, velocity: Vector3, seconds: number): vector
	local along = vector.create(velocity.X, 0, velocity.Z)
	local length = vector.magnitude(along) * seconds
	if not ArenaCore.Nav or length < 1 then return feet end
	local way = vector.normalize(along)
	local at = feet
	for step = 2, length, 2 do
		local ahead = feet + way * step
		local floorY = ArenaCore.GetFloorY(ahead.x, ahead.z, at.y + 3)
		if not floorY or math.abs(floorY - at.y) > 3 then break end
		local spot = vector.create(ahead.x, floorY, ahead.z)
		if not Foot.IsOpen(spot, 0) then break end
		at = spot
	end
	return at
end

-- How near him they may be now.
local function leastOf(ask: TAsk): number
	return if flat(ask.Ahead, ask.Feet) > Tune.RUN then Tune.RUN_LEAST else 0
end

-- Whether nothing stands between where they will be and him at `spot`, nor close behind them.
local function isLaneClear(ask: TAsk, spot: vector): boolean
	local feet = ask.Ahead
	local way = vector.create(spot.x - feet.x, 0, spot.z - feet.z)
	local length = vector.magnitude(way)
	if length < 1e-3 then return false end
	way /= length
	for _, crystal in ask.Crystals do
		local off = vector.create(crystal.At.x - feet.x, 0, crystal.At.z - feet.z)
		local along = math.clamp(vector.dot(off, way), -Tune.BEHIND, length)
		local aside = vector.magnitude(off - way * along)
		if aside < Field.FootOf(crystal) + Tune.LANE then return false end
	end
	local from = Vector3.new(feet.x, feet.y + 4, feet.z)
	for _, height in Tune.SEEN do
		if sightCast(from, Vector3.new(spot.x, spot.y + height, spot.z) - from) then return false end
	end
	return true
end

-- Whether `spot`, found a moment ago, is still a good one.
function RexSpot.IsGood(ask: TAsk, spot: vector): boolean
	local ahead, look = ask.Ahead, ask.Look
	local gap = flat(spot, ahead)
	return gap >= Tune.KEEP.Min
		and gap <= Tune.KEEP.Max
		and flat(spot, ask.Feet) >= leastOf(ask)
		and (spot.x - ahead.x) * look.x + (spot.z - ahead.z) * look.z > gap * 0.6
		and isLaneClear(ask, spot)
end

-- The first place with room, nearest the way they look first, or nil with none.
function RexSpot.Find(ask: TAsk): vector?
	local ahead, feet = ask.Ahead, ask.Feet
	local least = leastOf(ask)
	local start = math.atan2(ask.Look.x, ask.Look.z)
	for _, pass in Tune.PASSES do
		for _, out in Tune.NEAR do
			for _, room in Tune.ROOMS do
				for i = 0, Tune.TRIES * 2 do
					local angle = start + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * Tune.TURN
					local x, z = ahead.x + math.sin(angle) * out, ahead.z + math.cos(angle) * out
					if flat(vector.create(x, 0, z), feet) < least then
						x, z = feet.x + math.sin(angle) * least, feet.z + math.cos(angle) * least
					end
					local floorY = ArenaCore.GetFloorY(x, z, ahead.y + math.max(pass.Rise, 6))
					if not floorY or math.abs(floorY - ahead.y) > pass.Rise then continue end
					local spot = vector.create(x, floorY, z)
					if flat(spot, ask.DownAt) < Tune.AWAY or not Foot.IsOpen(spot, room) then continue end
					if not Field.IsClear(ask.Crystals, spot, room) then continue end
					if not pass.IsSeen or isLaneClear(ask, spot) then return spot end
				end
			end
		end
	end
	return nil
end

return RexSpot
