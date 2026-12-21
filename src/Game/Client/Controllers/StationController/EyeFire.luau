-- The green fire in the T-Rex's dead eyes, the tutorial's last picture (scene 13): the house fire repainted in his
-- green, small, standing in each socket and licking up over its rim, its soft light on the bone round it. The boss's own
-- stare (trexFx.Glare) is made to be seen from across the arena: from nine studs its pupil was a flat white square and
-- its glow burnt the whole skull yellow.
-- A plain module: Escape makes it, steps it and lets it go.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)

local EyeFire = {}

-- Next to no red or blue in them: a flame's pixels lie over one another and add up, and with any of either its heart
-- was white.
local PALE = Color3.fromRGB(30, 232, 66)
local GREEN = Color3.fromRGB(10, 194, 52)
local LEAF = Color3.fromRGB(8, 146, 50)
local DEEP = Color3.fromRGB(16, 104, 60)
local EMBER = Color3.fromRGB(8, 52, 36)
-- On his sand-red bone a green light reads yellow: it leans to the blue for it.
local LIGHT = Color3.fromRGB(36, 255, 184)

local Tune = table.freeze({
	-- Fire pixels a second in each eye once it burns, its dark twins this share of them; it catches over CATCH, small at
	-- first, after a lick of it.
	RATE = 46,
	SHADE = 0.25,
	CATCH = 0.9,
	LICK = 6,
	-- The bed of it: one soft light held in each socket, this big (studs), this clear.
	BED = 2.6,
	BED_CLEAR = 0.6,
	-- Its light on the bone, one an eye: the two together under the house's most for a light that stays (VFX.md 86: at
	-- 0.3 each the whole skull was one pale yellow), flickering a little, with a swell as it catches.
	LIGHT = 0.14,
	FLICKER = 0.03,
	SWELL = 0.05,
	RANGE = 12,
	-- Out of the socket toward the lens, so the fire stands in it and not in the bone.
	OUT = 0.5,
})

-- How bright its pixels are drawn, and how much of them is light: small voxels over a dusk, duller they read as a heap of
-- dice, brighter the dusk's bloom burns them white (both seen in Studio).
local EMISSION = 0.75
local BRIGHT = 1.9

local FIRE: houseFire.TFire = {
	Size = 0.34,
	Life = NumberRange.new(0.5, 1),
	Speed = NumberRange.new(1.2, 2.6),
	Spread = 20,
	Rise = 3.2,
	Drag = 0.8,
	-- Born dim and brightest a quarter of its way up: where they are all born they lie over one another, and bright there
	-- the foot of it was one white patch.
	Colors = ColorSequence.new({
		ColorSequenceKeypoint.new(0, DEEP),
		ColorSequenceKeypoint.new(0.24, PALE),
		ColorSequenceKeypoint.new(0.36, GREEN),
		ColorSequenceKeypoint.new(0.65, LEAF),
		ColorSequenceKeypoint.new(1, DEEP),
	}),
	Shades = ColorSequence.new(DEEP, EMBER),
}

type TEye = {
	Part: Part,
	At: Vector3,
	Tongue: ParticleEmitter,
	Shade: ParticleEmitter,
	Bed: ParticleEmitter,
	Light: PointLight,
	Owed: number,
	ShadeOwed: number,
}
export type TEyeFire = { Eyes: { TEye }, Clock: number }

local function newEmitter(part: Part, name: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Parent = part
	return emitter
end

-- Lit in the sockets at `eyes`, seen from `lens`.
function EyeFire.New(eyes: { Vector3 }, lens: Vector3): TEyeFire
	local lit = table.create(#eyes)
	for i, eye in eyes do
		local at = eye + (lens - eye).Unit * Tune.OUT
		local part = Instance.new("Part")
		part.Name = "EyeFire"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency = 1
		part.Size = Vector3.new(0.9, 0.5, 0.9)
		part.CFrame = CFrame.new(at - Vector3.yAxis * 0.35)
		local bed = newEmitter(part, "Bed")
		bed.Texture = "rbxassetid://131076345923453"
		bed.Lifetime = NumberRange.new(60)
		bed.Speed = NumberRange.new(0)
		bed.LockedToPart = true
		bed.Color = ColorSequence.new(GREEN)
		bed.Size = NumberSequence.new(Tune.BED)
		bed.Transparency = NumberSequence.new(Tune.BED_CLEAR)
		-- Not all added light: over red bone that is yellow.
		bed.LightEmission = 0.6
		bed.LightInfluence = 0
		bed.Brightness = 0
		local light = Instance.new("PointLight")
		light.Color = LIGHT
		light.Range = Tune.RANGE
		light.Brightness = 0
		light.Shadows = false
		light.Parent = part
		lit[i] = {
			Part = part,
			At = at,
			Tongue = houseFire.Tongue(newEmitter(part, "Tongue"), FIRE),
			Shade = houseFire.Shade(newEmitter(part, "Shade"), FIRE),
			Bed = bed,
			Light = light,
			Owed = 0,
			ShadeOwed = 0,
		}
		lit[i].Tongue.Brightness = BRIGHT
		lit[i].Tongue.LightEmission = EMISSION
		part.Parent = Workspace
		fxBudget.Emit(bed, 1, at)
		-- A first lick of it, and dark, before it catches.
		fxBudget.Emit(lit[i].Tongue, Tune.LICK, at)
	end
	return { Eyes = lit, Clock = 0 }
end

-- A frame of it, burning `strength` of the way (1 until it is let die).
function EyeFire.Step(fire: TEyeFire, dt: number, strength: number)
	fire.Clock += dt
	local t = fire.Clock
	local caught = math.clamp(t / Tune.CATCH, 0, 1)
	local burn = caught * caught * (3 - 2 * caught) * strength
	-- Swelling as it catches, then settled.
	local swell = Tune.SWELL * math.sin(math.pi * math.clamp(t / 1.4, 0, 1))
	for i, eye in fire.Eyes do
		local flicker = math.sin(t * 9.3 + i * 2) * 0.6 + math.sin(t * 15.1 + i) * 0.4
		eye.Light.Brightness = burn * (Tune.LIGHT + Tune.FLICKER * flicker) + swell * strength
		eye.Bed.Brightness = burn * (0.8 + 0.12 * flicker)
		eye.Owed += Tune.RATE * burn * dt
		eye.ShadeOwed += Tune.RATE * Tune.SHADE * burn * dt
		local count, shades = math.floor(eye.Owed), math.floor(eye.ShadeOwed)
		eye.Owed -= count
		eye.ShadeOwed -= shades
		if count > 0 then fxBudget.Emit(eye.Tongue, count, eye.At) end
		if shades > 0 then fxBudget.Emit(eye.Shade, shades, eye.At) end
	end
end

function EyeFire.Destroy(fire: TEyeFire)
	for _, eye in fire.Eyes do
		eye.Part:Destroy()
	end
	table.clear(fire.Eyes)
end

return EyeFire
