-- What a giant's scene draws of his light (Shared's giantScenes), for any of the four and in his own colour: the rays that break out of him, an eye that catches,
-- the lids his eyes go out under. The first giant's own are coreGiantFx's; these are the same shapes (storyScene's Ray, Gleam, EyeLine), told which bone and which
-- hue. giantLens begins it with a scene and steps it on the scene's clock.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local coreGather = require(script.Parent.coreGather)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local EyeLine = require(script.Parent.storyScene.EyeLine)
local Gleam = require(script.Parent.storyScene.Gleam)
local Ray = require(script.Parent.storyScene.Ray)
local shatteredBolts = require(script.Parent.shatteredBolts)

local giantSceneFx = {}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
-- A ray's core, its paint and its halo; the star and the line of an eye.
export type THue = { Ray: { Color3 }, Line: Color3, Tint: Color3, Heart: Color3 }
local HUES: { [string]: THue } = table.freeze({
	Fire = {
		Ray = { WHITE, rgb(255, 186, 70), rgb(255, 84, 8) },
		Line = rgb(255, 116, 24),
		Tint = rgb(255, 136, 40),
		Heart = rgb(255, 246, 226),
	},
	Violet = {
		Ray = { WHITE, rgb(255, 200, 255), rgb(200, 74, 255) },
		Line = rgb(196, 84, 255),
		Tint = rgb(176, 92, 255),
		Heart = rgb(248, 238, 255),
	},
	White = {
		Ray = { WHITE, rgb(222, 232, 255), rgb(116, 142, 255) },
		Line = rgb(170, 194, 255),
		Tint = rgb(150, 176, 255),
		Heart = rgb(250, 252, 255),
	},
	Gold = {
		Ray = { WHITE, rgb(255, 238, 150), rgb(255, 178, 24) },
		Line = rgb(255, 206, 70),
		Tint = rgb(255, 198, 64),
		Heart = rgb(255, 252, 232),
	},
})

local Tune = table.freeze({
	-- A ray that stands: how long, how much of its width at its root, how fast it is drawn back; how far it leans to who looks (one that goes up, away from
	-- them and from behind him), how much of it goes about with the bone it is on.
	RAY_LONG = 91,
	RAY_TAPER = 0.3,
	RAY_BACK = 0.3,
	RAY_NEARS = 0.08,
	RAY_BEHIND_FROM = 0.28,
	RAY_BEHIND = 15,
	RAY_LEANS = 0.18,
	RAY_FOLLOWS = 0.3,
	GATHERS = 0.3,
	-- One of a burst: how long, and gone in so many seconds.
	RAY_LAST_LONG = 130,
	RAY_CLOSES = 0.85,
	-- An eye's line: as big as it is so far from the lens, turned no more than this (radians).
	LINE_FROM = 12,
	LINE_TILT = 0.4,
	-- His eye is as big as the T-Rex's head: the same line stands on it thinner.
	LINE_THIN = 0.3,
	-- The star's own middle lies this far right of and under its picture's, of the size asked for (gleam.png: an odd star in an even cell).
	GLEAM_OFF = 1.1 / 64,
	-- The sparks an eye sheds while it burns: a second, as big as the T-Rex's by so much.
	SPARKS = 9,
	SPARK_SIZE = 0.42,
	SPARK_SPEED = NumberRange.new(2.4, 4.6),
	-- A bolt's far end, of its width.
	BOLT_TIP = 0.7,
	LID_COLOR = rgb(22, 17, 28),
	-- An eye's light goes fast at first and lingers.
	LID_FADES = 1.6,
	SMALL = Vector3.one * 0.1,
})

export type TSpot = { Bone: string, Offset: Vector3 }
-- Where a ray goes: degrees round where it comes out of, as he is seen from ahead (0 his left, 90 up), studs of paint, and how much of a whole one's length.
-- Spin: how many degrees a second it goes round, quicker the longer it stands (GATHERS). Lasts: it goes back by itself after so many seconds. Grows: it opens
-- slowly over so many, a light that leaks and not one that breaks out.
export type TRayWay = { Turn: number, Thick: number, Long: number, Spin: number?, Lasts: number?, Grows: number? }
-- The dark that fills an eye's socket, in its bone's frame.
export type TLid = { Bone: string, At: CFrame, Size: Vector3 }
type TOut = {
	Ray: Ray.TRay,
	Spot: TSpot,
	Way: Vector3,
	OwnWay: Vector3,
	Thick: number,
	Long: number,
	Turn: number,
	Spin: number?,
	Grows: number?,
	Born: number,
	Own: number,
	GoesAt: number?,
	IsLast: boolean,
	IsBehind: boolean,
}
type TShed = { Part: BasePart, Emitter: ParticleEmitter, Spot: TSpot, Eye: number, Owed: number }

local boneOf: ((name: string) -> CFrame?)? = nil
local ground = CFrame.identity
local hue = HUES.Violet
local clock = 0
local random = Random.new()
local rays: { TOut } = {}
local gleams: { { Part: Part, Spot: TSpot, Off: number, Until: number } } = {}
local lines: { { Line: EyeLine.TLine, Folder: Folder, Spot: TSpot, Thin: number?, Born: number } } = {}
local lids: { { Part: Part, Lid: TLid, From: number, To: number, At: number, Seconds: number } } = {}
local sheds: { TShed } = {}
local bolts: { { Part: Part, Bolt: shatteredBolts.TBolt, Born: number, Seconds: number, From: TSpot?, To: TSpot? } } =
	{}

-- ("Root": where he stands, whatever his bones do.)
local function pointOf(spot: TSpot): (Vector3?, CFrame?)
	if spot.Bone == "Root" then return ground * spot.Offset, ground end
	local bone = if boneOf then boneOf(spot.Bone) else nil
	return if bone then bone * spot.Offset else nil, bone
end

-- Where `spot` is now, for what is thrown off it.
function giantSceneFx.At(spot: TSpot): Vector3?
	return (pointOf(spot))
end

local function small(name: string, size: Vector3): Part
	local part = dinoFx.HiddenPart(name, size)
	part.Parent = Workspace.Terrain
	return part
end

-- ============================== Rays ==============================

-- What goes up leans away from who looks at him, the rest a little to them.
local function wayOf(degrees: number): (Vector3, boolean)
	local turn = math.rad(degrees)
	local isBehind = math.sin(turn) > Tune.RAY_BEHIND_FROM
	return ground:VectorToWorldSpace(
		Vector3.new(math.cos(turn), math.sin(turn), if isBehind then -Tune.RAY_LEANS else Tune.RAY_NEARS).Unit
	),
		isBehind
end

local function newRay(spot: TSpot, to: TRayWay, isLast: boolean)
	local _, bone = pointOf(spot)
	if not bone then return end
	local way, isBehind = wayOf(to.Turn)
	table.insert(rays, {
		Ray = Ray.New(hue.Ray),
		Spot = spot,
		Way = way,
		OwnWay = bone:VectorToObjectSpace(way),
		Thick = to.Thick,
		Long = to.Long,
		Turn = to.Turn,
		Spin = to.Spin,
		Grows = to.Grows,
		Born = clock,
		Own = random:NextNumber(0, 6),
		GoesAt = if to.Lasts then clock + to.Lasts else nil,
		IsLast = isLast,
		IsBehind = isBehind,
	})
end

-- One ray of his light breaks out of `spot` and stays till it is drawn back in.
function giantSceneFx.Ray(spot: TSpot, to: TRayWay)
	newRay(spot, to, false)
end

-- They are drawn back in, one after another over `seconds`.
function giantSceneFx.RaysBack(seconds: number)
	for index, ray in rays do
		if not ray.IsLast then ray.GoesAt = math.min(ray.GoesAt or math.huge, clock + seconds * (index - 1) / #rays) end
	end
end

-- He bursts: each of `along` opens at once and closes to a hair.
function giantSceneFx.RaysBurst(spot: TSpot, along: { TRayWay })
	for _, to in along do
		newRay(spot, to, true)
	end
end

-- A ray keeps off the lens, however he is thrown, and one behind him stays there; one that points at the lens is a pane, not a ray: how much of it is seen.
local function clearWay(ray: TOut, at: Vector3, way: Vector3): (Vector3, Vector3, number)
	local back = (Workspace.CurrentCamera.CFrame.Position - at).Unit
	local toward = way:Dot(back)
	local flat = way - back * toward
	local share = flat.Magnitude
	local from = if ray.IsBehind then at - back * Tune.RAY_BEHIND else at
	if share < 0.05 then return from, way, 0 end
	toward = math.clamp(toward, -0.5, if ray.IsBehind then -Tune.RAY_LEANS else Tune.RAY_NEARS)
	return from, flat / share * math.sqrt(1 - toward * toward) + back * toward, math.min(share / 0.4, 1)
end

local function stepRays()
	for index = #rays, 1, -1 do
		local ray = rays[index]
		local at, bone = pointOf(ray.Spot)
		local since = clock - ray.Born
		local wide, long = ray.Thick, Tune.RAY_LONG * ray.Long
		local isOver = at == nil
		if ray.IsLast then
			local u = since / Tune.RAY_CLOSES
			isOver = isOver or u >= 1
			wide *= (1 - math.min(u, 1)) ^ 1.4
			long = Tune.RAY_LAST_LONG * ray.Long
		else
			-- Out at twice its width, settling, and never still.
			-- (A thick one hardly more: the edge of its halo would be a pane across the picture.)
			local grows = ray.Grows
			local open = if grows then math.min(since / grows, 1) ^ 1.6 else 1
			local over = if grows then 0 else 1.3 * math.min(1.6 / ray.Thick, 1) * math.exp(-since / 0.09)
			wide *= math.min(since / 0.03, 1) * (1 + over) * open
			wide *= 1 + 0.16 * math.sin(since * 31 + ray.Own) + 0.1 * math.sin(since * 53 + ray.Own * 2)
			long *= math.min(since / 0.07, 1) * open
			local goesAt = ray.GoesAt
			local back = if goesAt then math.clamp((clock - goesAt) / Tune.RAY_BACK, 0, 1) else 0
			isOver = isOver or back >= 1
			wide *= 1 - back
			long *= (1 - back) ^ 1.5
		end
		if isOver or not at or not bone then
			ray.Ray.Low.Parent:Destroy()
			table.remove(rays, index)
			continue
		end
		local spin = ray.Spin
		local way
		if spin then
			way = wayOf(ray.Turn + spin * since * (1 + Tune.GATHERS * since))
			-- (Out of the light itself, all the way round: one that went behind him as it came up would jump.)
			ray.IsBehind = false
		else
			way = ray.Way:Lerp(bone:VectorToWorldSpace(ray.OwnWay), Tune.RAY_FOLLOWS).Unit
		end
		local from, clear, seen = clearWay(ray, at, way)
		Ray.Show(ray.Ray, from, from + clear * long, wide * seen, Tune.RAY_TAPER)
	end
end

-- ============================== His eyes ==============================

-- An eye of his at `spot` catches, `size` studs of star: in a line of light across the picture as well, with `isLine`.
function giantSceneFx.Catch(spot: TSpot, size: number, seconds: number, isLine: boolean)
	local at = pointOf(spot)
	if not at then return end
	local part = small("GiantGleam", Tune.SMALL)
	part.CFrame = CFrame.new(at)
	Gleam.Light(
		Gleam.New(part, { Size = size, Seconds = seconds, Front = 3, Sparks = 0, Tint = hue.Tint, Heart = hue.Heart })
	)
	table.insert(gleams, { Part = part, Spot = spot, Off = size * Tune.GLEAM_OFF, Until = clock + seconds + 0.1 })
	if isLine then giantSceneFx.Line(spot, Tune.LINE_THIN) end
end

-- The line of light across the picture through the eye at `spot`, `thin` times as thick (nil: as the T-Rex's).
function giantSceneFx.Line(spot: TSpot, thin: number?)
	local folder = Instance.new("Folder")
	folder.Name = "GiantEyeLine"
	folder.Parent = Workspace.Terrain
	table.insert(
		lines,
		{ Line = EyeLine.New(folder, hue.Line, hue.Heart), Folder = folder, Spot = spot, Thin = thin, Born = clock }
	)
end

local function stepGleams()
	local lens = Workspace.CurrentCamera.CFrame
	for index = #gleams, 1, -1 do
		local gleam = gleams[index]
		local at = pointOf(gleam.Spot)
		if clock < gleam.Until and at then
			gleam.Part.CFrame = CFrame.new(at + (lens.UpVector - lens.RightVector) * gleam.Off)
			continue
		end
		gleam.Part:Destroy()
		table.remove(gleams, index)
	end
end

-- The eyes' lines, in the picture `lens` takes. They lie right before it: laid out by the frame before's, a lens on the move leaves them behind the eye.
function giantSceneFx.StepLines(lens: CFrame)
	for index = #lines, 1, -1 do
		local one = lines[index]
		local left = 1 - (clock - one.Born) / EyeLine.SECONDS
		local at, bone = pointOf(one.Spot)
		if left <= 0 or not at or not bone then
			one.Folder:Destroy()
			table.remove(lines, index)
			continue
		end
		local across = bone.RightVector
		local flat = across:Dot(lens.RightVector)
		-- His left is the picture's right when he looks into it.
		local roll = math.atan2(across:Dot(lens.UpVector) * math.sign(flat), math.abs(flat))
		roll = math.clamp(roll, -Tune.LINE_TILT, Tune.LINE_TILT)
		EyeLine.Draw(one.Line, at, lens, left, (at - lens.Position).Magnitude / Tune.LINE_FROM, roll, one.Thin)
	end
end

-- The lids his eyes are under from here on, his left first: none over them yet. His eyes are one mesh, so an eye alone goes out under one of these.
function giantSceneFx.Lids(list: { TLid })
	for _, lid in lids do
		lid.Part:Destroy()
	end
	table.clear(lids)
	for index, lid in list do
		local part = small("GiantLid", lid.Size)
		part.Color, part.Material, part.Transparency = Tune.LID_COLOR, Enum.Material.SmoothPlastic, 1
		lids[index] = { Part = part, Lid = lid, From = 0, To = 0, At = 0, Seconds = 0 }
	end
end

-- Eye `index` (1 his left) dies down under its lid, or lights through it, in `seconds`.
function giantSceneFx.Lid(index: number, isOver: boolean, seconds: number)
	local one = lids[index]
	if not one then return end
	one.From, one.To, one.At, one.Seconds = 1 - one.Part.Transparency, if isOver then 1 else 0, clock, seconds
end

local function stepLids()
	for _, one in lids do
		local u = if one.Seconds > 0 then math.min((clock - one.At) / one.Seconds, 1) else 1
		local over = one.From + (one.To - one.From) * (1 - (1 - u) ^ Tune.LID_FADES)
		local clear = 1 - math.round(over * 24) / 24
		if math.abs(one.Part.Transparency - clear) > 1e-4 then one.Part.Transparency = clear end
		local bone = if boneOf then boneOf(one.Lid.Bone) else nil
		if bone and clear < 1 then one.Part.CFrame = bone * one.Lid.At end
	end
end

-- Small sparks come off his eyes for as long as they burn, the T-Rex's off his. `spots`: his left and his right; none: no more.
function giantSceneFx.EyesBurn(spots: { TSpot }?)
	for _, shed in sheds do
		shed.Part:Destroy()
	end
	table.clear(sheds)
	for index, spot in spots or {} do
		local emitter = trexFx.Emitter("Glare", "Trail")
		if not emitter then return end
		local part = small("GiantEyeSparks", Tune.SMALL)
		emitter.Enabled = false
		emitter.Color = ColorSequence.new(hue.Heart, hue.Tint)
		local keys = {}
		for at, key in emitter.Size.Keypoints do
			keys[at] = NumberSequenceKeypoint.new(key.Time, key.Value * Tune.SPARK_SIZE, key.Envelope * Tune.SPARK_SIZE)
		end
		emitter.Size = NumberSequence.new(keys)
		emitter.EmissionDirection = Enum.NormalId.Front
		emitter.Speed, emitter.SpreadAngle = Tune.SPARK_SPEED, Vector2.new(14, 14)
		emitter.Lifetime, emitter.Drag, emitter.ZOffset = NumberRange.new(0.4, 0.8), 1.2, 0
		emitter.Parent = part
		table.insert(sheds, { Part = part, Emitter = emitter, Spot = spot, Eye = index, Owed = 0 })
	end
end

local function stepSheds(dt: number)
	for _, shed in sheds do
		-- One that is out, or dying down, sheds none.
		local lid = lids[shed.Eye]
		if lid and lid.Part.Transparency < 0.75 then continue end
		local at, bone = pointOf(shed.Spot)
		if not at or not bone then continue end
		shed.Owed += Tune.SPARKS * dt
		local count = math.floor(shed.Owed)
		if count == 0 then continue end
		shed.Owed -= count
		local side = if shed.Eye == 1 then 1 else -1
		local way = bone:VectorToWorldSpace(Vector3.new(side * 0.8, 0.55, 0.1))
		local from = at + bone:VectorToWorldSpace(Vector3.new(side * 0.7, 0.2, 0.4))
		shed.Part.CFrame = CFrame.lookAlong(from, way)
		fxBudget.Emit(shed.Emitter, count, from)
	end
end

-- ============================== Lightning ==============================

-- A bolt from `from` to `to`, `wide` studs, for `seconds`.
local function newBolt(from: Vector3, to: Vector3, wide: number, seconds: number, fromSpot: TSpot?, toSpot: TSpot?)
	local part = small("GiantBolt", Tune.SMALL)
	part.CFrame = CFrame.identity
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Name, b.Name = "From", "To"
	a.Parent, b.Parent = part, part
	a.WorldPosition, b.WorldPosition = from, to
	local bolt = shatteredBolts.New(a, b, part, 1)
	shatteredBolts.Wide(bolt, wide, wide * Tune.BOLT_TIP)
	shatteredBolts.Strike(bolt, (to - from).Magnitude, wide)
	shatteredBolts.Step(bolt, 0)
	table.insert(bolts, { Part = part, Bolt = bolt, Born = clock, Seconds = seconds, From = fromSpot, To = toSpot })
end

-- It strikes the place itself, out of the sky: `at` in his own frame, `high` studs up, leaning `lean` to his left.
function giantSceneFx.Strike(at: Vector3, high: number, lean: number, wide: number, seconds: number)
	local to = ground * at
	newBolt(to + ground:VectorToWorldSpace(Vector3.new(lean, high, 0)), to, wide, seconds)
end

-- From a place on him to another, and it stays with both.
function giantSceneFx.Arc(from: TSpot, to: TSpot, wide: number, seconds: number)
	local a, b = pointOf(from), pointOf(to)
	if a and b then newBolt(a, b, wide, seconds, from, to) end
end

local function stepBolts()
	for index = #bolts, 1, -1 do
		local one = bolts[index]
		local share = (clock - one.Born) / one.Seconds
		if share >= 1 then
			one.Part:Destroy()
			table.remove(bolts, index)
			continue
		end
		local from = if one.From then pointOf(one.From) else nil
		local to = if one.To then pointOf(one.To) else nil
		if from and to then
			(one.Part :: any).From.WorldPosition = from;
			(one.Part :: any).To.WorldPosition = to
		end
		shatteredBolts.Step(one.Bolt, share)
	end
end

-- ============================== Whose ==============================

-- A scene begins: `frame` his Root's place, `bone` where one of his bones is, `name` his light's (Shared's giantScenes, Hue).
function giantSceneFx.Begin(frame: CFrame, bone: (name: string) -> CFrame?, name: string)
	giantSceneFx.End()
	ground, boneOf, hue, clock = frame, bone, HUES[name] or HUES.Violet, 0
end

-- At `at` of the scene's clock.
function giantSceneFx.Step(at: number)
	local dt = math.max(at - clock, 0)
	clock = at
	stepRays()
	stepGleams()
	stepLids()
	stepSheds(dt)
	stepBolts()
	coreGather.Step(at)
end

function giantSceneFx.End()
	coreGather.End()
	for _, ray in rays do
		ray.Ray.Low.Parent:Destroy()
	end
	for _, gleam in gleams do
		gleam.Part:Destroy()
	end
	for _, line in lines do
		line.Folder:Destroy()
	end
	for _, bolt in bolts do
		bolt.Part:Destroy()
	end
	table.clear(bolts)
	table.clear(rays)
	table.clear(gleams)
	table.clear(lines)
	giantSceneFx.Lids({})
	giantSceneFx.EyesBurn(nil)
	boneOf = nil
end

return giantSceneFx
