-- The living crystal's roots, out in the open (the field's Arches, stage 2 on): each breaks out of the ground at one end, runs over in a bow, prism after
-- prism shoved out of the last one's tip, and drives into the ground at the other. Two strands wound round one another, thick where it comes up and thinner on its way, with thorns
-- off its back. A beat of light runs along it now and then. Violet is the living crystal's alone. The prisms are the shower's own (meteorLayouts).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local Pour = require(script.Parent.Pour)
local Pace = require(script.Parent.Pace)
local Sight = require(script.Parent.Sight)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Arch = {}

local UP = Vector3.yAxis
-- A strand's prisms and how they follow each other; their colours (violet, a pink one here and there).
local KINDS = { "Tower", "Pillar", "Spire", "Blade", "Tower", "Spire" }
local WAYS = { "violet", "violet", "pink", "violet", "violet" }
local THORNS = { "Blade", "Shard", "Stub", "Shard" }
-- One prism to this many times its thickness along, each as much longer than its place so that no gap is left.
local STEP, OVERLAP = 1.7, 1.75
-- The strands: this far off the middle and so many turns round it, as shares of its thickness and of its length; their own thickness.
local STRANDS, OFF, WIND, STRAND = 2, 0.3, 0.75, 0.72
-- How thick it still is at its end.
local TAPER = 0.62
-- Under the ground at both ends.
local UNDER = 3
-- A thorn every so many steps, as long as this many thicknesses, leaning on along it by so much.
local THORN_EVERY, THORN_LONG, THORN_LEAN = 1.6, NumberRange.new(1, 1.9), 0.55
-- It grows this fast (studs a second), each prism out in GROWS, past its place by OVER and back.
local PACE, GROWS, OVER = 26, 0.34, 1.7
-- The beat: this long between two, this fast, and how much brighter it is there; nothing past SEEN.
local BEAT_EVERY, BEAT_PACE, BEAT_WIDE = 6.5, 24, 5
local GLOW, GLOW_BEAT, GLOW_STEP = 0.9, 1.9, 0.25
local SEEN = 150
-- Crossing the ground it throws up this many of its bricks.
local BRICKS = 7

type TPrism = {
	Part: BasePart,
	Surface: SurfaceAppearance?,
	Rest: CFrame,
	Size: Vector3,
	Along: number,
	IsOut: boolean,
	Glow: number,
}
type TArch = {
	Prisms: { TPrism },
	At: number,
	Long: number,
	From: Vector3,
	To: Vector3,
	Phase: number,
	HasBroken: boolean,
	HasLanded: boolean,
	IsOver: boolean,
	IsDead: boolean,
}

local folder: Instance? = nil
local arches: { TArch } = {}
local missing = false

-- A prism of the shower's, by its colour and kind; a plain violet block where the place has none.
local function newPrism(way: string, kind: string): (BasePart, SurfaceAppearance?)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local crystal = if events then events:FindFirstChild("MeteorCrystal") else nil
	local colour = if crystal then crystal:FindFirstChild(way) else nil
	local template = if colour then colour:FindFirstChild(kind) else nil
	if not template then
		if not missing then
			missing = true
			warn("coreLava: no ReplicatedStorage.Models.Events.MeteorCrystal, its roots drawn as plain blocks")
		end
		local part = Pour.NewPart("Root", Vector3.one)
		part.Material, part.Color = Enum.Material.Neon, Color3.fromRGB(150, 70, 255)
		return part, nil
	end
	local part = template:Clone() :: BasePart
	part.Name = "Root"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	-- The shower's painted shine is a picture a side: its own glow is enough.
	for _, child in part:GetChildren() do
		if child:IsA("Texture") or child:IsA("Decal") then child:Destroy() end
	end
	return part, part:FindFirstChildOfClass("SurfaceAppearance")
end

-- Its middle line at `u`: up out of the ground straight, over, and down into it.
local function lineOf(from: Vector3, to: Vector3, high: number, u: number): Vector3
	local flat = from:Lerp(to, u)
	-- Rounder than a thrown thing's way: a root stands up out of the ground.
	local bow = 1 - (2 * u - 1) ^ 2
	return flat + UP * (high * bow ^ 0.72)
end

local function build(row: coreField.TRow, index: number): TArch
	-- Everybody's the same.
	local random = Random.new(index * 71 + 5)
	local from = Vector3.new(row.from[1], row.from[2] - UNDER, row.from[3])
	local to = Vector3.new(row.to[1], row.to[2] - UNDER, row.to[3])
	local high, thick = row.high + UNDER, row.thick
	-- The line walked in even steps.
	local points, lengths = {}, { 0 }
	for i = 0, 64 do
		points[i + 1] = lineOf(from, to, high, i / 64)
		if i > 0 then lengths[i + 1] = lengths[i] + (points[i + 1] - points[i]).Magnitude end
	end
	local long = lengths[#lengths]
	local function at(s: number): (Vector3, Vector3)
		for i = 1, 64 do
			if s > lengths[i + 1] and i < 64 then continue end
			local step = points[i + 1] - points[i]
			return points[i] + step * math.clamp((s - lengths[i]) / (lengths[i + 1] - lengths[i]), 0, 1), step.Unit
		end
		return points[65], Vector3.yAxis
	end
	local side = (to - from) * Vector3.new(1, 0, 1)
	side = if side.Magnitude > 0.1 then side.Unit:Cross(UP) else Vector3.xAxis

	local prisms: { TPrism } = {}
	local function add(
		way: string,
		kind: string,
		foot: Vector3,
		toward: Vector3,
		wide: number,
		tall: number,
		along: number
	)
		local part, surface = newPrism(way, kind)
		local spin = random:NextNumber(0, 2 * math.pi)
		local right = if math.abs(toward:Dot(side)) < 0.95 then side else UP
		local x = right:Cross(toward).Unit
		local size = Vector3.new(wide, tall, wide * 0.84)
		table.insert(prisms, {
			Part = part,
			Surface = surface,
			Rest = CFrame.fromMatrix(foot, x, toward) * CFrame.Angles(0, spin, 0),
			Size = size,
			Along = along,
			IsOut = false,
			Glow = -1,
		})
	end
	local share = fxBudget.Share()
	local step = thick * STEP
	local count = math.max(math.ceil(long / step), 4)
	step = long / count
	for strand = 1, STRANDS do
		local turned = (strand - 1) / STRANDS * 2 * math.pi + random:NextNumber(0, 1)
		local function place(s: number): Vector3
			local middle, way = at(math.clamp(s, 0, long))
			local angle = turned + s / long * WIND * 2 * math.pi
			local up = side:Cross(way)
			return middle + (side * math.cos(angle) + up * math.sin(angle)) * thick * OFF
		end
		for i = 0, count - 1 do
			local s = (i + (strand - 1) * 0.5) * step
			if s > long then continue end
			local foot = place(s)
			local toward = (place(s + step) - foot).Unit
			local wide = thick * STRAND * (1 - (1 - TAPER) * s / long) * random:NextNumber(0.86, 1.18)
			add(
				WAYS[(i + strand + index) % #WAYS + 1],
				KINDS[(i * 2 + strand + index) % #KINDS + 1],
				foot,
				(
					toward
					+ Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
						* 0.09
				).Unit,
				wide * 1.25,
				step * OVERLAP * random:NextNumber(0.94, 1.15),
				s
			)
		end
	end
	local thorns = math.floor(long / (step * THORN_EVERY) * share)
	for i = 1, thorns do
		local s = long * (i - 0.4) / thorns
		local middle, way = at(s)
		if middle.Y < from.Y + UNDER + 1 then continue end
		local back = side:Cross(way)
		if back.Y < 0 then back = -back end
		local lean = (back + side * random:NextNumber(-0.9, 0.9) + way * THORN_LEAN).Unit
		local wide = thick * (1 - (1 - TAPER) * s / long)
		add(
			WAYS[(i + index) % #WAYS + 1],
			THORNS[i % #THORNS + 1],
			middle + lean * wide * 0.2,
			lean,
			wide * 0.5,
			wide * random:NextNumber(THORN_LONG.Min, THORN_LONG.Max),
			s + step
		)
	end
	return {
		Prisms = prisms,
		At = row.at,
		Long = long,
		From = from + UP * UNDER,
		To = to + UP * UNDER,
		Phase = index * 1.9,
		HasBroken = false,
		HasLanded = false,
		IsOver = false,
		IsDead = false,
	}
end

-- One prism `share` of the way out of its own foot.
local function shape(prism: TPrism, share: number)
	local tall = prism.Size.Y * share
	local wide = math.min(0.35 + share * 0.75, 1)
	prism.Part.Size = Vector3.new(prism.Size.X * wide, tall, prism.Size.Z * wide)
	prism.Part.CFrame = prism.Rest * CFrame.new(0, tall / 2, 0)
end

local function backOut(u: number): number
	local v = u - 1
	return 1 + (OVER + 1) * v * v * v + OVER * v * v
end

local function breakGround(at: Vector3)
	Air.Dust(at + UP * 0.6, 12)
	for _ = 1, BRICKS do
		Air.Brick(Air.FloorColor(), at + UP * 0.8, at.Y)
	end
	Air.OnFeel(at, 1.5, 0.4)
end

function Arch.Start(field: coreField.TField, home: Instance, clock: number)
	folder = home
	for index, row in field.Arches do
		Pace.Wait()
		local arch = build(row, index)
		table.insert(arches, arch)
		local parts: { BasePart }, mids: { Vector3 } = {}, {}
		for _, prism in arch.Prisms do
			table.insert(parts, prism.Part)
			table.insert(mids, prism.Rest * Vector3.new(0, prism.Size.Y / 2, 0))
		end
		Sight.Each(parts, mids)
		if clock < arch.At + arch.Long / PACE + GROWS then continue end
		arch.IsOver, arch.HasBroken, arch.HasLanded = true, true, true
		for _, prism in arch.Prisms do
			prism.IsOut = true
			shape(prism, 1)
			prism.Part.Parent = home
		end
	end
end

local function grow(arch: TArch, clock: number)
	local age = clock - arch.At
	if age < 0 then return end
	if not arch.HasBroken then
		arch.HasBroken = true
		breakGround(arch.From)
	end
	local isAll = true
	for _, prism in arch.Prisms do
		if prism.IsOut then continue end
		local u = (age - prism.Along / PACE) / GROWS
		if u <= 0 then
			isAll = false
			continue
		end
		if prism.Part.Parent == nil then prism.Part.Parent = folder end
		if u >= 1 then
			prism.IsOut = true
			shape(prism, 1)
			continue
		end
		isAll = false
		shape(prism, math.max(backOut(u), 0.05))
	end
	if not arch.HasLanded and age > (arch.Long - UNDER * 1.4) / PACE then
		arch.HasLanded = true
		breakGround(arch.To)
	end
	arch.IsOver = isAll
end

-- The light that runs along it.
local function beat(arch: TArch, clock: number, eye: Vector3)
	if ((arch.From + arch.To) / 2 - eye).Magnitude > SEEN then return end
	local head = ((clock + arch.Phase) % BEAT_EVERY) * BEAT_PACE
	for _, prism in arch.Prisms do
		local surface = prism.Surface
		if not surface then continue end
		local lit = math.clamp(1 - math.abs(head - prism.Along) / BEAT_WIDE, 0, 1)
		local glow = math.round((GLOW + GLOW_BEAT * lit) / GLOW_STEP) * GLOW_STEP
		if glow == prism.Glow then continue end
		prism.Glow = glow
		surface.EmissiveStrength = glow
		Pour.Writes += 1
	end
end

function Arch.Step(clock: number)
	if #arches == 0 then return end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, arch in arches do
		if not arch.IsOver then grow(arch, clock) end
		if arch.IsOver and not arch.IsDead and Tune.Stage < 5 then beat(arch, clock, eye) end
	end
end

-- As Roots.Living.
type TLiving = { At: Vector3, Feet: Vector3, Parts: { Instance }, Stop: () -> () }
function Arch.Living(): { TLiving }
	local living: { TLiving } = {}
	for _, arch in arches do
		if not arch.IsOver or arch.IsDead then continue end
		local parts: { Instance }, middle = {}, Vector3.zero
		for _, prism in arch.Prisms do
			table.insert(parts, prism.Part)
			middle += prism.Part.Position
		end
		table.insert(living, {
			At = middle / math.max(#parts, 1),
			Feet = arch.From,
			Parts = parts,
			Stop = function()
				arch.IsDead = true
			end,
		})
	end
	return living
end

function Arch.Clear()
	for _, arch in arches do
		for _, prism in arch.Prisms do
			Bin.Throw(prism.Part)
		end
	end
	table.clear(arches)
	folder = nil
end

return Arch
