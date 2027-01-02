-- The force he takes his own crystals with (Prisms; as the Crystal T-Rex's, VFX.md 130): threads of light that jump from his open hand to each blade he
-- has hold of, brighter as he strains, thin while they hang, gone from each as it is flung; and what is drawn into his hand meanwhile. Kept Beams, on and off.
local Workspace = game:GetService("Workspace")
local breakerRay = require(script.Parent.breakerRay)
local creatureFx = require(script.Parent.creatureFx)
local deepRay = require(script.Parent.deepRay)
local dinoFx = require(script.Parent.dinoFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local deepHurl = {}

local COLORS = deepRay.COLORS
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

local Tune = table.freeze({
	WIDE = 4.6,
	THIN = 2.2,
	HOLD = NumberRange.new(0.05, 0.1),
	REST = NumberRange.new(0.02, 0.1),
	BOW = 7,
	-- Voxels a second off each blade he holds, and drawn round his hand.
	SHEDS = 16,
	HAND = 34,
})

type TThread = {
	Of: () -> Vector3?,
	A: Attachment,
	B: Attachment,
	Beam: Beam,
	Shed: ParticleEmitter,
	NextAt: number,
	IsLit: boolean,
}
type TKit = { Hand: ParticleEmitter, Glow: ParticleEmitter, At: Attachment, Threads: { TThread } }

local kit: TKit? = nil
local held: { [number]: TThread } = {}
local handOf: (() -> Vector3?)? = nil
local clock = 0
local strain = 0
local random = Random.new()

local function nowhere(): Vector3?
	return nil
end

local function build(): TKit
	local found = kit
	if found then return found end
	local host = dinoFx.HiddenPart("DeepHurl", Vector3.one * 0.1)
	host.CFrame = CFrame.identity
	local at = burstHost.New("DeepHurlHand")
	local hand = creatureFx.NewEmitter("Drawn", creatureFx.SPRITES.BLOCK, at)
	hand.Shape = Enum.ParticleEmitterShape.Sphere
	hand.SpreadAngle = Vector2.new(180, 180)
	hand.Lifetime = NumberRange.new(0.25, 0.45)
	hand.Speed = NumberRange.new(10, 26)
	hand.Drag = 5
	hand.Size = numbers({ 0, 0.4, 0.3, 1, 1, 0 })
	hand.Color = deepRay.LIGHT
	hand.LightEmission = 0.5
	hand.Brightness = 1.5
	local glow = creatureFx.NewEmitter("Glow", creatureFx.SPRITES.SOFT, at)
	glow.Lifetime = NumberRange.new(0.1, 0.14)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 8, 0.5, 10, 1, 8 })
	glow.Transparency = numbers({ 0, 0.5, 1, 0.9 })
	glow.Color = ramp(COLORS.Rose, COLORS.Hue)
	glow.LightEmission = 1
	local threads = {}
	for index = 1, 5 do
		-- (What falls off it hangs on its far end.)
		local a, b = Instance.new("Attachment"), burstHost.New("DeepHurlEnd")
		a.Parent = host
		local beam = Instance.new("Beam")
		beam.Name = "Thread"
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.Segments = 8
		beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, 1, 2
		beam.Color = ColorSequence.new(COLORS.Pale, COLORS.Hue)
		beam.Texture = breakerRay.BOLTS[index % #breakerRay.BOLTS + 1]
		beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
		beam.Transparency = NumberSequence.new(0)
		beam.Enabled = false
		beam.Parent = host
		-- Bits of it that fall off as it is shaken.
		local shed = creatureFx.NewEmitter("Shed", creatureFx.SPRITES.BLOCK, b)
		shed.Lifetime = NumberRange.new(0.5, 0.9)
		shed.Speed = NumberRange.new(4, 14)
		shed.Acceleration = Vector3.new(0, -46, 0)
		shed.Size = numbers({ 0, 0.9, 0.7, 0.8, 1, 0 })
		shed.Color = ramp(COLORS.Rose, COLORS.Paint, COLORS.Deep)
		shed.LightEmission = 0.2
		shed.Brightness = 1.2
		threads[index] = { Of = nowhere, A = a, B = b, Beam = beam, Shed = shed, NextAt = 0, IsLit = false }
	end
	host.Parent = Workspace.Terrain
	local made = { Hand = hand, Glow = glow, At = at, Threads = threads }
	kit = made
	return made
end

local function run(emitter: ParticleEmitter, rate: number)
	emitter.Rate = rate * fxBudget.Share()
	emitter.Enabled = rate > 0
end

-- His open hand has hold of `count` of the blades; `blade` says where one is each frame.
function deepHurl.Grip(hand: () -> Vector3?, count: number, blade: (index: number) -> Vector3?)
	deepHurl.Clear()
	local made = build()
	handOf, strain = hand, 1
	run(made.Hand, Tune.HAND)
	run(made.Glow, 14)
	for index = 1, count do
		local thread = made.Threads[index]
		thread.Of = function()
			return blade(index)
		end
		thread.NextAt = clock + 0.03 * index
		run(thread.Shed, Tune.SHEDS)
		held[index] = thread
	end
end

-- They are loose: they hang there, and it costs him little.
function deepHurl.Hang()
	strain = 0
	for _, thread in held do
		run(thread.Shed, Tune.SHEDS * 0.4)
	end
end

function deepHurl.LetGo(index: number)
	local thread = held[index]
	if not thread then return end
	thread.IsLit, thread.Beam.Enabled = false, false
	run(thread.Shed, 0)
	held[index] = nil
	if next(held) or not kit then return end
	handOf = nil
	run(kit.Hand, 0)
	run(kit.Glow, 0)
end

function deepHurl.Clear()
	for index in held do
		deepHurl.LetGo(index)
	end
end

function deepHurl.Step(dt: number)
	if dt <= 0 then return end
	clock += dt
	local made, of = kit, handOf
	if not made or not of then return end
	local hand = of()
	if not hand then return end
	burstHost.PlaceAt(made.At, hand)
	for _, thread in held do
		local at = thread.Of()
		if not at then continue end
		thread.A.WorldPosition = hand
		burstHost.PlaceAt(thread.B, at)
		if clock < thread.NextAt then continue end
		thread.IsLit = not thread.IsLit
		thread.Beam.Enabled = thread.IsLit
		local wait = if thread.IsLit then Tune.HOLD else Tune.REST
		thread.NextAt = clock + random:NextNumber(wait.Min, wait.Max) * (if thread.IsLit then 1 else 2 - strain)
		if not thread.IsLit then continue end
		local wide = if strain > 0 then Tune.WIDE else Tune.THIN
		thread.Beam.Width0, thread.Beam.Width1 = wide, wide
		thread.Beam.Texture = breakerRay.BOLTS[random:NextInteger(1, #breakerRay.BOLTS)]
		thread.Beam.CurveSize0 = random:NextNumber(-Tune.BOW, Tune.BOW)
		thread.Beam.CurveSize1 = random:NextNumber(-Tune.BOW, Tune.BOW)
	end
end

return deepHurl
