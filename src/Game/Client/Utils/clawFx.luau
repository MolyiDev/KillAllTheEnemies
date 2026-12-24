-- A player's body clawing at the floor as it tries to get away from a boss (BossController's Execution, every boss):
-- told every frame where each limb is, it digs in where one comes down, carves strokes under it as it drags with the
-- floor ploughed up beside them and the cut glowing behind, sprays the floor ahead, and flicks a plate of it out as it
-- tears loose. The floor's own colours and the body's, no boss's light. A scrape follows the limb, never a beat
-- (VFX.md 43).
-- The look is on templates at ReplicatedStorage.Effects.ClawFx, a place instance, not Rojo, made by
-- Assets/effects/claw (its README.md). Without them nothing is drawn, but a limb still answers when it comes down and
-- up. No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local motorParts = require(script.Parent.Parent.Parent.GlobalClient.Utils.motorParts)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local burstLayers = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstLayers)
local kitLayers = require(script.Parent.Parent.Parent.GlobalClient.Utils.kitLayers)
local trexFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.trexFx)

local clawFx = {}

type TLayers = burstLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll
local between = burstLayers.Between
local floorUnder = trexFx.FloorUnder

local KIT = "ClawFx"
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()
local SIDES = table.freeze({ -1, 1 })
-- Layers recoloured per throw to the floor under them: the colour each is pulled toward, and how far (dust to an earth
-- midtone, so it reads on sand and on grass; pixels a little paler than the floor).
local FLOOR_LAYERS = table.freeze({
	Dust = { To = Color3.fromRGB(150, 135, 115), Share = 0.35 },
	FloorPixels = { To = WHITE, Share = 0.2 },
})

local Tune = table.freeze({
	-- Nothing is drawn past this from the camera.
	RANGE = 300,
	-- Over the floor: where a dig-in bursts, a spray and a tear are thrown from and a plate leaves, a Score square
	-- lies (no fighting the floor for depth), and a stroke's middle. A crumb stands CRUMB_SHOW of its height out.
	LIFT = 0.1,
	SPRAY_LIFT = 0.12,
	RIP_LIFT = 0.15,
	PLATE_LIFT_FROM = 0.4,
	SCORE_LIFT = 0.02,
	GROOVE_LIFT = 0.004,
	CRUMB_SHOW = 0.3,
	-- Plates of the floor in the air at once, over every body.
	PIECES = 16,
	-- A limb is down while its lowest corner is within DOWN of the floor, and up again past UP.
	DOWN = 0.34,
	UP = 0.4,
	-- Along the drag: a Score square every SCORE_STEP studs, a spray every SPRAY_STEP (a style's Spray times as many,
	-- at most SPRAYS a frame), a puff every DUST_STEP, thrown tipped TIP up off the way it goes; a crumb of the floor
	-- ploughed up either side every CRUMB_STEP at CRUMB_CHANCE (CRUMB_WIDE across, CRUMB_LONG of that long, CRUMB_TALL
	-- tall, CRUMB_OUT past the outer stroke, up out of the floor over CRUMB_RISE, up to CRUMB_SHADE of the way lighter
	-- or darker).
	SCORE_STEP = 0.3,
	SPRAY_STEP = 0.24,
	SPRAYS = 3,
	DUST_STEP = 1.2,
	TIP = 0.55,
	FLECK_CHANCE = 0.45,
	CRUMB_STEP = 0.3,
	CRUMB_CHANCE = 0.7,
	CRUMB_WIDE = NumberRange.new(0.14, 0.26),
	CRUMB_LONG = NumberRange.new(0.7, 1.3),
	CRUMB_TALL = NumberRange.new(0.08, 0.15),
	CRUMB_OUT = NumberRange.new(0.04, 0.14),
	CRUMB_RISE = 0.14,
	CRUMB_SHADE = 0.12,
	-- What it leaves lies SECONDS from when it comes up, thinning away over the last OUT; dragged past LONGEST it is
	-- left there and more dug on. A stroke shorter than FULL is that much narrower (a short one as wide as a long one
	-- is a seed lying there). At most GROOVES strokes and CRUMBS crumbs lie at once, over every body.
	SECONDS = 5,
	OUT = 1.2,
	LONGEST = 3.5,
	FULL = 0.9,
	GROOVES = 60,
	CRUMBS = 200,
	-- Dug in: the cut's first square, chips and dust round it, a pixel of the body. Torn loose (a style's Rip times as
	-- much): chips, flecks and dust flung ahead and up, RIP_TIP up off the way it went, and a plate of the floor
	-- popped out at PLATE's chance, thrown PLATE_OUT on and PLATE_LIFT up.
	BITE_PIXELS = NumberRange.new(3, 5),
	BITE_DUST = 2,
	RIP_TIP = 0.9,
	RIP_PIXELS = NumberRange.new(5, 8),
	RIP_FLECKS = NumberRange.new(2, 4),
	RIP_DUST = NumberRange.new(1, 2),
	PLATE = 0.6,
	PLATE_OUT = NumberRange.new(5, 10),
	PLATE_LIFT = NumberRange.new(9, 15),
	-- The body's pixels are its colour BODY_PALE of the way to white, born BODY_HOT of the way further.
	BODY_PALE = 0.15,
	BODY_HOT = 0.6,
	-- How far toward black they cool by the end of their life.
	BODY_DEEP = 0.45,
})

-- What each kind of scrape leaves. Its point is the limb's far end (AtEnd) or its middle. GROOVES strokes APART apart
-- across the drag, each WIDE wide at its middle and DEEP out of the floor (a dome so low the light falls on it evenly,
-- or it reads as a pill lying on the floor and not a cut in it), SHADE of the floor's colour, their starts up to LEAD
-- apart along it and all but the middle one's ends up to LAG short of it (fingers never dig in or come up on one
-- line); CRUMB times the floor's crumbs ploughed up beside them (0: none). SCORED lays the glowing cut behind it;
-- SPRAY and RIP scale what it throws along the way and as it comes up; BITTEN is a burst where it digs in.
local STYLES = table.freeze({
	-- A hand dragged over the floor by its fingers: three strokes, the floor ploughed up either side, the cut glowing.
	Hand = table.freeze({
		AtEnd = true,
		Grooves = 3,
		Apart = 0.27,
		Wide = NumberRange.new(0.08, 0.11),
		Deep = 0.012,
		Shade = 0.3,
		Lead = 0.12,
		Lag = 0.3,
		Crumb = 1,
		IsScored = true,
		Spray = 1,
		Rip = 1,
		IsBitten = true,
	}),
	-- A body skidding on its front: two broad shallow marks, ploughed, sprayed thick.
	Skid = table.freeze({
		AtEnd = false,
		Grooves = 2,
		Apart = 1,
		Wide = NumberRange.new(0.4, 0.5),
		Deep = 0.012,
		Shade = 0.5,
		Lead = 0.2,
		Lag = 0.3,
		Crumb = 1.4,
		IsScored = false,
		Spray = 2,
		Rip = 1.3,
		IsBitten = false,
	}),
	-- A heel dug in against a drag (the Red Queen's Haul): one broad mark, ploughed, sprayed.
	Heel = table.freeze({
		AtEnd = true,
		Grooves = 1,
		Apart = 0,
		Wide = NumberRange.new(0.5, 0.62),
		Deep = 0.012,
		Shade = 0.42,
		Lead = 0,
		Lag = 0,
		Crumb = 1.6,
		IsScored = false,
		Spray = 1.4,
		Rip = 1,
		IsBitten = false,
	}),
	-- A foot dragged behind: no mark, a few chips kicked up.
	Toe = table.freeze({
		AtEnd = true,
		Grooves = 0,
		Apart = 0,
		Wide = NumberRange.new(0, 0),
		Deep = 0,
		Shade = 1,
		Lead = 0,
		Lag = 0,
		Crumb = 0,
		IsScored = false,
		Spray = 0.35,
		Rip = 0.3,
		IsBitten = false,
	}),
})
export type TStyle = "Hand" | "Skid" | "Heel" | "Toe"
type TStyleData = typeof(STYLES.Hand)

-- A stroke clawed in the floor, Across the drag from the limb's point and its end Lag behind it, laid From to To;
-- open while it is dragged, then lying from ClosedAt (the kit's clock).
type TGroove = {
	Mover: motorParts.TMover,
	From: Vector3,
	To: Vector3,
	Across: number,
	Lag: number,
	Wide: number,
	Tall: number,
	ClosedAt: number?,
}
-- A crumb of the floor ploughed up: resting at Rest (its middle on the floor) Size big, up out of it from Born, lying
-- from ClosedAt.
type TCrumb = { Mover: motorParts.TMover, Rest: CFrame, Size: Vector3, Born: number, IsUp: boolean, ClosedAt: number? }
-- A limb clawing at the floor: its style, the floor's colour, where it dug in and where it is, the way
-- it goes and across it (Side, once it has moved), how far it has gone since its strokes were dug, and what it owes
-- of its squares, sprays, dust and crumbs; what it is leaving. IsDrawn: in range with the kit whole when it dug in.
-- Fed: told where it is since the last frame.
type TClaw = {
	Style: TStyleData,
	Color: Color3,
	Start: Vector3,
	Last: Vector3,
	Way: Vector3?,
	Side: Vector3?,
	Length: number,
	ScoreOwed: number,
	SprayOwed: number,
	DustOwed: number,
	CrumbOwed: number,
	Grooves: { TGroove },
	Crumbs: { TCrumb },
	IsDrawn: boolean,
	Fed: boolean,
}

local random = Random.new()
local pieces = thrownPieces.NewPool("ClawPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local grooveParts = motorParts.NewPool("ClawGrooves", Tune.GROOVES)
local crumbParts = motorParts.NewPool("ClawCrumbs", Tune.CRUMBS)
-- Its templates as they are thrown: a fresh copy a burst a frame, on the clock Update is given (Utils/kitLayers).
local kit = kitLayers.New({})
local templates: Instance? = nil
local grooveTemplate: BasePart? = nil
local crumbTemplate: BasePart? = nil
local plates: { BasePart } = {}
local hasWarned = false
-- Limbs clawing at the floor; every stroke and crumb dug, open or lying; each limb's size, read
-- once (a property read is an engine call, and a limb never changes size).
local claws: { [BasePart]: TClaw } = {}
local grooves: { TGroove } = {}
local crumbs: { TCrumb } = {}
local sizes: { [BasePart]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
-- Each floor layer's emitter, and the colour key it was last tinted to.
local tinted: { [ParticleEmitter]: number } = {}
local sequences: { [number]: ColorSequence } = {}
local clock = 0
local cameraPosition = Vector3.zero

-- ============================== Helpers ==============================

-- The kit's templates; false (said once) while they are not in the place. A miss is asked again, so templates that
-- reach the client late are still found.
local function ready(): boolean
	if templates then return true end

	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local found = if effects then effects:FindFirstChild(KIT) else nil
	local groove = if found then found:FindFirstChild("Groove") else nil
	local cut = if groove then groove:FindFirstChild("Cut") else nil
	local crumb = if groove then groove:FindFirstChild("Crumb") else nil
	local plateFolder = if found then found:FindFirstChild("Plates") else nil
	local isComplete = found ~= nil
		and found:FindFirstChild("Claw") ~= nil
		and cut ~= nil
		and cut:IsA("BasePart")
		and crumb ~= nil
		and crumb:IsA("BasePart")
		and plateFolder ~= nil
	if not isComplete then
		if not hasWarned then
			hasWarned = true
			warn(`[clawFx] no ReplicatedStorage.Effects.{KIT}; a body clawing at the floor draws nothing`)
		end
		return false
	end

	for _, child in (plateFolder :: Instance):GetChildren() do
		if child:IsA("BasePart") then plates[#plates + 1] = child end
	end
	grooveTemplate = cut :: BasePart
	crumbTemplate = crumb :: BasePart
	templates = found
	kit.Templates = found
	return true
end

local function place(at: Vector3, up: Vector3): TLayers
	return kitLayers.Place(kit, "Claw", at, up)
end

local function colorKey(color: Color3): number
	return math.floor(color.R * 255 + 0.5) * 65536
		+ math.floor(color.G * 255 + 0.5) * 256
		+ math.floor(color.B * 255 + 0.5)
end

-- Recolours a copy's floor layers to `color`, each pulled its own share toward its tone; skipped when unchanged.
local function tint(found: TLayers, color: Color3)
	for layer, pull in FLOOR_LAYERS do
		local emitter = found.Emitters[layer]
		if not emitter then continue end
		local shade = color:Lerp(pull.To, pull.Share)
		local key = colorKey(shade)
		if tinted[emitter] == key then continue end
		tinted[emitter] = key
		local sequence = sequences[key]
		if not sequence then
			sequence = ColorSequence.new(shade)
			sequences[key] = sequence
		end
		emitter.Color = sequence
	end
end

-- Recolours a copy's BodyPixels to `color`, the body they come off; skipped when unchanged.
local function tintBody(found: TLayers, color: Color3)
	local emitter = found.Emitters.BodyPixels
	if not emitter then return end
	local shade = color:Lerp(WHITE, Tune.BODY_PALE)
	local key = -colorKey(shade) - 1
	if tinted[emitter] == key then return end
	tinted[emitter] = key
	local sequence = sequences[key]
	if not sequence then
		sequence = ColorSequence.new({
			ColorSequenceKeypoint.new(0, shade:Lerp(WHITE, Tune.BODY_HOT)),
			ColorSequenceKeypoint.new(0.2, shade),
			-- Ending in the body's own dark while still solid, never fading out pale (VFX.md 68).
			ColorSequenceKeypoint.new(1, color:Lerp(BLACK, Tune.BODY_DEEP)),
		})
		sequences[key] = sequence
	end
	emitter.Color = sequence
end

local function smooth(u: number): number
	local t = math.clamp(u, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 to 1 running a little past it and back.
local function backOut(u: number): number
	local t = math.clamp(u, 0, 1) - 1
	return 1 + t * t * (2.7 * t + 1.7)
end

-- ============================== A claw ==============================

-- A stroke laid from its From to its To, `share` of its width and depth (it thins away on 0): a sphere stretched
-- along it, its middle on the floor, so it tapers at both ends and only its top half shows.
local function layGroove(groove: TGroove, share: number)
	local mesh = groove.Mover.Mesh
	local span = groove.To - groove.From
	local length = span.Magnitude
	if length < 0.02 or share <= 0 then
		if mesh then mesh.Scale = Vector3.zero end
		return
	end
	local lift = UP * Tune.GROOVE_LIFT
	groove.Mover.Joint.Transform = CFrame.lookAt(groove.From:Lerp(groove.To, 0.5) + lift, groove.To + lift)
	local wide = groove.Wide * share * math.min(length / Tune.FULL, 1)
	if mesh then mesh.Scale = Vector3.new(wide, groove.Tall * 2 * share, length) end
end

-- A crumb `share` up out of the floor (past 1 as it overshoots), its foot in it.
local function layCrumb(crumb: TCrumb, share: number)
	local size = crumb.Size * math.max(share, 0)
	crumb.Mover.Joint.Transform = crumb.Rest + UP * (size.Y * Tune.CRUMB_SHOW)
	local mesh = crumb.Mover.Mesh
	if mesh then mesh.Scale = size end
end

-- The claw's strokes dug from its Start across its Side (it has moved).
local function digGrooves(claw: TClaw)
	local style = claw.Style
	local side, way = claw.Side :: Vector3, claw.Way :: Vector3
	local count = style.Grooves
	if count == 0 then return end

	local color = claw.Color
	local shade = Color3.new(color.R * style.Shade, color.G * style.Shade, color.B * style.Shade)
	for n = 1, count do
		local mover = motorParts.Take(grooveParts, grooveTemplate :: BasePart)
		if not mover then return end
		mover.Part.Color = shade
		local middle = n - (count + 1) / 2
		local across = middle * style.Apart
		local from = claw.Start + side * across + way * random:NextNumber(-style.Lead, style.Lead)
		local groove: TGroove = {
			Mover = mover,
			From = from,
			To = from,
			Across = across,
			Lag = if math.abs(middle) < 0.1 then 0 else random:NextNumber(0.05, style.Lag),
			Wide = between(style.Wide),
			Tall = style.Deep,
			ClosedAt = nil,
		}
		grooves[#grooves + 1] = groove
		claw.Grooves[#claw.Grooves + 1] = groove
	end
end

-- A crumb of the floor ploughed up beside the claw's strokes at `at`, either side.
local function plough(claw: TClaw, at: Vector3)
	local style = claw.Style
	local side = claw.Side :: Vector3
	local edge = (style.Grooves - 1) / 2 * style.Apart + style.Wide.Max / 2
	for _, sign in SIDES do
		if random:NextNumber() > Tune.CRUMB_CHANCE then continue end
		local mover = motorParts.Take(crumbParts, crumbTemplate :: BasePart)
		if not mover then return end
		local tone = if random:NextNumber() < 0.5 then WHITE else BLACK
		mover.Part.Color = claw.Color:Lerp(tone, random:NextNumber(0, Tune.CRUMB_SHADE))
		local wide = between(Tune.CRUMB_WIDE) * style.Crumb
		local spot = at + side * sign * (edge + between(Tune.CRUMB_OUT) * style.Crumb + wide / 2)
		local crumb: TCrumb = {
			Mover = mover,
			Rest = CFrame.new(spot) * CFrame.Angles(0, random:NextNumber(0, math.pi), 0),
			Size = Vector3.new(wide, between(Tune.CRUMB_TALL) * style.Crumb, wide * between(Tune.CRUMB_LONG)),
			Born = clock,
			IsUp = false,
			ClosedAt = nil,
		}
		layCrumb(crumb, 0)
		crumbs[#crumbs + 1] = crumb
		claw.Crumbs[#claw.Crumbs + 1] = crumb
	end
end

-- What the claw has left, lying from now where it is.
local function leave(claw: TClaw)
	for _, groove in claw.Grooves do
		groove.ClosedAt = clock
	end
	for _, crumb in claw.Crumbs do
		crumb.ClosedAt = clock
	end
	table.clear(claw.Grooves)
	table.clear(claw.Crumbs)
end

-- What `claw` throws at `at` along its way: chips and a fleck sprayed ahead, `isDusty` with a puff.
local function spray(claw: TClaw, at: Vector3, isDusty: boolean)
	local found = place(at + UP * Tune.SPRAY_LIFT, (claw.Way :: Vector3) + UP * Tune.TIP)
	tint(found, claw.Color)
	emit(found, "FloorPixels", random:NextInteger(1, 2))
	if random:NextNumber() < Tune.FLECK_CHANCE then emit(found, "Flecks", 1) end
	if isDusty then emit(found, "Dust", 1) end
end

-- `claw` coming up off the floor: what it leaves lying, and what tearing loose throws ahead of it.
local function rip(claw: TClaw)
	if not claw.IsDrawn then return end
	leave(claw)
	local way = claw.Way
	if not way then return end
	local style = claw.Style
	local at = claw.Last
	local distance = (at - cameraPosition).Magnitude
	if distance > Tune.RANGE then return end

	local found = place(at + UP * Tune.RIP_LIFT, way + UP * Tune.RIP_TIP)
	tint(found, claw.Color)
	emit(found, "FloorPixels", math.round(roll(Tune.RIP_PIXELS) * style.Rip))
	emit(found, "Flecks", math.round(roll(Tune.RIP_FLECKS) * style.Rip))
	emit(found, "Dust", math.round(roll(Tune.RIP_DUST) * style.Rip))
	if style.Rip < 1 or #plates == 0 or random:NextNumber() > Tune.PLATE then return end
	if thrownPieces.Allowed(pieces, 1, distance) < 1 then return end
	thrownPieces.Throw(
		pieces,
		plates[random:NextInteger(1, #plates)],
		claw.Color,
		at + UP * Tune.PLATE_LIFT_FROM,
		way * between(Tune.PLATE_OUT) + UP * between(Tune.PLATE_LIFT),
		at.Y
	)
end

-- `claw` dragged on to `point` (on the floor): its strokes after it, the floor ploughed up beside them, the cut
-- glowing behind, the floor sprayed ahead.
local function drag(claw: TClaw, point: Vector3)
	local move = point - claw.Last
	move = Vector3.new(move.X, 0, move.Z)
	local step = move.Magnitude
	if step < 1e-3 then return end
	local way = move / step
	claw.Way = way
	claw.Last = point
	if not claw.IsDrawn then return end
	local style = claw.Style

	claw.Length += step
	if claw.Length > Tune.LONGEST then
		leave(claw)
		claw.Start = point
		claw.Length = 0
		claw.Side = nil
	end
	if not claw.Side then
		claw.Side = way:Cross(UP)
		digGrooves(claw)
	end
	local side = claw.Side :: Vector3
	for _, groove in claw.Grooves do
		local to = point + side * groove.Across - way * groove.Lag
		-- A finger that comes up early has not yet reached past where it dug in.
		groove.To = if (to - groove.From):Dot(way) > 0 then to else groove.From
		layGroove(groove, 1)
	end

	-- Each beat where along this frame's stretch it fell, so a fast drag lays them as evenly as a slow one.
	if style.IsScored then
		local owed = claw.ScoreOwed + step
		while owed >= Tune.SCORE_STEP do
			owed -= Tune.SCORE_STEP
			emit(place(point - way * owed + UP * Tune.SCORE_LIFT, UP), "Score", 1)
		end
		claw.ScoreOwed = owed
	end
	if style.Crumb > 0 then
		local owed = claw.CrumbOwed + step
		while owed >= Tune.CRUMB_STEP do
			owed -= Tune.CRUMB_STEP
			plough(claw, point - way * owed)
		end
		claw.CrumbOwed = owed
	end
	local dust = claw.DustOwed + step
	local isDusty = dust >= Tune.DUST_STEP
	claw.DustOwed = if isDusty then dust % Tune.DUST_STEP else dust
	local owed = claw.SprayOwed + step * style.Spray
	local sprays = 0
	while owed >= Tune.SPRAY_STEP and sprays < Tune.SPRAYS do
		owed -= Tune.SPRAY_STEP
		sprays += 1
		spray(claw, point - way * owed, isDusty and sprays == 1)
	end
	claw.SprayOwed = owed % Tune.SPRAY_STEP
end

-- A limb coming down on the floor at `point`: a claw of `style`, and where it digs in.
local function bite(style: TStyleData, point: Vector3, body: Color3): TClaw
	local floor, normal, color = floorUnder(point)
	local at = floor or point
	local claw: TClaw = {
		Style = style,
		Color = color,
		Start = at,
		Last = at,
		Way = nil,
		Side = nil,
		Length = 0,
		ScoreOwed = 0,
		SprayOwed = 0,
		DustOwed = 0,
		CrumbOwed = 0,
		Grooves = {},
		Crumbs = {},
		IsDrawn = false,
		Fed = true,
	}
	if not floor or not ready() or (at - cameraPosition).Magnitude > Tune.RANGE then return claw end

	claw.IsDrawn = true
	if not style.IsBitten then return claw end
	local found = place(floor + normal * Tune.LIFT, normal)
	tint(found, color)
	tintBody(found, body)
	emit(found, "Score", 1)
	emit(found, "FloorPixels", roll(Tune.BITE_PIXELS))
	emit(found, "Dust", Tune.BITE_DUST)
	emit(found, "BodyPixels", 1)
	return claw
end

-- ============================== Public ==============================

-- `limb` of a body (`body` its colour) clawing at a floor at `floorY`, told every frame it might touch it: down while
-- its lowest corner is near enough, it digs in, drags its strokes after it and tears loose (a frame it is not told is
-- a tear too). Answers "Down" the frame it digs in and "Up" the frame it comes up, for its sounds; nil else.
function clawFx.Claw(limb: BasePart, floorY: number, body: Color3, kind: TStyle): ("Down" | "Up")?
	local half = sizes[limb]
	if not half then
		half = limb.Size / 2
		sizes[limb] = half
	end
	local frame = limb.CFrame
	local low = frame.Y
		- math.abs(frame.XVector.Y) * half.X
		- math.abs(frame.YVector.Y) * half.Y
		- math.abs(frame.ZVector.Y) * half.Z
	local claw = claws[limb]
	if low - floorY >= (if claw then Tune.UP else Tune.DOWN) then
		if not claw then return nil end
		claws[limb] = nil
		rip(claw)
		return "Up"
	end

	local style = STYLES[kind]
	local point = if style.AtEnd then frame:PointToWorldSpace(Vector3.new(0, -half.Y, 0)) else frame.Position
	if not claw then
		claws[limb] = bite(style, Vector3.new(point.X, floorY, point.Z), body)
		return "Down"
	end
	claw.Fed = true
	drag(claw, Vector3.new(point.X, claw.Start.Y, point.Z))
	return nil
end

-- ============================== Each frame ==============================

-- A claw not told where it is since the last frame has come up; each crumb rises out of the floor, and what lies
-- thins away at its end.
local function stepClaws()
	for limb, claw in claws do
		if claw.Fed then
			claw.Fed = false
			continue
		end
		claws[limb] = nil
		rip(claw)
	end

	for i = #grooves, 1, -1 do
		local groove = grooves[i]
		local closedAt = groove.ClosedAt
		if not closedAt then continue end
		local left = closedAt + Tune.SECONDS - clock
		if left <= 0 then
			motorParts.Release(grooveParts, groove.Mover)
			grooves[i] = grooves[#grooves]
			grooves[#grooves] = nil
		elseif left < Tune.OUT then
			layGroove(groove, smooth(left / Tune.OUT))
		end
	end

	for i = #crumbs, 1, -1 do
		local crumb = crumbs[i]
		if not crumb.IsUp then
			local rise = (clock - crumb.Born) / Tune.CRUMB_RISE
			crumb.IsUp = rise >= 1
			layCrumb(crumb, backOut(rise))
		end
		local closedAt = crumb.ClosedAt
		if not closedAt then continue end
		local left = closedAt + Tune.SECONDS - clock
		if left <= 0 then
			motorParts.Release(crumbParts, crumb.Mover)
			crumbs[i] = crumbs[#crumbs]
			crumbs[#crumbs] = nil
		elseif left < Tune.OUT then
			layCrumb(crumb, smooth(left / Tune.OUT))
		end
	end
end

-- Once a frame, on the clock the caller keeps: `now`, and `scale` that clock's speed, which particles and pieces
-- already in the air run at (0 holds them).
function clawFx.Update(now: number, scale: number)
	thrownPieces.Step(pieces, scale)
	clock = now
	kitLayers.SetTimeScale(kit, scale)
	cameraPosition = Workspace.CurrentCamera.CFrame.Position
	stepClaws()
	kitLayers.EndFrame(kit)
end

return clawFx
