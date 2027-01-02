-- Light that breaks out of a giant from inside: the bosses' own shines (storyScene's Ray, as the Crystal Giant's end has them): a white core, its paint and a
-- halo of his violet, few of them and all round him, each out at once at twice its width, never still, and closed to a hair. Kept Beams, written only
-- while they are out.
local Workspace = game:GetService("Workspace")
local creatureFx = require(script.Parent.creatureFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local Ray = require(script.Parent.storyScene.Ray)

local deepShafts = {}

local UP = Vector3.yAxis
-- The core's, its paint's and its halo's: the Crystal Giant's end's own (coreGiantFx).
local COLORS = { Color3.new(1, 1, 1), Color3.fromRGB(255, 200, 255), Color3.fromRGB(200, 74, 255) }

local Tune = table.freeze({
	MOST = 9,
	-- How long one is and how thick its paint, how fast it is out, and what of its time it takes to close.
	LONG = NumberRange.new(46, 84),
	THICK = NumberRange.new(0.8, 2.6),
	TAPER = 0.3,
	OUT = 0.07,
	CLOSES = 0.5,
	-- It sways a little, radians a second.
	TURNS = 0.12,
	-- One that would run at the lens is turned off it: seen end on it is a pane.
	NEARS = 0.35,
	SEEN = 220,
})

type TShaft = {
	Ray: Ray.TRay,
	Of: () -> Vector3?,
	Way: Vector3,
	Axis: Vector3,
	Long: number,
	Thick: number,
	Own: number,
	From: number,
	Seconds: number,
}

local spare: { Ray.TRay } = {}
local out: { TShaft } = {}
local clock = 0
local random = Random.new()

-- `count` of them out of the point `of` gives each frame, all round `way` and up to `spread` radians off it, for about `seconds`.
function deepShafts.Out(of: () -> Vector3?, way: Vector3, spread: number, count: number, seconds: number)
	local at = of()
	if not at or not creatureFx.IsNear(at, Tune.SEEN) then return end
	local side = way:Cross(UP)
	side = if side.Magnitude > 1e-2 then side.Unit else Vector3.xAxis
	local wanted = math.max(math.round(count * math.min(fxBudget.Share(), 1)), 3)
	local begin = random:NextNumber(0, 2 * math.pi)
	for index = 1, wanted do
		if #out >= Tune.MOST then return end
		-- Evenly round it, each a little off its place, thick and thin by turns.
		local turn = begin + (index + random:NextNumber(-0.28, 0.28)) / wanted * 2 * math.pi
		local off = CFrame.fromAxisAngle(way.Unit, turn):VectorToWorldSpace(side)
		local lean = spread * random:NextNumber(0.72, 1)
		local isThick = index % 2 == 1
		table.insert(out, {
			Ray = table.remove(spare) or Ray.New(COLORS),
			Of = of,
			Way = (way.Unit * math.cos(lean) + off * math.sin(lean)).Unit,
			Axis = random:NextUnitVector(),
			Long = random:NextNumber(Tune.LONG.Min, Tune.LONG.Max),
			Thick = if isThick
				then random:NextNumber(0.75, 1) * Tune.THICK.Max
				else random:NextNumber(1, 1.4) * Tune.THICK.Min,
			Own = random:NextNumber(0, 6),
			From = clock + index * 0.012,
			Seconds = seconds * random:NextNumber(0.75, 1.1),
		})
	end
end

local function put(ray: Ray.TRay)
	Ray.Show(ray, Vector3.zero, Vector3.zero, 0, 1)
	table.insert(spare, ray)
end

function deepShafts.Clear()
	for _, shaft in out do
		put(shaft.Ray)
	end
	table.clear(out)
end

function deepShafts.Step(dt: number)
	clock += dt
	if dt <= 0 or #out == 0 then return end
	local eye = Workspace.CurrentCamera.CFrame.Position
	for index = #out, 1, -1 do
		local shaft = out[index]
		local since = clock - shaft.From
		if since < 0 then continue end
		local at = if since < shaft.Seconds then shaft.Of() else nil
		if not at then
			put(shaft.Ray)
			table.remove(out, index)
			continue
		end
		local way = CFrame.fromAxisAngle(shaft.Axis, since * Tune.TURNS):VectorToWorldSpace(shaft.Way)
		local back = (eye - at).Unit
		local toward = way:Dot(back)
		if toward > Tune.NEARS then
			local flat = way - back * toward
			if flat.Magnitude > 0.02 then
				way = flat.Unit * math.sqrt(1 - Tune.NEARS * Tune.NEARS) + back * Tune.NEARS
			end
		end
		local left = math.min((shaft.Seconds - since) / (shaft.Seconds * Tune.CLOSES), 1)
		local wide = shaft.Thick * (1 + 1.3 * math.exp(-since / 0.09)) * left ^ 1.4
		wide *= 1 + 0.16 * math.sin(since * 31 + shaft.Own) + 0.1 * math.sin(since * 53 + shaft.Own * 2)
		Ray.Show(shaft.Ray, at, at + way * shaft.Long * math.min(since / Tune.OUT, 1), wide, Tune.TAPER)
	end
end

return deepShafts
