-- All the light of the map's lava down to a share of itself and back (the black before the Core's burst): the lava, the crystal, the falls, the lamps, what flies
-- of them, the sheets of light and the map's own light with them. While it is under its own the rest of the stage holds still, so nothing writes over it.
local Light = require(script.Parent.Parent.Light)
local Bolts = require(script.Parent.Bolts)
local Flow = require(script.Parent.Flow)
local Glow = require(script.Parent.Glow)
local Pour = require(script.Parent.Pour)

local Dim = {}

-- The way is written on so many steps: each is a write a thing.
local STEPS = 3

type TPart = { Part: BasePart, Color: Color3 }
type TSurface = { Surface: SurfaceAppearance, Color: Color3, Glow: number }
type TLamp = { Lamp: PointLight, Bright: number }

local parts: { TPart } = {}
local surfaces: { TSurface } = {}
local lamps: { TLamp } = {}
local emitters: { { Emitter: ParticleEmitter, IsOn: boolean } } = {}
local isOn = false
-- Its share now, where it goes from there and by when.
local shown, start, goal = 1, 1, 1
local from, seconds = 0, 0

local function read(home: Instance)
	for _, thing in home:GetDescendants() do
		if thing:IsA("BasePart") then
			if thing.Material == Enum.Material.Neon then table.insert(parts, { Part = thing, Color = thing.Color }) end
		elseif thing:IsA("SurfaceAppearance") then
			table.insert(surfaces, { Surface = thing, Color = thing.Color, Glow = thing.EmissiveStrength })
		elseif thing:IsA("PointLight") then
			if thing.Enabled then table.insert(lamps, { Lamp = thing, Bright = thing.Brightness }) end
		elseif thing:IsA("ParticleEmitter") then
			-- What flies has no way down: it is gone with the first step, and begins again.
			table.insert(emitters, { Emitter = thing, IsOn = thing.Enabled })
			thing.Enabled = false
			thing:Clear()
		end
	end
end

local function write(share: number)
	shown = share
	local black = Color3.new()
	for _, row in parts do
		row.Part.Color = black:Lerp(row.Color, share)
	end
	for _, row in surfaces do
		row.Surface.Color = black:Lerp(row.Color, share)
		row.Surface.EmissiveStrength = row.Glow * share
	end
	for _, row in lamps do
		row.Lamp.Brightness = row.Bright * share
	end
	Flow.Shine(share)
	Glow.Shine(share)
	Light.Dim(share)
	Pour.Writes += #parts + #surfaces * 2 + #lamps
end

-- To `share` of its own in `lasts` seconds from now (1: back, and the stage goes on).
function Dim.To(home: Instance, clock: number, share: number, lasts: number)
	if not isOn then
		if share >= 1 then return end
		isOn = true
		Bolts.Rest()
		read(home)
	end
	start, goal, from, seconds = shown, math.clamp(share, 0, 1), clock, math.max(lasts, 0)
end

-- True while it is on: nothing else of the stage is stepped then.
function Dim.Step(clock: number): boolean
	if not isOn then return false end
	local u = if seconds > 0 then math.clamp((clock - from) / seconds, 0, 1) else 1
	local share = start + (goal - start) * math.floor(u * STEPS) / STEPS
	if share ~= shown then write(share) end
	if u < 1 or goal < 1 then return true end
	Dim.Clear()
	return false
end

-- All of it as bright as it was.
function Dim.Clear()
	if not isOn then return end
	if shown ~= 1 then write(1) end
	for _, row in emitters do
		row.Emitter.Enabled = row.IsOn
	end
	isOn = false
	shown, start, goal = 1, 1, 1
	table.clear(parts)
	table.clear(surfaces)
	table.clear(lamps)
	table.clear(emitters)
end

return Dim
