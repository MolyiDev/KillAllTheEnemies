-- The mission's giant crystals where they grow (a rock-roofed map: PlanMissions.md, "The roots"; VFX.md 125), all but the
-- crystal itself (meteorPieces) and its hole (boreHoles' Root, through boreFx): the floor it is about to burst out of,
-- cut into the blocks its own studs lie on, knocked up from under harder and faster into a dome with violet light welling
-- up between them, drawing breath and then blown off; the light that climbs out of its hole and up it toward each raise;
-- that light sinking back down the hole as it breaks; and as the last of them goes, the light of every one that stood
-- before it going out under the floor and the roof shedding its dust, both as the burst reaches them. MissionsController's
-- Crystals drives it, and `Assets/effects/missioncrystals` films it through that.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
local boreHoles = require(script.Parent.boreHoles)
local meteorFx = require(script.Parent.meteorFx)
local meteorPieces = require(script.Parent.meteorPieces)
local rockCut = require(script.Parent.rockCut)
local siegeFx = require(script.Parent.siegeFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local rootCrystalShow = {}

local UP = Vector3.yAxis
local BLACK = Color3.new()
local COLOR = meteorFx.CRYSTAL.Hue
local SOUND_GROUP = "Events"

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	PUFF = "rbxassetid://137289777881204",
})

local Tune = table.freeze({
	-- The floor that lifts: HALF studs each way, in blocks of TILE (a whole number of them, on the floor's own studs), THICK
	-- deep. It domes DOME studs at its middle and nothing past REACH.
	HALF = 7,
	TILE = 2,
	THICK = 2.4,
	DOME = 4.4,
	REACH = 7.4,
	-- Each block its own by this much of the dome, and turned out by up to TILT as it stands highest (radians), and a little
	-- its own way by LOOSE.
	OWN = 0.34,
	TILT = 0.42,
	LOOSE = 0.2,
	-- Knocks from under, by the seconds left: each lifts the dome to its share of the whole, over by KNOCK_OVER and back over
	-- KNOCK_SECONDS. Between them it trembles. Over the last BREATH seconds it sinks by DRAWN of itself.
	KNOCK_SECONDS = 0.16,
	KNOCK_OVER = 0.55,
	TREMBLE = 0.07,
	BREATH = 0.16,
	DRAWN = 0.55,
	-- The light under it: GLOW at the last knock (VFX.md 86: a glow that stays), its bed DEEP studs down.
	GLOW = 0.35,
	GLOW_RANGE = 24,
	BED = 2.6,
	-- What a knock shakes: pebbles round it out to PEBBLES_OUT, dust and glints out of the gaps.
	PEBBLES = 7,
	PEBBLES_OUT = NumberRange.new(5, 15),
	PEBBLE_LIFT = NumberRange.new(9, 20),
	KNOCK_DUST = 6,
	KNOCK_GLINTS = 5,
	-- Blown off: the blocks thrown out and up, the middle ones highest.
	BLOW_OUT = NumberRange.new(9, 27),
	BLOW_UP = NumberRange.new(26, 58),
	-- Its lamp: a flash as it bursts, then REST; the climb before a raise takes CLIMB seconds from DOWN under the floor to
	-- its top; broken, it goes down again over SINK, bright as it goes.
	FLASH = 0.8,
	REST = 0.3,
	RANGE = 34,
	FLASH_SECONDS = 0.5,
	CLIMB = 1.1,
	DOWN = 7,
	SINK_AFTER = 0.18,
	SINK = 0.62,
	-- The light seen climbing: glints off it every so often.
	CLIMB_GLINTS = 0.05,
	-- Going down it draws in what hangs over the hole: this many pixels every SUCK_EVERY seconds, off a ball this wide.
	SUCK = 7,
	SUCK_EVERY = 0.035,
	SUCK_SIZE = Vector3.new(19, 17, 19),
	-- The hole it left goes on by itself (its floor falls in, its rock cools) this long after the last of them.
	COOLS = 20,
	-- The last one's end: the roof sheds at spots SHED_STEP apart as the burst reaches them, out to SHED_REACH, and the
	-- world is violet for a breath, then less than it was before it settles, over DARK seconds.
	SHED_STEP = 19,
	SHED_REACH = 150,
	SHED_DUST = 5,
	SHED_GRIT = 9,
	SHED_CHUNKS = 2,
	DARK = 2.6,
	PIECES = 84,
})

-- (seconds left, the share of the dome it lifts to, how hard it is).
local KNOCKS = table.freeze({
	table.freeze({ 2.35, 0.12, 0.35 }),
	table.freeze({ 1.8, 0.24, 0.45 }),
	table.freeze({ 1.32, 0.38, 0.55 }),
	table.freeze({ 0.95, 0.53, 0.7 }),
	table.freeze({ 0.65, 0.7, 0.8 }),
	table.freeze({ 0.41, 0.86, 0.9 }),
	table.freeze({ 0.22, 1, 1 }),
})

type TTile = { Part: Part, Rest: Vector3, Share: number, Own: number, Axis: Vector3, Loose: CFrame, Phase: number }

-- The floor of one about to burst out.
type TGround = {
	Cut: rockCut.TCut,
	Folder: Folder,
	Tiles: { TTile },
	Bed: Part,
	Knock: number,
	KnockAt: number,
	From: number,
}

export type TRoot = {
	At: Vector3,
	FloorColor: Color3,
	Ground: TGround?,
	Lamp: Part,
	Light: PointLight,
	Written: number,
	-- What its lamp does: rising with the ground, at rest with the crystal, or going down since a clock.
	State: "Rising" | "Standing" | "Sinking" | "Out",
	Since: number,
	-- How far up the crystal its light has climbed (0 to 1), and when it last threw a glint.
	Climbed: number,
	GlintAt: number,
}

type TShed = { From: Vector3, Color: Color3?, At: number }

-- (shake, seconds, lens punch?), at a point: its owner's to do.
rootCrystalShow.OnFeel = function(_at: Vector3, _shake: number, _seconds: number, _punch: number?) end

local folder: Folder? = nil
local clock = 0
local random = Random.new()
local particles = scaledEmitters.New()
local pieces = thrownPieces.NewPool("RootPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local pebbles: { BasePart } = {}
-- A block of the floor as it is thrown, in the look of the floor last broken.
local thrownBlock: Part? = nil
-- Roofs to shed as the last burst reaches them, by when, and the clock its light began to go.
local sheds: { TShed } = {}
local darkAt: number? = nil
-- Where every one of this run's has stood.
local stood: { Vector3 } = {}
local dying: { { At: Vector3, When: number } } = {}
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

type TKit = {
	Floor: Attachment,
	Dust: ParticleEmitter,
	Well: ParticleEmitter,
	Ball: Part,
	Suck: ParticleEmitter,
	Roof: { { At: Attachment, Dust: ParticleEmitter, Grit: ParticleEmitter } },
	NextRoof: number,
}
local kit: TKit? = nil
local coolsUntil = 0

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "RootCrystals"
	made.Parent = Workspace
	folder = made
	return made
end

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.EmissionDirection = Enum.NormalId.Top
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

local function dustOf(parent: Instance, grown: number, fall: number): ParticleEmitter
	local dust = newEmitter("Dust", Sprites.PUFF, parent)
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Lifetime = NumberRange.new(0.8, 1.5)
	dust.Speed = NumberRange.new(4, 12)
	dust.Drag = 2.6
	dust.Acceleration = Vector3.new(0, fall, 0)
	dust.Size = numbers({ 0, 1.6 * grown, 0.35, 3.6 * grown, 1, 5.4 * grown })
	dust.Transparency = numbers({ 0, 0.4, 0.4, 0.62, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-30, 30)
	dust.Color = ColorSequence.new(Color3.fromRGB(118, 134, 156), Color3.fromRGB(82, 94, 109))
	dust.LightInfluence = 0.7
	return dust
end

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local at = Instance.new("Attachment")
	at.Name = "RootFloor"
	at.Parent = Workspace.Terrain
	-- Light welling up out of the gaps: a soft breath of it, never a line.
	local well = newEmitter("Well", Sprites.SOFT, at)
	well.SpreadAngle = Vector2.new(35, 35)
	well.Lifetime = NumberRange.new(0.35, 0.6)
	well.Speed = NumberRange.new(4, 12)
	well.Drag = 3
	well.Size = numbers({ 0, 4, 0.5, 6.5, 1, 7.5 })
	well.Transparency = numbers({ 0, 0.55, 0.4, 0.7, 1, 1 })
	well.Color = ColorSequence.new(COLOR)
	well.LightEmission = 1
	well.LightInfluence = 0
	local ball = newPart("RootSuck", Tune.SUCK_SIZE)
	ball.Transparency = 1
	ball.Parent = folderOf()
	local suck = newEmitter("Suck", Sprites.BLOCK, ball)
	suck.Shape = Enum.ParticleEmitterShape.Sphere
	suck.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	suck.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	suck.Lifetime = NumberRange.new(0.3, 0.4)
	suck.Speed = NumberRange.new(20, 27)
	-- Held, then gone: it gathers speed all the way in.
	suck.Drag = -2.2
	suck.Size = numbers({ 0, 0.5, 0.3, 1.2, 0.8, 0.9, 1, 0.2 })
	suck.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, COLOR),
		ColorSequenceKeypoint.new(0.6, meteorFx.CRYSTAL.Pale),
		ColorSequenceKeypoint.new(1, COLOR),
	})
	suck.LightEmission = 0.5
	suck.LightInfluence = 0
	suck.Brightness = 1.6
	local roof = {}
	for index = 1, 6 do
		local over = Instance.new("Attachment")
		over.Name = "RootRoof"
		over.Parent = Workspace.Terrain
		local dust = dustOf(over, 1.7, -20)
		dust.EmissionDirection = Enum.NormalId.Bottom
		dust.Lifetime = NumberRange.new(1.4, 2.3)
		local grit = newEmitter("Grit", Sprites.BLOCK, over)
		grit.EmissionDirection = Enum.NormalId.Bottom
		grit.SpreadAngle = Vector2.new(30, 30)
		grit.Lifetime = NumberRange.new(1, 1.4)
		grit.Speed = NumberRange.new(1, 12)
		grit.Acceleration = Vector3.new(0, -62, 0)
		grit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.2, 0.5),
			NumberSequenceKeypoint.new(0.85, 1, 0.4),
			NumberSequenceKeypoint.new(1, 0),
		})
		grit.Color = ColorSequence.new(boreFx.ROCK, boreFx.ROCK:Lerp(BLACK, 0.35))
		grit.LightInfluence = 1
		roof[index] = { At = over, Dust = dust, Grit = grit }
	end
	local made = {
		Floor = at,
		Dust = dustOf(at, 1, 2),
		Well = well,
		Ball = ball,
		Suck = suck,
		Roof = roof,
		NextRoof = 1,
	}
	kit = made
	return made
end

-- The floor's own pebbles: studded crumbs in its material.
local function pebbleParts(): { BasePart }
	if #pebbles > 0 then return pebbles end
	for index, size in { Vector3.new(0.35, 0.3, 0.35), Vector3.new(0.6, 0.45, 0.5), Vector3.new(0.9, 0.7, 0.8) } do
		local pebble = newPart(`Pebble{index}`, size)
		pebble.Material = Enum.Material.Plastic
		pebble.MaterialVariant = "Studs"
		pebbles[index] = pebble
	end
	return pebbles
end

local function distanceTo(at: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - at).Magnitude else 0
end

-- ============================== The floor before it

-- The floor over `at` cut into blocks, ready to lift. Nil where there is no floor of the map's to cut.
local function newGround(at: Vector3): TGround?
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return nil end
	local cut = rockCut.Plan(rockCut.GroundsOf(arena), at, Tune.HALF, Tune.BED + 1, false)
	if not cut then return nil end
	rockCut.Open(cut)

	local home = Instance.new("Folder")
	home.Name = "RootGround"
	local wide = Tune.TILE
	local count = Tune.HALF * 2 / wide
	local tiles: { TTile } = table.create(count * count)
	local floor = Vector3.new(at.X, cut.Face, at.Z)
	for x = 1, count do
		for z = 1, count do
			local off = Vector3.new((x - 0.5) * wide - Tune.HALF, 0, (z - 0.5) * wide - Tune.HALF)
			local far = math.min(off.Magnitude / Tune.REACH, 1)
			local share = math.cos(far * math.pi / 2) ^ 1.4
			local tile = newPart("Block", Vector3.new(wide, Tune.THICK, wide))
			tile.Material, tile.MaterialVariant, tile.Color =
				cut.Like.Material, cut.Like.MaterialVariant, cut.Like.Color
			local rest = floor + off - UP * (Tune.THICK / 2)
			tile.CFrame = CFrame.new(rest)
			tile.Parent = home
			table.insert(tiles, {
				Part = tile,
				Rest = rest,
				Share = share,
				Own = random:NextNumber(-1, 1),
				Axis = if off.Magnitude > 0.1 then UP:Cross(off.Unit) else Vector3.xAxis,
				Loose = CFrame.Angles(random:NextNumber(-1, 1) * Tune.LOOSE, 0, random:NextNumber(-1, 1) * Tune.LOOSE),
				Phase = random:NextNumber(0, 2 * math.pi),
			})
		end
	end
	local bed = newPart("Bed", Vector3.new(Tune.HALF * 2, 0.2, Tune.HALF * 2))
	bed.Material = Enum.Material.Neon
	bed.Color = meteorFx.CRYSTAL.Cool
	bed.CFrame = CFrame.new(floor - UP * Tune.BED)
	bed.Parent = home
	home.Parent = folderOf()
	return { Cut = cut, Folder = home, Tiles = tiles, Bed = bed, Knock = 0, KnockAt = -math.huge, From = 0 }
end

local function dropGround(root: TRoot)
	local ground = root.Ground
	if not ground then return end
	root.Ground = nil
	rockCut.Shut(ground.Cut)
	ground.Folder:Destroy()
end

-- One is about to burst out of the floor at `at`.
function rootCrystalShow.New(at: Vector3): TRoot
	local lamp = newPart("RootLamp", Vector3.one)
	lamp.Transparency = 1
	lamp.CFrame = CFrame.new(at)
	local light = Instance.new("PointLight")
	light.Color = COLOR
	light.Range = Tune.GLOW_RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lamp
	lamp.Parent = folderOf()
	boreHoles.Make("Root", at, false, true)
	return {
		At = at,
		FloorColor = boreFx.FloorColor(at),
		Ground = newGround(at),
		Lamp = lamp,
		Light = light,
		Written = 0,
		State = "Rising",
		Since = clock,
		Climbed = 0,
		GlintAt = 0,
	}
end

-- Done with. Taken away while it stood (its mission gone), its hole closes too.
function rootCrystalShow.Free(root: TRoot)
	dropGround(root)
	if root.State == "Standing" or root.State == "Sinking" then boreHoles.Leave(root.At) end
	root.Lamp:Destroy()
end

local function shine(root: TRoot, at: Vector3, bright: number)
	root.Lamp.CFrame = CFrame.new(at)
	local written = math.round(bright * 40) / 40
	if written == root.Written then return end
	root.Written = written
	root.Light.Brightness = written
end

-- A blow from under it, `hard` of the hardest.
local function knock(root: TRoot, hard: number)
	local at = root.At
	local made = kitOf()
	made.Floor.WorldPosition = at + UP * 0.6
	fxBudget.Emit(made.Dust, math.round(Tune.KNOCK_DUST * (0.5 + hard)), at)
	fxBudget.Emit(made.Well, math.round(7 * hard), at)
	siegeFx.Glints(at + UP * (0.5 + Tune.DOME * hard), math.round(Tune.KNOCK_GLINTS * hard), COLOR)
	local parts = pebbleParts()
	for _ = 1, thrownPieces.Allowed(pieces, math.round(Tune.PEBBLES * (0.5 + hard)), distanceTo(at)) do
		local turn, out =
			random:NextNumber(0, 2 * math.pi), random:NextNumber(Tune.PEBBLES_OUT.Min, Tune.PEBBLES_OUT.Max)
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			pieces,
			parts[random:NextInteger(1, #parts)],
			root.FloorColor:Lerp(BLACK, random:NextNumber(0.05, 0.3)),
			at + way * out + UP * 0.3,
			way * random:NextNumber(1, 6)
				+ UP * random:NextNumber(Tune.PEBBLE_LIFT.Min, Tune.PEBBLE_LIFT.Max) * (0.4 + 0.6 * hard),
			at.Y
		)
	end
	rootCrystalShow.OnFeel(at, 0.35 + 0.75 * hard, 0.22)
end

-- One frame of the floor with `left` seconds to its burst.
function rootCrystalShow.Rise(root: TRoot, left: number)
	local ground = root.Ground
	if not ground or root.State ~= "Rising" then return end
	local next = KNOCKS[ground.Knock + 1]
	while next and left <= next[1] do
		-- One long past (a player who comes in on it) is only stood at.
		if left > next[1] - 0.1 then knock(root, next[3]) end
		ground.From = if ground.Knock > 0 then KNOCKS[ground.Knock][2] else 0
		ground.Knock += 1
		ground.KnockAt = clock
		next = KNOCKS[ground.Knock + 1]
	end
	local at = KNOCKS[ground.Knock]
	if not at then return end

	local since = clock - ground.KnockAt
	local u = math.clamp(since / Tune.KNOCK_SECONDS, 0, 1)
	-- Up at once, over, and back onto what holds it there.
	local lifted = ground.From + (at[2] - ground.From) * (1 - (1 - u) ^ 3)
	lifted += Tune.KNOCK_OVER * at[2] * math.sin(math.pi * math.min(u * 1.1, 1)) * (1 - u)
	local breath = 1 - math.clamp(left / Tune.BREATH, 0, 1)
	lifted *= 1 - Tune.DRAWN * breath * breath
	local tremble = Tune.TREMBLE * (0.4 + at[3]) * math.exp(-2.2 * since) + 0.02 * at[2]

	table.clear(reusableParts)
	table.clear(reusableFrames)
	for index, tile in ground.Tiles do
		local share = tile.Share
		local high = Tune.DOME * lifted * share * (1 + Tune.OWN * tile.Own)
			+ tremble * math.sin(clock * 55 + tile.Phase) * math.min(share * 4, 1)
		reusableParts[index] = tile.Part
		-- Turned about its own middle, so the gaps open upward over the dome.
		reusableFrames[index] = CFrame.new(tile.Rest + UP * math.max(high, 0))
			* CFrame.fromAxisAngle(tile.Axis, Tune.TILT * lifted * (1 - share) * math.min(share * 5, 1))
			* CFrame.identity:Lerp(tile.Loose, math.clamp(lifted * math.min(share * 3, 1), 0, 1))
	end
	Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)

	local flash = math.max(1 - since / 0.25, 0)
	ground.Bed.Color =
		meteorFx.CRYSTAL.Cool:Lerp(COLOR, math.round(math.clamp(at[2] * 0.75 + flash * 0.25, 0, 1) * 12) / 12)
	-- Under the blocks: it lights their flanks and wells up between them.
	shine(root, root.At + UP * (Tune.DOME * lifted * 0.5 - 0.6), Tune.GLOW * (0.75 * at[2] + 0.25 * flash * at[3]))
end

-- It bursts out: its blocks blown off, its hole open, the light out with it.
function rootCrystalShow.Erupt(root: TRoot)
	local ground = root.Ground
	local at = root.At
	if ground then
		local block = thrownBlock or newPart("Block", Vector3.new(Tune.TILE, Tune.THICK * 0.8, Tune.TILE))
		thrownBlock = block
		block.Material, block.MaterialVariant = ground.Cut.Like.Material, ground.Cut.Like.MaterialVariant
		local distance = distanceTo(at)
		for _ = 1, thrownPieces.Allowed(pieces, #ground.Tiles, distance) do
			local index = random:NextInteger(1, #ground.Tiles)
			local tile = table.remove(ground.Tiles, index)
			if not tile then break end
			if tile.Share < 0.12 then continue end
			local off = tile.Rest - at
			local way = Vector3.new(off.X, 0, off.Z)
			way = if way.Magnitude > 0.1
				then way.Unit
				else Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
			thrownPieces.Throw(
				pieces,
				block,
				tile.Part.Color,
				tile.Part.Position,
				way * random:NextNumber(Tune.BLOW_OUT.Min, Tune.BLOW_OUT.Max)
					+ UP * random:NextNumber(Tune.BLOW_UP.Min, Tune.BLOW_UP.Max) * (0.6 + 0.4 * tile.Share),
				at.Y
			)
		end
	end
	dropGround(root)
	root.State, root.Since = "Standing", clock
	root.Light.Range = Tune.RANGE
	table.insert(stood, at)
	boreFx.Erupt(at, root.FloorColor)
end

-- As a player who comes in on it finds it: its hole, and it standing.
function rootCrystalShow.Stand(root: TRoot)
	dropGround(root)
	root.State, root.Since = "Standing", clock - 10
	root.Light.Range = Tune.RANGE
	table.insert(stood, root.At)
	boreHoles.BreakFloor(root.At, nil, true)
end

-- One frame of it standing, `left` seconds to its next raise (math.huge: none is coming): its light climbs out of the hole
-- and up it, and is let go as it raises.
function rootCrystalShow.Hold(root: TRoot, drawn: meteorPieces.TCrystal, left: number)
	if root.State ~= "Standing" then return end
	local top, middle = meteorPieces.TopOf(drawn), meteorPieces.MiddleOf(drawn)
	local climb = 1 - math.clamp(left / Tune.CLIMB, 0, 1)
	if climb <= 0 or climb >= 1 then
		root.Climbed = 0
		local flash = math.max(1 - (clock - root.Since) / Tune.FLASH_SECONDS, 0)
		shine(root, middle, Tune.REST + (Tune.FLASH - Tune.REST) * flash * flash)
		return
	end

	if root.Climbed == 0 then
		boreHoles.Rub(root.At, false)
		SoundsCore.PlayWorldNamed(SOUND_GROUP, "RootPulse", root.At)
	end
	-- Slow out of the deep, then up it at a run.
	local way = climb * climb
	local at = root.At + UP * (-Tune.DOWN + (top.Y - root.At.Y + Tune.DOWN) * way)
	local under = Tune.DOWN / (top.Y - root.At.Y + Tune.DOWN)
	local up = math.clamp((way - under) / (1 - under), 0, 1)
	meteorPieces.Surge(drawn, root.Climbed, up)
	root.Climbed = math.max(up, 1e-3)
	shine(root, at, Tune.REST + 0.25 * climb)
	if clock < root.GlintAt then return end
	root.GlintAt = clock + Tune.CLIMB_GLINTS
	local turn = random:NextNumber(0, 2 * math.pi)
	local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * (5.5 * (1 - 0.6 * up))
	siegeFx.Glints(root.At + UP * math.max(at.Y - root.At.Y, 0.3) + out, 4, COLOR)
end

-- Broken: what is left of its light goes back down the hole, and the floor falls in after it.
function rootCrystalShow.Break(root: TRoot)
	dropGround(root)
	root.State, root.Since = "Sinking", clock
end

local function stepSink(root: TRoot)
	local since = clock - root.Since - Tune.SINK_AFTER
	local u = math.clamp(since / Tune.SINK, 0, 1)
	-- Held, then gone.
	local down = u * u * u
	shine(root, root.At + UP * (6 - (6 + Tune.DOWN) * down), Tune.FLASH * (1 - 0.35 * u) * (if u >= 1 then 0 else 1))
	if u < 1 then
		if clock >= root.GlintAt and since > 0 then
			root.GlintAt = clock + Tune.SUCK_EVERY
			local made = kitOf()
			made.Ball.CFrame = CFrame.new(root.At + UP * (3 - 5 * u))
			fxBudget.Emit(made.Suck, Tune.SUCK, root.At)
		end
		return
	end
	root.State = "Out"
	boreFx.Swallow(root.At, root.FloorColor)
end

-- ============================== The last of them

-- The last one broke at `at`, its burst running out at `speed`: every root's light goes with it, and the roof lets go of
-- its dust, each as the burst reaches it.
function rootCrystalShow.Last(at: Vector3, speed: number)
	darkAt = clock
	table.clear(sheds)
	local steps = math.floor(Tune.SHED_REACH / Tune.SHED_STEP)
	for x = -steps, steps do
		for z = -steps, steps do
			local off = Vector3.new(
				(x + random:NextNumber(-0.4, 0.4)) * Tune.SHED_STEP,
				0,
				(z + random:NextNumber(-0.4, 0.4)) * Tune.SHED_STEP
			)
			local far = off.Magnitude
			if far > Tune.SHED_REACH then continue end
			table.insert(sheds, { From = at + off, Color = nil, At = clock + far / speed })
		end
	end
	for _, spot in stood do
		local far = (spot - at).Magnitude
		if far > 6 then table.insert(dying, { At = spot, When = clock + far / speed }) end
	end
end

local function shedOne(shed: TShed)
	local height, color = bore.RoofOver(shed.From)
	if not height then return end
	local at = shed.From + UP * (height - 0.5)
	local camera = Workspace.CurrentCamera
	-- What falls is seen from under it: its budget is the floor's there, not the roof's.
	local near = if camera then Vector3.new(at.X, camera.CFrame.Position.Y, at.Z) else at
	local made = kitOf()
	local roof = made.Roof[made.NextRoof]
	made.NextRoof = made.NextRoof % #made.Roof + 1
	roof.At.WorldPosition = at
	fxBudget.Emit(roof.Dust, Tune.SHED_DUST, near)
	fxBudget.Emit(roof.Grit, Tune.SHED_GRIT, near)
	local parts = pebbleParts()
	for _ = 1, thrownPieces.Allowed(pieces, Tune.SHED_CHUNKS, distanceTo(near)) do
		thrownPieces.Throw(
			pieces,
			parts[random:NextInteger(2, #parts)],
			(color or boreFx.FloorColor(shed.From)):Lerp(BLACK, random:NextNumber(0, 0.25)),
			at + Vector3.new(random:NextNumber(-5, 5), 0, random:NextNumber(-5, 5)),
			Vector3.new(random:NextNumber(-4, 4), -random:NextNumber(0, 14), random:NextNumber(-4, 4)),
			shed.From.Y
		)
	end
end

local function stepLast()
	for index = #sheds, 1, -1 do
		local shed = sheds[index]
		if clock < shed.At then continue end
		table.remove(sheds, index)
		shedOne(shed)
	end
	for index = #dying, 1, -1 do
		local root = dying[index]
		if clock < root.When then continue end
		table.remove(dying, index)
		siegeFx.Pillar(root.At, COLOR, 0.45)
		siegeFx.Wave(root.At, 13, 0.6, COLOR, 2)
		siegeFx.Glints(root.At + UP * 2, 14, COLOR)
	end
	local since = if darkAt then clock - darkAt else math.huge
	if since > Tune.DARK then
		if darkAt then siegeFx.Tint(0, COLOR) end
		darkAt = nil
		return
	end
	siegeFx.Tint((1 - since / Tune.DARK) ^ 2, COLOR)
end

-- ============================== The frame

-- Once a frame, `dt` seconds of the match on at `scale`. Whoever else draws with meteorFx and siegeFx steps them.
function rootCrystalShow.Step(roots: { [number]: TRoot }, dt: number, scale: number)
	clock += dt
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(pieces, scale)
	if next(roots) ~= nil then coolsUntil = clock + Tune.COOLS end
	if clock > coolsUntil then return end
	boreFx.Step(scale)
	for slot, root in roots do
		if root.State == "Sinking" then stepSink(root) end
		if root.State ~= "Out" then continue end
		roots[slot] = nil
		rootCrystalShow.Free(root)
	end
	stepLast()
end

-- Nothing of a run is left.
function rootCrystalShow.Clear()
	table.clear(sheds)
	table.clear(dying)
	table.clear(stood)
	if darkAt then siegeFx.Tint(0, COLOR) end
	darkAt = nil
end

return rootCrystalShow
