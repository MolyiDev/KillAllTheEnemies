-- What a Gargoyle's flight looks like beyond its wings' own motion (EquipmentWearController/Wings): its wings' air
-- blows the floor's dust out under it in a ring, thinner the higher it flies, and shakes grit off them, as they come
-- DOWN (the body's Gust cue: BodyPoseController's Wingbeat; drawn as the stroke began, the dust came while the wings
-- were still going up). A hop off the floor and a push off from a stand are hard strokes: their bigger rings wait for
-- that stroke's Gust. A landing and a stop are drawn at once, a landing's weight squeezing dust out flat. The Stone
-- Heart passive's client hands it every cue and plays the sounds; a film can call it on a stand-in. Drawn with the
-- Gargoyle's kit (gargoyleFx: DustFlat, Wings, Settle). The wings' amber motes take their gem's painted colour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxPaint = require(script.Parent.fxPaint)
local gargoyleFx = require(script.Parent.gargoyleFx)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local wingsFx = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The floor under a cue is looked for this far under the root; a cue this high or higher over it (studs at an
	-- avatar's size, from the feet) blows no dust.
	FLOOR_SEARCH = 12,
	DRAFT_REACH = 5,
	-- The root's middle is this far over the feet (an avatar's size).
	FEET_DOWN = 3,
	-- Each cue's dust (the kit's DustFlat, thrown flat out in a ring of this many from under the body at this size, a
	-- stroke of 1's; the dust thins away with height over DRAFT_REACH) and the stone shaken off the wings (the kit's
	-- Wings, at the back): a beat's gust, a hop off the floor, a push off from a stand, a landing (its weight: the
	-- kit's Settle at its foot too) and a stop.
	CUES = table.freeze({
		Gust = { Puffs = 4, Size = 0.45, Grit = { Grit = NumberRange.new(1, 2) } },
		Hop = { Puffs = 6, Size = 0.5, Grit = { Grit = NumberRange.new(3, 5) } },
		Push = { Puffs = 4, Size = 0.5, Grit = { Grit = NumberRange.new(2, 3) } },
		Land = { Puffs = 5, Size = 0.5, Grit = { Grit = NumberRange.new(2, 4) } },
		Brake = { Puffs = 3, Size = 0.5, Grit = { Grit = NumberRange.new(2, 3) } },
	}),
	DUST = { Dust = NumberRange.new(1, 1) },
	SETTLE = { Dust = NumberRange.new(2, 3), Grit = NumberRange.new(3, 5) },
	-- The puffs ride this far over the floor, rising this much a stud of their way, each this share of the ring's
	-- spacing off its place; a cue's strength sizes them between STRENGTH_LEAST and STRENGTH_MOST, and they shrink to
	-- HIGH_SIZE of it at the top of their reach.
	DUST_UP = 0.6,
	DUST_RISE = 0.05,
	JITTER = 0.3,
	STRENGTH_LEAST = 0.5,
	STRENGTH_MOST = 1.4,
	HIGH_SIZE = 0.5,
	-- A landing's Settle grows from SETTLE_LEAST of the body's size at no strength to all of it at full.
	SETTLE_LEAST = 0.4,
	-- The wings' middle, from the root: up and behind the back.
	BACK = Vector3.new(0, 1.4, 1.4),
	-- A push off throws this share of its ring back along the way it set off, a stop throws all of it on ahead; each
	-- puff keeps this much of its ring's own way.
	PUSH_BACK = 0.6,
	PUSH_SPREAD = 0.35,
	BRAKE_SPREAD = 0.6,
	-- A hop's or a push's ring is drawn on the next Gust told within this long (seconds); past it, it is forgotten.
	HARD_STROKE_WAIT = 0.6,
})

local random = Random.new()
-- What the floor is looked for in: the arena in a match, the lobby's world in the lobby and the AFK world.
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
local floorWorld: Instance? = nil
-- The hop or push each body's next Gust is drawn as: which, how hard and when it was told.
type THardStroke = { Cue: string, Strength: number, At: number }
local hardStrokes: { [BasePart]: THardStroke } = setmetatable({}, { __mode = "k" }) :: any

-- Where `root`'s wings are (their middle, behind the back), for a sound.
function wingsFx.Back(root: BasePart): Vector3
	return root.CFrame:PointToWorldSpace(Tune.BACK * (root.Size.Y / 2))
end

-- The floor under `at`, or nil with none near.
local function floorUnder(at: Vector3): Vector3?
	local flat = gargoyleFx.FlatFloor()
	if flat then
		return if at.Y >= flat and at.Y - Tune.FLOOR_SEARCH <= flat then Vector3.new(at.X, flat, at.Z) else nil
	end
	local world = Workspace:FindFirstChild("Arena") or Workspace:FindFirstChild("Lobby")
	if not world then return nil end
	if world ~= floorWorld then
		floorWorld = world
		floorParams.FilterDescendantsInstances = { world }
	end
	local hit = sightCast(at, -UP * Tune.FLOOR_SEARCH, floorParams)
	return if hit then hit.Position else nil
end

-- The way puff `index` of a ring of `puffs` is thrown: flat out, a little up, the ring turned `start` radians and each
-- puff off its place by a share of the spacing (never a fixed set of directions: they draw a symbol).
local function ringWay(start: number, index: number, puffs: number): Vector3
	local angle = start + (index + random:NextNumber(-Tune.JITTER, Tune.JITTER)) / puffs * 2 * math.pi
	return Vector3.new(math.cos(angle), Tune.DUST_RISE, math.sin(angle))
end

-- The look of `cue` under the body whose root is `root`, worth `strength` (0 to 1, a hard stroke past it), its motes
-- in `paint`.
local function draw(root: BasePart, cue: string, strength: number, paint: fxPaint.TPaint?)
	local look = Tune.CUES[cue]
	if not look then return end
	local frame = root.CFrame
	local scale = root.Size.Y / 2
	local back, gritSize = wingsFx.Back(root), gargoyleFx.Sized(scale)
	if paint then
		gargoyleFx.Painted(paint, function()
			gargoyleFx.Burst("Wings", look.Grit, back, UP, gritSize)
		end)
	else
		gargoyleFx.Burst("Wings", look.Grit, back, UP, gritSize)
	end

	local floor = floorUnder(frame.Position)
	if not floor then return end
	local height = (frame.Position.Y - Tune.FEET_DOWN * scale) - floor.Y
	local thin = 1 - math.clamp(height / (Tune.DRAFT_REACH * scale), 0, 1)
	if thin <= 0 then return end
	local strong = math.clamp(strength, Tune.STRENGTH_LEAST, Tune.STRENGTH_MOST)
	local size = gargoyleFx.Sized(look.Size * scale * strong * (Tune.HIGH_SIZE + (1 - Tune.HIGH_SIZE) * thin))
	local puffs = math.max(1, math.round(look.Puffs * thin))
	local going = root.AssemblyLinearVelocity * FLAT
	local along = if going.Magnitude > 1 then going.Unit else -frame.LookVector * FLAT
	local start = random:NextNumber(0, 2 * math.pi)
	local backs = if cue == "Push" then math.ceil(puffs * Tune.PUSH_BACK) else 0
	for index = 1, puffs do
		local way = ringWay(start, index, puffs)
		if index <= backs then
			way = (-along + way * Tune.PUSH_SPREAD + UP * Tune.DUST_RISE).Unit
		elseif cue == "Brake" then
			way = (along + way * Tune.BRAKE_SPREAD + UP * Tune.DUST_RISE).Unit
		end
		gargoyleFx.Burst("DustFlat", Tune.DUST, floor + UP * (Tune.DUST_UP * scale), way, size)
	end

	if cue == "Land" then
		local weight = Tune.SETTLE_LEAST + (1 - Tune.SETTLE_LEAST) * strength
		gargoyleFx.Burst("Settle", Tune.SETTLE, floor, UP, gargoyleFx.Sized(scale * weight))
	end
end

-- The air a beating wing pushes down, on the floor at `floor` under whatever beats it: `puffs` of dust thrown flat out
-- from under it at random angles, each `size` (gargoyleFx.Sized). A statue's beats draw it (statueFx).
function wingsFx.Downwash(floor: Vector3, puffs: number, size: number)
	local start = random:NextNumber(0, 2 * math.pi)
	local at = floor + UP * Tune.DUST_UP
	local sized = gargoyleFx.Sized(size)
	for index = 1, puffs do
		gargoyleFx.Burst("DustFlat", Tune.DUST, at, ringWay(start, index, puffs), sized)
	end
end

-- Cue `cue` of the body whose root is `root` (every one its Glide and Wingbeat tell), worth `strength`; `glow` its
-- wings' gem's painted colour (EquipmentCore.GlowOf; nil: its own amber).
function wingsFx.Cue(root: BasePart, cue: string, strength: number, glow: ColorsCore.TPaint?)
	if cue == "Hop" or cue == "Push" then
		hardStrokes[root] = { Cue = cue, Strength = strength, At = os.clock() }
		return
	end
	local paint = if glow then fxPaint.Of(gargoyleFx.AMBER, glow.Top, glow.Bottom) else nil
	if cue ~= "Gust" then
		draw(root, cue, strength, paint)
		return
	end

	local hard = hardStrokes[root]
	hardStrokes[root] = nil
	if hard and os.clock() - hard.At <= Tune.HARD_STROKE_WAIT then
		draw(root, hard.Cue, hard.Strength, paint)
	else
		draw(root, cue, strength, paint)
	end
end

return wingsFx
