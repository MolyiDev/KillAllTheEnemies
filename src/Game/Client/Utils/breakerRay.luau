-- The breaker's ray (Rescue Bravo): the note its fork rings, crossing to a crystal, as the Laser Cannon's and Doomsday's
-- rays are drawn (VFX.md 55, 67): a soft band of light, a dark edge, blue paint, a white-hot heart and two rows of pixels
-- racing down it, fed by lightning off the prongs' tips, bolts jumping off it, the sand under it lit; and where it lands the
-- crystal cracks: branches of light creep over it as they are driven (Crack). Its frames and what burns where it lands are
-- breakerBlast's. It is held on, wider with each strike (breakerShow's Power), so all of it hangs on one number and a
-- clock. Before the first strike a hairline shows where it will land (Aim). Its owner keeps and steps it. Nothing of it is
-- a warning: it hurts nobody.
local Workspace = game:GetService("Workspace")
local siegeFx = require(script.Parent.siegeFx)
local keptPictures = require(script.Parent.Parent.Parent.GlobalClient.Utils.keptPictures)

local breakerRay = {}

local ICE = Color3.fromRGB(70, 176, 255)
local PALE = Color3.fromRGB(176, 228, 255)
local PAINT = Color3.fromRGB(34, 132, 255)
local DEEP = Color3.fromRGB(18, 82, 214)
local DARK = Color3.fromRGB(14, 32, 112)
local WHITE = Color3.new(1, 1, 1)
breakerRay.ICE, breakerRay.PALE = ICE, PALE
local HIDDEN = CFrame.new(0, -900, 0)
-- The house's pixel (Assets/effects/pistol), and the floor glow's strip (Assets/effects/rays/sprites/glowstrip.png).
local PIXEL = "rbxassetid://89149759592651"
breakerRay.STRIP = "rbxassetid://90037803065716"
-- The whole ray in one picture, and its glow (Assets/effects/breaker/sprites): one Beam a layer. Built of several end to end
-- its joints showed, each piece turning to the camera by itself (the user's, 2026-12-24).
breakerRay.WHOLE = "rbxassetid://124898037069702"
breakerRay.GLOW = "rbxassetid://87376476369842"
-- The Lightning Staff's short bolts (Assets/effects/lightning/images.json).
breakerRay.BOLTS = {
	"rbxassetid://87744984816405",
	"rbxassetid://84919060183935",
	"rbxassetid://78405731211182",
}

local Tune = table.freeze({
	-- It leaves the fork at ROOT of its width and opens to all of it over NECK of its length, so it comes out from between the
	-- prongs and never over them: that outline and its rounded end are its picture's (make_sprites.py: change both), and
	-- what rides it asks openAt. It ends OVER studs inside what it lands on, LANDS times its
	-- width there.
	ROOT = 0.26,
	NECK = 0.4,
	OVER = 1.4,
	LANDS = 1.17,
	-- Its layers' widths, times its power's (studs): the glow, the dark edge, the paint, its heart, and the two rows of
	-- pixels, the wide one out past its edge; how fast each row races (studs a second).
	GLOW = 3.4,
	EDGE = 1.24,
	BODY = 1,
	STREAM = 1.3,
	MOTES = 0.6,
	STREAM_SPEED = 110,
	MOTES_SPEED = 170,
	HEART = 0.3,
	-- Ribbons on one pair of ends draw in no order: each stands this far toward the eye.
	EDGE_LIFT = -0.35,
	STREAM_LIFT = 0.9,
	MOTES_LIFT = 1.1,
	HEART_LIFT = 0.7,
	-- Struck, its heart is this much of the ray for a moment, gone at FLASH_RATE.
	FLASH = 0.95,
	FLASH_RATE = 8,
	-- The hum: its width beats HUM_DEEP of itself, HUM_RATE times a second.
	HUM_DEEP = 0.07,
	HUM_RATE = 17,
	-- The pixels shed off it, round it at BRAID times its width (BRAID_LEAST studs at least; as its neck is, narrower), TURNS
	-- round it in all and turning at TURN_RATE.
	TURNS = 0.8,
	TURN_RATE = 5,
	BRAID = 0.62,
	BRAID_LEAST = 0.55,
	-- So many a side, running at PIXEL_SPEED studs a second, out to PIXEL_OUT more of the braid.
	PIXELS = 9,
	PIXEL_SPEED = 52,
	PIXEL_OUT = 0.9,
	PIXEL_SIZE = NumberRange.new(0.25, 0.62),
	-- Bolts jumping off it, from ARCS_FROM studs of width on: as long as ARC_LONG times its width, held ARC_HOLD.
	ARCS = 5,
	ARCS_FROM = 1.8,
	ARC_LONG = NumberRange.new(1.4, 3),
	ARC_HOLD = NumberRange.new(0.04, 0.1),
	-- The hairline: this wide as it comes on and as it is cut.
	AIM = NumberRange.new(0.07, 0.2),
	-- The floor lit under it, this many times its width.
	FLOOR = 4,
	FLOOR_LIFT = 0.12,
	-- The light where it lands.
	LIGHT = 0.35,
	LIGHT_RANGE = 26,
	-- The cracks: branches out of where it lands, each so many steps of about STEP studs, a pixel WIDE across.
	BRANCHES = 8,
	STEPS = 7,
	STEP = 1.35,
	WIDE = 0.34,
	-- Chips off where it lands, this often at full power.
	CHIP_EVERY = 0.07,
})

type TPair = { A: Attachment, B: Attachment }
-- One of its ribbons, on ends of its own: how far toward the eye it stands, how wide it is where it lands. A row of pixels
-- starts half way up the neck, as wide as that is there.
type TRibbon = { Beam: Beam, Ends: TPair, Lift: number, Width: number, IsRow: boolean }

export type TRay = {
	Folder: Folder,
	Ribbons: { TRibbon },
	Heart: TRibbon,
	Aim: Beam,
	Floor: Beam,
	FloorEnds: TPair,
	Light: PointLight,
	Stream: Beam,
	Motes: Beam,
	-- The width its rows' tiles were last cut for.
	Tiled: number,
	Feeds: { { Ends: TPair, Beam: Beam, NextAt: number } },
	Pixels: { Part },
	-- The size last written of each pixel.
	PixelSizes: { number },
	Arcs: { { Ends: TPair, Beam: Beam, NextAt: number } },
	Clock: number,
	Length: number,
	NextChipAt: number,
	Flash: number,
	-- How far it has been let go of (0 to 1): its bands go first, its heart last.
	Gone: number,
	AimShown: number,
	IsOn: boolean,
	Parts: { BasePart },
	Frames: { CFrame },
}

local random = Random.new()

local function newPart(name: string, parent: Instance, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	part.Parent = parent
	return part
end

local function newBeam(name: string, parent: Instance, ends: TPair, color: Color3, emission: number): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = ends.A, ends.B
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission = emission
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(0)
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

-- A ray of the breaker's, off.
function breakerRay.New(parent: Instance): TRay
	local folder = Instance.new("Folder")
	folder.Name = "BreakerRay"
	folder.Parent = parent
	local holder = newPart("Ends", folder, WHITE)
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.identity
	local function pair(name: string): TPair
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = `{name}A`, `{name}B`
		a.Parent, b.Parent = holder, holder
		return { A = a, B = b }
	end
	local function newRibbon(name: string, width: number, lift: number, color: Color3, emission: number): TRibbon
		local ends = pair(name)
		return {
			Beam = newBeam(name, folder, ends, color, emission),
			Ends = ends,
			Lift = lift,
			Width = width,
			IsRow = false,
		}
	end
	-- One with the ray's outline, `rootColor` at the fork.
	local function newLayer(
		name: string,
		width: number,
		lift: number,
		rootColor: Color3,
		color: Color3,
		emission: number,
		order: number
	): TRibbon
		local layer = newRibbon(name, width, lift, color, emission)
		local beam = layer.Beam
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rootColor),
			ColorSequenceKeypoint.new(Tune.NECK, color),
			ColorSequenceKeypoint.new(1, color),
		})
		beam.Texture = breakerRay.WHOLE
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		-- Still: a Beam runs its picture down itself unless it is told not to, and this one has a beginning and an end.
		beam.TextureSpeed = 0
		beam.Segments = 10
		beam.ZOffset = order
		return layer
	end
	local glow = newLayer("Glow", Tune.GLOW, 0, PAINT, ICE, 1, -0.6)
	glow.Beam.Texture = breakerRay.GLOW
	glow.Beam.Transparency = NumberSequence.new(0.4)
	local edge = newLayer("Edge", Tune.EDGE, Tune.EDGE_LIFT, DARK, DARK, 0, -0.3)
	edge.Beam.Transparency = NumberSequence.new(0.08)
	local body = newLayer("Body", Tune.BODY, 0, DEEP, PAINT, 0, 0)
	local heart = newLayer("Heart", Tune.HEART, Tune.HEART_LIFT, PALE, WHITE, 1, 0.5)
	heart.Beam.Brightness = 1.6
	local function newRow(name: string, width: number, lift: number, color: ColorSequence, clear: number): TRibbon
		local row = newRibbon(name, width, lift, WHITE, 1)
		row.IsRow = true
		local beam = row.Beam
		beam.Color = color
		beam.Texture = PIXEL
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.22, clear),
			NumberSequenceKeypoint.new(1, clear),
		})
		beam.Brightness = 1.7
		beam.ZOffset = lift
		return row
	end
	local stream = newRow("Stream", Tune.STREAM, Tune.STREAM_LIFT, ColorSequence.new(PALE, ICE), 0.2)
	local motes = newRow("Motes", Tune.MOTES, Tune.MOTES_LIFT, ColorSequence.new(WHITE, PALE), 0.3)
	local light = Instance.new("PointLight")
	light.Color = ICE
	light.Range = Tune.LIGHT_RANGE
	light.Shadows = false
	light.Enabled = false
	light.Parent = body.Ends.B
	local aim = newBeam("Aim", folder, heart.Ends, PALE, 1)
	aim.Brightness = 1.6
	aim.ZOffset = 0.5
	local floorEnds = pair("Floor")
	local floor = newBeam("Floor", folder, floorEnds, PAINT, 1)
	floor.FaceCamera = false
	floor.Texture = breakerRay.STRIP
	floor.TextureMode = Enum.TextureMode.Stretch
	floor.TextureLength = 1
	floor.TextureSpeed = 0
	floor.Transparency = NumberSequence.new(0.55)

	local ray: TRay = {
		Folder = folder,
		Ribbons = { glow, edge, body, stream, motes, heart },
		Heart = heart,
		Aim = aim,
		Floor = floor,
		FloorEnds = floorEnds,
		Light = light,
		Stream = stream.Beam,
		Motes = motes.Beam,
		Tiled = 0,
		Feeds = {},
		Pixels = {},
		PixelSizes = {},
		Arcs = {},
		Clock = 0,
		Length = 0,
		NextChipAt = 0,
		Flash = 0,
		Gone = 0,
		AimShown = 0,
		IsOn = false,
		Parts = {},
		Frames = {},
	}
	-- Lightning off each prong's tip into its mouth.
	for index = 1, 2 do
		local at = pair("Feed")
		local beam = newBeam("Feed", folder, at, PALE, 1)
		beam.Texture = breakerRay.BOLTS[index]
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.Segments = 5
		beam.Brightness = 2.4
		beam.ZOffset = 1
		ray.Feeds[index] = { Ends = at, Beam = beam, NextAt = 0 }
	end
	for index = 1, Tune.PIXELS * 2 do
		ray.Pixels[index] =
			newPart("Pixel", folder, if index % 3 == 0 then WHITE elseif index % 3 == 1 then PALE else ICE)
	end
	for index = 1, Tune.ARCS do
		local at = pair("Arc")
		local beam = newBeam("Arc", folder, at, PALE, 1)
		beam.Texture = breakerRay.BOLTS[index % #breakerRay.BOLTS + 1]
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.Segments = 5
		beam.Brightness = 2.2
		beam.ZOffset = 0.9
		ray.Arcs[index] = { Ends = at, Beam = beam, NextAt = 0 }
	end
	-- Its pictures are the ray itself: ready before its first strike.
	task.spawn(
		keptPictures.Keep,
		{ breakerRay.WHOLE, breakerRay.GLOW, breakerRay.STRIP, table.unpack(breakerRay.BOLTS) }
	)
	return ray
end

local function setOn(ray: TRay, isOn: boolean)
	if ray.IsOn == isOn then return end
	ray.IsOn = isOn
	for _, ribbon in ray.Ribbons do
		ribbon.Beam.Enabled = isOn
	end
	for _, feed in ray.Feeds do
		feed.Beam.Enabled = isOn
	end
	for _, arc in ray.Arcs do
		arc.Beam.Enabled = false
	end
	ray.Floor.Enabled = isOn
	ray.Light.Enabled = isOn
	if isOn then return end
	for _, pixel in ray.Pixels do
		pixel.CFrame = HIDDEN
	end
end

-- Its hammer landed: white from edge to edge for a moment.
function breakerRay.Strike(ray: TRay)
	ray.Flash = 1
	ray.Gone = 0
end

-- It has been let go of, `share` (0 to 1) of the way to nothing.
function breakerRay.LetGo(ray: TRay, share: number)
	ray.Gone = share
end

-- How wide it is at `share` of the way down it, of its whole width (its picture's outline).
local function openAt(share: number): number
	return 1 - (1 - Tune.ROOT) * (1 - math.min(share / Tune.NECK, 1)) ^ 2
end

-- The hairline to where it will land, `share` (0: off, to 1) of the way to the strike; drawn by Step.
function breakerRay.Aim(ray: TRay, share: number)
	if share == ray.AimShown then return end
	ray.AimShown = share
	ray.Aim.Enabled = share > 0
	local wide = Tune.AIM.Min + (Tune.AIM.Max - Tune.AIM.Min) * share
	ray.Aim.Width0, ray.Aim.Width1 = wide, wide
end

-- Where a pixel shed off it is at `share` of the way down the ray, in the ray's frame: out of its mouth and round it.
local function shedAt(ray: TRay, share: number, begin: number, braid: number): Vector3
	local out = braid * openAt(share)
	-- It ends on the crystal in the ray's middle.
	out *= math.min((1 - share) * 6, 1)
	local angle = begin + share * Tune.TURNS * 2 * math.pi - ray.Clock * Tune.TURN_RATE
	return Vector3.new(math.cos(angle) * out, math.sin(angle) * out, -share * ray.Length)
end

-- Its rows' tiles cut square for `width`, on a change alone: a tile about as long as its ribbon is wide draws square pixels.
local function tileRows(ray: TRay, width: number)
	local cut = math.max(math.round(width * 2) / 2, 0.5)
	if cut == ray.Tiled then return end
	ray.Tiled = cut
	local stream, motes = cut * Tune.STREAM * 0.92, math.max(cut * Tune.MOTES * 0.92, 0.5)
	ray.Stream.TextureLength, ray.Stream.TextureSpeed = stream, Tune.STREAM_SPEED / stream
	ray.Motes.TextureLength, ray.Motes.TextureSpeed = motes, Tune.MOTES_SPEED / motes
end

-- The bolts jumping off it, each a place of its own down it, drawn again as its hold runs out.
local function stepArcs(ray: TRay, frame: CFrame, width: number)
	local isOn = width >= Tune.ARCS_FROM
	for _, arc in ray.Arcs do
		if not isOn then
			if arc.Beam.Enabled then arc.Beam.Enabled = false end
			continue
		end
		if ray.Clock < arc.NextAt then continue end
		arc.NextAt = ray.Clock + random:NextNumber(Tune.ARC_HOLD.Min, Tune.ARC_HOLD.Max)
		arc.Beam.Enabled = random:NextNumber() < 0.75
		local at = random:NextNumber(0.3, 0.8) * ray.Length
		local long = width * random:NextNumber(Tune.ARC_LONG.Min, Tune.ARC_LONG.Max)
		local angle = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(angle), math.sin(angle), 0)
		arc.Ends.A.WorldPosition = frame * (way * width * 0.4 - Vector3.zAxis * at)
		arc.Ends.B.WorldPosition = frame * (way * (width * 0.5 + long * 0.55) - Vector3.zAxis * (at + long))
		arc.Beam.CurveSize0 = random:NextNumber(-1, 1) * width * 0.4
		arc.Beam.CurveSize1 = random:NextNumber(-1, 1) * width * 0.4
		local wide = 0.7 + 0.28 * width
		arc.Beam.Width0, arc.Beam.Width1 = wide, wide
	end
end

-- One frame of it: from between the prongs' tips at `from` (`spread` studs either side of it along `across`) to `to`, over
-- a floor at `floorY`, `power` wide in studs (0: off), `dt` the seconds the match moved.
function breakerRay.Step(
	ray: TRay,
	from: Vector3,
	across: Vector3,
	spread: number,
	to: Vector3,
	floorY: number,
	power: number,
	dt: number
)
	ray.Clock += dt
	local offset = to - from
	ray.Length = offset.Magnitude
	if ray.Length < 1 then return end
	local frame = CFrame.lookAt(from, to, Vector3.yAxis)
	setOn(ray, power > 0.05)
	ray.Flash *= math.exp(-Tune.FLASH_RATE * dt)
	local hum = 1
		+ Tune.HUM_DEEP * math.sin(ray.Clock * Tune.HUM_RATE * 2 * math.pi) * (0.6 + 0.4 * random:NextNumber())
	local width = power * hum
	local parts, frames = ray.Parts, ray.Frames
	table.clear(parts)
	table.clear(frames)
	local count = 0
	if not ray.IsOn and ray.AimShown <= 0 then return end

	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else from
	local far = to + offset.Unit * Tune.OVER
	local halfway = Tune.NECK / 2
	local toEyeB = (eye - far).Unit
	for _, ribbon in ray.Ribbons do
		local lift, share = ribbon.Lift, ribbon.Width
		local near = if ribbon.IsRow then from:Lerp(far, halfway) else from
		ribbon.Ends.A.WorldPosition = near + (eye - near).Unit * lift
		ribbon.Ends.B.WorldPosition = far + toEyeB * lift
		if ribbon == ray.Heart then
			share += (Tune.FLASH - share) * ray.Flash
		else
			share *= (1 - ray.Gone) ^ 2
		end
		-- Wider where it lands than anywhere on the way.
		local whole = width * share * Tune.LANDS
		ribbon.Beam.Width0 = if ribbon.IsRow then whole * openAt(halfway) else whole
		ribbon.Beam.Width1 = whole
	end
	if not ray.IsOn then return end
	ray.Light.Brightness = Tune.LIGHT * math.min(power / 3, 1)

	local side = frame:VectorToObjectSpace(across)
	local begin = math.atan2(side.Y, side.X)
	local braid = math.max(width * Tune.BRAID, Tune.BRAID_LEAST)
	tileRows(ray, power)
	stepArcs(ray, frame, width)

	-- Off each prong's tip into its mouth, struck again and again.
	for index, feed in ray.Feeds do
		if ray.Clock < feed.NextAt then continue end
		feed.NextAt = ray.Clock + random:NextNumber(Tune.ARC_HOLD.Min, Tune.ARC_HOLD.Max)
		local way = if index == 1 then side.Unit else -side.Unit
		feed.Ends.A.WorldPosition = frame * (way * spread)
		feed.Ends.B.WorldPosition = frame * Vector3.new(0, 0, -spread * random:NextNumber(0.4, 1.4))
		feed.Beam.CurveSize0 = random:NextNumber(-1.2, 1.2)
		feed.Beam.CurveSize1 = random:NextNumber(-1.2, 1.2)
		local wide = 0.9 + 0.08 * width
		feed.Beam.Width0, feed.Beam.Width1 = wide, wide
	end

	-- The floor under it lit, a strip lying on it.
	local low = Vector3.new(0, floorY + Tune.FLOOR_LIFT, 0)
	local flat = Vector3.new(1, 0, 1)
	local along = (offset * flat).Unit
	local ends = ray.FloorEnds
	ends.A.WorldCFrame = CFrame.fromMatrix(from * flat + low, along, Vector3.yAxis:Cross(along) * -1)
	ends.B.WorldCFrame = CFrame.fromMatrix(to * flat + low, along, Vector3.yAxis:Cross(along) * -1)
	ray.Floor.Width0, ray.Floor.Width1 = width * Tune.FLOOR * 0.35, width * Tune.FLOOR

	for index, pixel in ray.Pixels do
		local n = (index - 1) // 2 + 1
		local share = (n / Tune.PIXELS + index * 0.031 + ray.Clock * Tune.PIXEL_SPEED / ray.Length) % 1
		local spot = shedAt(ray, share, begin + index * math.pi, braid)
		-- Thrown out of the braid as it goes, each its own way.
		local loose = 1 + Tune.PIXEL_OUT * ((index * 0.618) % 1) * share * 2
		local size = Tune.PIXEL_SIZE.Min
			+ (Tune.PIXEL_SIZE.Max - Tune.PIXEL_SIZE.Min) * ((index * 0.382) % 1) * math.min(power / 2, 1)
		-- A part's Size is written on a change alone.
		local stepped = math.round(size * 8) / 8
		if ray.PixelSizes[index] ~= stepped then
			ray.PixelSizes[index] = stepped
			pixel.Size = Vector3.one * stepped
		end
		count += 1
		parts[count] = pixel
		frames[count] = frame * CFrame.new(spot.X * loose, spot.Y * loose, spot.Z)
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	if ray.Clock >= ray.NextChipAt then
		ray.NextChipAt = ray.Clock + Tune.CHIP_EVERY * math.clamp(3 / math.max(power, 0.5), 1, 4)
		siegeFx.Chips(to, 1, if random:NextNumber() < 0.5 then PALE else Color3.fromRGB(176, 104, 255))
	end
end

function breakerRay.Free(ray: TRay)
	ray.Folder:Destroy()
end

-- ============================== The cracks

local Shine = table.freeze({
	-- Light let out through them, a shaft each so many pieces: even widths, faint, each on a flicker of its own.
	SHAFTS = 12,
	WIDE = NumberRange.new(0.5, 1.5),
	LONG = NumberRange.new(5, 15),
	CLEAR = 0.45,
	BEAT = 7,
})

-- A branch's run of light over a crystal, piece by piece out of where the ray lands.
export type TCracks = {
	Folder: Folder,
	Pieces: { { Part: Part, At: CFrame, Size: Vector3, From: number } },
	Shown: number,
	-- Its shafts of light, each out of the crack it stands on once that has opened.
	Shafts: { { Beam: Beam, A: Attachment, B: Attachment, From: number, Long: number, Wide: number, Phase: number } },
}

-- Cracks over `prism` round where the ray from `eye` lands on it at `at`, none of them seen yet: turned about
-- its line `foot` to `top`, every step laid on its own faces.
function breakerRay.NewCracks(
	parent: Instance,
	prism: BasePart,
	eye: Vector3,
	at: Vector3,
	foot: Vector3,
	top: Vector3
): TCracks
	local folder = Instance.new("Folder")
	folder.Name = "BreakerCracks"
	folder.Parent = parent
	local cracks: TCracks = { Folder = folder, Pieces = {}, Shown = 0, Shafts = {} }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { prism }
	local up = (top - foot).Unit
	local tall = (top - foot).Magnitude
	local toward = eye - foot
	local out = (toward - up * toward:Dot(up)).Unit
	local right = up:Cross(out)
	-- A place on its faces: `turn` round it from the ray, `height` up it.
	local function on(turn: number, height: number): (Vector3?, Vector3?)
		local way = out * math.cos(turn) + right * math.sin(turn)
		local middle = foot + up * height
		local hit = Workspace:Raycast(middle + way * 14, -way * 14, params)
		return if hit then hit.Position else nil, if hit then hit.Normal else nil
	end

	local start = math.clamp((at - foot):Dot(up), 1, tall - 1)
	for branch = 1, Tune.BRANCHES do
		local heading = (branch - 0.5) / Tune.BRANCHES * 2 * math.pi + random:NextNumber(-0.25, 0.25)
		local turn, height = 0, start
		local last, _ = on(turn, height)
		for step = 1, Tune.STEPS do
			-- Longer up and down it than round it, a jag at every step.
			local way = heading + random:NextNumber(-0.75, 0.75)
			turn += math.sin(way) * Tune.STEP * 0.24
			height += math.cos(way) * Tune.STEP * 1.45
			if height < 0.6 or height > tall - 0.6 then break end
			local point, normal = on(turn, height)
			if not point or not normal or not last then break end
			local run = point - last
			if run.Magnitude < 0.1 then break end
			local part = newPart("Crack", folder, if step <= 2 then WHITE else PALE)
			local wide = Tune.WIDE * (1.25 - 0.1 * step)
			table.insert(cracks.Pieces, {
				Part = part,
				At = CFrame.lookAt(last:Lerp(point, 0.5), point, normal),
				Size = Vector3.new(wide, 0.2, run.Magnitude + wide * 0.8),
				From = (step - 1) / Tune.STEPS,
			})
			last = point
		end
	end

	local holder = newPart("Ends", folder, WHITE)
	holder.Transparency = 1
	holder.CFrame = CFrame.identity
	local every = math.max(#cracks.Pieces // Shine.SHAFTS, 1)
	for index = 1, #cracks.Pieces, every do
		local piece = cracks.Pieces[index]
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = holder, holder
		local shines = (piece.At.UpVector + random:NextUnitVector() * 0.45 + Vector3.yAxis * 0.25).Unit
		local long = random:NextNumber(Shine.LONG.Min, Shine.LONG.Max)
		a.WorldPosition = piece.At.Position
		b.WorldPosition = piece.At.Position + shines * long
		local beam = newBeam("Shaft", folder, { A = a, B = b }, if index % 3 == 0 then PALE else WHITE, 1)
		beam.Transparency = NumberSequence.new(Shine.CLEAR, 1)
		table.insert(cracks.Shafts, {
			Beam = beam,
			A = a,
			B = b,
			From = piece.From,
			Long = long,
			Wide = random:NextNumber(Shine.WIDE.Min, Shine.WIDE.Max),
			Phase = random:NextNumber(0, 6),
		})
	end
	return cracks
end

-- They have crept `share` (0 to 1) of their way.
function breakerRay.Crack(cracks: TCracks, share: number)
	if share <= cracks.Shown then return end
	for _, piece in cracks.Pieces do
		local grown = math.clamp((share - piece.From) * Tune.STEPS, 0, 1)
		if grown <= 0 or (cracks.Shown - piece.From) * Tune.STEPS >= 1 then continue end
		local size = piece.Size
		piece.Part.Size = Vector3.new(size.X, size.Y, math.max(size.Z * grown, 0.05))
		piece.Part.CFrame = piece.At * CFrame.new(0, 0, size.Z * (1 - grown) / 2)
	end
	cracks.Shown = share
end

-- The light through them, `strength` (0: none, to 1) of it at `clock`: the wider the crack has crept the more of them.
function breakerRay.Shine(cracks: TCracks, strength: number, clock: number)
	for _, shaft in cracks.Shafts do
		local grown = math.clamp((cracks.Shown - shaft.From) * 2.4, 0, 1) * strength
		local isOn = grown > 0.03
		if shaft.Beam.Enabled ~= isOn then shaft.Beam.Enabled = isOn end
		if not isOn then continue end
		local beat = 0.72 + 0.28 * math.sin(clock * Shine.BEAT + shaft.Phase)
		local wide = shaft.Wide * grown * beat
		shaft.Beam.Width0, shaft.Beam.Width1 = wide * 0.7, wide * 1.3
	end
end

function breakerRay.FreeCracks(cracks: TCracks)
	cracks.Folder:Destroy()
end

return breakerRay
