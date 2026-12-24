-- The meteor shower under a rock roof, as drawn (EventsController's Meteor feeds it, `Assets/effects/crystalrain` films it
-- through this module): a rain of violet crystals. Over each spot one pushes out of the roof prism by prism, its crumbs falling where it
-- will; it holds, flashing and trembling, tears out of the rock with its root and comes down point first with its light in
-- it, leaving its hole up there (boreHoles' Socket). A plain one flies apart on the floor. One that will be mined turns over
-- as it falls, its rock the heavy end, and strikes standing: the same crystal, handed to whoever keeps it (Take).
-- Violet alone: the cave's own crystals are blue. What each does is worked out from the time left before it lands, so every
-- player sees it where the server says. The kits it throws (meteorFx, siegeFx, boreFx) are stepped by their owners.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GraphicsQualityController =
	require(script.Parent.Parent.Parent.GlobalClient.Controllers.GraphicsQualityController)
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
local boreHoles = require(script.Parent.boreHoles)
local meteorFx = require(script.Parent.meteorFx)
local meteorPieces = require(script.Parent.meteorPieces)
local siegeFx = require(script.Parent.siegeFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local meteorLayouts = require(script.Parent.Parent.Parent.GlobalClient.Utils.meteorLayouts)
local crystalRainTune = require(ReplicatedStorage.Shared.Utils.crystalRainTune)

local crystalRain = {}

local UP = Vector3.yAxis
-- The house's block (VFX.md 30).
local BLOCK = "rbxassetid://89149759592651"
local OVER = CFrame.Angles(math.pi, 0, 0)
local Violet = meteorFx.CRYSTAL
local COLOR = Violet.Hue
-- The one colourway of it (meteorLayouts.PALETTES).
crystalRain.PALETTE = "Amethyst"

local Tune = table.freeze({
	-- A plain one is this many times the size of one that is mined (whose body the server knows).
	SCALE = 1.2,
	-- Its rock comes out of the roof over ROCK_SECONDS, from ROCK_UP studs in it.
	ROCK_SECONDS = 0.42,
	ROCK_UP = 2.6,
	-- Crumbs fall at every CRUMB_EVERYth shove of a prism, this many, and a few more as it trembles.
	CRUMB_EVERY = 3,
	CRUMBS = 2,
	TREMBLE_CRUMBS = 5,
	-- How it glows, as meteorPieces draws a fuse of FUSE seconds with this much left: growing, trembling (its last moment:
	-- it flashes and shakes) and coming down.
	FUSE = 13,
	GROW_LEFT = 9,
	TREMBLE_LEFT = 0.6,
	FALL_LEFT = 2.4,
	-- Coming down, a plain one leans this far (radians) off straight, and its point is this share of its height in the floor
	-- as it lands.
	LEAN = 0.22,
	POINT_IN = 0.2,
	-- One that stands is driven this far in by the blow, and comes back.
	STRUCK_IN = 0.5,
	-- Its light: up to GLOW as it grows, FALLING as it comes, SPIKE as it lands, gone over DIES (VFX.md 86).
	RANGE = 34,
	GLOW = 0.35,
	FALLING = 0.6,
	SPIKE = 0.8,
	DIES = 0.45,
	LIGHT_STEP = 0.05,
	-- The ribbon behind it and the glints it sheds.
	TRAIL_WIDTH = 2.4,
	TRAIL_SECONDS = 0.28,
	GLINT_SECONDS = 0.05,
	-- Its dust: sparks of it sifting down off the roof while it grows, so whoever looks at the floor sees where before it is
	-- warned: this many a second at first and as it trembles.
	DUST_FROM = 10,
	DUST_TO = 34,
	-- The floor's slabs stand this long round a plain one's blow; round one that stands, until it goes (a bound).
	CRATER_HOLD = 2.4,
	CRATER_STOOD = 14,
	WAVE_SECONDS = 0.4,
	-- What it flew apart into is gone after this long, its ribbon with it.
	GONE = 0.8,
	-- The view's answer: (shake, seconds, lens punch).
	TEAR_FEEL = Vector3.new(0.35, 0.2, 0),
	SMASH_FEEL = Vector3.new(1.6, 0.5, 3.5),
	STAND_FEEL = Vector3.new(2.1, 0.6, 4.5),
})

-- What lights it and draws its ribbon.
type TLamp = { Part: Part, Light: PointLight, Trail: Trail, Dust: ParticleEmitter, Rate: number, Bright: number }

export type TDrop = {
	Id: number,
	At: Vector3,
	Radius: number,
	HasCrystal: boolean,
	-- The roof's face over it, and the seconds it falls from it.
	Roof: Vector3,
	RoofColor: Color3,
	FallSeconds: number,
	-- nil once it is handed over (Take).
	Drawn: meteorPieces.TCrystal?,
	Lamp: TLamp?,
	State: "Grow" | "Tremble" | "Fall" | "Down",
	-- How it lies as it hangs and as it lands, and the way it turns over between (one that stands).
	Hung: CFrame,
	Turns: Vector3,
	Height: number,
	Shoves: number,
	GlintAt: number,
	-- Its owner's clock as it landed.
	LandedAt: number,
	Crater: meteorFx.TCrater?,
}

-- (name, where): a cue of the Events group; (what rides it, seconds): it is coming down; (where, feel): the view shaken.
crystalRain.OnCue = function(_name: string, _at: Vector3) end
crystalRain.OnFall = function(_riding: BasePart, _seconds: number) end
crystalRain.OnFeel = function(_at: Vector3, _feel: Vector3) end

-- Crystals flown apart, by how they are laid out and whether they have their shine, and lamps, kept for the next.
local free: { [string]: { meteorPieces.TCrystal } } = {}
local freeLamps: { TLamp } = {}
-- Its dust runs at the match's scale: a stopped match holds it where it is.
local particles = scaledEmitters.New()
local LAYOUTS = #meteorLayouts.LAYOUTS

-- Whether the map played has a roof for it to come out of.
crystalRain.HasRoof = bore.HasRoof

local function newLamp(): TLamp
	local kept = table.remove(freeLamps)
	if kept then return kept end
	local part = Instance.new("Part")
	part.Name = "RainLamp"
	-- As wide as its rock: its dust sifts off all of it.
	part.Size = Vector3.new(5, 1, 5)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = COLOR
	light.Range = Tune.RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	local half = Tune.TRAIL_WIDTH / 2
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(half, 0, 0), Vector3.new(-half, 0, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = Tune.TRAIL_SECONDS
	trail.MinLength = 0.2
	trail.LightEmission = 1
	trail.Brightness = 1.6
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Violet.Pale),
		ColorSequenceKeypoint.new(0.35, Violet.Hue),
		ColorSequenceKeypoint.new(1, Violet.Deep),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.58),
		NumberSequenceKeypoint.new(0.5, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
	trail.Enabled = false
	trail.Parent = part

	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Texture = BLOCK
	voxels.Dress(dust)
	dust.LightInfluence = 0
	dust.LightEmission = 0.7
	dust.Brightness = 1.6
	dust.EmissionDirection = Enum.NormalId.Bottom
	dust.SpreadAngle = Vector2.new(9, 9)
	dust.Speed = NumberRange.new(16, 30)
	dust.Acceleration = Vector3.new(0, -26, 0)
	dust.Lifetime = NumberRange.new(1.05, 1.5)
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.95),
		NumberSequenceKeypoint.new(0.8, 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	dust.Color = ColorSequence.new(Violet.Pale, Violet.Hue)
	dust.Rate = 0
	dust.Enabled = false
	dust.Parent = part
	scaledEmitters.Add(particles, dust)
	part.Parent = meteorFx.Folder()
	return { Part = part, Light = light, Trail = trail, Dust = dust, Rate = 0, Bright = 0 }
end

local function shine(lamp: TLamp, bright: number)
	local written = math.round(bright / Tune.LIGHT_STEP) * Tune.LIGHT_STEP
	if written == lamp.Bright then return end
	lamp.Bright = written
	lamp.Light.Brightness = written
	lamp.Light.Enabled = written > 0
end

local function sift(lamp: TLamp, perSecond: number)
	local rate = math.round(perSecond * fxBudget.Scale() / 4) * 4
	if rate == lamp.Rate then return end
	lamp.Rate = rate
	lamp.Dust.Rate = rate
	lamp.Dust.Enabled = rate > 0
end

local function dropLamp(drop: TDrop)
	local lamp = drop.Lamp
	if not lamp then return end
	drop.Lamp = nil
	shine(lamp, 0)
	sift(lamp, 0)
	lamp.Trail.Enabled = false
	table.insert(freeLamps, lamp)
end

local function keyOf(id: number, hasShine: boolean): string
	return `{id % LAYOUTS}{if hasShine then "+" else ""}`
end

local function newDrawn(id: number, feet: Vector3, turn: CFrame, hasCrystal: boolean): meteorPieces.TCrystal
	-- One flown apart in a moment climbs with no shine below High: some eight shells and forty textures.
	local hasShine = hasCrystal or GraphicsQualityController.Tier() >= GraphicsQualityController.HIGH
	local kept = free[keyOf(id, hasShine)]
	local again = if kept and not hasCrystal then table.remove(kept) else nil
	if again then
		meteorPieces.Again(again, feet, turn)
		return again
	end
	local drawn =
		meteorPieces.NewCrystal(0, id, feet, turn, 1, if hasCrystal then 1 else Tune.SCALE, crystalRain.PALETTE)
	if not hasShine then meteorPieces.DropShine(drawn) end
	drawn.Model.Parent = meteorFx.Folder()
	return drawn
end

-- One to land on the floor at `at` in `left` seconds, its warning `radius` out, growing out of the roof over it from
-- `clock` on (part grown already with less than its whole time left). `standing` is how it will stand if it is to be mined.
function crystalRain.New(id: number, at: Vector3, radius: number, left: number, clock: number, standing: CFrame?): TDrop
	local height, color = bore.RoofOver(at)
	local roof = at + UP * (height or 60)
	local own = Random.new(id)
	local yaw = own:NextNumber(0, 2 * math.pi)
	local turns = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local hung = if standing then CFrame.fromAxisAngle(turns, math.pi) * standing else CFrame.Angles(0, yaw, 0) * OVER
	local drawn = newDrawn(id, roof + UP * Tune.ROCK_UP, hung, standing ~= nil)
	-- Its light is its lamp's until it stands.
	drawn.Light.Enabled = false
	local rock = color or boreFx.ROCK
	local drop: TDrop = {
		Id = id,
		At = at,
		Radius = radius,
		HasCrystal = standing ~= nil,
		Roof = roof,
		RoofColor = rock,
		FallSeconds = crystalRainTune.FallSeconds(roof.Y - at.Y),
		Drawn = drawn,
		Lamp = newLamp(),
		State = "Grow",
		Hung = hung,
		Turns = turns,
		Height = (meteorPieces.TopOf(drawn) - drawn.Feet).Magnitude,
		Shoves = 0,
		GlintAt = 0,
		LandedAt = 0,
		Crater = nil,
	}
	meteorPieces.Push(drawn, clock - math.max(crystalRainTune.LEAD_SECONDS - left, 0), function(where)
		drop.Shoves += 1
		if drop.Shoves % Tune.CRUMB_EVERY == 1 then meteorFx.Crumbs(where, at.Y, rock, Tune.CRUMBS) end
	end)
	boreHoles.Make("Socket", at, true, false)
	crystalRain.OnCue("MapCrystalGrow", roof)
	return drop
end

-- It lets go of the roof: its hole left there, its light and ribbon with it.
local function letGo(drop: TDrop, drawn: meteorPieces.TCrystal)
	drop.State = "Fall"
	boreFx.Tear(drop.Roof, drop.At.Y, drop.RoofColor)
	crystalRain.OnCue("RainTear", drop.Roof)
	crystalRain.OnFeel(drop.At, Tune.TEAR_FEEL)
	local lamp = drop.Lamp
	if not lamp then return end
	lamp.Part.CFrame = CFrame.new(meteorPieces.MiddleOf(drawn))
	lamp.Trail:Clear()
	lamp.Trail.Enabled = true
	sift(lamp, 0)
	crystalRain.OnFall(lamp.Part, drop.FallSeconds)
end

-- Where it is `u` of its fall (0 to 1, by time): faster as it comes.
local function place(drop: TDrop, drawn: meteorPieces.TCrystal, u: number)
	local fallen = u * u
	local middleUp = (meteorPieces.MiddleOf(drawn) - drawn.Feet).Magnitude
	if drop.HasCrystal then
		-- About its middle, half over by the time it is down.
		local turned = u * u * (3 - 2 * u)
		local from, to = drop.Roof - UP * middleUp, drop.At + UP * middleUp
		drawn.Turn = CFrame.fromAxisAngle(drop.Turns, -math.pi * turned) * drop.Hung
		drawn.Up = drawn.Turn.UpVector
		drawn.Feet = from:Lerp(to, fallen) - drawn.Up * middleUp
	else
		drawn.Turn = CFrame.fromAxisAngle(drop.Turns, Tune.LEAN * fallen) * drop.Hung
		drawn.Up = drawn.Turn.UpVector
		drawn.Feet = drop.Roof:Lerp(drop.At + UP * (drop.Height * (1 - Tune.POINT_IN)), fallen)
	end
	drawn.IsAwake = true
end

-- Its rock gone to pieces and every prism thrown up and out from where it is.
local function flyApart(drawn: meteorPieces.TCrystal, clock: number)
	drawn.Up = UP
	meteorPieces.Shatter(drawn, clock)
	drawn.Rock.Parent = nil
end

-- Down now, on its owner's `clock`: nothing for one that is.
function crystalRain.Land(drop: TDrop, clock: number)
	local drawn = drop.Drawn
	if drop.State == "Down" or not drawn then return end
	if drop.State ~= "Fall" then letGo(drop, drawn) end
	drop.State, drop.LandedAt = "Down", clock
	local at = drop.At
	place(drop, drawn, 1)
	local lamp = drop.Lamp
	if lamp then
		lamp.Part.CFrame = CFrame.new(at + UP * 3)
		lamp.Trail.Enabled = false
		shine(lamp, Tune.SPIKE)
	end
	local hold = if drop.HasCrystal then Tune.CRATER_STOOD else Tune.CRATER_HOLD
	drop.Crater = meteorFx.Smash(at, drop.Radius, boreFx.FloorColor(at), drop.HasCrystal, hold)
	siegeFx.Wave(at, drop.Radius, Tune.WAVE_SECONDS, COLOR, 2.4)
	if drop.HasCrystal then
		drawn.Feet = at
		drawn.Jolt = -UP * Tune.STRUCK_IN
		drawn.IsAwake = true
		crystalRain.OnCue("RainStab", at)
		crystalRain.OnFeel(at, Tune.STAND_FEEL)
		return
	end
	flyApart(drawn, clock)
	crystalRain.OnCue("RainSmash", at)
	crystalRain.OnFeel(at, Tune.SMASH_FEEL)
end

-- One frame of it with `left` seconds to its landing on `clock`, its frames added to `parts` and `frames` after `count`.
-- Returns the new count and whether it is over (Free it).
function crystalRain.Step(
	drop: TDrop,
	left: number,
	clock: number,
	dt: number,
	parts: { BasePart },
	frames: { CFrame },
	count: number
): (number, boolean)
	local drawn, lamp = drop.Drawn, drop.Lamp
	local glowLeft = Tune.GROW_LEFT
	if drop.State ~= "Down" and drawn then
		if left <= 0 then
			crystalRain.Land(drop, clock)
		elseif left <= drop.FallSeconds then
			if drop.State ~= "Fall" then letGo(drop, drawn) end
			place(drop, drawn, 1 - left / drop.FallSeconds)
			glowLeft = Tune.FALL_LEFT
			if lamp then
				local at = meteorPieces.MiddleOf(drawn)
				lamp.Part.CFrame = CFrame.new(at)
				shine(lamp, Tune.FALLING)
				if clock >= drop.GlintAt then
					drop.GlintAt = clock + Tune.GLINT_SECONDS
					siegeFx.Glints(at, 2, COLOR)
				end
			end
		else
			local age = crystalRainTune.LEAD_SECONDS - left
			local out = math.clamp(age / Tune.ROCK_SECONDS, 0, 1)
			if out < 1 or drawn.Feet ~= drop.Roof then
				drawn.Feet = drop.Roof + UP * (Tune.ROCK_UP * (1 - out) ^ 2)
				drawn.IsAwake = true
			end
			if drawn.GrownFrom == nil then
				glowLeft = Tune.TREMBLE_LEFT
				if drop.State == "Grow" then
					drop.State = "Tremble"
					meteorFx.Crumbs(drop.Roof, drop.At.Y, drop.RoofColor, Tune.TREMBLE_CRUMBS)
				end
			end
			if lamp then
				lamp.Part.CFrame = CFrame.new(meteorPieces.MiddleOf(drawn))
				local grown = math.clamp(age / 2, 0, 1)
				shine(lamp, Tune.GLOW * grown * grown)
				sift(lamp, Tune.DUST_FROM + (Tune.DUST_TO - Tune.DUST_FROM) * grown * grown)
			end
		end
	end

	local since = if drop.State == "Down" then clock - drop.LandedAt else 0
	if drop.State == "Down" and lamp then shine(lamp, Tune.SPIKE * (1 - math.clamp(since / Tune.DIES, 0, 1)) ^ 2) end
	if drawn then count = meteorPieces.Step(drawn, clock, dt, glowLeft, Tune.FUSE, parts, frames, count) end
	if since < Tune.GONE then return count, false end
	-- Nobody took it: the server had no room for its body.
	if drop.HasCrystal and drawn then
		drop.HasCrystal, drop.LandedAt = false, clock
		flyApart(drawn, clock)
		return count, false
	end
	return count, true
end

-- The crystal that struck and stands, for whoever keeps it from here on, and its crater; nil when it is not down, or is a
-- plain one's.
function crystalRain.Take(drop: TDrop): (meteorPieces.TCrystal?, meteorFx.TCrater?)
	local drawn = drop.Drawn
	if drop.State ~= "Down" or not drop.HasCrystal or not drawn then return nil, nil end
	drop.Drawn = nil
	drawn.Light.Enabled = true
	local crater = drop.Crater
	drop.Crater = nil
	return drawn, crater
end

-- Once a frame while one is out, at the match's `scale`.
function crystalRain.Scale(scale: number)
	scaledEmitters.Set(particles, scale)
end

-- It comes to nothing where it is, on the roof or in the air (a boss came).
function crystalRain.Fizzle(drop: TDrop, clock: number)
	local drawn = drop.Drawn
	if drop.State == "Down" or not drawn then return end
	meteorFx.Fizzle(meteorPieces.MiddleOf(drawn))
	drop.State, drop.LandedAt = "Down", clock
	drop.HasCrystal = false
	drawn.GrownFrom, drawn.Pushed = nil, nil
	local lamp = drop.Lamp
	if lamp then
		lamp.Trail.Enabled = false
		sift(lamp, 0)
	end
	flyApart(drawn, clock)
end

-- Done with: kept for the next, but for one handed over.
function crystalRain.Free(drop: TDrop)
	dropLamp(drop)
	local crater = drop.Crater
	if crater and drop.HasCrystal then meteorFx.EndCrater(crater, 0) end
	drop.Crater = nil
	local drawn = drop.Drawn
	drop.Drawn = nil
	if not drawn then return end
	if drop.HasCrystal then
		meteorPieces.FreeCrystal(drawn)
		return
	end
	-- Out of sight, wherever it was cut short.
	meteorPieces.Again(drawn, Vector3.new(drop.At.X, -500, drop.At.Z), drop.Hung)
	drawn.Light.Enabled = false
	for _, piece in drawn.Model:GetDescendants() do
		if piece:IsA("BasePart") then piece.CFrame = CFrame.new(drop.At.X, -500, drop.At.Z) end
	end
	drawn.Hum.Part.CFrame = CFrame.new(drop.At.X, -500, drop.At.Z)
	local hasShine = drawn.Prisms[1].Shell ~= nil
	local key = keyOf(drop.Id, hasShine)
	local kept = free[key]
	if not kept then
		kept = {}
		free[key] = kept
	end
	table.insert(kept, drawn)
end

return crystalRain
