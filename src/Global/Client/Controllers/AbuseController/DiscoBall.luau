-- The disco's ball as a place's model draws it (Models.Events.DiscoBall, Assets/models/Events/DiscoBall): its cap, its two
-- halves turning opposite ways, the belt of lamps between them that slides down as it opens on the drop, and what each
-- piece glows. Every piece rides one unseen heart at the belt's middle, its moves on Motor6Ds. Keeps no time: Disco does.
local Players = game:GetService("Players")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)

local DiscoBall = {}

local Tune = table.freeze({
	-- disco_ball.py's numbers: how far each part slides off the one over it, and its ring's hole, where the cable is.
	DROP = 0.75,
	HANG = 5.56,
	CABLE = 90,
	CABLE_THICK = 0.2,
	-- The lamps (rig.json's points): how far out and up, one every LAMP_STEP degrees.
	LAMPS = 10,
	LAMP_OUT = 3.91,
	LAMP_UP = -0.03,
	-- A glow is written in steps of this, only as it changes.
	GLOW_STEP = 0.1,
	-- The drop's burst out of both gaps: this many of each colour and of its deep twin.
	SHARDS = 16,
	DEEP_SHARDS = 6,
})

-- As disco_ball.py's GEMS and Disco's COLORS have them.
local COLOR_NAMES = table.freeze({ "Pink", "Cyan", "Sun", "Violet", "Green" })
local SOFT = "rbxassetid://131076345923453"

type TGlow = { Surfaces: { SurfaceAppearance }, Strength: number }

export type TBall = {
	Heart: BasePart,
	Top: Motor6D,
	Belt: Motor6D,
	Bottom: Motor6D,
	-- The gems by colour, the lamps by their pair: each lit by itself.
	Gems: { TGlow },
	Lamps: { TGlow },
	Core: TGlow,
	Lens: TGlow,
	-- Where each lamp's light leaves it, round the belt.
	Mouths: { Attachment },
	Flash: ParticleEmitter?,
	Shards: { ParticleEmitter },
	DeepShards: { ParticleEmitter },
}

local function quiet(part: BasePart)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function weld(part: BasePart, to: BasePart)
	local joint = Instance.new("Weld")
	joint.Part0 = to
	joint.Part1 = part
	joint.C0 = to.CFrame:ToObjectSpace(part.CFrame)
	joint.Parent = part
end

-- `part` turned and slid about the heart's own middle by its Transform.
local function hinge(part: BasePart, heart: BasePart): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Part0 = heart
	motor.Part1 = part
	motor.C1 = part.CFrame:ToObjectSpace(heart.CFrame)
	motor.Parent = part
	return motor
end

local function shards(color: ColorSequence, emission: number, holder: BasePart): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = voxels.BLOCK
	emitter.Color = color
	emitter.LightEmission = emission
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.95, 0.3),
		NumberSequenceKeypoint.new(0.7, 0.75, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	-- Out in a few frames, hung, then down over the player as confetti.
	emitter.Speed = NumberRange.new(26, 52)
	emitter.Drag = 5
	emitter.Acceleration = Vector3.new(0, -13, 0)
	emitter.Lifetime = NumberRange.new(1.1, 2.1)
	-- All round, off the drum's own wall.
	emitter.Shape = Enum.ParticleEmitterShape.Cylinder
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(14, 14)
	emitter.Enabled = false
	emitter.Parent = holder
	voxels.Dress(emitter)
	return emitter
end

local function addBurst(ball: TBall, colors: { Color3 })
	local holder = Instance.new("Part")
	holder.Name = "Burst"
	holder.Size = Vector3.new(4.4, 1.6, 4.4)
	holder.Transparency = 1
	quiet(holder)
	holder.CFrame = ball.Heart.CFrame * CFrame.new(0, -Tune.DROP, 0)
	weld(holder, ball.Heart)
	holder.Parent = ball.Heart

	for _, color in colors do
		local hue, saturation, value = color:ToHSV()
		local deep = Color3.fromHSV(hue, math.min(saturation * 1.1, 1), value * 0.5)
		table.insert(
			ball.Shards,
			shards(
				ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(0.1, color),
					ColorSequenceKeypoint.new(0.7, color),
					ColorSequenceKeypoint.new(1, deep),
				}),
				0.5,
				holder
			)
		)
		table.insert(ball.DeepShards, shards(ColorSequence.new(deep), 0, holder))
	end

	local middle = Instance.new("Attachment")
	middle.Parent = holder
	local flash = Instance.new("ParticleEmitter")
	flash.Name = "Flash"
	flash.Texture = SOFT
	flash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 22), NumberSequenceKeypoint.new(1, 9) })
	flash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	flash.LightEmission = 1
	flash.LightInfluence = 0
	flash.Lifetime = NumberRange.new(0.16)
	flash.Speed = NumberRange.new(0)
	-- Behind the ball, so its paint is never washed out.
	flash.ZOffset = -6
	flash.Enabled = false
	flash.Parent = middle
	ball.Flash = flash
end

-- The place's ball, its gems and lamps in the order of `colors`, under `parent`; nil where the place has none.
function DiscoBall.Build(template: Model, colors: { Color3 }, parent: Instance): TBall
	local heart = Instance.new("Part")
	heart.Name = "Ball"
	heart.Size = Vector3.one
	heart.Transparency = 1
	quiet(heart)
	heart.Anchored = true

	local pivot = template:GetPivot():Inverse()
	local parts: { [string]: BasePart } = {}
	for _, source in template:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part = source:Clone()
		quiet(part)
		part.CFrame = pivot * source.CFrame
		parts[part.Name] = part
	end

	local function glow(names: { string }, host: string): TGlow
		local surfaces = {}
		for _, name in names do
			weld(parts[name], parts[host])
			table.insert(surfaces, parts[name]:FindFirstChildOfClass("SurfaceAppearance") :: SurfaceAppearance)
		end
		return { Surfaces = surfaces, Strength = 0 }
	end

	local ball: TBall = {
		Heart = heart,
		Top = hinge(parts.Top, heart),
		Belt = hinge(parts.Belt, heart),
		Bottom = hinge(parts.Bottom, heart),
		Gems = {},
		Lamps = {},
		Core = glow({ "Core" }, "Belt"),
		Lens = glow({ "Lens" }, "Bottom"),
		Mouths = {},
		Flash = nil,
		Shards = {},
		DeepShards = {},
	}
	weld(parts.Cap, heart)
	for index, name in COLOR_NAMES do
		local gems = glow({ `Gems{name}Top` }, "Top")
		table.insert(gems.Surfaces, glow({ `Gems{name}Bottom` }, "Bottom").Surfaces[1])
		ball.Gems[index] = gems
		ball.Lamps[index] = glow({ `Lamp{index}` }, "Belt")
	end
	for index = 0, Tune.LAMPS - 1 do
		local angle = index * math.pi * 2 / Tune.LAMPS
		local mouth = Instance.new("Attachment")
		mouth.Position = parts.Belt.CFrame:PointToObjectSpace(
			Vector3.new(math.sin(angle) * Tune.LAMP_OUT, Tune.LAMP_UP, math.cos(angle) * Tune.LAMP_OUT)
		)
		mouth.Parent = parts.Belt
		ball.Mouths[index + 1] = mouth
	end
	addBurst(ball, colors)

	local cable = Instance.new("Part")
	cable.Name = "Cable"
	cable.Size = Vector3.new(Tune.CABLE_THICK, Tune.CABLE, Tune.CABLE_THICK)
	cable.Color = Color3.fromRGB(38, 45, 73)
	cable.Material = Enum.Material.SmoothPlastic
	quiet(cable)
	cable.CFrame = CFrame.new(0, Tune.HANG + Tune.CABLE / 2, 0)
	weld(cable, heart)
	cable.Parent = heart

	for _, part in parts do
		part.Parent = heart
	end
	heart.Parent = parent

	return ball
end

-- Its pieces `open` (0 shut, 1 the belt and the bottom half slid down), the halves turned `turn` opposite ways and the
-- belt `beltTurn`, in radians.
function DiscoBall.Pose(ball: TBall, open: number, turn: number, beltTurn: number)
	local drop = Tune.DROP * open
	ball.Top.Transform = CFrame.Angles(0, turn, 0)
	ball.Belt.Transform = CFrame.new(0, -drop, 0) * CFrame.Angles(0, beltTurn, 0)
	ball.Bottom.Transform = CFrame.new(0, -drop * 2, 0) * CFrame.Angles(0, -turn, 0)
end

local function shine(glow: TGlow, strength: number)
	local stepped = math.round(strength / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if stepped == glow.Strength then return end
	glow.Strength = stepped
	for _, surface in glow.Surfaces do
		surface.EmissiveStrength = stepped
	end
end

local function tint(glow: TGlow, color: Color3)
	for _, surface in glow.Surfaces do
		surface.Color = color
		surface.EmissiveTint = color
	end
end

-- How bright each thing is: the gems of colour `lead` at `gemLead` and the rest at `gems`, the lamps, the drum, the lens.
function DiscoBall.Shine(
	ball: TBall,
	lead: number,
	gemLead: number,
	gems: number,
	lamps: number,
	core: number,
	lens: number
)
	for index, gem in ball.Gems do
		shine(gem, if index == lead then gemLead else gems)
	end
	for _, lamp in ball.Lamps do
		shine(lamp, lamps)
	end
	shine(ball.Core, core)
	shine(ball.Lens, lens)
end

-- A beat's colours: each pair of lamps its own, the lens and the drum the beat's.
function DiscoBall.Tint(ball: TBall, lampColors: { Color3 }, color: Color3)
	for index, lamp in ball.Lamps do
		tint(lamp, lampColors[index])
	end
	local pale = Color3.new(1, 1, 1):Lerp(color, 0.55)
	tint(ball.Core, pale)
	tint(ball.Lens, pale)
end

-- The drop: what comes out of the gaps as it opens.
function DiscoBall.Throw(ball: TBall, color: Color3)
	for _, emitter in ball.Shards do
		fxBudget.Emit(emitter, Tune.SHARDS)
	end
	for _, emitter in ball.DeepShards do
		fxBudget.Emit(emitter, Tune.DEEP_SHARDS)
	end
	local flash = ball.Flash
	if not flash then return end
	flash.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	fxBudget.Emit(flash, 1)
end

return DiscoBall
