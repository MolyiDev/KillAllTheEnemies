-- The lava the crystal giant's blows leave standing in the floor: the crack his club opens, running away from him with the lava coming up
-- in it as it goes, and the well his thrown crystal lets out round itself. What is drawn hot is exactly what burns, from the frame it is
-- there to the frame it crusts over; then it goes dark, sinks and the floor is whole. Drawn alone and low enough to be walked through;
-- its look is coreLava's (Neon under a sheet of cooled skin). At rest nothing of it is written.
local Workspace = game:GetService("Workspace")
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)

local coreGiantCrack = {}

local UP = Vector3.yAxis

-- coreLava's skin (its hottest), and how wide its picture is.
coreGiantCrack.SKIN = "rbxassetid://126774548272137"
local SKIN_WIDE = 32

local Tune = table.freeze({
	-- Seconds of a frame that laying cracks takes at most, past a length of each.
	GROWS = 0.003,
	-- A crack is cut in lengths of about this, each off its line by OFF studs and TURN radians at most.
	LONG = 3.6,
	OFF = 0.35,
	TURN = 0.12,
	-- The lava's top over the floor, and how it comes up: from under it, over by SWELL and back, in RISE seconds.
	TOP = 0.2,
	DEEP = 0.9,
	SWELL = 0.7,
	RISE = 0.34,
	-- The floor's edges stood up on either side of it, leaning out.
	RIM = Vector3.new(1.7, 0.9, 3.2),
	RIM_LEAN = 0.42,
	RIM_RISE = 0.22,
	-- It crusts over in COOL seconds, in STEPS, lies dark for LIE and sinks in SINK.
	COOL = 1.1,
	STEPS = 10,
	LIE = 1.6,
	SINK = 0.9,
	-- A well is rows of this many studs, and spreads out in SPREAD seconds.
	ROW = 2,
	SPREAD = 0.7,
	WELL_RIMS = 13,
	-- A dry crack: its lengths, how far it wanders, how wide it begins, and its top over the floor's.
	SPLIT_LONG = 3.4,
	SPLIT_OFF = 1.1,
	SPLIT_WIDE = 1.7,
	SPLIT_TOP = 0.02,
	SEEN = 210,
	-- The pool over its edge: rows this wide and this deep, their top this far over the lava's own; its edge spits this often.
	FLOOD_ROW = 3,
	FLOOD_DEEP = 1.4,
	FLOOD_TOP = 0.12,
	-- From the pool's level up over its edge in this long.
	FLOOD_RISE = 0.8,
	EDGE_EVERY = 0.07,
	-- A length lies on its own floor, up or down a step; more than this from where it began is something else's top: none is laid there.
	LEVEL = 1.3,
})
-- Its depth, darker than any floor there and nothing hot in it.
local SPLIT = Color3.fromRGB(20, 17, 22)
local FRESH, HOT = Color3.fromRGB(255, 132, 24), Color3.fromRGB(255, 92, 12)
local CRUST = Color3.fromRGB(62, 52, 62)
local WHITE = Color3.new(1, 1, 1)
-- What its skin is dimmed to by then: left bright, the picture's own red joints would lie there red.
local DIM = Color3.fromRGB(58, 56, 62)

-- The top of the ground at `at`, by `reach` round it too, as long as that is no other floor: lava laid at its middle's height would lie under
-- an edge beside it (his shelf's), and what is drawn hot has to be all that burns.
local function topRound(at: Vector3, floorY: number, along: Vector3, across: Vector3): number
	local top = floorY
	for side = -1, 1, 2 do
		for ahead = -1, 1, 2 do
			local _, floor = coreGiantGround.At(at + along * ahead + across * side + UP * 2)
			if floor and floor.Y > top and floor.Y - floorY < Tune.LEVEL then top = floor.Y end
		end
	end
	return top
end

type TLength = {
	Lava: Part,
	Skin: Texture,
	Rest: CFrame,
	Rims: { { Part: Part, Rest: CFrame } },
	-- The clock it comes up at, and what was last written of it.
	At: number,
	IsOut: boolean,
	Cooled: number,
	IsStill: boolean,
}
export type THot = {
	Folder: Folder,
	Lengths: { TLength },
	EndsAt: number,
	-- How long it takes to go dark from then on.
	Cools: number,
	OnOut: ((at: Vector3, along: Vector3, index: number) -> ())?,
	Along: Vector3,
	-- Lays its next length, false once all are: the floor is looked for five times under each, and all of one in the frame it opens was 276 of a
	-- phone's ms. nil where it is whole.
	Grow: (() -> boolean)?,
	-- A well's: its middle, how wide it gets, and its rows spread as it fills.
	Well: { At: Vector3, Radius: number, From: number, Spread: number }?,
}

-- A dry crack: dark lengths that come one after the other and are never written again until they go.
type TSplit = {
	Folder: Folder,
	Parts: { { Part: Part, Rest: CFrame, At: number, IsOut: boolean } },
	EndsAt: number,
	OnOut: ((at: Vector3, along: Vector3, index: number) -> ())?,
	Along: Vector3,
}

type TFlood = {
	Folder: Folder,
	Rows: { { Part: Part, Skin: Texture, Z: number, Half: number } },
	At: Vector3,
	From: number,
	To: number,
	StartsAt: number,
	Seconds: number,
	EndsAt: number,
	OnEdge: (at: Vector3) -> (),
	TellsAt: number,
	Reach: number,
	DrainsAt: number?,
	DrainSeconds: number,
	Cooled: number,
	-- How far under its level it still lies, and from how far it came up.
	Low: number,
	Deep: number,
	-- Raised by so much, since when (coreGiantCrack.FloodTo).
	Lift: number,
	LiftAt: number,
}

local hots: { THot } = {}
local splits: { TSplit } = {}
local flooding: TFlood? = nil
local clock = 0
local random = Random.new()

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- On a Top face a Texture hangs from the part's +X +Z corner and runs toward -X and -Z (floorWarning.MapTexture). `along`: how far along its crack or well it lies, so that one skin runs over all of its lengths.
local function newLava(size: Vector3, along: number, across: number): (Part, Texture)
	local lava = newPart("Lava", size)
	lava.Material = Enum.Material.Neon
	lava.Color = FRESH
	local skin = Instance.new("Texture")
	skin.Face = Enum.NormalId.Top
	skin.Texture = coreGiantCrack.SKIN
	skin.StudsPerTileU, skin.StudsPerTileV = SKIN_WIDE, SKIN_WIDE
	skin.OffsetStudsU, skin.OffsetStudsV = across % SKIN_WIDE, along % SKIN_WIDE
	skin.Transparency = 0.15
	skin.Parent = lava
	return lava, skin
end

-- A crack from `from`, `along` for `long` studs and `wide` across, opened end to end in `seconds` and hot until `hold` seconds after.
-- `onOut` is told of each length as it opens. What it gives back is for Cool, nil where nobody sees it.
function coreGiantCrack.Open(
	from: Vector3,
	along: Vector3,
	long: number,
	wide: number,
	seconds: number,
	hold: number,
	onOut: ((at: Vector3, along: Vector3, index: number) -> ())?
): THot?
	if not creatureFx.IsNear(from, Tune.SEEN) then return nil end
	local folder = Instance.new("Folder")
	folder.Name = "CoreGiantCrack"
	local count = math.max(math.round(long / Tune.LONG), 1)
	local each = long / count
	local across = along:Cross(UP)
	local lengths = {}
	local turn = 0
	local skinAt = random:NextInteger(0, SKIN_WIDE)
	local level: number? = nil
	-- A rock across its end, the lava standing behind it.
	local function newRim(size: Vector3, color: Color3): Part
		local rim = newPart("Rim", size)
		rim.Material, rim.MaterialVariant = Enum.Material.Plastic, "Studs"
		rim.Color = color:Lerp(coreGiantLayers.ROCK.Deep, random:NextNumber(0.25, 0.6))
		rim.CFrame = CFrame.new(0, -400, 0)
		rim.Parent = folder
		return rim
	end
	local function cap(length: TLength, side: number, color: Color3)
		for half = -1, 1, 2 do
			local size = Vector3.new(wide * random:NextNumber(0.5, 0.62), 0.95, 1.7)
			table.insert(length.Rims, {
				Part = newRim(size, color),
				Rest = length.Rest
					* CFrame.new(half * wide * 0.27, Tune.DEEP / 2 - 0.1, side * (each / 2 + 0.5))
					* CFrame.Angles(side * -0.4, half * random:NextNumber(0.05, 0.3), 0),
			})
		end
	end
	local before: TLength?, beforeColor = nil, Color3.new()
	local opensAt = clock
	local function lay(index: number)
		local far = (index - 0.5) * each
		local color, floor = coreGiantGround.At(from + along * far + UP * 2)
		-- Over a drop there is nothing to crack.
		level = level or (if floor then floor.Y else nil)
		if not floor or not level or math.abs(floor.Y - level) > Tune.LEVEL then
			if before then cap(before, -1, beforeColor) end
			before = nil
			return
		end
		-- One way, then the other: a crack, not a road.
		local top = topRound(floor, floor.Y, along * each * 0.45, across * wide * 0.45)
		floor = Vector3.new(floor.X, top, floor.Z)
		turn = (if index % 2 == 0 then 1 else -1) * random:NextNumber(0.4, 1) * Tune.TURN
		local rest = CFrame.lookAlong(floor + across * random:NextNumber(-1, 1) * Tune.OFF, along)
			* CFrame.Angles(0, turn, 0)
		local lava, skin = newLava(Vector3.new(wide, Tune.DEEP, each + 0.7), skinAt + index * each, skinAt)
		local rims = {}
		for side = -1, 1, 2 do
			local size = Tune.RIM
				* Vector3.new(
					random:NextNumber(0.8, 1.2),
					random:NextNumber(0.8, 1.1),
					each / Tune.RIM.Z * random:NextNumber(0.72, 1)
				)
			table.insert(rims, {
				Part = newRim(size, color),
				Rest = rest
					* CFrame.new(side * (wide / 2 + size.X * 0.36), 0.12, random:NextNumber(-0.3, 0.3))
					* CFrame.Angles(0, 0, side * Tune.RIM_LEAN * random:NextNumber(0.6, 1.1)),
			})
		end
		lava.CFrame = CFrame.new(0, -400, 0)
		lava.Parent = folder
		local length = {
			Lava = lava,
			Skin = skin,
			Rest = rest * CFrame.new(0, Tune.TOP - Tune.DEEP / 2 - (index % 2) * 0.02, 0),
			Rims = rims,
			At = opensAt + seconds * far / long,
			IsOut = false,
			Cooled = 0,
			IsStill = false,
		}
		table.insert(lengths, length)
		if not before then cap(length, 1, color) end
		before, beforeColor = length, color
	end
	local laid = 0
	local function grow(): boolean
		laid += 1
		if laid <= count then lay(laid) end
		if laid < count then return true end
		if before then cap(before, -1, beforeColor) end
		return false
	end
	folder.Parent = Workspace
	local hot: THot = {
		Folder = folder,
		Lengths = lengths,
		EndsAt = clock + seconds + hold,
		Cools = Tune.COOL,
		OnOut = onOut,
		Along = along,
		Grow = grow,
	}
	table.insert(hots, hot)
	return hot
end

-- A blow that leaves no lava: the floor split along the same line, dark to the bottom, gone again in `hold`. Under a crack that Open lays over it, it is
-- not seen. `onOut` is told of each length as it opens.
function coreGiantCrack.Split(
	from: Vector3,
	along: Vector3,
	long: number,
	seconds: number,
	hold: number,
	onOut: ((at: Vector3, along: Vector3, index: number) -> ())?
)
	if not creatureFx.IsNear(from, Tune.SEEN) then return end
	local folder = Instance.new("Folder")
	folder.Name = "CoreGiantSplit"
	local count = math.max(math.round(long / Tune.SPLIT_LONG), 1)
	local each = long / count
	local across = along:Cross(UP)
	local parts, off = {}, random:NextNumber(-1, 1) * Tune.SPLIT_OFF
	for index = 1, count do
		-- From side to side, each length begun where the last one ended, thinner toward its end.
		local now = (if index % 2 == 0 then 1 else -1) * Tune.SPLIT_OFF * random:NextNumber(0.3, 1)
		local start = from + along * (index - 1) * each + across * off
		local finish = from + along * index * each + across * now
		off = now
		local _, floor = coreGiantGround.At(start:Lerp(finish, 0.5) + UP * 2)
		if not floor then continue end
		local wide = Tune.SPLIT_WIDE * (1 - 0.55 * (index - 1) / count) * random:NextNumber(0.8, 1.2)
		local part = newPart("Split", Vector3.new(wide, 0.1, (finish - start).Magnitude + wide * 0.4))
		part.Material = Enum.Material.SmoothPlastic
		part.Color = SPLIT
		part.CFrame = CFrame.new(0, -400, 0)
		part.Parent = folder
		local rest = CFrame.lookAlong(
			Vector3.new(
				(start.X + finish.X) / 2,
				floor.Y + Tune.SPLIT_TOP - (index % 2) * 0.01,
				(start.Z + finish.Z) / 2
			),
			(finish - start) * Vector3.new(1, 0, 1)
		)
		table.insert(parts, { Part = part, Rest = rest, At = clock + seconds * (index - 1) / count, IsOut = false })
	end
	folder.Parent = Workspace
	table.insert(
		splits,
		{ Folder = folder, Parts = parts, EndsAt = clock + seconds + hold, OnOut = onOut, Along = along }
	)
end

-- `hot` (Open's, Well's) goes dark now, in `seconds`: the server has taken it away before its time. What of it is not out yet never comes.
function coreGiantCrack.Cool(hot: THot?, seconds: number)
	if not hot or hot.EndsAt <= clock then return end
	hot.EndsAt, hot.Cools = clock, math.max(seconds, 0.05)
	hot.Grow = nil
	for _, length in hot.Lengths do
		if not length.IsOut then length.At = math.huge end
	end
end

-- Lava let out round `at`, `radius` wide, spreading, hot until `hold` seconds after. What it gives back is for Cool.
function coreGiantCrack.Well(at: Vector3, radius: number, hold: number): THot?
	if not creatureFx.IsNear(at, Tune.SEEN) then return nil end
	local folder = Instance.new("Folder")
	folder.Name = "CoreGiantWell"
	local lengths = {}
	local rows = math.floor(radius / Tune.ROW)
	for row = -rows, rows - 1 do
		local z = (row + 0.5) * Tune.ROW
		local half = math.floor(math.sqrt(math.max(radius * radius - z * z, 0)))
		if half < 1 then continue end
		local top = at.Y
		for x = -half + 1, half - 1, 2 do
			local _, floor = coreGiantGround.At(at + Vector3.new(x, 2, z))
			if floor and floor.Y > top and floor.Y - at.Y < Tune.LEVEL then top = floor.Y end
		end
		local lava, skin = newLava(Vector3.new(half * 2, Tune.DEEP, Tune.ROW), -row * Tune.ROW, -half)
		lava.CFrame = CFrame.new(0, -400, 0)
		lava.Parent = folder
		table.insert(lengths, {
			Lava = lava,
			Skin = skin,
			Rest = CFrame.new(at.X, top + Tune.TOP - Tune.DEEP / 2, at.Z + z),
			Rims = {},
			At = clock + math.abs(z) / radius * Tune.SPREAD * 0.7,
			IsOut = false,
			Cooled = 0,
			IsStill = false,
		})
	end
	-- The floor broken up round it, each stone coming up with the row it stands by.
	local color = coreGiantGround.At(at + UP * 2)
	for index = 1, Tune.WELL_RIMS do
		local turn = (index + random:NextNumber(-0.25, 0.25)) / Tune.WELL_RIMS * 2 * math.pi
		local out = Vector3.new(math.sin(turn), 0, math.cos(turn))
		local edge = at + out * (radius - 0.2)
		local _, floor = coreGiantGround.At(edge + UP * 2)
		if not floor or math.abs(floor.Y - at.Y) > Tune.LEVEL then continue end
		local rim = newPart("Rim", Vector3.new(random:NextNumber(2.4, 4.2), random:NextNumber(0.8, 1.1), 1.7))
		rim.Material, rim.MaterialVariant = Enum.Material.Plastic, "Studs"
		rim.Color = color:Lerp(coreGiantLayers.ROCK.Deep, random:NextNumber(0.25, 0.6))
		rim.CFrame = CFrame.new(0, -400, 0)
		rim.Parent = folder
		local row = lengths[math.clamp(math.floor(out.Z * radius / Tune.ROW) + #lengths // 2 + 1, 1, #lengths)]
		table.insert(row.Rims, {
			Part = rim,
			Rest = CFrame.lookAlong(floor + UP * 0.12, -out)
				* CFrame.Angles(random:NextNumber(0.25, 0.5), random:NextNumber(-0.2, 0.2), 0),
		})
	end
	folder.Parent = Workspace
	local hot: THot = {
		Folder = folder,
		Lengths = lengths,
		EndsAt = clock + hold,
		Cools = Tune.COOL,
		Along = Vector3.zAxis,
		Well = { At = at, Radius = radius, From = clock, Spread = 0 },
	}
	table.insert(hots, hot)
	return hot
end

-- ============================== The pool over its edge ==============================

local function rowFrame(flood: TFlood, z: number): CFrame
	return CFrame.new(flood.At + Vector3.new(0, Tune.FLOOD_TOP - Tune.FLOOD_DEEP / 2 - flood.Low, z))
end

-- `low` under its level: written in steps nobody sees.
local function lowerFlood(flood: TFlood, low: number)
	low = math.ceil(low * 50) / 50
	if low == flood.Low then return end
	flood.Low = low
	for _, row in flood.Rows do
		if row.Half > 0 then row.Part.CFrame = rowFrame(flood, row.Z) end
	end
end

local function layFlood(flood: TFlood, reach: number)
	for _, row in flood.Rows do
		local z = row.Z
		local half = math.floor(math.sqrt(math.max(reach * reach - z * z, 0)))
		if half == row.Half then continue end
		if row.Half == 0 then row.Part.CFrame = rowFrame(flood, z) end
		row.Half = half
		if half == 0 then
			row.Part.CFrame = CFrame.new(0, -400, 0)
			continue
		end
		row.Part.Size = Vector3.new(half * 2, Tune.FLOOD_DEEP, Tune.FLOOD_ROW)
		row.Skin.OffsetStudsU = -half % SKIN_WIDE
	end
end

-- His pool rises over its edge (`at`, its middle, at the edge's height; its lava stood `deep` under that), from `from` studs out to `to` in `seconds`, stays for `hold` and crusts over: a sheet on one level, so
-- what stands higher than it stays dry. `onEdge` is told a place on its edge now and then as it creeps.
function coreGiantCrack.Flood(
	at: Vector3,
	deep: number,
	from: number,
	to: number,
	seconds: number,
	hold: number,
	onEdge: (at: Vector3) -> ()
)
	coreGiantCrack.Drain(0)
	local folder = Instance.new("Folder")
	folder.Name = "CoreGiantFlood"
	local rows = {}
	local most = math.ceil(to / Tune.FLOOD_ROW)
	for index = -most, most - 1 do
		local z = (index + 0.5) * Tune.FLOOD_ROW
		local part, skin = newLava(Vector3.new(2, Tune.FLOOD_DEEP, Tune.FLOOD_ROW), -index * Tune.FLOOD_ROW, 0)
		part.Color = HOT
		part.CFrame = CFrame.new(0, -400, 0)
		part.Parent = folder
		table.insert(rows, { Part = part, Skin = skin, Z = z, Half = 0 })
	end
	folder.Parent = Workspace
	local flood: TFlood = {
		Folder = folder,
		Rows = rows,
		At = at,
		From = from,
		To = to,
		StartsAt = clock,
		Seconds = seconds,
		EndsAt = clock + seconds + hold,
		OnEdge = onEdge,
		TellsAt = clock,
		Reach = from,
		DrainsAt = nil,
		DrainSeconds = 1,
		Cooled = 0,
		Low = deep,
		Deep = deep,
		Lift = 0,
		LiftAt = 0,
	}
	flooding = flood
	layFlood(flood, from)
end

-- It goes only as far as `to`, in the time it had, and lies `lift` higher than it began: over the platforms round him, not under.
function coreGiantCrack.FloodTo(to: number, lift: number)
	local flood = flooding
	if not flood then return end
	flood.To = math.max(to, flood.Reach)
	flood.Lift, flood.LiftAt = lift, clock
end

-- It runs back into the pool in `seconds` (0: gone now).
function coreGiantCrack.Drain(seconds: number)
	local flood = flooding
	if not flood then return end
	if seconds <= 0 then
		flood.Folder:Destroy()
		flooding = nil
		return
	end
	if flood.DrainsAt then return end
	flood.DrainsAt, flood.DrainSeconds = clock, seconds
end

local function stepFlood()
	local flood = flooding
	if not flood then return end
	local drainsAt = flood.DrainsAt
	if drainsAt then
		local u = (clock - drainsAt) / flood.DrainSeconds
		if u >= 1 then
			coreGiantCrack.Drain(0)
			return
		end
		layFlood(flood, flood.Reach + (flood.From - flood.Reach) * u * u)
		lowerFlood(flood, (flood.Deep + flood.Lift) * u ^ 4 - flood.Lift)
		return
	end
	local over = clock - flood.EndsAt
	if over > 0 then
		local cooled = math.min(math.floor(over / Tune.COOL * Tune.STEPS), Tune.STEPS)
		if cooled ~= flood.Cooled then
			flood.Cooled = cooled
			for _, row in flood.Rows do
				row.Part.Color = HOT:Lerp(CRUST, (cooled / Tune.STEPS) ^ 0.7)
				row.Skin.Color3 = WHITE:Lerp(DIM, (cooled / Tune.STEPS) ^ 0.6)
				if cooled == Tune.STEPS then row.Part.Material = Enum.Material.Plastic end
			end
		end
		if over > Tune.COOL + Tune.LIE then coreGiantCrack.Drain(Tune.SINK) end
		return
	end
	local risen = math.min((clock - flood.StartsAt) / Tune.FLOOD_RISE, 1)
	local lifted = math.clamp((clock - flood.LiftAt) / Tune.FLOOD_RISE, 0, 1)
	lowerFlood(flood, flood.Deep * (1 - risen) ^ 2 - flood.Lift * (1 - (1 - lifted) ^ 2))
	local u = math.min((clock - flood.StartsAt) / flood.Seconds, 1)
	-- In half studs: a row is written when it has grown by a stud, never every frame.
	local reach = math.floor((flood.From + (flood.To - flood.From) * u) * 2) / 2
	if reach ~= flood.Reach then
		flood.Reach = reach
		layFlood(flood, reach)
	end
	if u < 1 and clock >= flood.TellsAt then
		flood.TellsAt = clock + Tune.EDGE_EVERY
		local turn = random:NextNumber(0, 2 * math.pi)
		flood.OnEdge(flood.At + Vector3.new(math.cos(turn) * reach, Tune.FLOOD_TOP, math.sin(turn) * reach))
	end
end

local function backOut(u: number): number
	local t = u - 1
	return 1 + 2.7 * t * t * t + 1.7 * t * t
end

local function stepLength(hot: THot, length: TLength, index: number)
	local age = clock - length.At
	if age < 0 then return end
	if not length.IsOut then
		length.IsOut = true
		if hot.OnOut then hot.OnOut(length.Rest.Position + UP * Tune.DEEP / 2, hot.Along, index) end
	end
	local left = hot.EndsAt - clock
	-- Cooling: the skin closes and its light goes, together.
	if left < 0 then
		local cooled = math.min(math.floor(-left / hot.Cools * Tune.STEPS), Tune.STEPS)
		if cooled ~= length.Cooled then
			length.Cooled = cooled
			local u = cooled / Tune.STEPS
			length.Lava.Color = HOT:Lerp(CRUST, u ^ 0.7)
			length.Skin.Color3 = WHITE:Lerp(DIM, u ^ 0.6)
			if cooled == Tune.STEPS then length.Lava.Material = Enum.Material.Plastic end
		end
		local sink = math.clamp((-left - hot.Cools - Tune.LIE) / Tune.SINK, 0, 1)
		if sink > 0 then
			local down = UP * (sink * sink * 1.7)
			length.Lava.CFrame = length.Rest - down
			for _, rim in length.Rims do
				rim.Part.CFrame = rim.Rest - down
			end
		end
		return
	end
	if length.IsStill then return end
	local u = math.min(age / Tune.RISE, 1)
	length.Lava.CFrame = length.Rest + UP * (Tune.SWELL * math.sin(math.pi * u) - Tune.DEEP * (1 - u) ^ 3)
	length.Lava.Color = FRESH:Lerp(HOT, u)
	local out = math.min(age / Tune.RIM_RISE, 1)
	for _, rim in length.Rims do
		rim.Part.CFrame = rim.Rest - UP * (1.8 * (1 - backOut(out)))
	end
	length.IsStill = u >= 1 and out >= 1
end

-- A length of every crack still to be laid, and more of them while there is time for it in this frame.
local function growHots()
	local started = os.clock()
	local isMore = true
	while isMore do
		isMore = false
		for _, hot in hots do
			local grow = hot.Grow
			if not grow then continue end
			if grow() then
				isMore = true
			else
				hot.Grow = nil
			end
		end
		if os.clock() - started > Tune.GROWS then return end
	end
end

-- Once a frame, `dt` of the enemies' time.
function coreGiantCrack.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	stepFlood()
	for at = #splits, 1, -1 do
		local split = splits[at]
		local over = clock - split.EndsAt
		for index, one in split.Parts do
			if not one.IsOut and clock >= one.At then
				one.IsOut = true
				one.Part.CFrame = one.Rest
				if split.OnOut then split.OnOut(one.Rest.Position, split.Along, index) end
			elseif over > 0 then
				one.Part.CFrame = one.Rest - UP * over * 0.3
			end
		end
		if over > 0.5 then
			split.Folder:Destroy()
			table.remove(splits, at)
		end
	end
	growHots()
	for at = #hots, 1, -1 do
		local hot = hots[at]
		for index, length in hot.Lengths do
			stepLength(hot, length, index)
		end
		if clock > hot.EndsAt + hot.Cools + Tune.LIE + Tune.SINK then
			hot.Folder:Destroy()
			table.remove(hots, at)
		end
	end
end

function coreGiantCrack.Clear()
	coreGiantCrack.Drain(0)
	for _, hot in hots do
		hot.Folder:Destroy()
	end
	table.clear(hots)
	for _, split in splits do
		split.Folder:Destroy()
	end
	table.clear(splits)
end

return coreGiantCrack
