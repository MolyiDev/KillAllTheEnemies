-- One stud block thrown on an arc: the Rock Worm's rock, the Nest Walker's egg. Each look keeps its few parts and uses them
-- again. Its owner steps it on its own clock and draws what it does to the floor.
local Workspace = game:GetService("Workspace")

local lobbedBlock = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Lying, it swells by this share and rocks this far (radians) from FROM to TO radians a second, by when it opens.
	SWELL = 0.18,
	ROCK = 0.14,
	ROCK_FROM = 22,
	ROCK_TO = 52,
})

export type TLook = {
	Size: number,
	Color: Color3,
	-- How high over the straight line it goes, and its whole turns on the way.
	Height: number,
	Turns: number,
	Free: { Part },
}
export type TLob = {
	Look: TLook,
	Part: Part,
	From: Vector3,
	To: Vector3,
	Facing: CFrame,
	LeftAt: number,
	Seconds: number,
	-- How long it lies there before it opens (0: it is gone as it lands).
	Lies: number,
}

function lobbedBlock.NewLook(size: number, color: Color3, height: number, turns: number): TLook
	return { Size = size, Color = color, Height = height, Turns = turns, Free = {} }
end

local function newPart(look: TLook): Part
	local part = Instance.new("Part")
	part.Name = "Lobbed"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.one * look.Size
	part.Color = look.Color
	part.TopSurface = Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Inlet
	return part
end

-- A block of `look` held at `at`, to be moved by its owner until it is thrown.
function lobbedBlock.Take(look: TLook, at: CFrame): Part
	local part = table.remove(look.Free) or newPart(look)
	part.CFrame = at
	part.Parent = Workspace.Terrain
	return part
end

function lobbedBlock.Give(look: TLook, part: Part)
	part.Parent = nil
	part.Size = Vector3.one * look.Size
	table.insert(look.Free, part)
end

-- `part` leaves from where it is for the floor at `floor`, there `seconds` on from `clock`.
function lobbedBlock.Throw(look: TLook, part: Part, floor: Vector3, clock: number, seconds: number, lies: number): TLob
	local from = part.Position
	local to = floor + UP * look.Size / 2
	local way = (to - from) * Vector3.new(1, 0, 1)
	return {
		Look = look,
		Part = part,
		From = from,
		To = to,
		Facing = if way.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, way) else CFrame.identity,
		LeftAt = clock,
		Seconds = math.max(seconds, 1 / 60),
		Lies = lies,
	}
end

-- One frame of it at `clock`: whether it is on the floor, and whether it is done (its owner gives its part back).
function lobbedBlock.Step(lob: TLob, clock: number): (boolean, boolean)
	local look, part = lob.Look, lob.Part
	local t = clock - lob.LeftAt
	local u = math.min(t / lob.Seconds, 1)
	if u < 1 then
		local at = lob.From:Lerp(lob.To, u) + UP * (look.Height * 4 * u * (1 - u))
		part.CFrame = CFrame.new(at) * lob.Facing * CFrame.Angles((u - 1) * look.Turns * 2 * math.pi, 0, 0)
		return false, false
	end
	if t >= lob.Seconds + lob.Lies then return true, true end

	local ripe = (t - lob.Seconds) / lob.Lies
	local grown = 1 + Tune.SWELL * ripe
	local rock = math.sin(t * (Tune.ROCK_FROM + (Tune.ROCK_TO - Tune.ROCK_FROM) * ripe)) * Tune.ROCK * ripe
	part.Size = Vector3.one * look.Size * grown
	part.CFrame = CFrame.new(lob.To + UP * look.Size * (grown - 1) / 2) * lob.Facing * CFrame.Angles(0, 0, rock)
	return true, false
end

return lobbedBlock
