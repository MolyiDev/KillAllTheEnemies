-- Corpse Lance as it is seen (lichFx's kit, the spikes of Assets/models/Abilities/BoneSpike in their five looks): a
-- row of soul pixels from the Lich to each place a body died, the floor cracking open there and a spike of bone
-- driven up out of it one after another to hang over the crowd's heads, turning onto what it will hit and drawing
-- back, then the volley: each climbs and dives on a curve with its marrow's ribbon behind it, through its body and
-- into the floor at its feet with a snap of light and the floor broken round it, quivers, stands there, and sinks back
-- into the floor shedding bone.
-- Timed in the match's seconds from the cast (LichCore.LanceLeaves and the flight the server says), so a spike lands
-- on the frame its blow is dealt.
local lichFx = require(script.Parent.lichFx)
local lichRigs = require(script.Parent.lichRigs)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)

local corpseLanceFx = {}

-- Where body `id` stands as this client draws it (its ground frame) and its aim shape (chest height, height, half
-- width), set by whoever knows the place's bodies; nil for one it does not draw.
corpseLanceFx.BodyFrame = nil :: ((id: number) -> CFrame?)?
corpseLanceFx.BodyShape = nil :: ((id: number) -> vector?)?
-- Called as a spike bursts out (where), leaves (its place in the volley and the volley's size) and lands (where, the
-- unit way it flew, and whether it went into a body).
corpseLanceFx.OnBurst = nil :: ((casterId: number, at: Vector3) -> ())?
corpseLanceFx.OnLeft = nil :: ((casterId: number, at: Vector3, index: number, count: number) -> ())?
corpseLanceFx.OnLanded = nil :: ((casterId: number, at: Vector3, way: Vector3, isBody: boolean) -> ())?
-- Called as a spike is fired from a pile of bones (the pile's id).
corpseLanceFx.OnPileSpent = nil :: ((pileId: number) -> ())?

local UP = Vector3.yAxis
local LanceTune = LichCore.Lance

local Tune = table.freeze({
	BURST = {
		Core = NumberRange.new(1, 1),
		Puffs = NumberRange.new(2, 3),
		Chips = NumberRange.new(4, 6),
		Bone = NumberRange.new(4, 7),
		Pixels = NumberRange.new(3, 4),
		Shade = NumberRange.new(1, 2),
		Pool = NumberRange.new(1, 1),
	},
	HIT = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(1, 2),
		Bars = NumberRange.new(4, 6),
		Sparks = NumberRange.new(6, 9),
		Bone = NumberRange.new(4, 6),
		Pixels = NumberRange.new(3, 5),
		Shade = NumberRange.new(1, 2),
	},
	BREAK = { Bone = NumberRange.new(5, 8), Motes = NumberRange.new(4, 6), Puffs = NumberRange.new(1, 2) },
	IMPALE = {
		Core = NumberRange.new(1, 1),
		Puffs = NumberRange.new(3, 5),
		Chips = NumberRange.new(5, 8),
		Shade = NumberRange.new(4, 6),
		Pool = NumberRange.new(1, 1),
	},
	-- How many times the model a spike is drawn.
	SIZE = 1.15,
	-- The spikes burst out over the first OUT_SHARE of the wait before the first flies, the nearest first; the floor
	-- cracks open in a crater HOLE studs round where each comes up, of rock ROCK the size a crater's is (the first
	-- HOLES_MOST of a volley; the rest HOLE_ROCKS chunks round it: a volley of piles is two dozen), the
	-- spike driven up through it over UP_SECONDS (past where it hangs and back: OVERSHOOT), its butt HOVER studs over
	-- the floor (over a crowd's heads), leaning LEAN radians any way.
	OUT_SHARE = 0.6,
	UP_SECONDS = 0.22,
	OVERSHOOT = 1.6,
	HOVER = 5.5,
	LEAN = 0.35,
	HOLE = 2.2,
	ROCK = 0.3,
	HOLE_ROCKS = 3,
	HOLE_HOLD = 1.3,
	HOLES_MOST = 8,
	-- Hanging, it turns onto its body at TURN a second and bobs BOB studs; over the last DRAW seconds before it flies it
	-- draws back DRAW_BACK studs along its own length.
	TURN = 9,
	BOB = 0.18,
	DRAW = 0.09,
	DRAW_BACK = 1.3,
	-- Its flight is a curve that climbs CLIMB of its flat way over the higher end (CLIMB_LEAST to CLIMB_MOST studs),
	-- its top TOP of the way along, so it comes down steep on its body's feet; started slow and ended fast (EASE: the
	-- share of the way is the share of the time to this power).
	CLIMB = 0.3,
	CLIMB_LEAST = 3,
	CLIMB_MOST = 11,
	TOP = 0.62,
	EASE = 1.8,
	LEAVE_BLEND = 0.25,
	-- Landed, its point is SUNK of its length into the floor; it quivers QUIVER radians at QUIVER_HZ dying over
	-- QUIVER_SECONDS, stands STUCK seconds, then sinks back into the floor over CRUMBLE seconds shedding CHIPS chips of
	-- bone. Where it lands the floor breaks in a crater CRATER studs round (the first CRATERS_MOST of a volley; the
	-- rest CRATER_ROCKS chunks round it), BRICKS thrown.
	SUNK = 0.35,
	QUIVER = 0.12,
	QUIVER_HZ = 19,
	QUIVER_SECONDS = 0.35,
	STUCK = 1.1,
	CRUMBLE = 0.5,
	CHIPS = 4,
	CRATER = 2.8,
	CRATER_ROCKS = 4,
	CRATERS_MOST = 10,
	BRICKS = 3,
	-- The call: CALL_DOTS soul pixels hung between the Lich and each place as its spike bursts out.
	CALL = { Dot = NumberRange.new(1, 1) },
	CALL_DOTS = 5,
	-- Its shards fly off as it bursts out, for SHARD_SECONDS.
	SHARD_SECONDS = 0.5,
	SHARD_SPEED = NumberRange.new(10, 22),
	GRAVITY = 70,
	-- A spike's light as it goes in, of a full blow's.
	HIT_LIGHT = 0.4,
})

type TSpike = {
	CasterId: number,
	Index: number,
	Count: number,
	Look: any,
	Part: BasePart?,
	Model: Model?,
	Trail: Trail?,
	From: Vector3,
	TargetId: number,
	End: Vector3,
	-- Seconds after the cast it bursts out, flies and lands.
	OutAt: number,
	LeavesAt: number,
	LandsAt: number,
	-- The way its point looks, where its butt is, and the place it left from.
	Way: Vector3,
	At: Vector3,
	Left: Vector3,
	Lean: Vector3,
	-- The way it pointed as it left.
	HungWay: Vector3,
	IsOut: boolean,
	HasLeft: boolean,
	HasLanded: boolean,
	IsBody: boolean,
	-- Landed: when, its point's floor spot and the way it went in; it starts to sink at GoneAt.
	LandedAt: number,
	Floor: Vector3,
	GoneAt: number,
	IsCrumbling: boolean,
	Seed: number,
}

type TVolley = { Age: number, Spikes: { TSpike } }
type TShard = { Part: BasePart, Velocity: Vector3, Spin: CFrame, Age: number }

local volleys: { TVolley } = {}
local shards: { TShard } = {}
local random = Random.new()

-- 0 to 1 past 1 and back: `overshoot` is how hard.
local function backOut(share: number, overshoot: number): number
	local t = share - 1
	return 1 + (overshoot + 1) * t * t * t + overshoot * t * t
end

-- The look dealt to a spike: by where it bursts out, so every client deals the same.
local function lookAt(at: Vector3): any
	local looks = lichRigs.Spikes
	return looks[(math.floor(math.abs(at.X) * 7 + math.abs(at.Z) * 13) % #looks) + 1]
end

-- The frame of a spike's part whose butt is at `butt` and whose point looks along `way`.
local function frameOf(spike: TSpike, butt: Vector3, way: Vector3): CFrame
	local side = if math.abs(way.Y) < 0.95 then way:Cross(UP).Unit else Vector3.xAxis
	local model = CFrame.fromMatrix(butt, side, way)
	local part = spike.Part
	local origin = if part then part:FindFirstChild("Butt") else nil
	local offset = if origin and origin:IsA("Attachment") then origin.Position else Vector3.zero
	return model * CFrame.new(-offset)
end

-- Where a spike flies at now: its body's feet (it goes through the body into the floor there), or where the server
-- said it lands; and how high that body's chest is (0 with none).
local function targetOf(spike: TSpike): (Vector3, boolean, number)
	local frame, shape = corpseLanceFx.BodyFrame, corpseLanceFx.BodyShape
	local ground = if frame and spike.TargetId ~= 0 then frame(spike.TargetId) else nil
	local aim = if shape and ground then shape(spike.TargetId) else nil
	if ground and aim then return ground.Position, true, aim.x end
	return spike.End, false, 0
end

-- The floor broken round `at`: `count` of its narrowest chunks stood up `radius` out, leaning off it, for `hold`.
local function broken(at: Vector3, count: number, radius: number, hold: number)
	local turn = random:NextNumber(0, 2 * math.pi)
	for index = 1, count do
		local angle = turn + index / count * 2 * math.pi + random:NextNumber(-0.3, 0.3)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		lichFx.PushSlab(at + out * radius, (UP * 0.7 - out).Unit, 0, random:NextNumber(0, 0.04), hold)
	end
end

local function burstOut(spike: TSpike, casterAt: Vector3?)
	spike.IsOut = true
	local source = lichFx.Model(spike.Look.Name, "BoneSpike")
	local model = if source and source:IsA("Model") then source:Clone() else nil
	local part = if model then model:FindFirstChild("Spike") else nil
	if model and part and part:IsA("BasePart") then
		for _, piece in model:GetChildren() do
			if not piece:IsA("BasePart") then continue end
			piece.Anchored = true
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
			piece.CastShadow = false
			piece.Size *= Tune.SIZE
			if piece == part then continue end
			-- A shard flies off as the spike comes up.
			local out =
				Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.4, 1.4), random:NextNumber(-1, 1)).Unit
			piece.CFrame = CFrame.new(spike.From + UP * 0.8) * CFrame.Angles(random:NextNumber(0, 6), 0, 0)
			shards[#shards + 1] = {
				Part = piece,
				Velocity = out * random:NextNumber(Tune.SHARD_SPEED.Min, Tune.SHARD_SPEED.Max),
				Spin = CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(-0.3, 0.3), 0),
				Age = 0,
			}
		end
		for _, attachment in part:GetChildren() do
			if attachment:IsA("Attachment") then
				attachment.Position *= Tune.SIZE
			end
		end
		spike.Model = model
		spike.Part = part
		local glow = part:FindFirstChild("Glow")
		local from = if glow and glow:IsA("Attachment") then glow.Position else Vector3.zero
		spike.Trail = lichFx.Ribbon("SpikeTrail", part, from - Vector3.xAxis * 0.35, from + Vector3.xAxis * 0.35)
		model.Parent = lichFx.Folder()
	end

	lichFx.Burst("SpikeBurst", Tune.BURST, spike.From, UP)
	lichFx.Print(spike.From, Tune.HOLE * 1.4)
	if spike.Index <= Tune.HOLES_MOST then
		lichFx.Crater(spike.From, Tune.HOLE, Tune.ROCK, Tune.HOLE_HOLD)
	else
		broken(spike.From, Tune.HOLE_ROCKS, Tune.HOLE * 0.6, Tune.HOLE_HOLD)
	end
	lichFx.Bricks(spike.From, 2)
	if casterAt then
		-- The call runs from the Lich to the place as a row of soul pixels that pop: never a line.
		local hang = spike.From + UP * Tune.HOVER
		for dot = 1, Tune.CALL_DOTS do
			lichFx.Burst("Call", Tune.CALL, casterAt:Lerp(hang, dot / (Tune.CALL_DOTS + 1)), UP)
		end
	end
	local onBurst = corpseLanceFx.OnBurst
	if onBurst then onBurst(spike.CasterId, spike.From) end
end

-- It starts to sink back into the floor, shedding bone.
local function crumble(spike: TSpike)
	spike.IsCrumbling = true
	local part = spike.Part
	local at = if part then part.Position else spike.At
	lichFx.Burst("SpikeBreak", Tune.BREAK, at, UP)
	lichFx.Bones(at, Tune.CHIPS, nil, nil, 0.4)
end

local function release(spike: TSpike)
	if spike.Model then spike.Model:Destroy() end
	spike.Model, spike.Part, spike.Trail = nil, nil, nil
end

-- A volley from Lich `casterId` (standing at `casterAt`, nil when this client does not draw them): spike `index`
-- bursts out at `froms[index]`, flies at body `targets[index]` (0: none) for `seconds[index]` and lands at
-- `ends[index]` if that body is not drawn; fired from pile `piles[index]` (0: a body's own spot).
function corpseLanceFx.Volley(
	casterId: number,
	casterAt: Vector3?,
	froms: { Vector3 },
	targets: { number },
	piles: { number },
	seconds: { number },
	ends: { Vector3 }
)
	local count = #froms
	local spikes = table.create(count)
	local outOver = LanceTune.RISE * Tune.OUT_SHARE
	for index, from in froms do
		local floor = lichFx.Floor(from)
		local leaves = LichCore.LanceLeaves(index)
		local lean = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * Tune.LEAN
		spikes[index] = {
			CasterId = casterId,
			Index = index,
			Count = count,
			Look = lookAt(from),
			Part = nil,
			Model = nil,
			Trail = nil,
			From = floor,
			TargetId = targets[index] or 0,
			End = ends[index] or floor,
			OutAt = outOver * (index - 1) / math.max(count, 1),
			LeavesAt = leaves,
			LandsAt = leaves + (seconds[index] or LanceTune.FLIGHT_LEAST),
			Way = (UP + lean).Unit,
			At = floor,
			Left = floor,
			Lean = lean,
			HungWay = UP,
			IsOut = false,
			HasLeft = false,
			HasLanded = false,
			IsBody = false,
			LandedAt = math.huge,
			Floor = floor,
			GoneAt = math.huge,
			IsCrumbling = false,
			Seed = random:NextNumber(0, 10),
		}
		local pile = piles[index] or 0
		local onPileSpent = corpseLanceFx.OnPileSpent
		if pile ~= 0 and onPileSpent then onPileSpent(pile) end
	end
	volleys[#volleys + 1] = { Age = 0, Spikes = spikes }
	-- The first is out the frame it is called.
	if spikes[1] then burstOut(spikes[1], casterAt) end
	return spikes
end

-- The curve a spike flies on from its point at `from` to `to` (its body's feet, or the floor): through a top over
-- the higher end, TOP of the way along. Where its point is `t` of the way, and the way it is going there.
local function flight(from: Vector3, to: Vector3, t: number): (Vector3, Vector3)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
	local climb = math.clamp(flat * Tune.CLIMB, Tune.CLIMB_LEAST, Tune.CLIMB_MOST)
	local top = from:Lerp(to, Tune.TOP)
	local over = Vector3.new(top.X, math.max(from.Y, to.Y) + climb, top.Z)
	local u = 1 - t
	local point = from * (u * u) + over * (2 * u * t) + to * (t * t)
	local going = (over - from) * (2 * u) + (to - over) * (2 * t)
	return point, if going.Magnitude > 1e-3 then going.Unit else -UP
end

-- One spike `age` seconds after its cast. False once it is gone.
local function stepSpike(spike: TSpike, age: number, dt: number, casterAt: Vector3?): boolean
	if age < spike.OutAt then return true end
	if not spike.IsOut then burstOut(spike, casterAt) end
	local part = spike.Part
	local length = spike.Look.Point.Y * Tune.SIZE

	if spike.HasLanded then
		-- Stuck in the floor: a quiver dying away, then sinking back into it along its own length.
		if age >= spike.GoneAt and not spike.IsCrumbling then crumble(spike) end
		local sinking = if spike.IsCrumbling then (age - spike.GoneAt) / Tune.CRUMBLE else 0
		if sinking >= 1 then
			release(spike)
			return false
		end
		local since = age - spike.LandedAt
		local quiver = Tune.QUIVER
			* math.exp(-since / Tune.QUIVER_SECONDS * 3)
			* math.sin(since * Tune.QUIVER_HZ * 2 * math.pi)
		local side = if math.abs(spike.Way.Y) < 0.95 then spike.Way:Cross(UP).Unit else Vector3.xAxis
		local way = (CFrame.fromAxisAngle(side, quiver) * spike.Way).Unit
		-- The point stays where it went in; the butt swings about it.
		local point = spike.Floor + spike.Way * (length * Tune.SUNK)
		spike.At = point - way * length + spike.Way * (length * sinking * sinking)
		if part then part.CFrame = frameOf(spike, spike.At, way) end
		return true
	end

	local target, isBody, chest = targetOf(spike)
	if age < spike.LeavesAt then
		-- Driven up out of the floor, then hanging over the heads: turned onto its body, bobbing, drawn back just
		-- before it goes.
		local up = math.clamp((age - spike.OutAt) / Tune.UP_SECONDS, 0, 1)
		local height = Tune.HOVER * backOut(up, Tune.OVERSHOOT) - length * (1 - up)
		local hang = spike.From + UP * (height + math.sin(age * 9 + spike.Seed) * Tune.BOB)
		-- Turned onto the way its flight will leave (up toward the curve's top, never at the body itself), so it
		-- goes on as it was pointing and never turns in the frame it leaves.
		local _, want = flight(hang + spike.Way * length, target, 0)
		-- Its lean eases off as it turns, so it comes up crooked and ends true; it comes up point first.
		local blend = 1 - math.exp(-Tune.TURN * dt * up * up)
		spike.Way = spike.Way:Lerp(want, blend).Unit
		local back = math.clamp((age - (spike.LeavesAt - Tune.DRAW)) / Tune.DRAW, 0, 1)
		spike.At = hang - spike.Way * (Tune.DRAW_BACK * back * back)
		spike.Left = spike.At + spike.Way * length
		if part then part.CFrame = frameOf(spike, spike.At, spike.Way) end
		return true
	end

	if not spike.HasLeft then
		spike.HasLeft = true
		spike.HungWay = spike.Way
		if spike.Trail then spike.Trail.Enabled = true end
		local onLeft = corpseLanceFx.OnLeft
		if onLeft then onLeft(spike.CasterId, spike.At, spike.Index, spike.Count) end
	end

	-- The flight: its point is what arrives, on the curve from where it hung to its body's feet and through them.
	local share = math.clamp((age - spike.LeavesAt) / math.max(spike.LandsAt - spike.LeavesAt, 1e-3), 0, 1)
	local point, curveWay = flight(spike.Left, target, share ^ Tune.EASE)
	-- From the way it hung onto the curve's over the first LEAVE_BLEND of the flight: never a turn in one frame.
	local settle = math.clamp(share / Tune.LEAVE_BLEND, 0, 1)
	local way = spike.HungWay:Lerp(curveWay, settle * settle * (3 - 2 * settle)).Unit
	spike.Way = way
	spike.At = point - way * length
	if share >= 1 then
		spike.HasLanded = true
		spike.IsBody = isBody
		spike.LandedAt = age
		spike.GoneAt = age + Tune.STUCK
		spike.Floor = target
		if spike.Trail then spike.Trail.Enabled = false end
		-- Through its body (its light at the chest), and into the floor, which breaks round it.
		if isBody then lichFx.Burst("SpikeHit", Tune.HIT, target + UP * chest, way) end
		lichFx.Burst("SpikeImpale", Tune.IMPALE, target, UP)
		lichFx.Flash(target + UP * chest, Tune.HIT_LIGHT, lichFx.SOUL, 0.18)
		lichFx.Print(target, Tune.CRATER * 1.5)
		if spike.Index <= Tune.CRATERS_MOST then
			lichFx.Crater(target, Tune.CRATER, Tune.ROCK, Tune.STUCK + Tune.CRUMBLE)
		else
			broken(target, Tune.CRATER_ROCKS, Tune.CRATER * 0.6, Tune.STUCK + Tune.CRUMBLE)
		end
		local flat = Vector3.new(way.X, 0, way.Z)
		lichFx.Bricks(target, Tune.BRICKS, if flat.Magnitude > 0.05 then flat.Unit else nil, 70)
		local onLanded = corpseLanceFx.OnLanded
		if onLanded then onLanded(spike.CasterId, target + UP * chest, way, isBody) end
		return stepSpike(spike, age, 0, casterAt)
	end
	if part then part.CFrame = frameOf(spike, spike.At, way) end
	return true
end

-- `dt`: the match's seconds since the last frame. `casterAtOf`: where a Lich's chest is now, nil when not drawn.
function corpseLanceFx.Step(dt: number, timeScale: number, casterAtOf: (casterId: number) -> Vector3?)
	for index = #volleys, 1, -1 do
		local volley = volleys[index]
		volley.Age += dt
		local spikes = volley.Spikes
		local casterAt = if spikes[1] then casterAtOf(spikes[1].CasterId) else nil
		for at = #spikes, 1, -1 do
			if stepSpike(spikes[at], volley.Age, dt, casterAt) then continue end
			spikes[at] = spikes[#spikes]
			spikes[#spikes] = nil
		end
		if #spikes > 0 then continue end
		volleys[index] = volleys[#volleys]
		volleys[#volleys] = nil
	end

	for index = #shards, 1, -1 do
		local shard = shards[index]
		shard.Age += dt
		if shard.Age >= Tune.SHARD_SECONDS then
			shard.Part:Destroy()
			shards[index] = shards[#shards]
			shards[#shards] = nil
			continue
		end
		shard.Velocity -= UP * (Tune.GRAVITY * dt)
		shard.Part.CFrame = (shard.Part.CFrame + shard.Velocity * dt) * shard.Spin
	end

	lichFx.Step(timeScale)
end

-- Every spike goes with nothing drawn: a new run.
function corpseLanceFx.Clear()
	for _, volley in volleys do
		for _, spike in volley.Spikes do
			if spike.Model then spike.Model:Destroy() end
		end
	end
	table.clear(volleys)
end

return corpseLanceFx
