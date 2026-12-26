-- What the toy parade is made of: its toys and effects out of the place (ReplicatedStorage.Models.IndexAura.Toys and
-- Effects.IndexFx, put there by Assets/effects/index_aura/put_in_places.py; until they are, nothing is worn), its
-- springs, how its wearer moves, and the two ways a toy is placed: anchored in the world, or on a joint to the body it
-- rides, which the engine carries wherever the pose ends up this frame.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local preloadAssets = require(ReplicatedFirst.GlobalFirstShared.preloadAssets)

local Kit = {}

export type TSpring = { Value: number, Speed: number }
export type TMotion = {
	Root: CFrame,
	-- Eased, studs a second, in the world and in the root's own space.
	Velocity: Vector3,
	Local: Vector3,
	-- Its speed over the floor.
	Pace: number,
	-- 0 standing to 1 at a run, sprung; how long it has stood still; how fast its heading turns (radians a second,
	-- eased).
	Run: TSpring,
	Still: number,
	Turning: number,
	IsAir: boolean,
	HasLanded: boolean,
	Clock: number,
	Last: CFrame?,
}
export type TSpot = {
	At: Attachment,
	Emitters: { [string]: ParticleEmitter },
	Color: Color3?,
}
export type TLight = { Light: PointLight, Lit: number, Pulse: number }

local FLAT = Vector3.new(1, 0, 1)
-- Below this it stands; at this it runs (studs a second: the walk is 22).
local STAND, RUN = 1.5, 15
-- A move of more than this in a frame is a teleport: nothing is dragged across the map.
local JUMP_CUT = 30
-- The floor is looked for from head height over the wearer's feet to this far under them.
local FLOOR_FROM, FLOOR_DOWN = 4.5, 9
-- Whether a wall stands between two places is asked this high over the floor.
local CHEST = 2.4
-- How quickly its velocity and its heading's turn are eased, a second.
local EASE = 14
-- A light is written once it has moved this much (0.35 at most with everything added in: VFX.md 86).
local LIGHT_STEP = 0.02
-- How fast a pulse of it dies away, a second.
local PULSE_FADE = 4
local LIGHT_BASE, LIGHT_PEAK, LIGHT_RANGE = 0.12, 0.34, 18
local LIGHT_COLOR = Color3.fromRGB(255, 208, 110)
-- The longest every toy's mesh and pictures are fetched for.
local FETCH_SECONDS = 20

-- ============================== Springs and the wearer's motion

function Kit.Spring(value: number): TSpring
	return { Value = value, Speed = 0 }
end

-- One step of a spring toward `target`: `rate` radians a second, `damping` 1 for none past it. Stepped in slices, so a
-- slow frame cannot throw it.
function Kit.Pull(spring: TSpring, target: number, rate: number, damping: number, dt: number): number
	local slices = math.max(1, math.ceil(dt * rate / 0.25))
	local step = dt / slices
	for _ = 1, slices do
		spring.Speed += (rate * rate * (target - spring.Value) - 2 * damping * rate * spring.Speed) * step
		spring.Value += spring.Speed * step
	end

	return spring.Value
end

function Kit.Smooth(share: number): number
	local u = math.clamp(share, 0, 1)
	return u * u * (3 - 2 * u)
end

function Kit.NewMotion(): TMotion
	return {
		Root = CFrame.identity,
		Velocity = Vector3.zero,
		Local = Vector3.zero,
		Pace = 0,
		Run = Kit.Spring(0),
		Still = 0,
		Turning = 0,
		IsAir = false,
		HasLanded = false,
		Clock = 0,
		Last = nil,
	}
end

-- One frame of the wearer's `motion`; false for the frame it was put somewhere else.
function Kit.Move(motion: TMotion, root: CFrame, isAir: boolean, dt: number): boolean
	local last = motion.Last
	motion.Clock += dt
	motion.HasLanded = motion.IsAir and not isAir
	motion.IsAir = isAir
	motion.Root = root
	motion.Last = root
	if not last or (root.Position - last.Position).Magnitude > JUMP_CUT then
		motion.Velocity, motion.Local, motion.Pace, motion.Turning = Vector3.zero, Vector3.zero, 0, 0
		return last == nil
	end
	-- A player's PC can report no time between two frames: nothing is divided by it.
	if dt < 1e-4 then return true end

	local ease = 1 - math.exp(-EASE * dt)
	motion.Velocity = motion.Velocity:Lerp((root.Position - last.Position) / dt, ease)
	motion.Local = root:VectorToObjectSpace(motion.Velocity)
	local look, was = root.LookVector, last.LookVector
	motion.Turning += (math.asin(math.clamp(was.Z * look.X - was.X * look.Z, -1, 1)) / dt - motion.Turning) * ease
	motion.Pace = (motion.Velocity * FLAT).Magnitude
	Kit.Pull(motion.Run, math.clamp((motion.Pace - STAND) / (RUN - STAND), 0, 1), 6.5, 0.85, dt)
	motion.Still = if motion.Pace < STAND and not isAir then motion.Still + dt else 0

	return true
end

-- ============================== The floor

-- The feet of an R6 body whose root is at `root`, `scale` times an avatar's size.
function Kit.Feet(root: CFrame, scale: number): Vector3
	return root.Position - Vector3.new(0, 3 * scale, 0)
end

local floorParams: RaycastParams? = nil
local floorOf: Instance? = nil

-- The map alone (the arena, the lobby), never an enemy or a player.
local function mapParams(): RaycastParams?
	if floorOf and floorOf.Parent == Workspace then return floorParams end
	local map = Workspace:FindFirstChild("Arena") or Workspace:FindFirstChild("Lobby")
	if not map then return nil end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	params.RespectCanCollide = true
	floorParams, floorOf = params, map

	return params
end

-- The floor under `at` for somebody whose feet are about `nearY` high, and its normal; nil where there is none in
-- reach.
function Kit.Floor(at: Vector3, nearY: number): (number?, Vector3)
	local params = mapParams()
	if not params then return nil, Vector3.yAxis end
	local from = Vector3.new(at.X, nearY + FLOOR_FROM, at.Z)
	local hit = Workspace:Raycast(from, Vector3.new(0, -FLOOR_FROM - FLOOR_DOWN, 0), params)
	if not hit then return nil, Vector3.yAxis end

	return hit.Position.Y, hit.Normal
end

-- Whether nothing of the map stands between two places on the floor at chest height.
function Kit.Clear(from: Vector3, to: Vector3): boolean
	local params = mapParams()
	if not params then return true end
	local start = Vector3.new(from.X, from.Y + CHEST, from.Z)
	return Workspace:Raycast(start, Vector3.new(to.X, start.Y, to.Z) - start, params) == nil
end

-- ============================== Toys

-- How a toy that has ridden is joined: the limb it is on now (nil: free in the world), and its joint's C0 undone. Kept
-- here, as each is a read of the engine's otherwise.
type TRide = { Joint: Motor6D, Limb: BasePart?, Unseat: CFrame }
local rides: { [BasePart]: TRide } = setmetatable({}, { __mode = "k" }) :: any

local function toysFolder(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local ours = models and models:FindFirstChild("IndexAura")
	return ours and ours:FindFirstChild("Toys")
end

-- Fetches every toy's mesh and pictures in the background.
function Kit.Fetch()
	local toys = toysFolder()
	if not toys then return end
	task.spawn(preloadAssets, { toys }, FETCH_SECONDS, function()
		return false
	end, function() end)
end

-- A copy of the toy `name`, or nil while the place has none.
function Kit.Toy(name: string): BasePart?
	local toys = toysFolder()
	local found = toys and toys:FindFirstChild(name)
	if not found or not found:IsA("BasePart") then return nil end
	local toy = found:Clone()
	toy.Anchored = true
	toy.Massless = true

	return toy
end

-- `part` stood at `at` in the world. Let go of the body it rode first: a joined part's CFrame moves the whole body.
-- Written one by one: a frame's first BulkMoveTo costs 28 us by itself, more than it saves on the 7 to 28 parts of a
-- ring or four.
function Kit.Put(part: BasePart, at: CFrame)
	local ride = rides[part]
	if ride and ride.Limb then
		ride.Limb = nil
		ride.Joint.Part0 = nil
		part.Anchored = true
	end
	part.CFrame = at
end

-- `part` riding `limb`, `at` in the limb's own space.
function Kit.Ride(part: BasePart, limb: BasePart, at: CFrame)
	local ride = rides[part]
	if not ride then
		local joint = Instance.new("Motor6D")
		joint.Name = "ToySeat"
		joint.Part1 = part
		joint.Parent = part
		ride = { Joint = joint, Limb = nil, Unseat = CFrame.identity }
		rides[part] = ride
	end
	if ride.Limb == limb then
		ride.Joint.Transform = ride.Unseat * at
		return
	end

	-- Its place in the C0 as it is joined: a Transform written in the frame a joint is made may show a frame late.
	local joint = ride.Joint
	joint.C0 = at
	joint.Transform = CFrame.identity
	joint.Part0 = limb
	part.Anchored = false
	ride.Limb, ride.Unseat = limb, at:Inverse()
end

-- ============================== Effects

local HOT = Color3.fromRGB(255, 252, 240)
-- The layers that are light round a thing: no white heart in them.
local LIGHT_LAYERS = table.freeze({ Pool = true, Pad = true, Floor = true })
local ramps: { [string]: ColorSequence } = {}

-- A family of one colour: white-hot at birth, through itself to a deep tone of it (VFX.md 68).
local function ramp(color: Color3, isLight: boolean): ColorSequence
	local key = color:ToHex() .. (if isLight then "L" else "")
	local made = ramps[key]
	if made then return made end
	local h, s, v = color:ToHSV()
	local deep = Color3.fromHSV(h, math.min(1, s * 1.15 + 0.05), v * 0.5)
	made = if isLight
		then ColorSequence.new(color, color:Lerp(deep, 0.6))
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, HOT),
			ColorSequenceKeypoint.new(0.1, color:Lerp(HOT, 0.3)),
			ColorSequenceKeypoint.new(0.4, color),
			ColorSequenceKeypoint.new(1, deep),
		})
	ramps[key] = made

	return made
end

-- The kit's emitters named `name` on a point of `host`, or nil while the place has none.
function Kit.Spot(name: string, host: BasePart, at: CFrame?): TSpot?
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kit = effects and effects:FindFirstChild("IndexFx")
	local found = kit and kit:FindFirstChild(name)
	if not found or not found:IsA("Attachment") then return nil end
	local spot = found:Clone()
	spot.CFrame = at or CFrame.identity
	spot.Parent = host
	local emitters: { [string]: ParticleEmitter } = {}
	for _, emitter in spot:GetChildren() do
		if emitter:IsA("ParticleEmitter") then emitters[emitter.Name] = emitter end
	end

	return { At = spot, Emitters = emitters, Color = nil }
end

function Kit.Tint(spot: TSpot?, color: Color3)
	if not spot or spot.Color == color then return end
	spot.Color = color
	for name, emitter in spot.Emitters do
		if name ~= "Dust" then emitter.Color = ramp(color, LIGHT_LAYERS[name] == true) end
	end
end

function Kit.Throw(spot: TSpot?, layer: string, count: number)
	local emitter = if spot then spot.Emitters[layer] else nil
	if spot and emitter then fxBudget.Emit(emitter, count, spot.At.WorldPosition) end
end

-- A part nobody sees that carries effects and the light.
function Kit.Carrier(folder: Instance): BasePart
	local part = Instance.new("Part")
	part.Name = "Carrier"
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder

	return part
end

function Kit.Light(host: BasePart): TLight
	local light = Instance.new("PointLight")
	light.Color = LIGHT_COLOR
	light.Brightness = LIGHT_BASE
	light.Range = LIGHT_RANGE
	light.Shadows = false
	light.Parent = host

	return { Light = light, Lit = LIGHT_BASE, Pulse = 0 }
end

-- The light `share` lit, its pulse dying away.
function Kit.Shine(light: TLight, share: number, dt: number)
	light.Pulse *= math.exp(-PULSE_FADE * dt)
	local lit = (LIGHT_BASE + (LIGHT_PEAK - LIGHT_BASE) * math.min(1, light.Pulse)) * share
	if math.abs(lit - light.Lit) < LIGHT_STEP and not (lit == 0 and light.Lit > 0) then return end
	light.Lit = lit
	light.Light.Brightness = lit
end

return Kit
