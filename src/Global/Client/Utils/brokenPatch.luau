-- A patch of floor broken where it lies: plates of it, ring by ring, loose and tilted over the dark under them, heat in
-- the cracks round the tool that broke it. It grows as it is told (Grow: each plate breaks loose as the edge gets to it),
-- every blow sends a wave out through it that throws the plates up in turn (Wave), and it sinks level again when it is over
-- (End). brokenFloor pushes slabs up ON END round a blow and leaves them; this is the floor itself, kept moving under a
-- machine (the Jackhammer). Pooled motorParts, nothing simulated: a plate is written only while it moves, the dark and
-- the heat only when they change. Every patch of everybody's is stepped once a frame (Step).
local brokenFloor = require(script.Parent.brokenFloor)
local fxBudget = require(script.Parent.fxBudget)
local motorParts = require(script.Parent.motorParts)
local nearView = require(script.Parent.nearView)

local brokenPatch = {}

local Tune = table.freeze({
	PLATES = 220,
	SHEETS = 40,
	-- Rings of plates from the middle out: how far off, how deep a plate is and how many go round. Past the last, more of the
	-- same (LATER studs apart, one every LATER_WIDE studs round), for a holder whose reach is grown.
	RINGS = {
		{ Out = 1.75, Deep = 1.6, Count = 5 },
		{ Out = 3.8, Deep = 2.2, Count = 8 },
		{ Out = 6, Deep = 2.5, Count = 10 },
		{ Out = 9, Deep = 3.6, Count = 11 },
		{ Out = 13.1, Deep = 4.6, Count = 14 },
	},
	-- Small pieces lying in the gaps before a ring (Before), of a nearer ring's plates (Use): on high graphics alone.
	CRUMBS = {
		{ Out = 2.75, Deep = 1.6, Count = 4, Use = 1, Before = 2 },
		{ Out = 4.9, Deep = 1.6, Count = 6, Use = 1, Before = 3 },
		{ Out = 7.3, Deep = 1.6, Count = 6, Use = 1, Before = 4 },
		{ Out = 11, Deep = 2.2, Count = 8, Use = 2, Before = 5 },
	},
	LATER = 4.7,
	LATER_WIDE = 6.4,
	-- A plate is loose once the edge is this far over its own depth: what is drawn never ends past what is dealt.
	LOOSE_AT = 0.3,
	OUT_JITTER = 0.14,
	TURN_JITTER = 9,
	-- Tilted this much (degrees), its outer edge up, or one in INWARD the other way; rolled a little; its middle this high.
	TILT = NumberRange.new(5, 17),
	INWARD = 4,
	ROLL = 6,
	HIGH = NumberRange.new(0.16, 0.42),
	-- Its shade of the floor's colour.
	SHADE = NumberRange.new(0.86, 1.05),
	-- Up out of the floor as it breaks loose: from this deep, this fast, past its place and back.
	BURIED = 1.1,
	RISE = 0.11,
	OVERSHOOT = 2.4,
	-- A wave: this fast out from the tool, each plate up this high (less with every stud off, times the wave's strength) and
	-- tipped this much, for this long (longer the higher).
	WAVE = 110,
	HOP = NumberRange.new(0.24, 0.44),
	HOP_LOST = 0.045,
	HOP_LEAST = 0.05,
	TIP = 7,
	HOP_SECONDS = 0.125,
	HOP_LONGER = 0.085,
	-- Round whoever stands on it the plates stay down: at their feet only UNDER_FEET of a hop, all of it CLEAR studs off.
	UNDER_FEET = 0.2,
	CLEAR = 7,
	-- What a patch broken by somebody going by keeps of its height, its tilt and its hops: they wade through it, and through
	-- the last ones sinking.
	CALM = 0.4,
	-- Under a wave of less than STRONG, a plate further than ALWAYS from the tool goes with every other one.
	STRONG = 2,
	ALWAYS = 5,
	-- Over: the rim first, sinking faster and faster.
	END_SPREAD = 0.22,
	END_SECONDS = 0.5,
	-- The dark under the plates: three squares turned over each other, this share of the reach to a side's middle. It widens
	-- once the plates over it are up, so it is only ever seen between them.
	DARK_SHARE = 0.56,
	DARK_AFTER = 0.09,
	DARK = 0.12,
	THIN = 0.06,
	LIFT = 0.05,
	-- The heat: squares of ember under the plates, each this many times the broken floor's reach wide at full heat.
	HEATS = { 0.66, 0.4, 0.17 },
	HEAT_LEAST = 0.45,
	-- A strong blow's stays struck for STRUCK seconds, then cools: down to COLD of its colours at COOLS a second. A common
	-- one stirs it by STIR for STIRRED seconds.
	STRUCK = 0.15,
	COOLS = 4.2,
	COLD = 0.14,
	STIR = 0.12,
	STIRRED = 0.06,
	STEP_MAX = 1 / 20,
})
-- What each sheet of heat (the widest first) goes through: gone cold, an ember, struck. Paint and not Neon: flat light on a
-- floor is a sheet of paper, and Neon draws a dark orange red.
-- Browner than they are meant to look: under the sun a burnt orange (190, 80, 20) cools as a dried red, which reads as blood.
local EMBERS = table.freeze({
	{ Color3.fromRGB(28, 23, 19), Color3.fromRGB(92, 57, 26), Color3.fromRGB(222, 130, 34) },
	{ Color3.fromRGB(40, 30, 22), Color3.fromRGB(134, 80, 30), Color3.fromRGB(255, 172, 52) },
	{ Color3.fromRGB(60, 42, 26), Color3.fromRGB(184, 106, 34), Color3.fromRGB(255, 222, 130) },
})
-- Each sheet's colours in STEPS even steps, so one is written only a few times as it cools.
local STEPS = 12
local cooling: { { [number]: Color3 } } = {}
for index, keys in EMBERS do
	local colors = {}
	for step = 0, STEPS do
		local share = step / STEPS * 2
		colors[step] = if share < 1 then keys[1]:Lerp(keys[2], share) else keys[2]:Lerp(keys[3], share - 1)
	end
	cooling[index] = colors
end

type TPlate = {
	Mover: motorParts.TMover,
	Rest: CFrame,
	At: Vector3,
	Out: number,
	LooseAt: number,
	-- Its throw: when, how high, how it is tipped and for how long.
	HopAt: number,
	HopBy: number,
	HopSeconds: number,
	Tip: Vector3,
	IsStill: boolean,
	Reach: number,
	Faded: number,
}
-- Ring: the one it is broken with; Use: whose plates it takes.
type TSpot = { Turn: number, Out: number, Ring: number, Use: number, Need: number }
export type TPatch = {
	Center: Vector3,
	Normal: Vector3,
	Color: Color3,
	Templates: { { BasePart } },
	-- Plates still whole, the nearest to the middle last.
	Spots: { TSpot },
	Plates: { TPlate },
	Dark: { motorParts.TMover },
	DarkReach: number,
	DarkNext: number,
	DarkAt: number,
	Heat: { motorParts.TMover },
	HeatAt: Vector3,
	-- How far the heat may go from there: never out from under the plates.
	HeatRoom: number,
	HeatShare: number,
	StruckAt: number,
	StirredAt: number,
	-- Which of its colours it was last written in.
	HeatStep: number,
	Waves: number,
	EndAt: number,
	-- How much of its height, tilt and hop its plates have (New's `calm`).
	Lift: number,
}

local random = Random.new()
local plates = motorParts.NewPool("PatchPlates", Tune.PLATES)
local sheets = motorParts.NewPool("PatchSheets", Tune.SHEETS)
-- What the floor is looked for through (brokenFloor's; its own slabs are the owner's).
local ground = brokenFloor.NewPool("PatchGround", 0)
local patches: { TPatch } = {}
local clock = 0

-- What the floor is (sightCast's params): nil for Workspace.Arena. The lobby has none: with no floor there is no patch.
function brokenPatch.SetFloorParams(params: RaycastParams?)
	ground.Params = params
end

local function between(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function sheet(template: BasePart?, into: { motorParts.TMover }): motorParts.TMover?
	local mover = if template then motorParts.Take(sheets, template) else nil
	if mover then into[#into + 1] = mover end
	return mover
end

-- `at` with +Y along the floor's normal, turned `turn` about it.
local function laid(patch: TPatch, at: Vector3, turn: number): CFrame
	local up = patch.Normal
	local ahead = up:Cross(Vector3.xAxis).Unit
	return CFrame.lookAlong(at, ahead, up) * CFrame.Angles(0, turn, 0)
end

local function layDark(patch: TPatch, reach: number)
	if reach == patch.DarkReach then return end
	patch.DarkReach = reach
	local side = reach * Tune.DARK_SHARE * 2
	for index, mover in patch.Dark do
		if mover.Mesh then mover.Mesh.Scale = Vector3.new(side, Tune.THIN, side) end
		mover.Joint.Transform =
			laid(patch, patch.Center + patch.Normal * (Tune.LIFT + index * 0.012), index * math.pi / 6)
	end
end

-- Heat sheet `index`'s width now, its corners under the plates.
local function heatOf(patch: TPatch, index: number): number
	local wanted = patch.DarkReach * Tune.HEATS[index] * (Tune.HEAT_LEAST + (1 - Tune.HEAT_LEAST) * patch.HeatShare)
	return math.min(wanted, patch.HeatRoom * 1.4)
end

local function layHeat(patch: TPatch)
	for index, mover in patch.Heat do
		local side = heatOf(patch, index)
		if mover.Mesh then mover.Mesh.Scale = Vector3.new(side, Tune.THIN, side) end
		mover.Joint.Transform =
			laid(patch, patch.HeatAt + patch.Normal * (Tune.LIFT + 0.05 + index * 0.02), index * math.pi / 5)
	end
end

local function colorHeat(patch: TPatch, isOver: boolean)
	local since = clock - patch.StruckAt
	local heat = if since < Tune.STRUCK
		then 1
		else Tune.COLD + (1 - Tune.COLD) * math.exp(-Tune.COOLS * (since - Tune.STRUCK))
	if clock - patch.StirredAt < Tune.STIRRED then heat = math.min(heat + Tune.STIR, 1) end
	local step = if isOver then 0 else math.round(heat * STEPS)
	if step == patch.HeatStep then return end
	patch.HeatStep = step
	for index, mover in patch.Heat do
		mover.Part.Color = cooling[index][step]
	end
end

-- A patch in floor of `color` round `center`, whole yet (Grow breaks it). `templates`: plates a ring (across, thick, deep),
-- the last ring's for all past it; `dark` and `hot`: a cube under a mesh, the sheets under them. `calm` (0 to 1): how low it lies
-- (CALM). Nil over no floor.
function brokenPatch.New(
	center: Vector3,
	color: Color3,
	templates: { { BasePart } },
	dark: BasePart?,
	hot: BasePart?,
	most: number,
	calm: number?
): TPatch?
	local at, normal = brokenFloor.FloorAt(ground, center)
	if not at or #templates == 0 then return nil end
	local patch: TPatch = {
		Center = at,
		Normal = normal,
		Color = color,
		Templates = templates,
		Spots = {},
		Plates = {},
		Dark = {},
		DarkReach = 0,
		DarkNext = 0,
		DarkAt = 0,
		Heat = {},
		HeatAt = at,
		HeatRoom = 0,
		HeatShare = 0,
		StruckAt = -math.huge,
		StirredAt = -math.huge,
		HeatStep = 0,
		Waves = 0,
		EndAt = math.huge,
		Lift = 1 - (calm or 0) * (1 - Tune.CALM),
	}
	local last = #Tune.RINGS
	local index = 1
	while true do
		local later = math.max(index - last, 0)
		local ring = Tune.RINGS[math.min(index, last)]
		local out = ring.Out + later * Tune.LATER
		if out + ring.Deep * Tune.LOOSE_AT > most then break end
		local count = if later > 0 then math.round(2 * math.pi * out / Tune.LATER_WIDE) else ring.Count
		local first = random:NextNumber(0, math.pi * 2)
		for step = 1, count do
			local own = out + random:NextNumber(-Tune.OUT_JITTER, Tune.OUT_JITTER) * index
			patch.Spots[#patch.Spots + 1] = {
				Turn = first + step / count * math.pi * 2,
				Out = own,
				Ring = index,
				Use = index,
				Need = math.min(own + ring.Deep * Tune.LOOSE_AT, most),
			}
		end
		index += 1
	end
	for _, crumbs in if fxBudget.Share() >= 1 then Tune.CRUMBS else {} do
		local need = crumbs.Out + crumbs.Deep * Tune.LOOSE_AT
		if need > most then continue end
		local first = random:NextNumber(0, math.pi * 2)
		for step = 1, crumbs.Count do
			patch.Spots[#patch.Spots + 1] = {
				Turn = first + (step + random:NextNumber(-0.3, 0.3)) / crumbs.Count * math.pi * 2,
				Out = crumbs.Out,
				Ring = crumbs.Before,
				Use = crumbs.Use,
				Need = need,
			}
		end
	end
	table.sort(patch.Spots, function(a, b)
		return a.Need > b.Need
	end)
	for _ = 1, 3 do
		local mover = sheet(dark, patch.Dark)
		if mover then mover.Part.Color = color:Lerp(Color3.new(0.03, 0.02, 0.01), 1 - Tune.DARK) end
	end
	for step = 1, #Tune.HEATS do
		local mover = sheet(hot, patch.Heat)
		if mover then mover.Part.Color = cooling[step][0] end
	end
	patches[#patches + 1] = patch
	return patch
end

-- Tilted anew where it lies.
local function restOf(at: Vector3, normal: Vector3, out: Vector3, size: Vector3, lift: number): CFrame
	local tilt = lift * math.rad(between(Tune.TILT)) * (if random:NextInteger(1, Tune.INWARD) == 1 then -0.7 else 1)
	-- -Z out from the middle; what tilts it lifts that edge.
	local flat = CFrame.lookAlong(at, (out - normal * out:Dot(normal)).Unit, normal)
	local jitter = math.rad(Tune.TURN_JITTER)
	return flat
		* CFrame.new(0, between(Tune.HIGH) * lift - size.Y / 2, 0)
		* CFrame.Angles(tilt, random:NextNumber(-jitter, jitter), math.rad(random:NextNumber(-Tune.ROLL, Tune.ROLL)))
end

local function loosen(patch: TPatch, spot: TSpot, delay: number)
	local out = Vector3.new(math.cos(spot.Turn), 0, math.sin(spot.Turn))
	local at, normal, floor = brokenFloor.FloorAt(ground, patch.Center + out * spot.Out)
	-- Over a ledge there is nothing to break.
	if not at or math.abs(at.Y - patch.Center.Y) > 2 then return end
	local choice = patch.Templates[math.min(spot.Use, #patch.Templates)]
	local template = choice[random:NextInteger(1, #choice)]
	local mover = motorParts.Take(plates, template)
	if not mover then return end
	local color = if floor and not floor:IsA("Terrain") then floor.Color else patch.Color
	local shade = between(Tune.SHADE)
	mover.Part.Color = Color3.new(color.R * shade, color.G * shade, color.B * shade)
	brokenFloor.Dress(mover.Part, template, floor)
	patch.Plates[#patch.Plates + 1] = {
		Mover = mover,
		Rest = restOf(at, normal, out, mover.Size, patch.Lift),
		At = at,
		Out = spot.Out,
		LooseAt = clock + delay,
		HopAt = 0,
		HopBy = 0,
		HopSeconds = 0,
		Tip = Vector3.zero,
		IsStill = false,
		Reach = nearView.Reach(mover.Size.Magnitude * 0.5),
		Faded = 0,
	}
end

-- Broken out to `radius`: the plates the edge has reached break loose, each as the wave from `from` gets there.
function brokenPatch.Grow(patch: TPatch, radius: number, from: Vector3)
	local spots = patch.Spots
	local isGrown = false
	while #spots > 0 and spots[#spots].Need <= radius do
		local spot = table.remove(spots) :: TSpot
		local at = patch.Center + Vector3.new(math.cos(spot.Turn), 0, math.sin(spot.Turn)) * spot.Out
		loosen(patch, spot, (at - from).Magnitude / Tune.WAVE)
		isGrown = true
	end
	if not isGrown then return end
	-- The dark goes as far as whole rings do.
	local left = spots[#spots]
	local whole = if left then left.Ring - 1 else math.huge
	local reach = 0
	for index, ring in Tune.RINGS do
		if index <= whole then reach = ring.Out + ring.Deep / 2 end
	end
	if not left then reach = radius end
	if reach <= patch.DarkNext then return end
	patch.DarkNext = reach
	patch.DarkAt = clock + reach / Tune.WAVE + Tune.DARK_AFTER
end

-- Where the heat is and how much there is of it (0 to 1).
function brokenPatch.Warm(patch: TPatch, at: Vector3, share: number)
	patch.HeatAt = Vector3.new(at.X, patch.Center.Y, at.Z)
	patch.HeatShare = share
	local off = patch.HeatAt - patch.Center
	patch.HeatRoom = math.max(patch.DarkReach - math.sqrt(off.X * off.X + off.Z * off.Z) - 0.4, 0)
	layHeat(patch)
end

-- A blow at `from` by somebody at `feet`: every plate thrown up in turn, `strength` times a common pound's; past STRONG
-- they come to lie anew.
function brokenPatch.Wave(patch: TPatch, from: Vector3, strength: number, feet: Vector3)
	patch.Waves += 1
	local isStrong = strength >= Tune.STRONG
	patch.StirredAt = clock
	if isStrong then patch.StruckAt = clock end
	colorHeat(patch, false)
	for index, plate in patch.Plates do
		local offset = plate.At - from
		local away = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
		if not isStrong and away > Tune.ALWAYS and (index + patch.Waves) % 2 == 0 then continue end
		local by = math.max(between(Tune.HOP) * math.max(1 - away * Tune.HOP_LOST, 0.3), Tune.HOP_LEAST) * strength
		local dx, dz = plate.At.X - feet.X, plate.At.Z - feet.Z
		local clear = math.min(math.sqrt(dx * dx + dz * dz) / Tune.CLEAR, 1)
		by *= patch.Lift * (Tune.UNDER_FEET + (1 - Tune.UNDER_FEET) * clear)
		plate.HopAt = math.max(clock + away / Tune.WAVE, plate.LooseAt + Tune.RISE)
		plate.HopBy = by
		plate.HopSeconds = Tune.HOP_SECONDS + Tune.HOP_LONGER * (strength - 1)
		plate.Tip = random:NextUnitVector() * math.rad(Tune.TIP) * math.sqrt(strength)
		plate.IsStill = false
		if not isStrong then continue end
		local up = plate.Rest.UpVector
		plate.Rest = restOf(plate.At, patch.Normal, plate.At - patch.Center + up * 0.01, plate.Mover.Size, patch.Lift)
	end
end

function brokenPatch.End(patch: TPatch)
	if patch.EndAt == math.huge then patch.EndAt = clock end
end

local function release(patch: TPatch)
	for _, plate in patch.Plates do
		if plate.Faded > 0 then nearView.Write(plate.Mover.Part, 0) end
		motorParts.Release(plates, plate.Mover)
	end
	for _, mover in patch.Dark do
		motorParts.Release(sheets, mover)
	end
	for _, mover in patch.Heat do
		motorParts.Release(sheets, mover)
	end
end

-- Every patch gone at once (a run starting over).
function brokenPatch.ClearAll()
	for _, patch in patches do
		release(patch)
	end
	table.clear(patches)
end

local function overshoot(u: number): number
	local t = u - 1
	return 1 + (Tune.OVERSHOOT + 1) * t * t * t + Tune.OVERSHOOT * t * t
end

local function stepPlate(patch: TPatch, plate: TPlate, sunk: number, eye: Vector3)
	local toEye = plate.At - eye
	local away = toEye:Dot(toEye)
	if away < plate.Reach * plate.Reach or plate.Faded > 0 then
		plate.Faded = nearView.Fade(plate.Mover.Part, plate.Faded, math.sqrt(away), plate.Reach)
	end
	if plate.IsStill and sunk == 0 then return end
	local age = clock - plate.LooseAt
	if age < 0 then return end
	local high = -sunk * (Tune.BURIED + 0.5)
	if age < Tune.RISE then
		high -= Tune.BURIED * (1 - overshoot(age / Tune.RISE))
	end
	local frame = plate.Rest
	local hop = clock - plate.HopAt
	if hop >= 0 and hop < plate.HopSeconds then
		local u = hop / plate.HopSeconds
		local share = 4 * u * (1 - u)
		high += plate.HopBy * share
		local tip = plate.Tip * share
		frame *= CFrame.Angles(tip.X, tip.Y, tip.Z)
	elseif hop >= plate.HopSeconds and age >= Tune.RISE then
		plate.IsStill = true
	end
	plate.Mover.Joint.Transform = frame + patch.Normal * high
end

-- Every patch, once a frame: `dt` the seconds of the clock its owners are on.
function brokenPatch.Step(dt: number)
	clock += math.min(dt, Tune.STEP_MAX)
	if #patches == 0 then return end
	local eye = nearView.Eye()
	for index = #patches, 1, -1 do
		local patch = patches[index]
		local over = clock - patch.EndAt
		if over >= Tune.END_SPREAD + Tune.END_SECONDS then
			release(patch)
			patches[index] = patches[#patches]
			patches[#patches] = nil
			continue
		end
		local isOver = over > 0
		colorHeat(patch, isOver)
		if patch.DarkNext > patch.DarkReach and clock >= patch.DarkAt and not isOver then
			layDark(patch, patch.DarkNext)
		end
		local widest = math.max(patch.DarkReach, 1)
		for _, plate in patch.Plates do
			local sunk = 0
			if isOver then
				local wait = (1 - math.min(plate.Out / widest, 1)) * Tune.END_SPREAD
				local u = math.clamp((over - wait) / Tune.END_SECONDS, 0, 1)
				sunk = u * u
			end
			stepPlate(patch, plate, sunk, eye)
		end
		if not isOver then continue end
		-- The dark and the heat draw in under what still covers them.
		local left = math.clamp(1 - over / (Tune.END_SPREAD + Tune.END_SECONDS * 0.6), 0, 1)
		local side = widest * Tune.DARK_SHARE * 2 * left
		for _, mover in patch.Dark do
			if mover.Mesh then mover.Mesh.Scale = Vector3.new(side, Tune.THIN, side) end
		end
		for step, mover in patch.Heat do
			local wide = heatOf(patch, step) * left * left
			if mover.Mesh then mover.Mesh.Scale = Vector3.new(wide, Tune.THIN, wide) end
		end
	end
end

return table.freeze(brokenPatch)
