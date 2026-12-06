-- Pooled effect parts, each on its own Motor6D off an anchored base at the origin, so the joint's Transform IS the
-- part's world CFrame. The assembly is anchored: the engine never simulates it, the owner moves it by writing
-- `mover.Joint.Transform` (cheaper to draw than anchored parts written by CFrame or billboards: performance/01). A free
-- part is parked out of sight, never faded (performance/README, decision 3), and a stretch goes through its
-- SpecialMesh's Scale, never the part's Size (performance/07).
local Workspace = game:GetService("Workspace")

local motorParts = {}

-- Under the arena and near it: the physics step pays for how far a piece jumps out of the park, 430 taken in one
-- frame 6 ms from here, 86 ms from 10,000 away and 330 ms from 100,000 (a Studio playtest, 2026-11-28). Above the
-- place's FallenPartsDestroyHeight (-500).
motorParts.PARK = CFrame.new(0, -400, 0)

-- Size is the part's own and Width its mesh's authored Scale.X, both read once here: a property read is an engine
-- call, and the owner asks every time it takes one.
export type TMover = {
	Part: BasePart,
	Joint: Motor6D,
	Mesh: SpecialMesh?,
	Size: Vector3,
	Width: number,
	Template: BasePart,
}
export type TPool = {
	Folder: Folder?,
	Name: string,
	Free: { [BasePart]: { TMover } },
	Count: number,
	Limit: number,
	Parent: Instance?,
}

-- A pool of at most `limit` parts, built on first use under a Folder `name` in `parent` (Workspace when nil: another
-- is a ViewportFrame's WorldModel).
function motorParts.NewPool(name: string, limit: number, parent: Instance?): TPool
	return { Folder = nil, Name = name, Free = {}, Count = 0, Limit = limit, Parent = parent }
end

local function build(pool: TPool, template: BasePart): TMover
	local folder = pool.Folder
	if not folder then
		local made = Instance.new("Folder")
		made.Name = pool.Name
		made.Parent = pool.Parent or Workspace
		pool.Folder = made
		folder = made
	end

	local base = Instance.new("Part")
	base.Name = "Base"
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.CastShadow = false
	base.Transparency = 1
	base.Size = Vector3.one
	base.CFrame = CFrame.identity
	local part = template:Clone()
	part.Anchored = false
	part.Parent = base
	local joint = Instance.new("Motor6D")
	joint.Part0 = base
	joint.Part1 = part
	joint.Transform = motorParts.PARK
	joint.Parent = base
	base.Parent = folder

	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	return {
		Part = part,
		Joint = joint,
		Mesh = mesh,
		Size = part.Size,
		Width = if mesh then mesh.Scale.X else 0,
		Template = template,
	}
end

-- A part parked for another template, destroyed to make room. True when there was one.
local function reclaim(pool: TPool): boolean
	for _, free in pool.Free do
		local mover = table.remove(free)
		if not mover then continue end
		(mover.Joint.Parent :: Instance):Destroy()
		pool.Count -= 1
		return true
	end

	return false
end

-- A copy of `template`, parked; nil once every part of the pool is out, so past it the piece is simply not drawn. At
-- the limit a part parked for another template is rebuilt as this one, or the templates used first keep the pool
-- for good (a minigun's casings left the other guns' first-person casings, each a scaled template, with none).
function motorParts.Take(pool: TPool, template: BasePart): TMover?
	local free = pool.Free[template]
	local pooled = if free then table.remove(free) else nil
	if pooled then return pooled end
	if pool.Count >= pool.Limit and not reclaim(pool) then return nil end

	pool.Count += 1
	return build(pool, template)
end

-- Parked copies of `template` built onto the free list, at most `most` this call, until the pool holds `target` in
-- all; true once it does. For an owner that takes hundreds at once: each new piece's joint is physics work on the next
-- step, 900 in one frame 23 ms there and 15 a frame under 5 ms (a Studio playtest, 2026-11-28), so they are built a
-- few a frame before the fight needs them.
function motorParts.Warm(pool: TPool, template: BasePart, target: number, most: number): boolean
	local goal = math.min(target, pool.Limit)
	if pool.Count >= goal then return true end
	local free = pool.Free[template]
	if not free then
		free = {}
		pool.Free[template] = free
	end

	for _ = 1, math.min(most, goal - pool.Count) do
		pool.Count += 1
		free[#free + 1] = build(pool, template)
	end

	return pool.Count >= goal
end

function motorParts.Release(pool: TPool, mover: TMover)
	mover.Joint.Transform = motorParts.PARK
	local free = pool.Free[mover.Template]
	if not free then
		free = {}
		pool.Free[mover.Template] = free
	end

	free[#free + 1] = mover
end

return motorParts
