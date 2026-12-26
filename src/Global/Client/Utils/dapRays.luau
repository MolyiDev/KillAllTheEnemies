-- A dap's burst, as the emotes' icons draw theirs: solid painted spikes thrown out all round the hit, a white one
-- before a ring of gold before deeper ones, hot at their feet and deep at their points
-- (Assets/effects/dap/make_rays.py). Each client lays it square to its own lens, so it is the icon's burst from
-- wherever it is seen; its spikes are models, on paintedShapes' joints, and grow and go by their mesh.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.fxBudget)
local motorParts = require(script.Parent.motorParts)
local paintedShapes = require(script.Parent.paintedShapes)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local dapRays = {}

-- One spike in every colour of the icons'. Changed by the films alone, to the files on the disk.
dapRays.Mesh = "rbxassetid://136174376058264"
dapRays.Art = {
	White = "rbxassetid://105354895207820",
	Flash = "rbxassetid://112188829446002",
	Golden = "rbxassetid://105841501678451",
	Deep = "rbxassetid://122662573427384",
	Fire = "rbxassetid://82387455696811",
	Blood = "rbxassetid://121890961447177",
	Sea = "rbxassetid://132140101898484",
	Mint = "rbxassetid://136443328862487",
	Hot = "rbxassetid://106780459496857",
}

-- A ring of them: `Long` studs to its longest points, every other one `Second` of that; `Back` studs behind the hit (less
-- than 0: before it). With `Other`, that side of it is in another colour.
export type TRing = {
	Color: string,
	Other: string?,
	Count: number,
	Long: number,
	Second: number,
	Back: number,
	Hold: number,
	Delay: number?,
}

-- A plain dap's, the icon's: white, gold, and behind them each one's own colour on their side; and the grip's after it,
-- a wink of it. The emote's (dapFx) and Kane and Doc's (bravoHome/Kit).
dapRays.PLAIN = {
	{ Color = "White", Count = 8, Long = 3.4, Second = 0.55, Back = -0.8, Hold = 0.15 },
	{ Color = "Flash", Count = 14, Long = 6.4, Second = 0.72, Back = 0.9, Hold = 0.2 },
	{ Color = "Sea", Other = "Hot", Count = 14, Long = 8.8, Second = 0.72, Back = 1.7, Hold = 0.18, Delay = 0.02 },
} :: { TRing }
dapRays.WINK = {
	{ Color = "White", Count = 8, Long = 1.5, Second = 0.55, Back = -0.3, Hold = 0.05 },
	{ Color = "Flash", Count = 10, Long = 2.5, Second = 0.7, Back = 0.4, Hold = 0.06 },
} :: { TRing }

local Tune = table.freeze({
	-- An ink frame nobody took down (a scene skipped in the middle of it) goes by itself, in real seconds.
	INK_MOST = 0.7,
	-- The file's spike is this long, and as wide for its length as the icons' are.
	LONG = 10,
	-- No two quite as long, nor quite evenly round.
	WILD = 0.16,
	STRAY = 0.22,
	-- They lean off from the lens by up to this much of their length, so the burst has a depth.
	LEAN = 0.3,
	SPIN = 0.35,
	RISE = 0.07,
	SINK = 0.17,
	OVERSHOOT = 1.6,
	-- A light, not a body: brighter than a spike out of the floor.
	LIGHT = 1.3,
	FLASH = 2.2,
	-- The paint is lit by the place: where it is darker than the dig (its shade and SUN of its sun, LIT in all) it is drawn
	-- as many times brighter, a channel each, or a blast under the cave's roof is a blue shadow. Never past MOST_LIT.
	SUN = 0.25,
	LIT = 0.97,
	MOST_LIT = 4.5,
	-- Every colour of all three daps at once: past it a parked one is rebuilt in another colour, in the blast's own frame
	-- (a mega one after a plain and a super: 114 ms).
	MOST = 180,
	-- Below this share of the budget every other ring is thinned to its long points.
	THIN = 0.5,
})

-- How many times its paint a white one is drawn at: past anything the light there can leave dark.
local INK_LIGHT = 3
local random = Random.new()
local INKED = table.freeze({
	{ Count = 16, Long = 7.6, Second = 0.62, Back = 2.4 },
	{ Count = 14, Long = 11.5, Second = 0.7, Back = 3 },
})
local pool = paintedShapes.NewPool("DapRays", Tune.MOST)
local templates: { [string]: Part } = {}
-- What is still to be built of what the next burst needs, by colour.
local wanted: { { Color: string, Left: number } } = {}

local function templateOf(color: string): Part
	local made = templates[color]
	if made then return made end
	local part = Instance.new("Part")
	part.Name = color
	part.Size = Vector3.one
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Massless = true
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId, mesh.TextureId = dapRays.Mesh, (dapRays.Art :: any)[color]
	mesh.Parent = part
	templates[color] = part

	return part
end

-- The spike in every colour, for warmAssets to have its mesh and its paints in before the first dap.
function dapRays.Templates(): { Instance }
	local all: { Instance } = {}
	for color in dapRays.Art :: { [string]: string } do
		table.insert(all, templateOf(color))
	end

	return all
end

-- The spikes of `rings` built ahead, a few a frame (Step); `isInkless` for a burst with no drawn frames before it.
function dapRays.Warm(rings: { TRing }, isInkless: boolean?)
	table.clear(wanted)
	-- The ink frames' are the white ones, and come first.
	if not isInkless then table.insert(wanted, { Color = "White", Left = INKED[1].Count + INKED[2].Count }) end
	for _, ring in rings do
		local half = if ring.Other then ring.Count // 2 + 1 else ring.Count
		table.insert(wanted, { Color = ring.Color, Left = half })
		if ring.Other then table.insert(wanted, { Color = ring.Other, Left = half }) end
	end
end

local function tintOf(): Vector3
	local shade, sun = Lighting.OutdoorAmbient, Lighting.Brightness * Tune.SUN
	local function channel(value: number): number
		return math.clamp(Tune.LIT / math.max(value + sun, 0.01), 1, Tune.MOST_LIT)
	end
	return Vector3.new(channel(shade.R), channel(shade.G), channel(shade.B))
end

-- `at` as the lens sees it: the way on past it, and its right and up.
local function faced(at: Vector3): (Vector3, Vector3, Vector3)
	local lens = Workspace.CurrentCamera.CFrame
	local off = at - lens.Position
	local ahead = if off.Magnitude > 0.1 then off.Unit else lens.LookVector
	local right = ahead:Cross(lens.UpVector).Unit
	return ahead, right, right:Cross(ahead)
end

-- Spike `k` of a ring of `count`: how far round it is from where the ring starts, no two quite evenly.
local function strayed(k: number, count: number): number
	return (k + random:NextNumber(-Tune.STRAY, Tune.STRAY)) / count * 2 * math.pi
end

-- `rings` thrown out of `at`, `scale` times their size. `way`: which way a ring's Other colour lies.
function dapRays.Burst(at: Vector3, rings: { TRing }, scale: number, way: Vector3?)
	local ahead, right, up = faced(at)
	local tint = tintOf()
	local isThin = fxBudget.Share() < Tune.THIN
	for _, ring in rings do
		local from = at + ahead * ring.Back * scale
		local count = if isThin then math.max(ring.Count // 2, 6) else ring.Count
		local turn = random:NextNumber(0, 2 * math.pi)
		for k = 1, count do
			local angle = turn + strayed(k, count)
			local flat = right * math.cos(angle) + up * math.sin(angle)
			local out = flat + ahead * random:NextNumber(0, Tune.LEAN)
			local long = ring.Long * scale * (1 - random:NextNumber(0, Tune.WILD))
			if k % 2 == 0 and not isThin then
				long *= ring.Second
			end
			local other = ring.Other
			local color = if other and way and flat:Dot(way) > 0 then other else ring.Color
			local size = long / Tune.LONG
			paintedShapes.Stand(
				pool,
				templateOf(color),
				paintedShapes.Along(from, out, random:NextNumber(-Tune.SPIN, Tune.SPIN)),
				Vector3.one * size,
				{
					Delay = ring.Delay,
					Hold = ring.Hold,
					Rise = Tune.RISE,
					Sink = Tune.SINK,
					Overshoot = Tune.OVERSHOOT,
					Light = Tune.LIGHT,
					Flash = Tune.FLASH,
					Tint = tint,
				}
			)
		end
	end
end

-- The burst as a drawn frame has it: the same spikes with no light in them at all, or nothing but, held whole behind
-- the hit until they are laid again or taken (dapFx's two ink frames, whose own view turns them black on white and
-- white on black).
local inked: { paintedShapes.TRider } = {}
local inkedAt = 0

function dapRays.EndInk()
	for _, rider in inked do
		paintedShapes.Give(pool, rider)
	end
	table.clear(inked)
end

function dapRays.Ink(at: Vector3, scale: number, isBlack: boolean)
	dapRays.EndInk()
	inkedAt = os.clock()
	local ahead, right, up = faced(at)
	for _, ring in INKED do
		local from = at + ahead * ring.Back * scale
		local turn = random:NextNumber(0, 2 * math.pi)
		for k = 1, ring.Count do
			local rider = paintedShapes.Take(pool, templateOf("White"))
			if not rider then return end
			local angle = turn + strayed(k, ring.Count)
			local out = right * math.cos(angle) + up * math.sin(angle) + ahead * random:NextNumber(0, Tune.LEAN)
			local long = ring.Long * scale * (1 - random:NextNumber(0, Tune.WILD))
			if k % 2 == 0 then
				long *= ring.Second
			end
			paintedShapes.Place(
				rider,
				paintedShapes.Along(from, out, random:NextNumber(-Tune.SPIN, Tune.SPIN)),
				Vector3.one * long / Tune.LONG,
				if isBlack then 0 else INK_LIGHT
			)
			table.insert(inked, rider)
		end
	end
end

-- Once a frame: the match's clock on every spike, and up to `most` built of what waits.
function dapRays.Step(most: number)
	if #inked > 0 and os.clock() - inkedAt > Tune.INK_MOST then dapRays.EndInk() end
	paintedShapes.Step(pool, if TimeCore.IsPaused then 0 else TimeCore.TimeScale)
	local next = wanted[1]
	if next and motorParts.WarmFree(pool.Parts, templateOf(next.Color), next.Left, most) then
		table.remove(wanted, 1)
	end
end

return dapRays
