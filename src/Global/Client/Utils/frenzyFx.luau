-- Frenzy as it is seen (minotaurFx's kit, VFX.md 66): the take-off's kick, the ribbons off the horns and the fire
-- trailing the body through the leap, the landing's blow and burning crater, the frenzy's aura riding the giant with
-- a heat pooled under its feet, each footfall glowing in the floor, and the frenzy leaving the body. What rides the
-- body follows its size as it grows, its particles too. The caster's own client also draws where the leap will land,
-- as an enemy's round warning is drawn (floorWarning, in the class's colour), moved as they steer it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local floorWarning = require(script.Parent.floorWarning)
local minotaurFx = require(script.Parent.minotaurFx)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local frenzyFx = {}

-- Called for each of a frenzied body's footfalls: its caster and where the foot came down.
frenzyFx.OnFootfall = nil :: ((casterId: number, at: Vector3) -> ())?

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local Look = floorWarning.Look

local Tune = table.freeze({
	KICK = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(1, 2),
		Puffs = NumberRange.new(7, 10),
		Chips = NumberRange.new(10, 14),
		Sparks = NumberRange.new(10, 14),
		Shade = NumberRange.new(5, 7),
		Scorch = NumberRange.new(1, 1),
	},
	FOOTFALL = {
		Ring = NumberRange.new(1, 1),
		Puffs = NumberRange.new(4, 6),
		Chips = NumberRange.new(3, 5),
		Heat = NumberRange.new(1, 1),
		Embers = NumberRange.new(3, 5),
	},
	VENT = {
		Pixels = NumberRange.new(9, 12),
		Shade = NumberRange.new(4, 5),
		Embers = NumberRange.new(10, 14),
		Puffs = NumberRange.new(5, 7),
	},
	-- Through the leap: embers and flames a second off the body, in a box TRAIL_BOX times its torso.
	TRAIL_EMBERS = 80,
	TRAIL_FLAMES = 110,
	TRAIL_BOX = 1.5,
	-- The horns' ribbons: as wide as the last of each horn, in the head's space at an avatar's own size (mirrored for
	-- the left).
	HORN_ROOT = Vector3.new(1.0, 0.95, -0.6),
	HORN_TIP = Vector3.new(1.05, 1.25, -0.75),
	-- The landing: its crater CRATER of its reach out, of rock CRATER_SIZE big, standing CRATER_HOLD, burning on
	-- SMOULDER seconds with CRACKS glowing lines across it.
	CRATER = 0.6,
	CRATER_SIZE = 0.95,
	CRATER_HOLD = 1.5,
	BRICKS = 16,
	SMOULDER = 2,
	CRACKS = 10,
	-- The frenzy's aura a second (small flames, tall ones, embers), in a box AURA_BOX times the torso, its particles
	-- drawn PARTICLE_GROWTH of the way to the body's own size (all the way, a giant's flames read as a bonfire).
	AURA_FLAMES = 100,
	AURA_TONGUES = 38,
	AURA_EMBERS = 34,
	AURA_BOX = 1.35,
	PARTICLE_GROWTH = 0.8,
	-- The heat pooled under the giant's feet a second (its heat, its embers), in a flat box GROUND_BOX times the
	-- torso's width across.
	GROUND_HEAT = 9,
	GROUND_EMBERS = 14,
	GROUND_BOX = 2.2,
	-- Each footprint: a row of glowing squares PRINT_WIDTH across and PRINT_LONG long along the way the body faces
	-- (times its size).
	PRINT_LONG = 1.6,
	PRINT_WIDTH = 0.8,
	-- A footfall every STRIDE studs walked (times the body's size), FOOT_OUT studs off the body's middle to each side
	-- in turn (times its size), while it is on the floor (its fall slower than FLOOR_SPEED).
	STRIDE = 3.4,
	FOOT_OUT = 0.6,
	FLOOR_SPEED = 6,
	-- An avatar's torso is this tall: a body's size is its torso's over this.
	TORSO_HEIGHT = 2,
})

-- A body in its leap or its frenzy: its parts, what rides them (the leap's ribbons and trail, the frenzy's aura),
-- the size they were last fitted to, and its stride (how far it has walked since its last footfall, which foot next).
type TBody = {
	Root: BasePart,
	Head: BasePart?,
	Torso: BasePart,
	Ribbons: { minotaurFx.TRibbon },
	Trail: minotaurFx.TRider?,
	Aura: minotaurFx.TRider?,
	Ground: minotaurFx.TRider?,
	Fitted: number,
	Last: Vector3,
	Walked: number,
	Foot: number,
	IsFrenzied: boolean,
	-- Its pose tells its footfalls (Stepped: a stampeding giant), not how far it has walked.
	IsTold: boolean,
}

local bodies: { [number]: TBody } = {}
-- A leap's landing as its caster's client draws it: the warning, how long it has stood, where it is and how far it
-- reaches, and the os.clock it landed (nil while the body flies).
type TAim = { Warning: floorWarning.TFlat, Age: number, At: Vector3, Radius: number, LandedAt: number? }
local aims: { [number]: TAim } = {}

local function sizeOf(body: TBody): number
	return body.Torso.Size.Y / Tune.TORSO_HEIGHT
end

-- The flat box under `body`'s feet, and where it rides off the root: an R6 root stands half its height plus a leg
-- (its own height) over the floor.
local function groundBox(body: TBody): (Vector3, CFrame)
	local torso, root = body.Torso.Size, body.Root.Size
	local across = torso.X * Tune.GROUND_BOX
	return Vector3.new(across, 0.2, across), CFrame.new(0, -root.Y * 1.5 + 0.1, 0)
end

-- Everything riding `body` made to fit it at `size`.
local function fit(body: TBody, size: number)
	body.Fitted = size
	local torso = body.Torso.Size
	local trail, aura, ground = body.Trail, body.Aura, body.Ground
	local grown = 1 + (size - 1) * Tune.PARTICLE_GROWTH
	if trail then minotaurFx.Refit(trail, torso * Tune.TRAIL_BOX, CFrame.identity, grown) end
	if aura then minotaurFx.Refit(aura, torso * Tune.AURA_BOX, CFrame.identity, grown) end
	if ground then
		local box, offset = groundBox(body)
		minotaurFx.Refit(ground, box, offset, grown)
	end
	for index, ribbon in body.Ribbons do
		local mirror = Vector3.new(if index == 1 then -1 else 1, 1, 1) * size
		ribbon.From.Position = Tune.HORN_ROOT * mirror
		ribbon.To.Position = Tune.HORN_TIP * mirror
	end
end

local function unleap(body: TBody)
	for _, ribbon in body.Ribbons do
		minotaurFx.Unribbon(ribbon)
	end
	table.clear(body.Ribbons)
	local trail = body.Trail
	if trail then minotaurFx.Unride(trail, 1) end
	body.Trail = nil
end

-- Character `casterId` leaps: the kick where they leave the floor, the ribbons off their horns and the fire they
-- trail.
function frenzyFx.Leap(casterId: number, root: BasePart, head: BasePart?, torso: BasePart)
	frenzyFx.Drop(casterId)
	local feet = minotaurFx.Floor(root.Position)
	minotaurFx.Burst("LeapKick", Tune.KICK, feet, UP)
	local body: TBody = {
		Root = root,
		Head = head,
		Torso = torso,
		Ribbons = {},
		Trail = minotaurFx.Ride("LeapTrail", torso, torso.Size * Tune.TRAIL_BOX, CFrame.identity),
		Aura = nil,
		Ground = nil,
		Fitted = 0,
		Last = root.Position,
		Walked = 0,
		Foot = 1,
		IsFrenzied = false,
		IsTold = false,
	}
	if head then
		for _ = 1, 2 do
			local ribbon = minotaurFx.Ribbon(head, Tune.HORN_ROOT, Tune.HORN_TIP)
			if not ribbon then break end
			minotaurFx.Lit(ribbon, true)
			body.Ribbons[#body.Ribbons + 1] = ribbon
		end
	end
	fit(body, sizeOf(body))
	bodies[casterId] = body
end

-- The landing's blow at `at` reaching `radius` (minotaurFx.TBlow): what Land draws, and the floor it breaks for a
-- scene drawing that alone (minotaurFx.BreakFloor).
function frenzyFx.LandBlow(at: Vector3, radius: number, isClose: boolean): minotaurFx.TBlow
	return {
		At = at,
		Radius = radius,
		Crater = radius * Tune.CRATER,
		CraterSize = Tune.CRATER_SIZE,
		Hold = Tune.CRATER_HOLD,
		Bricks = Tune.BRICKS,
		IsClose = isClose,
		Smoulder = Tune.SMOULDER,
		Cracks = Tune.CRACKS,
	}
end

-- The leap lands `at` (on the floor), reaching `radius`: the blow, and the frenzy's aura on the body from here.
-- `isClose`: its caster's own first person.
function frenzyFx.Land(casterId: number, at: Vector3, radius: number, isClose: boolean)
	minotaurFx.Blow(frenzyFx.LandBlow(at, radius, isClose))
	local body = bodies[casterId]
	if not body or body.IsFrenzied then return end
	unleap(body)
	body.IsFrenzied = true
	body.Last = body.Root.Position
	body.Walked = 0
	body.Aura = minotaurFx.Ride("Aura", body.Torso, body.Torso.Size * Tune.AURA_BOX, CFrame.identity)
	local box, offset = groundBox(body)
	body.Ground = minotaurFx.Ride("Ground", body.Root, box, offset)
	fit(body, sizeOf(body))
end

-- Where `casterId`'s leap will land, drawn one frame on: `at` on the floor, `radius` out, `share` of its flight flown
-- and `left` seconds of it to go. Its outline pulses faster as it nears, its fill grows to full as it lands, and it
-- heats over its last moment.
function frenzyFx.Aim(casterId: number, at: Vector3, radius: number, share: number, left: number, dt: number)
	local aim = aims[casterId]
	if not aim then
		local warning = floorWarning.NewFlat("FrenzyLanding", ETelegraphs.Circle, radius, minotaurFx.Folder())
		aim = { Warning = warning, Age = 0, At = at, Radius = radius }
		aims[casterId] = aim
	end
	if aim.LandedAt then return end
	aim.Age += dt
	aim.At, aim.Radius = at, radius

	local heat = floorWarning.Heat(left)
	local color = minotaurFx.WARNING
	floorWarning.DrawFlat(
		aim.Warning,
		CFrame.new(at),
		radius,
		0,
		floorWarning.PopScale(aim.Age),
		floorWarning.Pulse(aim.Warning, color, dt, floorWarning.PulseHz(share), heat),
		floorWarning.PopClear(aim.Age),
		share,
		floorWarning.FillTint(color, heat),
		0
	)
end

-- `casterId`'s drawn landing is down (at `at`, or where it was last drawn): it flashes white-hot there and fades.
function frenzyFx.Aimed(casterId: number, at: Vector3?)
	local aim = aims[casterId]
	if not aim or aim.LandedAt then return end
	aim.LandedAt = os.clock()
	if at then aim.At = at end
end

-- `casterId`'s drawn landing gone at once (the leap ended with no landing).
function frenzyFx.Unaim(casterId: number)
	local aim = aims[casterId]
	if not aim then return end
	aims[casterId] = nil
	floorWarning.FreeFlat(aim.Warning)
end

-- A landed warning's flash: white-hot, swelling a little and fading. False once gone.
local function stepAim(aim: TAim): boolean
	local landedAt = aim.LandedAt
	if not landedAt then return true end
	local t = math.clamp((os.clock() - landedAt) / Look.IMPACT_SECONDS, 0, 1)
	local swell, tint, clear = floorWarning.Impact(minotaurFx.WARNING, t)
	floorWarning.DrawFlat(aim.Warning, CFrame.new(aim.At), aim.Radius, 0, swell, tint, clear, 0, tint, 1)
	return t < 1
end

-- The frenzy leaves character `casterId`: its heat let go upward.
function frenzyFx.End(casterId: number)
	local body = bodies[casterId]
	if not body then return end
	if body.IsFrenzied then
		minotaurFx.Burst("Vent", Tune.VENT, body.Torso.Position, UP, minotaurFx.Sized(sizeOf(body)))
	end
	frenzyFx.Drop(casterId)
end

function frenzyFx.Drop(casterId: number)
	frenzyFx.Unaim(casterId)
	local body = bodies[casterId]
	if not body then return end
	bodies[casterId] = nil
	unleap(body)
	local aura, ground = body.Aura, body.Ground
	if aura then minotaurFx.Unride(aura, 1) end
	if ground then minotaurFx.Unride(ground, 1) end
end

-- One of the giant's footfalls, `out` from under its middle: the floor's blow, a glowing print and its sound.
local function footfall(casterId: number, body: TBody, out: Vector3)
	local root, size = body.Root, sizeOf(body)
	local at = minotaurFx.Floor(root.Position + out)
	minotaurFx.Burst("Footfall", Tune.FOOTFALL, at, UP, minotaurFx.Sized(size * 0.75))
	local look = root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z).Unit * (Tune.PRINT_LONG * size / 2)
	minotaurFx.Prints(at - ahead, at + ahead, Tune.PRINT_WIDTH * size, 0, 0)
	local told = frenzyFx.OnFootfall
	if told then told(casterId, at) end
end

-- `foot` ("Left" or "Right") of `model` came down (the Stampede's, whose pose says when): a giant's footfall from then on,
-- in place of one by how far it walked. Nothing for a body in no frenzy.
function frenzyFx.Stepped(model: Model, foot: string)
	for casterId, body in bodies do
		if body.Root.Parent ~= model or not body.IsFrenzied then continue end
		local leg = model:FindFirstChild(foot .. " Leg")
		if not leg or not leg:IsA("BasePart") then return end
		body.IsTold = true
		footfall(casterId, body, (leg.Position - body.Root.Position) * FLAT)
		return
	end
end

-- Every leaping and frenzied body, `dt` game seconds on; `timeScale` is the match's.
function frenzyFx.Step(dt: number, timeScale: number)
	for casterId, aim in aims do
		if not stepAim(aim) then frenzyFx.Unaim(casterId) end
	end

	for casterId, body in bodies do
		local root = body.Root
		if not root.Parent or not body.Torso.Parent then
			frenzyFx.Drop(casterId)
			continue
		end

		local size = sizeOf(body)
		if size ~= body.Fitted then fit(body, size) end
		local trail, aura = body.Trail, body.Aura
		if trail then
			minotaurFx.Feed(trail, "Embers", Tune.TRAIL_EMBERS, dt)
			minotaurFx.Feed(trail, "Flames", Tune.TRAIL_FLAMES, dt)
		end
		if not aura then continue end
		minotaurFx.Feed(aura, "Flames", Tune.AURA_FLAMES, dt)
		minotaurFx.Feed(aura, "Tongues", Tune.AURA_TONGUES, dt)
		minotaurFx.Feed(aura, "Embers", Tune.AURA_EMBERS, dt)
		local ground = body.Ground
		if ground and math.abs(root.AssemblyLinearVelocity.Y) <= Tune.FLOOR_SPEED then
			minotaurFx.Feed(ground, "Heat", Tune.GROUND_HEAT, dt)
			minotaurFx.Feed(ground, "Embers", Tune.GROUND_EMBERS, dt)
		end

		-- The giant's footfalls, by how far it has walked.
		local position = root.Position
		local moved = ((position - body.Last) * FLAT).Magnitude
		body.Last = position
		if math.abs(root.AssemblyLinearVelocity.Y) > Tune.FLOOR_SPEED then continue end
		body.Walked += moved
		if body.IsTold or body.Walked < Tune.STRIDE * size then continue end
		body.Walked = 0
		body.Foot = -body.Foot
		footfall(casterId, body, root.CFrame.RightVector * (Tune.FOOT_OUT * size * body.Foot))
	end
	minotaurFx.Step(timeScale)
end

return frenzyFx
