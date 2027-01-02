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

-- Each piece waits on a spot of its own round it, SPOT studs from the next, SPOTS a side and LAYERS high (then round
-- again), under the middle of any map: all on one point, 534 fresh ones taken in one frame were 19 ms of the physics step (they are sorted out of one
-- another, wherever they go), 5 from here (a Studio playtest, 2026-12-25: the red Queen's silk, a phone's 390 ms).
local SPOT = 8
local SPOTS = 16
local LAYERS = 8
local spots = 0

local function nextSpot(): CFrame
	local index = spots
	spots += 1
	local x, z, y = index % SPOTS, index // SPOTS % SPOTS, index // (SPOTS * SPOTS) % LAYERS
	return motorParts.PARK + Vector3.new(x - SPOTS / 2, y, z - SPOTS / 2) * SPOT
end

-- Pieces built ahead that enter the world together, at most. One joining a Model that is drawn has the engine rebuild
-- all of it, some 40 ms of a phone's frame whether one joins or a hundred (2026-12-25, phone-r2-game): built one a frame
-- in the world, a floor's sixty held every frame of four seconds.
local BATCH = 100

-- Size is the part's own and Width its mesh's authored Scale.X, both read once here: a property read is an engine
-- call, and the owner asks every time it takes one.
export type TMover = {
	Part: BasePart,
	Joint: Motor6D,
	Mesh: SpecialMesh?,
	Size: Vector3,
	Width: number,
	Template: BasePart,
	-- Its own place in the park.
	Park: CFrame,
}
export type TPool = {
	-- Its Folder, the Model of what is built as it is taken, and the one being built ahead, out of the world (Warm).
	Folder: Folder?,
	Holder: Model?,
	Making: Model?,
	MakingCount: number,
	Name: string,
	Free: { [BasePart]: { TMover } },
	Count: number,
	Limit: number,
	Parent: Instance?,
}

-- A pool of at most `limit` parts, built on first use under a Folder `name` in `parent` (Workspace when nil: another
-- is a ViewportFrame's WorldModel), all in one Model there: jointed parts in no Model are rebuilt by the engine all
-- together, the parked ones too, 45 ms and more about once a second with 1,400 of them, 1 ms with each pool in its own
-- (performance/17, 2026-12-25). The Folder stays round it: a scene's sweep passes over a Model as a body (Grains).
function motorParts.NewPool(name: string, limit: number, parent: Instance?): TPool
	return {
		Folder = nil,
		Holder = nil,
		Making = nil,
		MakingCount = 0,
		Name = name,
		Free = {},
		Count = 0,
		Limit = limit,
		Parent = parent,
	}
end

local function newModel(): Model
	local made = Instance.new("Model")
	made.Name = "Pieces"
	return made
end

local function folderOf(pool: TPool): Folder
	local folder = pool.Folder
	if folder then return folder end
	local made = Instance.new("Folder")
	made.Name = pool.Name
	made.Parent = pool.Parent or Workspace
	pool.Folder = made
	return made
end

-- What was built ahead so far, into the world.
local function enter(pool: TPool)
	local making = pool.Making
	if not making then return end
	pool.Making = nil
	pool.MakingCount = 0
	making.Parent = folderOf(pool)
end

local function build(template: BasePart, holder: Model): TMover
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
	local park = nextSpot()
	joint.Transform = park
	joint.Parent = base
	base.Parent = holder

	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	return {
		Part = part,
		Joint = joint,
		Mesh = mesh,
		Size = part.Size,
		Width = if mesh then mesh.Scale.X else 0,
		Template = template,
		Park = park,
	}
end

-- A part parked for another template than `kept` and those `spared`, destroyed to make room. True when there was one.
local function reclaim(pool: TPool, kept: BasePart?, spared: { BasePart }?): boolean
	for template, free in pool.Free do
		if template == kept or (spared and table.find(spared, template)) then continue end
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
	if pooled then
		enter(pool)
		return pooled
	end
	if pool.Count >= pool.Limit and not reclaim(pool) then return nil end

	pool.Count += 1
	local holder = pool.Holder
	if not holder then
		holder = newModel()
		holder.Parent = folderOf(pool)
		pool.Holder = holder
	end
	return build(template, holder)
end

-- One more parked copy of `template`, out of the world with the rest of its batch.
local function park(pool: TPool, template: BasePart)
	local free = pool.Free[template]
	if not free then
		free = {}
		pool.Free[template] = free
	end
	local making = pool.Making or newModel()
	pool.Making = making
	pool.Count += 1
	pool.MakingCount += 1
	free[#free + 1] = build(template, making)
	if pool.MakingCount >= BATCH then enter(pool) end
end

-- Parked copies of `template` built onto the free list, at most `most` this call, until the pool holds `target` in
-- all; true once it does. For an owner that takes hundreds at once: each new piece's joint is physics work on the next
-- step, 900 in one frame 23 ms there and 15 a frame under 5 ms (a Studio playtest, 2026-11-28), so they are built a
-- few a frame before the fight needs them.
function motorParts.Warm(pool: TPool, template: BasePart, target: number, most: number): boolean
	local goal = math.min(target, pool.Limit)
	for _ = 1, math.min(most, goal - pool.Count) do
		park(pool, template)
	end
	if pool.Count < goal then return false end

	enter(pool)
	return true
end

-- As Warm, until `count` copies of `template` itself are parked (or the pool is full, unless `isRebuilding`: then what is
-- parked for others is rebuilt as this, but for those `spared`): for one of several looks.
function motorParts.WarmFree(
	pool: TPool,
	template: BasePart,
	count: number,
	most: number,
	isRebuilding: boolean?,
	spared: { BasePart }?
): boolean
	for _ = 1, most do
		local free = pool.Free[template]
		local isFull = pool.Count >= pool.Limit
		if (free and #free >= count) or (isFull and not (isRebuilding and reclaim(pool, template, spared))) then
			enter(pool)
			return true
		end
		park(pool, template)
	end
	return false
end

export type TWant = { Template: BasePart, Count: number }

-- `counts` (a template's name: how many) as WarmSet takes them; nil while `folder` or a template of it is missing.
function motorParts.WantsOf(folder: Instance?, counts: { [string]: number }): { TWant }?
	local wants = {}
	for name, count in counts do
		local template = if folder then folder:FindFirstChild(name) else nil
		if not template or not template:IsA("BasePart") then return nil end
		wants[#wants + 1] = { Template = template, Count = count }
	end
	return wants
end

-- Copies of several templates parked together, at most `most` this call, until each has its `Count` free (or the pool is
-- full); true once they do. They enter the world in one Model: asked for one template after another (WarmFree), each piece
-- of the later ones would enter alone.
function motorParts.WarmSet(pool: TPool, wants: { TWant }, most: number): boolean
	local left = most
	for _, want in wants do
		local free = pool.Free[want.Template]
		for _ = (if free then #free else 0) + 1, want.Count do
			if pool.Count >= pool.Limit then break end
			if left <= 0 then return false end
			park(pool, want.Template)
			left -= 1
		end
	end
	enter(pool)
	return true
end

-- The whole of the pool made ready for `template`, `most` pieces a call: what it lacks is built, then what is parked for
-- others is rebuilt as this. For a pool whose one user changes template (the Spider Queen's white thread after the red
-- Queen's): Warm took its 900 red threads as built, and each sac rebuilt a hundred in its own frame, 38 ms for three.
-- True once all of it is. `spared`: other templates its user draws with too, whose copies (WarmFree) are left.
function motorParts.WarmWhole(pool: TPool, template: BasePart, most: number, spared: { BasePart }?): boolean
	for _ = 1, most do
		if pool.Count >= pool.Limit and not reclaim(pool, template, spared) then
			enter(pool)
			return true
		end
		park(pool, template)
	end
	return false
end

-- Out of sight, still its owner's.
function motorParts.Hide(mover: TMover)
	mover.Joint.Transform = mover.Park
end

function motorParts.Release(pool: TPool, mover: TMover)
	motorParts.Hide(mover)
	local free = pool.Free[mover.Template]
	if not free then
		free = {}
		pool.Free[mover.Template] = free
	end

	free[#free + 1] = mover
end

return motorParts
