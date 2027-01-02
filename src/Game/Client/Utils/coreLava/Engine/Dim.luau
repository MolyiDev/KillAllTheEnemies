-- All the light of the map's lava down to a share of itself and back (the black before the Core's burst): the lava, the crystal, the falls, the lamps, what flies
-- of them, the sheets of light and the map's own light with them. While it is under its own the rest of the stage holds still, so nothing writes over it.
local Light = require(script.Parent.Parent.Light)
local Bolts = require(script.Parent.Bolts)
local Flow = require(script.Parent.Flow)
local Glow = require(script.Parent.Glow)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)

local Dim = {}

-- The way is written on so many steps: each is a write a thing.
local STEPS = 3
local STEPS_OUT = 12

-- Late: how far through the way it begins (from a place outward), 0 with no place.
type TPart = { Part: BasePart, Color: Color3, Late: number }
type TSurface = { Surface: SurfaceAppearance, Color: Color3, Glow: number, Late: number }
type TLamp = { Lamp: PointLight, Bright: number, Late: number }

local parts: { TPart } = {}
local surfaces: { TSurface } = {}
local lamps: { TLamp } = {}
local emitters: { { Emitter: ParticleEmitter, IsOn: boolean } } = {}
local isOn = false
-- Its share now, where it goes from there and by when.
local shown, start, goal = 1, 1, 1
local from, seconds = 0, 0

-- From a place outward: what is there goes first and what is OUT_REACH studs off begins OUT_SHARE of the way later.
local OUT_REACH, OUT_SHARE = 110, 0.65
local middle: Vector3? = nil

local function lateOf(at: Vector3): number
	local place = middle
	if not place then return 0 end
	return math.clamp(((at - place) * Vector3.new(1, 0, 1)).Magnitude / OUT_REACH, 0, 1) * OUT_SHARE
end

local function placeOf(thing: Instance): Vector3
	local holder = thing.Parent
	if holder and holder:IsA("BasePart") then return holder.Position end
	return if holder and holder:IsA("Attachment") then holder.WorldPosition else Vector3.zero
end

-- Of a wide slab, the place on it nearest to `at`.
local function edgeOf(part: BasePart, at: Vector3): Vector3
	local own, half = part.CFrame:PointToObjectSpace(at), part.Size / 2
	return part.CFrame * Vector3.new(math.clamp(own.X, -half.X, half.X), 0, math.clamp(own.Z, -half.Z, half.Z))
end

-- `keepsFlying`: what is in the air ends by its own life.
local function read(home: Instance, keepsFlying: boolean?)
	for _, thing in home:GetDescendants() do
		if thing:IsA("BasePart") then
			if thing.Material == Enum.Material.Neon then
				table.insert(parts, { Part = thing, Color = thing.Color, Late = lateOf(thing.Position) })
			end
		elseif thing:IsA("SurfaceAppearance") then
			table.insert(
				surfaces,
				{ Surface = thing, Color = thing.Color, Glow = thing.EmissiveStrength, Late = lateOf(placeOf(thing)) }
			)
		elseif thing:IsA("PointLight") then
			if thing.Enabled then
				table.insert(lamps, { Lamp = thing, Bright = thing.Brightness, Late = lateOf(placeOf(thing)) })
			end
		elseif thing:IsA("ParticleEmitter") then
			-- What flies has no way down: it is gone with the first step, and begins again.
			table.insert(emitters, { Emitter = thing, IsOn = thing.Enabled })
			thing.Enabled = false
			if not keepsFlying then thing:Clear() end
		end
	end
end

-- `u`: how far along the way it is, for what begins late.
local function write(share: number, u: number)
	shown = share
	local black = Color3.new()
	local function own(late: number): number
		if late <= 0 then return share end
		return start + (goal - start) * math.clamp((u - late) / (1 - OUT_SHARE), 0, 1)
	end
	for _, row in parts do
		row.Part.Color = black:Lerp(row.Color, own(row.Late))
	end
	for _, row in surfaces do
		local left = own(row.Late)
		row.Surface.Color = black:Lerp(row.Color, left)
		row.Surface.EmissiveStrength = row.Glow * left
	end
	for _, row in lamps do
		row.Lamp.Brightness = row.Bright * own(row.Late)
	end
	Flow.Shine(share)
	Glow.Shine(share)
	Light.Dim(share, middle ~= nil)
	Pour.Writes += #parts + #surfaces * 2 + #lamps
end

-- To `share` of its own in `lasts` seconds from now (1: back, and the stage goes on). `place`: from there outward.
function Dim.To(home: Instance, clock: number, share: number, lasts: number, place: Vector3?)
	if not isOn then
		if share >= 1 then return end
		isOn = true
		Bolts.Rest()
		middle = place
		read(home)
	end
	if isOn and not place then
		for _, list in { parts :: { any }, surfaces :: { any }, lamps :: { any } } do
			for _, row in list do
				row.Late = 0
			end
		end
	end
	start, goal, from, seconds = shown, math.clamp(share, 0, 1), clock, math.max(lasts, 0)
end

-- True while it is on: nothing else of the stage is stepped then.
function Dim.Step(clock: number): boolean
	if not isOn then return false end
	local u = if seconds > 0 then math.clamp((clock - from) / seconds, 0, 1) else 1
	local steps = if middle then STEPS_OUT else STEPS
	local step = math.floor(u * steps) / steps
	local share = start + (goal - start) * step
	if share ~= shown then write(share, step) end
	-- Down, all of it is, wherever it stands.
	if u >= 1 then middle = nil end
	if u < 1 or goal < 1 then return true end
	Dim.Clear()
	return false
end

-- The light run in to `at`: whole within `reach` studs of it, `least` of it past DRAIN_SOFT more. By whoever calls, not by the stage's clock, which stands in a scene.
local DRAIN_SOFT, DRAIN_STEPS = 26, 10
local far: { [any]: { Far: number, Step: number, Line: number? } } = {}
-- The light under the platforms says who is safe until then: it goes over to the lava's own in this long, by the real clock.
local LINE, LINE_SHARE, LINE_FADES = "PlatformLine", 0.7, 0.45
local drainedAt, drainedTo = 0, math.huge
function Dim.Drain(home: Instance, at: Vector3, reach: number, least: number)
	if not isOn then
		isOn = true
		Bolts.Rest()
		middle = nil
		read(home, true)
		-- (Held there until it is told to go back.)
		shown, start, goal, seconds = 0, 0, 0, 0
		table.clear(far)
		drainedAt, drainedTo = os.clock(), math.huge
		for _, list in { parts :: { any }, surfaces :: { any }, lamps :: { any } } do
			for _, row in list do
				local thing = row.Part or row.Surface or row.Lamp
				local place = if row.Part then edgeOf(row.Part, at) else placeOf(thing)
				far[row] = { Far = ((place - at) * Vector3.new(1, 0, 1)).Magnitude, Step = DRAIN_STEPS }
			end
		end
	end
	local black = Color3.new()
	local gone = math.min((os.clock() - drainedAt) / LINE_FADES, 1)
	if gone == 1 and reach == drainedTo then return end
	drainedTo = if gone == 1 then reach else math.huge
	for row, one in far do
		local step = math.round(math.clamp((reach + DRAIN_SOFT - one.Far) / DRAIN_SOFT, 0, 1) * DRAIN_STEPS)
		local isLine = row.Part ~= nil and row.Part.Name == LINE
		if step == one.Step and not (isLine and one.Line ~= gone) then continue end
		one.Step = step
		local share = least + (1 - least) * step / DRAIN_STEPS
		if isLine then
			one.Line = gone
			row.Part.Color = black:Lerp(row.Color:Lerp(Tune.SHUT:Lerp(Tune.HOT, LINE_SHARE), gone), share)
		elseif row.Part then
			row.Part.Color = black:Lerp(row.Color, share)
		elseif row.Surface then
			row.Surface.Color = black:Lerp(row.Color, share)
			row.Surface.EmissiveStrength = row.Glow * share
		else
			row.Lamp.Brightness = row.Bright * share
		end
		Pour.Writes += 1
	end
end

-- All of it as bright as it was.
function Dim.Clear()
	if not isOn then return end
	middle = nil
	start, goal = 1, 1
	for _, list in { parts :: { any }, surfaces :: { any }, lamps :: { any } } do
		for _, row in list do
			row.Late = 0
		end
	end
	write(1, 1)
	for _, row in emitters do
		row.Emitter.Enabled = row.IsOn
	end
	isOn = false
	shown, start, goal = 1, 1, 1
	table.clear(parts)
	table.clear(surfaces)
	table.clear(lamps)
	table.clear(emitters)
	table.clear(far)
end

return Dim
