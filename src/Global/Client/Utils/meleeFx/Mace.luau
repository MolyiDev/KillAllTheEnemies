-- The Mace as it is seen: one heavy smear behind the head through the fall, and the floor's answer to it: a square of
-- light, a square ring running out to the blow's reach, a square dent pressed in with its lips pushed up, dust thrown
-- flat along the floor, its own bricks hopping; and on each body a square of light pressed flat. No glow at rest.
-- Templates: ReplicatedStorage.Effects.MaceFx (make_kit.py); one the place lacks is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local fxLater = require(script.Parent.Parent.fxLater)
local kitLayers = require(script.Parent.Parent.kitLayers)
local motorParts = require(script.Parent.Parent.motorParts)
local thrownPieces = require(script.Parent.Parent.thrownPieces)

local maceFx = {}

local KIT = "MaceFx"
local Tune = table.freeze({
	-- Studs from the palm to the head's middle; how far ahead of the feet it lands (first person's is where its head is
	-- drawn over the floor).
	HEAD = 3.05,
	AHEAD = 5.7,
	AHEAD_CLOSE = 7.8,
	-- The smear: a band across the head's way, askew (off the head's middle, in its own space), so it is a band from behind
	-- and from the side alike; this wide at the head and nothing at its end, where the head was SMEAR_LIFE ago. SMEARS
	-- stretches at most, a new one every SMEAR_EVERY, each bent to the way the head went.
	SMEAR_ACROSS = Vector3.new(0.74, 0, 0.67),
	SMEAR_WIDE = 1.25,
	SMEAR_WIDE_CLOSE = 0.6,
	-- First person's is laid this share of the way out to the head: the same on the screen, never inside the front row.
	SMEAR_NEAR = 0.8,
	-- And begins this far behind the head's middle, or it would cover it.
	SMEAR_BEHIND = 0.5,
	SMEAR_LIFE = 0.085,
	SMEAR_EVERY = 0.013,
	SMEARS = 7,
	-- First person's burst is this much of its size, the ring (flat on the floor) this much.
	CLOSE = 0.5,
	CLOSE_RING = 0.8,
	CLOSE_BONK = 0.45,
	THUD = { Core = 1, Ring = 1, Under = 1 },
	KICKS = 6,
	-- Of those sides, the ones that also throw a bar of light in the first frames (every BAR_EVERY).
	BAR_EVERY = 2,
	-- None back through the player: this much of its way at least is ahead (a cosine).
	BAR_BACK = -0.3,
	KICK = { Dust = 2, Sparks = NumberRange.new(0, 1), Chips = NumberRange.new(0, 1) },
	BAR = { Bar = 1 },
	-- The first BONKS bodies of a blow (the nearest: they are what is looked at); the rest, and all of first person's, only a spark.
	BONK = { Press = 1, Sparks = 2 },
	BONKS = 4,
	BONK_REST = { Sparks = 1 },
	RING_AT = 0.02,
	DUST_AT = 0.03,
	-- The floor's bricks: this many, this far round the middle, up this fast, a little outward, landing square.
	BRICKS_AT = 0.03,
	BRICKS = 6,
	BRICKS_MOST = 24,
	BRICK_FROM = NumberRange.new(2.3, 3.6),
	BRICK_UP = NumberRange.new(15, 25),
	BRICK_OUT = NumberRange.new(1.5, 5),
	-- The dent: there in DENT_POP, held, sunk level by DENT_GONE.
	DENTS = 2,
	DENT_POP = 0.05,
	DENT_HOLD = 0.75,
	DENT_GONE = 1.15,
	-- Each lip a ramp up to the dent from the floor outside it, no two at one height or quite in line.
	DENT_OUT = 2.1,
	DENT_TILT = NumberRange.new(-26, -16),
	DENT_ASKEW = 5,
	DENT_SHADE = 0.62,
	LIGHT = 0.2,
	LIGHT_RANGE = 9,
	LIGHT_SECONDS = 0.08,
})

-- Where the head was: its place, the band's way across it, and when.
type TPoint = { At: Vector3, Across: Vector3, Time: number }
type TSmear = { Beams: { Beam }, Ends: { Attachment }, Points: { TPoint }, IsShown: boolean }
type TDent = { Plate: motorParts.TMover, Lips: { motorParts.TMover }, Rests: { CFrame }, At: CFrame, From: number }

export type TOn = { Host: BasePart, Palm: Vector3, Tip: number, IsClose: boolean, FloorParams: RaycastParams? }
export type TFx = { On: TOn, Smear: TSmear?, Clock: number }
export type TFrame = { Dt: number, Clock: number, Held: CFrame, IsCutting: boolean }

local random = Random.new()
local kit = kitLayers.New({ Core = true, Ring = true, Under = true })
local bricks = thrownPieces.NewPool("MaceBricks", Tune.BRICKS_MOST)
bricks.Landed = thrownPieces.BrickLanded
local dentParts = motorParts.NewPool("MaceDents", Tune.DENTS * 5)
local dents: { TDent } = {}
-- What every mace's blows leave on the floor runs on one clock, the frames' own (EndFrame).
local laters: fxLater.TCalls = {}
local floorClock = 0
local light: PointLight? = nil
local lightAt: Attachment? = nil
local litAt = -math.huge

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
	end
	return if folder then folder:FindFirstChild(name) else nil
end

local function burst(name: string, counts: { [string]: any }, at: Vector3, up: Vector3, size: number)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, up)
	for layer, count in counts do
		burstLayers.Emit(layers, layer, if type(count) == "number" then count else burstLayers.Roll(count))
	end
end

local function throwBricks(at: Vector3, floorColor: Color3)
	local folder = template("Debris")
	if not folder then return end
	local parts = folder:GetChildren() :: { any }
	local first = random:NextNumber(0, math.pi * 2)
	local wanted = thrownPieces.Allowed(bricks, Tune.BRICKS, (at - Workspace.CurrentCamera.CFrame.Position).Magnitude)
	for index = 1, wanted do
		local turn = first + (index + random:NextNumber(-0.3, 0.3)) / wanted * math.pi * 2
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.ThrowHero(
			bricks,
			parts[random:NextInteger(1, #parts)],
			floorColor,
			at + out * burstLayers.Between(Tune.BRICK_FROM) + Vector3.new(0, 0.3, 0),
			out * burstLayers.Between(Tune.BRICK_OUT) + Vector3.new(0, burstLayers.Between(Tune.BRICK_UP), 0),
			at.Y,
			{
				Bounce = 0.36,
				Bounces = 2,
				ReboundMax = 9,
				Rest = 0.08,
				Axis = Vector3.new(-out.Z, 0, out.X),
				Spin = random:NextNumber(5, 11),
			}
		)
	end
end

local function releaseDent(dent: TDent)
	motorParts.Release(dentParts, dent.Plate)
	for _, lip in dent.Lips do
		motorParts.Release(dentParts, lip)
	end
end

local function press(at: Vector3, way: Vector3, floorColor: Color3)
	local plate, lip = template("DentPlate"), template("DentLip")
	if not plate or not lip then return end
	if #dents >= Tune.DENTS then releaseDent(table.remove(dents, 1) :: TDent) end
	local taken = motorParts.Take(dentParts, plate :: BasePart)
	if not taken then return end
	taken.Part.Color = floorColor:Lerp(Color3.new(), 1 - Tune.DENT_SHADE)
	local lips, rests = {}, {}
	for index = 1, 4 do
		local side = motorParts.Take(dentParts, lip :: BasePart)
		if not side then break end
		side.Part.Color = floorColor
		lips[index] = side
		local tilt = math.rad(burstLayers.Between(Tune.DENT_TILT))
		local size = side.Size
		-- Its outer top edge on the floor.
		rests[index] = CFrame.Angles(
			0,
			index * math.pi / 2 + math.rad(random:NextNumber(-Tune.DENT_ASKEW, Tune.DENT_ASKEW)),
			0
		) * CFrame.new(random:NextNumber(-0.2, 0.2), 0, -Tune.DENT_OUT - size.Z / 2) * CFrame.Angles(tilt, 0, 0) * CFrame.new(
			0,
			-size.Y / 2,
			size.Z / 2
		)
	end
	dents[#dents + 1] =
		{ Plate = taken, Lips = lips, Rests = rests, At = CFrame.lookAt(at, at + way), From = floorClock }
end

local function stepDents()
	for index = #dents, 1, -1 do
		local dent = dents[index]
		local age = floorClock - dent.From
		if age >= Tune.DENT_GONE then
			releaseDent(dent)
			table.remove(dents, index)
			continue
		end
		local up = if age < Tune.DENT_POP
			then age / Tune.DENT_POP * 1.25
			elseif age < Tune.DENT_POP * 2 then 1.25 - (age / Tune.DENT_POP - 1) * 0.25
			elseif age < Tune.DENT_HOLD then 1
			else 1 - ((age - Tune.DENT_HOLD) / (Tune.DENT_GONE - Tune.DENT_HOLD)) ^ 2
		dent.Plate.Joint.Transform = dent.At * CFrame.new(0, -0.02 - 0.12 * (1 - math.min(up, 1)), 0)
		for side, lip in dent.Lips do
			lip.Joint.Transform = dent.At * CFrame.new(0, 0.6 * (up - 1), 0) * dent.Rests[side]
		end
	end
end

-- White-hot on the head, cold steel behind it, dark and still solid where it ends.
local HOT, PALE, STEEL, DEEP =
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(214, 224, 238),
	Color3.fromRGB(134, 150, 176),
	Color3.fromRGB(74, 86, 110)
local function smearColor(age: number): Color3
	if age < 0.2 then return HOT:Lerp(PALE, age / 0.2) end
	if age < 0.5 then return PALE:Lerp(STEEL, (age - 0.2) / 0.3) end
	return STEEL:Lerp(DEEP, math.min((age - 0.5) / 0.3, 1))
end

-- The smear behind the head at `held`, newest point first: laid again each frame of the fall, one curve whatever the
-- frame rate (a Trail's straight pieces showed their corners).
local function stepSmear(self: TFx, held: CFrame, isCutting: boolean)
	local made = self.Smear
	local clock, isClose = self.Clock, self.On.IsClose
	if not made then return end
	local points = made.Points
	if not isCutting and #points == 0 then return end
	while #points > 0 and clock - points[#points].Time > Tune.SMEAR_LIFE do
		points[#points] = nil
	end
	if isCutting then
		local at = held * Vector3.new(0, 0, -Tune.HEAD)
		if isClose then
			at = Workspace.CurrentCamera.CFrame.Position:Lerp(at + held.UpVector * Tune.SMEAR_BEHIND, Tune.SMEAR_NEAR)
		end
		local across = held:VectorToWorldSpace(Tune.SMEAR_ACROSS)
		local before = points[2]
		-- The first point rides the head: one is left behind only every SMEAR_EVERY.
		if before and clock - before.Time < Tune.SMEAR_EVERY then
			points[1] = { At = at, Across = across, Time = clock }
		elseif not points[1] or (at - points[1].At).Magnitude > 0.05 then
			table.insert(points, 1, { At = at, Across = across, Time = clock })
			points[Tune.SMEARS + 2] = nil
		end
	end
	local count = #points
	local wide = if isClose then Tune.SMEAR_WIDE_CLOSE else Tune.SMEAR_WIDE
	for index = 1, count do
		local point = points[index]
		local newer, older = points[index - 1] or point, points[index + 1] or point
		local way = older.At - newer.At
		if way.Magnitude < 1e-3 then continue end
		local x = way.Unit
		local y = point.Across - x * point.Across:Dot(x)
		made.Ends[index].WorldCFrame = CFrame.fromMatrix(point.At, x, y.Unit)
	end
	for index, beam in made.Beams do
		local from, to = points[index], points[index + 1]
		local isShown = to ~= nil and (to.At - from.At).Magnitude > 1e-2
		if beam.Enabled ~= isShown then beam.Enabled = isShown end
		if not isShown then continue end
		local a, b = (clock - from.Time) / Tune.SMEAR_LIFE, (clock - to.Time) / Tune.SMEAR_LIFE
		if index == count - 1 then b = 1 end
		local bend = (to.At - from.At).Magnitude / 3
		beam.CurveSize0, beam.CurveSize1 = bend, bend
		beam.Width0, beam.Width1 = wide * (1 - a) ^ 0.7, wide * math.max(1 - b, 0) ^ 0.7
		beam.Color = ColorSequence.new(smearColor(a), smearColor(b))
	end
end

function maceFx.New(on: TOn): TFx
	bricks.FloorParams = on.FloorParams
	local self: TFx = { On = on, Smear = nil, Clock = 0 }
	local source = template("Smear")
	if not source then return self end
	local made: TSmear = { Beams = {}, Ends = {}, Points = {}, IsShown = false }
	for index = 1, Tune.SMEARS + 1 do
		local place = Instance.new("Attachment")
		place.Name = "MaceSmear"
		place.Parent = Workspace.Terrain
		made.Ends[index] = place
	end
	for index = 1, Tune.SMEARS do
		local beam = source:Clone() :: Beam
		beam.Attachment0, beam.Attachment1 = made.Ends[index], made.Ends[index + 1]
		beam.Parent = Workspace.Terrain
		made.Beams[index] = beam
	end
	self.Smear = made
	return self
end

function maceFx.Destroy(self: TFx)
	local made = self.Smear
	if not made then return end
	for _, beam in made.Beams do
		beam:Destroy()
	end
	for _, place in made.Ends do
		place:Destroy()
	end
end

function maceFx.Swing(_: TFx) end

local function makeLamp(): (PointLight, Attachment)
	local holder = Instance.new("Attachment")
	holder.Name = "MaceLight"
	local lamp = Instance.new("PointLight")
	lamp.Shadows, lamp.Range, lamp.Color = false, Tune.LIGHT_RANGE, Color3.fromRGB(226, 236, 255)
	lamp.Parent = holder
	holder.Parent = Workspace.Terrain
	return lamp, holder
end

local function lampAt(at: Vector3)
	if not light or not lightAt then
		light, lightAt = makeLamp()
	end
	(lightAt :: Attachment).WorldPosition = at + Vector3.new(0, 1.6, 0);
	(light :: PointLight).Enabled = true
	litAt = floorClock
end

-- The head lands: `floorUnder` finds the floor under a point and what it is painted.
function maceFx.Blow(
	self: TFx,
	blow: {
		Feet: Vector3,
		Way: Vector3,
		HasBody: boolean,
		FloorUnder: (at: Vector3) -> (Vector3, Color3),
	}
)
	local isClose = self.On.IsClose
	local way = blow.Way
	local side = Vector3.new(-way.Z, 0, way.X)
	local at, color = blow.FloorUnder(blow.Feet + way * (if isClose then Tune.AHEAD_CLOSE else Tune.AHEAD))
	local size = if isClose then Tune.CLOSE else 1
	local floor = at + Vector3.new(0, 0.12, 0)
	burst("Thud", { Core = Tune.THUD.Core }, floor, Vector3.yAxis, size)
	press(at, way, color)
	fxLater.Add(laters, floorClock + Tune.RING_AT, function()
		burst(
			"Thud",
			{ Ring = Tune.THUD.Ring, Under = Tune.THUD.Under },
			floor,
			Vector3.yAxis,
			if isClose then Tune.CLOSE_RING else 1
		)
	end)
	fxLater.Add(laters, floorClock + Tune.BRICKS_AT, function()
		throwBricks(at, color)
	end)
	fxLater.Add(laters, floorClock + Tune.DUST_AT, function()
		for index = 1, Tune.KICKS do
			local turn = (index - 0.5 + random:NextNumber(-0.25, 0.25)) / Tune.KICKS * math.pi * 2
			local out = way * math.cos(turn) + side * math.sin(turn)
			local from = at + out * 1.4 * size + Vector3.new(0, 0.5 * size, 0)
			local along = out + Vector3.new(0, 0.1, 0)
			burst("Kick", Tune.KICK, from, along, size)
			if index % Tune.BAR_EVERY == 0 and out:Dot(way) > Tune.BAR_BACK then
				burst("Kick", Tune.BAR, from, along, size)
			end
		end
	end)
	lampAt(at)
end

-- A body struck: a square of light on its head, `at` its chest.
function maceFx.Bite(self: TFx, bite: { At: Vector3, Feet: Vector3, IsFirst: boolean, IsKill: boolean, Index: number })
	local isClose = self.On.IsClose
	burst(
		"Bonk",
		if bite.Index <= Tune.BONKS and not isClose then Tune.BONK else Tune.BONK_REST,
		bite.At + Vector3.new(0, 2.2, 0),
		Vector3.yAxis,
		if isClose then Tune.CLOSE_BONK else 1
	)
end

function maceFx.Step(self: TFx, frame: TFrame)
	self.Clock = frame.Clock
	stepSmear(self, frame.Held, frame.IsCutting)
end

-- What the blows left on the floor, everybody's: once a frame, `dt` the match's seconds.
function maceFx.EndFrame(timeScale: number, dt: number)
	floorClock += dt
	fxLater.Step(laters, floorClock)
	if #dents > 0 then stepDents() end
	thrownPieces.Step(bricks, timeScale)
	local lamp = light
	if lamp and lamp.Enabled then
		local left = 1 - (floorClock - litAt) / Tune.LIGHT_SECONDS
		lamp.Enabled = left > 0
		lamp.Brightness = Tune.LIGHT * math.max(left, 0)
	end
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(maceFx)
