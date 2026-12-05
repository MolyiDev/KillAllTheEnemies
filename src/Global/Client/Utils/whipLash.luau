-- The Whip's lash on its bones (Models.md section 34): read once off the held tool, and each frame the motion's shape
-- (whipMotion's headings and lengths) written onto them. The lash is one skinned MeshPart hung on a Weld named Lash
-- (buildGunTool), its bones LashRoot > Lash01 > ... > Lash18 under it, each on its joint and turned like the model
-- (identity at rest), so the coil is exactly as built until a bone is written. WhipController and the previews
-- (Assets/effects/whip) pose it through here.
-- A whip in a body bigger than an avatar is grown with it: the lash is kept at the tool's unit size (Read's `unit`),
-- the motion runs at that size, and whoever draws it says how big it is drawn (`scale`: the body's size, 1 for first
-- person's copy).
local whipMotion = require(script.Parent.whipMotion)

local whipLash = {}

-- The lash's bones as read once: the chain from the knot (Lash01) to the cracker (the last), each one's rest offset
-- from the one before, the knot in the lash part's space, and the rest the motion bends from.
export type TLash = {
	Part: BasePart,
	-- The lash part off the Handle (its Weld's C0 times the inverse of its C1), at the tool's own size as the rest is.
	Offset: CFrame,
	Bones: { Bone },
	Offsets: { Vector3 },
	Knot: Vector3,
	Rest: whipMotion.TRest,
}

-- The crack's target and the world's down in the lash's plane last frame, kept unwrapped from frame to frame:
-- the target from the knot (studs, heading) and down's heading; and the floor, as how far from the knot along that
-- down a point of the plane reaches it (math.huge with no floor under the knot).
export type TPlane = { Distance: number, Angle: number, Down: number, Floor: number }

-- Scratch: the lash's joints in its plane (u, v), the knot first.
local jointU: { number } = {}
local jointV: { number } = {}

-- The lash's bones and rest, read off the held tool's Handle; nil when it carries none. `unit` is how many times its
-- own size the tool is as it is read (1 when not given): what is read is kept at its own size.
function whipLash.Read(handle: BasePart, unit: number?): TLash?
	local shrink = 1 / (unit or 1)
	local weld = handle:FindFirstChild("Lash")
	if not weld or not weld:IsA("Weld") or not weld.Part1 then return nil end
	local part = weld.Part1
	local root = part:FindFirstChild("LashRoot")
	if not root or not root:IsA("Bone") then return nil end

	local bones, offsets = {}, {}
	local bone: Instance? = root:FindFirstChild("Lash01")
	while bone and bone:IsA("Bone") do
		bones[#bones + 1] = bone
		offsets[#offsets + 1] = bone.CFrame.Position * shrink
		bone = bone:FindFirstChild(string.format("Lash%02d", #bones + 1))
	end
	if #bones < 3 then return nil end

	-- Each stretch from joint k to k + 1, in the lash's plane (u along the handle's front, the model's -X; v up),
	-- its heading unwrapped down the lash.
	local lengths, headings, total = {}, {}, 0
	local last = nil
	for index = 2, #bones do
		local step = offsets[index]
		local heading = math.atan2(step.Y, -step.X)
		if last then heading = last + ((heading - last + math.pi) % (2 * math.pi) - math.pi) end
		last = heading
		lengths[index - 1] = step.Magnitude
		headings[index - 1] = heading
		total += step.Magnitude
	end

	local seat = weld.C0 * weld.C1:Inverse()
	return {
		Part = part,
		Offset = CFrame.new(seat.Position * shrink) * seat.Rotation,
		Bones = bones,
		Offsets = offsets,
		Knot = root.CFrame.Position * shrink + offsets[1],
		Rest = { Lengths = lengths, Headings = headings, Length = total },
	}
end

function whipLash.NewPlane(): TPlane
	return { Distance = 12, Angle = 0, Down = -math.pi / 2, Floor = math.huge }
end

-- `angle` moved by whole turns to within half a turn of `near`.
local function unwrap(angle: number, near: number): number
	return near + ((angle - near + math.pi) % (2 * math.pi) - math.pi)
end

-- `plane` from `target` (world) for the lash part drawn at `partFrame`, `scale` times its own size (1 when not
-- given), over the floor at height `floorY` (nil: none found). Its studs are the lash's own size's.
function whipLash.Plane(lash: TLash, plane: TPlane, partFrame: CFrame, target: Vector3, floorY: number?, scale: number?)
	local drawn = scale or 1
	local offset = partFrame:PointToObjectSpace(target) / drawn - lash.Knot
	local u, v = -offset.X, offset.Y
	plane.Distance = math.sqrt(u * u + v * v)
	plane.Angle = unwrap(math.atan2(v, u), plane.Angle)
	local down = partFrame:VectorToObjectSpace(-Vector3.yAxis)
	plane.Down = unwrap(math.atan2(down.Y, -down.X), plane.Down)
	-- The world's down only partly lies in a tipped plane: a stud along the plane's down falls `inPlane` studs.
	local inPlane = math.sqrt(down.X * down.X + down.Y * down.Y)
	local height = if floorY then ((partFrame * (lash.Knot * drawn)).Y - floorY) / drawn else math.huge
	plane.Floor = if inPlane > 0.05 and height < math.huge then height / inPlane else math.huge
end

-- The knot in the world, for the lash part drawn at `partFrame`, `scale` times its own size (1 when not given).
function whipLash.Knot(lash: TLash, partFrame: CFrame, scale: number?): Vector3
	return partFrame * (lash.Knot * (scale or 1))
end

-- The motion's lash on the bones: each bone turned about the model's Z by what its stretch's heading moved past the
-- one before's, and set out along its rest offset by how far the stretch before it is stretched. Returns whether the
-- lash is at rest (every bone as built). `grown` is how many times its own size the tool whose bones these are is (1
-- when not given).
function whipLash.Write(lash: TLash, state: whipMotion.TState, grown: number?): boolean
	local rest = lash.Rest
	local size = grown or 1
	local headings, lengths = state.Headings, state.Lengths
	local turned = 0
	local isAtRest = true
	for index, bone in lash.Bones do
		local stretch = if index > 1 then lengths[index - 1] / rest.Lengths[index - 1] - 1 else 0
		local heading = headings[index]
		-- The last bone (the cracker's) turns with the stretch before it. A turn about +Z takes a heading down by as
		-- much (u runs along -X).
		local total = if heading then rest.Headings[index] - heading else turned
		local turn = total - turned
		turned = total
		if math.abs(turn) > 1e-4 or math.abs(stretch) > 1e-4 then isAtRest = false end
		bone.Transform = CFrame.new(lash.Offsets[index] * (stretch * size)) * CFrame.Angles(0, 0, turn)
	end
	return isAtRest
end

-- Every bone back as built.
function whipLash.Rest(lash: TLash)
	for _, bone in lash.Bones do
		bone.Transform = CFrame.identity
	end
end

-- The cracker's world point now and the joint `back` joints up the lash from it, for the lash part drawn at
-- `partFrame`, `scale` times its own size (1 when not given), worked out from the motion's shape (what the bones
-- draw).
function whipLash.Points(
	lash: TLash,
	state: whipMotion.TState,
	partFrame: CFrame,
	back: number,
	scale: number?
): (Vector3, Vector3)
	local knot = lash.Knot
	local drawn = scale or 1
	local u, v = 0, 0
	jointU[1], jointV[1] = 0, 0
	for index, length in state.Lengths do
		local heading = state.Headings[index]
		u += math.cos(heading) * length
		v += math.sin(heading) * length
		jointU[index + 1], jointV[index + 1] = u, v
	end
	local count = #state.Lengths + 1
	local from = math.max(count - back, 1)
	local tip = partFrame * (Vector3.new(knot.X - jointU[count], knot.Y + jointV[count], knot.Z) * drawn)
	local behind = partFrame * (Vector3.new(knot.X - jointU[from], knot.Y + jointV[from], knot.Z) * drawn)
	return tip, behind
end

return whipLash
