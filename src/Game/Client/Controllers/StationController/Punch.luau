-- The commander's fist through the desk: the top gives under it, hot where it tore and cooling; a flash, a square ring off the metal, sparks, bars of light along the top, bits of the desk thrown that
-- bounce on it and on the floor, dust rolled out flat; and for a while after, the broken light along its edge spitting.
-- The beats are VFX.md 30's and 68's: white and whole on the first frame, every ramp ending dark while still solid.
local Players = game:GetService("Players")
local Utils = Players.LocalPlayer.PlayerScripts.GlobalClient.Utils
local fxBudget = require(Utils.fxBudget)
local houseFire = require(Utils.houseFire)
local voxels = require(Utils.voxels)

local Punch = {}

local BLOCK = houseFire.Sprites.BLOCK
local PUFF = houseFire.Sprites.PUFF
local SOFT = "rbxassetid://131076345923453"
local FATFRAME = "rbxassetid://75984748419851"
local Flame = houseFire.Flame
local WHITE = Color3.new(1, 1, 1)
local CYAN_HOT = Color3.fromRGB(214, 250, 255)
local CYAN = Color3.fromRGB(90, 220, 255)
local CYAN_DEEP = Color3.fromRGB(24, 70, 120)
local METAL = { Color3.fromRGB(138, 143, 166), Color3.fromRGB(120, 125, 148), Color3.fromRGB(75, 76, 86) }

local Tune = table.freeze({
	-- Counts, the first frame's and those a beat behind it.
	FIRST = table.freeze({ Core = 1, Wash = 1, Ring = 1, Bars = 12, Sparks = 30, Arcs = 16 }),
	SECOND_AT = 0.05,
	SECOND = table.freeze({ Echo = 1, Dust = 15, Glints = 12 }),
	-- The metal: white-hot to its own grey.
	COOL = 1.25,
	-- The headset spiked into the desk (Punch.Smash): the layers it throws, fewer than the fist's.
	SMASH = table.freeze({ Bars = 7, Sparks = 18, Arcs = 9, Glints = 7, Dust = 7 }),
	SMASH_LIGHT = 0.7,
	-- The bits of the desk.
	BITS = 14,
	BIT_FALL = 62,
	BIT_KEEP = 0.42,
	BIT_SECONDS = 2.6,
	-- The broken edge light spits this long, about this often.
	SPIT_SECONDS = 3.2,
	SPIT_EVERY = 0.23,
	LIGHT = 0.8,
	LIGHT_RANGE = 20,
	GLOW = 0.3,
})

type TBit = { Part: BasePart, At: Vector3, Speed: Vector3, Turn: CFrame, Axis: Vector3, Spin: number, Size: Vector3 }

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function colors(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function emitter(parent: Instance, name: string, texture: string, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	made.Texture = texture
	made.Rate = 0
	made.Enabled = false
	made.LightInfluence = 0
	made.Rotation = NumberRange.new(0)
	made.EmissionDirection = Enum.NormalId.Top
	if texture == PUFF then houseFire.Sheet(made) end
	for key, value in props do
		(made :: any)[key] = value
	end
	made.Parent = parent
	-- Painted now, not deferred: the headset's Smash is a clone of these taken in this same frame.
	if texture == BLOCK then voxels.Paint(made) end
	return made
end

-- A square frame lying on the metal, thrown open from `from` to `to`.
local function ring(
	parent: Instance,
	name: string,
	from: number,
	to: number,
	life: number,
	color: ColorSequence
): ParticleEmitter
	return emitter(parent, name, FATFRAME, {
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Lifetime = NumberRange.new(life),
		Speed = NumberRange.new(0.02),
		Size = numbers({ 0, from, 0.25, from + (to - from) * 0.7, 1, to }),
		Transparency = numbers({ 0, 0, 0.5, 0.25, 1, 1 }),
		Color = color,
		LightEmission = 0.7,
		Brightness = 1.8,
		ZOffset = 0.3,
	})
end

-- `desk` is the set's, `fist` where the blow lands on its top; `room` its frame, the deck's floor at its y 0.
function Punch.New(desk: Instance, folder: Instance, fist: CFrame)
	local holder = Instance.new("Part")
	holder.Name = "Fist"
	holder.Size = Vector3.new(0.5, 0.1, 0.5)
	holder.CFrame = fist * CFrame.new(0, 0.06, 0)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = false, false, false, false
	holder.Parent = folder

	local layers = {
		Core = emitter(holder, "Core", BLOCK, {
			Lifetime = NumberRange.new(0.075, 0.09),
			Speed = NumberRange.new(0),
			Size = numbers({ 0, 5.2, 1, 0.6 }),
			Color = colors(WHITE, Flame.Hot),
			LightEmission = 1,
			Brightness = 2.2,
			ZOffset = 1.4,
		}),
		Wash = emitter(holder, "Wash", SOFT, {
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			Lifetime = NumberRange.new(0.2, 0.24),
			Speed = NumberRange.new(0.02),
			Size = numbers({ 0, 8, 1, 10 }),
			Transparency = numbers({ 0, 0.35, 1, 1 }),
			Color = colors(Flame.Yellow, Flame.Orange),
			LightEmission = 1,
			ZOffset = 0.2,
		}),
		Ring = ring(holder, "Ring", 1, 8.4, 0.26, colors(Flame.Hot, Flame.Amber, Flame.Red)),
		Echo = ring(holder, "Echo", 0.6, 5.6, 0.36, colors(Flame.Orange, Flame.Red, Flame.Ember)),
		-- Light thrown along the metal: whole on its first frame, gone where it stops.
		Bars = emitter(holder, "Bars", BLOCK, {
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(-2.7),
			Lifetime = NumberRange.new(0.11, 0.19),
			Speed = NumberRange.new(26, 52),
			Drag = 9,
			SpreadAngle = Vector2.new(80, 80),
			Size = numbers({ 0, 0.8, 1, 0.3 }),
			Transparency = numbers({ 0, 0.1, 0.6, 0.3, 1, 1 }),
			Color = colors(WHITE, Flame.Yellow, Flame.Orange),
			LightEmission = 1,
			Brightness = 2,
		}),
		-- Out fast, then they hang and fall.
		Sparks = emitter(holder, "Sparks", BLOCK, {
			Lifetime = NumberRange.new(0.45, 1.1),
			Speed = NumberRange.new(10, 36),
			Drag = 2.4,
			SpreadAngle = Vector2.new(64, 64),
			Acceleration = Vector3.new(0, -44, 0),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.36, 0.1),
				NumberSequenceKeypoint.new(0.25, 0.46, 0.12),
				NumberSequenceKeypoint.new(0.8, 0.28, 0.08),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Color = houseFire.RAMP,
			LightEmission = houseFire.SHAPE_EMISSION,
			Brightness = 1.6,
		}),
		Arcs = emitter(holder, "Arcs", BLOCK, {
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = NumberSequence.new(-2.3),
			Lifetime = NumberRange.new(0.26, 0.5),
			Speed = NumberRange.new(22, 46),
			SpreadAngle = Vector2.new(58, 58),
			Acceleration = Vector3.new(0, -52, 0),
			Size = numbers({ 0, 0.4, 0.7, 0.26, 1, 0 }),
			Color = colors(WHITE, Flame.Yellow, Flame.Orange, Flame.Deep),
			LightEmission = 0.8,
			Brightness = 2,
		}),
		Dust = emitter(holder, "Dust", PUFF, {
			Lifetime = NumberRange.new(0.55, 1),
			Speed = NumberRange.new(9, 19),
			Drag = 6.5,
			SpreadAngle = Vector2.new(86, 86),
			Size = numbers({ 0, 0.5, 0.3, 1.7, 1, 2.9 }),
			Transparency = numbers({ 0, 0.55, 0.5, 0.75, 1, 1 }),
			Color = colors(Color3.fromRGB(214, 206, 204), Color3.fromRGB(120, 118, 136)),
			LightInfluence = 1,
		}),
		Glints = emitter(holder, "Glints", BLOCK, {
			Lifetime = NumberRange.new(0.9, 1.9),
			Speed = NumberRange.new(2, 8),
			Drag = 1.6,
			SpreadAngle = Vector2.new(75, 75),
			Acceleration = Vector3.new(0, 1.6, 0),
			Size = numbers({ 0, 0, 0.1, 0.2, 0.8, 0.15, 1, 0 }),
			Transparency = numbers({ 0, 0, 0.3, 0.6, 0.45, 0, 0.6, 0.7, 0.75, 0.1, 1, 0.8 }),
			Color = colors(Flame.Yellow, Flame.Orange, Flame.Red),
			LightEmission = 0.9,
			Brightness = 2,
		}),
		Smoke = emitter(holder, "Smoke", PUFF, {
			Lifetime = NumberRange.new(0.9, 1.5),
			Speed = NumberRange.new(1.2, 2.6),
			SpreadAngle = Vector2.new(14, 14),
			Drag = 0.6,
			Size = numbers({ 0, 0.3, 1, 1.5 }),
			Transparency = numbers({ 0, 1, 0.2, 0.72, 1, 1 }),
			Color = colors(Flame.SootPale, Flame.Soot),
			LightInfluence = 1,
		}),
	}
	-- The headset's own copy of them, placed where it lands: an emitter moved and fired in one frame draws once.
	local smash = holder:Clone()
	smash.Name = "Smash"
	smash.Parent = folder
	local light = Instance.new("PointLight")
	light.Color = Flame.Amber
	light.Brightness = 0
	light.Range = Tune.LIGHT_RANGE
	light.Shadows = false
	light.Parent = holder
	local smashLight = light:Clone()
	smashLight.Color = Flame.Yellow
	smashLight.Parent = smash

	-- The light along the edge: what is left of it spits.
	local edge = desk:FindFirstChild("Edge2") :: BasePart
	local spitter = Instance.new("Attachment")
	spitter.Parent = edge
	local spit = emitter(spitter, "Spit", BLOCK, {
		Lifetime = NumberRange.new(0.25, 0.7),
		Speed = NumberRange.new(5, 15),
		SpreadAngle = Vector2.new(60, 60),
		EmissionDirection = Enum.NormalId.Back,
		Acceleration = Vector3.new(0, -42, 0),
		Size = numbers({ 0, 0.24, 0.7, 0.2, 1, 0 }),
		Color = colors(CYAN_HOT, CYAN, CYAN_DEEP),
		LightEmission = 0.9,
		Brightness = 2,
	})
	local blink = Instance.new("PointLight")
	blink.Color = CYAN
	blink.Brightness, blink.Range, blink.Shadows = 0, 12, false
	blink.Parent = spitter

	-- The torn metal's own heat, over it.
	local dents = {}
	for _, part in desk:GetChildren() do
		if part.Name ~= "Dent" then continue end
		local hot = part:Clone() :: BasePart
		hot.Name = "Heat"
		hot.Material = Enum.Material.Neon
		hot.Transparency = 1
		hot.CFrame *= CFrame.new(0, 0.012, 0)
		hot.Parent = folder
		table.insert(dents, { Part = part, Heat = hot })
	end

	local random = Random.new(5)
	local bits: { TBit } = {}
	for i = 1, Tune.BITS do
		local part = Instance.new("Part")
		part.Name = "Bit"
		local size = if i % 3 == 0
			then Vector3.new(0.17, 0.16, 0.17)
			else Vector3.new(0.27, 0.1, random:NextNumber(0.18, 0.3))
		part.Size = size
		part.Color = METAL[i % #METAL + 1]
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Transparency = 1
		part.Parent = folder
		bits[i] = {
			Part = part,
			At = Vector3.zero,
			Speed = Vector3.zero,
			Turn = CFrame.identity,
			Axis = random:NextUnitVector(),
			Spin = random:NextNumber(9, 24),
			Size = size,
		}
	end

	local top = {}
	for _, part in desk:GetChildren() do
		if part.Name == "Slab" or part.Name == "Wing" then table.insert(top, part) end
	end
	return {
		Fist = fist,
		Layers = layers,
		Light = light,
		Spit = spit,
		Spitter = spitter,
		Blink = blink,
		Edge = edge,
		Dents = dents,
		Smash = smash,
		SmashLight = smashLight,
		SmashAge = -1,
		Bits = bits,
		Top = top,
		Lid = desk:FindFirstChild("Lid"),
		Random = random,
		Age = -1,
		IsSecond = false,
		NextSpit = 0,
		SmokeAt = 0,
		OnClink = nil :: (() -> ())?,
	}
end

-- It lands.
function Punch.Blow(punch)
	punch.Age, punch.IsSecond, punch.NextSpit, punch.SmokeAt = 0, false, 0.18, 0.12
	punch.Lid.Transparency = 1
	for _, stud in punch.Lid:GetChildren() do
		if stud:IsA("Texture") then stud.Transparency = 1 end
	end
	for _, dent in punch.Dents do
		dent.Part.Transparency = 0
	end
	for name, count in Tune.FIRST do
		fxBudget.Emit(punch.Layers[name], count, punch.Fist.Position)
	end
	local random = punch.Random
	for i, bit in punch.Bits do
		-- Round it and up, most of them back past the commander: one that comes at the lens is only a box.
		local angle = i / #punch.Bits * 2 * math.pi + random:NextNumber(-0.3, 0.3)
		local out = random:NextNumber(5, 13)
		bit.At = punch.Fist.Position + Vector3.new(math.cos(angle) * 0.7, 0.25, math.sin(angle) * 0.6)
		bit.Speed = Vector3.new(math.cos(angle) * out, random:NextNumber(12, 24), math.sin(angle) * out * 0.6 + 2)
		bit.Part.Transparency = 0
	end
end

-- The headset spiked into the desk at `at`: sparks and light thrown off it, dust out of where it struck.
function Punch.Smash(punch, at: Vector3)
	punch.Smash.CFrame = CFrame.new(at + Vector3.new(0, 0.08, 0))
	for name, count in Tune.SMASH do
		local layer = punch.Smash:FindFirstChild(name) :: ParticleEmitter
		fxBudget.Emit(layer, count, at)
	end
	punch.SmashAge = 0
end

-- The height of what is under a bit: the desk's top where there is any, the deck's floor.
local function floorUnder(punch, at: Vector3, deck: number): number
	for _, part in punch.Top do
		local place = part.CFrame:PointToObjectSpace(at)
		local half = part.Size / 2
		if math.abs(place.X) <= half.X and math.abs(place.Z) <= half.Z then return part.Position.Y + half.Y end
	end
	return deck
end

-- One frame of what is left of it; `deck` the floor's height. Returns how bright the edge's stub is now (0 to 1).
function Punch.Step(punch, dt: number, deck: number): number
	if punch.SmashAge >= 0 then
		punch.SmashAge += dt
		punch.SmashLight.Brightness = Tune.SMASH_LIGHT * math.exp(-punch.SmashAge * 14)
		if punch.SmashAge > 0.6 then punch.SmashAge = -1 end
	end
	if punch.Age < 0 then return 0 end
	punch.Age += dt
	local age = punch.Age
	if not punch.IsSecond and age >= Tune.SECOND_AT then
		punch.IsSecond = true
		for name, count in Tune.SECOND do
			fxBudget.Emit(punch.Layers[name], count, punch.Fist.Position)
		end
	end
	if age < 1.5 and age >= punch.SmokeAt then
		punch.SmokeAt = age + 0.11
		fxBudget.Emit(punch.Layers.Smoke, 1, punch.Fist.Position)
	end

	-- The flash goes; the metal glows on and cools.
	local cool = math.clamp(age / Tune.COOL, 0, 1)
	punch.Light.Brightness = math.max(Tune.LIGHT * math.exp(-age * 15), Tune.GLOW * (1 - cool) ^ 1.5)
	local heat = if cool < 0.3
		then Flame.Hot:Lerp(Flame.Amber, cool / 0.3)
		elseif cool < 0.65 then Flame.Amber:Lerp(Flame.Red, (cool - 0.3) / 0.35)
		else Flame.Red:Lerp(Flame.Ember, (cool - 0.65) / 0.35)
	for _, dent in punch.Dents do
		dent.Heat.Color = heat
		dent.Heat.Transparency = if cool >= 1 then 1 else math.clamp(0.1 + cool * cool * 0.9, 0, 1)
	end
	for _, bit in punch.Bits do
		if age > Tune.BIT_SECONDS then
			bit.Part.Transparency = 1
			continue
		end
		bit.Speed -= Vector3.new(0, Tune.BIT_FALL * dt, 0)
		bit.At += bit.Speed * dt
		local rest = floorUnder(punch, bit.At, deck) + bit.Size.Y / 2
		if bit.At.Y < rest and bit.Speed.Y < 0 and rest - bit.At.Y < 0.9 then
			local fell = -bit.Speed.Y
			bit.At = Vector3.new(bit.At.X, rest, bit.At.Z)
			if fell > 3 then
				bit.Speed = Vector3.new(bit.Speed.X * 0.55, fell * Tune.BIT_KEEP, bit.Speed.Z * 0.55)
				bit.Spin *= 0.6
				if fell > 9 and punch.OnClink then punch.OnClink() end
			else
				-- Still, lying flat.
				bit.Speed, bit.Spin = Vector3.zero, 0
				local _, yaw = bit.Turn:ToEulerAnglesYXZ()
				bit.Turn = bit.Turn:Lerp(CFrame.Angles(0, yaw, 0), 1 - math.exp(-24 * dt))
			end
		end
		bit.Turn = CFrame.fromAxisAngle(bit.Axis, bit.Spin * dt) * bit.Turn
		-- It sinks away by its size at the end.
		local left = math.clamp((Tune.BIT_SECONDS - age) / 0.35, 0.02, 1)
		bit.Part.Size = bit.Size * left
		bit.Part.CFrame = bit.Turn + bit.At
	end

	-- The edge: sparks out of it now here, now there, the stub of light jumping with each.
	local lit = 0
	if age < Tune.SPIT_SECONDS then
		if age >= punch.NextSpit then
			punch.NextSpit = age + Tune.SPIT_EVERY * punch.Random:NextNumber(0.35, 1.9)
			punch.SpitAge = 0
			punch.Spitter.Position =
				Vector3.new(punch.Random:NextNumber(-0.5, 0.5) * punch.Edge.Size.X, 0, punch.Edge.Size.Z / 2)
			fxBudget.Emit(punch.Spit, punch.Random:NextInteger(5, 10), punch.Edge.Position)
		end
		punch.SpitAge = (punch.SpitAge or 1) + dt
		lit = math.exp(-punch.SpitAge * 20) * (1 - age / Tune.SPIT_SECONDS * 0.6)
	end
	punch.Blink.Brightness = 0.5 * lit
	return lit
end

return Punch
