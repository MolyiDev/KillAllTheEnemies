-- The Spatula as it is seen, in the house look (VFX.md 30: glowing pixels, square rings), in the gold of its own blade
-- (VFX.md 46: a special keeps its own colour; this one's is the polished gold it is made of). At rest the reference
-- model's own sparks pop round the blade, more as the flip charges. A swing drags a ribbon of light behind the blade
-- and smacks: a flash and a square ring where the blade crosses the front, a crescent of air sweeping out across the
-- swing's sector to exactly its reach with an arc on the floor where its damage stops (dust kicked up there) and
-- streaks thrown along it; every body it bats leaves in a ring and flies trailing sparks; the flip swings a giant gold
-- ghost of the spatula with the real one, bursts big, and each body it throws comes down in a golden burst. Sizes in
-- first person are a quarter (VFX.md 46's CLOSE_SCALE).
-- The look is on templates at ReplicatedStorage.Effects.SpatulaFx, a place instance, not Rojo, made by
-- Assets/effects/spatula (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local kitLayers = require(script.Parent.kitLayers)
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local heldRide = require(script.Parent.heldRide)
local launches = require(script.Parent.launches)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local TData = require(ReplicatedStorage.Types.TData)

local spatulaFx = {}

-- How long the flip's ghost takes to fade after the strike: its holder swings it that long.
spatulaFx.GHOST_SECONDS = 0.3
-- Called with where a flip's body came down, for the view's shake (SpatulaController sets it).
spatulaFx.OnLanded = nil :: ((at: Vector3) -> ())?

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "SpatulaFx"
local SpatulaTune = SpatulaCore.Tune
local FLAT_XZ = Vector3.new(1, 0, 1)
-- An air's two halves: its left, then its right.
local SIDES = table.freeze({ 1, -1 })

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	-- A third of a blow's pixels in the gold's deep bronze (VFX.md 68): swapped on a swing, not added.
	SMACK = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Pixels = NumberRange.new(6, 8),
		Shade = NumberRange.new(3, 4),
	},
	WAVE = { Sweep = NumberRange.new(12, 16), Glints = NumberRange.new(4, 6) },
	FLIP = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Rays = NumberRange.new(12, 16),
		DarkBars = NumberRange.new(5, 6),
		Pixels = NumberRange.new(10, 12),
		Shade = NumberRange.new(5, 6),
		Streaks = NumberRange.new(14, 18),
		Glints = NumberRange.new(10, 14),
	},
	BAT = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Pixels = NumberRange.new(4, 5),
		Shade = NumberRange.new(2, 3),
	},
	LAND = {
		Wash = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Core = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(10, 14),
		Pops = NumberRange.new(4, 6),
		Glints = NumberRange.new(8, 12),
		Bars = NumberRange.new(4, 5),
		DarkBars = NumberRange.new(4, 5),
		Pixels = NumberRange.new(8, 10),
		Shade = NumberRange.new(4, 5),
		Shell = NumberRange.new(10, 13),
		Puffs = NumberRange.new(3, 5),
		Scuff = NumberRange.new(1, 1),
	},
	DUST = { Puffs = NumberRange.new(1, 2), Pixels = NumberRange.new(2, 3) },
	-- The burst a flip's body lands in is drawn this wide (make_spatula_effects_rbxmx.py's LAND_RADIUS).
	LAND_DRAWN = 7,
	-- The streaks' templates are drawn to the smack's reach and grown to the flip's (kitLayers.PlaceSized). They leave
	-- from this high over the holder's feet, this far out along the swing (where the blade is), and at this share of
	-- their size in first person, where they start in front of the eye.
	WAVE_HEIGHT = 2.7,
	WAVE_AHEAD = 2.5,
	WAVE_CLOSE = 0.7,
	-- The air: a crescent of glowing pixels standing AIR_HEIGHT over the holder's feet and a row of them on the
	-- floor, sweeping out from AIR_FROM studs to the swing's reach over AIR_SECONDS (most of the way early, then easing
	-- onto the reach, where the floor's row lingers FLOOR_LINGER more). Their pixels' size is the templates' (Width
	-- and TextureLength alike, so they stay square). Dust kicks up at DUST_POINTS along the floor's row as it arrives
	-- (DUST_AT of the sweep).
	AIR_HEIGHT = 2.6,
	FLOOR_HEIGHT = 0.15,
	AIR_FROM = 2,
	AIR_SECONDS = 0.26,
	FLOOR_LINGER = 0.18,
	DUST_AT = 0.55,
	DUST_POINTS = 5,
	-- First person draws a quarter of the size (VFX.md 46).
	CLOSE_SCALE = 0.25,
	-- A spark round the blade every this many seconds at rest (fewest, most), and this many times as often charged
	-- full.
	SPARK_SECONDS = NumberRange.new(0.16, 0.4),
	SPARK_CHARGED = 3,
	-- A flying body leaves a spark every this many seconds, a flip's a fatter one; followed this long past landing.
	TRAIL_SECONDS = 0.025,
	TRAIL_AFTER = 0.25,
	-- The giant ghost on the flip: this many times the spatula, lit this bright, growing out of the real one over
	-- GHOST_GROW seconds as the flip is drawn and fading over GHOST_SECONDS after the strike.
	GHOST_SCALE = 2.6,
	GHOST_GLOW = 4,
	GHOST_SEE_THROUGH = 0.35,
	GHOST_GROW = 0.12,
})

-- A holder's ribbon: two attachments moved onto the blade's root and tip each frame on a carrier riding the Handle,
-- the Trail between them.
type TSlash = { Carrier: Weld, Root: Attachment, Tip: Attachment, Trail: Trail, IsOn: boolean }

-- A holder's sparks: an unseen box riding the blade, its spark's emitter in it (born in its volume, locked to it, so
-- a spark goes with the spatula rather than being left behind as a trail), and the emitter's size as authored.
type TSparks = { Box: BasePart, Weld: Weld, Emitter: ParticleEmitter, Size: NumberSequence, IsClose: boolean }

-- A batted body followed while it flies: its flight, the body (its `center` is where it is), its next spark, and
-- whether a flip's has come down.
type TFlyer = { Launch: launches.TLaunch, Body: any, NextSparkAt: number, HasLanded: boolean }

-- A giant ghost swung with a flip: a copy of the spatula's mesh, grown about its grip, following the blade.
type TGhost = { Part: BasePart, Weld: Weld, Grip: CFrame, HeldSize: Vector3, BornAt: number, StruckAt: number }

-- One swing's air: four Beams (the crescent and the floor's arc, each a left and a right half, each half a Bezier
-- from the front out to its side's edge) on eight attachments, sweeping out from the holder's `Feet` along `Way` to
-- `Reach`, `Half` radians either side, drawn at `Scale` (first person's is smaller).
type TAir = {
	Beams: { Beam },
	Ends: { Attachment },
	Feet: Vector3,
	Way: Vector3,
	Reach: number,
	Half: number,
	Scale: number,
	BornAt: number,
	HasDust: boolean,
}

local kit = kitLayers.New({ Wash = true, Frame = true, Scuff = true })
local slashes: { [any]: TSlash } = {}
local sparks: { [any]: TSparks } = {}
local flyers: { TFlyer } = {}
local ghosts: { [any]: TGhost } = {}
local airs: { TAir } = {}
-- Airs done with, their Beams off, taken again by the next swing.
local spareAirs: { TAir } = {}
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- A copy of template `name` placed at `at` (+Y along `up`), grown to `size`, or nil when the place lacks it.
local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- ================================================================ The swing

-- A spare air, or a new one from the kit's Air and AirFloor Beams; nil while the place lacks them.
local function takeAir(): TAir?
	local spare = table.remove(spareAirs)
	if spare then return spare end
	local folder = templates()
	local standing = if folder then folder:FindFirstChild("Air") else nil
	local floor = if folder then folder:FindFirstChild("AirFloor") else nil
	if not standing or not floor or not standing:IsA("Beam") or not floor:IsA("Beam") then return nil end

	local beams, ends = table.create(4), table.create(8)
	for index, template in { standing, standing, floor, floor } do
		local first, last = Instance.new("Attachment"), Instance.new("Attachment")
		first.Parent = Workspace.Terrain
		last.Parent = Workspace.Terrain
		local beam = template:Clone()
		beam.Attachment0 = first
		beam.Attachment1 = last
		beam.Parent = Workspace.Terrain
		beams[index] = beam
		ends[index * 2 - 1] = first
		ends[index * 2] = last
	end
	return {
		Beams = beams,
		Ends = ends,
		Feet = Vector3.zero,
		Way = Vector3.zAxis,
		Reach = 0,
		Half = 0,
		Scale = 1,
		BornAt = 0,
		HasDust = false,
	}
end

-- The swing's air out from the holder's `feet` along the flat unit `way` to `reach`, `halfDeg` either side.
local function blow(feet: Vector3, way: Vector3, reach: number, halfDeg: number, isClose: boolean)
	local air = takeAir()
	if not air then return end
	air.Feet = feet
	air.Way = way
	air.Reach = reach
	air.Half = math.rad(halfDeg)
	air.Scale = if isClose then Tune.WAVE_CLOSE else 1
	air.BornAt = os.clock()
	air.HasDust = false
	for _, beam in air.Beams do
		beam.Enabled = true
	end
	airs[#airs + 1] = air
end

-- The blade has crossed the front: a flash and a square ring at `at` (the blade), the ring facing along the swing's
-- flat `way`; the air and the streaks out from the holder's `feet` across the swing's sector, to its reach (`gun`'s, as
-- its holder has it). `isClose`: the holder's own first person.
function spatulaFx.Smack(at: Vector3, feet: Vector3, way: Vector3, isFlip: boolean, isClose: boolean, gun: TData.TGun?)
	local size = if isClose then Tune.CLOSE_SCALE else 1
	if isFlip then
		burst("Flip", Tune.FLIP, at, Vector3.yAxis, size)
	else
		burst("Smack", Tune.SMACK, at, way, size)
	end

	local reach = (if isFlip then SpatulaTune.FLIP_REACH else SpatulaTune.REACH) * PassivesCore.Area(gun)
	blow(feet, way, reach, if isFlip then SpatulaTune.FLIP_HALF_ANGLE_DEG else SpatulaTune.HALF_ANGLE_DEG, isClose)
	local from = feet + Vector3.yAxis * Tune.WAVE_HEIGHT + way * Tune.WAVE_AHEAD
	burst("Wave", Tune.WAVE, from, way, reach / SpatulaTune.REACH * (if isClose then Tune.WAVE_CLOSE else 1))
end

-- The ribbon behind the blade of the spatula held by `key` (a character): `root` and `tip` where the blade is drawn
-- this frame on `host` (the Handle it is drawn with, where it stands as they are read); lit only while `isCutting`
-- (spatulaMotion.IsCutting), as a sword's trail marks the cut: lit by speed, walking and turning in first person lit it
-- too and the spatula trailed.
function spatulaFx.Blade(key: any, host: BasePart, root: Vector3, tip: Vector3, isCutting: boolean)
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Slash") else nil
	if not template or not template:IsA("Trail") then return end
	local slash = slashes[key]
	if not slash then
		local carrier, carried = heldRide.Carrier("SpatulaSlash")
		local rootAttachment = Instance.new("Attachment")
		rootAttachment.Name = "SpatulaSlashRoot"
		rootAttachment.Parent = carrier
		local tipAttachment = Instance.new("Attachment")
		tipAttachment.Name = "SpatulaSlashTip"
		tipAttachment.Parent = carrier
		local trail = template:Clone()
		trail.Attachment0 = rootAttachment
		trail.Attachment1 = tipAttachment
		trail.Enabled = false
		trail.Parent = Workspace.Terrain
		slash = { Carrier = carried, Root = rootAttachment, Tip = tipAttachment, Trail = trail, IsOn = false }
		slashes[key] = slash
	end

	heldRide.Carry(slash.Carrier, host)
	local unhost = host.CFrame:Inverse()
	slash.Root.CFrame = CFrame.new(unhost * root)
	slash.Tip.CFrame = CFrame.new(unhost * tip)
	if isCutting ~= slash.IsOn then
		slash.IsOn = isCutting
		slash.Trail.Enabled = isCutting
	end
end

-- The holder `key` has put the spatula away: its ribbon, its sparks and its ghost go.
function spatulaFx.Drop(key: any)
	local box = sparks[key]
	if box then
		sparks[key] = nil
		box.Box:Destroy()
	end
	local slash = slashes[key]
	if slash then
		slashes[key] = nil
		slash.Trail:Destroy()
		local carrier = slash.Carrier.Part1
		if carrier then carrier:Destroy() end
	end
	local ghost = ghosts[key]
	if ghost then
		ghosts[key] = nil
		ghost.Part:Destroy()
	end
end

-- ================================================================ The polish

-- `key`'s spark box, made the first time from the kit's Sparkle (the reference model's own spark) or, while the place
-- lacks it, its plain Shine; nil while it has neither.
local function sparksOf(key: any): TSparks?
	local found = sparks[key]
	if found then return found end
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Sparkle") or folder:FindFirstChild("Shine") else nil
	local source = if template then template:FindFirstChildOfClass("ParticleEmitter") else nil
	if not source then return nil end

	local box = Instance.new("Part")
	box.Name = "SpatulaSparks"
	box.Transparency = 1
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	local emitter = source:Clone()
	emitter.Parent = box
	found = { Box = box, Weld = heldRide.Weld(box), Emitter = emitter, Size = emitter.Size, IsClose = false }
	sparks[key] = found
	return found
end

-- `key`'s spark box put on `frame` (the blade's middle, -Z toward its tip) riding `host` (the Handle it is drawn with,
-- where it stands as `frame` is read), `size` big: where its sparks are born and what they ride. `isClose`: the
-- holder's own first person, where they are drawn smaller.
function spatulaFx.Polish(key: any, host: BasePart, frame: CFrame, size: Vector3, isClose: boolean)
	local found = sparksOf(key)
	if not found then return end
	local box = found.Box
	heldRide.Place(found.Weld, host, host.CFrame:Inverse(), frame)
	if not box.Parent then box.Parent = Workspace end
	if box.Size ~= size then box.Size = size end
	if isClose == found.IsClose then return end
	found.IsClose = isClose
	local keys = found.Size.Keypoints
	local scale = if isClose then Tune.CLOSE_SCALE * 2 else 1
	local scaled = table.create(#keys)
	for index, point in keys do
		scaled[index] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
	end
	found.Emitter.Size = NumberSequence.new(scaled)
end

-- A spark off `key`'s blade, somewhere in its box.
function spatulaFx.Spark(key: any)
	local found = sparks[key]
	if found then fxBudget.Emit(found.Emitter, 1) end
end

-- Seconds to the next spark on a blade charged `charge` (0 to 1).
function spatulaFx.SparkGap(charge: number): number
	local gap = random:NextNumber(Tune.SPARK_SECONDS.Min, Tune.SPARK_SECONDS.Max)
	return gap / (1 + (Tune.SPARK_CHARGED - 1) * charge)
end

-- ================================================================ The flip's ghost

-- The giant ghost of `held` (the spatula's own mesh) swung by `key`, its grip on `grip` (the handle's frame where it is
-- drawn, riding `host`, the Handle drawn there), `scale` of its full size (first person draws it smaller: it is in the face), for the flip struck at
-- `struckAt` (os.clock; math.huge before the strike). Called each frame of the flip until GHOST_SECONDS after it.
function spatulaFx.Ghost(key: any, held: BasePart?, host: BasePart, grip: CFrame, struckAt: number, scale: number)
	local ghost = ghosts[key]
	if not ghost then
		if not held then return end
		local part = held:Clone()
		for _, child in part:GetChildren() do
			if not child:IsA("SurfaceAppearance") then child:Destroy() end
		end
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = Tune.GHOST_GLOW end
		ghost = {
			Part = part,
			Weld = heldRide.Weld(part),
			Grip = grip:ToObjectSpace(held.CFrame),
			HeldSize = held.Size,
			BornAt = os.clock(),
			StruckAt = struckAt,
		}
		ghosts[key] = ghost
	end
	ghost.StruckAt = struckAt
	-- It grows out of the real one as the flip is drawn, about the grip, so the hand stays in its handle.
	local grow = 1 + (Tune.GHOST_SCALE * scale - 1) * math.clamp((os.clock() - ghost.BornAt) / Tune.GHOST_GROW, 0, 1)
	local offset = ghost.Grip
	ghost.Part.Size = ghost.HeldSize * grow
	heldRide.Place(ghost.Weld, host, host.CFrame:Inverse(), grip * CFrame.new(offset.Position * grow) * offset.Rotation)
	if not ghost.Part.Parent then ghost.Part.Parent = Workspace.Terrain end
end

-- ================================================================ Bodies batted

-- A body batted off on `launch`, `corpse` its body (its `center` is where it is): it leaves in a ring and flies in
-- sparks; a flip's comes down in a burst.
function spatulaFx.Batted(launch: launches.TLaunch, corpse: any)
	local flight = launch.Flight
	burst("Bat", Tune.BAT, flight.From, flight.Way)
	flyers[#flyers + 1] = { Launch = launch, Body = corpse, NextSparkAt = 0, HasLanded = false }
end

-- ================================================================ Stepping

local function stepGhosts(now: number)
	for key, ghost in ghosts do
		local born = math.clamp((now - ghost.BornAt) / Tune.GHOST_GROW, 0, 1)
		local fade = math.clamp((now - ghost.StruckAt) / spatulaFx.GHOST_SECONDS, 0, 1)
		if fade >= 1 then
			ghosts[key] = nil
			ghost.Part:Destroy()
			continue
		end
		ghost.Part.Transparency = 1 - (1 - Tune.GHOST_SEE_THROUGH) * born * (1 - fade)
	end
end

local function stepFlyers(now: number)
	for index = #flyers, 1, -1 do
		local flyer = flyers[index]
		local launch = flyer.Launch
		local flight = launch.Flight
		local t = now - launch.LeftAt
		if launch.IsFlip and not flyer.HasLanded and t >= flight.Seconds then
			flyer.HasLanded = true
			local at = SpatulaCore.At(flight, flight.Seconds) - Vector3.yAxis * SpatulaTune.BAT_HEIGHT
			burst("Land", Tune.LAND, at, Vector3.yAxis, SpatulaCore.LandRadius(launch.Swing) / Tune.LAND_DRAWN)
			launches.Landed(at, launch.Swing)
			local onLanded = spatulaFx.OnLanded
			if onLanded then onLanded(at) end
		end
		if t >= flight.Seconds + Tune.TRAIL_AFTER then
			flyers[index] = flyers[#flyers]
			flyers[#flyers] = nil
			continue
		end
		if now < flyer.NextSparkAt then continue end
		flyer.NextSparkAt = now + Tune.TRAIL_SECONDS
		local layers = place("Trail", flyer.Body.center, -flight.Way, if launch.IsFlip then 1.5 else 1)
		if layers then emit(layers, "Sparks", if launch.IsFlip then 2 else 1) end
	end
end

-- A point of `air`'s arc `angle` radians off its way toward `side` (1 left, -1 right) at `radius`, `up` over its
-- feet: where it is, and the way the arc runs on from it (away from the front).
local function arcPoint(air: TAir, side: number, angle: number, radius: number, up: number): (Vector3, Vector3)
	local way = air.Way
	local left = Vector3.yAxis:Cross(way) * side
	local c, s = math.cos(angle), math.sin(angle)
	return air.Feet + (way * c + left * s) * radius + Vector3.yAxis * up, left * c - way * s
end

-- One half arc's Beam (`index` of the four: the crescent's two standing, then the floor's two lying) laid at `radius`
-- from the front out to `side`'s edge.
local function layHalf(air: TAir, index: number, side: number, radius: number)
	local isStanding = index <= 2
	local up = if isStanding then Tune.AIR_HEIGHT * air.Scale else Tune.FLOOR_HEIGHT
	local from, fromWay = arcPoint(air, side, 0, radius, up)
	local to, toWay = arcPoint(air, side, air.Half, radius, up)
	-- A Beam's ribbon lies along its attachments' Y and its curve leaves along their X (a Bezier with control points
	-- CurveSize0 out of the first and CurveSize1 back from the last, measured in ror): a circle's arc of `Half`
	-- radians needs them 4/3 tan(Half / 4) of the radius.
	local first, last = air.Ends[index * 2 - 1], air.Ends[index * 2]
	first.WorldCFrame =
		CFrame.fromMatrix(from, fromWay, if isStanding then Vector3.yAxis else (from - air.Feet) * FLAT_XZ)
	last.WorldCFrame = CFrame.fromMatrix(to, toWay, if isStanding then Vector3.yAxis else (to - air.Feet) * FLAT_XZ)
	local control = 4 / 3 * math.tan(air.Half / 4) * radius
	local beam = air.Beams[index]
	beam.CurveSize0 = control
	beam.CurveSize1 = control
end

-- How much of the air shows `share` of its way through: in fast (a tenth of its time), out slowly.
local function shown(share: number): number
	if share < 0.1 then return share / 0.1 end
	return 1 - ((share - 0.1) / 0.9) ^ 2
end

-- `beam` shown `amount` (0 to 1), fading toward the arc's edge.
local function fade(beam: Beam, amount: number)
	local base = 1 - 0.7 * amount
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, base),
		NumberSequenceKeypoint.new(0.75, base + (1 - base) * 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- One air's frame; false once it is done.
local function stepAir(air: TAir, now: number): boolean
	local age = now - air.BornAt
	local sweep = math.clamp(age / Tune.AIR_SECONDS, 0, 1)
	local floorShare = math.clamp(age / (Tune.AIR_SECONDS + Tune.FLOOR_LINGER), 0, 1)
	if floorShare >= 1 then return false end

	local radius = Tune.AIR_FROM + (air.Reach - Tune.AIR_FROM) * (1 - (1 - sweep) ^ 3)
	local beams = air.Beams
	for index, side in SIDES do
		layHalf(air, index, side, radius)
		layHalf(air, index + 2, side, radius)
		fade(beams[index], if sweep < 1 then shown(sweep) else 0)
		fade(beams[index + 2], shown(floorShare))
	end

	if not air.HasDust and sweep >= Tune.DUST_AT then
		air.HasDust = true
		for point = 0, Tune.DUST_POINTS - 1 do
			local angle = air.Half * (point / (Tune.DUST_POINTS - 1) * 2 - 1)
			burst("Dust", Tune.DUST, (arcPoint(air, 1, angle, air.Reach, Tune.FLOOR_HEIGHT)), Vector3.yAxis)
		end
	end
	return true
end

local function stepAirs(now: number)
	for index = #airs, 1, -1 do
		local air = airs[index]
		if stepAir(air, now) then continue end
		for _, beam in air.Beams do
			beam.Enabled = false
		end
		airs[index] = airs[#airs]
		airs[#airs] = nil
		spareAirs[#spareAirs + 1] = air
	end
end

function spatulaFx.Step()
	local now = os.clock()
	if #flyers > 0 then stepFlyers(now) end
	if #airs > 0 then stepAirs(now) end
	if next(ghosts) then stepGhosts(now) end
	kitLayers.EndFrame(kit)
end

return spatulaFx
