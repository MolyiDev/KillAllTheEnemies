-- The shattered giant's two hands clapped shut on somebody: out of the floor on both sides of them, the way out told in coreSafe's ground on the two
-- sides that stay open, light drawn out of the air between the palms as they open wide; then both sweep the floor up before them in two heaps,
-- and what is between them when they meet goes out by the open sides, in a sheet as thin as the gap it came from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredEye = require(script.Parent.shatteredEye)
local shatteredFloor = require(script.Parent.shatteredFloor)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)

local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)

local shatteredClap = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET = coreGiantLayers.VIOLET
local UP = Vector3.yAxis
local POOL = GiantCore.POOL_RADIUS + 0.5

local Tune = table.freeze({
	-- The way out: a strip on each open side, this long and as wide as this share of the box.
	WAY_LONG = 7,
	WAY_WIDE = 0.62,
	-- From this far off the box, never into his pool, and none of it where less than this is left; taken back so long before they meet that nothing of
	-- it is there once the next box is laid.
	WAY_FROM = 0.4,
	WAY_LEAST = 3,
	WAY_GOES = 0.04,
	-- The palm's face is this far in from its bone, and it pushes the floor when it closes faster than PUSHES studs a second.
	FACE = 2.2,
	PUSHES = 9,
	HALF = 5,
	-- How high over the floor they meet.
	MEETS = 6.2,
	-- Motes drawn after the palms as they open.
	DRAWS_EVERY = 0.09,
	-- The player's eye may step this fast out of a sweeping hand's way (shatteredEye): as fast as the hand.
	STEPS = 220,
	-- As near the eye as this, what goes out between the palms is small.
	NEAR = 32,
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
local throwSheet, warmSheet = dinoFx.NewThrower("ShatteredClap", 4, function(layer)
	-- The air of it: a few long bars out of the slit, a third of them dark, gone in a blink.
	for name, isDark in { Fan = false, FanShade = true } do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(6, 78)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -3.6, 1, -2.8 })
			emitter.Lifetime = NumberRange.new(0.06, 0.11)
			emitter.Speed = NumberRange.new(90, 170)
			emitter.Drag = 9
			emitter.Size = numbers({ 0, 1.4, 1, 0.4 })
			emitter.Color = if isDark then ramp(VIOLET.Deep, VIOLET.Cool) else ramp(VIOLET.Pale, VIOLET.Hue)
			emitter.LightEmission = if isDark then 0 else 1
			emitter.Brightness = if isDark then 1 else 1.7
		end)
	end
	-- What was between them, in every size: a sheet of voxels that jumps out, hangs and falls.
	for _, name in { "Sheet", "SheetNear", "SheetShade" } do
		local isDark = name == "SheetShade"
		local size = if name == "SheetNear" then 0.4 else 1.3
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(8, 62)
			emitter.Lifetime = NumberRange.new(0.4, 0.85)
			emitter.Speed = NumberRange.new(22, 78)
			emitter.Drag = 4.4
			emitter.Acceleration = Vector3.new(0, -34, 0)
			emitter.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, size, size * 0.45),
				NumberSequenceKeypoint.new(0.7, size * 0.85, size * 0.35),
				NumberSequenceKeypoint.new(1, 0),
			})
			emitter.Color = if isDark
				then ramp(VIOLET.Deep, VIOLET.Cool)
				else ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool)
			emitter.LightEmission = if isDark then 0 else 0.45
			emitter.Brightness = if isDark then 1 else 1.45
		end)
	end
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
		emitter.Size = numbers({ 0, 0, 0.4, 0.6, 1, 0.2 })
		emitter.Color = ramp(VIOLET.Deep, VIOLET.Hue, VIOLET.Pale)
		emitter.LightEmission = 0.8
		emitter.Brightness = 1.5
	end)
end, 1)

-- What of a way out `across` wide, from `way` on, is not in his pool: cut short before it, or narrower beside it, whichever leaves more. How long and wide
-- it is, and how far aside its middle.
function shatteredClap.Way(way: CFrame, across: number, pool: Vector3?): (number, number, number)
	local long, half = Tune.WAY_LONG, across / 2
	if not pool then return long, across, 0 end
	local at = way:PointToObjectSpace(pool)
	local x, z = math.abs(at.X), at.Z
	local aside, along = math.max(x - half, 0), math.max(-z, z - long, 0)
	if aside * aside + along * along >= POOL * POOL then return long, across, 0 end
	local short = if aside < POOL then math.clamp(z - math.sqrt(POOL * POOL - aside * aside), 0, long) else long
	-- As wide as its other side and what is left on this one.
	local wide = math.clamp(half + x - math.sqrt(POOL * POOL - along * along), 0, across)
	if short * across >= long * wide then return short, across, 0 end
	return long, wide, (across - wide) / 2 * (if at.X > 0 then -1 else 1)
end

-- The box they will close on, from now for `seconds`: `frame` its middle on the floor, +X the way from hand to hand, `long` that way and `wide` across.
-- The warning itself is the server's own. `pool`: the middle of his.
function shatteredClap.Mark(
	id: string,
	frame: CFrame,
	long: number,
	wide: number,
	seconds: number,
	palms: TPalms,
	pool: Vector3?
)
	claps[id] = {
		Frame = frame,
		Long = long,
		Wide = wide,
		Palms = palms,
		Last = {},
		DrawsAt = 0,
		IsShut = false,
	}
	shatteredEye.Keep(id, function()
		local left, right = palms()
		return if left then left.Position else nil, if right then right.Position else nil
	end, frame.Y, Tune.STEPS)
	for side = -1, 1, 2 do
		local way = frame
			* CFrame.Angles(0, if side > 0 then 0 else math.pi, 0)
			* CFrame.new(0, 0, wide / 2 + Tune.WAY_FROM)
		local across = long * Tune.WAY_WIDE
		local far, broad, aside = shatteredClap.Way(way, across, pool)
		if math.min(far, broad) < Tune.WAY_LEAST then
			coreSafe.Hide(`{id}Way{side}`)
			continue
		end
		coreSafe.Show(
			`{id}Way{side}`,
			{ Kind = "Strip", Long = far, Wide = broad, Flow = 1 },
			way * CFrame.new(aside, 0, 0),
			math.max(seconds - Tune.WAY_GOES, 0),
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
	local isNear = (at - nearView.Eye()).Magnitude < Tune.NEAR
	-- A glint that flies by the eye is a block as big as the player.
	throw(
		at,
		UP,
		{ { "VioletCore", 1 }, { "VioletGlow", 1 }, { "Glints", if isNear then 0 else 10 }, { "Splinters", 10 } }
	)
	for index, side in { 1, -1 } do
		local out = frame:VectorToWorldSpace(Vector3.new(0, 0, side))
		throwSheet(at + out * 2, out, {
			{ "Fan", if isNear then 3 else 6 },
			{ "FanShade", 3 },
			{ if isNear then "SheetNear" else "Sheet", 18 },
			{ "SheetShade", if isNear then 0 else 9 },
		})
		creatureFx.Later(0.03 * index, function()
			throwSheet(frame * Vector3.new(0, 1.3, side * 3), out, { { "Gale", 9 } })
			throw(frame * Vector3.new(0, 1.2, side * 4), (out + UP * 0.6).Unit, {
				{ "Grit", 14 },
				{ "VioletShade", 4 },
			})
		end)
	end
	throwSheet(at + UP * 3, UP, { { "Fan", 4 }, { if isNear then "SheetNear" else "Sheet", 7 } })
	-- The two heaps, met: up in a wall along the slit.
	for step = -2, 2 do
		shatteredFloor.Crown(frame * Vector3.new(0, 0, step * 2.4), 0.4, 2.6, 4.6 - math.abs(step) * 0.8, 0.12)
	end
	shatteredFloor.Ripple(frame.Position, 6, 13, 46, 1.7)
	coreGiantFx.Flash(at, 0.2, 26, 0.2, true)
	creatureFx.Shake(frame.Position, 2.6, 110)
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
	shatteredEye.LetGo(id)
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

-- One of its bursts' copies built a call, ahead of the fight: true once all are there.
shatteredClap.Warm = warmSheet :: () -> boolean

return shatteredClap
