-- What hangs in the air of a later stage, all over the map but drawn round the view alone: ash that sifts down (2), a storm of embers driven across (3), violet motes and gold
-- sparks going up (4), nothing (5: it is dead). One emitter in a wide slab carried along with the camera, on steps.
local Workspace = game:GetService("Workspace")
local Air = require(script.Parent.Air)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local voxels = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local Sky = {}

local UP = Vector3.yAxis
local rgb = Color3.fromRGB
-- The slab goes along in steps of this, so many studs ahead of the lens.
local STEP, AHEAD = 6, 26
type TLook = {
	Size: Vector3,
	Over: number,
	Rate: number,
	Way: Enum.NormalId,
	Speed: NumberRange,
	Spread: number,
	Life: NumberRange,
	Pull: Vector3,
	Big: number,
	Color: ColorSequence,
	Lit: number,
	Emission: number,
	Bright: number,
}
local function ramp(from: Color3, to: Color3): ColorSequence
	return ColorSequence.new(from, to)
end
local LOOKS: { [number]: { TLook } } = {
	[2] = {
		{
			Size = Vector3.new(80, 2, 80),
			Over = 16,
			Rate = 11,
			Way = Enum.NormalId.Bottom,
			Speed = NumberRange.new(2, 5),
			Spread = 35,
			Life = NumberRange.new(4.5, 6.5),
			Pull = Vector3.new(0.7, -0.25, 0.3),
			Big = 0.34,
			Color = ramp(rgb(150, 142, 140), rgb(92, 84, 86)),
			Lit = 0.75,
			Emission = 0,
			Bright = 1,
		},
	},
	[3] = {
		{
			Size = Vector3.new(80, 26, 80),
			Over = 4,
			Rate = 26,
			Way = Enum.NormalId.Right,
			Speed = NumberRange.new(12, 22),
			Spread = 16,
			Life = NumberRange.new(1.6, 2.8),
			Pull = Vector3.new(2, 1.5, 1),
			Big = 0.4,
			Color = houseFire.LATE_RAMP,
			Lit = 0,
			Emission = 0.5,
			Bright = 1.5,
		},
	},
	[4] = {
		{
			Size = Vector3.new(80, 2, 80),
			Over = -8,
			Rate = 9,
			Way = Enum.NormalId.Top,
			Speed = NumberRange.new(4, 9),
			Spread = 12,
			Life = NumberRange.new(3, 5),
			Pull = UP * 1.4,
			Big = 0.42,
			Color = ramp(rgb(255, 226, 150), rgb(255, 150, 50)),
			Lit = 0,
			Emission = 0.7,
			Bright = 1.6,
		},
		{
			Size = Vector3.new(80, 2, 80),
			Over = -8,
			Rate = 5,
			Way = Enum.NormalId.Top,
			Speed = NumberRange.new(2, 6),
			Spread = 20,
			Life = NumberRange.new(3.5, 5.5),
			Pull = UP,
			Big = 0.5,
			Color = ramp(rgb(214, 160, 255), rgb(130, 60, 255)),
			Lit = 0,
			Emission = 0.7,
			Bright = 1.6,
		},
	},
}
-- It comes on over this long from the light's own turn.
local COMES = 4

local rows: { { Part: Part, Emitter: ParticleEmitter, Look: TLook, Rate: number, At: Vector3 } } = {}
local from = 0

function Sky.Start(home: Instance)
	from = Tune.Beats.LightFrom
	for _, look in LOOKS[Tune.Stage] or {} do
		local part = Instance.new("Part")
		part.Name = "CoreSky"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency, part.Size = 1, look.Size
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = Tune.SPRITES.BLOCK
		voxels.Dress(emitter)
		emitter.Rate, emitter.Enabled = 0, false
		emitter.EmissionDirection = look.Way
		emitter.Speed, emitter.SpreadAngle = look.Speed, Vector2.new(look.Spread, look.Spread)
		emitter.Lifetime, emitter.Acceleration = look.Life, look.Pull
		emitter.Rotation = NumberRange.new(0)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.12, look.Big, look.Big * 0.4),
			NumberSequenceKeypoint.new(0.8, look.Big * 0.85, look.Big * 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Color = look.Color
		emitter.LightInfluence, emitter.LightEmission, emitter.Brightness = look.Lit, look.Emission, look.Bright
		emitter.Parent = part
		part.Parent = home
		table.insert(rows, { Part = part, Emitter = emitter, Look = look, Rate = 0, At = Vector3.one * math.huge })
	end
end

function Sky.Step(clock: number)
	if #rows == 0 then return end
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local view = camera.CFrame
	local flat = view.LookVector * Vector3.new(1, 0, 1)
	local ahead = view.Position + (if flat.Magnitude > 0.1 then flat.Unit else Vector3.zero) * AHEAD
	local share = math.clamp((clock - from) / COMES, 0, 1) * math.min(fxBudget.Scale(), 1) * Air.Life
	for _, row in rows do
		local at = Vector3.new(
			math.round(ahead.X / STEP) * STEP,
			math.round((view.Position.Y + row.Look.Over) / STEP) * STEP,
			math.round(ahead.Z / STEP) * STEP
		)
		if at ~= row.At then
			row.At = at
			row.Part.CFrame = CFrame.new(at)
		end
		local rate = math.round(row.Look.Rate * share)
		if rate == row.Rate then continue end
		row.Rate = rate
		row.Emitter.Rate = rate
		row.Emitter.Enabled = rate > 0
	end
end

-- What is still in the air of it goes.
function Sky.Hush()
	for _, row in rows do
		row.Emitter:Clear()
	end
end

function Sky.Clear()
	table.clear(rows)
end

return Sky
