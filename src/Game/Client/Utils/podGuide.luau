-- The way to this player's own pod in a rest (PodController): arrows on the floor from their feet to the foot of its
-- ramp, round the pod when it stands in the way, each one picture in the ground warnings' language
-- (Assets/effects/podguide/guide_arrow.py, VFX.md 100) laid as one Texture on one flat part. Each arrow keeps its
-- distance along the way from the ramp, so the trail stays put while it is walked: arrows passed are picked up, new
-- ones come in at the far end, and a light runs down it toward the pod. Taken in (the player sits in it), what is left
-- pours in at its door; let go, it fades where it lies. Local to this client. It plays no sound (the user's,
-- 2026-12-19).
-- The same trail leads to a thing with no door too (NewRound: the tutorial's crystal to shoot): straight from the player
-- to so far short of it whatever side they come from, and swung round their feet onto another (Aim); or round what is
-- in the way, by the corners its owner keeps up (Corners: goalGuide's, for a run's missions and events). Several out at
-- once never lie over each other: one begins where its way parts from those before it in its Row.
-- On os.clock, as the rest's pods: it runs while the match is held.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
-- Through PlayerScripts, the copy that runs: fxBudget requires a controller.
local floorMap = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorMap)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local frameLabel = require(script.Parent.Parent.Parent.GlobalClient.Utils.frameLabel)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local podGuide = {}

-- The arrow's picture (guide_arrow.py's numbers): its image and its size in studs.
local ARROW = table.freeze({
	IMAGE = "rbxassetid://97160171812538",
	WIDTH = 4.2,
	DEPTH = 3.75,
})
-- The house sprite (Assets/effects/pistol/images.json, VFX.md 30).
local BLOCK = "rbxassetid://89149759592651"
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local PARKED = CFrame.new(0, -500, 0)

local Tune = table.freeze({
	-- The way, in the pod's flat frame (its door along its LookVector): it ends RAMP_END studs in front of the pod's
	-- middle (the ramp's foot, dropPodRig's RampFoot 5.6, and a step), and goes round on a circle of that radius when
	-- the straight line from the player would come within BODY of the middle.
	RAMP_END = 7,
	BODY = 5.4,
	-- An arrow every SPACING studs along it, at most MAX of them (the nearest to the player); the nearest is at least
	-- AHEAD in front of them, one nearer is picked up. The arrow at the ramp's end turns to face the door, the ones
	-- within TURN_STUDS of it part way.
	SPACING = 3.4,
	MAX = 10,
	AHEAD = 2.2,
	TURN_STUDS = 5,
	-- Each lies LIFT over the floor found under it (searched from FLOOR_FROM over the higher of the player and the pod,
	-- FLOOR_SEARCH down), THICKNESS thick; it moves to a new spot on an ease (FOLLOW seconds to close two thirds) and
	-- is cast again once its spot has moved RECAST studs.
	LIFT = 0.07,
	THICKNESS = 0.1,
	FLOOR_FROM = 8,
	FLOOR_SEARCH = 30,
	-- Where its owner knows the floor (FloorAt), it is looked for from this far over that, as far under it.
	FLOOR_NEAR = 2.5,
	FOLLOW = 0.08,
	RECAST = 0.3,
	-- Within SETTLED studs of its spot it stands on it, so an arrow at rest is written no more.
	SETTLED = 0.02,
	-- One at rest is drawn again once its spot or its facing has moved this much.
	STILL = 0.01,
	-- Dealt in from the player's end one after another, DEAL_EVERY apart, each landing as a warning does: POP its size
	-- and white-hot at POP_AT, settling by SETTLE into its hue. Its colour is GLOW past 1 at rest (a Texture's colour
	-- glows past 1, VFX.md 33), GLOW_POP on its pop.
	DEAL_EVERY = 0.05,
	POP = 1.3,
	POP_AT = 0.08,
	SETTLE = 0.26,
	TINT_SETTLE = 0.34,
	GLOW = 1.35,
	GLOW_POP = 2.4,
	-- The light down the trail: one pass every WAVE seconds, each arrow WAVE_LAG of a pass after the one behind it, lit
	-- for LIT_SHARE of a pass, hopping HOP studs up, swelling by SWELL, whitening by LIT_TINT and glowing to GLOW_LIT.
	WAVE = 1.15,
	WAVE_LAG = 0.085,
	LIT_SHARE = 0.3,
	HOP = 0.45,
	SWELL = 0.16,
	LIT_TINT = 0.65,
	GLOW_LIT = 2.1,
	-- Picked up: up PICK_RISE, swelling by PICK_SWELL, white, gone in PICK seconds, throwing PICK_PIXELS glowing pixels.
	PICK = 0.32,
	PICK_RISE = 2.2,
	PICK_SWELL = 0.45,
	PICK_PIXELS = 6,
	-- Poured in at the door when the player sits: the arrows nearest it first, RUSH_EVERY apart, each pulled in over
	-- RUSH accelerating and lifted to the door, whitening from RUSH_TINT, the last landing with POUR_PIXELS pixels.
	RUSH = 0.4,
	RUSH_EVERY = 0.045,
	RUSH_TINT = 0.4,
	POUR_PIXELS = 10,
	-- Swung onto another thing (Aim): each arrow turned about the player's feet, SWING seconds to close two thirds and
	-- SWING_LAG more for each one further out, so the trail whips round from the feet, for SWING_SECONDS; whitened by
	-- SWING_TINT as it goes. The ones it gains come in SWING_DEAL after.
	SWING = 0.055,
	SWING_LAG = 0.009,
	SWING_SECONDS = 0.75,
	SWING_TINT = 0.8,
	SWING_DEAL = 0.18,
	-- Two ways are apart, each with arrows of its own, once this far from each other (an arrow and some floor); where
	-- they part is looked for every PART_LOOK studs, PART_EVERY seconds apart.
	APART = 5.5,
	PART_LOOK = 1.7,
	PART_EVERY = 0.1,
	-- Calling: a white swell runs out along it from the player, nothing of it going away.
	CALL_SWELL = 0.3,
	-- Let go: shrinking to FADE_SCALE and gone in FADE seconds.
	FADE = 0.25,
	FADE_SCALE = 0.55,
	-- Written only when a value moves a step: size in hundredths, colour and see-through in STEPS.
	STEPS = 32,
	-- A frame's step is taken as at most this long (a hitch).
	MAX_STEP = 0.1,
})

type TLeave = "Pick" | "Rush" | "Fade"

-- A pooled arrow, with what it last drew: a write at rest is a write for nothing.
type TArrow = {
	Part: Part,
	Texture: Texture,
	Frame: CFrame,
	Scale: number,
	Color: Color3,
	Transparency: number,
}

-- One place on the trail, `Index` spacings out from the ramp's end.
type TSlot = {
	Index: number,
	Arrow: TArrow,
	-- os.clock it starts to come in (dealt in turn).
	ArriveAt: number,
	Leave: TLeave?,
	LeaveAt: number,
	-- Where it is drawn and faces (eased toward its spot on the way), the floor under it, and where that was cast.
	At: Vector3?,
	Forward: Vector3,
	Floor: Vector3,
	Normal: Vector3,
	CastAt: Vector3?,
	-- What it last drew, for leaving from there; and whether that was at rest, where it lies now.
	Lit: number,
	IsResting: boolean,
}

-- One straight stretch of a way with corners: its end nearer the thing, its end nearer the player, the way out from the
-- one to the other (flat) and how long it is.
type TLeg = { From: Vector3, To: Vector3, Unit: Vector3, Length: number }

-- The way as it stands this frame: the pod's middle, its door's way and its side, where the player stands, the arc
-- round the pod (Sign the side it goes round, ArcLength how far along it, 0: none) and the straight line on from its
-- end to the player (flat, at the pod's middle's height).
type TPath = {
	Middle: Vector3,
	Front: Vector3,
	Side: Vector3,
	Sign: number,
	ArcLength: number,
	From: Vector3,
	LineStart: Vector3,
	LineUnit: Vector3,
	Length: number,
	-- The stretches of one with corners, from the player's end in (LegCount of them; 0: it has none).
	Legs: { TLeg },
	LegCount: number,
}

export type TGuide = {
	Door: Vector3,
	-- How far out from the middle the trail ends, whether it ends on the player's side of it whatever side that is (no
	-- door), what the floor is looked for on (nil: the arena), and os.clock it last swung onto another thing.
	Stop: number,
	IsRound: boolean,
	Floor: RaycastParams?,
	SwungAt: number,
	-- Where a round guide's way turns between the player and the thing, the nearest to them first (nil or empty:
	-- nowhere), each on the floor; and the floor's height at a point of the way, nil where its owner knows none.
	Corners: { Vector3 }?,
	FloorAt: ((at: Vector3) -> number?)?,
	-- The most arrows it lays, the trails out with it, the first the one that lies whole (nil: it is alone), how far
	-- out from its end its way parts from theirs and os.clock that was last looked for, and os.clock it last called
	-- (Call).
	Most: number,
	Row: { any }?,
	PartsAt: number,
	PartedAt: number,
	CalledAt: number,
	Color: Color3,
	Pale: Color3,
	GetFrom: () -> Vector3?,
	IsShown: boolean,
	IsDestroyed: boolean,
	Slots: { [number]: TSlot },
	Leaving: { TSlot },
	Path: TPath,
}

-- The trails goalGuide has out now, the first the one that lies whole. A guide with this for its Row lies clear of them
-- all.
podGuide.Row = {} :: { TGuide }

local guides: { TGuide } = {}
local spare: { TArrow } = {}
local folder: Folder? = nil
local pixels: { Attachment } = {}
local pixelEmitters: { ParticleEmitter } = {}
local nextPixels = 1
local connection: RBXScriptConnection? = nil
local lastStep = os.clock()
-- Refilled each step: the parts moved and their CFrames.
local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}

-- Where the arrows live: outside Workspace.Arena (nothing aims at or lands on them).
local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "PodGuide"
	made.Parent = Workspace
	folder = made
	return made
end

local function newArrow(): TArrow
	local part = Instance.new("Part")
	part.Name = "GuideArrow"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(ARROW.WIDTH, Tune.THICKNESS, ARROW.DEPTH)
	part.CFrame = PARKED
	local texture = Instance.new("Texture")
	texture.Face = Enum.NormalId.Top
	texture.Texture = ARROW.IMAGE
	texture.StudsPerTileU = ARROW.WIDTH
	texture.StudsPerTileV = ARROW.DEPTH
	texture.Transparency = 1
	texture.Parent = part
	part.Parent = folderOf()
	return { Part = part, Texture = texture, Frame = PARKED, Scale = 1, Color = texture.Color3, Transparency = 1 }
end

local function park(arrow: TArrow)
	arrow.Transparency = 1
	arrow.Texture.Transparency = 1
	arrow.Frame = PARKED
	arrow.Part.CFrame = PARKED
	table.insert(spare, arrow)
end

-- A point throwing glowing pixels up off the floor, never turned (VFX.md 30).
local function newPixels(index: number)
	local point = Instance.new("Attachment")
	point.Name = `PodGuidePixels{index}`
	point.Parent = Workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = BLOCK
	voxels.Dress(emitter)
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.LightInfluence = 0
	emitter.LightEmission = 1
	emitter.Brightness = 1.6
	emitter.Rotation = NumberRange.new(0)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(40, 40)
	emitter.Speed = NumberRange.new(6, 12)
	emitter.Drag = 5
	emitter.Acceleration = Vector3.new(0, 4, 0)
	emitter.Lifetime = NumberRange.new(0.35, 0.6)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.25, 0.32),
		NumberSequenceKeypoint.new(0.75, 0.24),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = point
	pixels[index] = point
	pixelEmitters[index] = emitter
end

-- Glowing pixels thrown up at `at`: two points taken in turn, as an emitter moved and fired twice in one frame draws
-- one burst.
local function throwPixels(at: Vector3, color: Color3, count: number)
	if #pixels == 0 then
		newPixels(1)
		newPixels(2)
	end
	local index = nextPixels
	nextPixels = nextPixels % #pixels + 1
	local emitter = pixelEmitters[index]
	pixels[index].WorldPosition = at
	emitter.Color = ColorSequence.new(WHITE, color)
	fxBudget.Emit(emitter, count, at)
end

local function follow(dt: number, seconds: number): number
	return 1 - math.exp(-dt / seconds)
end

local function stepped(value: number): number
	return math.round(value * Tune.STEPS) / Tune.STEPS
end

local function glowing(color: Color3, glow: number): Color3
	return Color3.new(color.R * glow, color.G * glow, color.B * glow)
end

-- ===== The way

-- A way with corners, from the player at `from` stretch by stretch to the first point `radius` off the thing.
local function planLegs(path: TPath, corners: { Vector3 }, from: Vector3, radius: number)
	local middle = path.Middle
	local at = from
	local length, count = 0, 0
	local outX, outZ = from.X - middle.X, from.Z - middle.Z
	local isIn = outX * outX + outZ * outZ <= radius * radius
	for index = 1, if isIn then 0 else #corners + 1 do
		local to = corners[index] or middle
		local way = Vector3.new(to.X - at.X, 0, to.Z - at.Z)
		local far = way.Magnitude
		if far < 1e-3 then continue end
		local unit = way / far
		-- Where the stretch comes within `radius` of the thing, if it does.
		local off = Vector3.new(at.X - middle.X, 0, at.Z - middle.Z)
		local along = off:Dot(unit)
		local under = along * along - off:Dot(off) + radius * radius
		local reach = if under >= 0 then -along - math.sqrt(under) else math.huge
		local isLast = reach >= 0 and reach <= far
		local walked = if isLast then reach else far
		count += 1
		local leg = path.Legs[count]
		if not leg then
			leg = { From = at, To = at, Unit = unit, Length = 0 }
			path.Legs[count] = leg
		end
		leg.To, leg.From = at, at:Lerp(to, walked / far)
		leg.Unit, leg.Length = -unit, walked
		length += walked
		path.Front = -unit
		at = to
		if isLast then break end
	end
	path.LegCount = count
	path.Side = UP:Cross(path.Front)
	path.ArcLength = 0
	path.Length = length
end

-- The way from the ramp's end to the player at `from`: straight when that clears the pod, else round it on the side
-- the player is on to where a straight line leaves the circle for them (its tangent, or straight out from a player
-- inside it).
local function plan(guide: TGuide, from: Vector3)
	local path = guide.Path
	local middle, front, side = path.Middle, path.Front, path.Side
	local radius = guide.Stop
	local flatFrom = Vector3.new(from.X, middle.Y, from.Z)
	path.From = from
	path.LegCount = 0
	local corners = guide.Corners
	if guide.IsRound and corners and corners[1] then
		planLegs(path, corners, from, radius)
		return
	end
	if guide.IsRound then
		-- Standing within its end, there is nothing left to walk: no arrow.
		local out = flatFrom - middle
		local away = out.Magnitude
		if away > 1e-3 then front = out / away end
		path.Front, path.Side = front, UP:Cross(front)
		path.ArcLength = 0
		path.LineStart = middle + front * radius
		path.LineUnit = front
		path.Length = math.max(away - radius, 0)
		return
	end
	local finish = middle + front * radius

	-- The nearest the straight line comes to the pod's middle.
	local line = flatFrom - finish
	local length = line.Magnitude
	local t = if length > 1e-3 then math.clamp((middle - finish):Dot(line) / (length * length), 0, 1) else 0
	local isClear = (finish + line * t - middle).Magnitude >= Tune.BODY
	if isClear or length < 1e-3 then
		path.ArcLength = 0
		path.LineStart = finish
		path.LineUnit = if length > 1e-3 then line / length else front
		path.Length = length
		return
	end

	local offset = flatFrom - middle
	local distance = offset.Magnitude
	local angle = math.atan2(offset:Dot(side), offset:Dot(front))
	local sign = if angle >= 0 then 1 else -1
	local tangent = if distance > radius then math.acos(radius / distance) else 0
	local arc = math.max(math.abs(angle) - tangent, 0)
	local leave = middle + (front * math.cos(sign * arc) + side * math.sin(sign * arc)) * radius
	local rest = flatFrom - leave
	local restLength = rest.Magnitude
	path.Sign, path.ArcLength = sign, arc * radius
	path.LineStart = leave
	path.LineUnit = if restLength > 1e-3 then rest / restLength else (leave - middle).Unit
	path.Length = path.ArcLength + restLength
end

-- The point `along` studs out from the ramp's end and the way toward the pod there (flat, at the pod's middle's
-- height; with corners, at about the floor's): the first stretch turned to face the door.
local function pointAt(guide: TGuide, along: number): (Vector3, Vector3)
	local path = guide.Path
	local at, forward
	if path.LegCount > 0 then
		local left = along
		local leg = path.Legs[path.LegCount]
		for index = path.LegCount - 1, 1, -1 do
			if left <= leg.Length then break end
			left -= leg.Length
			leg = path.Legs[index]
		end
		at = leg.From:Lerp(leg.To, math.min(left / math.max(leg.Length, 1e-3), 1))
		forward = -leg.Unit
	elseif along <= path.ArcLength then
		local angle = path.Sign * along / guide.Stop
		local cosA, sinA = math.cos(angle), math.sin(angle)
		at = path.Middle + (path.Front * cosA + path.Side * sinA) * guide.Stop
		-- Back along the circle, toward the ramp's end.
		forward = (path.Front * sinA - path.Side * cosA) * path.Sign
	else
		at = path.LineStart + path.LineUnit * (along - path.ArcLength)
		forward = -path.LineUnit
	end

	local turn = 1 - math.clamp(along / Tune.TURN_STUDS, 0, 1)
	if turn > 0 then
		local blended = forward:Lerp(-path.Front, turn)
		if blended.Magnitude > 1e-3 then forward = blended.Unit end
	end

	return at, forward
end

-- How near (flat, squared) `at` comes to `path`.
local function nearTo(path: TPath, at: Vector3): number
	local least = math.huge
	for index = 1, math.max(path.LegCount, 1) do
		local start, unit, length = path.LineStart, path.LineUnit, path.Length - path.ArcLength
		if path.LegCount > 0 then
			local leg = path.Legs[index]
			start, unit, length = leg.From, leg.Unit, leg.Length
		end
		local x, z = at.X - start.X, at.Z - start.Z
		local along = math.clamp(x * unit.X + z * unit.Z, 0, math.max(length, 0))
		x -= unit.X * along
		z -= unit.Z * along
		least = math.min(least, x * x + z * z)
	end
	return least
end

-- How far out from its end `guide`'s way, just planned, parts from those before it in its row (math.huge: from the
-- player's feet on; under 0: not within a trail's length of them, so none of it is laid yet). Counted from its end, in
-- steps from there, it stands still while the way is walked.
local function partOf(guide: TGuide): number
	local row = guide.Row
	if not row or row[1] == guide or not row[1] then return math.huge end
	local length = guide.Path.Length
	local first = math.max(length - Tune.MAX * Tune.SPACING, 0) // Tune.PART_LOOK * Tune.PART_LOOK
	for out = first, length, Tune.PART_LOOK do
		local at = pointAt(guide, out)
		for _, other in row do
			if other == guide then break end
			if nearTo(other.Path, at) < Tune.APART * Tune.APART then
				return if out == first and first > 0 then -math.huge else out - Tune.PART_LOOK
			end
		end
	end
	return math.huge
end

-- The floor under `at`, and its normal.
local function floorUnder(guide: TGuide, at: Vector3): (Vector3, Vector3)
	local floorAt = guide.FloorAt
	local known = if floorAt then floorAt(at) else nil
	if known then
		local over = Vector3.new(at.X, known + Tune.FLOOR_NEAR, at.Z)
		-- Read off the grid where it is level (a ray each, of every arrow of every trail, was 9 to 13 ms of a phone's).
		local near, normal = floorMap.Under(over, Tune.FLOOR_NEAR * 2, guide.Floor)
		if near and normal.Y > 0.3 then return near, normal end
		return Vector3.new(at.X, known, at.Z), UP
	end
	local top = math.max(guide.Path.Middle.Y, guide.Path.From.Y) + Tune.FLOOR_FROM
	local hit = sightCast(Vector3.new(at.X, top, at.Z), Vector3.new(0, -Tune.FLOOR_SEARCH, 0), guide.Floor)
	if not hit then return Vector3.new(at.X, guide.Path.Middle.Y, at.Z), UP end
	return hit.Position, if hit.Normal.Y > 0.3 then hit.Normal else UP
end

-- ===== The slots

-- Takes `slot` off the trail to leave as `kind` from `at`. Returns whether it leaves on screen: one still waiting to
-- come in was never drawn, so it goes back to the spares.
local function release(guide: TGuide, slot: TSlot, kind: TLeave, at: number): boolean
	guide.Slots[slot.Index] = nil
	if os.clock() < slot.ArriveAt or not slot.At then
		park(slot.Arrow)
		return false
	end
	slot.Leave = kind
	slot.LeaveAt = at
	table.insert(guide.Leaving, slot)
	return true
end

-- The place furthest out on the way as planned, AHEAD of the player's feet (0: none).
local function topOf(guide: TGuide): number
	local reach = guide.Path.Length - Tune.AHEAD
	return if reach >= 0 then math.floor(reach / Tune.SPACING) + 1 else 0
end

-- Every arrow out let go where it lies.
local function fadeAll(guide: TGuide)
	local now = os.clock()
	for _, slot in guide.Slots do
		release(guide, slot, "Fade", now)
	end
end

-- Which slots the trail wants for where the player stands now: the nearest MAX between them and the ramp's end. New
-- ones come in; ones passed are picked up and ones past the far end fade. `isDeal` deals every new one in turn from
-- the player's end (the trail coming out) instead of one at a time as it is walked, the first `after` seconds on.
local function place(guide: TGuide, isDeal: boolean, after: number?)
	local from = guide.GetFrom()
	if not from then return end
	plan(guide, from)
	local now = os.clock()
	if isDeal or now >= guide.PartedAt + Tune.PART_EVERY then
		guide.PartsAt, guide.PartedAt = partOf(guide), now
	end
	local walked = topOf(guide)
	local top = math.min(walked, math.max(guide.PartsAt // Tune.SPACING + 1, 0))
	local bottom = math.max(1, top - guide.Most + 1)
	for index, slot in guide.Slots do
		if index > walked then
			if release(guide, slot, "Pick", now) then
				throwPixels(slot.Floor + UP * 0.4, guide.Color, Tune.PICK_PIXELS)
			end
		elseif index > top or index < bottom then
			release(guide, slot, "Fade", now)
		end
	end

	local dealt = 0
	for index = top, bottom, -1 do
		if guide.Slots[index] then continue end
		local delay = if isDeal then (after or 0) + dealt * Tune.DEAL_EVERY else 0
		guide.Slots[index] = {
			Index = index,
			Arrow = table.remove(spare) or newArrow(),
			ArriveAt = now + delay,
			Leave = nil,
			LeaveAt = 0,
			At = nil,
			Forward = -guide.Path.Front,
			Floor = Vector3.zero,
			Normal = UP,
			CastAt = nil,
			Lit = 0,
			IsResting = false,
		}
		dealt += 1
	end
end

-- Writes `arrow` as asked, each value only when it moved a step.
local function draw(arrow: TArrow, frame: CFrame, scale: number, color: Color3, transparency: number)
	local size = math.round(math.max(scale, 0.01) * 100) / 100
	if size ~= arrow.Scale then
		arrow.Scale = size
		arrow.Part.Size = Vector3.new(ARROW.WIDTH * size, Tune.THICKNESS, ARROW.DEPTH * size)
		arrow.Texture.StudsPerTileU = ARROW.WIDTH * size
		arrow.Texture.StudsPerTileV = ARROW.DEPTH * size
	end
	if color ~= arrow.Color then
		arrow.Color = color
		arrow.Texture.Color3 = color
	end
	local clear = stepped(transparency)
	if clear ~= arrow.Transparency then
		arrow.Transparency = clear
		arrow.Texture.Transparency = clear
	end
	if frame == arrow.Frame then return end
	arrow.Frame = frame
	local count = #movedParts + 1
	movedParts[count] = arrow.Part
	movedFrames[count] = frame
end

local function frameOf(at: Vector3, normal: Vector3, forward: Vector3, lift: number): CFrame
	local along = forward - normal * forward:Dot(normal)
	along = if along.Magnitude > 1e-3 then along.Unit else forward
	-- +Z toward the pod: the picture's top row lies at +Z.
	return CFrame.fromMatrix(at + normal * (Tune.LIFT + Tune.THICKNESS / 2 + lift), normal:Cross(along), normal)
end

-- An arrow at `last` swung toward `spot` about the player at `from`, `ease` of the way round and in or out: where it is
-- now, and the way out from them there. Nil too near them to have a side.
local function swing(from: Vector3, last: Vector3, spot: Vector3, ease: number): (Vector3?, Vector3)
	local lastX, lastZ = last.X - from.X, last.Z - from.Z
	local spotX, spotZ = spot.X - from.X, spot.Z - from.Z
	local lastOut, spotOut = math.sqrt(lastX * lastX + lastZ * lastZ), math.sqrt(spotX * spotX + spotZ * spotZ)
	if lastOut < 0.5 or spotOut < 0.5 then return nil, UP end
	local angle = math.atan2(lastZ, lastX)
	local gap = (math.atan2(spotZ, spotX) - angle + math.pi) % (2 * math.pi) - math.pi
	angle += gap * ease
	local out = lastOut + (spotOut - lastOut) * ease
	local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
	return Vector3.new(from.X, spot.Y, from.Z) + way * out, way
end

-- The slots on the trail: coming in as a warning lands, easing to their spots, the light running down them.
local function stepSlots(guide: TGuide, now: number, dt: number)
	local wave = now / Tune.WAVE
	local ease = follow(dt, Tune.FOLLOW)
	local swung = (now - guide.SwungAt) / Tune.SWING_SECONDS
	local called = now - guide.CalledAt
	local isCalling = called < Tune.TINT_SETTLE + guide.Most * Tune.DEAL_EVERY
	local top = 0
	if swung < 1 or isCalling then
		for index in guide.Slots do
			top = math.max(top, index)
		end
	end
	for index, slot in guide.Slots do
		local age = now - slot.ArriveAt
		if age < 0 then continue end
		-- Easing to its spot as the way swings, standing on it once there.
		local spot, forward = pointAt(guide, (index - 1) * Tune.SPACING)
		local at = spot
		local last = slot.At
		if last then
			if (spot - last).Magnitude > Tune.SETTLED then at = last:Lerp(spot, ease) end
			local turned = slot.Forward:Lerp(forward, ease)
			if (forward - slot.Forward).Magnitude > Tune.SETTLED and turned.Magnitude > 1e-3 then
				forward = turned.Unit
			end
			if swung < 1 then
				local share = follow(dt, Tune.SWING + Tune.SWING_LAG * (top - index))
				local swept, way = swing(guide.Path.From, last, spot, share)
				if swept then
					at, forward = swept, way
				end
			end
		end
		local isMoved = last == nil
			or (at - last).Magnitude > Tune.STILL
			or (forward - slot.Forward).Magnitude > Tune.STILL
		-- The light passing: a sharp lift falling off over its share of the pass.
		local phase = (wave + index * Tune.WAVE_LAG) % 1
		local lit = if phase < Tune.LIT_SHARE then 1 - phase / Tune.LIT_SHARE else 0
		lit = stepped(lit * lit)
		-- Most of a trail, most of the time: drawn as it lies already.
		if slot.IsResting and not isMoved and lit == 0 and swung >= 1 and not isCalling then continue end
		slot.IsResting = lit == 0 and age >= Tune.TINT_SETTLE and swung >= 1 and not isCalling

		slot.At, slot.Forward = at, forward
		local castAt = slot.CastAt
		if not castAt or (castAt - at).Magnitude > Tune.RECAST then
			slot.CastAt = at
			slot.Floor, slot.Normal = floorUnder(guide, at)
		end

		-- Coming in: past its size and white-hot, settling into its hue.
		local scale, tint, glow = 1, 0, Tune.GLOW
		if age < Tune.POP_AT then
			local t = age / Tune.POP_AT
			scale = Tune.POP * (1 - (1 - t) * (1 - t))
			tint, glow = 1, Tune.GLOW_POP
		elseif age < Tune.SETTLE then
			local t = (age - Tune.POP_AT) / (Tune.SETTLE - Tune.POP_AT)
			scale = Tune.POP + (1 - Tune.POP) * (1 - (1 - t) * (1 - t))
		end
		if age < Tune.TINT_SETTLE then
			local t = math.clamp((age - Tune.POP_AT) / (Tune.TINT_SETTLE - Tune.POP_AT), 0, 1)
			tint = 1 - t
			glow = Tune.GLOW_POP + (Tune.GLOW - Tune.GLOW_POP) * t
		end

		if isCalling then
			local t = (called - (top - index) * Tune.DEAL_EVERY) / Tune.TINT_SETTLE
			if t >= 0 and t < 1 then
				local lift = stepped((1 - t) * (1 - t))
				scale += Tune.CALL_SWELL * lift
				tint = math.max(tint, lift)
				glow = math.max(glow, Tune.GLOW + (Tune.GLOW_POP - Tune.GLOW) * lift)
			end
		end
		if swung < 1 then tint = math.max(tint, stepped(Tune.SWING_TINT * (1 - swung) ^ 2)) end

		slot.Lit = lit
		scale *= 1 + Tune.SWELL * lit
		tint = math.max(tint, Tune.LIT_TINT * lit)
		glow = math.max(glow, Tune.GLOW + (Tune.GLOW_LIT - Tune.GLOW) * lit)
		local hue = if tint >= 0.5
			then guide.Pale:Lerp(WHITE, stepped((tint - 0.5) * 2))
			else guide.Color:Lerp(guide.Pale, stepped(tint * 2))
		draw(slot.Arrow, frameOf(slot.Floor, slot.Normal, forward, Tune.HOP * lit), scale, glowing(hue, glow), 0)
	end
end

-- The slots leaving: picked up (up, swelling, white, gone), poured (pulled in at the door), faded (shrunk where they
-- lay). Each done goes back to the spares.
local function stepLeaving(guide: TGuide, now: number)
	local leaving = guide.Leaving
	for position = #leaving, 1, -1 do
		local slot = leaving[position]
		local elapsed = now - slot.LeaveAt
		if elapsed < 0 then continue end
		local kind = slot.Leave
		local seconds = if kind == "Rush" then Tune.RUSH elseif kind == "Pick" then Tune.PICK else Tune.FADE
		local share = math.min(1, elapsed / seconds)
		local floor, normal, forward = slot.Floor, slot.Normal, slot.Forward
		local frame
		local scale, color, transparency
		if kind == "Rush" then
			-- Accelerating in and lifted to the door, shrinking only at the end so it reads as going INTO it.
			local pull = share * share
			local at = floor:Lerp(guide.Door, pull)
			local toward = guide.Door - floor
			if toward.Magnitude > 1e-3 then forward = toward.Unit end
			frame = frameOf(at, normal, forward, 0)
			scale = 1 - pull * pull * pull
			color =
				glowing(guide.Pale:Lerp(WHITE, stepped(Tune.RUSH_TINT + (1 - Tune.RUSH_TINT) * share)), Tune.GLOW_POP)
			transparency = 0
		elseif kind == "Pick" then
			local rise = 1 - (1 - share) ^ 3
			frame = frameOf(floor, normal, forward, Tune.HOP * slot.Lit + Tune.PICK_RISE * rise)
			scale = (1 + Tune.PICK_SWELL * rise) * (if share > 0.7 then 1 - (share - 0.7) / 0.3 else 1)
			color = glowing(WHITE, Tune.GLOW_POP)
			transparency = share * share
		else
			frame = frameOf(floor, normal, forward, Tune.HOP * slot.Lit * (1 - share))
			scale = 1 + (Tune.FADE_SCALE - 1) * share
			color = glowing(guide.Color, Tune.GLOW)
			transparency = share
		end
		draw(slot.Arrow, frame, scale, color, transparency)
		if share < 1 then continue end

		park(slot.Arrow)
		leaving[position] = leaving[#leaving]
		leaving[#leaving] = nil
		if kind == "Rush" and #leaving == 0 then throwPixels(guide.Door, guide.Color, Tune.POUR_PIXELS) end
	end
end

-- Every guide's frame, only while one has something to draw or a trail to keep.
local function step()
	local now = os.clock()
	local dt = math.min(now - lastStep, Tune.MAX_STEP)
	lastStep = now
	local isBusy = false
	for position = #guides, 1, -1 do
		local guide = guides[position]
		if guide.IsShown then place(guide, false) end
		stepSlots(guide, now, dt)
		stepLeaving(guide, now)
		if guide.IsShown or next(guide.Slots) or #guide.Leaving > 0 then
			isBusy = true
		elseif guide.IsDestroyed then
			-- Hidden with nothing left: kept only while it may be shown again.
			guides[position] = guides[#guides]
			guides[#guides] = nil
		end
	end
	if #movedParts > 0 then
		Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(movedParts)
		table.clear(movedFrames)
	end

	if isBusy or not connection then return end
	connection:Disconnect()
	connection = nil
end

local function wake()
	if connection then return end
	lastStep = os.clock()
	connection = RunService.PreRender:Connect(frameLabel("podGuide", step))
end

-- ===== API

local function newGuide(
	middle: Vector3,
	front: Vector3,
	door: Vector3,
	color: Color3,
	pale: Color3,
	getFrom: () -> Vector3?
): TGuide
	local guide: TGuide = {
		Door = door,
		Stop = Tune.RAMP_END,
		IsRound = false,
		Floor = nil,
		SwungAt = -math.huge,
		Corners = nil,
		FloorAt = nil,
		Most = Tune.MAX,
		Row = nil,
		PartsAt = math.huge,
		PartedAt = 0,
		CalledAt = -math.huge,
		Color = color,
		Pale = pale,
		GetFrom = getFrom,
		IsShown = false,
		IsDestroyed = false,
		Slots = {},
		Leaving = {},
		Path = {
			Middle = middle,
			Front = front,
			Side = UP:Cross(front),
			Sign = 1,
			ArcLength = 0,
			From = middle,
			LineStart = middle,
			LineUnit = front,
			Length = 0,
			Legs = {},
			LegCount = 0,
		},
	}
	table.insert(guides, guide)
	return guide
end

-- A guide to the pod standing at `pod` (its door along its LookVector) in `color` (`pale` its light), from where
-- `getFrom` says the player stands (read every frame; nil: nowhere). Pours in at `door`. Hidden until SetShown.
function podGuide.New(pod: CFrame, door: Vector3, color: Color3, pale: Color3, getFrom: () -> Vector3?): TGuide
	local front = Vector3.new(pod.LookVector.X, 0, pod.LookVector.Z)
	front = if front.Magnitude > 1e-3 then front.Unit else Vector3.zAxis
	return newGuide(pod.Position, front, door, color, pale, getFrom)
end

-- A guide to a thing with no door standing at `middle` (its feet): straight to `stop` studs short of its middle on
-- whatever side the player is, poured in at `door`. `floor`: what the arrows are laid on (nil: the arena, the thing
-- itself with it).
function podGuide.NewRound(
	middle: Vector3,
	stop: number,
	door: Vector3,
	color: Color3,
	pale: Color3,
	getFrom: () -> Vector3?,
	floor: RaycastParams?
): TGuide
	local guide = newGuide(middle, Vector3.zAxis, door, color, pale, getFrom)
	guide.Stop, guide.IsRound, guide.Floor = stop, true, floor
	return guide
end

-- A round guide turned onto another thing: the arrows out swing about the player's feet onto it, each keeping its place
-- in the row from them; the ones it gains are dealt in after, the ones past its end fade.
function podGuide.Aim(guide: TGuide, middle: Vector3, stop: number, door: Vector3)
	if guide.IsDestroyed then return end
	local was = 0
	for index in guide.Slots do
		was = math.max(was, index)
	end
	guide.Path.Middle, guide.Stop, guide.Door = middle, stop, door
	local from = guide.GetFrom()
	if not guide.IsShown or not from then return end
	plan(guide, from)
	guide.SwungAt = os.clock()
	local top = topOf(guide)
	local kept: { [number]: TSlot } = {}
	for index, slot in guide.Slots do
		-- One with no place left on a shorter way is walked past (place picks it up) from a place of its own.
		slot.Index = index + top - was
		kept[slot.Index] = slot
	end
	guide.Slots = kept
	for index, slot in kept do
		if index < 1 then release(guide, slot, "Fade", os.clock()) end
	end
	place(guide, true, Tune.SWING_DEAL)
end

-- Dealt out again from the player's feet, what lies there fading: the trail calling a player who has not moved.
function podGuide.Deal(guide: TGuide)
	if guide.IsDestroyed or not guide.IsShown then return end
	fadeAll(guide)
	place(guide, true)
end

-- The trail calls a player who has not moved, where it lies: white runs out along it from their feet.
function podGuide.Call(guide: TGuide)
	guide.CalledAt = os.clock()
end

-- Shows the trail (dealt out from the player's end), or lets it go where it lies.
function podGuide.SetShown(guide: TGuide, isShown: boolean)
	if guide.IsDestroyed or isShown == guide.IsShown then return end
	guide.IsShown = isShown
	wake()
	if isShown then
		place(guide, true)
	else
		fadeAll(guide)
	end
end

-- The player sat in the pod: what is left of the trail pours in at its door, nearest first.
function podGuide.Pour(guide: TGuide)
	if guide.IsDestroyed then return end
	guide.IsShown = false
	wake()
	local order: { TSlot } = {}
	for _, slot in guide.Slots do
		table.insert(order, slot)
	end
	table.sort(order, function(a: TSlot, b: TSlot): boolean
		return a.Index < b.Index
	end)
	local now = os.clock()
	local poured = 0
	for _, slot in order do
		if release(guide, slot, "Rush", now + poured * Tune.RUSH_EVERY) then
			poured += 1
		end
	end
end

-- Done with: what is left fades where it lies, then its arrows go back to the spares.
function podGuide.Destroy(guide: TGuide)
	if guide.IsDestroyed then return end
	podGuide.SetShown(guide, false)
	guide.IsDestroyed = true
	wake()
end

return podGuide
