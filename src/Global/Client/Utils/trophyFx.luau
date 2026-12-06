-- The Trophy Belt as it is seen, in the house look (VFX.md 30: glowing pixels, square rings), in bone and its eyes'
-- ember: a skull torn off a body cut down (chips of bone and an ember pop where it was), flying tumbling onto its
-- hook on the wearer's hip trailing embers, hooked on with a clink of light; a skull meeting a blow, leaping off its
-- hook toward it and shattering, bone flung that way; the belt full, embers thrown up round the waist. A flying or
-- breaking skull is a copy of the very skull worn (its handle), so it is the one that lands or goes.
-- The look is on templates at ReplicatedStorage.Effects.TrophyFx, a place instance, not Rojo, made by
-- Assets/effects/accessories (its README.md); a template the place lacks is skipped, so this ships before they are
-- pasted. No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
local kitLayers = require(script.Parent.kitLayers)
local thrownPieces = require(script.Parent.thrownPieces)

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "TrophyFx"
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer.
	RIP = {
		Core = NumberRange.new(1, 1),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
		Puffs = NumberRange.new(2, 3),
	},
	HANG = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 5),
		Dust = NumberRange.new(3, 5),
	},
	SHATTER = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Bars = NumberRange.new(6, 8),
		Bone = NumberRange.new(8, 11),
		Shade = NumberRange.new(4, 5),
		Slit = NumberRange.new(2, 3),
		Embers = NumberRange.new(6, 9),
		Puffs = NumberRange.new(3, 4),
	},
	FULL = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Embers = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
	},
	QUAKE = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Shards = NumberRange.new(10, 13),
		Shade = NumberRange.new(5, 6),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(3, 3),
		Under = NumberRange.new(1, 1),
		Scorch = NumberRange.new(1, 1),
		Dust = NumberRange.new(10, 14),
		Embers = NumberRange.new(8, 12),
	},
	-- The burst's own chips of bone, thrown out evenly round its wearer (a little turned each), landing out to its
	-- reach: QUAKE_CHIPS of them, flung QUAKE_FLAT studs a second across the floor and QUAKE_UP up.
	QUAKE_CHIPS = 10,
	QUAKE_FLAT = NumberRange.new(22, 32),
	QUAKE_UP = 12,
	-- Bone chips: a torn-off skull throws RIP_CHIPS, a broken one BREAK_CHIPS, at CHIP_SPEED studs a second.
	RIP_CHIPS = NumberRange.new(2, 3),
	BREAK_CHIPS = NumberRange.new(4, 6),
	CHIP_SPEED = NumberRange.new(9, 16),
	CHIPS_MOST = 30,
	-- A skull's flight: popped up out of the body RISE studs, then flown onto its hook in FLY_SECONDS (and
	-- FLY_PER_STUD more a stud of its way) on an arc ARC of the way high, tumbling TUMBLE turns and squared onto the
	-- hook over its last SQUARE of the way; drawn GROW times its size as it leaves; its trail TRAIL_RATE pixels a
	-- second.
	RISE = 1.2,
	FLY_SECONDS = 0.34,
	FLY_PER_STUD = 0.012,
	ARC = 0.35,
	TUMBLE = 1.5,
	SQUARE = 0.35,
	GROW = 1.5,
	TRAIL_RATE = 60,
	-- A breaking skull leaps LEAP studs toward the blow over LEAP_SECONDS, turning, then shatters.
	LEAP = 1.1,
	LEAP_SECONDS = 0.09,
	-- First person draws the belt's own bursts this size.
	CLOSE_SCALE = 0.5,
})

type TFlight = {
	Copy: BasePart,
	From: Vector3,
	To: () -> CFrame?,
	Spin: Vector3,
	BornAt: number,
	Seconds: number,
	Size: Vector3,
	Attachment: Attachment?,
	Emitters: { ParticleEmitter },
	OnLanded: () -> (),
	IsClose: boolean,
}

type TLeap = { Copy: BasePart, From: CFrame, Way: Vector3, BornAt: number, IsClose: boolean }

local trophyFx = {}

local kit = kitLayers.New({})
local flights: { TFlight } = {}
local leaps: { TLeap } = {}
local chips = thrownPieces.NewPool("TrophyBone", Tune.CHIPS_MOST)
chips.Landed = thrownPieces.BrickLanded
local bone: { BasePart } = {}
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	table.clear(bone)
	local bricks = if folder then folder:FindFirstChild("Bone") else nil
	if bricks then
		for _, child in bricks:GetChildren() do
			if child:IsA("BasePart") then table.insert(bone, child) end
		end
	end
	-- The lobby has no arena: its chips land on its own floor.
	local lobby = Workspace:FindFirstChild("Lobby")
	if lobby and not Workspace:FindFirstChild("Arena") then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { lobby }
		chips.FloorParams = params
	end
	return folder
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- `count` chips of bone off `at`, thrown out round `way` (and up).
local function throwChips(at: Vector3, way: Vector3, count: NumberRange)
	if not templates() or #bone == 0 then return end
	local camera = Workspace.CurrentCamera.CFrame.Position
	local wanted = thrownPieces.Allowed(chips, roll(count), (at - camera).Magnitude)
	if wanted <= 0 then return end
	local floor = thrownPieces.FloorUnder(at, chips.FloorParams)
	for _ = 1, wanted do
		local flung = (way + random:NextUnitVector() * 0.8 + UP * 0.9).Unit
		local speed = random:NextNumber(Tune.CHIP_SPEED.Min, Tune.CHIP_SPEED.Max)
		thrownPieces.Throw(chips, bone[random:NextInteger(1, #bone)], nil, at, flung * speed, floor)
	end
end

-- A copy of the skull `skull` (a worn handle) of its own, unwelded and anchored, shown whatever the worn one is.
local function copyOf(skull: BasePart): BasePart
	local copy = skull:Clone()
	for _, child in copy:GetChildren() do
		if child:IsA("JointInstance") or child:IsA("Attachment") then child:Destroy() end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.Transparency = 0
	copy.LocalTransparencyModifier = 0
	copy.Name = "TrophyFlight"
	return copy
end

-- A skull torn off the body whose head is at `from`, flown onto the hook `to` says (in the world, nil: the belt is
-- gone and the skull with it), a copy of the worn `skull`; `onLanded` called as it is hooked on.
function trophyFx.Take(from: Vector3, skull: BasePart, to: () -> CFrame?, onLanded: () -> (), isClose: boolean)
	burst("Rip", Tune.RIP, from, UP)
	throwChips(from, UP, Tune.RIP_CHIPS)
	local hook = to()
	local way = if hook then (hook.Position - from).Magnitude else 0
	local copy = copyOf(skull)
	copy.CFrame = CFrame.new(from)
	copy.Parent = Workspace
	local folder = templates()
	local trail = if folder then folder:FindFirstChild("Trail") else nil
	local attachment, emitters = nil, {}
	if trail then
		attachment = Instance.new("Attachment")
		attachment.Parent = copy
		for _, source in trail:GetChildren() do
			if not source:IsA("ParticleEmitter") then continue end
			local emitter = source:Clone()
			emitter.Rate = Tune.TRAIL_RATE
			emitter.Enabled = true
			emitter.Parent = attachment
			table.insert(emitters, emitter)
		end
	end
	flights[#flights + 1] = {
		Copy = copy,
		From = from,
		To = to,
		Spin = random:NextUnitVector(),
		BornAt = os.clock(),
		Seconds = Tune.FLY_SECONDS + way * Tune.FLY_PER_STUD,
		Size = skull.Size,
		Attachment = attachment,
		Emitters = emitters,
		OnLanded = onLanded,
		IsClose = isClose,
	}
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- One frame of a flight; true once it is over.
local function stepFlight(flight: TFlight, now: number): boolean
	local hook = flight.To()
	if not hook then return true end
	local t = math.clamp((now - flight.BornAt) / flight.Seconds, 0, 1)
	local lifted = flight.From + UP * Tune.RISE
	local way = hook.Position - lifted
	-- Popped up out of the body fast, then on an arc that dips onto the hook.
	local rise = smooth(math.min(t / 0.2, 1))
	local along = smooth((t - 0.1) / 0.9)
	local arc = math.sin(along * math.pi) * way.Magnitude * Tune.ARC
	local at = flight.From:Lerp(lifted, rise) + way * along + UP * arc
	local tumble = CFrame.fromAxisAngle(flight.Spin, (1 - along) * Tune.TUMBLE * 2 * math.pi)
	local square = smooth((t - (1 - Tune.SQUARE)) / Tune.SQUARE)
	local turned = tumble:Lerp(hook.Rotation, square)
	flight.Copy.CFrame = CFrame.new(at) * turned.Rotation
	local size = 1 + (Tune.GROW - 1) * (1 - along)
	flight.Copy.Size = flight.Size * size
	return t >= 1
end

local function endFlight(flight: TFlight, isLanded: boolean)
	for _, emitter in flight.Emitters do
		emitter.Enabled = false
	end
	local hook = if isLanded then flight.To() else nil
	if hook then
		burst("Hang", Tune.HANG, hook.Position, UP, if flight.IsClose then Tune.CLOSE_SCALE else 1)
		flight.OnLanded()
	end
	flight.Copy:Destroy()
end

-- The worn `skull` (its frame as it hangs now) meets a blow from `from`: a copy leaps off toward it and shatters, bone
-- flung that way. The worn one is hidden by the caller.
function trophyFx.Break(skull: BasePart, from: Vector3, isClose: boolean)
	local frame = skull.CFrame
	local way = from - frame.Position
	way = Vector3.new(way.X, 0, way.Z)
	way = if way.Magnitude > 1e-3 then way.Unit else -frame.LookVector
	local copy = copyOf(skull)
	copy.CFrame = frame
	copy.Parent = Workspace
	leaps[#leaps + 1] = { Copy = copy, From = frame, Way = way, BornAt = os.clock(), IsClose = isClose }
end

local function stepLeap(leap: TLeap, now: number): boolean
	local u = math.clamp((now - leap.BornAt) / Tune.LEAP_SECONDS, 0, 1)
	local eased = 1 - (1 - u) * (1 - u)
	leap.Copy.CFrame = (leap.From + leap.Way * Tune.LEAP * eased + UP * 0.4 * eased)
		* CFrame.fromAxisAngle(leap.Way:Cross(UP), -0.8 * eased)
	if u < 1 then return false end

	local at = leap.Copy.Position
	burst("Shatter", Tune.SHATTER, at, leap.Way, if leap.IsClose then Tune.CLOSE_SCALE else 1)
	throwChips(at, leap.Way, Tune.BREAK_CHIPS)
	leap.Copy:Destroy()
	return true
end

-- A broken skull's burst round the feet at `feet`: a shock of bone across the floor to its reach (the templates' rings
-- are sized to it, measured from above) and chips of bone thrown out to it all round.
function trophyFx.Quake(feet: Vector3, isClose: boolean)
	burst("Quake", Tune.QUAKE, feet + UP * 0.15, UP)
	if not templates() or #bone == 0 then return end
	local camera = Workspace.CurrentCamera.CFrame.Position
	local count = thrownPieces.Allowed(chips, Tune.QUAKE_CHIPS, (feet - camera).Magnitude)
	local floor = thrownPieces.FloorUnder(feet + UP * 2, chips.FloorParams)
	local turned = random:NextNumber(0, math.pi * 2)
	-- First person throws fewer: the eye is in the middle of it.
	if isClose then count = math.ceil(count / 2) end
	for index = 1, count do
		local angle = turned + (index + random:NextNumber(-0.3, 0.3)) / count * math.pi * 2
		local flat = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local speed = random:NextNumber(Tune.QUAKE_FLAT.Min, Tune.QUAKE_FLAT.Max)
		local from = feet + flat * 0.8 + UP * 0.6
		thrownPieces.Throw(
			chips,
			bone[random:NextInteger(1, #bone)],
			nil,
			from,
			flat * speed + UP * Tune.QUAKE_UP,
			floor
		)
	end
end

-- The belt round the waist at `at` is full: embers thrown up round it.
function trophyFx.Full(at: Vector3, isClose: boolean)
	burst("Full", Tune.FULL, at, UP, if isClose then Tune.CLOSE_SCALE else 1)
end

function trophyFx.Step()
	local now = os.clock()
	for index = #flights, 1, -1 do
		local flight = flights[index]
		local isOver = stepFlight(flight, now)
		if not isOver then continue end
		flights[index] = flights[#flights]
		flights[#flights] = nil
		endFlight(flight, flight.To() ~= nil)
	end
	for index = #leaps, 1, -1 do
		if not stepLeap(leaps[index], now) then continue end
		leaps[index] = leaps[#leaps]
		leaps[#leaps] = nil
	end
	thrownPieces.Step(chips)
	kitLayers.EndFrame(kit)
end

return trophyFx
