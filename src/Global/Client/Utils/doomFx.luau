-- The Doom mark as it is seen (lichFx's kit, the skull of Assets/models/Abilities/DoomSkull as a rig of rigid pieces):
-- a crystal skull hanging over the body a Lich's Doom passive has marked, facing whoever looks at it, bobbing, its jaw
-- chattering now and then; flying over to the next body in an arc when the mark moves, and snapping its jaw as it
-- arrives; when its body is killed it swells, gapes and bursts, its pieces flung apart. A Doomsday's line is the same
-- skull, smaller, over each body of the line. And the Lich Aura (TCosmetic.Aura, worn by EquipmentWearController):
-- soul fire and wisps off the body over a dark smoke of the hue, locked to it and drawn behind it, fire off both hands,
-- a low dark mist at the feet, and a violet light breathing on the torso; and what its glide leaves (fire and a drip at
-- the toes, a wake behind them as it moves, the mist blown out as it settles, hops or pushes off: GlideCue).
-- Never a Highlight: the mark is a model over the body. A skull is five pieces moved in one call a frame.
local fxPaint = require(script.Parent.fxPaint)
local lichFx = require(script.Parent.lichFx)
local lichRigs = require(script.Parent.lichRigs)

local doomFx = {}

-- Where body `id` stands as this client draws it (its ground frame) and its aim shape (chest height, height, half
-- width), set by whoever knows the place's bodies; nil for one it does not draw.
doomFx.BodyFrame = nil :: ((id: number) -> CFrame?)?
doomFx.BodyShape = nil :: ((id: number) -> vector?)?
-- Called as a skull arrives over a body, and as one bursts over its body killed: its Lich (0 for a line's skull) and
-- where.
doomFx.OnLanded = nil :: ((casterId: number, at: Vector3) -> ())?
doomFx.OnPopped = nil :: ((casterId: number, at: Vector3) -> ())?

local UP = Vector3.yAxis
local Skull = lichRigs.Skull

local Tune = table.freeze({
	LAND = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(5, 7),
		Pixels = NumberRange.new(3, 5),
		Shade = NumberRange.new(2, 3),
	},
	POP = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(8, 11),
		Shards = NumberRange.new(14, 20),
		Slit = NumberRange.new(3, 4),
		DarkSlit = NumberRange.new(1, 2),
		Pixels = NumberRange.new(7, 10),
		Shade = NumberRange.new(3, 5),
		Soul = NumberRange.new(5, 7),
		Motes = NumberRange.new(8, 12),
		Afterglow = NumberRange.new(1, 1),
		Glints = NumberRange.new(6, 9),
	},
	-- Its body killed, the skull swells POP_SWELL bigger over SWELL seconds with its jaw thrown open and shivering
	-- SHIVER of its height, then bursts (`DoomPop`, a light POP_LIGHT strong): its pieces flung out at SHATTER_OUT
	-- studs a second and up at SHATTER_UP, spinning up to SHATTER_SPIN radians a second, falling at GRAVITY, gone
	-- over SHATTER seconds.
	SWELL = 0.1,
	POP_SWELL = 0.45,
	SHIVER = 0.03,
	POP_LIGHT = 0.9,
	SHATTER = 0.5,
	SHATTER_OUT = NumberRange.new(12, 22),
	SHATTER_UP = NumberRange.new(10, 18),
	SHATTER_SPIN = 14,
	GRAVITY = 70,
	-- The skull is HEIGHT_SHARE of its body's height tall (never under SMALLEST or over BIGGEST of the model), and
	-- hangs GAP of its own height over the body's head. A line's skulls are LINE_SHARE of that.
	HEIGHT_SHARE = 0.62,
	SMALLEST = 0.36,
	BIGGEST = 1.5,
	GAP = 0.3,
	LINE_SHARE = 0.6,
	-- It follows its body on a spring (FOLLOW a second), bobs BOB of its height at BOB_RATE, and nods NOD radians.
	FOLLOW = 14,
	BOB = 0.07,
	BOB_RATE = 2.1,
	NOD = 0.09,
	-- The chevron bobs CHEVRON of the skull's height at CHEVRON_RATE, under the skull's own.
	CHEVRON = 0.05,
	CHEVRON_RATE = 4.2,
	-- Moving to the next body: FLIGHT seconds on an arc ARC of the way's length high (at least ARC_LEAST studs),
	-- turning over once; coming in it drops from DROP of its height over where it will hang.
	FLIGHT = 0.42,
	ARC = 0.35,
	ARC_LEAST = 4,
	DROP = 1.6,
	APPEAR = 0.3,
	-- The jaw: thrown open as the skull arrives and snapped shut SNAP seconds later; and every CHATTER_EVERY seconds
	-- or so it chatters CHATTERS times, CHATTER_SECONDS a snap, CHATTER_OPEN of its swing.
	SNAP = 0.16,
	CHATTER_EVERY = NumberRange.new(2.6, 5),
	CHATTERS = 3,
	CHATTER_SECONDS = 0.11,
	CHATTER_OPEN = 0.55,
	-- A line's skulls come in LINE_STAGGER apart, LINE_MOST of them at the most.
	LINE_STAGGER = 0.05,
	LINE_MOST = 10,
	-- A pixel falls from a hanging skull this often a second.
	DRIP_RATE = 1.4,
	-- The aura (sizes and spots at an avatar's size, grown with its torso): a box round the torso and what it throws a
	-- second; one under the feet, FEET_DOWN under the root, and its mist a second; one at each hand, HAND_DOWN under
	-- the arm's middle; and the light, AURA_LIGHT bright breathing AURA_BREATH of that at AURA_BREATH_HZ.
	AURA_SIZE = Vector3.new(4.2, 4, 3),
	AURA = table.freeze({ Shade = 4, Wisps = 10, Flames = 22, Motes = 5 } :: { [string]: number }),
	FEET_SIZE = Vector3.new(5, 0.2, 5),
	FEET_DOWN = 2.9,
	FEET = table.freeze({ Mist = 2.5 } :: { [string]: number }),
	HAND_SIZE = Vector3.new(0.8, 0.5, 0.8),
	HAND_DOWN = 1.05,
	HAND = table.freeze({ Flames = 14, Motes = 3 } :: { [string]: number }),
	-- The glide: a box at each leg's end, TOE_DOWN under the leg's middle, and what it throws a second, standing
	-- (TOES) and on top of that at full speed (WAKE, SPEED studs a second; its mist at the feet FEET_MOVING more). Its
	-- cues' bursts (GLIDE_LAND, GLIDE_HOP, GLIDE_PUSH): a landing at LAND_SIZE to LAND_SIZE_MOST (by how hard), a hop
	-- and a push at SMALL_SIZE, the push PUSH_BACK behind the feet and thrown back up along PUSH_UP.
	TOE_SIZE = Vector3.new(0.7, 0.3, 0.7),
	TOE_DOWN = 0.85,
	TOES = table.freeze({ Flames = 7, Drip = 3 } :: { [string]: number }),
	WAKE = table.freeze({ Wisps = 14, Motes = 6 } :: { [string]: number }),
	SPEED = 22,
	FEET_MOVING = 3,
	GLIDE_LAND = table.freeze({
		Mist = NumberRange.new(5, 7),
		Wisps = NumberRange.new(6, 9),
		Motes = NumberRange.new(4, 6),
	}),
	GLIDE_HOP = table.freeze({
		Mist = NumberRange.new(3, 4),
		Wisps = NumberRange.new(3, 5),
		Motes = NumberRange.new(2, 3),
	}),
	GLIDE_PUSH = table.freeze({
		Mist = NumberRange.new(2, 3),
		Wisps = NumberRange.new(4, 6),
		Motes = NumberRange.new(1, 2),
	}),
	LAND_SIZE = 0.75,
	LAND_SIZE_MOST = 1.5,
	SMALL_SIZE = 0.5,
	PUSH_BACK = 0.8,
	PUSH_UP = 0.6,
	AURA_LIGHT = 0.28,
	AURA_BREATH = 0.25,
	AURA_BREATH_HZ = 0.6,
	AURA_RANGE = 19,
	-- A camera this near the wearer's head (times its size) is its own first person: its eye is inside the aura, so
	-- nothing is thrown round it (EquipmentWearController's rule for the champions' auras); so is one past HIDDEN of
	-- its head's first-person fade, as a shake or a cast's lean carries the camera off the head.
	FIRST_PERSON = 1.5,
	HIDDEN = 0.5,
})

type TSkull = {
	Rig: lichFx.TRig?,
	CasterId: number,
	BodyId: number,
	Share: number,
	-- Where it is drawn, and how big.
	At: Vector3,
	Scale: number,
	-- os.clock it came to this body, where from (nil: it appears over it) and when it gets there.
	MovedAt: number,
	From: Vector3?,
	ArrivesAt: number,
	HasLanded: boolean,
	NextChatterAt: number,
	ChatterAt: number,
	Until: number,
	Drip: lichFx.TRider?,
	IsShown: boolean,
	Seed: number,
	-- Its body killed: when it began to burst (nil: not), and each piece's flight once it has.
	PoppedAt: number?,
	Velocities: { Vector3 },
	Spins: { Vector3 },
}

type TAura = {
	Torso: BasePart,
	Head: BasePart?,
	Root: BasePart?,
	Arms: { BasePart },
	Legs: { BasePart },
	Scale: number,
	Rider: lichFx.TRider?,
	Feet: lichFx.TRider?,
	Hands: { lichFx.TRider },
	-- At each leg's end: the toes' fire and drip, and the wake (the same spot, another template).
	Toes: { lichFx.TRider },
	Wakes: { lichFx.TRider },
	Light: PointLight,
	Seed: number,
	-- Kept on and not drawn (Hold).
	IsHeld: boolean?,
	-- Its colours as its wearer painted it (auraPaint, the COLORS pass), nil for its own: every rider wears it.
	Paint: fxPaint.TPaint?,
}

-- The skull each Lich's passive hangs, and the skulls of the lines (by body).
local marks: { [number]: TSkull } = {}
local lines: { [number]: TSkull } = {}
-- Skulls bursting over their bodies killed, theirs no more.
local popping: { TSkull } = {}
local auras: { [Model]: TAura } = {}
local turns: { CFrame } = table.create(#Skull.Bones, CFrame.identity)
local random = Random.new()

local JAW = 0
local CHEVRON = 0
for index, bone in Skull.Bones do
	if bone.Name == "Jaw" then JAW = index end
	if bone.Name == "Chevron" then CHEVRON = index end
end

local function newSkull(casterId: number, bodyId: number, share: number, from: Vector3?, delay: number): TSkull
	local now = os.clock() + delay
	return {
		Rig = lichFx.NewRig("DoomSkull", Skull.Bones),
		CasterId = casterId,
		BodyId = bodyId,
		Share = share,
		At = from or Vector3.zero,
		Scale = 0,
		MovedAt = now,
		From = from,
		ArrivesAt = now + (if from then Tune.FLIGHT else Tune.APPEAR),
		HasLanded = false,
		NextChatterAt = now + random:NextNumber(Tune.CHATTER_EVERY.Min, Tune.CHATTER_EVERY.Max),
		ChatterAt = -math.huge,
		Until = math.huge,
		Drip = nil,
		IsShown = true,
		Seed = random:NextNumber(0, 10),
		PoppedAt = nil,
		Velocities = {},
		Spins = {},
	}
end

local function release(skull: TSkull)
	if skull.Rig then lichFx.DropRig(skull.Rig) end
	if skull.Drip then lichFx.Unride(skull.Drip, 0) end
end

-- `skull` starts to burst: one that was never seen over its body only goes.
local function pop(skull: TSkull, now: number)
	if not skull.HasLanded or not skull.IsShown or not skull.Rig then
		release(skull)
		return
	end
	skull.PoppedAt = now
	popping[#popping + 1] = skull
end

-- The Doom mark of Lich `casterId` hangs over body `bodyId` now (0: over none).
function doomFx.Mark(casterId: number, bodyId: number)
	local skull = marks[casterId]
	if bodyId == 0 then
		if skull then release(skull) end
		marks[casterId] = nil
		return
	end

	local from = if skull and skull.IsShown and skull.HasLanded then skull.At else nil
	if skull then release(skull) end
	marks[casterId] = newSkull(casterId, bodyId, 1, from, 0)
end

-- Bodies `bodyIds` are Doomed for `seconds`: a small skull over each, the first LINE_MOST of them, one after another.
function doomFx.Line(bodyIds: { number }, seconds: number)
	local count = 0
	for _, bodyId in bodyIds do
		if lines[bodyId] or count >= Tune.LINE_MOST then continue end
		local skull = newSkull(0, bodyId, Tune.LINE_SHARE, nil, count * Tune.LINE_STAGGER)
		skull.Until = os.clock() + seconds
		lines[bodyId] = skull
		count += 1
	end
end

-- Body `bodyId` is killed: every skull over it bursts (the passive's next body is its own word).
function doomFx.BodyGone(bodyId: number)
	local now = os.clock()
	for casterId, skull in marks do
		if skull.BodyId ~= bodyId then continue end
		marks[casterId] = nil
		pop(skull, now)
	end
	local skull = lines[bodyId]
	if not skull then return end
	lines[bodyId] = nil
	pop(skull, now)
end

-- Every skull goes: a new run.
function doomFx.Clear()
	for _, skull in popping do
		release(skull)
	end
	table.clear(popping)
	for _, skull in marks do
		release(skull)
	end
	for _, skull in lines do
		release(skull)
	end
	table.clear(marks)
	table.clear(lines)
end

local function setShown(skull: TSkull, isShown: boolean)
	if skull.IsShown == isShown then return end
	skull.IsShown = isShown
	local rig = skull.Rig
	if rig then rig.Model.Parent = if isShown then lichFx.Folder() else nil end
end

-- How far open the jaw is (0 to 1) `now`: thrown open as it arrives, chattering now and then.
local function jawOpen(skull: TSkull, now: number): number
	local sinceLanding = now - skull.ArrivesAt
	if sinceLanding >= 0 and sinceLanding < Tune.SNAP then return 1 - (sinceLanding / Tune.SNAP) ^ 3 end
	if sinceLanding < 0 then return math.clamp(1 + sinceLanding / 0.12, 0, 1) end

	if now >= skull.NextChatterAt then
		skull.ChatterAt = now
		skull.NextChatterAt = now + random:NextNumber(Tune.CHATTER_EVERY.Min, Tune.CHATTER_EVERY.Max)
	end
	local chatter = now - skull.ChatterAt
	if chatter < 0 or chatter >= Tune.CHATTERS * Tune.CHATTER_SECONDS then return 0 end
	local beat = (chatter / Tune.CHATTER_SECONDS) % 1
	return Tune.CHATTER_OPEN * math.sin(beat * math.pi)
end

-- One skull's frame. False once it is to go.
local function stepSkull(skull: TSkull, now: number, dt: number, eye: Vector3): boolean
	if now >= skull.Until then return false end
	local age = now - skull.MovedAt
	local frameOf, shapeOf = doomFx.BodyFrame, doomFx.BodyShape
	local ground = if frameOf then frameOf(skull.BodyId) else nil
	local shape = if shapeOf then shapeOf(skull.BodyId) else nil
	if age < 0 or not ground or not shape then
		setShown(skull, false)
		return true
	end
	setShown(skull, true)

	local scale = math.clamp(shape.y * Tune.HEIGHT_SHARE / Skull.Height, Tune.SMALLEST, Tune.BIGGEST) * skull.Share
	local tall = Skull.Height * scale
	local hang = ground.Position + UP * (shape.y + tall * Tune.GAP)
	local share = math.clamp(age / (skull.ArrivesAt - skull.MovedAt), 0, 1)
	local at: Vector3
	local tumble = 0
	local from = skull.From
	if share < 1 and from then
		-- Over in an arc, turning over once on the way, onto its place from above.
		local eased = share * share * (3 - 2 * share)
		local arc = math.max((hang - from).Magnitude * Tune.ARC, Tune.ARC_LEAST)
		at = from:Lerp(hang, eased) + UP * (arc * math.sin(share * math.pi))
		tumble = eased * 2 * math.pi
	elseif share < 1 then
		-- Dropped in from above, growing.
		local eased = 1 - (1 - share) ^ 3
		at = hang + UP * (tall * Tune.DROP * (1 - eased))
		scale *= 0.3 + 0.7 * eased
	else
		local blend = 1 - math.exp(-Tune.FOLLOW * dt)
		at = skull.At:Lerp(hang, blend)
	end
	skull.At = at
	skull.Scale = scale

	if share >= 1 and not skull.HasLanded then
		skull.HasLanded = true
		lichFx.Burst("DoomLand", Tune.LAND, at, -UP, lichFx.Sized(scale * 1.2))
		local onLanded = doomFx.OnLanded
		if onLanded then onLanded(skull.CasterId, at) end
	end

	local rig = skull.Rig
	if not rig then return true end
	local phase = now * Tune.BOB_RATE + skull.Seed
	local bob = math.sin(phase) * tall * Tune.BOB
	local toEye = Vector3.new(eye.X - at.X, 0, eye.Z - at.Z)
	local facing = if toEye.Magnitude > 0.1 then toEye.Unit else Vector3.zAxis
	-- The model's front is its +Z: its frame looks away from the eye so +Z comes at it; its origin is the chevron's
	-- foot, which hangs where `at` is.
	local root = CFrame.lookAt(at + UP * bob, at + UP * bob - facing)
		* CFrame.Angles(math.sin(phase * 0.7) * Tune.NOD - tumble, 0, 0)

	local open = jawOpen(skull, now)
	turns[JAW] = CFrame.fromAxisAngle(Skull.JawAxis, math.rad(Skull.JawLimitDeg) * open)
	turns[CHEVRON] = CFrame.new(
		0,
		(-Skull.ChevronDrop * open + math.sin(now * Tune.CHEVRON_RATE + skull.Seed) * Skull.Height * Tune.CHEVRON)
			* scale,
		0
	)
	lichFx.PoseRig(rig, root, scale, turns)

	if skull.HasLanded then
		local drip = skull.Drip
		if not drip then
			local piece = lichFx.Piece(rig, "Skull")
			drip = if piece then lichFx.Ride("DoomDrip", piece, piece.Size * 0.6, CFrame.identity) else nil
			skull.Drip = drip
		end
		if drip then lichFx.Feed(drip, "Drip", Tune.DRIP_RATE, dt) end
	end
	return true
end

-- A skull bursting over its body killed, where it last hung (the body is a corpse now): it swells and gapes, then
-- bursts and its pieces fly apart and fade. False once they are gone.
local function popSkull(skull: TSkull, now: number, dt: number, eye: Vector3): boolean
	local rig = skull.Rig
	local poppedAt = skull.PoppedAt
	if not rig or not poppedAt then return false end
	local since = now - poppedAt
	local at, scale = skull.At, skull.Scale
	local tall = Skull.Height * scale

	if since < Tune.SWELL then
		local share = since / Tune.SWELL
		local shiver = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
			* (tall * Tune.SHIVER * share)
		local toEye = Vector3.new(eye.X - at.X, 0, eye.Z - at.Z)
		local facing = if toEye.Magnitude > 0.1 then toEye.Unit else Vector3.zAxis
		local root = CFrame.lookAt(at + shiver, at + shiver - facing)
		turns[JAW] = CFrame.fromAxisAngle(Skull.JawAxis, math.rad(Skull.JawLimitDeg) * 1.3)
		turns[CHEVRON] = CFrame.new(0, -Skull.ChevronDrop * scale, 0)
		lichFx.PoseRig(rig, root, scale * (1 + Tune.POP_SWELL * share * share), turns)
		return true
	end

	local frames = rig.Frames
	local velocities, spins = skull.Velocities, skull.Spins
	if #velocities == 0 then
		-- It bursts: the light and the shards out of its middle, and every piece flung out from it.
		local middle = at + UP * (tall * 0.6)
		lichFx.Burst("DoomPop", Tune.POP, middle, UP, lichFx.Sized(scale * 1.3))
		lichFx.Flash(middle, Tune.POP_LIGHT * math.clamp(skull.Share, 0.5, 1), lichFx.VIOLET, 0.35)
		for index, frame in frames do
			local out = frame.Position - middle
			out = if out.Magnitude > 1e-3 then out.Unit else UP
			velocities[index] = out * random:NextNumber(Tune.SHATTER_OUT.Min, Tune.SHATTER_OUT.Max) * scale
				+ UP * random:NextNumber(Tune.SHATTER_UP.Min, Tune.SHATTER_UP.Max) * scale
			spins[index] = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
				* Tune.SHATTER_SPIN
		end
		local onPopped = doomFx.OnPopped
		if onPopped then onPopped(skull.CasterId, middle) end
	end

	local flying = since - Tune.SWELL
	if flying >= Tune.SHATTER then return false end
	for index, frame in frames do
		local velocity = velocities[index] - UP * (Tune.GRAVITY * dt)
		velocities[index] = velocity
		local spin = spins[index]
		local turn = if spin.Magnitude > 1e-3
			then CFrame.fromAxisAngle(spin.Unit, spin.Magnitude * dt)
			else CFrame.identity
		frames[index] = CFrame.new(frame.Position + velocity * dt) * turn * frame.Rotation
	end
	lichFx.Root():BulkMoveTo(rig.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	lichFx.FadeRig(rig, (flying / Tune.SHATTER) ^ 2)
	return true
end

-- Every rider of the aura and its light in its paint (a repaint).
local function paintAura(aura: TAura)
	local paint = aura.Paint
	aura.Light.Color = fxPaint.Color(lichFx.VIOLET, paint)
	if aura.Rider then fxPaint.Apply(aura.Rider.Box, paint) end
	if aura.Feet then fxPaint.Apply(aura.Feet.Box, paint) end
	for _, list in { aura.Hands, aura.Toes, aura.Wakes } do
		for _, rider in list do
			fxPaint.Apply(rider.Box, paint)
		end
	end
end

-- A rider of template `name` on `host` in the aura's paint, nil while the place lacks the template.
local function ride(aura: TAura, name: string, host: BasePart, size: Vector3, offset: CFrame): lichFx.TRider?
	local rider = lichFx.Ride(name, host, size, offset)
	if rider then fxPaint.Apply(rider.Box, aura.Paint) end
	return rider
end

-- What the aura throws from, made once the kit is in the place (until then nothing rides).
local function dress(aura: TAura)
	local scale = aura.Scale
	if not aura.Rider then aura.Rider = ride(aura, "Aura", aura.Torso, Tune.AURA_SIZE * scale, CFrame.identity) end
	local root = aura.Root
	if not aura.Feet and root then
		aura.Feet = ride(aura, "AuraFeet", root, Tune.FEET_SIZE * scale, CFrame.new(0, -Tune.FEET_DOWN * scale, 0))
	end
	if #aura.Hands == 0 then
		for _, arm in aura.Arms do
			local rider = ride(aura, "AuraHand", arm, Tune.HAND_SIZE * scale, CFrame.new(0, -Tune.HAND_DOWN * scale, 0))
			if rider then aura.Hands[#aura.Hands + 1] = rider end
		end
	end
	-- The toes' two templates come in one kit: both are in the place or neither is.
	if #aura.Toes == 0 then
		local toe = CFrame.new(0, -Tune.TOE_DOWN * scale, 0)
		for _, leg in aura.Legs do
			local toes = ride(aura, "GlideToes", leg, Tune.TOE_SIZE * scale, toe)
			if toes then aura.Toes[#aura.Toes + 1] = toes end
			local wake = ride(aura, "GlideWake", leg, Tune.TOE_SIZE * scale, toe)
			if wake then aura.Wakes[#aura.Wakes + 1] = wake end
		end
	end
end

local function undress(aura: TAura)
	if aura.Rider then lichFx.Unride(aura.Rider, 1.8) end
	if aura.Feet then lichFx.Unride(aura.Feet, 2.2) end
	for _, rider in aura.Hands do
		lichFx.Unride(rider, 1)
	end
	for _, rider in aura.Toes do
		lichFx.Unride(rider, 1)
	end
	for _, rider in aura.Wakes do
		lichFx.Unride(rider, 1)
	end
	aura.Light:Destroy()
end

-- The aura on `character`, if any, not drawn while `isHeld`: what it threw lives out its life.
function doomFx.Hold(character: Model, isHeld: boolean)
	local aura = auras[character]
	if not aura or (aura.IsHeld == true) == isHeld then return end
	aura.IsHeld = isHeld
	aura.Light.Enabled = not isHeld
end

-- The Lich Aura on `character` in `paint` (nil: its own colours; auraPaint), or taken off (`isOn` false). Put on again
-- while it is on, it is only repainted.
function doomFx.Aura(character: Model, isOn: boolean, paint: fxPaint.TPaint?)
	local aura = auras[character]
	if aura and isOn then
		if aura.Paint == paint then return end
		aura.Paint = paint
		paintAura(aura)
		return
	end
	if isOn == (aura ~= nil) then return end
	if aura then
		auras[character] = nil
		undress(aura)
		return
	end

	local torso = character:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	local arms = {}
	for _, name in { "Left Arm", "Right Arm" } do
		local arm = character:FindFirstChild(name)
		if arm and arm:IsA("BasePart") then arms[#arms + 1] = arm end
	end
	local legs = {}
	for _, name in { "Left Leg", "Right Leg" } do
		local leg = character:FindFirstChild(name)
		if leg and leg:IsA("BasePart") then legs[#legs + 1] = leg end
	end
	local scale = torso.Size.Y / 2
	local light = Instance.new("PointLight")
	light.Name = "LichAura"
	light.Color = fxPaint.Color(lichFx.VIOLET, paint)
	light.Brightness = Tune.AURA_LIGHT
	light.Range = Tune.AURA_RANGE * scale
	light.Shadows = false
	light.Parent = torso
	local made: TAura = {
		Torso = torso,
		Head = if head and head:IsA("BasePart") then head else nil,
		Root = if root and root:IsA("BasePart") then root else nil,
		Arms = arms,
		Legs = legs,
		Scale = scale,
		Rider = nil,
		Feet = nil,
		Hands = {},
		Toes = {},
		Wakes = {},
		Light = light,
		Seed = random:NextNumber(0, 10),
		Paint = paint,
	}
	dress(made)
	auras[character] = made
end

-- What a Lich's glide does as it hops off the floor, lands or pushes off from a stand (BodyPoseController's
-- GlideCued): the mist under it blown out, at a size by how hard (0 to 1), in the aura's paint.
function doomFx.GlideCue(character: Model, cue: string, strength: number)
	local aura = auras[character]
	local root = if aura then aura.Root else nil
	if not aura or not root then return end

	local scale = aura.Scale
	local floor = lichFx.Floor(root.Position - UP * (Tune.FEET_DOWN * scale))
	local counts, at, up, size
	if cue == "Land" then
		counts, at, up = Tune.GLIDE_LAND, floor, UP
		size = (Tune.LAND_SIZE + (Tune.LAND_SIZE_MOST - Tune.LAND_SIZE) * strength) * scale
	elseif cue == "Hop" then
		counts, at, up, size = Tune.GLIDE_HOP, floor, UP, Tune.SMALL_SIZE * scale
	elseif cue == "Push" then
		-- Behind its way, which a body facing its aim need not face.
		local velocity = root.AssemblyLinearVelocity
		local back = Vector3.new(-velocity.X, 0, -velocity.Z)
		if back.Magnitude < 1e-3 then return end
		back = back.Unit
		counts, at, up = Tune.GLIDE_PUSH, floor + back * (Tune.PUSH_BACK * scale), (back + UP * Tune.PUSH_UP).Unit
		size = Tune.SMALL_SIZE * scale
	else
		return
	end

	lichFx.Painted(aura.Paint, function()
		lichFx.Burst("GlideLand", counts, at, up, lichFx.Sized(size))
	end)
end

function doomFx.Step(dt: number, timeScale: number)
	local now = os.clock()
	local eye = lichFx.Eye()
	for casterId, skull in marks do
		if stepSkull(skull, now, dt, eye) then continue end
		marks[casterId] = nil
		release(skull)
	end
	for bodyId, skull in lines do
		if stepSkull(skull, now, dt, eye) then continue end
		lines[bodyId] = nil
		release(skull)
	end
	for index = #popping, 1, -1 do
		local skull = popping[index]
		if popSkull(skull, now, dt, eye) then continue end
		popping[index] = popping[#popping]
		popping[#popping] = nil
		release(skull)
	end

	for character, aura in auras do
		if not character.Parent then
			auras[character] = nil
			undress(aura)
			continue
		end
		if aura.IsHeld then continue end
		-- The kit came into the place after the aura was put on.
		if not aura.Rider or not aura.Feet or #aura.Hands == 0 or #aura.Toes == 0 then dress(aura) end
		local breath = math.sin((now + aura.Seed) * Tune.AURA_BREATH_HZ * 2 * math.pi)
		aura.Light.Brightness = Tune.AURA_LIGHT * (1 + Tune.AURA_BREATH * breath)

		local head = aura.Head
		if head and head.LocalTransparencyModifier > Tune.HIDDEN then continue end
		if head and (head.Position - eye).Magnitude < Tune.FIRST_PERSON * aura.Scale then continue end
		local root = aura.Root
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local moving = math.clamp(Vector3.new(velocity.X, 0, velocity.Z).Magnitude / (Tune.SPEED * aura.Scale), 0, 1)
		local rider = aura.Rider
		if rider then
			for layer, rate in Tune.AURA do
				lichFx.Feed(rider, layer, rate, dt)
			end
		end
		local feet = aura.Feet
		if feet then
			for layer, rate in Tune.FEET do
				lichFx.Feed(feet, layer, rate + Tune.FEET_MOVING * moving, dt)
			end
		end
		for _, toes in aura.Toes do
			for layer, rate in Tune.TOES do
				lichFx.Feed(toes, layer, rate, dt)
			end
		end
		if moving > 0 then
			for _, wake in aura.Wakes do
				for layer, rate in Tune.WAKE do
					lichFx.Feed(wake, layer, rate * moving, dt)
				end
			end
		end
		for _, hand in aura.Hands do
			for layer, rate in Tune.HAND do
				lichFx.Feed(hand, layer, rate, dt)
			end
		end
	end
	lichFx.Step(timeScale)
end

return doomFx
