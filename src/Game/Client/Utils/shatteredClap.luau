-- The shattered giant's two hands clapped shut on somebody: out of the floor on both sides of them, the way out told in the safe honeycomb on the two
-- sides that stay open, light drawn out of the air between the palms as they open wide; then both sweep the floor up before them in two heaps,
-- and what is between them when they meet goes out by the open sides, in a sheet as thin as the gap it came from.
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredFloor = require(script.Parent.shatteredFloor)

local shatteredClap = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET = coreGiantLayers.VIOLET
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The way out: a strip on each open side, this long and as wide as this share of the box.
	WAY_LONG = 7,
	WAY_WIDE = 0.62,
	-- The palm's face is this far in from its bone, and it pushes the floor when it closes faster than PUSHES studs a second.
	FACE = 2.2,
	PUSHES = 9,
	HALF = 5,
	-- How high over the floor they meet.
	MEETS = 6.2,
	-- Motes drawn after the palms as they open.
	DRAWS_EVERY = 0.06,
})

export type TPalms = () -> (CFrame?, CFrame?)
type TClap = {
	Frame: CFrame,
	Long: number,
	Wide: number,
	Palms: TPalms,
	Last: { number? },
	DrawsAt: number,
	IsShut: boolean,
}

local claps: { [string]: TClap } = {}
local clock = 0
local random = Random.new()

-- What comes out between them: thrown out of a slit, out of the open side the emitter looks to, spread up and along the floor but hardly aside.
local throwSheet = dinoFx.NewThrower("ShatteredClap", 4, function(layer)
	layer("Fan", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(4, 78)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.4, 1, -2.2 })
		emitter.Lifetime = NumberRange.new(0.14, 0.22)
		emitter.Speed = NumberRange.new(90, 160)
		emitter.Drag = 7
		emitter.Size = numbers({ 0, 2.6, 1, 0.6 })
		emitter.Color = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
	end)
	layer("Sheet", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(7, 62)
		emitter.Lifetime = NumberRange.new(0.35, 0.7)
		emitter.Speed = NumberRange.new(24, 74)
		emitter.Drag = 4
		emitter.Acceleration = Vector3.new(0, -26, 0)
		emitter.Size = numbers({ 0, 1.4, 0.2, 2.5, 0.7, 1.8, 1, 0 })
		emitter.Color = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool)
		emitter.LightEmission = 0.45
		emitter.Brightness = 1.35
	end)
	layer("Gale", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(13, 20)
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Speed = NumberRange.new(34, 62)
		emitter.Drag = 4.4
		emitter.Size = numbers({ 0, 1.6, 0.3, 4.6, 1, 7 })
		emitter.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })
		coreGiantLayers.Dusty(emitter)
	end)
	-- Drawn out after an opening palm.
	layer("Drawn", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(20, 20)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -1, 1, -2.4 })
		emitter.Lifetime = NumberRange.new(0.25, 0.4)
		emitter.Speed = NumberRange.new(14, 26)
		emitter.Drag = -1.5
		emitter.Size = numbers({ 0, 0, 0.4, 0.8, 1, 0.3 })
		emitter.Color = ramp(VIOLET.Deep, VIOLET.Hue, VIOLET.Pale)
		emitter.LightEmission = 0.8
		emitter.Brightness = 1.5
	end)
end)

-- The box they will close on, from now for `seconds`: `frame` its middle on the floor, +X the way from hand to hand, `long` that way and `wide` across.
-- The warning itself is the server's own.
function shatteredClap.Mark(id: string, frame: CFrame, long: number, wide: number, seconds: number, palms: TPalms)
	claps[id] = {
		Frame = frame,
		Long = long,
		Wide = wide,
		Palms = palms,
		Last = {},
		DrawsAt = 0,
		IsShut = false,
	}
	for side = -1, 1, 2 do
		coreSafe.Show(
			`{id}Way{side}`,
			{ Kind = "Strip", Long = Tune.WAY_LONG, Wide = long * Tune.WAY_WIDE, Flow = 1 },
			frame * CFrame.Angles(0, if side > 0 then 0 else math.pi, 0) * CFrame.new(0, 0, wide / 2 + 0.4),
			seconds
		)
	end
end

-- Both hands out of the floor where they stand now.
function shatteredClap.Out(id: string)
	local clap = claps[id]
	if not clap then return end
	local left, right = clap.Palms()
	for index, palm in { left, right } do
		creatureFx.Later((index - 1) * 0.04, function()
			shatteredFloor.Through(Vector3.new(palm.X, clap.Frame.Y, palm.Z), 1, true)
		end)
	end
end

-- They have met.
function shatteredClap.Meet(id: string)
	local clap = claps[id]
	if not clap then return end
	clap.IsShut = true
	for side = -1, 1, 2 do
		shatteredFloor.StopPlough(`{id}{side}`)
	end
	local frame = clap.Frame
	local at = frame * Vector3.new(0, Tune.MEETS, 0)
	local throw = shatteredBurst.Throw
	throw(at, UP, { { "VioletCore", 1 }, { "VioletGlow", 1 }, { "Glints", 10 }, { "Splinters", 10 } })
	for index, side in { 1, -1 } do
		local out = frame:VectorToWorldSpace(Vector3.new(0, 0, side))
		throwSheet(at + out * 2, out, { { "Fan", 17 }, { "Sheet", 20 } })
		creatureFx.Later(0.03 * index, function()
			throwSheet(frame * Vector3.new(0, 1.3, side * 3), out, { { "Gale", 9 } })
			throw(frame * Vector3.new(0, 1.2, side * 4), (out + UP * 0.6).Unit, {
				{ "Grit", 12 },
				{ "Chunks", 4 },
				{ "VioletShade", 6 },
			})
		end)
	end
	throwSheet(at + UP * 3, UP, { { "Fan", 9 } })
	-- The two heaps, met: up in a wall along the slit.
	for step = -2, 2 do
		shatteredFloor.Crown(frame * Vector3.new(0, 0, step * 2.4), 0.4, 2.6, 4.6 - math.abs(step) * 0.8, 0.12)
	end
	shatteredFloor.Ripple(frame.Position, 6, 13, 46, 1.7)
	coreGiantFx.Flash(at, 0.6, 44, 0.36, true)
	creatureFx.Shake(frame.Position, 3.1, 110)
end

-- They come apart again: what stuck to them falls out from between.
function shatteredClap.Part(id: string)
	local clap = claps[id]
	if not clap then return end
	clap.IsShut = false
	clap.Last = {}
	local at = clap.Frame * Vector3.new(0, Tune.MEETS - 2, 0)
	shatteredBurst.Throw(at, -UP, { { "Grit", 10 }, { "Dust", 4 }, { "Violet", 6 } })
end

-- The hands go back down through the floor.
function shatteredClap.Gone(id: string)
	local clap = claps[id]
	if not clap then return end
	local left, right = clap.Palms()
	for index, palm in { left, right } do
		creatureFx.Later((index - 1) * 0.05, function()
			shatteredFloor.Through(Vector3.new(palm.X, clap.Frame.Y, palm.Z), 0.8, false)
		end)
	end
	shatteredClap.LetGo(id)
end

function shatteredClap.LetGo(id: string)
	if not claps[id] then return end
	claps[id] = nil
	for side = -1, 1, 2 do
		shatteredFloor.StopPlough(`{id}{side}`)
		coreSafe.Hide(`{id}Way{side}`)
	end
end

function shatteredClap.Clear()
	for id in claps do
		shatteredClap.LetGo(id)
	end
end

local function stepPalm(id: string, clap: TClap, palm: CFrame, dt: number)
	local own = clap.Frame:PointToObjectSpace(palm.Position)
	local side = if own.X > 0 then 1 else -1
	local far = math.abs(own.X)
	local last = clap.Last[side]
	clap.Last[side] = far
	if not last then return end
	local speed = (last - far) / dt
	local way = clap.Frame:VectorToWorldSpace(Vector3.new(-side, 0, 0))
	if speed > Tune.PUSHES and own.Y < 14 then
		local face = clap.Frame * Vector3.new(side * math.max(far - Tune.FACE, 0), 0, own.Z)
		local _, floor = coreGiantGround.At(face + UP * 3)
		if floor then shatteredFloor.Plough(`{id}{side}`, floor, way, Tune.HALF) end
	elseif speed < -4 and own.Y > 2 and clock >= clap.DrawsAt then
		if side > 0 then clap.DrawsAt = clock + Tune.DRAWS_EVERY end
		local spot = palm.Position + way * (6 + random:NextNumber(0, 5)) + UP * random:NextNumber(-3, 4)
		throwSheet(spot, -way, { { "Drawn", 3 } })
	end
end

-- Once a frame after his bones are posed, `dt` of the enemies' time; shatteredFloor.Step after it.
function shatteredClap.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	for id, clap in claps do
		if clap.IsShut then continue end
		local left, right = clap.Palms()
		if left then stepPalm(id, clap, left, dt) end
		if right then stepPalm(id, clap, right, dt) end
	end
end

return shatteredClap
