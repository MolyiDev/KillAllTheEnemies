-- The Boombox as it is seen, in the house look (VFX.md 30: glowing pixels, square rings). Sound has no element's colour
-- (VFX.md 46), so its mark is a party's lights: each beat takes the next lamp round the speakers (LAMPS, once round the
-- colour wheel) and every hued layer is tinted to it; the drop is every lamp at once. Each beat is drawn as sound is:
-- one unbroken line of light runs out over the floor from the holder's feet with the beat's front (BoomboxCore), a
-- sound wave whose crests settle into the true circle at its reach, and an equaliser's spectrum stands on it, jumping
-- on the beat and bouncing as it falls; the blow is dealt a little past it (BoomboxCore's GRACE), never short of it.
-- The beat thumps under the feet, rings and notes puff out of each speaker and the end radiators, every body it hits
-- throws a note, and the box's light flashes its lamp's colour over everything round it. The drop throws three rings, a white-hot burst with the explosion's glow in every colour, disco
-- pixels, a fountain of notes and a wide pool of light. At rest a note drifts off the box now and then, more through the
-- drop's build. Sizes in first person are CLOSE_SCALE (VFX.md 46).
-- The look is on templates at ReplicatedStorage.Effects.BoomboxFx, a place instance, not Rojo, made by
-- Assets/effects/boombox (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
local heldRide = require(script.Parent.heldRide)
local kitLayers = require(script.Parent.kitLayers)
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local TData = require(ReplicatedStorage.Types.TData)

local boomboxFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "BoomboxFx"
local HOT = Color3.fromRGB(255, 248, 215)
-- The lamps round a speaker (make_boombox.py's LAMPS), once round the colour wheel: a beat's colour is the next.
local LAMPS = table.freeze({
	Color3.fromRGB(176, 104, 255),
	Color3.fromRGB(240, 88, 232),
	Color3.fromRGB(255, 84, 132),
	Color3.fromRGB(255, 150, 46),
	Color3.fromRGB(255, 226, 70),
	Color3.fromRGB(116, 232, 92),
	Color3.fromRGB(72, 138, 255),
	Color3.fromRGB(112, 96, 255),
})
-- The layers tinted to a beat's lamp, by template (the rest keep their own colours).
local HUED = table.freeze({
	Thump = { "Wash", "Frame", "Pixels" },
	Speaker = { "RingA", "RingB", "Pixels", "Notes" },
	Bass = { "Ring", "Pixels" },
	Struck = { "Notes", "Pixels" },
})
-- Layers drawn in the lamp's deep tone, unlit, among its bright ones (VFX.md 68), tinted per lamp as the rest are.
local SHADED = table.freeze({ Thump = { "Shade" }, Speaker = { "Shade" } })
-- A ring is drawn through this many points round its circle, each pair joined by a straight Beam: at the drop's 16
-- studs a side is 0.08 studs off the true circle (24 drew its corners).
local POINTS = 32
local TAU = 2 * math.pi
-- Its layers (Beams in the kit), each one Beam a side: lying on the floor, a band of the lamp's light, the lamp's line
-- and a white-hot core; standing on the line, the spectrum, a band of the lamp's light and its hot top edge.
local FLOOR_LAYERS = table.freeze({ "RingGlow", "RingLine", "RingCore" })
local WALL_LAYERS = table.freeze({ "RingBand", "RingCap" })
-- A copy of a hued template a lamp can be thrown from this many places in one frame (kitLayers' COPIES).
local HUED_COPIES = 8

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	-- A third of a beat's pixels in the lamp's deep tone: swapped, not added (a beat is every shot).
	THUMP = {
		Wash = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
	},
	SPEAKER = {
		RingA = NumberRange.new(1, 1),
		RingB = NumberRange.new(1, 1),
		Pixels = NumberRange.new(3, 5),
		Notes = NumberRange.new(1, 1),
	},
	SPEAKER_DROP = {
		RingA = NumberRange.new(1, 1),
		RingB = NumberRange.new(1, 1),
		Pixels = NumberRange.new(6, 9),
		Shade = NumberRange.new(3, 4),
		Notes = NumberRange.new(3, 4),
	},
	BASS = { Ring = NumberRange.new(1, 1), Pixels = NumberRange.new(2, 3) },
	DROP = {
		Core = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(14, 18),
		DarkRays = NumberRange.new(7, 9),
		Streaks = NumberRange.new(14, 20),
		Glints = NumberRange.new(10, 14),
		Disco = NumberRange.new(16, 20),
		Shade = NumberRange.new(7, 9),
		Notes = NumberRange.new(6, 8),
	},
	DROP_FLOOR = {
		Wash = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Dust = NumberRange.new(6, 9),
		Stain = NumberRange.new(1, 1),
	},
	-- The drop bursts this high over the feet (its heart at the chest), and its speakers' rings grow this much.
	DROP_HEIGHT = 1.5,
	DROP_SPEAKER = 1.5,
	-- The rings: the floor's line this high over the floor, shown once the front is FROM out (in first person
	-- CLOSE_FROM, out of the eye's way), lingering LINGER at the reach as it fades. A drop throws DROP_RINGS rings, each
	-- DROP_ECHO behind the last in the next lamp; only the first stands a spectrum, the others are its echoes.
	FLOOR_HEIGHT = 0.12,
	FROM = 1.2,
	CLOSE_FROM = 3,
	LINGER = 0.18,
	DROP_RINGS = 3,
	DROP_ECHO = 0.06,
	-- The line is a sound wave: WAVE_LOBES crests round it, WAVE studs out and in as it leaves, settling into the true
	-- circle at its reach (where a hit is judged by eye), the crests running round at WAVE_SPIN radians a second.
	WAVE = 0.45,
	WAVE_LOBES = 5,
	WAVE_SPIN = 9,
	-- The spectrum standing on it, an equaliser's bars run together into one band: every point jumps to its own peak
	-- on the beat (the bass side of the ring tallest, mirrored so the circle has no seam: VFX.md 57), dips and bounces
	-- back by BOUNCE_SHARE at its own pace round BOUNCE radians a second, as a meter's bars do, and falls as the ring's
	-- life to the power WALL_FALL runs out (it stands while the ring runs, and drops through the linger). WALL_HEIGHT studs at the tallest, DROP_WALL times that on the drop.
	WALL_HEIGHT = 2.3,
	DROP_WALL = 1.5,
	BOUNCE = 50,
	BOUNCE_SHARE = 0.45,
	WALL_FALL = 2.2,
	-- Each body a beat hits throws a note of the beat's lamp (a kill more), at most STRUCK_MOST a frame.
	STRUCK = { Notes = NumberRange.new(1, 1), Pixels = NumberRange.new(2, 3) },
	STRUCK_KILL = { Notes = NumberRange.new(2, 2), Pixels = NumberRange.new(4, 6) },
	STRUCK_MOST = 8,
	-- First person draws the bursts near the eye this much smaller (VFX.md 46).
	CLOSE_SCALE = 0.5,
	-- The box's light: its reach (studs), its glow's share as Brightness, held to MOST.
	LIGHT_RANGE = 24,
	LIGHT_SHARE = 0.14,
	LIGHT_MOST = 0.34,
	-- Notes off the box at rest and through the build, a second.
	IDLE_RATE = 0.7,
	BUILD_RATE = 3.5,
})

-- Each point's place along the line's wave (radians), WAVE_LOBES crests round the circle.
local CRESTS = table.create(POINTS)
for index = 1, POINTS do
	CRESTS[index] = (index - 1) * TAU / POINTS * Tune.WAVE_LOBES
end

-- A ring out from `Feet`, its front at BoomboxCore.Front of its age, `BeatAt` on the caller's clock (the place's: the
-- match's runs on its time scale, as the server's front does), out to `Radius`. Its points' Attachments: on the floor
-- (+X round the circle, +Y out of it: a lying ribbon's width), and at the spectrum's top (+Y up: a standing ribbon's
-- width, half of it under the floor, so its hot edge rides the top).
type TRing = {
	Floor: { Attachment },
	Wall: { Attachment },
	FloorBeams: { Beam },
	WallBeams: { Beam },
	-- Each layer's sides by its name, and what each fades from (its template's see-through).
	Layers: { [string]: { Beam } },
	Clear: { [string]: number },
	-- This beat: each point's way out, its share of the spectrum's height and how fast it bounces, the height now.
	Outs: { Vector3 },
	Peaks: { number },
	Rates: { number },
	Heights: { number },
	Feet: Vector3,
	Radius: number,
	Height: number,
	Spin: number,
	BeatAt: number,
	From: number,
	HasWall: boolean,
	IsOn: boolean,
}

-- What a holder's box carries: an Attachment placed on it each frame, on a carrier riding the Handle, with the idle
-- notes and the light.
type THolder = { Carrier: Weld, Attachment: Attachment, Notes: ParticleEmitter?, Light: PointLight, Rate: number }

local kit = kitLayers.New({ Wash = true, Frame = true })
local rings: { TRing } = {}
local spareRings: { TRing } = {}
local holders: { [any]: THolder } = {}
-- Each template's copy tinted to each lamp, so the particles of one beat keep their colour while the next beat's are
-- thrown (an emitter's Color colours every particle it has out).
local huedCopies: { [string]: { TLayers } } = {}
local random = Random.new()
-- Notes thrown off struck bodies since the last Step.
local struckCount = 0
-- The clock the last Step was given.
local steppedAt = 0

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- The lamp of beat number `count`.
function boomboxFx.Lamp(count: number): Color3
	return LAMPS[(count - 1) % #LAMPS + 1]
end

-- The deep tone of a lamp's colour (VFX.md 68, the kits' deep_of): its own hue, saturated, `value` as light; warm
-- light cooling toward red.
local function deepOf(color: Color3, value: number): Color3
	local hue, saturation, brightness = color:ToHSV()
	if saturation > 0.15 then saturation = math.clamp(saturation, 0.72, 0.88) end
	if hue < 75 / 360 then
		hue *= 0.65
	end
	return Color3.fromHSV(hue, saturation, brightness * value)
end

-- `color` from white-hot, ending in its own deep tone while still solid (VFX.md 68: a ramp ends dark, never pale).
local function cooling(color: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, HOT),
		ColorSequenceKeypoint.new(0.12, color),
		ColorSequenceKeypoint.new(0.55, color),
		ColorSequenceKeypoint.new(1, deepOf(color, 0.6)),
	})
end

-- A lamp's deep tone to its dark: an unlit Shade layer's colour.
local function shaded(color: Color3): ColorSequence
	return ColorSequence.new(deepOf(color, 0.6), deepOf(color, 0.37))
end

-- A copy of template `name` tinted to lamp `lamp` at `size` (1, or first person's CLOSE_SCALE), put at `at` with +Y
-- along `up`, this frame's own as kitLayers.Place's are (two woofers in one lamp both draw); nil while the place lacks
-- it.
local function placeHued(name: string, lamp: number, at: Vector3, up: Vector3, size: number): TLayers?
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
	if not template then return nil end
	local key = `{name}{size}:{lamp}`
	local copies = huedCopies[key]
	if not copies then
		copies = {}
		huedCopies[key] = copies
	end
	local turn = (kit.Turns[key] or 0) + 1
	kit.Turns[key] = turn
	local slot = (turn - 1) % HUED_COPIES + 1
	local layers = copies[slot]
	if not layers then
		layers = kitLayers.CopyOf(kit, template, size)
		local sequence = cooling(LAMPS[lamp])
		for _, layer in HUED[name] or {} do
			local emitter = layers.Emitters[layer]
			if emitter then emitter.Color = sequence end
		end
		local deep = shaded(LAMPS[lamp])
		for _, layer in SHADED[name] or {} do
			local emitter = layers.Emitters[layer]
			if emitter then emitter.Color = deep end
		end
		copies[slot] = layers
	end
	layers.Attachment.CFrame = kitLayers.Aimed(at, up)
	return layers
end

local function burst(layers: TLayers?, counts: { [string]: NumberRange })
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- Template `name` (its own colours) at `at` with +Y along `up`, grown to `size`; nil while the place lacks it.
local function place(name: string, at: Vector3, up: Vector3, size: number): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size, at, up)
end

-- ================================================================ The rings

-- The kit's Beams by name, or nil while the place lacks any of them.
local function ringTemplates(): { [string]: Beam }?
	local folder = templates()
	if not folder then return nil end
	local found = {}
	for _, names in { FLOOR_LAYERS, WALL_LAYERS } do
		for _, name in names do
			local template = folder:FindFirstChild(name)
			if not template or not template:IsA("Beam") then return nil end
			found[name] = template
		end
	end
	return found
end

-- Template `template`'s sides round `points`, each joining a point to the next, into `all`.
local function laySides(template: Beam, points: { Attachment }, all: { Beam }): { Beam }
	local sides = table.create(POINTS)
	for index = 1, POINTS do
		local beam = template:Clone()
		beam.Attachment0 = points[index]
		beam.Attachment1 = points[index % POINTS + 1]
		beam.Enabled = false
		beam.Parent = Workspace.Terrain
		sides[index] = beam
		all[#all + 1] = beam
	end
	return sides
end

-- A ring lying unlit, or nil while the place lacks the kit.
local function buildRing(): TRing?
	local found = ringTemplates()
	if not found then return nil end

	local floor, wall = table.create(POINTS), table.create(POINTS)
	for index = 1, POINTS do
		local onFloor, onWall = Instance.new("Attachment"), Instance.new("Attachment")
		onFloor.Parent = Workspace.Terrain
		onWall.Parent = Workspace.Terrain
		floor[index] = onFloor
		wall[index] = onWall
	end

	local floorBeams, wallBeams = {}, {}
	local layers, clear = {}, {}
	for _, name in FLOOR_LAYERS do
		layers[name] = laySides(found[name], floor, floorBeams)
	end
	for _, name in WALL_LAYERS do
		layers[name] = laySides(found[name], wall, wallBeams)
	end
	for name, template in found do
		clear[name] = template.Transparency.Keypoints[1].Value
	end
	return {
		Floor = floor,
		Wall = wall,
		FloorBeams = floorBeams,
		WallBeams = wallBeams,
		Layers = layers,
		Clear = clear,
		Outs = table.create(POINTS, Vector3.xAxis),
		Peaks = table.create(POINTS, 0),
		Rates = table.create(POINTS, 1),
		Heights = table.create(POINTS, 0),
		Feet = Vector3.zero,
		Radius = 0,
		Height = 0,
		Spin = 0,
		BeatAt = 0,
		From = Tune.FROM,
		HasWall = false,
		IsOn = false,
	}
end

-- Every layer of `ring` in `color` (its core and top edge white-hot toward it), each at its own see-through.
local function paint(ring: TRing, color: Color3)
	local hot = ColorSequence.new(color:Lerp(HOT, 0.35))
	local lamp = ColorSequence.new(color)
	for name, sides in ring.Layers do
		local sequence = if name == "RingCore" or name == "RingCap" then hot else lamp
		local clear = NumberSequence.new(ring.Clear[name])
		for _, beam in sides do
			beam.Color = sequence
			beam.Transparency = clear
			beam.Enabled = false
		end
	end
end

-- This beat's spectrum on `ring`: its bass side turned a random way, each band's peak and pace drawn once and mirrored
-- round the circle, so it has no seam; `isDrop` all bass.
local function tune(ring: TRing, isDrop: boolean)
	local turn = random:NextNumber() * TAU
	local half = POINTS // 2
	local outs, peaks, rates = ring.Outs, ring.Peaks, ring.Rates
	for band = 0, half do
		local treble = band / half
		local tilt = if isDrop then 1 - 0.3 * treble else 1 - 0.6 * treble
		local peak = tilt * (0.55 + 0.45 * random:NextNumber())
		local rate = 0.7 + 0.6 * random:NextNumber()
		peaks[band + 1] = peak
		rates[band + 1] = rate
		-- Its mirror round the circle (the first and the middle bands are their own).
		local mirror = POINTS - band + 1
		if mirror > POINTS then continue end
		peaks[mirror] = peak
		rates[mirror] = rate
	end
	for index = 1, POINTS do
		local angle = turn + (index - 1) * TAU / POINTS
		outs[index] = Vector3.new(math.cos(angle), 0, math.sin(angle))
	end
	ring.Spin = random:NextNumber() * TAU
end

-- A ring out from the holder's `feet` to `radius`, in lamp `color`, its front starting `delay` seconds after `now`;
-- `hasWall` false for the drop's echoes.
local function startRing(
	feet: Vector3,
	radius: number,
	color: Color3,
	delay: number,
	isClose: boolean,
	now: number,
	isDrop: boolean,
	hasWall: boolean
)
	local ring = table.remove(spareRings) or buildRing()
	if not ring then return end
	ring.Feet = feet
	ring.Radius = radius
	ring.BeatAt = now + delay
	ring.From = if isClose then Tune.CLOSE_FROM else Tune.FROM
	-- In first person its foot is under the eye: drawn as tall, the drop's stood across the screen's bottom.
	ring.Height = Tune.WALL_HEIGHT * (if isDrop then Tune.DROP_WALL else 1) * (if isClose then Tune.CLOSE_SCALE else 1)
	ring.HasWall = hasWall
	ring.IsOn = false
	paint(ring, color)
	tune(ring, isDrop)
	rings[#rings + 1] = ring
end

-- A beat of `count` (BoomboxCore.Ring's reach for a gun of `radius`, `gun` as its holder has it): its ring, or the
-- drop's and its echoes, run out from the holder's `feet` from `now` (the clock Step is given), as the server's front
-- does.
function boomboxFx.Ring(feet: Vector3, count: number, radius: number, isClose: boolean, now: number, gun: TData.TGun?)
	local reach = BoomboxCore.Ring(count, radius, 1, gun)
	if not BoomboxCore.IsDrop(count, gun) then
		startRing(feet, reach, boomboxFx.Lamp(count), 0, isClose, now, false, true)
		return
	end
	for index = 0, Tune.DROP_RINGS - 1 do
		local color = boomboxFx.Lamp(count + index * 3)
		startRing(feet, reach, color, index * Tune.DROP_ECHO, isClose, now, true, index == 0)
	end
end

-- Builds one of the rings a drop takes, if any is still to build: 160 Beams each, so whoever knows a drop is coming asks
-- once a frame ahead of it (all three in the drop's own frame were 4 ms on a PC).
function boomboxFx.WarmDrop()
	if #spareRings >= Tune.DROP_RINGS then return end
	local ring = buildRing()
	if ring then spareRings[#spareRings + 1] = ring end
end

-- The drop's rings alone, out to `reach` from `feet` now, for whoever has no box (the disco's).
function boomboxFx.DropRings(feet: Vector3, reach: number, isClose: boolean)
	local every = BoomboxCore.Tune.DROP_EVERY
	boomboxFx.Ring(feet, every, reach / BoomboxCore.Tune.DROP_RADIUS, isClose, steppedAt)
end

local function show(ring: TRing, isOn: boolean)
	ring.IsOn = isOn
	for _, beam in ring.FloorBeams do
		beam.Enabled = isOn
	end
	local isWallOn = isOn and ring.HasWall
	for _, beam in ring.WallBeams do
		beam.Enabled = isWallOn
	end
end

-- One ring's frame; false once it is done.
local function stepRing(ring: TRing, now: number): boolean
	local age = now - ring.BeatAt
	local front = BoomboxCore.Front(age)
	local reach = ring.Radius
	local linger = (front - reach) / BoomboxCore.Tune.RING_SPEED
	if linger >= Tune.LINGER then return false end

	local radius = math.min(front, reach)
	local isShown = radius >= ring.From
	if isShown ~= ring.IsOn then show(ring, isShown) end
	if not isShown then return true end

	local sinceRelease = age - BoomboxCore.Tune.RELEASE
	local life = math.clamp(sinceRelease / (reach / BoomboxCore.Tune.RING_SPEED + Tune.LINGER), 0, 1)
	local wave = Tune.WAVE * (1 - radius / reach)
	local spin = ring.Spin + age * Tune.WAVE_SPIN
	local height = ring.Height * (1 - life ^ Tune.WALL_FALL)
	local bounce = sinceRelease * Tune.BOUNCE
	local bounceShare = Tune.BOUNCE_SHARE
	local hasWall = ring.HasWall
	local feet, outs, peaks, rates, heights = ring.Feet, ring.Outs, ring.Peaks, ring.Rates, ring.Heights
	local floor, wall = ring.Floor, ring.Wall
	local lift = Vector3.yAxis * Tune.FLOOR_HEIGHT
	-- Their Attachments sit in Workspace.Terrain, at the origin: CFrame is world space, without WorldCFrame's walk up.
	for index = 1, POINTS do
		local out = outs[index]
		local way = Vector3.new(-out.Z, 0, out.X)
		local at = feet + out * (radius + wave * math.sin(CRESTS[index] + spin))
		floor[index].CFrame = CFrame.fromMatrix(at + lift, way, out)
		if not hasWall then continue end
		local dip = bounceShare * (0.5 - 0.5 * math.cos(bounce * rates[index]))
		local tall = height * peaks[index] * (1 - dip)
		heights[index] = tall
		wall[index].CFrame = CFrame.fromMatrix(at + Vector3.yAxis * tall, way, Vector3.yAxis)
	end
	if hasWall then
		for index, band in ring.Layers.RingBand do
			band.Width0 = heights[index] * 2
			band.Width1 = heights[index % POINTS + 1] * 2
		end
	end
	if linger <= 0 then return true end

	-- At its reach the line fades out where it stands.
	local fade = linger / Tune.LINGER
	for name, sides in ring.Layers do
		if name == "RingBand" then continue end
		local clear = ring.Clear[name]
		local sequence = NumberSequence.new(clear + (1 - clear) * fade)
		for _, beam in sides do
			beam.Transparency = sequence
		end
	end
	return true
end

local function stepRings(now: number)
	for index = #rings, 1, -1 do
		local ring = rings[index]
		if stepRing(ring, now) then continue end
		show(ring, false)
		rings[index] = rings[#rings]
		rings[#rings] = nil
		spareRings[#spareRings + 1] = ring
	end
end

-- ================================================================ The punch

-- Where the speakers are this frame, each +Y out of its face: the woofers' two and the end radiators' two.
export type TSpeakers = { Woofers: { CFrame }, Basses: { CFrame } }

-- The beat's punch (BoomboxCore RELEASE after it), beat number `count` of `gun` (as its holder has it): the thump under
-- the holder's `feet` (or the drop's burst), rings and notes puffed out of each speaker. `isClose`: the holder's own
-- first person.
function boomboxFx.Punch(feet: Vector3, count: number, speakers: TSpeakers, isClose: boolean, gun: TData.TGun?)
	local isDrop = BoomboxCore.IsDrop(count, gun)
	local lamp = (count - 1) % #LAMPS + 1
	local size = if isClose then Tune.CLOSE_SCALE else 1
	if isDrop then
		burst(place("Drop", feet + Vector3.yAxis * Tune.DROP_HEIGHT, Vector3.yAxis, size), Tune.DROP)
		burst(place("DropFloor", feet, Vector3.yAxis, 1), Tune.DROP_FLOOR)
	else
		burst(placeHued("Thump", lamp, feet, Vector3.yAxis, 1), Tune.THUMP)
	end

	local counts = if isDrop then Tune.SPEAKER_DROP else Tune.SPEAKER
	for index, speaker in speakers.Woofers do
		-- The drop's speakers each in another lamp.
		local speakerLamp = if isDrop then (lamp + index * 2 - 1) % #LAMPS + 1 else lamp
		burst(placeHued("Speaker", speakerLamp, speaker.Position, speaker.UpVector, size), counts)
	end
	for _, speaker in speakers.Basses do
		burst(placeHued("Bass", lamp, speaker.Position, speaker.UpVector, size), Tune.BASS)
	end
end

-- A body beat number `count` hit, its chest at `at`: a note of the beat's lamp pops off it (`isKill`: more).
function boomboxFx.Struck(at: Vector3, count: number, isKill: boolean)
	if struckCount >= Tune.STRUCK_MOST then return end
	struckCount += 1
	local lamp = (count - 1) % #LAMPS + 1
	burst(placeHued("Struck", lamp, at, Vector3.yAxis, 1), if isKill then Tune.STRUCK_KILL else Tune.STRUCK)
end

-- ================================================================ The box

-- The box held by `key` (a character) drawn at `at` this frame (its deck's middle) on `host` (the Handle it is drawn
-- with, where it stands as `at` is read): its light in `color` at the lights' `glow` (boomboxMotion.Glow), and notes
-- drifting off it, more while `isBuilding`. `isShown` false hides both.
function boomboxFx.Held(
	key: any,
	host: BasePart,
	at: Vector3,
	color: Color3,
	glow: number,
	isBuilding: boolean,
	isShown: boolean
)
	local holder = holders[key]
	if not holder then
		local carrier, carried = heldRide.Carrier("BoomboxHeld")
		local attachment = Instance.new("Attachment")
		attachment.Name = "BoomboxHeld"
		attachment.Parent = carrier
		local light = Instance.new("PointLight")
		light.Range = Tune.LIGHT_RANGE
		light.Shadows = false
		light.Parent = attachment
		local folder = templates()
		local idle = if folder then folder:FindFirstChild("Idle") else nil
		local found = if idle then idle:FindFirstChild("Notes") else nil
		local notes = if found and found:IsA("ParticleEmitter") then found:Clone() else nil
		if notes then
			notes.Rate = 0
			notes.Enabled = true
			notes.Parent = attachment
		end
		holder = { Carrier = carried, Attachment = attachment, Notes = notes, Light = light, Rate = 0 }
		holders[key] = holder
	end

	heldRide.Carry(holder.Carrier, host)
	holder.Attachment.CFrame = CFrame.new(host.CFrame:PointToObjectSpace(at))
	local light = holder.Light
	light.Enabled = isShown
	light.Color = color
	light.Brightness = math.min(glow * Tune.LIGHT_SHARE, Tune.LIGHT_MOST)
	local rate = if not isShown then 0 elseif isBuilding then Tune.BUILD_RATE else Tune.IDLE_RATE
	local notes = holder.Notes
	if notes and rate ~= holder.Rate then
		holder.Rate = rate
		notes.Rate = rate
	end
end

-- The box held by `key` is gone: its light and notes with it (the notes already out drift on until they go).
function boomboxFx.Drop(key: any)
	local holder = holders[key]
	if not holder then return end
	holders[key] = nil
	local notes = holder.Notes
	if notes then notes.Rate = 0 end
	holder.Light:Destroy()
	local carrier = holder.Carrier.Part1
	heldRide.Leave(holder.Carrier)
	if carrier then task.delay(2, carrier.Destroy, carrier) end
end

-- A frame on, `now` on the caller's clock (Ring's).
function boomboxFx.Step(now: number)
	struckCount = 0
	steppedAt = now
	stepRings(now)
	kitLayers.EndFrame(kit)
end

return boomboxFx
