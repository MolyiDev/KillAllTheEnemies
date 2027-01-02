-- What the shattered giant's body does while his loose hands work: they are his, so he drives them with a shoulder and his chest, looks where they are,
-- takes their blows through his stones and is hurt when one breaks. Laid over whatever clip he is in (each piece is a bone of its own on his Root), a
-- part for each hand by the clip that hand is in: the big gestures are keyed (shatteredGestures), where he looks and leans is where the hand truly is,
-- and every stone follows on a spring of its own, the chest first and the far ones last, so a gesture runs outward through him and he never moves as
-- one block.
local Players = game:GetService("Players")
local shatteredGestures = require(script.Parent.shatteredGestures)
local springStep = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.springStep)

local shatteredBody = {}

local ZERO = Vector3.zero
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- His middle, which he turns and spreads round, and his neck.
	MIDDLE = Vector3.new(0, 21, 1),
	NECK = Vector3.new(0, 27, 1),
	SKULL = Vector3.new(0.3, 32, 5),
	-- Where an arm of his begins.
	ARM = Vector3.new(15, 20, 0),
	-- The core goes this share of the way the rest of him does, and never further than this off its place: a shot at it is tested where it hangs.
	CORE_SHARE = 0.55,
	CORE_MOST = 4,
	-- In his own hands' grip, which hang it lower already.
	CORE_HELD = 2,
	-- How far he looks and turns round to a hand, degrees, and how far down his clips have him look already.
	LOOK_YAW = 52,
	LOOK_UP = -34,
	LOOK_DOWN = 17,
	LOOKS_DOWN = 12,
	TURN = 40,
	TURN_BOTH = 40,
	LOOK_OMEGA = 13,
	TURN_OMEGA = 9,
	-- The shock of a blow runs through him this fast, studs a second, and is this much less so far from where it began.
	SHOCK = 190,
	SHOCK_HALF = 34,
	SHOCK_SPIN = 0.075,
	-- He lets go of all of it in this long, as a scene has him.
	LETS_GO = 0.35,
	STILL = 0.004,
	-- Both hands at work add up in him, and never past these: the nearer, the less more does.
	MOST_PITCH = 9,
	MOST_YAW = 16,
	MOST_LEAN = 12,
	MOST_NOD = 12,
	MOST_SHIFT = 2.6,
	MOST_SPREAD = 0.24,
	-- His arms never go down into the floor: no lower than this are their middles.
	LOWEST = 10,
	-- A hand of his that comes this near a stone (between their middles) has it step aside.
	NEAR = 24,
	-- Room left between them: his stones are not round.
	ROOM = 1.3,
	-- His jaw no further than this as they come to lock.
	JAW_MOST = 1.5,
	-- Sending a hand off is a clip of his own (SendL, SendR; The Core has none), with that arm in it: for so long that arm's keys count this much.
	SENDS = 1.1,
	SENT = 0.4,
	-- One slower than this pushes it straight off, one as much faster passes and has it go to the side, not along before it (studs a second).
	PASSES_FROM = 15,
	PASSES = 40,
	-- The Core's stones have no side of their own: one this far out is that arm's.
	SIDE_FROM = 5,
	SIDE_TO = 15,
	OVER = 24,
	-- And they hang in a ring: turned as far as the other one's he would be seen edge on, and a stone thrown as far ahead hides his face.
	CORE_TURNS = 0.4,
	CORE_THROWS = 0.6,
	-- So his whole wheel turns instead, about the axis he hangs on, to whoever a hand of his is after: up to this far off the way the server has him look
	-- (degrees), no quicker than a thing this big does. He stays so for a while once it is over, then comes round again.
	FACES = 115,
	FACE_OMEGA = 3.4,
	FACE_STAYS = 2.5,
	FACE_HOME = 1.4,
	-- While he holds his light in a prism he is never turned further than this off it, wherever they run: it goes out of his front, not through his side.
	LIGHT_OFF = 52,
	-- And none of him stands in it, from its first frame to its last: a stone's skin no nearer than this to its middle (it reaches 3; the stones are not
	-- round), it is thrown clear in so long, comes back at this pace, and one whose place is past the light goes round it so fast (studs a second).
	LIGHT_ROOM = 6.5,
	LIGHT_FROM = 4,
	LIGHT_CLEARS = 0.06,
	LIGHT_BACK = 7,
	LIGHT_ROUND = 60,
})

export type TSide = "L" | "R"
-- Who has him at something: a hand, a clip of all of him, or (The Core) the lava he calls up, over whatever else he does.
type TWho = TSide | "Body" | "Deep"
-- What a stone is to a gesture.
type TRole = "Heart" | "Chest" | "Shoulder" | "Arm" | "Head" | "Jaw" | "Crown" | "Low"
type TPiece = { Name: string, Role: TRole, Side: number, Hz: number, Zeta: number }
local PIECES: { TPiece } = {
	{ Name = "Heart", Role = "Heart", Side = 0, Hz = 4.2, Zeta = 0.62 },
	{ Name = "ChestL", Role = "Chest", Side = 1, Hz = 3.9, Zeta = 0.52 },
	{ Name = "ChestR", Role = "Chest", Side = -1, Hz = 3.6, Zeta = 0.52 },
	{ Name = "Spine", Role = "Low", Side = 0, Hz = 3.3, Zeta = 0.5 },
	{ Name = "Jaw", Role = "Jaw", Side = 0, Hz = 3.8, Zeta = 0.42 },
	{ Name = "HeadL", Role = "Head", Side = 1, Hz = 3.2, Zeta = 0.5 },
	{ Name = "HeadR", Role = "Head", Side = -1, Hz = 2.9, Zeta = 0.5 },
	{ Name = "ShoulderL", Role = "Shoulder", Side = 1, Hz = 2.9, Zeta = 0.48 },
	{ Name = "ShoulderR", Role = "Shoulder", Side = -1, Hz = 2.7, Zeta = 0.48 },
	{ Name = "UpperArmL", Role = "Arm", Side = 1, Hz = 2.4, Zeta = 0.42 },
	{ Name = "UpperArmR", Role = "Arm", Side = -1, Hz = 2.2, Zeta = 0.42 },
	{ Name = "Waist", Role = "Low", Side = 0, Hz = 2.2, Zeta = 0.45 },
	{ Name = "CrownL", Role = "Crown", Side = 1, Hz = 2.1, Zeta = 0.4 },
	{ Name = "CrownR", Role = "Crown", Side = -1, Hz = 1.9, Zeta = 0.4 },
}

-- A stone as a hand meets it: an ellipsoid round its middle (off its bone), by its mesh's own size.
type TBulk = { Middle: Vector3, Half: Vector3 }
local BULKS: { [string]: TBulk } = {
	Heart = { Middle = Vector3.new(0.4, 0, -1.3), Half = Vector3.new(4.8, 5.6, 4.4) },
	ChestL = { Middle = Vector3.new(1.4, -1.4, 0.9), Half = Vector3.new(6, 7.9, 6.1) },
	ChestR = { Middle = Vector3.new(-2.2, 0.3, -0.7), Half = Vector3.new(5.9, 7.8, 6.2) },
	ShoulderL = { Middle = Vector3.new(3.6, 1.3, 0), Half = Vector3.new(8, 6.4, 7.2) },
	ShoulderR = { Middle = Vector3.new(-1, -0.4, -0.8), Half = Vector3.new(5.8, 5.5, 6.6) },
	UpperArmL = { Middle = Vector3.new(1.9, -1.3, 0.6), Half = Vector3.new(5.5, 5.7, 5.2) },
	UpperArmR = { Middle = Vector3.new(-1.2, -1.6, 0), Half = Vector3.new(4.6, 5.3, 4.2) },
	HeadL = { Middle = Vector3.new(1.8, 1, 1.4), Half = Vector3.new(4, 6.2, 6.9) },
	HeadR = { Middle = Vector3.new(-3, 2.4, 2.6), Half = Vector3.new(4.6, 6.6, 6.2) },
	Spine = { Middle = Vector3.new(0, 0.6, 0.4), Half = Vector3.new(8.6, 7.2, 3.6) },
	Waist = { Middle = Vector3.new(1.5, -1, 0.5), Half = Vector3.new(6.6, 4.4, 5.9) },
	CrownL = { Middle = Vector3.new(2.4, 2.4, -1), Half = Vector3.new(5.6, 4, 4) },
	CrownR = { Middle = Vector3.new(-1.7, 6, -1.2), Half = Vector3.new(5, 7.4, 3.9) },
	Jaw = { Middle = Vector3.new(-1, -0.7, 1.2), Half = Vector3.new(5.8, 3.8, 4.7) },
}
-- What of a hand meets them: a bone, how far on along it, and how thick it is there.
type TMeets = { Bone: string, Along: number, Thick: number }
local MEETS: { TMeets } = {
	{ Bone = "Palm", Along = 0.4, Thick = 4.6 },
	{ Bone = "Cuff", Along = 0, Thick = 3.9 },
	{ Bone = "FingerA", Along = 3, Thick = 1.5 },
	{ Bone = "TipA", Along = 2.2, Thick = 1.3 },
	{ Bone = "TipB", Along = 0.5, Thick = 1.5 },
	{ Bone = "TipB", Along = 3.4, Thick = 1.2 },
	{ Bone = "TipC", Along = 0.5, Thick = 1.5 },
	{ Bone = "TipC", Along = 3.4, Thick = 1.2 },
	{ Bone = "FingerD", Along = 3, Thick = 1.5 },
	{ Bone = "TipD", Along = 2.2, Thick = 1.3 },
	{ Bone = "Thumb", Along = 1.6, Thick = 2 },
	{ Bone = "TipThumb", Along = 1.6, Thick = 1.6 },
}

type TGesture = shatteredGestures.TGesture
type TOwn = {
	Bone: Bone,
	Piece: TPiece,
	-- Off the pose the Animator gives it, in his own frame: how far, and how it is turned (a turn's axis by its angle).
	At: Vector3,
	Speed: Vector3,
	Turn: Vector3,
	Spin: Vector3,
	-- How far out of his light's way it is held, and which way round it goes to where it belongs (0: no way yet).
	Aside: Vector3,
	Round: number,
	-- What was written last, and what was under it.
	Written: CFrame?,
	Base: CFrame,
}
type TDoing = { Name: string, Gesture: TGesture, Age: number, Place: CFrame?, Prey: (() -> Vector3?)? }
export type THost = {
	-- His Root's place, looking the way he looks.
	Ground: () -> CFrame,
	Hand: (side: TSide, bone: string) -> CFrame?,
	-- Whom a move aimed at `at` is after: a way to ask where they are now, nil once they are down or gone. (The Core's: he looks them in the face.)
	Prey: ((at: Vector3) -> (() -> Vector3?)?)?,
}
type TKick = { At: number, Own: TOwn, Speed: Vector3, Spin: Vector3 }

-- How far his core may go now.
local coreMost = Tune.CORE_MOST
local SIDES: { [string]: number } = table.freeze({ L = 1, R = -1, Body = 1, Deep = 1 })
local HANDS: { TSide } = table.freeze({ "L", "R" }) :: any
local GROUPS = table.freeze({ "Chest", "Shoulder", "Arm" })
local OTHERS = table.freeze({ Chest = "OtherChest", Shoulder = "OtherShoulder", Arm = "OtherArm" })

local stones: { TOwn } = {}
local model: Model? = nil
local host: THost? = nil
local isCore = false
local doing: { [string]: TDoing } = {}
-- What a blow on its way has him at next, and the clock it lands at.
local lands: { [string]: { At: number, Next: TDoing } } = {}
-- The clock till which his own clip sends that side's hand.
local sends: { [number]: number } = { [1] = 0, [-1] = 0 }
local kicks: { TKick } = {}
-- What he looks at in place of his hand (where a slab is thrown), and until when.
local looksAt: Vector3? = nil
local looksUntil = 0
local clock, owed = 0, 0
-- 1 while he fights, down to 0 as a scene has him.
local share, wants = 0, 0
-- He looks and turns on springs too: where a hand is jumps.
local gaze, gazeSpeed = ZERO, ZERO
local around, aroundSpeed = 0, 0
-- The Core's: the way his wheel looks in the world (radians), nil while it is the way his Root does; when it last had somebody to look at, and how far
-- round that is from his Root now.
local facing: number? = nil
local facingSpeed, facedAt, wheel = 0, 0, 0
-- The Core's light while it is out: where the prism is it runs into; and how long it has been out.
local lightTo: (() -> Vector3?)? = nil
local lightAge = 0

-- ============================== Both hands' gestures, added up

type TPose = {
	Shift: Vector3,
	Pitch: number,
	Yaw: number,
	Lean: number,
	Spread: number,
	Nod: number,
	Split: number,
	Jaw: number,
	Hold: number,
	Strain: number,
	Chest: { [number]: Vector3 },
	Shoulder: { [number]: Vector3 },
	Arm: { [number]: Vector3 },
	Tip: { [number]: number },
}
local pose: TPose = { Chest = {}, Shoulder = {}, Arm = {}, Tip = {} } :: any

local function clearPose()
	pose.Shift, pose.Pitch, pose.Yaw, pose.Lean, pose.Spread = ZERO, 0, 0, 0, 0
	pose.Nod, pose.Split, pose.Jaw, pose.Hold, pose.Strain = 0, 0, 0, 1, 0
	for side = -1, 1, 2 do
		pose.Chest[side], pose.Shoulder[side], pose.Arm[side], pose.Tip[side] = ZERO, ZERO, ZERO, 0
	end
end

local number, place = shatteredGestures.Number, shatteredGestures.Place

local function mirrored(v: Vector3, side: number): Vector3
	return if side < 0 then Vector3.new(-v.X, v.Y, v.Z) else v
end

local function soft(value: number, most: number): number
	return most * math.tanh(value / most)
end

local function soften()
	pose.Pitch, pose.Yaw = soft(pose.Pitch, Tune.MOST_PITCH), soft(pose.Yaw, Tune.MOST_YAW)
	if isCore then
		pose.Yaw *= Tune.CORE_TURNS
	end
	pose.Lean, pose.Nod = soft(pose.Lean, Tune.MOST_LEAN), soft(pose.Nod, Tune.MOST_NOD)
	pose.Spread = soft(pose.Spread, Tune.MOST_SPREAD)
	local far = pose.Shift.Magnitude
	if far > 0 then
		pose.Shift *= soft(far, Tune.MOST_SHIFT) / far
	end
end

local function timeOf(at: TDoing): number
	local looped = at.Gesture.Looped
	return if looped then at.Age % looped else at.Age
end

-- `isAlone`: his other hand is at nothing, and that side of him is free to go with this one.
local function add(at: TDoing, side: number, ground: CFrame, palm: Vector3?, isAlone: boolean)
	local gesture, t = at.Gesture, timeOf(at)
	local isBoth = gesture.IsBoth
	pose.Shift += mirrored(place(gesture.Shift, t), side)
	pose.Pitch += number(gesture.Pitch, t)
	pose.Yaw += number(gesture.Yaw, t) * side
	pose.Lean += number(gesture.Lean, t) * side
	pose.Spread += number(gesture.Spread, t)
	pose.Nod += number(gesture.Nod, t)
	pose.Split += number(gesture.Split, t)
	pose.Jaw += number(gesture.Jaw, t)
	if gesture.Hold then
		pose.Hold *= number(gesture.Hold, t)
	end
	pose.Strain = math.max(pose.Strain, number(gesture.Strain, t))
	local counts = if clock < sends[side] then Tune.SENT else 1
	local tip = number(gesture.Tip, t) * counts
	pose.Tip[side] += tip
	if isBoth then
		pose.Tip[-side] += tip
	elseif isAlone then
		pose.Tip[-side] -= 0.5 * tip
	end
	for _, name in GROUPS do
		local group = (pose :: any)[name]
		local off = place((gesture :: any)[name], t)
		group[side] += mirrored(off, side) * counts
		if isBoth then
			group[-side] += mirrored(off, -side)
		elseif isAlone then
			group[-side] += mirrored(place((gesture :: any)[(OTHERS :: any)[name]], t), -side)
		end
	end
	local reach = number(gesture.Reach, t)
	if reach == 0 or not palm then return end
	local to = ground:PointToObjectSpace(palm) - mirrored(Tune.ARM, side)
	local way = if to.Magnitude > 1 then to.Unit * reach else ZERO
	pose.Chest[side] += way * 0.25
	pose.Shoulder[side] += way * 0.7
	pose.Arm[side] += way
end

-- How he has to look at a spot in his own frame: down (more than his clips have him look already) and round, degrees.
local function sightOf(spot: Vector3): Vector3
	local off = spot - Tune.SKULL
	local down = -math.deg(math.atan2(off.Y, (off * FLAT).Magnitude))
	local round = math.deg(math.atan2(off.X, math.max(off.Z, 2)))
	return Vector3.new(
		math.clamp(down - Tune.LOOKS_DOWN, Tune.LOOK_UP, Tune.LOOK_DOWN),
		math.clamp(round, -Tune.LOOK_YAW, Tune.LOOK_YAW),
		0
	)
end

-- Where he looks and how far he turns for it: to each hand by its share.
local function attend(dt: number, ground: CFrame, left: Vector3?, right: Vector3?)
	local look, turn, all = ZERO, 0, 0
	for name, at in doing do
		local gesture, t = at.Gesture, timeOf(at)
		if name == "Body" or name == "Deep" then continue end
		local spot = if name == "L" then left else right
		if gesture.IsBoth and at.Place then spot = at.Place.Position end
		if not spot then continue end
		-- Under the floor it is the ground that rises that he looks at.
		local own = ground:PointToObjectSpace(spot)
		local sight = sightOf(if own.Y < 1 then Vector3.new(own.X, 1, own.Z) else own)
		local weight = number(gesture.Look, t)
		look += sight * weight
		all += weight
		local by = number(gesture.Turn, t)
		if gesture.IsBoth and left and right then
			-- As the two of them stand: his shoulders along the line from the one to the other, whichever way round is less.
			local line = ground:VectorToObjectSpace(left - right)
			local along = math.deg(math.atan2(-line.Z, line.X))
			turn += math.clamp((along + 90) % 180 - 90, -Tune.TURN_BOTH, Tune.TURN_BOTH) * by
		else
			turn += math.clamp(sight.Y, -Tune.TURN, Tune.TURN) * by
		end
	end
	if all > 1 then
		look /= all
	end
	if looksAt and clock < looksUntil then look = sightOf(ground:PointToObjectSpace(looksAt)) end
	-- His wheel has turned for it already.
	if isCore then turn = 0 end
	gaze, gazeSpeed = springStep(gaze, gazeSpeed, look, Tune.LOOK_OMEGA, 0.85, dt)
	around, aroundSpeed = springStep(around, aroundSpeed, turn, Tune.TURN_OMEGA, 0.8, dt)
end

local function wrapped(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- The Core looks whoever a hand of his is after in the face: told as how far his wheel is turned from his Root.
local function stepWheel(dt: number, ground: CFrame, left: Vector3?, right: Vector3?)
	local home = math.atan2(ground.LookVector.X, ground.LookVector.Z) + math.pi
	local way = ZERO
	local prism: Vector3? = nil
	for name, at in doing do
		local weight = number(at.Gesture.Look, timeOf(at))
		if name ~= "L" and name ~= "R" or weight <= 0 then continue end
		local spot = if name == "L" then left else right
		-- (Told where it begins, a hunt goes on from there.)
		if at.Place and at.Name ~= "Wake" then spot = at.Place.Position end
		if at.Name == "RayHold" then prism = spot end
		local owner = host
		if spot and not at.Prey and owner and owner.Prey then at.Prey = owner.Prey(spot) end
		-- Not at where the blow lands: they are out of there. At them.
		spot = (if at.Prey then at.Prey() else nil) or spot
		if not spot then continue end
		local off = (spot - ground.Position) * FLAT
		if off.Magnitude > 6 then
			way += off.Unit * weight
		end
	end
	local now = facing or home
	local toward, omega = home, Tune.FACE_HOME
	if way.Magnitude > 0.3 then
		toward, omega, facedAt = math.atan2(way.X, way.Z), Tune.FACE_OMEGA, clock
	elseif clock < facedAt + Tune.FACE_STAYS or doing.Body then
		toward = now
	end
	-- No further than so, and on the side he is turned to already: behind him he does not swing from the one to the other.
	local most = math.rad(Tune.FACES)
	local off = wrapped(toward - home)
	if math.abs(off) > most then off = if wheel < 0 then -most else most end
	if prism then
		local line = (prism - ground.Position) * FLAT
		local by = wrapped(home + off - math.atan2(line.X, line.Z))
		local widest = math.rad(Tune.LIGHT_OFF)
		if math.abs(by) > widest then
			off -= by - math.sign(by) * widest
		end
	end
	local aim = now + wrapped(home + off - now)
	facing, facingSpeed = springStep(now, facingSpeed, aim, omega, 1, dt)
	wheel = wrapped((facing :: number) - home)
end

-- ============================== Blows

-- A shock through his stones from a place in his own frame: `out` studs a second away from there, and `along`.
local function strike(from: Vector3, out: number, along: Vector3, ground: CFrame)
	for index, own in stones do
		local off = ground:PointToObjectSpace(own.Bone.TransformedWorldCFrame.Position) - from
		local far = off.Magnitude
		local role = own.Piece.Role
		local much = (if role == "Heart" then 0.35 else 1) / (1 + far / Tune.SHOCK_HALF)
		local away = if far > 1 then off / far else Vector3.yAxis
		table.insert(kicks, {
			At = clock + far / Tune.SHOCK,
			Own = own,
			Speed = (away * out + along) * much,
			Spin = Vector3.new(math.sin(index * 2.3), math.sin(index * 4.1), math.sin(index * 1.7))
				* (out * much * Tune.SHOCK_SPIN),
		})
	end
end

-- His core, wherever it is by now, in his own frame.
local function coreAt(ground: CFrame): Vector3
	local core = stones[1]
	return if core then ground:PointToObjectSpace(core.Bone.TransformedWorldCFrame.Position) else Tune.MIDDLE
end

-- A blow told of has landed: from this frame on he is at what it does to him.
local function stepLands()
	for who, blow in lands do
		if clock < blow.At then continue end
		lands[who] = nil
		doing[who] = blow.Next
		blow.Next.Age = clock - blow.At - 1e-4
		if blow.Next.Gesture.IsAlone then
			doing.L, doing.R = nil, nil
		end
	end
end

local function begin(who: TWho, gesture: TGesture, name: string, since: number, at: CFrame?)
	local next = { Name = name, Gesture = gesture, Age = since - 1e-4, Place = at }
	local waits = (gesture.Waits or 0) - since
	if waits > 0 then
		lands[who] = { At = clock + waits, Next = next }
		return
	end
	lands[who] = nil
	next.Age -= gesture.Waits or 0
	doing[who] = next
	if gesture.IsAlone then
		doing.L, doing.R = nil, nil
	end
end

local function stepBlows(dt: number, ground: CFrame)
	for name, at in doing do
		local before = at.Age
		at.Age += dt
		for _, blow in at.Gesture.Blows or {} do
			if before > blow.At or at.Age <= blow.At then continue end
			local side = SIDES[name]
			local from = if blow.IsMiddle then Tune.MIDDLE else mirrored(Tune.ARM, side)
			if blow.IsCore then from = coreAt(ground) end
			strike(from, blow.Out, mirrored(blow.Along or ZERO, side), ground)
		end
	end
	for index = #kicks, 1, -1 do
		local kick = kicks[index]
		if clock < kick.At then continue end
		kick.Own.Speed += kick.Speed
		kick.Own.Spin += kick.Spin
		kicks[index] = kicks[#kicks]
		kicks[#kicks] = nil
	end
end

-- ============================== His stones

local function tremble(seed: number): Vector3
	return Vector3.new(
		math.sin(clock * 61 + seed * 2.1) + math.sin(clock * 83 + seed),
		math.sin(clock * 71 + seed * 1.3) + math.sin(clock * 97 + seed * 3),
		math.sin(clock * 67 + seed * 0.7) + math.sin(clock * 89 + seed * 1.9)
	) * 0.5
end

-- Where a stone is wanted, off its place `at` in his frame, and how it is turned (degrees about each axis).
local function wanted(piece: TPiece, at: Vector3, whole: CFrame): (Vector3, Vector3)
	local role = piece.Role
	local yaw = pose.Yaw + around
	local turn = Vector3.new(pose.Pitch, yaw, -pose.Lean)
	if role == "Heart" then
		local move = pose.Shift * Tune.CORE_SHARE
		return if move.Magnitude > coreMost then move.Unit * coreMost else move, turn
	end
	local move = whole * ((at - Tune.MIDDLE) * (1 + pose.Spread)) + Tune.MIDDLE + pose.Shift - at
	if role == "Head" or role == "Jaw" then
		-- Turned on by what he looks at, less what all of him is turned already; about the neck, not each half about itself.
		local nod, look = gaze.X - pose.Pitch + pose.Nod, gaze.Y - yaw * 0.75
		local arm = at - Tune.NECK
		move += CFrame.Angles(0, math.rad(look), 0) * CFrame.Angles(math.rad(nod), 0, 0) * arm - arm
		if role == "Jaw" then
			return move + Vector3.new(0, -0.13, 0.02) * pose.Jaw, turn + Vector3.new(nod + pose.Jaw, look, 0)
		end
		local split = pose.Split
		return move + Vector3.new(piece.Side * split, split * 0.35, 0),
			turn + Vector3.new(nod, look, -piece.Side * split * 4)
	end

	local side, much = piece.Side, 1
	local group, tips = pose.Shoulder, 1
	if isCore then
		-- They go round him: whatever hangs there is his arm, over his middle its shoulder.
		side = if at.X > 0 then 1 else -1
		much = math.clamp((math.abs(at.X) - Tune.SIDE_FROM) / (Tune.SIDE_TO - Tune.SIDE_FROM), 0, 1) * Tune.CORE_THROWS
		if at.Y < Tune.OVER then group = pose.Arm end
	elseif role == "Low" then
		return move, turn
	elseif role == "Chest" then
		group, tips = pose.Chest, 0.3
	elseif role == "Arm" then
		group, tips = pose.Arm, 1.25
	elseif role == "Crown" then
		-- They ride on what the shoulders do.
		much, tips = 0.4, 0.75
	end
	return move + whole * group[side] * much, turn + Vector3.new(pose.Tip[side] * tips * much, 0, 0)
end

-- The hands in his own frame this frame, as many as are near him at all: where each part is, and how thick.
local spots: { Vector3 } = {}
local thicks: { number } = {}
-- Which way its hand goes, by how much it counts (0 to 1), and where the palms were.
local passes: { Vector3 } = {}
local were: { [string]: Vector3? } = {}
local went: { [string]: Vector3 } = { L = ZERO, R = ZERO }

local function findHands(owner: THost, ground: CFrame, dt: number)
	table.clear(spots)
	table.clear(thicks)
	table.clear(passes)
	local toOwn = ground:Inverse()
	for _, side in HANDS do
		local palm = owner.Hand(side, "Palm")
		local at = if palm then toOwn * palm.Position else nil
		-- (Held still, it goes on being met as it was.)
		if dt > 0 then
			local was = were[side]
			local moved = if at and was then at - was else ZERO
			local over = moved.Magnitude / dt - Tune.PASSES_FROM
			went[side] = if over > 0 then moved.Unit * math.min(over / Tune.PASSES, 1) else ZERO
			were[side] = at
		end
		if not at or (at - Tune.MIDDLE).Magnitude > Tune.NEAR * 2.4 then continue end
		for _, meets in MEETS do
			local bone = owner.Hand(side, meets.Bone)
			if not bone then continue end
			local spot = toOwn * (bone * Vector3.new(0, 0, meets.Along))
			-- Under the floor it is in nobody's way. (Asked this way round, a finger that has no place for a frame as its clips change, NaN, is left
			-- out too: in a spring it would stay for good.)
			if not (spot.Y > -meets.Thick and spot.Magnitude < Tune.NEAR * 4) then continue end
			table.insert(spots, spot)
			table.insert(thicks, meets.Thick)
			table.insert(passes, went[side])
		end
	end
end

-- How far a stone at `at`, turned so, has to step aside for his hands.
local function wayFor(bulk: TBulk, at: Vector3, turned: CFrame): Vector3
	local way = ZERO
	local middle = at + turned * bulk.Middle
	for _ = 1, 3 do
		for index, spot in spots do
			local off = middle + way - spot
			if off.Magnitude > Tune.NEAR then continue end
			local back = turned:Inverse()
			local half = bulk.Half + Vector3.one * (thicks[index] + Tune.ROOM)
			local own = back * off / half
			local inside = 1 - own:Dot(own)
			if inside <= 0 then continue end
			local line = if off.Magnitude > 0.1 then off.Unit else Vector3.yAxis
			local pass = passes[index]
			line -= pass * line:Dot(pass)
			line = if line.Magnitude > 0.05 then line.Unit else Vector3.yAxis
			-- As far along that line as its skin.
			local along = back * line / half
			local a, b = along:Dot(along), own:Dot(along)
			way += line * ((math.sqrt(b * b + a * inside) - b) / a)
		end
	end
	return way
end

-- A stone's middle `at` (turned so) held out of the light from `core` along `way`, `long` studs: how far it is moved for it. It slides round the light, never
-- through it, and is let back where it belongs once that is clear.
local function outOfLight(
	own: TOwn,
	bulk: TBulk,
	at: Vector3,
	turned: CFrame,
	core: Vector3,
	way: Vector3,
	long: number,
	dt: number
): Vector3
	local back = own.Aside * math.exp(-Tune.LIGHT_BACK * dt)
	local held = at + back
	local spot = core + way * math.clamp((held - core):Dot(way), Tune.LIGHT_FROM, long)
	local off = held - spot
	local line = if off.Magnitude > 0.1 then off.Unit else Vector3.yAxis
	local reach = (turned:Inverse() * line * bulk.Half).Magnitude + Tune.LIGHT_ROOM
	reach *= math.min(lightAge / Tune.LIGHT_CLEARS, 1)
	if off.Magnitude < reach then
		if (at - spot):Dot(line) < 0 then
			-- Its place is on the other side.
			local round = way:Cross(line)
			if own.Round == 0 then own.Round = if (at - spot):Dot(round) < 0 then -1 else 1 end
			local by = off + round * (own.Round * Tune.LIGHT_ROUND * dt)
			line = if by.Magnitude > 0.1 then by.Unit else line
		else
			own.Round = 0
		end
		held = spot + line * reach
	elseif back.Magnitude < 0.05 then
		own.Aside, own.Round = ZERO, 0
		return ZERO
	end
	own.Aside = held - at
	return own.Aside
end

-- None of it is on him: his stones are where his clip has them.
local function letGo()
	for _, own in stones do
		if own.Written and own.Bone.Transform == own.Written then own.Bone.Transform = own.Base end
		own.Written = nil
		own.At, own.Speed, own.Turn, own.Spin = ZERO, ZERO, ZERO, ZERO
		own.Aside, own.Round = ZERO, 0
	end
	table.clear(kicks)
end

-- Every frame, after the Animator and his hands (GiantHands calls it): they are where they are drawn, and his stones make way for them.
function shatteredBody.Pose()
	local owner, body = host, model
	if not owner or not body or #stones == 0 then return end
	local dt = owed
	owed = 0
	-- His own frame; The Core's is his wheel's, turned about the same axis.
	local rooted = owner.Ground()
	local ground = rooted * CFrame.Angles(0, wheel * share, 0)
	if dt > 0 then
		clock += dt
		share += math.clamp(wants - share, -dt / Tune.LETS_GO, dt / Tune.LETS_GO)
		if share <= 0 then
			letGo()
			return
		end
		stepLands()
		stepBlows(dt, ground)
		clearPose()
		local left, right = owner.Hand("L", "Palm"), owner.Hand("R", "Palm")
		local atLeft, atRight = if left then left.Position else nil, if right then right.Position else nil
		if isCore then
			stepWheel(dt, rooted, atLeft, atRight)
			ground = rooted * CFrame.Angles(0, wheel * share, 0)
		end
		for name, at in doing do
			local other = doing[if name == "L" then "R" else "L"]
			if at.Gesture.Length and at.Age > at.Gesture.Length then continue end
			add(at, SIDES[name], ground, if name == "L" then atLeft else atRight, not other or not other.Gesture.Look)
		end
		soften()
		attend(dt, ground, atLeft, atRight)
	end
	findHands(owner, ground, dt)
	-- Gripped, his core does not get out of their way.
	local inBody = doing.Body
	local isHeld = inBody ~= nil and inBody.Gesture.IsHeld == true
	local meets = if inBody then 1 - number(inBody.Gesture.Clear, timeOf(inBody)) else 1
	coreMost = if isHeld then Tune.CORE_HELD else Tune.CORE_MOST
	local main = body.PrimaryPart :: BasePart
	-- From his own frame to his Root bone's, which every stone hangs on.
	local root = (main:FindFirstChild("Root") :: Bone).TransformedWorldCFrame
	local toRoot = root:ToObjectSpace(ground)
	-- Where his clip has them is by his Root; they are carried round with the wheel.
	local fromRoot = root:ToObjectSpace(rooted):Inverse()
	local isTurned = math.abs(wheel * share) > 1e-3
	local whole = CFrame.Angles(0, math.rad(pose.Yaw + around), 0)
		* CFrame.Angles(math.rad(pose.Pitch), 0, 0)
		* CFrame.Angles(0, 0, math.rad(-pose.Lean))
	local prism = if lightTo then lightTo() else nil
	local lit = if prism then ground:PointToObjectSpace(prism) else nil
	if lit then
		lightAge += dt
	end
	-- (His core is the first of them.)
	local core = Tune.MIDDLE
	for index, own in stones do
		local bone, piece = own.Bone, own.Piece
		local current = bone.Transform
		-- One that no clip has posed since keeps the last write: it is laid on what was under that.
		local isOwn = own.Written ~= nil and current == own.Written
		local base = if isOwn then own.Base else current
		-- A blend that has no number for a joint for a frame is left out: in a spring it would stay for good, and the stone hang where it was.
		if base ~= base then continue end
		local rest = bone.CFrame
		local here = fromRoot * rest * base
		if dt > 0 then
			local move, turn = wanted(piece, here.Position, whole)
			local omega = 2 * math.pi * piece.Hz * pose.Hold
			own.At, own.Speed = springStep(own.At, own.Speed, move, omega, piece.Zeta, dt)
			own.Turn, own.Spin = springStep(own.Turn, own.Spin, turn * math.rad(1), omega * 1.05, piece.Zeta, dt)
		end
		local off, turned = own.At * share, own.Turn * share
		if pose.Strain > 0 then
			off += tremble(index * 1.7) * (pose.Strain * share)
		end
		if piece.Role == "Heart" and off.Magnitude > coreMost then off = off.Unit * coreMost end
		local angle = turned.Magnitude
		local spun = if angle > 1e-4 then CFrame.fromAxisAngle(turned / angle, angle) else CFrame.identity
		if piece.Role == "Shoulder" or piece.Role == "Arm" then
			local under = math.min(Tune.LOWEST, here.Y) - here.Y - off.Y
			if under > 0 and share > 0 then
				off += Vector3.yAxis * under * share
			end
		end
		local bulk = BULKS[piece.Name]
		if
			bulk
			and #spots > 0
			and share > 0
			and (meets > 0 or piece.Name == "Waist")
			and not (isHeld and piece.Role == "Heart")
		then
			local way = wayFor(bulk, here.Position + off, spun * here.Rotation)
				* (share * (if piece.Name == "Waist" then 1 else meets))
			-- Hands that fly in at his core go by his jaw at such a pace that it would be flung after them.
			if inBody and inBody.Gesture.Clear and piece.Name == "Jaw" and way.Magnitude > Tune.JAW_MOST then
				way = way.Unit * Tune.JAW_MOST
			end
			if way ~= ZERO then
				off += way
				if piece.Role == "Heart" and off.Magnitude > coreMost then off = off.Unit * coreMost end
				-- Pushed, not put: it comes back on its own spring once the hand is past.
				if dt > 0 then
					own.At += way
				end
			end
		end
		if piece.Role == "Heart" then
			core = here.Position + off
		elseif bulk and lit then
			local line = lit - core
			local turnedAs = spun * here.Rotation
			off += outOfLight(
				own,
				bulk,
				here.Position + off + turnedAs * bulk.Middle,
				turnedAs,
				core,
				line.Unit,
				line.Magnitude,
				dt
			)
		elseif own.Aside ~= ZERO then
			own.Aside *= math.exp(-Tune.LIGHT_BACK * dt)
			if own.Aside.Magnitude < 0.05 then
				own.Aside, own.Round = ZERO, 0
			end
			off += own.Aside
		end
		if off.Magnitude < Tune.STILL and angle < Tune.STILL and not isTurned then
			if isOwn then bone.Transform = base end
			own.Written = nil
			continue
		end
		local written = rest:Inverse() * toRoot * (spun * here.Rotation + here.Position + off)
		bone.Transform = written
		own.Written, own.Base = written, base
	end
end

-- ============================== What he is told

-- Hand `side` begins clip `name`, `since` seconds into it, its root at `at` (nil: on him).
function shatteredBody.Play(side: TSide, name: string, since: number?, at: CFrame?)
	-- Broken off his core it is another blow than one out on the floor.
	local inBody = doing.Body
	if name == "HandBreak" and inBody and inBody.Gesture == shatteredGestures.Of.Lock then name = "LockBreak" end
	local gesture = shatteredGestures.Of[name]
	-- Lying in pieces he has no shoulder to lift for the hand that is mended.
	if name == "HandMend" and inBody and inBody.Gesture == shatteredGestures.Of.Bare then gesture = nil end
	-- One move of both is told for the left.
	if not gesture or gesture.IsBoth and side == "R" then
		doing[side], lands[side] = nil, nil
		return
	end
	begin(side, gesture, name, since or 0, at)
end

-- He begins a clip of his whole body: what the clip has him do is made bigger here, or (nothing keyed for it) left as it is.
function shatteredBody.Whole(name: string, since: number?)
	if not isCore and (name == "SendL" or name == "SendR") then
		sends[if name == "SendL" then 1 else -1] = clock + Tune.SENDS
	end
	local gesture = shatteredGestures.Of[name]
	if not gesture then
		doing.Body, lands.Body = nil, nil
		return
	end
	begin("Body", gesture, name, since or 0)
end

-- The Core calls the lava up (shatteredGestures' Flood, FloodLast), `since` seconds into it.
function shatteredBody.Flood(isLast: boolean, since: number)
	local name = if isLast then "FloodLast" else "Flood"
	begin("Deep", shatteredGestures.Of[name], name, since)
end

-- What he was at is broken off.
function shatteredBody.BreakOff()
	doing.Body, lands.Body = nil, nil
	doing.Deep, lands.Deep = nil, nil
end

-- Both hands' move goes on at `at`.
function shatteredBody.Carry(at: CFrame)
	local left = doing.L
	if left and left.Gesture.IsBoth then left.Place = at end
end

-- Something of his is broken at `at`: it goes through him from there, `out` studs a second.
function shatteredBody.Shock(at: Vector3, out: number)
	local owner = host
	if not owner or share <= 0 then return end
	local ground = owner.Ground()
	local from = ground:PointToObjectSpace(at)
	strike(from, out, (Tune.MIDDLE - from).Unit * out * 0.5, ground)
end

-- His light is out, and runs from his core to `to` (asked each frame): none of him stands in it. nil: it is gone.
function shatteredBody.Light(to: (() -> Vector3?)?)
	if to and not lightTo then lightAge = 0 end
	lightTo = to
end

function shatteredBody.LookAt(at: Vector3, seconds: number)
	looksAt, looksUntil = at, clock + seconds
end

-- His hands move him from now on, or (`false`) a scene of all of him does.
-- isCut: at once, under a cut.
function shatteredBody.Free(isFree: boolean, isCut: boolean?)
	wants = if isFree then 1 else 0
	if isCut then share = wants end
end

-- The rig that is his now: another may be handed to him in a fight.
function shatteredBody.SetModel(rig: Model?)
	if rig == model then return end
	model = rig
	table.clear(stones)
	table.clear(kicks)
	local root = if rig and rig.PrimaryPart then rig.PrimaryPart:FindFirstChild("Root") else nil
	if not root then return end
	for _, piece in PIECES do
		local bone = root:FindFirstChild(piece.Name)
		if not bone or not bone:IsA("Bone") then continue end
		table.insert(stones, {
			Bone = bone,
			Piece = piece,
			At = ZERO,
			Speed = ZERO,
			Turn = ZERO,
			Spin = ZERO,
			Aside = ZERO,
			Round = 0,
			Written = nil,
			Base = CFrame.identity,
		})
	end
end

function shatteredBody.Clear()
	letGo()
	shatteredBody.SetModel(nil)
	table.clear(doing)
	table.clear(lands)
	table.clear(were)
	sends[1], sends[-1] = 0, 0
	share, wants, owed = 0, 0, 0
	gaze, gazeSpeed, around, aroundSpeed = ZERO, ZERO, 0, 0
	facing, facingSpeed, facedAt, wheel = nil, 0, 0, 0
	looksAt = nil
	lightTo = nil
end

function shatteredBody.SetHost(owner: THost, isTheCore: boolean)
	shatteredBody.Clear()
	host, isCore = owner, isTheCore
	clearPose()
end

-- Once a frame, `dt` of the enemies' time.
function shatteredBody.Step(dt: number)
	owed += dt
end

return shatteredBody
