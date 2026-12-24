-- A crystal's answer to a strike of the breaker's ray (breakerTune.ANGER's Answers; the server's word is Missions.BravoRaised):
-- the floor torn open from its foot to where one of the big ones climbs out, blocks of it leaning off both banks and violet
-- spikes driven up between them, each taller than the last, over breakerTune.ANSWER_SECONDS; the floor blown out there and a
-- crown of tall ones standing round the hole while it climbs, which bursts as it stands up. Things with a shape and no lines
-- on the floor (VFX.md 125). The spikes are copies of the crystal's own prisms, so they are its paint. breakerShow drives it.
local Workspace = game:GetService("Workspace")
local breakerBlast = require(script.Parent.breakerBlast)
local siegeFx = require(script.Parent.siegeFx)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local trexFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.trexFx)

local breakerAnswer = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PARK = CFrame.new(0, -500, 0)
local VIOLET = Color3.fromRGB(176, 92, 255)

local Tune = table.freeze({
	-- The crack: from FROM studs off the crystal's middle (clear of its rock), a spike every EVERY studs up to WANDER off its line, LOW to HIGH
	-- tall from its start to its end, leaning the way it runs by LEAN and to its own side by SIDE (radians).
	FROM = 9,
	EVERY = 1.7,
	WANDER = 1.1,
	LOW = 2.6,
	HIGH = 8.5,
	LEAN = 0.5,
	SIDE = 0.35,
	-- Its banks: a block of the floor each side every BANK_EVERY studs, this far out, standing this long.
	BANK_EVERY = 2.4,
	BANK_OUT = NumberRange.new(2.4, 3.6),
	BANK_HOLD = NumberRange.new(1.6, 2.4),
	-- The crown: this many round the hole, this far out, this tall, leaning out by CROWN_LEAN, coming up over CROWN_OVER; and
	-- the floor blown out under it.
	CROWN = 10,
	CROWN_OUT = NumberRange.new(5.4, 6.8),
	CROWN_TALL = NumberRange.new(9, 13),
	CROWN_LEAN = NumberRange.new(0.32, 0.6),
	CROWN_OVER = 0.16,
	CRATER = 9,
	CRATER_HOLD = 2.6,
	RUBBLE = 12,
	-- Every other one is this much of its height, so its rim is a crown's and not a fence's.
	CROWN_SHORT = 0.62,
	-- The light out of it while its crown stands (VFX.md 86: a glow that stays), and as it opens.
	GLOW = 0.35,
	FLASH = 0.8,
	FLASH_RATE = 6,
	GLOW_RANGE = 20,
	GLOW_STEPS = 20,
	-- Up over RISE, a little past and back; a share BURIED of each stays in the floor.
	RISE = 0.11,
	PAST = 0.14,
	BURIED = 0.22,
	-- The crown stands until it bursts, CROWN_SECONDS after it is up (a Stone Colossus is on his feet then); the crack's go
	-- back into the floor from the crystal out, from LINE_SECONDS on.
	CROWN_SECONDS = 2.9,
	LINE_SECONDS = 1.7,
	SINK = 0.4,
	SINK_WAVE = 0.05,
	-- A prism this share as slender as its slimmest may be a spike.
	SLIM = 0.7,
	-- What a crown bursts into, how fast; and the most blocks of the floor and spikes standing at once.
	SHARDS = 22,
	SHARD_SPEED = 30,
	SLABS = 90,
	SPIKES_MOST = 48,
})

type TSpike = {
	Part: BasePart,
	Rest: CFrame,
	Tall: number,
	UpAt: number,
	GoesAt: number,
	-- Burst rather than sunk.
	IsCrown: boolean,
	IsUp: boolean,
	IsStill: boolean,
}
type THole = {
	At: Vector3,
	OpensAt: number,
	BurstsAt: number,
	IsOpen: boolean,
	Color: Color3,
	Prisms: { BasePart },
	Light: PointLight?,
	Lit: number,
}

-- What the floor throws where a spike breaks it, filled by its owner.
breakerAnswer.OnGround = function(_at: Vector3) end
-- The hole blown open at a place, and its crown bursting.
breakerAnswer.OnOpen = function(_at: Vector3) end
breakerAnswer.OnBurst = function(_at: Vector3) end

local slabs: brokenFloor.TPool? = nil
local blocks: { BasePart } = {}
local templates: { BasePart } = {}
local spare: { [string]: { BasePart } } = {}
local spikes: { TSpike } = {}
local holes: { THole } = {}
local folder: Folder? = nil
local clock = 0
local random = Random.new()
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

local function roll(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function slimnessOf(prism: BasePart): number
	local size = prism.Size
	return size.Y / math.max(size.X, size.Z, 0.1)
end

local function ready(prisms: { BasePart })
	if #blocks == 0 then
		for index, size in { Vector3.new(2.6, 1.8, 3), Vector3.new(3.6, 2.2, 3.8), Vector3.new(4.8, 2.6, 4.4) } do
			local block = Instance.new("Part")
			block.Name = `Block{index}`
			block.Size = size
			block.Material = Enum.Material.Plastic
			block.TopSurface = Enum.SurfaceType.Studs
			block.Anchored = true
			block.CanCollide, block.CanQuery, block.CanTouch, block.CastShadow = false, false, false, false
			blocks[index] = block
		end
	end
	if #templates > 0 then return end
	-- Only its slender ones: a stub drawn as tall as these is a fat gem.
	local slimmest = 0
	for _, prism in prisms do
		slimmest = math.max(slimmest, slimnessOf(prism))
	end
	for index, prism in prisms do
		if slimnessOf(prism) < slimmest * Tune.SLIM then continue end
		local spike = prism:Clone()
		spike:ClearAllChildren()
		local surface = prism:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface:Clone().Parent = spike end
		spike.Name = `Spike{index}`
		spike.Transparency = 0
		spike.Anchored = true
		spike.CanCollide, spike.CanQuery, spike.CanTouch, spike.CastShadow = false, false, false, false
		table.insert(templates, spike)
	end
end

local function folderOf(): Folder
	local made = folder
	if made then return made end
	local parent = Instance.new("Folder")
	parent.Name = "BreakerAnswer"
	parent.Parent = Workspace
	folder = parent
	return parent
end

local function take(tall: number): BasePart?
	if #spikes >= Tune.SPIKES_MOST or #templates == 0 then return nil end
	local template = templates[random:NextInteger(1, #templates)]
	local kept = spare[template.Name]
	local part = if kept then table.remove(kept) else nil
	if not part then
		local made = template:Clone()
		made.Parent = folderOf()
		part = made
	end
	local spike = part :: BasePart
	spike.Size = template.Size * (tall / math.max(template.Size.Y, 0.1))
	return spike
end

local function give(part: BasePart)
	part.CFrame = PARK
	local kept = spare[part.Name]
	if not kept then
		kept = {}
		spare[part.Name] = kept
	end
	table.insert(kept, part)
end

-- A spike out of the floor at `at`, `tall`, standing along `way`, up at `upAt` and gone from `goesAt`.
local function stand(at: Vector3, way: Vector3, tall: number, upAt: number, goesAt: number, isCrown: boolean)
	local part = take(tall)
	if not part then return end
	part.CFrame = PARK
	local up = way.Unit
	local across = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(UP).Unit
	table.insert(spikes, {
		Part = part,
		Rest = CFrame.fromMatrix(at + up * tall * (0.5 - Tune.BURIED), across, up)
			* CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0),
		Tall = tall,
		UpAt = upAt,
		GoesAt = goesAt,
		IsCrown = isCrown,
		IsUp = false,
		IsStill = false,
	})
end

-- The crack from the crystal whose middle on the floor is `from` to `to`, `seconds` long, and the hole at its end. `prisms`:
-- the crystal's own.
function breakerAnswer.Run(prisms: { BasePart }, from: Vector3, to: Vector3, seconds: number)
	ready(prisms)
	local offset = (to - from) * FLAT
	local length = offset.Magnitude
	if length < Tune.FROM + 2 then return end
	local way = offset.Unit
	local side = way:Cross(UP)
	local run = length - Tune.FROM
	local start = from + way * Tune.FROM
	local share = fxBudget.Share()
	local _, _, color = trexFx.FloorUnder(from + offset * 0.6)
	local pool = slabs or brokenFloor.NewPool("BreakerAnswer", Tune.SLABS)
	slabs = pool

	-- It gathers speed: slow out of the crystal, quick at its end.
	local function timeOf(out: number): number
		return seconds * (out / run) ^ 0.7
	end
	local hand, count = 1, 0
	for out = 0, run - 3, Tune.EVERY / math.max(share, 0.5) do
		hand, count = -hand, count + 1
		local u = out / run
		local at = start + way * out + side * hand * random:NextNumber(0.2, Tune.WANDER)
		at = Vector3.new(at.X, to.Y, at.Z)
		local lean = UP + way * Tune.LEAN + side * hand * random:NextNumber(0, Tune.SIDE)
		local tall = (Tune.LOW + (Tune.HIGH - Tune.LOW) * u) * random:NextNumber(0.85, 1.15)
		stand(at, lean, tall, clock + timeOf(out), clock + Tune.LINE_SECONDS + count * Tune.SINK_WAVE, false)
	end
	for out = 0, run - 3, Tune.BANK_EVERY / math.max(share, 0.4) do
		for _, bank in { -1, 1 } do
			local at = start + way * (out + random:NextNumber(-0.8, 0.8)) + side * bank * roll(Tune.BANK_OUT)
			local lean = (side * bank + UP * random:NextNumber(0.7, 1.2) + way * random:NextNumber(-0.2, 0.4)).Unit
			local block = blocks[random:NextInteger(1, 2)]
			brokenFloor.Push(pool, block, color, at, lean, timeOf(out), roll(Tune.BANK_HOLD))
		end
	end
	table.insert(holes, {
		At = to,
		OpensAt = clock + seconds,
		BurstsAt = clock + seconds + Tune.CROWN_SECONDS,
		IsOpen = false,
		Color = color,
		Prisms = prisms,
		Light = nil,
		Lit = 0,
	})
end

local function newLight(at: Vector3): PointLight
	local host = Instance.new("Part")
	host.Name = "Light"
	host.Size = Vector3.one
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide, host.CanQuery, host.CanTouch = false, false, false
	host.CFrame = CFrame.new(at)
	local light = Instance.new("PointLight")
	light.Color = VIOLET
	light.Range = Tune.GLOW_RANGE
	light.Brightness = 0
	light.Parent = host
	host.Parent = folderOf()
	return light
end

-- The floor blown out where the crack ends, and the crown up round the hole.
local function open(hole: THole)
	hole.IsOpen = true
	local at = hole.At
	hole.Light = newLight(at + UP * 3)
	breakerAnswer.OnOpen(at)
	breakerBlast.Throw(at + UP * 1.5, UP, breakerBlast.LANDING, 0.7)
	siegeFx.Chips(at + UP * 2, 24, VIOLET)
	local pool = slabs
	if pool then brokenFloor.Crater(pool, blocks, at, hole.Color, Tune.CRATER, Tune.CRATER_HOLD) end
	for _ = 1, math.round(Tune.RUBBLE * fxBudget.Share()) do
		local angle = random:NextNumber(0, 2 * math.pi)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		breakerBlast.Rubble(
			at + out * 2 + UP,
			out * random:NextNumber(10, 30) + UP * random:NextNumber(38, 72),
			hole.Color,
			at.Y
		)
	end
	local first = random:NextNumber(0, 2 * math.pi)
	for index = 1, Tune.CROWN do
		local angle = first + (index + random:NextNumber(-0.25, 0.25)) * 2 * math.pi / Tune.CROWN
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		stand(
			at + out * roll(Tune.CROWN_OUT),
			UP + out * roll(Tune.CROWN_LEAN),
			roll(Tune.CROWN_TALL) * (if index % 2 == 0 then Tune.CROWN_SHORT else 1),
			clock + random:NextNumber(0, Tune.CROWN_OVER),
			hole.BurstsAt,
			true
		)
	end
end

-- `spike` up, standing, or on its way back. Whether it is done.
local function stepSpike(spike: TSpike): boolean
	local age = clock - spike.UpAt
	if age < 0 then return false end
	local rest = spike.Rest
	if not spike.IsUp then
		spike.IsUp = true
		local foot = rest.Position - rest.UpVector * spike.Tall * (0.5 - Tune.BURIED)
		breakerAnswer.OnGround(foot)
		siegeFx.Chips(foot + UP * 0.6, 3, VIOLET)
	end
	local going = clock - spike.GoesAt
	if going >= 0 then
		if spike.IsCrown then
			siegeFx.Chips(rest.Position, 6, VIOLET)
			return true
		end
		local u = going / Tune.SINK
		if u >= 1 then return true end
		table.insert(moveParts, spike.Part)
		table.insert(moveFrames, rest * CFrame.new(0, -spike.Tall * u * u, 0))
		return false
	end
	if spike.IsStill then return false end
	local u = math.min(age / Tune.RISE, 1)
	local up = 1 - (1 - u) ^ 3 + Tune.PAST * math.exp(-age / 0.07) * math.sin(math.min(age, 0.4) * 28)
	table.insert(moveParts, spike.Part)
	table.insert(moveFrames, rest * CFrame.new(0, (up - 1) * spike.Tall, 0))
	if age > 0.45 then spike.IsStill = true end
	return false
end

-- Every crown bursts now and every crack closes: the crystal they came out of is gone.
function breakerAnswer.End()
	for _, hole in holes do
		hole.BurstsAt = math.min(hole.BurstsAt, clock)
	end
	for _, spike in spikes do
		spike.GoesAt = math.min(spike.GoesAt, clock)
	end
end

-- `hole`'s light settling from its flash, until its crown bursts. Whether it is done.
local function stepHole(hole: THole): boolean
	if not hole.IsOpen then
		if clock >= hole.OpensAt then open(hole) end
		return false
	end
	local light = hole.Light
	if clock >= hole.BurstsAt then
		if light and light.Parent then light.Parent:Destroy() end
		return true
	end
	local flash = math.exp(-Tune.FLASH_RATE * (clock - hole.OpensAt))
	local lit = math.round((Tune.GLOW + (Tune.FLASH - Tune.GLOW) * flash) * Tune.GLOW_STEPS) / Tune.GLOW_STEPS
	if light and lit ~= hole.Lit then
		hole.Lit = lit
		light.Brightness = lit
	end
	return false
end

-- Once a frame, `dt` seconds of the match on, at its `scale`.
function breakerAnswer.Step(dt: number, scale: number)
	clock += dt
	if slabs then brokenFloor.Step(slabs, scale) end
	for index = #holes, 1, -1 do
		local hole = holes[index]
		if not stepHole(hole) then continue end
		table.remove(holes, index)
		breakerAnswer.OnBurst(hole.At)
		breakerBlast.Shards(hole.Prisms, hole.At + UP * 3, UP * 0.3, Tune.SHARDS, Tune.SHARD_SPEED, hole.At.Y)
	end
	if #spikes == 0 then return end
	table.clear(moveParts)
	table.clear(moveFrames)
	for index = #spikes, 1, -1 do
		local spike = spikes[index]
		if not stepSpike(spike) then continue end
		give(spike.Part)
		spikes[index] = spikes[#spikes]
		spikes[#spikes] = nil
	end
	if #moveParts > 0 then Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- All of it gone at once.
function breakerAnswer.Clear()
	table.clear(spikes)
	table.clear(holes)
	table.clear(spare)
	table.clear(templates)
	local made = folder
	folder = nil
	if made then made:Destroy() end
end

return breakerAnswer
