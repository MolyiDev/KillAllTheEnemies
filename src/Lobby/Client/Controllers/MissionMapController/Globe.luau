-- The mission map's planet in the world: this client's own small copy of the lobby's (Workspace.Planet, at SCALE), hung
-- under the station before a lens looking straight down, where the view is cut to in the dark. On it: the
-- crystals' light, one layer a difficulty (ReplicatedStorage.Models.MissionLight, Assets/ui/missionmap/art/game_art.py),
-- the meteors that bring it, each mission's mark on its ground and the picked one's light standing off the planet.
-- Built the first time the map opens and kept out of the world while it is shut. A plain module: init.luau steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local spaceSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spaceSounds)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local Impacts = require(script.Parent.Impacts)
local Turn = require(script.Parent.Turn)

local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FRAME = "rbxassetid://75984748419851",
})
-- Every length here is in studs as designed, times K (Turn's DRAWN: the share the whole scene is drawn at). SCALE: the
-- copy's size against the place's planet.
local K = Turn.Tune.DRAWN
local SCALE = 0.1 * K
local RADIUS = Turn.Tune.RADIUS
-- A mark's thickness, and the steps its width is written in.
local THIN = 0.1 * K
local MARK_STEP = 0.05 * K

local Tune = table.freeze({
	-- How much of the planet is lit at each difficulty, and the seconds a harder one takes to run over it.
	LIT = table.freeze({ 0.17, 0.45, 0.72, 1 }),
	SPREAD = 2,
	SPREAD_DELAY = 0.35,
	HEAT = 0.8,
	-- A layer of light stands this far off the ground, and is never drawn half clear for longer than its cross.
	LIGHT_LIFT = 0.8 * K,
	LIGHT_CROSS = 0.7,
	CLOUDS_TURN = 0.018,
	-- A place's mark on the ground: its width, and the picked one's and how far its echo runs, how often.
	MARK = 7 * K,
	MARK_PICKED = 2.6 * K,
	ECHO_REACH = 19 * K,
	ECHO_SECONDS = 1.5,
	MARK_LIFT = 0.9 * K,
	LIGHT_LENGTH = 62 * K,
	LIGHT_UP = 26 * K,
	PICK_RATE = 9,
	PICK_STRIKE = 0.45,
	-- Each place comes up this long after the last.
	BORN_STAGGER = 0.09,
	BORN = 0.25,
	-- Meteors: one now and then whatever is picked, and as many as ROCKS at once while a harder difficulty runs.
	ROCKS = 10,
	AMBIENT_MIN = 1.1,
	AMBIENT_MAX = 2.2,
	AMBIENT_SECONDS = 0.9,
	BURSTS = 8,
	FACING = 0.35,
	-- The rim's light in the space behind the globe: this far behind its middle, this many times its radius out.
	HALO_BACK = 20 * K,
	HALO_REACH = 2.3,
})
-- The meteors heard from space (Assets/sounds/Review/SpaceMeteors, round 3's picks of 2026-12-18), flat as the screen
-- is: each swells in over its fall, its take ending on its landing (FALL_TAKE s long, its boom coming LATE after the
-- flash), and lands lower and louder the bigger; a harder difficulty's own are HEAVY_FALL and HEAVY_LAND dB over the
-- rest.
local Heard = table.freeze({
	FALL_TAKE = 1.0,
	LATE = 0.06,
	HEAVY_FALL = 3,
	HEAVY_LAND = 3.5,
	SIZE_MID = 1.8,
	SIZE_DB = 2,
	PITCH_TOP = 1.06,
	PITCH_FROM = 1.4,
	PITCH_STEP = 0.12,
})
-- Each difficulty's own sound as it is picked, up or down (Tune.LIT's order), its level in its take; and every bag the
-- map plays, fetched as it opens.
local HEAT_SOUNDS = table.freeze({ "HeatNormal", "HeatHard", "HeatNightmare", "HeatHell" })
local WARMED = table.freeze({ "MeteorFall", "MeteorLand", "HeatNormal", "HeatHard", "HeatNightmare", "HeatHell" })
-- The rim by difficulty, inner and outer, and the ground and the clouds under the light: it stands out more the worse
-- it is.
local RIMS = table.freeze({
	table.freeze({ Color3.fromRGB(150, 220, 255), Color3.fromRGB(90, 170, 255) }),
	table.freeze({ Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 176, 50) }),
	table.freeze({ Color3.fromRGB(214, 176, 255), Color3.fromRGB(150, 84, 255) }),
	table.freeze({ Color3.fromRGB(255, 160, 150), Color3.fromRGB(255, 52, 66) }),
})
local TINTS = table.freeze({
	table.freeze({ Color3.new(1, 1, 1), Color3.new(1, 1, 1) }),
	table.freeze({ Color3.fromRGB(250, 226, 214), Color3.fromRGB(240, 214, 200) }),
	table.freeze({ Color3.fromRGB(206, 176, 226), Color3.fromRGB(190, 158, 214) }),
	table.freeze({ Color3.fromRGB(196, 124, 146), Color3.fromRGB(186, 104, 122) }),
})
-- A meteor's tail, its widest layer first: widths and lengths against its size.
local TAILS = table.freeze({
	{
		Wide = 1.9,
		Long = 1,
		Lift = 0,
		Clear = 0.25,
		Emission = 0.1,
		From = Color3.fromRGB(170, 50, 110),
		To = Color3.fromRGB(58, 18, 120),
	},
	{
		Wide = 1.25,
		Long = 0.8,
		Lift = 0.2,
		Clear = 0.05,
		Emission = 0.7,
		From = Color3.fromRGB(255, 120, 220),
		To = Color3.fromRGB(150, 60, 255),
	},
	{
		Wide = 0.55,
		Long = 0.5,
		Lift = 0.4,
		Clear = 0,
		Emission = 1,
		From = Color3.fromRGB(255, 255, 240),
		To = Color3.fromRGB(255, 170, 160),
	},
})
local FLAT = CFrame.Angles(-math.pi / 2, 0, 0)

type TMark = {
	Out: Vector3,
	Ring: Part,
	RingDecal: Decal,
	Echo: Part,
	EchoDecal: Decal,
	Beams: { { Beam: Beam, Wide: number } },
	-- How lit it is, 0 to 1, eased toward whether it is picked; and its size and its ring's Transparency as last
	-- written (asked instead of the property: a fraction comes back off it as its float32 and never equals the number).
	Lit: number,
	Size: number,
	Faded: number,
}
type TRock = {
	Body: Part,
	Tails: { Beam },
	Out: Vector3,
	Lean: Vector3,
	LandsAt: number,
	Seconds: number,
	Size: number,
	Far: number,
	Long: number,
	Spin: number,
	IsDown: boolean,
	IsHeavy: boolean,
}
type TBurst = { Part: Part, Layers: { { Emitter: ParticleEmitter, Count: number } }, Out: Vector3? }
export type TPlace = { Out: Vector3, Accent: Color3 }
export type TGlobe = {
	Folder: Model,
	Ground: BasePart,
	GroundLook: SurfaceAppearance?,
	Clouds: BasePart,
	CloudsLook: SurfaceAppearance?,
	RimInner: BasePart,
	RimOuter: BasePart,
	Halo: Beam,
	-- By difficulty; empty in a place that was never given them. And how far each is shown as last written (stepLight).
	Lights: { BasePart },
	LightShown: { number },
	Marks: { TMark },
	Ends: Part,
	Rocks: { TRock },
	Free: { TRock },
	Bursts: { TBurst },
	NextBurst: number,
	Clock: number,
	-- The difficulty drawn and the one before it, and when it changed.
	Level: number,
	From: number,
	LevelAt: number,
	Picked: number,
	PickedAt: number,
	BornAt: number,
	NextAmbient: number,
	Random: Random,
	-- Where it was last drawn: at rest only what moves by itself is written.
	Frame: CFrame?,
}

local Globe = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function part(parent: Instance, size: Vector3): Part
	local made = Instance.new("Part")
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Transparency = 1
	made.Size = size
	made.Parent = parent
	return made
end

local function fade(from: number, hold: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(hold, from),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function grow(from: number, to: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(0.25, from + (to - from) * 0.62),
		NumberSequenceKeypoint.new(1, to),
	})
end

local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(made) end
	made.Enabled = false
	made.Rate = 0
	made.LightInfluence = 0
	-- It stays on its ground while the globe turns under it.
	made.LockedToPart = true
	for name, value in props do
		(made :: any)[name] = value
	end
	made.Parent = parent
	return made
end

-- What a meteor does where it lands: a flash, one square ring along the ground, pixels of light thrown up.
local function burstOf(parent: Instance): TBurst
	local holder = part(parent, Vector3.one)
	return {
		Part = holder,
		Layers = {
			{
				Emitter = emitter(holder, Sprites.SOFT, {
					Lifetime = NumberRange.new(0.32, 0.4),
					Speed = NumberRange.new(0),
					Size = grow(15 * K, 4 * K),
					Transparency = fade(0, 0.5),
					Color = ColorSequence.new(Color3.fromRGB(255, 236, 255)),
					LightEmission = 1,
					ZOffset = 3 * K,
				}),
				Count = 1,
			},
			{
				Emitter = emitter(holder, Sprites.FRAME, {
					Lifetime = NumberRange.new(0.6, 0.7),
					Speed = NumberRange.new(0.02 * K),
					Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
					EmissionDirection = Enum.NormalId.Top,
					Size = grow(2 * K, 19 * K),
					Transparency = fade(0, 0.4),
					Color = ColorSequence.new(Color3.fromRGB(255, 210, 255), Color3.fromRGB(150, 60, 255)),
					LightEmission = 0.8,
					ZOffset = 2.4 * K,
				}),
				Count = 1,
			},
			{
				Emitter = emitter(holder, Sprites.BLOCK, {
					Lifetime = NumberRange.new(0.5, 1),
					Speed = NumberRange.new(6 * K, 21 * K),
					SpreadAngle = Vector2.new(60, 60),
					EmissionDirection = Enum.NormalId.Top,
					Drag = 2.2,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1.2 * K),
						NumberSequenceKeypoint.new(0.6, 0.8 * K),
						NumberSequenceKeypoint.new(1, 0),
					}),
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 255)),
						ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 130, 220)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(96, 30, 190)),
					}),
					LightEmission = 0.6,
					ZOffset = 2.6 * K,
				}),
				Count = 14,
			},
		},
		Out = nil,
	}
end

local function attachment(parent: Instance): Attachment
	local made = Instance.new("Attachment")
	made.Parent = parent
	return made
end

-- A place's mark: the house's square frame laid on its ground, an echo of it, and the light the picked one stands.
local function markOf(folder: Instance, holder: Part, place: TPlace): TMark
	local accent = place.Accent
	local function slab(name: string): (Part, Decal)
		local made = part(folder, Vector3.new(Tune.MARK, THIN, Tune.MARK))
		made.Name = name
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Top
		decal.Texture = Sprites.FRAME
		decal.Color3 = accent
		decal.Transparency = 1
		decal.Parent = made
		return made, decal
	end
	local ring, ringDecal = slab("Mark")
	local echo, echoDecal = slab("Echo")
	local beams = {}
	for layer, look in
		{
			{ Wide = 8.4 * K, Clear = 0.72, Color = accent },
			{ Wide = 3 * K, Clear = 0.35, Color = accent },
			{ Wide = 0.8 * K, Clear = 0.1, Color = accent:Lerp(Color3.new(1, 1, 1), 0.6) },
		}
	do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = attachment(holder), attachment(holder)
		beam.Color = ColorSequence.new(look.Color)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, look.Clear),
			NumberSequenceKeypoint.new(0.4, look.Clear + (1 - look.Clear) * 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.LightEmission, beam.LightInfluence = 0.45, 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.ZOffset = layer * 0.1 * K
		beam.Enabled = false
		beam.Parent = folder
		beams[layer] = { Beam = beam, Wide = look.Wide }
	end
	return {
		Out = place.Out,
		Ring = ring,
		RingDecal = ringDecal,
		Echo = echo,
		EchoDecal = echoDecal,
		Beams = beams,
		Lit = 0,
		Size = 0,
		Faded = ringDecal.Transparency,
	}
end

-- A copy of the place's planet with everything that stands on it, out of the world. nil in a place without one.
function Globe.New(places: { TPlace }): TGlobe?
	local planet = Workspace:FindFirstChild("Planet")
	if not planet then return nil end
	local folder = Instance.new("Model")
	folder.Name = "MissionMap"
	local models = ReplicatedStorage:FindFirstChild("Models")
	local kept = if models then models:FindFirstChild("MissionLight") else nil
	local copies: { [string]: BasePart } = {}
	for _, piece in planet:GetChildren() do
		if not piece:IsA("BasePart") then continue end
		-- The map's own ground and sky: the dig's island drawn big enough for the missions on it, where the planet itself
		-- has a speck of sand (Assets/models/Lobby/Planet/isle.py).
		local own = if kept then kept:FindFirstChild(`Map{piece.Name}`) else nil
		local copy = (own or piece):Clone() :: BasePart
		copy.Name = piece.Name
		copy.Size = piece.Size * SCALE
		copy.Parent = folder
		copies[piece.Name] = copy
	end
	local ground, clouds = copies.Globe, copies.Clouds
	local inner, outer = copies.RimInner, copies.RimOuter
	if not ground or not clouds or not inner or not outer then return nil end
	-- Closer over its small ground than the place's are: they are seen from the side here.
	clouds.Size = Vector3.one * (RADIUS * 2 + 3 * K)

	local lights: { BasePart } = {}
	if kept then
		for level in Tune.LIT do
			local layer = kept:FindFirstChild(`Light{level}`)
			if not layer or not layer:IsA("BasePart") then continue end
			local copy = layer:Clone()
			copy.Size = Vector3.one * (RADIUS + Tune.LIGHT_LIFT) * 2
			copy.Transparency = 1
			copy.Parent = folder
			lights[level] = copy
		end
	end

	-- Beams' ends: attachments of one part at the world's middle, placed in the world.
	local holder = part(folder, Vector3.one)
	holder.Name = "Ends"
	holder.CFrame = CFrame.identity
	local halo = Instance.new("Beam")
	halo.Name = "Halo"
	halo.Texture = Sprites.SOFT
	halo.TextureMode = Enum.TextureMode.Stretch
	halo.TextureLength, halo.TextureSpeed = 1, 0
	halo.Attachment0, halo.Attachment1 = attachment(holder), attachment(holder)
	halo.Width0, halo.Width1 = 2 * RADIUS * Tune.HALO_REACH, 2 * RADIUS * Tune.HALO_REACH
	halo.FaceCamera = true
	halo.Segments = 1
	halo.LightEmission, halo.LightInfluence = 1, 0
	halo.Transparency = NumberSequence.new(0.1)
	halo.Parent = folder
	local marks = table.create(#places)
	for index, place in places do
		marks[index] = markOf(folder, holder, place)
	end
	local bursts = table.create(Tune.BURSTS)
	for index = 1, Tune.BURSTS do
		bursts[index] = burstOf(folder)
	end

	return {
		Folder = folder,
		Ground = ground,
		GroundLook = ground:FindFirstChildOfClass("SurfaceAppearance"),
		Clouds = clouds,
		CloudsLook = clouds:FindFirstChildOfClass("SurfaceAppearance"),
		RimInner = inner,
		RimOuter = outer,
		Halo = halo,
		Lights = lights,
		LightShown = {},
		Marks = marks,
		Ends = holder,
		Rocks = {},
		Free = {},
		Bursts = bursts,
		NextBurst = 1,
		Clock = 0,
		Level = 1,
		From = 1,
		LevelAt = -math.huge,
		Picked = 1,
		PickedAt = -math.huge,
		BornAt = 0,
		NextAmbient = 0,
		Random = Random.new(),
		Frame = nil,
	}
end

local function rockOf(globe: TGlobe): TRock
	local body = part(globe.Folder, Vector3.one)
	body.Name = "Meteor"
	body.Material = Enum.Material.Neon
	body.Color = Color3.fromRGB(255, 196, 255)
	local tails = table.create(#TAILS)
	for index, look in TAILS do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = attachment(globe.Ends), attachment(globe.Ends)
		beam.Color = ColorSequence.new(look.From, look.To)
		beam.LightEmission, beam.LightInfluence = look.Emission, 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.ZOffset = look.Lift * K
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, look.Clear),
			NumberSequenceKeypoint.new(0.5, look.Clear + 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Enabled = false
		beam.Parent = globe.Folder
		tails[index] = beam
	end
	return {
		Body = body,
		Tails = tails,
		Out = Vector3.yAxis,
		Lean = Vector3.zero,
		LandsAt = 0,
		Seconds = 1,
		Size = 1,
		Far = 0,
		Long = 0,
		Spin = 0,
		IsDown = false,
		IsHeavy = false,
	}
end

-- A meteor on its way to `out` (the globe's frame), landing at `landsAt`.
local function drop(globe: TGlobe, out: Vector3, landsAt: number, seconds: number, size: number, isHeavy: boolean)
	if #globe.Rocks >= math.max(math.floor(Tune.ROCKS * fxBudget.Scale()), 3) then return end
	local rock = table.remove(globe.Free) or rockOf(globe)
	local random = globe.Random
	rock.Out, rock.LandsAt, rock.Seconds, rock.Size = out, landsAt, seconds, size
	-- From over it to nearly along the ground, and always off the lens's side of the sky.
	rock.Lean = Vector3.new(random:NextNumber(-0.9, 0.9), random:NextNumber(0.1, 1), random:NextNumber(0.1, 0.5))
	rock.Far = random:NextNumber(90, 150) * K
	rock.Long = random:NextNumber(23, 38)
	rock.Spin = random:NextNumber(2, 5)
	rock.IsDown = false
	rock.IsHeavy = isHeavy
	table.insert(globe.Rocks, rock)
	local left = landsAt - globe.Clock + Heard.LATE
	spaceSounds.Play("MeteorFall", if isHeavy then Heard.HEAVY_FALL else 0, 1, math.max(0, Heard.FALL_TAKE - left))
end

-- The share of the planet lit now.
local function shareOf(globe: TGlobe): number
	local from, to = Tune.LIT[globe.From], Tune.LIT[globe.Level]
	local t = math.clamp((globe.Clock - globe.LevelAt - Tune.SPREAD_DELAY) / Tune.SPREAD, 0, 1)
	return from + (to - from) * t
end

-- The rim, the ground and the clouds `heat` of the way from one difficulty's colours to another's.
local function tint(globe: TGlobe, from: number, to: number, heat: number)
	globe.RimInner.Color = RIMS[from][1]:Lerp(RIMS[to][1], heat)
	local outer = RIMS[from][2]:Lerp(RIMS[to][2], heat)
	globe.RimOuter.Color = outer
	globe.Halo.Color = ColorSequence.new(outer)
	if globe.GroundLook then globe.GroundLook.Color = TINTS[from][1]:Lerp(TINTS[to][1], heat) end
	if globe.CloudsLook then globe.CloudsLook.Color = TINTS[from][2]:Lerp(TINTS[to][2], heat) end
end

-- The map opens: `level` drawn at once, place `picked` lit, every mark coming up from `delay` on.
function Globe.Open(globe: TGlobe, level: number, picked: number, delay: number)
	globe.Level, globe.From, globe.LevelAt = level, level, -math.huge
	globe.Picked, globe.PickedAt = picked, globe.Clock + delay
	globe.BornAt = globe.Clock + delay
	globe.NextAmbient = globe.Clock + delay + Tune.AMBIENT_MIN
	for _, mark in globe.Marks do
		mark.Lit = 0
	end
	globe.Frame = nil
	tint(globe, level, level, 1)
	globe.Folder.Parent = Workspace
	spaceSounds.Warm(WARMED)
end

function Globe.Shut(globe: TGlobe)
	for _, rock in globe.Rocks do
		rock.Body.Transparency = 1
		for _, beam in rock.Tails do
			beam.Enabled = false
		end
		table.insert(globe.Free, rock)
	end
	table.clear(globe.Rocks)
	for _, burst in globe.Bursts do
		burst.Out = nil
		for _, layer in burst.Layers do
			layer.Emitter:Clear()
		end
	end
	globe.Folder.Parent = nil
	spaceSounds.StopAll()
end

function Globe.Pick(globe: TGlobe, picked: number)
	if picked == globe.Picked then return end
	globe.Picked, globe.PickedAt = picked, globe.Clock
end

-- The planet goes to difficulty `level`: a harder one brings meteors down where its light is about to run. `turn` is
-- the globe's, so they fall on the side that shows.
function Globe.Heat(globe: TGlobe, level: number, turn: CFrame)
	if level == globe.Level or not Tune.LIT[level] then return end
	local from, to = shareOf(globe), Tune.LIT[level]
	globe.From, globe.Level, globe.LevelAt = globe.Level, level, globe.Clock
	spaceSounds.Play(HEAT_SOUNDS[level], 0, 1)
	if to <= from then return end
	local random = globe.Random
	local count = 0
	for _, impact in Impacts do
		local out, at = impact.Out, impact.At
		if at <= from or at > to or turn:VectorToWorldSpace(out).Z < Tune.FACING then continue end
		count += 1
		if count % 5 ~= 1 then continue end
		local lands = globe.Clock + Tune.SPREAD_DELAY + Tune.SPREAD * (at - from) / (to - from)
		drop(globe, out, lands, random:NextNumber(0.55, 0.85), random:NextNumber(1.5, 2.5), true)
	end
end

local function stepLight(globe: TGlobe, frame: CFrame, hasMoved: boolean)
	local since = globe.Clock - globe.LevelAt
	local heat = smooth(since / Tune.HEAT)
	if globe.From ~= globe.Level then tint(globe, globe.From, globe.Level, heat) end
	-- The new layer comes up as its meteors land, over the old one, which then goes.
	local cross = smooth((since - Tune.SPREAD_DELAY - Tune.SPREAD * 0.35) / Tune.LIGHT_CROSS)
	for level, layer in globe.Lights do
		local shown = 0
		if level == globe.Level then
			shown = if globe.From == level then 1 else cross
		elseif level == globe.From then
			shown = if globe.From > globe.Level then 1 - cross elseif cross < 1 then 1 else 0
		end
		-- Asked of the number written, never the property: a fraction comes back off it as its float32.
		local was = globe.LightShown[level] or 0
		local isNew = was == 0 and shown > 0
		if shown ~= was then
			globe.LightShown[level] = shown
			layer.Transparency = 1 - shown
		end
		if shown > 0 and (hasMoved or isNew) then layer.CFrame = frame end
	end
	if cross >= 1 and heat >= 1 then globe.From = globe.Level end
end

local function stepMarks(globe: TGlobe, frame: CFrame, up: Vector3, dt: number, hasMoved: boolean)
	local clock = globe.Clock
	for index, mark in globe.Marks do
		local out = frame:VectorToWorldSpace(mark.Out)
		local at = frame.Position + out * (RADIUS + Tune.MARK_LIFT)
		local spot = CFrame.lookAt(at, at + out, up) * FLAT
		local isPicked = index == globe.Picked and clock > globe.BornAt
		mark.Lit += ((if isPicked then 1 else 0) - mark.Lit) * math.min(1, dt * Tune.PICK_RATE)
		local born = smooth((clock - globe.BornAt - Tune.BORN_STAGGER * (index - 1)) / Tune.BORN)
		local size = math.round((Tune.MARK + Tune.MARK_PICKED * mark.Lit) / MARK_STEP) * MARK_STEP
		if size ~= mark.Size then
			mark.Size = size
			mark.Ring.Size = Vector3.new(size, THIN, size)
		end
		if hasMoved then mark.Ring.CFrame = spot end
		local faded = 1 - born
		if faded ~= mark.Faded then
			mark.Faded = faded
			mark.RingDecal.Transparency = faded
		end
		local wave = ((clock - globe.PickedAt) % Tune.ECHO_SECONDS) / Tune.ECHO_SECONDS
		if not isPicked then
			if mark.EchoDecal.Transparency ~= 1 then mark.EchoDecal.Transparency = 1 end
		else
			mark.EchoDecal.Transparency = 1 - born * (1 - wave)
			local spread = size + Tune.ECHO_REACH * (1 - (1 - wave) ^ 3)
			mark.Echo.Size = Vector3.new(spread, THIN, spread)
			mark.Echo.CFrame = spot
		end
		local isStanding = mark.Lit > 0.02 and born > 0
		local strike = math.max(0, 1 - (clock - globe.PickedAt) / Tune.PICK_STRIKE)
		for _, beam in mark.Beams do
			if beam.Beam.Enabled ~= isStanding then beam.Beam.Enabled = isStanding end
			if not isStanding then continue end
			beam.Beam.Width0 = beam.Wide * mark.Lit * (1 + 1.6 * strike * strike)
			beam.Beam.Width1 = beam.Beam.Width0 * 1.25
			local foot, tip = beam.Beam.Attachment0, beam.Beam.Attachment1
			if not foot or not tip then continue end
			foot.WorldPosition = frame.Position + out * RADIUS
			tip.WorldPosition = frame.Position
				+ out * (RADIUS + Tune.LIGHT_LENGTH * mark.Lit)
				+ up * Tune.LIGHT_UP * mark.Lit
		end
	end
end

local function land(globe: TGlobe, rock: TRock)
	rock.IsDown = true
	local db = (if rock.IsHeavy then Heard.HEAVY_LAND else 0) + (rock.Size - Heard.SIZE_MID) * Heard.SIZE_DB
	spaceSounds.Play("MeteorLand", db, Heard.PITCH_TOP - (rock.Size - Heard.PITCH_FROM) * Heard.PITCH_STEP)
	rock.Body.Transparency = 1
	local burst = globe.Bursts[globe.NextBurst]
	globe.NextBurst = globe.NextBurst % #globe.Bursts + 1
	burst.Out = rock.Out
	-- Scenery far from where the player stands: its place for the budget is the view's own focus.
	local camera = Workspace.CurrentCamera
	local focus = if camera then camera.Focus.Position else nil
	for _, layer in burst.Layers do
		fxBudget.Emit(layer.Emitter, layer.Count, focus)
	end
end

local function stepRocks(globe: TGlobe, lens: CFrame, frame: CFrame)
	local clock = globe.Clock
	for index = #globe.Rocks, 1, -1 do
		local rock = globe.Rocks[index]
		-- Its Size is as designed: it is heard by it.
		local size = rock.Size * K
		local out = frame:VectorToWorldSpace(rock.Out)
		local ground = frame.Position + out * (RADIUS + 0.8 * K)
		local way = (out * 0.7 + lens:VectorToWorldSpace(rock.Lean)).Unit
		local left = rock.LandsAt - clock
		local u = left / rock.Seconds
		if left <= 0 and not rock.IsDown then land(globe, rock) end
		local at = ground + way * rock.Far * math.max(u, 0)
		local tail = if rock.IsDown then math.max(0, 1 + left / 0.25) else math.min(1, (1 - u) * 6)
		local isShown = u < 1 and tail > 0
		if not rock.IsDown and isShown then
			rock.Body.Transparency = 0
			rock.Body.Size = Vector3.one * size
			rock.Body.CFrame = CFrame.new(at) * CFrame.Angles(clock * rock.Spin, clock * rock.Spin * 0.7, 0)
		end
		for n, beam in rock.Tails do
			local look = TAILS[n]
			if beam.Enabled ~= isShown then beam.Enabled = isShown end
			local from, to = beam.Attachment0, beam.Attachment1
			if not isShown or not from or not to then continue end
			beam.Width0, beam.Width1 = look.Wide * size, 0
			from.WorldPosition = at - way * size * 0.4
			to.WorldPosition = at + way * rock.Long * look.Long * tail * size / 2
		end
		if rock.IsDown and tail <= 0 then
			table.remove(globe.Rocks, index)
			table.insert(globe.Free, rock)
		end
	end
	for _, burst in globe.Bursts do
		local out = burst.Out
		if not out then continue end
		local way = frame:VectorToWorldSpace(out)
		local at = frame.Position + way * (RADIUS + 1 * K)
		burst.Part.CFrame = CFrame.lookAt(at, at + way, lens.UpVector) * FLAT
	end
end

-- Once a frame while the map is open: the globe hung before `lens` as `view` has it.
function Globe.Step(globe: TGlobe, lens: CFrame, view: Turn.TView, dt: number)
	globe.Clock += dt
	local frame = CFrame.new(lens * view.Offset) * lens.Rotation * view.Turn
	local hasMoved = frame ~= globe.Frame
	globe.Clouds.CFrame = frame * CFrame.Angles(globe.Clock * Tune.CLOUDS_TURN, 0, 0)
	if hasMoved then
		globe.Frame = frame
		globe.Ground.CFrame = frame
		globe.RimInner.CFrame = frame
		globe.RimOuter.CFrame = frame
		local foot, tip = globe.Halo.Attachment0, globe.Halo.Attachment1
		if foot and tip then
			local behind = frame.Position + lens.LookVector * Tune.HALO_BACK
			local reach = lens.UpVector * RADIUS * Tune.HALO_REACH
			foot.WorldPosition = behind - reach
			tip.WorldPosition = behind + reach
		end
	end
	stepLight(globe, frame, hasMoved)
	stepMarks(globe, frame, lens.UpVector, dt, hasMoved)

	-- One now and then, whatever is picked: it is still coming down.
	if globe.Clock >= globe.NextAmbient then
		local random = globe.Random
		globe.NextAmbient = globe.Clock + random:NextNumber(Tune.AMBIENT_MIN, Tune.AMBIENT_MAX)
		local share = shareOf(globe)
		for _ = 1, 40 do
			local impact = Impacts[random:NextInteger(1, #Impacts)]
			if impact.At > share or view.Turn:VectorToWorldSpace(impact.Out).Z < Tune.FACING then continue end
			local seconds = Tune.AMBIENT_SECONDS
			drop(globe, impact.Out, globe.Clock + seconds, seconds, random:NextNumber(1.4, 2), false)
			break
		end
	end
	stepRocks(globe, lens, frame)
end

return Globe
