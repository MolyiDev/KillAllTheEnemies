-- The ray going round the arena once, level, over a ring that burns nobody (the Lighthouse): it leaves the giant's Heart, comes down over the heads of whoever
-- stands by his pool and lies along the floor from there out. Ahead of it runs its light on the floor, in chevrons that say which way it comes, and
-- behind it the floor stays lit a while. A crystal in its way stops it, and what lies behind that is dark: a shelter.
-- How far round it is, how far it reaches and what a crystal shades are the server's own (GiantCore).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TelegraphController = require(script.Parent.Parent.Controllers.TelegraphController)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local deepBurn = require(script.Parent.deepBurn)
local deepCharge = require(script.Parent.deepCharge)
local deepLayers = require(script.Parent.deepLayers)
local deepPrism = require(script.Parent.deepPrism)
local deepRay = require(script.Parent.deepRay)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local deepSweep = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- Assets/effects/core/moltenfx/textures/make_lead.py.
deepSweep.LEAD = "rbxassetid://118303444926371"

local LIGHTHOUSE = GiantCore.Molten.Lighthouse

local Tune = table.freeze({
	-- Its first line's number as a warning: the server's own are over 0.
	MARK = -7200,
	-- Safe inside this; the ray lies this high over the floor outside it.
	INNER = GiantCore.Molten.Light.Inner,
	REACH = GiantCore.Molten.Light.Outer,
	HIGH = 4.6,
	-- A crystal stops what passes within this of its middle.
	STOPS = GiantCore.Molten.Prism.Radius,
	-- What lies on the floor ahead of it (the arrows, wider while it has yet to come) and behind it (the floor it has burnt and that burns still, in three parts), in radians.
	AHEAD = 0.36,
	AHEAD_FIRST = 0.6,
	BEHIND = math.rad(360 / (LIGHTHOUSE.Round - LIGHTHOUSE.Go) * GiantCore.Molten.Light.Burns) / 3,
	LIFT = 0.16,
	-- How wide the shadow of a crystal is where it stands.
	SHADOW = 2 * GiantCore.Molten.Prism.Radius,
	-- The server's begins so far behind its middle (GiantCore.IsShaded).
	FROM = 1.05,
	POOL = GiantCore.POOL_RADIUS,
	SHAKE_EVERY = 0.35,
	-- The floor it runs over: a block of it thrown up this often, so big, and voxels of its light off it.
	KICK_EVERY = 0.035,
	KICK = NumberRange.new(0.8, 1.7),
})
deepSweep.INNER = Tune.INNER

export type TSweep = {
	-- The middle of his pool, at the ground's height, and his Heart as he is posed.
	At: Vector3,
	Heart: () -> Vector3?,
	-- Where its first line lies (radians, 0 along +Z, growing to +X), which way it goes (1 to his left, -1 to his right), and how long until there is
	-- light in it (less than 0: that long lit already).
	From: number,
	Way: number,
	Lit: number,
}

local ray = deepRay.New()
local going: TSweep? = nil
-- Seconds since there is light in it: less than 0 before.
local since = 0
local isOut = false
local shakesAt = 0
-- How long it draws in, and which of the charge's steps it is in.
local charges, step = 0, 0
local kicksAt = 0
local random = Random.new()
local stopped: any = nil
type TLead = {
	Beam: Beam,
	A: Attachment,
	B: Attachment,
	Wide: number,
	Off: number,
	-- How high it lies, nil till its floor is looked for.
	Low: number?,
}
local lead: { Part: BasePart, Beams: { TLead } }? = nil

-- The crystals that stand now, and those whose shadow lies on the floor.
local crystals: { any } = {}
local shaded: { [any]: boolean } = {}

local function leads()
	local made = lead
	if made then return made end
	local part = dinoFx.HiddenPart("DeepLead", Vector3.one * 0.2)
	local beams = {}
	for index, look in
		{
			{
				Wide = Tune.AHEAD,
				Off = Tune.AHEAD / 2,
				Clear = 0.1,
				Bright = 1.2,
				Glows = 0.4,
				Color = deepRay.COLORS.Hue,
			},
			-- What it has burnt cools in three steps, one lying over the next.
			{
				Wide = Tune.BEHIND * 1.7,
				Off = -Tune.BEHIND * 0.5,
				Clear = 0,
				Bright = 1.8,
				Glows = 0.7,
				Color = deepRay.COLORS.Rose,
			},
			{
				Wide = Tune.BEHIND * 1.9,
				Off = -Tune.BEHIND * 1.4,
				Clear = 0.05,
				Bright = 1.5,
				Glows = 0.4,
				Color = deepRay.COLORS.Hue,
			},
			{
				Wide = Tune.BEHIND * 1.9,
				Off = -Tune.BEHIND * 2.1,
				Clear = 0.25,
				Bright = 1.2,
				Glows = 0.2,
				Color = deepRay.COLORS.Paint,
			},
		}
	do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = part, part
		local beam = Instance.new("Beam")
		beam.Name = "Lead"
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = false
		beam.Segments = 1
		beam.Texture = if index == 1 then deepSweep.LEAD else deepRay.IMAGES.Strip
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength = if index == 1 then 14 else 18
		beam.TextureSpeed = 0
		beam.LightInfluence = 0
		beam.LightEmission = look.Glows
		beam.Brightness = look.Bright
		beam.Color = ColorSequence.new(look.Color)
		beam.Transparency = NumberSequence.new(look.Clear)
		beam.Enabled = false
		beam.Parent = part
		beams[index] = { Beam = beam, A = a, B = b, Wide = look.Wide, Off = look.Off, Low = nil }
	end
	part.Parent = Workspace.Terrain
	made = { Part = part, Beams = beams }
	lead = made
	return made
end

local function outOf(turn: number): Vector3
	return Vector3.new(math.sin(turn), 0, math.cos(turn))
end

-- Where it is stopped along `out`: by which crystal, how far.
local function stopsAt(sweep: TSweep, out: Vector3): (any, number)
	local by, nearest = nil, Tune.REACH
	for _, id in crystals do
		local middle = deepPrism.Middle(id)
		if not middle then continue end
		local off = (middle - sweep.At) * FLAT
		local along = off:Dot(out)
		if along > Tune.INNER * 0.5 and along < nearest and (off - out * along).Magnitude < Tune.STOPS then
			by, nearest = id, along
		end
	end
	return by, nearest
end

local function pointsOf(sweep: TSweep, turn: number): ({ Vector3 }?, any)
	local heart = sweep.Heart()
	if not heart then return nil, nil end
	local out = outOf(turn)
	local by, far = stopsAt(sweep, out)
	local level = sweep.At + UP * Tune.HIGH
	return { heart, level + out * Tune.INNER, level + out * math.max(far, Tune.INNER + 2) }, by
end

-- The floor under each is looked for every LEADS_ASK-th frame, each in its turn.
local LEADS_ASK = 3
local leadsAsked = 0
local function layLeads(sweep: TSweep, turn: number, reach: number, isGoing: boolean)
	leadsAsked += 1
	for index, one in leads().Beams do
		local isOn = index == 1 or isGoing
		if one.Beam.Enabled ~= isOn then one.Beam.Enabled = isOn end
		if not isOn then
			one.Low = nil
			continue
		end
		local wide = if index == 1 and not isGoing then Tune.AHEAD_FIRST else one.Wide
		local half = wide / 2
		local out = outOf(turn + sweep.Way * (if index == 1 then half else one.Off))
		-- Across it, its picture runs from the ray the way it goes.
		local across = UP:Cross(out) * -sweep.Way
		local low = one.Low
		if not low or (index + leadsAsked) % LEADS_ASK == 0 then
			local _, far = coreGiantGround.At(sweep.At + out * reach * 0.7 + UP * 2, true)
			low = math.max(sweep.At.Y, if far then far.Y else -math.huge) + Tune.LIFT
			one.Low = low
		end
		local from, to = sweep.At * FLAT + out * Tune.INNER + UP * low, sweep.At * FLAT + out * reach + UP * low
		local turned = CFrame.fromMatrix(Vector3.zero, out, across)
		one.A.WorldCFrame, one.B.WorldCFrame = turned + from, turned + to
		one.Beam.Width0, one.Beam.Width1 = 2 * Tune.INNER * math.tan(half), 2 * reach * math.tan(half)
	end
end

local function hideLeads()
	local made = lead
	if not made then return end
	for _, one in made.Beams do
		one.Beam.Enabled, one.Low = false, nil
	end
end

local function lit(by: any)
	if by == stopped then return end
	if stopped then deepPrism.Ray(stopped, false) end
	stopped = by
	if by then deepPrism.Ray(by, true) end
end

-- How long until the light comes round to `yaw`.
local function comesTo(sweep: TSweep, yaw: number): number
	local rest = math.deg((yaw - sweep.From) * sweep.Way) % 360
	for tenth = 0, (LIGHTHOUSE.Round - LIGHTHOUSE.Light) * 10 do
		if math.abs(GiantCore.LightTurn(LIGHTHOUSE.Light + tenth / 10)) >= rest then return tenth / 10 - since end
	end
	return LIGHTHOUSE.Round - LIGHTHOUSE.Light - since
end

-- What lies behind a crystal is never burnt: from him to it and on, as wide as it hides.
local function shadow(sweep: TSweep, id: any)
	local middle = deepPrism.Middle(id)
	if not middle then return end
	local off = (middle - sweep.At) * FLAT
	local far = off.Magnitude
	if far >= Tune.REACH - 2 or far <= Tune.STOPS then return end
	shaded[id] = true
	coreSafe.Show(
		`DeepShadow{id}`,
		{
			Kind = "Wedge",
			Long = Tune.REACH - far - Tune.FROM,
			Near = Tune.SHADOW * (far + Tune.FROM) / far,
			Far = Tune.SHADOW * Tune.REACH / far,
		},
		CFrame.new(middle.X, sweep.At.Y, middle.Z)
			* CFrame.Angles(0, math.atan2(off.X, off.Z), 0)
			* CFrame.new(0, 0, Tune.FROM),
		nil,
		comesTo(sweep, math.atan2(off.X, off.Z))
	)
end

-- The shadows as the crystals stand: one that is broken shelters nobody any more.
local function shade(sweep: TSweep)
	deepPrism.Standing(crystals)
	for id in shaded do
		if table.find(crystals, id) then continue end
		shaded[id] = nil
		coreSafe.Hide(`DeepShadow{id}`)
	end
	for _, id in crystals do
		if not shaded[id] then shadow(sweep, id) end
	end
end

local function unshade()
	coreSafe.Hide("DeepSweepRing")
	for id in shaded do
		coreSafe.Hide(`DeepShadow{id}`)
	end
	table.clear(shaded)
end

-- Its first line lies on the floor from now.
function deepSweep.Start(sweep: TSweep)
	deepSweep.Clear()
	since, isOut, shakesAt, kicksAt = -sweep.Lit, false, 0, 0
	if since > LIGHTHOUSE.Round - LIGHTHOUSE.Light then return end
	deepPrism.Standing(crystals)
	local way = pointsOf(sweep, sweep.From)
	if not way then return end
	going = sweep
	deepRay.Draw(
		ray,
		way,
		math.max(sweep.Lit - deepRay.RUN, 0.01),
		{ Bends = { 2 }, Around = sweep.At, Inner = Tune.INNER }
	)
	charges = sweep.Lit - deepRay.RUN
	step = 0
	if charges > 0.3 then deepCharge.Begin(way[1], way[3]) end
	-- Under it, round his pool, nobody is burnt either.
	coreSafe.Show(
		"DeepSweepRing",
		{ Kind = "Ring", Inner = Tune.POOL, Outer = Tune.INNER },
		CFrame.new(sweep.At),
		nil,
		sweep.Lit
	)
	shade(sweep)
	if sweep.Lit <= 0 then return end
	local out = outOf(sweep.From)
	local _, far = stopsAt(sweep, out)
	local start = sweep.At + out * Tune.INNER
	local width, long = GiantCore.Molten.Light.Width, far - Tune.INNER
	TelegraphController.Show(
		Tune.MARK,
		ETelegraphs.Line,
		start,
		sweep.From,
		long,
		width,
		sweep.Lit,
		0,
		true,
		false,
		true
	)
end

function deepSweep.Clear()
	unshade()
	if going and not isOut then TelegraphController.End(Tune.MARK) end
	-- (The charge is his Ray's too: one of that is not this one's to put out.)
	if going then deepCharge.Clear() end
	going = nil
	lit(nil)
	hideLeads()
	deepBurn.Out("Sweep")
	deepRay.Clear(ray)
end

-- As his ray's own (moltenRay): nil while there is no charge.
local function charge(way: { Vector3 }): deepCharge.TStep?
	if isOut or charges <= 0.3 then return nil end
	local draws = math.max(charges - deepRay.BREATH, 0.1)
	local gone = charges + since + deepRay.RUN
	local now = math.clamp(math.floor(gone / draws * 3) + 1, 1, 3)
	if now ~= step then
		step = now
		coreGiantFx.Flash(way[1], 0.2 * now, 24 + 6 * now, 0.5, true)
		creatureFx.Shake(way[1], 0.2 * now, 90)
	end
	return {
		Aim = CFrame.lookAt(way[1], way[2]),
		Share = math.clamp(gone / draws, 0, 1),
		Level = now,
		Hush = math.clamp((gone - draws) / deepRay.BREATH, 0, 1),
	}
end

-- It ploughs the floor up as it goes over it.
local function kick(sweep: TSweep, turn: number, reach: number)
	if since < kicksAt then return end
	kicksAt = since + Tune.KICK_EVERY / math.max(fxBudget.Share(), 0.3)
	local at = sweep.At + outOf(turn) * random:NextNumber(Tune.INNER, reach)
	local cell = coreBlocks.Read(at)
	deepLayers.Throw(if cell then cell.At else at, UP, { { "Pixels", 2 }, { "PixelsShade", 2 } })
	if not cell then return end
	local size = random:NextNumber(Tune.KICK.Min, Tune.KICK.Max)
	local block = coreBlocks.Take(cell, Vector3.new(size * 1.2, size * 0.8, size))
	if not block then return end
	coreBlocks.Place(block, block.Rest)
	coreBlocks.Throw(
		block,
		outOf(turn + math.pi / 2) * sweep.Way * random:NextNumber(-6, 20) + UP * random:NextNumber(18, 38),
		random:NextNumber(4, 11)
	)
end

function deepSweep.Step(dt: number)
	deepRay.Step(ray, dt)
	local sweep = going
	if not sweep or dt <= 0 then return end
	since += dt
	shade(sweep)
	local turned = math.rad(GiantCore.LightTurn(LIGHTHOUSE.Light + since))
	local turn = sweep.From + sweep.Way * turned
	local way, by = pointsOf(sweep, turn)
	if not way then return end
	deepRay.Move(ray, way)
	deepCharge.Tell(charge(way))
	layLeads(sweep, turn, ((way[3] - sweep.At) * FLAT).Magnitude, turned > 0)
	if not isOut then
		if since < -deepRay.RUN then return end
		isOut = true
		local heart = way[1]
		local ahead = (way[2] - heart).Unit
		deepLayers.Throw(
			heart,
			ahead,
			{ { "Heart", 1 }, { "Bars", 5 }, { "DarkBars", 3 }, { "Streaks", 9 }, { "PixelsShade", 6 } }
		)
		deepCharge.Fire(CFrame.lookAt(heart, way[2]))
		coreGiantFx.Flash(heart + ahead * 4, 0.8, 46, 0.5, true)
		creatureFx.Shake(heart, 1.2, 140)
		deepRay.Fire(ray, nil, function(at, along)
			-- Brightest where a crystal stops it; at its open end, less.
			deepBurn.At("Sweep", at, -along, if stopped then 1 else 0.35)
		end)
		return
	end
	lit(by)
	kick(sweep, turn, ((way[3] - sweep.At) * FLAT).Magnitude)
	if since >= shakesAt then
		shakesAt = since + Tune.SHAKE_EVERY
		creatureFx.Shake(way[3], 0.35, 60)
	end
	if since < LIGHTHOUSE.Round - LIGHTHOUSE.Light then return end
	unshade()
	going = nil
	lit(nil)
	hideLeads()
	deepBurn.Out("Sweep")
	deepRay.Cut(ray)
end

return deepSweep
