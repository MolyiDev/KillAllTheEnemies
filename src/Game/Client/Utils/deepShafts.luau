-- Light that runs out of a giant from inside: shafts of it that start at a point in him and open as they go, each its own way, turning a little, gone one after
-- the other. Kept Beams, written only while they are out.
local Workspace = game:GetService("Workspace")
local creatureFx = require(script.Parent.creatureFx)
local deepRay = require(script.Parent.deepRay)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local deepShafts = {}

local UP = Vector3.yAxis
local COLORS = deepRay.COLORS

local Tune = table.freeze({
	MOST = 8,
	-- How long one is, how wide at its end, how fast it is out, and how far it turns (radians a second).
	LONG = NumberRange.new(26, 46),
	WIDE = NumberRange.new(3, 6),
	OUT = 0.07,
	TURNS = 0.5,
	SEEN = 220,
})

type TShaft = {
	Beam: Beam,
	A: Attachment,
	B: Attachment,
	Of: () -> Vector3?,
	Way: Vector3,
	Axis: Vector3,
	Long: number,
	Wide: number,
	From: number,
	Seconds: number,
}

local spare: { TShaft } = {}
local out: { TShaft } = {}
local clock = 0
local random = Random.new()

local function nowhere(): Vector3?
	return nil
end

local function build(): TShaft
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = Workspace.Terrain, Workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Name = "DeepShaft"
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission = 0.8
	beam.Brightness = 1.2
	beam.Color = creatureFx.Ramp(COLORS.Gold, COLORS.Pale, COLORS.Rose, COLORS.Hue)
	beam.ZOffset = 1.5
	beam.Enabled = false
	beam.Parent = a
	return {
		Beam = beam,
		A = a,
		B = b,
		Of = nowhere,
		Way = UP,
		Axis = UP,
		Long = 1,
		Wide = 1,
		From = 0,
		Seconds = 1,
	}
end

-- `count` of them out of the point `of` gives each frame, round `way` and up to `spread` radians off it, for about `seconds`.
function deepShafts.Out(of: () -> Vector3?, way: Vector3, spread: number, count: number, seconds: number)
	local at = of()
	if not at or not creatureFx.IsNear(at, Tune.SEEN) then return end
	local side = way:Cross(UP)
	side = if side.Magnitude > 1e-2 then side.Unit else Vector3.xAxis
	local wanted = math.max(math.round(count * fxBudget.Share()), 2)
	for index = 1, wanted do
		if #out >= Tune.MOST then return end
		local shaft = table.remove(spare) or build()
		-- Spread evenly round it, each a little off its place.
		local turn = (index + random:NextNumber(-0.3, 0.3)) / wanted * 2 * math.pi
		local off = CFrame.fromAxisAngle(way.Unit, turn):VectorToWorldSpace(side)
		local lean = spread * random:NextNumber(0.45, 1)
		shaft.Of = of
		shaft.Way = (way.Unit * math.cos(lean) + off * math.sin(lean)).Unit
		shaft.Axis = random:NextUnitVector()
		shaft.Long = random:NextNumber(Tune.LONG.Min, Tune.LONG.Max)
		shaft.Wide = random:NextNumber(Tune.WIDE.Min, Tune.WIDE.Max)
		shaft.From = clock + index * 0.018
		shaft.Seconds = seconds * random:NextNumber(0.6, 1.1)
		table.insert(out, shaft)
	end
end

function deepShafts.Clear()
	for _, shaft in out do
		shaft.Beam.Enabled = false
		table.insert(spare, shaft)
	end
	table.clear(out)
end

function deepShafts.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	for index = #out, 1, -1 do
		local shaft = out[index]
		local since = clock - shaft.From
		if since < 0 then continue end
		local at = if since < shaft.Seconds then shaft.Of() else nil
		if not at then
			shaft.Beam.Enabled = false
			table.remove(out, index)
			table.insert(spare, shaft)
			continue
		end
		local u = since / shaft.Seconds
		local way = CFrame.fromAxisAngle(shaft.Axis, since * Tune.TURNS):VectorToWorldSpace(shaft.Way)
		local reach = shaft.Long * math.min(since / Tune.OUT, 1)
		shaft.A.WorldPosition, shaft.B.WorldPosition = at, at + way * reach
		local beam = shaft.Beam
		-- It closes from its sides as it goes out, and never fades to a grey sheet.
		local open = (1 - u) ^ 0.7
		beam.Width0, beam.Width1 = 0.7 * open, shaft.Wide * open
		beam.Transparency = creatureFx.Numbers({ 0, 0, 0.35, 0.25 + 0.4 * u, 1, 1 })
		beam.Enabled = true
	end
end

return deepShafts
