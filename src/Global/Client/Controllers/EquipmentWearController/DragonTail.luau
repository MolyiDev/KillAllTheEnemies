-- The Dragon's tail (make_dragon_tail.py's groups: Tail1 to Tail7 and the horn Blades it ends in; TailRoot stays on the
-- back), hung and laid as the Gargoyle's (GargoyleTail.Chain) and moved by a calm mind of its own (CalmTail): no lash, no
-- twitch, no crack, in any state. A kill, a blow or a cast only makes it quieter. On a body that lies forward in flight
-- (dragonWorn.FlyOf) it streams out behind. The turn of the torso over the legs is taken back off its first lengths and
-- the legs come up under its root, both as the body has them.
local GargoyleTail = require(script.Parent.GargoyleTail)
local dragonWorn = require(script.Parent.Parent.Parent.Utils.dragonWorn)
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local CalmTail = require(script.Parent.CalmTail)
local Living = require(script.Parent.Living)

local Chain = GargoyleTail.Chain

local NAMES = table.freeze({ "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tail7", "Blades" })
local COUNT = #NAMES

local Tune = table.freeze({
	-- The body's speed is eased this fast (a second) before it is read: a frame's own is mostly the physics' jitter.
	SMOOTH = 12,
	-- The torso's turn over the legs too, and how far under the root the legs are: an axe swing turned the tail 25 degrees in a frame.
	TWIST_EASE = 7,
	LEGS_EASE = 5,
	-- How long after a kill, a blow or a cast it keeps quiet.
	QUIET_SECONDS = 1.6,
	-- Longer than this between two moves is taken as this. The chain is written once a joint of it is WRITE radians off.
	MAX_DT = 0.1,
	WRITE = math.rad(0.03),
	-- On a body that lies forward its lifts go, this much of them, and the lie is taken back along it, a share a joint: straight
	-- back from the waist, it would stand up off a level back.
	STREAM = 0.9,
	STREAM_BACK = table.freeze({ 0.34, 0.24, 0.14, 0.08, 0.04, 0, 0, 0 }),
})

export type TBeat = { Phase: number }

export type TRig = {
	Links: { any },
	Torso: BasePart,
	Legs: { BasePart },
	Mind: CalmTail.TCalm,
	Velocity: Vector3?,
	Heading: number?,
	Twist: number,
	Under: number,
	QuietUntil: number,
	-- Where it grows from, in the spot's space.
	From: Vector3,
	Waited: number,
	Written: { number },
	IsFresh: boolean,
}

local DragonTail = {}

-- The Dragon's tail among `parts` (one look's), or nil: no other ends in Blades.
function DragonTail.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		byName[piece.Accessory.Name] = piece
	end
	local first = byName[NAMES[1]]
	local spot = if first and byName[NAMES[COUNT]] then first.BodyAttachment else nil
	if not spot then return nil end

	local links = table.create(COUNT)
	for index, name in NAMES do
		local piece = byName[name]
		if not piece or not piece.Pivot then return nil end
		local link = Chain.LinkOf(piece, piece.Pivot, 0)
		if index >= Chain.LOW_FROM then link.Corners = Chain.CornersOf(piece) end
		links[index] = link
	end
	local torso = spot.Parent :: BasePart
	local body = torso.Parent
	local legs = {}
	for _, name in { "Left Leg", "Right Leg" } do
		local leg = if body then body:FindFirstChild(name) else nil
		if leg and leg:IsA("BasePart") then table.insert(legs, leg) end
	end

	return {
		Links = links,
		Torso = torso,
		Legs = legs,
		Mind = CalmTail.New(math.random() * CalmTail.Tune.S_SECONDS),
		Velocity = nil,
		Heading = nil,
		Twist = 0,
		Under = 0,
		QuietUntil = 0,
		From = links[1].Pivot.Position,
		Waited = 0,
		Written = table.create(COUNT * 2, math.huge),
		IsFresh = true,
	}
end

-- Its wearer killed something, took a blow or cast: it keeps still over it.
function DragonTail.Quiet(rig: TRig, now: number)
	rig.QuietUntil = now + Tune.QUIET_SECONDS
end

local function headingOf(frame: CFrame): number
	local look = frame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function soft(angle: number, low: number, high: number): number
	if angle >= 0 then return high * math.tanh(angle / high) end
	return low * math.tanh(angle / low)
end

-- Writes the chain as laid, when it is off what was last written.
local function write(rig: TRig)
	local written = rig.Written
	local isMoved = false
	for index, link in rig.Links do
		if math.abs(link.ShownYaw - written[index]) >= Tune.WRITE then isMoved = true end
		if math.abs(link.ShownPitch - written[COUNT + index]) >= Tune.WRITE then isMoved = true end
	end
	if not isMoved then return end
	for index, link in rig.Links do
		written[index], written[COUNT + index] = link.ShownYaw, link.ShownPitch
		equipmentPieces.Move(link.Piece, link.Carried)
	end
end

-- One frame on a body whose root is `root`, flying on `beat` (nil: none) as far as `flying` (0 to 1).
function DragonTail.Step(rig: TRig, dt: number, now: number, root: BasePart, beat: TBeat?, flying: number)
	dt, rig.Waited = Living.Due(rig.Waited, dt, root.Position)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local character = root.Parent :: Model

	local torso = rig.Torso.CFrame
	local measured = root.AssemblyLinearVelocity
	local was = rig.Velocity or measured
	local velocity = was + (measured - was) * (1 - math.exp(-Tune.SMOOTH * dt))
	rig.Velocity = velocity
	local heading = headingOf(root.CFrame)
	local turning = if rig.Heading then wrap(heading - rig.Heading) / dt else 0
	rig.Heading = heading
	local twist = wrap(headingOf(torso) - heading)
	local under = Chain.LegsUnder(rig :: any, torso, flying)
	rig.Twist += (twist - rig.Twist) * (if rig.IsFresh then 1 else 1 - math.exp(-Tune.TWIST_EASE * dt))
	rig.Under += (under - rig.Under) * (if rig.IsFresh then 1 else 1 - math.exp(-Tune.LEGS_EASE * dt))
	rig.IsFresh = false

	local ask = dragonWorn.CueOf(character)
	local isQuiet = now < rig.QuietUntil or (ask ~= nil and now < ask.At + ask.Seconds)
	local mind = rig.Mind
	local fly = dragonWorn.FlyOf(character)
	local stream, lie = 0, 0
	if fly then
		flying = math.max(flying, fly.Share)
		beat = beat or fly
		stream = fly.Lie * fly.Share
		lie = math.max(fly.Tilt, 0) * fly.Share
	end
	CalmTail.Step(mind, dt, velocity, turning, flying, if beat then beat.Phase else 0, isQuiet)
	local limits = CalmTail.Tune
	for index, link in rig.Links do
		local swing = limits.SWING[index]
		link.ShownYaw = soft(mind.ShownYaw[index] - rig.Twist * Chain.COUNTER[index], swing, swing)
		link.ShownPitch = soft(
			mind.ShownPitch[index] + Chain.LEGS_LIFT[index] * rig.Under,
			limits.TUCK[index],
			limits.LIFT[index]
		) * (1 - Tune.STREAM * stream) - lie * Tune.STREAM_BACK[index]
	end
	-- The floor is the one under a body that stands: off it and lying, it has none in reach.
	if stream > 0.15 then
		Chain.Lay(rig :: any, 1, false)
	else
		Chain.LayOverFloor(rig :: any)
	end
	write(rig)
end

-- The angles each joint is shown at (radians: yaw, then pitch, root first), into `into` (emptied first): for a film to
-- read.
function DragonTail.Angles(rig: TRig, into: { number }): { number }
	table.clear(into)
	for _, link in rig.Links do
		table.insert(into, link.ShownYaw)
	end
	for _, link in rig.Links do
		table.insert(into, link.ShownPitch)
	end
	return into
end

return DragonTail
