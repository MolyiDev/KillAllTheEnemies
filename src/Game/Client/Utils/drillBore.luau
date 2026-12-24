-- How the drills that dig (the mission's giant, megaDrillShow; the Gem Drill, gemDrillShow) come and go on a map with a
-- rock roof: down out of the rock over their place and away down through the floor under it, as the pods do (bore), at a
-- weight of their own. Its string hangs out under its skid, so it comes through twice: the bit first, a small hole in a roof
-- still whole; then its skid, and the roof opens. The rock holds it by its hull alone: that through, nothing does, and
-- it drops, its mast following it down out of the hole. The floor catches its bit, the bit chews in, its skid slams down.
-- Leaving, its legs let go and it follows its string down. Its owner draws it where this says, and does the rest of the view's
-- answer (TSpec); what the rock throws and the holes left are boreFx's and boreHoles'.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
local boreHoles = require(script.Parent.boreHoles)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local drillBore = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- However low the roof, it falls at least this far, its bit over the floor.
	LEAST_FALL = 4,
	-- Down its open hole, under the floor, it goes on gaining this much a second each second.
	PLUNGE = 46,
	-- The rock shakes this long at a time under it, each shake asked for this often.
	RUMBLE_EVERY = 0.12,
	RUMBLE_LONG = 0.26,
	-- Dust shaken off the roof all over: within NEAR studs of it or of the view, one patch every EVERY seconds at its hardest.
	SHED_NEAR = 85,
	SHED_EVERY = 0.05,
	-- For this long after a blow it comes this many times as thick.
	SHAKEN = 0.4,
	SHAKEN_THICK = 3,
	SHUDDER_HZ = 27,
	-- The floor's rock stands this long where it lands on a map place with no hole of its own.
	CRATER_HOLD = 600,
})

type TKey = { number }

-- (time share, way share, slope), a cubic between each two. Its bit through the roof: a point, held, gives, on.
local POINT = table.freeze({
	table.freeze({ 0, 0, 1.5 }),
	table.freeze({ 0.14, 0.15, 0.5 }),
	table.freeze({ 0.46, 0.36, 0.7 }),
	table.freeze({ 0.62, 0.58, 1.5 }),
}) :: { TKey }
-- Its hull out of the rock: stopped dead on its skid, then three shoves, each longer, held between them.
local HULL = table.freeze({
	table.freeze({ 0.1, 0.04, 0.12 }),
	table.freeze({ 0.24, 0.08, 0.5 }),
	table.freeze({ 0.33, 0.2, 1.2 }),
	table.freeze({ 0.4, 0.25, 0.2 }),
	table.freeze({ 0.56, 0.3, 0.6 }),
	table.freeze({ 0.67, 0.5, 1.7 }),
	table.freeze({ 0.75, 0.58, 0.3 }),
	table.freeze({ 0.88, 0.66, 1.2 }),
}) :: { TKey }
-- Its bit into the floor: caught at once, chewed through, then the slam.
local BITE = table.freeze({
	table.freeze({ 0.14, 0.42, 0.7 }),
	table.freeze({ 0.66, 0.68, 0.6 }),
	table.freeze({ 1, 1, 1.9 }),
}) :: { TKey }
-- Away: a bite, held, another, held, then down faster and faster.
local AWAY = table.freeze({
	table.freeze({ 0, 0, 0 }),
	table.freeze({ 0.07, 0.05, 0.7 }),
	table.freeze({ 0.17, 0.08, 0.25 }),
	table.freeze({ 0.32, 0.2, 1.1 }),
	table.freeze({ 0.4, 0.25, 0.35 }),
	table.freeze({ 0.56, 0.38, 1.1 }),
	table.freeze({ 1, 1, 1.9 }),
}) :: { TKey }

export type TSpec = {
	-- Its hole (boreHoles), its skid's and its bit's radius.
	Kind: string,
	Radius: number,
	Bit: number,
	-- Off its foot: how far under it its bit's point is with its head all the way down, how far over it its hull ends and its
	-- mast does.
	Tip: number,
	Hull: number,
	Top: number,
	-- Seconds: the roof crumbling before its bit shows, its bit coming out, its hull, its bit going into the floor; on leaving,
	-- its string getting up to speed and its sinking.
	Warn: number,
	Point: number,
	Grind: number,
	Bite: number,
	SpinUp: number,
	Sink: number,
	-- Studs a second as it comes free of the rock, and what it gains each second.
	Out: number,
	Pull: number,
	-- How far it shakes, held by the rock, and how hard the view does with it.
	Shudder: number,
	Rumble: number,
	-- The view's answer to its blows: (shake, seconds, lens punch) as its bit breaks through, its skid does, its bit meets
	-- the floor, it slams down, it starts down through the floor and it is under.
	Feels: { [string]: Vector3 },
	-- Its cues: coming through the roof (its start `Lead` seconds before its bit shows), its hull coming free, its slam (its bit
	-- meeting the floor), and leaving.
	Cues: { In: string, Lead: number, Free: string?, Land: string, Out: string },
}

-- What its owner does for it: a cue at a spot, the view shaken by a blow at one, and dust let go of a spot of the roof.
export type TOwner = {
	Cue: (name: string, at: Vector3) -> (),
	Feel: (at: Vector3, magnitude: number, seconds: number, punch: number?) -> (),
	Shed: (at: Vector3) -> (),
}

export type TWay = {
	Spec: TSpec,
	Owner: TOwner,
	Foot: Vector3,
	Roof: number,
	From: number,
	RoofColor: Color3?,
	FloorColor: Color3,
	-- Seconds before it is down that its bit shows, its skid does, it comes free and its bit meets the floor.
	PointAt: number,
	SkidAt: number,
	FreeAt: number,
	BiteAt: number,
	-- The slopes its curves are joined at.
	PointEnd: number,
	HullStart: number,
	HullEnd: number,
	BiteStart: number,
	Bit: boreFx.TRunner,
	Skid: boreFx.TRunner,
	-- What has happened of it.
	Beat: number,
	IsHeard: boolean,
	HasDived: boolean,
	IsUnder: boolean,
	RumbleAt: number,
	-- When the roof has stopped shaking from its last blow.
	Shaken: number,
	ShedAt: number,
}

local clock = 0
-- Whether any has come this session: its holes are stepped from then on.
local isUsed = false
local random = Random.new()

local function cubic(from: TKey, to: TKey, t: number): number
	local h = to[1] - from[1]
	local u = (t - from[1]) / h
	local v = 1 - u
	return (1 + 2 * u) * v * v * from[2] + u * v * v * h * from[3] + u * u * (3 - 2 * u) * to[2] - u * u * v * h * to[3]
end

-- `keys` at `t`, with what comes before the first and after the last.
local function along(keys: { TKey }, t: number, first: TKey?, last: TKey?): number
	local from = first
	for _, to in keys do
		if from and t < to[1] then return cubic(from, to, t) end
		from = to
	end
	if from and last then return cubic(from, last, math.min(t, 1)) end
	return if from then from[2] else 0
end

-- Its times on a roof `roof` studs over the floor (pure: tools/lune/drillbore.luau reads it).
function drillBore.Times(spec: TSpec, roof: number)
	local from = math.max(roof, spec.Hull + spec.Tip + Tune.LEAST_FALL)
	local fall = from - spec.Hull - spec.Tip
	local met = math.sqrt(spec.Out * spec.Out + 2 * spec.Pull * fall)
	local falls = (met - spec.Out) / spec.Pull
	-- Its skid meets the rock at the speed its bit left at; a slope past three times the stretch it starts would run back.
	local left = 0.9
	local hullStart = math.min(left * spec.Tip / spec.Point * spec.Grind / spec.Hull, 3 * HULL[1][2] / HULL[1][1])
	return {
		From = from,
		BiteAt = spec.Bite,
		FreeAt = spec.Bite + falls,
		SkidAt = spec.Bite + falls + spec.Grind,
		PointAt = spec.Bite + falls + spec.Grind + spec.Point,
		PointEnd = left,
		HullStart = hullStart,
		HullEnd = math.min(spec.Out * spec.Grind / spec.Hull, 3 * (1 - HULL[#HULL][2]) / (1 - HULL[#HULL][1])),
		BiteStart = math.min(met * spec.Bite / spec.Tip, 3 * BITE[1][2] / BITE[1][1]),
	}
end

-- How far its foot is over the floor `left` seconds before it is down, on `times` (Times' own, or a TWay).
function drillBore.HeightAt(spec: TSpec, times: any, left: number): number
	if left <= 0 then return 0 end
	if left <= times.BiteAt then
		return spec.Tip * (1 - along(BITE, 1 - left / spec.Bite, { 0, 0, times.BiteStart }))
	end
	if left <= times.FreeAt then
		local t = times.FreeAt - left
		return times.From - spec.Hull - spec.Out * t - 0.5 * spec.Pull * t * t
	end
	if left <= times.SkidAt then
		local u = 1 - (left - times.FreeAt) / spec.Grind
		return times.From - spec.Hull * along(HULL, u, { 0, 0, times.HullStart }, { 1, 1, times.HullEnd })
	end
	local u = 1 - (left - times.SkidAt) / spec.Point
	-- Still in the rock, on its way to it.
	if u <= 0 then return times.From + spec.Tip - u * 3 end
	return times.From + spec.Tip * (1 - along(POINT, u, nil, { 1, 1, times.PointEnd }))
end

-- How far under the floor its foot is `t` seconds after its string began to turn, with `deep` studs of open hole under
-- it; whether it is all under; and whether it is out of sight.
function drillBore.SunkAt(spec: TSpec, t: number, deep: number): (number, boolean, boolean)
	local u = math.clamp((t - spec.SpinUp) / spec.Sink, 0, 1)
	if u < 1 then return spec.Top * along(AWAY, u), false, false end
	local since = t - spec.SpinUp - spec.Sink
	local speed = spec.Top * AWAY[#AWAY][3] / spec.Sink
	local on = math.min(speed * since + 0.5 * Tune.PLUNGE * since * since, deep)
	return spec.Top + on, true, on >= deep
end

-- The way of a drill let go over the floor at `foot`; nil under an open sky, where it falls and lifts off as it always did.
function drillBore.New(spec: TSpec, owner: TOwner, foot: Vector3): TWay?
	local roof, roofColor = bore.RoofOver(foot)
	if not roof then return nil end
	local times = drillBore.Times(spec, roof)
	-- Where a place the map keeps is in the way there is none: it breaks through plain rock.
	boreHoles.Make(spec.Kind, foot, true, true)
	isUsed = true
	return {
		Spec = spec,
		Owner = owner,
		Foot = foot,
		Roof = roof,
		From = times.From,
		RoofColor = roofColor,
		FloorColor = boreFx.FloorColor(foot),
		PointAt = times.PointAt,
		SkidAt = times.SkidAt,
		FreeAt = times.FreeAt,
		BiteAt = times.BiteAt,
		PointEnd = times.PointEnd,
		HullStart = times.HullStart,
		HullEnd = times.HullEnd,
		BiteStart = times.BiteStart,
		Bit = boreFx.NewRunner(spec.Bit),
		Skid = boreFx.NewRunner(spec.Radius),
		Beat = 0,
		IsHeard = false,
		HasDived = false,
		IsUnder = false,
		RumbleAt = 0,
		Shaken = 0,
		ShedAt = 0,
	}
end

-- A body shaking `share` of its most, off where it stands.
local function shudder(way: TWay, share: number): CFrame
	if share <= 0 then return CFrame.identity end
	local t = clock * Tune.SHUDDER_HZ
	local far = way.Spec.Shudder * share
	local shake = Vector3.new(math.noise(t, 2.3), math.noise(t, 8.1) * 0.6, math.noise(t, 14.7)) * far
	local tip = far / way.Spec.Top * 1.5
	return CFrame.new(shake) * CFrame.Angles(math.noise(t, 21.1) * tip, 0, math.noise(t, 29.3) * tip)
end

-- The rock grinding at `power`: the view shaken with it, and dust let go of the roof all over the cave.
local function rumble(way: TWay, at: Vector3, power: number)
	if power <= 0.02 then return end
	if clock >= way.RumbleAt then
		way.RumbleAt = clock + Tune.RUMBLE_EVERY
		way.Owner.Feel(at, way.Spec.Rumble * power, Tune.RUMBLE_LONG)
	end
	if clock < way.ShedAt then return end
	local thick = math.max(power, 0.15) * (if clock < way.Shaken then Tune.SHAKEN_THICK else 1)
	way.ShedAt = clock + Tune.SHED_EVERY / thick
	local camera = Workspace.CurrentCamera
	local foot = way.Foot
	local about = if camera and random:NextNumber() < 0.6
		then camera.CFrame.Position + camera.CFrame.LookVector * 40
		else foot
	local turn, out = random:NextNumber(-math.pi, math.pi), math.sqrt(random:NextNumber()) * Tune.SHED_NEAR
	local under = Vector3.new(about.X + math.cos(turn) * out, foot.Y, about.Z + math.sin(turn) * out)
	local height = bore.RoofOver(under)
	if height then way.Owner.Shed(under + UP * (height - 0.3)) end
end

local function blow(way: TWay, name: string, at: Vector3)
	way.Shaken = clock + Tune.SHAKEN
	local feel = way.Spec.Feels[name]
	if feel then way.Owner.Feel(at, feel.X, feel.Y, if feel.Z > 0 then feel.Z else nil) end
end

-- Whether beat `index` of its coming is due: `left` is down to `at`, and it was not done.
local function isDue(way: TWay, index: number, left: number, at: number): boolean
	if way.Beat >= index or left > at then return false end
	way.Beat = index
	return true
end

-- One frame of its coming, `left` seconds before it is down, `dt` on: how high its foot is, how it shakes, and how far down
-- its legs are (0 folded, 1 as it lands: its owner's stomps do the rest). Its owner calls Down as it lands.
function drillBore.Arrive(way: TWay, left: number, dt: number): (number, CFrame)
	clock += dt
	local spec, foot = way.Spec, way.Foot
	local roof = foot + UP * way.Roof
	local height = drillBore.HeightAt(spec, way, left)
	if not way.IsHeard and left <= way.PointAt + spec.Cues.Lead then
		way.IsHeard = true
		if left > way.PointAt then way.Owner.Cue(spec.Cues.In, roof) end
	end

	if left > way.PointAt then
		local share = 1 - math.clamp((left - way.PointAt) / spec.Warn, 0, 1)
		boreFx.Crumble(way.Bit, roof, share)
		boreFx.Crumble(way.Skid, roof, share * 0.6)
		rumble(way, roof, share * share * 0.5)
		return height, CFrame.identity
	end
	if isDue(way, 1, left, way.PointAt) then
		boreFx.Crumble(way.Bit, roof, 0)
		boreFx.Break(way.Bit, roof, foot.Y, way.RoofColor, true)
		blow(way, "Point", roof)
	end
	if way.Beat < 2 then boreFx.Crumble(way.Skid, roof, 1) end
	if isDue(way, 2, left, way.SkidAt) then
		boreFx.Crumble(way.Skid, roof, 0)
		boreFx.Through(way.Bit, foot.Y)
		boreFx.Break(way.Skid, roof, foot.Y, way.RoofColor)
		blow(way, "Skid", roof)
	end
	if isDue(way, 3, left, way.FreeAt) then
		boreFx.Through(way.Skid, foot.Y)
		if spec.Cues.Free then way.Owner.Cue(spec.Cues.Free, roof) end
	end
	if isDue(way, 4, left, way.BiteAt) then
		boreFx.Bite(way.Bit, foot, way.FloorColor, Vector3.zAxis)
		way.Owner.Cue(spec.Cues.Land, foot)
		blow(way, "Bite", foot)
	end

	local at = foot.Y + height
	local isHeld = left > way.FreeAt or left < way.BiteAt
	local isHull = way.Beat >= 2
	boreFx.Grind(way.Bit, foot, at - spec.Tip, at, roof.Y, 1, way.RoofColor, way.FloorColor)
	boreFx.Grind(
		way.Skid,
		foot,
		if isHull then at else roof.Y,
		at + spec.Hull,
		roof.Y,
		1,
		way.RoofColor,
		way.FloorColor
	)
	if isHeld then rumble(way, if left > way.FreeAt then roof else foot, if isHull then 1 else 0.6) end
	return height, shudder(way, if not isHeld then 0 elseif isHull then 1 else 0.6)
end

-- Its skid down on the floor.
function drillBore.Down(way: TWay)
	local spec, foot = way.Spec, way.Foot
	if way.Beat < 4 then
		-- Landed by the server's word before this client drew it so far: what it had left to break, broken.
		if way.Beat < 2 then boreFx.Break(way.Skid, foot + UP * way.Roof, foot.Y, way.RoofColor) end
		boreFx.Bite(way.Bit, foot, way.FloorColor, Vector3.zAxis)
		way.Owner.Cue(spec.Cues.Land, foot)
		way.Beat = 4
	end
	boreFx.Quiet(way.Bit)
	boreFx.Quiet(way.Skid)
	boreFx.Through(way.Bit, foot.Y)
	boreFx.Through(way.Skid, foot.Y)
	boreFx.Land(foot, spec.Radius, Tune.CRATER_HOLD, way.FloorColor)
	blow(way, "Land", foot)
end

-- It is down already, for a player who comes in on it: nothing of its coming is thrown.
function drillBore.Stand(way: TWay)
	way.Beat = 4
end

-- One frame of its leaving, `t` seconds after its string began to turn, `dt` on: how far under the floor its foot is, how it
-- shakes, how hard its string turns, and whether it is gone.
function drillBore.Dive(way: TWay, t: number, dt: number): (number, CFrame, number, boolean)
	clock += dt
	local spec, foot = way.Spec, way.Foot
	if way.Beat < 5 then
		way.Beat = 5
		boreFx.Start(foot)
		way.Owner.Cue(spec.Cues.Out, foot)
	end
	local power = math.clamp(t / spec.SpinUp, 0, 1) ^ 2
	if not way.HasDived and t >= spec.SpinUp then
		way.HasDived = true
		boreFx.Bite(way.Skid, foot, way.FloorColor, Vector3.zAxis, true)
		blow(way, "Dive", foot)
	end
	local sunk, isUnder, isOut = drillBore.SunkAt(spec, t, boreFx.DeepAt(foot))
	if isUnder then
		if not way.IsUnder then
			way.IsUnder = true
			drillBore.Shut(way)
			blow(way, "Under", foot)
		end
		return sunk, CFrame.identity, power, isOut
	end
	boreFx.Grind(way.Skid, foot, foot.Y - 1, foot.Y - sunk + spec.Hull, nil, power, nil, way.FloorColor)
	rumble(way, foot, power)
	return sunk, shudder(way, power), power, false
end

-- What stood in its hole is gone down it: a last gush, and the hole left open a while (a wreck sunk in it too).
function drillBore.Shut(way: TWay)
	boreFx.Quiet(way.Bit)
	boreFx.Quiet(way.Skid)
	boreFx.Close(way.Foot, way.Spec.Radius, way.FloorColor)
end

function drillBore.Free(way: TWay)
	boreFx.FreeRunner(way.Bit)
	boreFx.FreeRunner(way.Skid)
end

-- Once a frame, whether one is on the map or not: the holes they left are still cooling and filling.
function drillBore.Step()
	if not isUsed then return end
	boreFx.Step(TimeCore.TimeScale)
end

return drillBore
