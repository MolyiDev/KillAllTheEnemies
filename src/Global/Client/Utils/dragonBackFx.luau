-- What Dragon Form's way back throws, beat by beat (dragonFormBack's clock): its feet stepping in, the air its wings throw off
-- as they open, the heat that climbs it from the tail's end to the chest, the fire the player comes up out of, their landing,
-- sparks off what they wear as it cools, and the breath they let go. On Dragon Form's own kit and hosts (dragonFormFx).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local dragonFireFx = require(script.Parent.dragonFireFx)
local dragonFormBack = require(script.Parent.dragonFormBack)
local dragonFormFx = require(script.Parent.dragonFormFx)
local houseFire = require(script.Parent.houseFire)
local DragonFormCore = require(ReplicatedStorage.GlobalShared.Core.DragonFormCore)

local dragonBackFx = {}

local Back = DragonFormCore.Back
local UP = Vector3.yAxis

local function smooth(share: number): number
	local u = math.clamp(share, 0, 1)
	return u * u * (3 - 2 * u)
end

-- The fires that ride it: whose bone, which piece's place and size, the host (dragonFormFx's), when it catches and is out, how
-- much a second, and how large its box is of its own.
type TLick = { Host: string, Bone: string, Piece: string, On: number, Off: number, Rate: number, Box: Vector3 }
local LICKS: { TLick } = table.freeze({
	{ Host = "TailB", Bone = "Tail6", Piece = "Tail", On = 0.24, Off = 0.66, Rate = 60, Box = Vector3.new(1, 1, 3) },
	{
		Host = "TailA",
		Bone = "Tail3",
		Piece = "Tail",
		On = 0.34,
		Off = 0.98,
		Rate = 70,
		Box = Vector3.new(1.4, 1.4, 4),
	},
	{ Host = "Hips", Bone = "Hips", Piece = "Body", On = 0.42, Off = 0.86, Rate = 80, Box = Vector3.new(3, 3, 3) },
	{
		Host = "ArmL",
		Bone = "WingFore_L",
		Piece = "Wings",
		On = 0.46,
		Off = 1.08,
		Rate = 46,
		Box = Vector3.new(3, 1.4, 1.4),
	},
	{
		Host = "ArmR",
		Bone = "WingFore_R",
		Piece = "Wings",
		On = 0.46,
		Off = 1.08,
		Rate = 46,
		Box = Vector3.new(3, 1.4, 1.4),
	},
	{
		Host = "HandL",
		Bone = "Finger1Tip_L",
		Piece = "Wings",
		On = 0.56,
		Off = 1.06,
		Rate = 40,
		Box = Vector3.new(3, 1.4, 2),
	},
	{
		Host = "HandR",
		Bone = "Finger1Tip_R",
		Piece = "Wings",
		On = 0.56,
		Off = 1.06,
		Rate = 40,
		Box = Vector3.new(3, 1.4, 2),
	},
	{ Host = "Head", Bone = "Head", Piece = "Neck", On = 0.5, Off = 0.96, Rate = 60, Box = Vector3.new(1.8, 1.8, 2.4) },
}) :: any

-- The breath let go: a little smoke from the mouth, with the last of the fire in it.
local function breathHost(fx: dragonFormFx.TFx): any
	local host = fx.Hosts.BackBreath
	if host then return host end
	host = dragonFireFx.NewHost("FormBackBreath", Vector3.new(0.5, 0.3, 0.3), {
		Smoke = function(emitter: ParticleEmitter)
			houseFire.Soot(emitter, 1.5)
			emitter.EmissionDirection = Enum.NormalId.Front
			emitter.SpreadAngle = Vector2.new(9, 9)
			emitter.Speed = NumberRange.new(5, 9)
			emitter.Drag = 4
			emitter.Lifetime = NumberRange.new(0.5, 0.8)
			emitter.Acceleration = Vector3.new(0, 5, 0)
		end,
		Spark = dragonFormFx.TongueOf(dragonFormFx.FireOf(0.35, { 0.2, 0.4 }, { 6, 11 }, 9, 5, 4), Enum.NormalId.Front),
	})
	fx.Hosts.BackBreath = host
	return host
end

-- `last` to `age` (seconds) of the way back, on `base` (the floor under the player, -Z the way they face).
-- `seen`: how much of their body is (0: the lens is in its head, and nothing is thrown there). `isLensIn`: it is
-- on its way in there, through all of this, so no tongue of flame stands in its way (one of them is a whole screen).
function dragonBackFx.Step(
	fx: dragonFormFx.TFx,
	body: any,
	state: dragonFormBack.TState,
	age: number,
	last: number,
	dt: number,
	base: CFrame,
	seen: number,
	isLensIn: boolean
)
	local function waited(beat: number): boolean
		return last < beat and age >= beat
	end
	-- (its beats are on the curves' own clock)
	age, last = age / Back.SLOWER, last / Back.SLOWER
	local throw, shine = dragonFormFx.Throw, dragonFormFx.Shine
	local floor, way, right = base.Position + UP * 0.06, base.LookVector, base.RightVector
	local torso = state.Torso

	-- The hind feet, one after the other.
	for index, at in dragonFormBack.Tune.STEP_AT do
		if waited(at + dragonFormBack.Tune.STEP_SECONDS - 0.02) then
			dragonFormFx.Footfall(floor + right * (if index == 1 then -2 else 2) - way * 1.5, 0.8)
		end
	end
	-- The wings thrown open as it rears: their air goes out over the floor to both sides.
	if waited(0.42) then
		dragonFormFx.DustRing(floor, 5, 1.4, 6)
		for _, side in { -1, 1 } do
			throw("Gust", { Grit = 6 }, floor + right * (side * 7) + UP * 5, right * side - UP * 0.5, 1.4)
		end
	end

	-- The heat climbs it.
	local tongues = if isLensIn then 0 else 1
	for _, lick in LICKS do
		local lit = smooth((age - lick.On) / 0.14) * (1 - smooth((age - lick.Off + 0.14) / 0.14))
		local drawn = state.Drawn[lick.Piece]
		if lit < 0.03 or drawn <= 0.05 then continue end
		local bone = body:BoneAt(lick.Bone) :: CFrame
		local host = dragonFormFx.HostOf(fx, lick.Host)
		dragonFireFx.Place(host, (state.Shift[lick.Piece] or CFrame.identity) * bone, lick.Box * drawn)
		dragonFireFx.Feed(host, "Fire", lick.Rate * 0.55 * lit * dt)
		dragonFireFx.Feed(host, "Flame", lick.Rate * 0.17 * tongues * lit * dt)
		dragonFireFx.Feed(host, "Shade", lick.Rate * 0.35 * lit * dt)
	end
	-- And the player comes up through it: low round their legs, never over their back.
	local through = smooth((age - 0.62) / 0.12) * (1 - smooth((age - 0.98) / 0.2)) * seen
	if through > 0.03 then
		local host = dragonFormFx.HostOf(fx, "Embers")
		local middle = base.Position + UP * 1.7
		dragonFireFx.Place(host, CFrame.lookAt(middle, middle + way), Vector3.new(3.6, 3, 3.4))
		dragonFireFx.Feed(host, "Fire", 90 * through * dt)
		dragonFireFx.Feed(host, "Flame", 24 * tongues * through * dt)
		dragonFireFx.Feed(host, "Shade", 40 * through * dt)
	end
	shine(fx, "Chest", 26, torso.Position + UP, 0.55 * smooth((age - 0.3) / 0.35) * (1 - smooth((age - 0.95) / 0.6)))

	-- Down on their feet.
	if waited(0.99) then
		dragonFormFx.DustRing(floor, 4, 0.9, 2)
		if seen > 0.5 then throw("Blast", { Glints = 12, Embers = 10 }, floor + UP * 2.2, nil, 0.4) end
		throw("Scorch", { Scorch = 1, Cinders = 8 }, floor, nil, 0.9)
	end
	-- What still glows on them throws a few sparks as it cools.
	if seen > 0.5 and (waited(1.12) or waited(1.26)) then
		local at = torso * Vector3.new(0, 0.6, 1)
		throw("Burst", { Embers = 4 }, at, nil, 0.45)
	end
	-- The breath let go.
	local let = smooth((age - 1.52) / 0.08) * (1 - smooth((age - 1.7) / 0.16)) * seen
	if let > 0.03 then
		local head = state.Limbs.Head
		local host = breathHost(fx)
		dragonFireFx.Place(host, head * CFrame.new(0, -0.25, -0.75) * CFrame.Angles(-0.25, 0, 0))
		dragonFireFx.Feed(host, "Smoke", 26 * let * dt)
		dragonFireFx.Feed(host, "Spark", 16 * let * dt)
	end
end

-- Cut short: the fire it goes in with, `last` to `share` (0 to 1) of the way, and the puff it is gone in.
function dragonBackFx.Short(
	fx: dragonFormFx.TFx,
	body: any,
	state: dragonFormBack.TState,
	share: number,
	last: number,
	dt: number
)
	local size = state.Drawn.Body
	local lit = smooth(share / 0.25) * (1 - smooth((share - 0.5) / 0.3))
	for _, each in { { "Hips", "Hips" }, { "TailA", "Tail3" }, { "Neck", "Neck2" } } do
		local host = dragonFormFx.HostOf(fx, each[1])
		dragonFireFx.Place(host, body:BoneAt(each[2]) :: CFrame, Vector3.new(3, 3, 4) * size)
		dragonFireFx.Feed(host, "Fire", 50 * lit * dt)
		dragonFireFx.Feed(host, "Flame", 9 * lit * dt)
		dragonFireFx.Feed(host, "Shade", 34 * lit * dt)
	end
	dragonFormFx.Shine(fx, "Chest", 26, state.Torso.Position + UP, 0.5 * lit)
	if last < 0.86 and share >= 0.86 then
		dragonFormFx.Throw("Blast", { Glints = 10, Embers = 10 }, state.Torso.Position, nil, 0.4)
		dragonFormFx.DustRing(dragonFormFx.FloorUnder(state.Torso.Position), 4, 1.1, 2)
	end
end

return dragonBackFx
