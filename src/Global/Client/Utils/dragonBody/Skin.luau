--!native
-- The served model on a pose: its four skinned pieces (Body, Wings, Tail, Neck) each placed by its first bone and grown on its
-- own, their bones written only when they turned. The kit's axes become the game's here: (x, y, z) -> (x, z, -y).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)

type TPiece = {
	Name: string,
	Model: Model,
	Skin: MeshPart,
	-- The bone it is placed by, the one it grows about.
	Top: number,
	About: number,
	Bones: { Bone },
	Index: { number },
	-- Nine a bone: its last written turn; one: whether its length was drawn in.
	Turn: { number },
	Slid: { number },
	-- From its top bone to its middle, at rest, the game's axes.
	Middle: Vector3,
	-- What it is asked to be and what it is drawn at (0: put away).
	Size: number,
	Drawn: number,
	IsAway: boolean,
}

export type TShape = {
	Name: string,
	Heads: { number },
	Offsets: { number },
	Unit: number,
}

export type TSkin = {
	Model: Model?,
	Pieces: { TPiece },
	Skins: { [string]: MeshPart },
	All: number,
	NeckLength: number,
	TailLength: number,
	LimbLength: number,
	-- Each bone's place as drawn, the body's space, the lengths in (the sizes are not).
	Place: { number },
	Turn: { number },
	-- Where the body's space is in the world.
	Root: CFrame,
	Offsets: { number },
	-- Its joints are its own, not the pose's.
	IsShaped: boolean,
	-- It grows from its floor, not about its chest.
	IsFromFloor: boolean,
	Unit: number,
	-- What carries it (a rider's root): its mesh is welded there at rest and its first bone takes the rest of the way, so it is
	-- drawn on the same physics step as they are. The weld is written again as either grows.
	Host: BasePart?,
	Weld: Weld?,
	FirstBone: Bone?,
	HostDown: number,
}

local Skin = {}

local BONE, HEADS, PARENTS, OFFSETS = Pose.BONE, Rest.HEADS, Rest.PARENTS, Pose.OFFSETS
local COUNT = #Rest.BONES
local ORDER = { "Body", "Wings", "Tail", "Neck", "Young" }
local TOPS = { Body = BONE.Hips, Wings = BONE.Hips, Tail = BONE.Hips, Neck = BONE.Neck1, Young = BONE.Hips }
local ABOUT = { Body = BONE.Chest, Wings = BONE.Chest, Tail = BONE.Tail1, Neck = BONE.Neck1, Young = BONE.Hips }
-- A turn under this is not written (of a sine: .0002 is a hundredth of a degree).
local STILL = 2e-4
-- Where a piece that is not drawn waits: out of every camera's reach, so it costs no draw and no rebuild to bring back.
local AWAY = CFrame.new(0, 20000, 0)

-- Which bones' lengths each share draws in: 1 the neck's, 2 the tail's, 3 the limbs'.
local LENGTHS = table.create(COUNT, 0)
local DRAWN_IN = { Forearm = true, Hand = true, Shin = true, Foot = true, Toes = true } :: { [string]: boolean }
for name, index in BONE do
	if string.find(name, "^Neck[234]") or name == "Head" then
		LENGTHS[index] = 1
	elseif string.find(name, "^Tail[23456]") then
		LENGTHS[index] = 2
	elseif DRAWN_IN[string.sub(name, 1, -3)] then
		LENGTHS[index] = 3
	end
end
-- Which piece shows a bone (its size is the bone's).
local SHOWN = table.create(COUNT, 1)
for name, index in BONE do
	if string.find(name, "^Wing") or string.find(name, "^Finger") then
		SHOWN[index] = 2
	elseif string.find(name, "^Tail") then
		SHOWN[index] = 3
	elseif string.find(name, "^Neck") or name == "Head" or name == "Jaw" or name == "Tongue" then
		SHOWN[index] = 4
	end
end

local function template(name: string): Model?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local dragon = models and models:FindFirstChild("Dragon")
	local body = dragon and dragon:FindFirstChild(name)
	return if body and body:IsA("Model") then body else nil
end

-- `shape`: another model than the big one's (the young one's), its joints' places and lengths, and how large it was built.
function Skin.New(parent: Instance, shape: TShape?): TSkin
	local skin: TSkin = {
		Model = nil,
		Pieces = {},
		Skins = {},
		All = 1,
		NeckLength = 1,
		TailLength = 1,
		LimbLength = 1,
		Place = table.create(COUNT * 3, 0),
		Turn = table.create(COUNT * 9, 0),
		Root = CFrame.identity,
		Offsets = if shape then shape.Offsets else OFFSETS,
		IsShaped = shape ~= nil,
		IsFromFloor = shape ~= nil,
		Unit = if shape then shape.Unit else 1,
		Host = nil,
		Weld = nil,
		FirstBone = nil,
		HostDown = 0,
	}
	local source = template(if shape then shape.Name else "DragonBody")
	local heads = if shape then shape.Heads else HEADS
	-- Not served yet: it steps and draws nothing.
	if not source then return skin end
	local model = source:Clone()
	for _, name in ORDER do
		local piece = model:FindFirstChild(name) :: Model?
		local mesh = piece and piece:FindFirstChildWhichIsA("MeshPart")
		if not piece or not mesh then continue end
		local top = TOPS[name]
		local bones, index = {}, {}
		for _, descendant in mesh:GetDescendants() do
			if not descendant:IsA("Bone") then continue end
			local at = BONE[descendant.Name]
			if not at or at == top then continue end
			table.insert(bones, descendant)
			table.insert(index, at)
		end
		local o = (top - 1) * 3
		table.insert(skin.Pieces, {
			Name = name,
			Model = piece,
			Skin = mesh,
			Top = top,
			About = ABOUT[name],
			Bones = bones,
			Index = index,
			Turn = table.create(#bones * 9, 9),
			Slid = table.create(#bones, 1),
			Middle = mesh.Position / skin.Unit - Vector3.new(heads[o + 1], heads[o + 3], -heads[o + 2]),
			Size = 1,
			Drawn = 1,
			IsAway = true,
		})
		skin.Skins[name] = mesh
		mesh.CFrame = AWAY
	end
	model.Parent = parent
	skin.Model = model
	return skin
end

-- The place of a bone with the lengths drawn in, and its turn, kept for whoever asks.
local function keep(skin: TSkin, pose: Pose.TPose)
	local place, turn = skin.Place, skin.Turn
	table.move(pose.Turn, 1, COUNT * 9, 1, turn)
	local neck, tail, limb = skin.NeckLength, skin.TailLength, skin.LimbLength
	local offsets = skin.Offsets
	if neck == 1 and tail == 1 and limb == 1 and not skin.IsShaped then
		table.move(pose.Place, 1, COUNT * 3, 1, place)
		return
	end
	for index = 1, COUNT do
		local parent = PARENTS[index]
		local o = (index - 1) * 3
		if parent == 0 then
			place[o + 1], place[o + 2], place[o + 3] = pose.Place[o + 1], pose.Place[o + 2], pose.Place[o + 3]
			continue
		end
		local kind = LENGTHS[index]
		local share = if kind == 0 then 1 elseif kind == 1 then neck elseif kind == 2 then tail else limb
		local p, q = (parent - 1) * 9, (parent - 1) * 3
		local x, y, z = offsets[o + 1] * share, offsets[o + 2] * share, offsets[o + 3] * share
		place[o + 1] = place[q + 1] + turn[p + 1] * x + turn[p + 2] * y + turn[p + 3] * z
		place[o + 2] = place[q + 2] + turn[p + 4] * x + turn[p + 5] * y + turn[p + 6] * z
		place[o + 3] = place[q + 3] + turn[p + 7] * x + turn[p + 8] * y + turn[p + 9] * z
	end
end

-- Where a place of the body's space (the game's axes) is with every size in, for a piece grown about `about`.
local function grown(skin: TSkin, piece: TPiece?, x: number, y: number, z: number): Vector3
	local place, all = skin.Place, skin.All
	local c = (BONE.Chest - 1) * 3
	local cx, cy, cz = place[c + 1], place[c + 2], place[c + 3]
	if skin.IsFromFloor then
		cx, cy, cz = 0, 0, 0
	end
	if not piece or piece.Drawn == 1 then
		return Vector3.new(cx + (x - cx) * all, cz + (z - cz) * all, -(cy + (y - cy) * all))
	end
	local a = (piece.About - 1) * 3
	local ax, ay, az = place[a + 1], place[a + 2], place[a + 3]
	local size = all * piece.Drawn
	return Vector3.new(
		cx + (ax - cx) * all + (x - ax) * size,
		cz + (az - cz) * all + (z - az) * size,
		-(cy + (ay - cy) * all + (y - ay) * size)
	)
end

-- `root`: where the body's space is. `chestAt`: the chest is drawn here, wherever that is.
function Skin.Draw(skin: TSkin, pose: Pose.TPose, root: CFrame, chestAt: Vector3?)
	keep(skin, pose)
	local place = skin.Place
	if chestAt then
		local c = (BONE.Chest - 1) * 3
		root = root.Rotation + chestAt - root:VectorToWorldSpace(Vector3.new(place[c + 1], place[c + 3], -place[c + 2]))
	end
	skin.Root = root
	local all = skin.All
	local neck, tail, limb = skin.NeckLength, skin.TailLength, skin.LimbLength
	local g, offsets = skin.Turn, skin.Offsets
	for _, piece in skin.Pieces do
		if piece.Size <= 0 or all <= 0 then
			if not piece.IsAway then
				piece.IsAway = true
				piece.Skin.CFrame = AWAY
			end
			continue
		end
		piece.IsAway = false
		local size = all * piece.Drawn
		local i, o = (piece.Top - 1) * 9, (piece.Top - 1) * 3
		local at = grown(skin, piece, place[o + 1], place[o + 2], place[o + 3])
		local top = CFrame.new(
			at.X,
			at.Y,
			at.Z,
			g[i + 1],
			g[i + 3],
			-g[i + 2],
			g[i + 7],
			g[i + 9],
			-g[i + 8],
			-g[i + 4],
			-g[i + 6],
			g[i + 5]
		)
		local first, weld, host = skin.FirstBone, skin.Weld, skin.Host
		if first and weld and host then
			first.Transform = (host.CFrame * weld.C0 * first.CFrame):Inverse() * root * top
		else
			piece.Skin.CFrame = root * top * CFrame.new(piece.Middle * size)
		end

		local turn, slid, index = piece.Turn, piece.Slid, piece.Index
		for number, bone in piece.Bones do
			local own = index[number]
			local p, q, k = (PARENTS[own] - 1) * 9, (own - 1) * 9, (number - 1) * 9
			local p1, p2, p3, p4, p5, p6, p7, p8, p9 =
				g[p + 1], g[p + 2], g[p + 3], g[p + 4], g[p + 5], g[p + 6], g[p + 7], g[p + 8], g[p + 9]
			local q1, q2, q3, q4, q5, q6, q7, q8, q9 =
				g[q + 1], g[q + 2], g[q + 3], g[q + 4], g[q + 5], g[q + 6], g[q + 7], g[q + 8], g[q + 9]
			-- Its turn on top of its parent's, the kit's axes.
			local a, b, c = p1 * q1 + p4 * q4 + p7 * q7, p1 * q2 + p4 * q5 + p7 * q8, p1 * q3 + p4 * q6 + p7 * q9
			local d, e, f = p2 * q1 + p5 * q4 + p8 * q7, p2 * q2 + p5 * q5 + p8 * q8, p2 * q3 + p5 * q6 + p8 * q9
			local m, n, l = p3 * q1 + p6 * q4 + p9 * q7, p3 * q2 + p6 * q5 + p9 * q8, p3 * q3 + p6 * q6 + p9 * q9
			local kind = LENGTHS[own]
			local share = if kind == 0 then 1 elseif kind == 1 then neck elseif kind == 2 then tail else limb
			local slide = (share - 1) * size
			if
				math.abs(turn[k + 2] - b) < STILL
				and math.abs(turn[k + 3] - c) < STILL
				and math.abs(turn[k + 4] - d) < STILL
				and math.abs(turn[k + 6] - f) < STILL
				and math.abs(turn[k + 7] - m) < STILL
				and math.abs(turn[k + 8] - n) < STILL
				and math.abs(turn[k + 1] - a) < STILL
				and math.abs(turn[k + 5] - e) < STILL
				and math.abs(turn[k + 9] - l) < STILL
				and math.abs(slid[number] - slide) < 1e-3
			then
				continue
			end
			turn[k + 1], turn[k + 2], turn[k + 3] = a, b, c
			turn[k + 4], turn[k + 5], turn[k + 6] = d, e, f
			turn[k + 7], turn[k + 8], turn[k + 9] = m, n, l
			slid[number] = slide
			local v = (own - 1) * 3
			bone.Transform = CFrame.new(
				offsets[v + 1] * slide,
				offsets[v + 3] * slide,
				-offsets[v + 2] * slide,
				a,
				c,
				-b,
				m,
				l,
				-n,
				-d,
				-f,
				e
			)
		end
	end
end

local function rest(skin: TSkin)
	local weld, piece = skin.Weld, skin.Pieces[1]
	if not weld or not piece then return end
	local o = (piece.Top - 1) * 3
	local heads = Rest.HEADS
	local middle = piece.Middle + Vector3.new(heads[o + 1], heads[o + 3], -heads[o + 2])
	weld.C0 = CFrame.new(Vector3.new(0, -skin.HostDown, 0) + middle * skin.All)
end

-- Its one mesh hung on `host`, whose middle is `down` over the floor the skin's space is on.
function Skin.Hang(skin: TSkin, host: BasePart, down: number)
	local piece = skin.Pieces[1]
	if not piece then return end
	skin.HostDown = down
	if skin.Host == host then
		rest(skin)
		return
	end
	local mesh = piece.Skin
	for _, bone in mesh:GetDescendants() do
		if bone:IsA("Bone") and BONE[bone.Name] == piece.Top then skin.FirstBone = bone end
	end
	mesh.Anchored, mesh.Massless = false, true
	mesh.CanCollide, mesh.CanQuery, mesh.CanTouch = false, false, false
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = host, mesh
	skin.Host, skin.Weld = host, weld
	rest(skin)
	weld.Parent = mesh
end

local function stepped(size: number, step: number): number
	-- One is met exactly, whatever the step.
	return if math.abs(size - 1) < 1e-3 then 1 else math.max(step, math.round(size / step) * step)
end

-- How large it is to be drawn, all of it, in steps of `step`: every change is a rebuild of a mesh.
function Skin.Resize(skin: TSkin, all: number, step: number)
	if all <= 0 then
		skin.All = 0
		return
	end
	all = stepped(all, step)
	skin.All = all
	for _, piece in skin.Pieces do
		if piece.Size <= 0 then continue end
		local size = stepped(all * piece.Size, step)
		piece.Drawn = size / all
		local scale = size / skin.Unit
		if math.abs(piece.Model:GetScale() - scale) > 1e-4 then
			piece.Model:ScaleTo(scale)
			rest(skin)
		end
	end
end

-- A place at a bone in the world as last drawn: `x, y, z` from its joint at rest, in studs of the kit's axes.
function Skin.At(skin: TSkin, bone: number, x: number, y: number, z: number): Vector3
	local g, place = skin.Turn, skin.Place
	local i, o = (bone - 1) * 9, (bone - 1) * 3
	return skin.Root
		* grown(
			skin,
			skin.Pieces[SHOWN[bone]],
			place[o + 1] + g[i + 1] * x + g[i + 2] * y + g[i + 3] * z,
			place[o + 2] + g[i + 4] * x + g[i + 5] * y + g[i + 6] * z,
			place[o + 3] + g[i + 7] * x + g[i + 8] * y + g[i + 9] * z
		)
end

function Skin.BoneAt(skin: TSkin, bone: number): CFrame
	local g = skin.Turn
	local i = (bone - 1) * 9
	local turn = CFrame.new(
		0,
		0,
		0,
		g[i + 1],
		g[i + 3],
		-g[i + 2],
		g[i + 7],
		g[i + 9],
		-g[i + 8],
		-g[i + 4],
		-g[i + 6],
		g[i + 5]
	)
	return CFrame.new(Skin.At(skin, bone, 0, 0, 0)) * skin.Root.Rotation * turn
end

function Skin.Destroy(skin: TSkin)
	if skin.Model then skin.Model:Destroy() end
	skin.Model = nil
	table.clear(skin.Pieces)
	table.clear(skin.Skins)
end

return Skin
