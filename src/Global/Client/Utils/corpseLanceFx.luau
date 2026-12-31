-- Corpse Lance as it is seen (lichFx's kit, the spikes of Assets/models/Abilities/BoneSpike in their five looks): a
-- row of soul pixels from the Lich to each place a body died, the floor cracking open there and a spike of bone
-- driven up out of it one after another to hang over the crowd's heads, turning onto what it will hit and drawing
-- back, then the volley: each climbs and dives on a curve with its marrow's ribbon behind it, through its body and
-- into the floor at its feet with a snap of light and the floor broken round it, quivers, stands there, and sinks back
-- into the floor shedding bone. Before the volley, every cast's ring: a burst under the Lich, cracks of glowing squares
-- and rings of spikes of light rolling out, and a lance of bone up through each body it spears.
-- Timed in the match's seconds from the cast (LichCore.LanceLeaves and the flight the server says), so a spike lands
-- on the frame its blow is dealt.
local lichFx = require(script.Parent.lichFx)
local motorParts = require(script.Parent.motorParts)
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
-- Called as the ring bursts out round its Lich (the floor under them, its reach) and as its spike bursts up under a
-- body (where, the flat unit way out from the Lich, its place in the ring).
corpseLanceFx.OnRing = nil :: ((casterId: number, at: Vector3, reach: number) -> ())?
corpseLanceFx.OnSpear = nil :: ((casterId: number, at: Vector3, out: Vector3, index: number) -> ())?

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
	-- Rock (a crater, or chunks) is laid only ROCK_APART studs from what was laid in the last ROCK_KEEP seconds: a cast's
	-- craters, a crater a spike, heaped one on another (the user's, 2026-12-17: "the debris rocks stack a lot").
	ROCK_APART = 5,
	ROCK_KEEP = 1.6,
	-- The ring (LichCore.Lance.RING_*: what is dealt). Under the Lich as it bursts: the floor's burst at STOMP_SIZE
	-- (dust, chips, a pool; never the palm's slam, whose rays were a white sheet over its caster's view, and no crater,
	-- or its caster stands in a heap), a light, and the square shock out to the reach. CRACKS rows of glowing squares
	-- CRACK_WIDE across run out to the reach in CRACK_PIECES bent pieces, each square laid as the ring passes it.
	STOMP_SIZE = 1.5,
	STOMP_LIGHT = 0.5,
	CRACKS = 5,
	CRACK_PIECES = 3,
	CRACK_BEND = 0.32,
	CRACK_WIDE = 0.9,
	CRACK_FROM = 1.6,
	-- The wave: rings of small spikes of the Lich's light rolling out with it (where, of the reach; one every WAVE_EVERY
	-- studs round; how tall), each down again as the next comes up, leaning WAVE_LEAN out; every WAVE_SOUL-th of the
	-- soul's blue, the rest violet (the Corpse Lance picture's light round its lances).
	WAVE = { { 0.22, 3.4 }, { 0.44, 3.1 }, { 0.66, 2.7 }, { 0.88, 2.2 } },
	WAVE_EVERY = 2.6,
	WAVE_LEAN = 34,
	WAVE_HOLD = 0.12,
	WAVE_SINK = 0.2,
	WAVE_SOUL = 3,
	-- Under each body speared: a lance of bone SPEAR_TALL studs up through it, leaning SPEAR_LEAN out, and SPEAR_SIDE
	-- spikes of light (violet, then soul) beside it (SIDE_TALL of it, SIDE_OUT studs off, leaning SIDE_LEAN), standing
	-- SPEAR_HOLD and drawn back over SPEAR_SINK; a crater for the first SPEAR_CRATERS of a ring (the rest a few chunks),
	-- the light for SPEAR_LIGHTS.
	SPEAR_TALL = NumberRange.new(7, 9.5),
	SPEAR_LEAN = 12,
	SPEAR_SIDE = 2,
	SIDE_TALL = 0.42,
	SIDE_OUT = 1.1,
	SIDE_LEAN = 40,
	SPEAR_HOLD = 0.5,
	SPEAR_SINK = 0.3,
	SPEAR_CRATER = 2.4,
	SPEAR_CRATERS = 8,
	SPEAR_LIGHTS = 3,
	SPEAR_BONES = 4,
	-- A spike between the camera and the Lich stands in the lens (the player's camera is a dozen studs straight back):
	-- one whose way out faces the camera is cut by up to CAMERA_CUT of its height, the camera within the reach and
	-- CAMERA_NEAR studs more.
	CAMERA_CUT = 0.6,
	CAMERA_NEAR = 18,
	STOMP_BURST = {
		Core = NumberRange.new(1, 1),
		Puffs = NumberRange.new(5, 7),
		Chips = NumberRange.new(8, 11),
		Shade = NumberRange.new(3, 4),
		Pool = NumberRange.new(1, 1),
	},
	SPEAR_BURST = {
		Core = NumberRange.new(1, 1),
		Puffs = NumberRange.new(3, 4),
		Chips = NumberRange.new(6, 9),
		Bone = NumberRange.new(5, 8),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
		Pool = NumberRange.new(1, 1),
	},
	-- Through the body: the first SPEAR_LIGHTS of a ring with its light and bars, the rest without (ten at once by the
	-- camera were a white sheet).
	SPEAR_HIT = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(2, 3),
		Sparks = NumberRange.new(6, 8),
		Bone = NumberRange.new(4, 6),
		Pixels = NumberRange.new(4, 6),
	},
	SPEAR_HIT_LATE = {
		Sparks = NumberRange.new(4, 6),
		Bone = NumberRange.new(4, 6),
		Pixels = NumberRange.new(3, 5),
	},
})

-- A lance's model as it is drawn, kept for the next one of its look: its spike, the pieces that fly off as it bursts out, and
-- its trail.
type TLance = { Name: string, Model: Model, Part: BasePart, Pieces: { BasePart }, Trail: Trail?, IsSpare: boolean }

type TSpike = {
	CasterId: number,
	Index: number,
	Count: number,
	Look: any,
	Part: BasePart?,
	Lance: TLance?,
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
-- A ring's spike to burst up under body `TargetId`, `Delay` seconds after its cast.
type TSpear = { TargetId: number, Delay: number }
-- A ring: its spears in the order they burst (Count of them out), whether the burst under its Lich (Reach out) is out.
type TRing = {
	Age: number,
	CasterId: number,
	At: Vector3,
	Reach: number,
	Spears: { TSpear },
	Count: number,
	IsBurst: boolean,
}
type TShard = { Lance: TLance, Part: BasePart, Velocity: Vector3, Spin: CFrame, Age: number }

local volleys: { TVolley } = {}
local rings: { TRing } = {}
-- The rock laid lately: where, and the os.clock it no longer counts.
local rocks: { { At: Vector3, Until: number } } = {}
local shards: { TShard } = {}
-- Lances waiting for their next cast, by look.
local spareLances: { [string]: { TLance } } = {}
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

-- Whether rock may be laid at `at` (ROCK_APART from what was laid lately); if so, it counts from now.
local function hasRoom(at: Vector3): boolean
	local now = os.clock()
	for index = #rocks, 1, -1 do
		local rock = rocks[index]
		if now >= rock.Until then
			rocks[index] = rocks[#rocks]
			rocks[#rocks] = nil
		elseif (rock.At - at).Magnitude < Tune.ROCK_APART then
			return false
		end
	end
	rocks[#rocks + 1] = { At = at, Until = now + Tune.ROCK_KEEP }
	return true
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

local function newLance(name: string): TLance?
	local source = lichFx.Model(name, "BoneSpike")
	local model = if source and source:IsA("Model") then source:Clone() else nil
	local part = if model then model:FindFirstChild("Spike") else nil
	if not model or not part or not part:IsA("BasePart") then return nil end
	local pieces = {}
	for _, piece in model:GetChildren() do
		if not piece:IsA("BasePart") then continue end
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanQuery = false
		piece.CanTouch = false
		piece.CastShadow = false
		piece.Size *= Tune.SIZE
		if piece ~= part then pieces[#pieces + 1] = piece end
	end
	for _, attachment in part:GetChildren() do
		if attachment:IsA("Attachment") then
			attachment.Position *= Tune.SIZE
		end
	end
	local glow = part:FindFirstChild("Glow")
	local from = if glow and glow:IsA("Attachment") then glow.Position else Vector3.zero
	local trail = lichFx.Ribbon("SpikeTrail", part, from - Vector3.xAxis * 0.35, from + Vector3.xAxis * 0.35)
	return { Name = name, Model = model, Part = part, Pieces = pieces, Trail = trail, IsSpare = false }
end

-- A lance of look `name`, one that has been thrown before when there is one; nil while the kit lacks it.
local function takeLance(name: string): TLance?
	local spares = spareLances[name]
	local lance = if spares then table.remove(spares) else nil
	-- One whose place is gone (a show's) went with it.
	while lance and not lance.Model.Parent do
		lance = table.remove(spares :: { TLance })
	end
	lance = lance or newLance(name)
	if not lance then return nil end
	lance.IsSpare = false
	if lance.Trail then lance.Trail:Clear() end
	local folder = lichFx.Folder()
	if lance.Model.Parent ~= folder then lance.Model.Parent = folder end
	return lance
end

-- `lance` out of sight, for the next cast.
local function putLance(lance: TLance)
	lance.IsSpare = true
	if lance.Trail then lance.Trail.Enabled = false end
	lance.Part.CFrame = motorParts.PARK
	for _, piece in lance.Pieces do
		piece.CFrame = motorParts.PARK
	end
	local spares = spareLances[lance.Name] or {}
	spareLances[lance.Name] = spares
	spares[#spares + 1] = lance
end

local function burstOut(spike: TSpike, casterAt: Vector3?)
	spike.IsOut = true
	local lance = takeLance(spike.Look.Name)
	if lance then
		spike.Lance, spike.Part, spike.Trail = lance, lance.Part, lance.Trail
		for _, piece in lance.Pieces do
			-- A shard flies off as the spike comes up.
			local out =
				Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.4, 1.4), random:NextNumber(-1, 1)).Unit
			piece.CFrame = CFrame.new(spike.From + UP * 0.8) * CFrame.Angles(random:NextNumber(0, 6), 0, 0)
			shards[#shards + 1] = {
				Lance = lance,
				Part = piece,
				Velocity = out * random:NextNumber(Tune.SHARD_SPEED.Min, Tune.SHARD_SPEED.Max),
				Spin = CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(-0.3, 0.3), 0),
				Age = 0,
			}
		end
	end

	lichFx.Burst("SpikeBurst", Tune.BURST, spike.From, UP)
	lichFx.Print(spike.From, Tune.HOLE * 1.4)
	local isRoom = hasRoom(spike.From)
	if isRoom and spike.Index <= Tune.HOLES_MOST then
		lichFx.Crater(spike.From, Tune.HOLE, Tune.ROCK, Tune.HOLE_HOLD)
	elseif isRoom then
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
	if spike.Lance then putLance(spike.Lance) end
	spike.Lance, spike.Part, spike.Trail = nil, nil, nil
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
			Lance = nil,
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

-- How much of its height a ring's spike on the flat unit way `out` from `middle` keeps: less facing a camera near.
local function cameraCut(middle: Vector3, reach: number, out: Vector3): number
	local toEye = (lichFx.Eye() - middle) * Vector3.new(1, 0, 1)
	local far = toEye.Magnitude
	if far > reach + Tune.CAMERA_NEAR or far < 0.5 then return 1 end
	local facing = math.max(out:Dot(toEye / far), 0)
	return 1 - Tune.CAMERA_CUT * facing * facing
end

-- The ring of Lich `casterId` round the floor `at` under them, out to `reach`: a spike bursting up under each of
-- `targets` (bodies' ids) `delays[index]` seconds after the cast (LichCore.RingDelay: when it is dealt). The wave of
-- spikes, the cracks and the blow under the Lich are laid at once, on the same clock.
function corpseLanceFx.Ring(casterId: number, at: Vector3, reach: number, targets: { number }, delays: { number })
	local floor = lichFx.Floor(at)
	local spears = table.create(#targets)
	for index, id in targets do
		spears[index] = { TargetId = id, Delay = delays[index] or LanceTune.RING_AT }
	end
	table.sort(spears, function(a, b)
		return a.Delay < b.Delay
	end)
	rings[#rings + 1] =
		{ Age = 0, CasterId = casterId, At = floor, Reach = reach, Spears = spears, Count = 0, IsBurst = false }

	if not lichFx.IsNear(floor) then return end
	-- The cracks: rows of glowing squares running out to the reach, each laid as the ring passes it.
	local turn = random:NextNumber(0, 2 * math.pi)
	for index = 1, Tune.CRACKS do
		local angle = turn + (index + random:NextNumber(-0.25, 0.25)) / Tune.CRACKS * 2 * math.pi
		local out = Tune.CRACK_FROM
		local last = floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out
		for piece = 1, Tune.CRACK_PIECES do
			local inner = out
			angle += random:NextNumber(-Tune.CRACK_BEND, Tune.CRACK_BEND)
			out = Tune.CRACK_FROM + (reach - Tune.CRACK_FROM) * piece / Tune.CRACK_PIECES
			local point = lichFx.Floor(floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out)
			local wide = Tune.CRACK_WIDE * (1 - 0.35 * (piece - 1) / Tune.CRACK_PIECES)
			lichFx.Prints(last, point, wide, LichCore.RingDelay(inner), LichCore.RingDelay(out))
			last = point
		end
	end

	-- The wave: rings of spikes of light rolling out, each down as the next comes up.
	local standing = lichFx.SpikeShare()
	for ring, spec in Tune.WAVE do
		local out = spec[1] * reach
		local count = math.max(math.round(2 * math.pi * out / Tune.WAVE_EVERY * standing), 4)
		local start = turn + ring * 0.7
		for index = 1, count do
			local angle = start + (index + random:NextNumber(-0.2, 0.2)) / count * 2 * math.pi
			local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
			lichFx.Spike(
				if index % Tune.WAVE_SOUL == 0 then "Soul" else "Violet",
				lichFx.Floor(floor + way * (out + random:NextNumber(-0.5, 0.5))),
				way,
				Tune.WAVE_LEAN + random:NextNumber(-6, 6),
				spec[2]
					* (if index % 2 == 0 then 1 else 0.7)
					* random:NextNumber(0.9, 1.1)
					* cameraCut(floor, reach, way),
				LichCore.RingDelay(out),
				Tune.WAVE_HOLD + random:NextNumber(0, 0.06),
				Tune.WAVE_SINK
			)
		end
	end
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
		local isRoom = hasRoom(target)
		if isRoom and spike.Index <= Tune.CRATERS_MOST then
			lichFx.Crater(target, Tune.CRATER, Tune.ROCK, Tune.STUCK + Tune.CRUMBLE)
		elseif isRoom then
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

-- The ring's spike bursting up under body `id` now, its `index`-th: one big spike up through the body leaning out from
-- the Lich, smaller ones beside it, the floor broken round it, bone thrown out.
local function spear(ring: TRing, id: number, index: number)
	local frame = corpseLanceFx.BodyFrame
	local ground = if frame then frame(id) else nil
	if not ground then return end
	local feet = lichFx.Floor(ground.Position)
	local away = (feet - ring.At) * Vector3.new(1, 0, 1)
	local out = if away.Magnitude > 0.2 then away.Unit else Vector3.xAxis
	local shape = corpseLanceFx.BodyShape
	local aim = if shape then shape(id) else nil
	local chest = if aim then aim.x else 2.5

	if lichFx.IsNear(feet) then
		local reach = (feet - ring.At).Magnitude + 1
		local cut = cameraCut(ring.At, reach, out)
		local tall = random:NextNumber(Tune.SPEAR_TALL.Min, Tune.SPEAR_TALL.Max) * cut
		lichFx.Spike(
			"Bone",
			feet,
			out,
			Tune.SPEAR_LEAN + random:NextNumber(-4, 4),
			tall,
			0,
			Tune.SPEAR_HOLD,
			Tune.SPEAR_SINK
		)
		local side = Vector3.new(-out.Z, 0, out.X)
		for one = 1, Tune.SPEAR_SIDE do
			local sign = if one % 2 == 0 then 1 else -1
			local lean = (side * sign + out * 0.5).Unit
			lichFx.Spike(
				if one % 2 == 0 then "Soul" else "Violet",
				lichFx.Floor(feet + lean * Tune.SIDE_OUT),
				lean,
				Tune.SIDE_LEAN + random:NextNumber(-6, 6),
				tall * Tune.SIDE_TALL * random:NextNumber(0.85, 1.15),
				0.03 * one,
				Tune.SPEAR_HOLD * 0.8,
				Tune.SPEAR_SINK
			)
		end
		-- Never on the camera's side (it heaped in the lens), and only where no rock lies yet.
		local isRoom = cut > 0.8 and hasRoom(feet)
		if isRoom and index <= Tune.SPEAR_CRATERS then
			lichFx.Crater(feet, Tune.SPEAR_CRATER, Tune.ROCK, Tune.SPEAR_HOLD + Tune.SPEAR_SINK)
		elseif isRoom then
			broken(feet, Tune.HOLE_ROCKS, Tune.SPEAR_CRATER * 0.6, Tune.SPEAR_HOLD + Tune.SPEAR_SINK)
		end
		-- Bone and floor thrown out from the Lich, never at the camera: up and to the sides there.
		local throw = if cut > 0.8 then out else nil
		lichFx.Bones(feet + UP * 0.6, Tune.SPEAR_BONES, throw, 70, 0.8)
		if throw then lichFx.Bricks(feet, 2, throw, 70) end
	end
	lichFx.Burst("SpikeBurst", Tune.SPEAR_BURST, feet, UP)
	lichFx.Burst(
		"SpikeHit",
		if index <= Tune.SPEAR_LIGHTS then Tune.SPEAR_HIT else Tune.SPEAR_HIT_LATE,
		feet + UP * chest,
		(UP * 2 + out).Unit
	)
	lichFx.Print(feet, Tune.CRATER * 1.5)
	if index <= Tune.SPEAR_LIGHTS then lichFx.Flash(feet + UP * chest, Tune.HIT_LIGHT, lichFx.SOUL, 0.2) end
	local onSpear = corpseLanceFx.OnSpear
	if onSpear then onSpear(ring.CasterId, feet + UP * chest, out, index) end
end

-- The burst under the Lich as the ring breaks out: the floor's burst, its square, its light; the shock to the reach.
local function burst(ring: TRing)
	ring.IsBurst = true
	local at, reach = ring.At, ring.Reach
	lichFx.Burst("SpikeImpale", Tune.STOMP_BURST, at, UP, lichFx.Sized(Tune.STOMP_SIZE))
	lichFx.Shock(at, reach)
	lichFx.Flash(at, Tune.STOMP_LIGHT, lichFx.VIOLET, 0.32)
	local onRing = corpseLanceFx.OnRing
	if onRing then onRing(ring.CasterId, at, reach) end
end

-- One ring `dt` seconds on. False once all of it is out.
local function stepRing(ring: TRing, dt: number): boolean
	ring.Age += dt
	if not ring.IsBurst and ring.Age >= LanceTune.RING_AT then burst(ring) end
	local spears = ring.Spears
	while spears[ring.Count + 1] and ring.Age >= spears[ring.Count + 1].Delay do
		ring.Count += 1
		spear(ring, spears[ring.Count].TargetId, ring.Count)
	end
	return not ring.IsBurst or ring.Count < #spears
end

-- `dt`: the match's seconds since the last frame. `casterAtOf`: where a Lich's chest is now, nil when not drawn.
function corpseLanceFx.Step(dt: number, timeScale: number, casterAtOf: (casterId: number) -> Vector3?)
	for index = #rings, 1, -1 do
		if stepRing(rings[index], dt) then continue end
		rings[index] = rings[#rings]
		rings[#rings] = nil
	end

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
		if shard.Lance.IsSpare or shard.Age >= Tune.SHARD_SECONDS then
			shard.Part.CFrame = motorParts.PARK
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
			release(spike)
		end
	end
	table.clear(volleys)
	table.clear(rings)
	table.clear(rocks)
	table.clear(shards)
end

return corpseLanceFx
