-- What the Giant Hands do to the floor (giantHandsFx): its own blocks, two studs square, shaken where a hand will come, stood
-- up round the hole it comes out of, run out as a wave from a palm's blow and pushed aside by a wrist going through it; cracks
-- with molten light in them, the hole itself, the stamp of a palm and the furrows of its claws. It all closes again clean.
-- The Core's own hands do it so (the Game place's shatteredFloor); this is that, for every place, on templates: a block has
-- one life (up at once, held, and down) and a cell of the floor is up once at a time, whoever asks. Everything here is
-- pooled and stepped once a frame (Step), nothing is simulated, and what lies still is not written.
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local floorGaps = require(script.Parent.floorGaps)
local floorMap = require(script.Parent.floorMap)
local fxBudget = require(script.Parent.fxBudget)
local motorParts = require(script.Parent.motorParts)
local nearView = require(script.Parent.nearView)

local giantHandsFloor = {}

local UP = Vector3.yAxis
local Tune = table.freeze({
	-- The blocks' cells, on the map's studs, and a great wave's.
	CELL = 2,
	WIDE = 4,
	BLOCKS = 200,
	WIDES = 75,
	-- Up in RISES, down at FALL studs a second more each second, one hop of HOP of its height; or sunk over SINKS.
	RISES = 0.055,
	FALL = 88,
	HOP = 0.22,
	SINKS = 0.3,
	-- A wave is whole this far off the feet of who made it, and that much of itself at them.
	CALM_FROM = 4,
	CALM_OVER = 10,
	CALM_LEAST = 0.1,
	-- Each is this much lighter or darker than its floor.
	TONE = 0.07,
	-- Under its floor by this much at the end, so its studs never fight the floor's.
	UNDER = 0.06,
	-- Floors looked for a frame, all told.
	READS = 16,
	LOOK_UP = 4,
	LOOK_DOWN = 12,
	-- Marks over the floor, and the most of them at once.
	OVER = 0.07,
	MARKS = 64,
	COOL_STEPS = 12,
	-- A mark closes over this last share of its life.
	THINS = 0.34,
})

-- What glows in a crack as it cools, by the share of its life gone. It goes brown and is gone, never a dark red: that is a stain.
local COOLS = table.freeze({
	{ At = 0, Color = Color3.fromRGB(255, 255, 255) },
	{ At = 0.35, Color = Color3.fromRGB(255, 240, 214) },
	{ At = 0.6, Color = Color3.fromRGB(214, 190, 160) },
	{ At = 0.8, Color = Color3.fromRGB(120, 112, 104) },
	{ At = 1, Color = Color3.fromRGB(50, 50, 50) },
})
local COOL_COLORS: { ColorSequence } = {}
for step = 1, Tune.COOL_STEPS do
	local share = (step - 1) / (Tune.COOL_STEPS - 1)
	local index = 1
	while index < #COOLS - 1 and share > COOLS[index + 1].At do
		index += 1
	end
	local from, to = COOLS[index], COOLS[index + 1]
	COOL_COLORS[step] = ColorSequence.new(from.Color:Lerp(to.Color, (share - from.At) / (to.At - from.At)))
end

-- And how much of it is seen: only the dark of the crack is left at the end.
local HEATS_LEFT: { NumberSequence } = {}
for step = 1, Tune.COOL_STEPS do
	HEATS_LEFT[step] = NumberSequence.new(math.clamp(((step - 1) / (Tune.COOL_STEPS - 1) - 0.25) / 0.35, 0, 1))
end

type TBlock = {
	At: Vector3,
	Key: number,
	From: number,
	High: number,
	Way: Vector3,
	Lean: number,
	Push: number,
	Hold: number,
	Yaw: number,
	IsSoft: boolean,
	IsWide: boolean,
	Mover: motorParts.TMover?,
	-- Where its middle is as it lies in the floor.
	Rest: Vector3,
	Faded: number,
}
-- The stamps of a palm: they fade where they lie, the others close.
local PRINTS: { [string]: boolean } = table.freeze({ Print = true, PrintLeft = true })

-- A mark that lies: one flat Beam or two (the dark of it, the heat in it), from Ends[1] to Ends[2].
export type TMark = {
	Name: string,
	Beams: { Beam },
	Ends: { Attachment },
	Wide: number,
	Long: number,
	Way: Vector3,
	From: Vector3,
	-- It runs out over RunFor seconds from BornAt, and lives Life from WholeAt (math.huge: until it is let go).
	BornAt: number,
	RunFor: number,
	WholeAt: number,
	Life: number,
	Step: number,
	Thin: number,
	IsShown: boolean,
	IsRun: boolean,
}

local pool = motorParts.NewPool("GiantHandsBlocks", Tune.BLOCKS)
local blocks: { TBlock } = {}
local taken: { [number]: boolean } = {}
local templates: { BasePart } = {}
local marks: { TMark } = {}
local spare: { [string]: { TMark } } = {}
local made = 0
local kit: Instance? = nil
local params: RaycastParams? = nil
local clock = 0
local reads = 0
local random = Random.new()

function giantHandsFloor.SetKit(folder: Instance?)
	kit = folder
	if #templates > 0 or not folder then return end
	local held = folder:FindFirstChild("Blocks")
	if not held then return end
	-- The small one, then the wide.
	for index = 1, 2 do
		templates[index] = held:FindFirstChild(`Block{index}`) :: BasePart
	end
end

-- What the floor is looked for in (worldParams).
function giantHandsFloor.SetParams(asked: RaycastParams?)
	params = asked
end

-- The floor at `at`: where, its normal and its part; nil over none and over an open hole.
function giantHandsFloor.Under(at: Vector3): (Vector3?, Vector3, BasePart?)
	if floorGaps.IsOver(at) then return nil, UP, nil end
	return floorMap.Under(at + UP * Tune.LOOK_UP, Tune.LOOK_UP + Tune.LOOK_DOWN, params)
end

-- ================================================================ Its blocks

-- A wide block's are its own: one may lie over four small ones.
local function keyOf(at: Vector3, isWide: boolean): number
	return (math.floor(at.X / Tune.CELL) * 8192 + math.floor(at.Z / Tune.CELL)) * 2 + (if isWide then 1 else 0)
end

-- The middle of the cell `at` is in.
local function snap(at: Vector3, isWide: boolean): Vector3
	local cell = if isWide then Tune.WIDE else Tune.CELL
	return Vector3.new((math.floor(at.X / cell) + 0.5) * cell, at.Y, (math.floor(at.Z / cell) + 0.5) * cell)
end

-- The cell `at` is in goes up in `wait` seconds: `high` studs, leaning `lean` over `way` and pushed `push` along it, for `hold`
-- seconds; then it is let go, or sinks (`isSoft`). Nothing when it is up already.
function giantHandsFloor.Lift(
	at: Vector3,
	wait: number,
	high: number,
	way: Vector3,
	lean: number,
	push: number,
	hold: number,
	isSoft: boolean,
	isWide: boolean?
)
	local wide = isWide == true
	local spot = snap(at, wide)
	local key = keyOf(spot, wide)
	if taken[key] then return end
	taken[key] = true
	blocks[#blocks + 1] = {
		At = spot,
		Key = key,
		From = clock + wait,
		High = high,
		Way = way,
		Lean = lean,
		Push = push,
		Hold = hold,
		Yaw = random:NextNumber(-0.16, 0.16),
		IsSoft = isSoft,
		IsWide = wide,
		Mover = nil,
		Rest = spot,
		Faded = 0,
	}
end

local function each(
	center: Vector3,
	outer: number,
	isWide: boolean,
	run: (spot: Vector3, way: Vector3, far: number) -> ()
)
	local cell = if isWide then Tune.WIDE else Tune.CELL
	local reach = math.ceil(outer / cell)
	for ix = -reach, reach do
		for iz = -reach, reach do
			local spot = snap(center + Vector3.new(ix * cell, 0, iz * cell), isWide)
			local off = Vector3.new(spot.X - center.X, 0, spot.Z - center.Z)
			local far = off.Magnitude
			if far > outer or far < 0.1 then continue end
			run(spot, off / far, far)
		end
	end
end

-- The floor stood up round what comes through it at `at`, from `inner` to `outer` studs, `high` at most, leaning away.
function giantHandsFloor.Crown(at: Vector3, inner: number, outer: number, high: number, hold: number)
	each(at, outer, false, function(spot, way, far)
		if far < inner then return end
		local near = 1 - math.clamp((far - inner) / math.max(outer - inner, 1), 0, 1)
		giantHandsFloor.Lift(
			spot,
			(1 - near) * 0.05,
			high * (0.3 + 0.7 * near) * random:NextNumber(0.65, 1.1),
			way,
			0.25 + 0.5 * random:NextNumber(),
			0.3 + 0.8 * near,
			hold * random:NextNumber(0.85, 1.1),
			true
		)
	end)
end

-- The floor shaking before something comes: blocks hopping round `at`, out to `reach`, over `seconds`.
function giantHandsFloor.Tremble(at: Vector3, reach: number, seconds: number)
	local share = math.clamp(fxBudget.Share(), 0.4, 1)
	each(at, reach, false, function(spot, way, far)
		if random:NextNumber() > 0.62 * share then return end
		giantHandsFloor.Lift(
			spot,
			random:NextNumber(0, seconds * 0.55) * (far / reach),
			random:NextNumber(0.25, 0.6),
			way,
			random:NextNumber(0.04, 0.16),
			0,
			0,
			false
		)
	end)
end

-- A blow at `at`: the floor runs out from it as one wave of great blocks, from `inner` to `outer` studs at `speed`, lower the
-- further it gets; every other one of them, or with `hold` all of them, tipped up and held for so many seconds: a crown.
-- Round `feet` it stays down: they stand on it.
function giantHandsFloor.Ripple(
	at: Vector3,
	inner: number,
	outer: number,
	speed: number,
	high: number,
	feet: Vector3,
	hold: number?
)
	local share = math.clamp(fxBudget.Share(), 0.35, 1)
	local cell = Tune.WIDE
	-- None of it past its edge, nor leaning over it.
	local edge = outer - cell * (if hold then 0.7 else 0.5)
	local toFeet = Vector3.new(feet.X - at.X, 0, feet.Z - at.Z)
	toFeet = if toFeet.Magnitude > 0.1 then toFeet.Unit else Vector3.zero
	each(at, edge, true, function(spot, way, far)
		if far < inner then return end
		-- A crown has gaps in it, or it is a hill, and none of it on its maker's side: they are to see what is in it.
		if hold and (way:Dot(toFeet) > 0.35 or random:NextNumber() < 0.12) then return end
		if not hold and (math.floor(spot.X / cell) + math.floor(spot.Z / cell)) % 2 ~= 0 then return end
		if random:NextNumber() > share then return end
		local off = Vector3.new(spot.X - feet.X, 0, spot.Z - feet.Z).Magnitude
		local calm = math.clamp((off - Tune.CALM_FROM) / Tune.CALM_OVER, Tune.CALM_LEAST, 1)
		local left = calm - calm * (if hold then 0.15 else 0.5) * (far - inner) / math.max(edge - inner, 1)
		giantHandsFloor.Lift(
			spot,
			(far - inner) / speed,
			high * left * (if hold then random:NextNumber(0.8, 1.08) else random:NextNumber(0.8, 1.15)),
			way,
			(if hold then random:NextNumber(0.5, 0.85) else 0.42) * left,
			0.3,
			hold or 0.02,
			false,
			true
		)
	end)
end

-- ================================================================ What lies on it

local function newMark(name: string): TMark?
	local folder = kit
	if not folder then return nil end
	local beams = {}
	local ends = { Instance.new("Attachment"), Instance.new("Attachment") }
	for _, attachment in ends do
		attachment.Name = "GiantHandsMark"
		attachment.Parent = Workspace.Terrain
	end
	-- Three cracks by turns, two furrows: side by side no two are the same.
	made += 1
	local sources = if name == "Crack"
		then { `CrackHot{made % 3 + 1}`, `CrackChar{made % 3 + 1}` }
		elseif name == "Rake" then { `RakeHot{made % 2 + 1}`, `RakeChar{made % 2 + 1}` }
		else { name }
	for index, source in sources do
		local found = folder:FindFirstChild(source)
		if not found or not found:IsA("Beam") then return nil end
		local beam = found:Clone()
		beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
		beam.Parent = Workspace.Terrain
		beams[index] = beam
	end
	return {
		Name = name,
		Beams = beams,
		Ends = ends,
		Wide = 1,
		Long = 1,
		Way = -Vector3.zAxis,
		From = Vector3.zero,
		BornAt = 0,
		RunFor = 0,
		WholeAt = math.huge,
		Life = 1,
		Step = 0,
		Thin = 1,
		IsShown = false,
		IsRun = false,
	}
end

local function show(mark: TMark, isShown: boolean)
	if mark.IsShown == isShown then return end
	mark.IsShown = isShown
	for _, beam in mark.Beams do
		beam.Enabled = isShown
	end
end

local function widen(mark: TMark, share: number)
	mark.Thin = share
	local wide = mark.Wide * share
	for _, beam in mark.Beams do
		beam.Width0, beam.Width1 = wide, wide
	end
end

-- A mark of kind `name` ("Crack", "Rake", "Hole", "Print", "PrintLeft") from `from` along the flat `way`, `long` and `wide`
-- studs, on a floor whose normal is `normal`; run out over `runs` seconds after `wait`, whole for `life` (math.huge: until
-- End). Nil with none to spare.
function giantHandsFloor.Mark(
	name: string,
	from: Vector3,
	normal: Vector3,
	way: Vector3,
	long: number,
	wide: number,
	wait: number,
	runs: number,
	life: number
): TMark?
	-- Cracks are the many: with a squad's hands out at once it is those that go without.
	if #marks >= Tune.MARKS and name == "Crack" then return nil end
	local free = spare[name]
	local mark = if free then table.remove(free) else nil
	if not mark then mark = newMark(name) end
	if not mark then return nil end
	local along = way - normal * way:Dot(normal)
	along = if along.Magnitude > 1e-3 then along.Unit else way
	mark.Wide, mark.Long, mark.Way, mark.From = wide, long, along, from + normal * Tune.OVER
	mark.BornAt, mark.RunFor, mark.Life = clock + wait, runs, life
	mark.WholeAt, mark.Step, mark.IsRun = if life == math.huge then math.huge else clock + wait + runs, 1, false
	if #mark.Beams > 1 or name == "Hole" then
		mark.Beams[1].Color = COOL_COLORS[1]
		mark.Beams[1].Transparency = HEATS_LEFT[1]
	end
	widen(mark, 1)
	if PRINTS[name] then mark.Beams[1].Transparency = NumberSequence.new(0) end
	local frame = CFrame.fromMatrix(mark.From, along, normal:Cross(along))
	mark.Ends[1].CFrame = frame
	mark.Ends[2].CFrame = frame
	marks[#marks + 1] = mark
	return mark
end

-- Its far end now (a furrow behind a claw), over the floor by as much as it is.
function giantHandsFloor.Run(mark: TMark, to: Vector3)
	local off = to - mark.From
	local flat = off - UP * off.Y
	if flat.Magnitude < 0.3 then return end
	mark.IsRun = true
	local way = flat.Unit
	local frame = CFrame.fromMatrix(mark.From, way, UP:Cross(way))
	mark.Ends[1].CFrame = frame
	mark.Ends[2].CFrame = frame + flat
	show(mark, true)
end

-- It closes over `seconds` from now.
function giantHandsFloor.End(mark: TMark, seconds: number)
	if mark.WholeAt ~= math.huge then return end
	mark.WholeAt, mark.Life = clock, seconds
end

local function stepMark(mark: TMark): boolean
	local age = clock - mark.BornAt
	if age < 0 then return false end
	if not mark.IsRun then
		local ran = if mark.RunFor > 0 then math.clamp(age / mark.RunFor, 0, 1) else 1
		ran = 1 - (1 - ran) ^ 2
		mark.Ends[2].Position = mark.From + mark.Way * math.max(mark.Long * ran, 0.05)
		show(mark, true)
		mark.IsRun = ran >= 1
	end
	if clock <= mark.WholeAt then return false end
	local share = (clock - mark.WholeAt) / mark.Life
	if share >= 1 then
		show(mark, false)
		return true
	end
	if #mark.Beams > 1 then
		local step = math.min(math.floor(share * Tune.COOL_STEPS) + 1, Tune.COOL_STEPS)
		if step ~= mark.Step then
			mark.Step = step
			mark.Beams[1].Color = COOL_COLORS[step]
			mark.Beams[1].Transparency = HEATS_LEFT[step]
		end
	end
	if mark.Name == "Hole" then
		local step = math.min(math.floor(share * 6) + 1, 6)
		if step ~= mark.Step then
			mark.Step = step
			mark.Beams[1].Color = COOL_COLORS[math.min(3 + step, Tune.COOL_STEPS)]
		end
	end
	-- Shut from its edges in, in steps: written when it has changed.
	local thin = math.ceil(math.clamp((1 - share) / (if mark.Name == "Hole" then 1 else Tune.THINS), 0, 1) * 10) / 10
	if thin ~= mark.Thin and PRINTS[mark.Name] then
		-- A stamp fills up again: it is gone where it lies.
		mark.Thin = thin
		mark.Beams[1].Transparency = NumberSequence.new(1 - thin)
	elseif thin ~= mark.Thin then
		widen(mark, thin)
		if mark.Name == "Hole" then
			local half = mark.Way * (mark.Long * thin / 2)
			local middle = mark.From + mark.Way * (mark.Long / 2)
			mark.Ends[1].Position, mark.Ends[2].Position = middle - half, middle + half
		end
	end
	return false
end

-- ================================================================ A frame

-- True once it is down again.
local function stepBlock(row: TBlock, eye: Vector3): boolean
	local age = clock - row.From
	if age < 0 then return false end
	local mover = row.Mover
	if not mover then
		if reads <= 0 then
			-- Not this frame: all of its life waits with it.
			row.From = clock
			return false
		end
		reads -= 1
		local spot, _, part = giantHandsFloor.Under(row.At)
		if not spot or math.abs(spot.Y - row.At.Y) > 3 then return true end
		local template = templates[if row.IsWide then 2 else 1]
		mover = if template then motorParts.Take(pool, template) else nil
		if not mover then return true end
		local tone = 1 + random:NextNumber(-Tune.TONE, Tune.TONE)
		local color = if part then part.Color else Color3.new(0.5, 0.5, 0.5)
		mover.Part.Color =
			Color3.new(math.min(color.R * tone, 1), math.min(color.G * tone, 1), math.min(color.B * tone, 1))
		brokenFloor.Dress(mover.Part, template, part)
		row.Mover = mover
		row.Rest = spot - UP * (mover.Size.Y / 2 + Tune.UNDER)
	end
	local up
	if age < Tune.RISES then
		up = 1 - (1 - age / Tune.RISES) ^ 2
	elseif age < Tune.RISES + row.Hold then
		up = 1
	elseif row.IsSoft then
		local u = (age - Tune.RISES - row.Hold) / Tune.SINKS
		if u >= 1 then return true end
		up = 1 - u * u
	else
		local fallen = age - Tune.RISES - row.Hold
		local air = math.sqrt(2 * row.High / Tune.FALL)
		if fallen < air then
			up = 1 - (fallen / air) ^ 2
		else
			local hop = (fallen - air) / (air * 0.7)
			if hop >= 1 then return true end
			up = Tune.HOP * 4 * hop * (1 - hop)
		end
	end
	local at = row.Rest + UP * (row.High * up) + row.Way * (row.Push * up)
	mover.Joint.Transform = CFrame.new(at)
		* CFrame.fromAxisAngle(UP:Cross(row.Way), row.Lean * up)
		* CFrame.Angles(0, row.Yaw * up, 0)
	-- One by the lens is a wall of plain floor.
	local reach = nearView.Reach(mover.Size.Magnitude)
	local away = (at - eye).Magnitude
	if away < reach or row.Faded > 0 then row.Faded = nearView.Fade(mover.Part, row.Faded, away, reach) end
	return false
end

local function free(row: TBlock)
	taken[row.Key] = nil
	local mover = row.Mover
	if not mover then return end
	if row.Faded > 0 then nearView.Write(mover.Part, 0) end
	motorParts.Release(pool, mover)
end

-- Once a frame, `dt` of the match's time.
function giantHandsFloor.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	reads = Tune.READS
	local eye = nearView.Eye()
	for index = #blocks, 1, -1 do
		local row = blocks[index]
		if not stepBlock(row, eye) then continue end
		free(row)
		blocks[index] = blocks[#blocks]
		blocks[#blocks] = nil
	end
	for index = #marks, 1, -1 do
		local mark = marks[index]
		if not stepMark(mark) then continue end
		marks[index] = marks[#marks]
		marks[#marks] = nil
		local list = spare[mark.Name] or {}
		spare[mark.Name] = list
		list[#list + 1] = mark
	end
end

-- Blocks built ahead, `most` a call: true once a fight's are there.
function giantHandsFloor.Warm(most: number): boolean
	local small, wide = templates[1], templates[2]
	if not small or not wide then return false end
	local share = math.clamp(fxBudget.Share(), 0.4, 1)
	return motorParts.WarmFree(pool, wide, math.floor(Tune.WIDES * share), most)
		and motorParts.WarmFree(pool, small, math.floor((Tune.BLOCKS - Tune.WIDES) * share), most)
end

-- Whether nothing of it is out.
function giantHandsFloor.IsStill(): boolean
	return #blocks == 0 and #marks == 0
end

-- How many blocks and marks are out now (the film's counts).
function giantHandsFloor.Count(): (number, number)
	return #blocks, #marks
end

return giantHandsFloor
