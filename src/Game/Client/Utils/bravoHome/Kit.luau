-- The effects of Bravo's scenes (bravoHome): the crystal still stuck on a freed trooper and shaken off, sand off a
-- boot, two bodies or two palms meeting, a ring of people lifted and set down, a camera's flash, the hug's own light.
-- Built in code from the house sprites (VFX.md 30, 105), thrown through fxBudget from copies made once: an emitter is
-- moved and fired once a frame. A stage (Stage) gives the clock, the bodies and the space: places come in that space,
-- and everything in here is the world's.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Acts = require(script.Parent.Acts)
local dapRays = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dapRays)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local scaledEmitters = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.scaledEmitters)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)

local Kit = {}

local SOFT = "rbxassetid://131076345923453"
local BLOCK = "rbxassetid://89149759592651"
local PUFF = "rbxassetid://137289777881204"
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local rgb = Color3.fromRGB
local Violet = table.freeze({
	Pale = rgb(238, 206, 255),
	Hue = rgb(176, 92, 255),
	Deep = rgb(104, 34, 190),
	Dark = rgb(52, 14, 104),
})
local Ice = table.freeze({ Pale = rgb(186, 232, 255), Hue = rgb(96, 176, 255), Deep = rgb(40, 92, 210) })
-- The dig's sand as its evening has it (missionDusk), and dust beaten out of the squad's suits.
local Sand = table.freeze({
	Lit = rgb(255, 226, 184),
	Pale = rgb(244, 196, 148),
	Hue = rgb(188, 142, 110),
	Deep = rgb(126, 88, 74),
	Dark = rgb(82, 56, 54),
})
local Cloth = table.freeze({ Pale = rgb(214, 186, 160), Hue = rgb(160, 134, 122), Deep = rgb(92, 82, 98) })
local Gold = table.freeze({ Pale = rgb(255, 236, 190), Hue = rgb(255, 196, 110), Deep = rgb(214, 128, 62) })

local Tune = table.freeze({
	-- A piece of crust once it is off: out from the body's axis, round it the way the body turns, and up (studs a
	-- second, at strength 1).
	OUT = NumberRange.new(10, 17),
	ROUND = 7,
	LIFT = NumberRange.new(9, 17),
	GRAVITY = 62,
	SPIN = NumberRange.new(9, 20),
	BOUNCE = 0.36,
	FRICTION = 0.5,
	-- It has bounced once: gone SHRINK seconds after.
	SHRINK = 0.42,
	-- What of the limb's own speed it takes with it, at most (studs a second).
	CARRY = 22,
	-- The pieces of one Shed leave over this long.
	SHED_OVER = 0.13,
	-- The spiral of glitter round the body: turns, seconds, how far out it starts.
	SWIRL_SECONDS = 0.24,
	SWIRL_TURNS = 1.35,
	SWIRL_OUT = 1.1,
})

local random = Random.new(11)
local emitters = scaledEmitters.New()

local function numbers(points: { number }, scale: number?): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1] * (scale or 1))
	end
	return NumberSequence.new(keys)
end
local function ramp(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end
local function range(of: NumberRange): number
	return random:NextNumber(of.Min, of.Max)
end

-- ------------------------------ copies of a burst's layers, taken in turn
type TCopy = { Host: Attachment, Layers: { [string]: ParticleEmitter } }
type TPool = {
	Copies: { TCopy },
	Turn: number,
	Most: number,
	IsReal: boolean?,
	Build: (layer: (name: string, texture: string) -> ParticleEmitter) -> (),
}
-- IsReal: at its own pace whatever the scene's (a flash falls while the picture it took holds the scene still).
local function newPool(most: number, build, isReal: boolean?): TPool
	return { Copies = {}, Turn = 0, Most = most, IsReal = isReal, Build = build }
end
-- One more copy of `pool`'s.
local function build(pool: TPool): TCopy
	local host = Instance.new("Attachment")
	host.Name = "BravoHome"
	host.Parent = Workspace.Terrain
	local layers = {}
	pool.Build(function(name: string, texture: string): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name, emitter.Texture = name, texture
		if texture == BLOCK then voxels.Dress(emitter) end
		if texture == PUFF then houseFire.Sheet(emitter) end
		emitter.LightInfluence, emitter.Rate, emitter.Rotation = 0, 0, NumberRange.new(0)
		emitter.EmissionDirection = Enum.NormalId.Top
		if not pool.IsReal then scaledEmitters.Add(emitters, emitter) end
		emitter.Parent = host
		layers[name] = emitter
		return emitter
	end)
	-- Dressed now: its first burst may be in this very frame (voxels.Dress waits for its end).
	for _, emitter in layers do
		voxels.Paint(emitter)
	end
	local copy = { Host = host, Layers = layers }
	table.insert(pool.Copies, copy)
	return copy
end
local function take(pool: TPool, at: Vector3, way: Vector3): TCopy
	pool.Turn = pool.Turn % pool.Most + 1
	local copy = pool.Copies[pool.Turn] or build(pool)
	-- Its Top along `way`.
	copy.Host.WorldCFrame = if way.Magnitude < 1e-3 or math.abs(way.Unit.Y) > 0.999
		then CFrame.new(at) * CFrame.Angles(if way.Y < 0 then math.pi else 0, 0, 0)
		else CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
	return copy
end
local function throw(pool: TPool, at: Vector3, way: Vector3, counts: { [string]: number })
	local copy = take(pool, at, way)
	for name, count in counts do
		if count > 0 then fxBudget.Emit(copy.Layers[name], count, at) end
	end
end

-- ------------------------------ what runs each frame, on the stage's clock
type TRun = (t: number, dt: number) -> boolean -- true: done
local function ONCE(): boolean
	return true
end
local function run(stage: any, step: TRun)
	local runs: { TRun }? = stage.KitRuns
	if runs then
		table.insert(runs, step)
		return
	end
	local made: { TRun } = { step }
	stage.KitRuns = made
	table.insert(stage.Steps, function(t: number, dt: number)
		scaledEmitters.Set(emitters, stage.Rate or 1)
		for i = #made, 1, -1 do
			if made[i](t, dt) then table.remove(made, i) end
		end
	end)
end

-- Every copy of `pools` made ahead, one a frame: all of them in the frame of their burst made it a long one.
local function fill(stage: any, pools: { TPool })
	local index = 1
	run(stage, function(): boolean
		while pools[index] and #pools[index].Copies >= pools[index].Most do
			index += 1
		end
		if pools[index] then build(pools[index]) end
		return pools[index] == nil
	end)
end

-- ============================== The crust

-- Glitter off a piece as it cracks away, the way it goes.
local glitter = newPool(8, function(layer)
	local motes = layer("Motes", BLOCK)
	motes.SpreadAngle = Vector2.new(26, 26)
	motes.Lifetime = NumberRange.new(0.4, 0.8)
	motes.Speed = NumberRange.new(9, 26)
	motes.Drag = 4.5
	motes.Acceleration = Vector3.new(0, -14, 0)
	motes.Size = numbers({ 0, 0.36, 0.6, 0.3, 1, 0 })
	motes.Color = ramp(Violet.Pale, Violet.Hue, Violet.Hue, Violet.Deep)
	motes.LightEmission = 0.4
	local chips = layer("Chips", BLOCK)
	chips.SpreadAngle = Vector2.new(34, 34)
	chips.Lifetime = NumberRange.new(0.35, 0.65)
	chips.Speed = NumberRange.new(10, 22)
	chips.Drag = 2.5
	chips.Acceleration = Vector3.new(0, -40, 0)
	chips.Size = numbers({ 0, 0.42, 0.7, 0.34, 1, 0 })
	chips.Color = ramp(Violet.Hue, Violet.Deep, Violet.Dark)
	chips.LightEmission = 0
	-- Drops off its way, gone before they turn down.
	local drops = layer("Drops", BLOCK)
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Squash = numbers({ 0, -2.2, 1, -1.2 })
	drops.SpreadAngle = Vector2.new(20, 20)
	drops.Lifetime = NumberRange.new(0.14, 0.24)
	drops.Speed = NumberRange.new(24, 40)
	drops.Drag = 2.5
	drops.Acceleration = Vector3.new(0, -14, 0)
	drops.Size = numbers({ 0, 0.6, 1, 0.25 })
	drops.Color = ramp(Violet.Pale, Violet.Hue, Violet.Deep)
	drops.LightEmission = 0.8
	drops.Brightness = 1.8
	local core = layer("Core", BLOCK)
	core.Lifetime = NumberRange.new(0.06)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 1.1, 1, 0.4 })
	core.Color = ramp(WHITE, Violet.Pale)
	core.LightEmission = 1
	core.Brightness = 1.8
	core.ZOffset = 0.4
end)
-- The spiral round the body.
local swirl = newPool(4, function(layer)
	local motes = layer("Motes", BLOCK)
	motes.SpreadAngle = Vector2.new(6, 6)
	motes.Lifetime = NumberRange.new(0.45, 0.8)
	motes.Speed = NumberRange.new(15, 21)
	motes.Drag = 5
	motes.Acceleration = Vector3.new(0, -9, 0)
	motes.Size = numbers({ 0, 0.3, 0.6, 0.26, 1, 0 })
	motes.Color = ramp(Ice.Pale, Ice.Hue, Violet.Hue, Violet.Deep)
	motes.LightEmission = 0.4
end)

-- Where a piece sits: the limb, a point on what is worn there (in the limb's frame, the front is -Z), the way it stands
-- out, how tall, how wide for that, and which of the crystal's prisms it is a small copy of. In little stands of a tall
-- one and what grew at its foot, none on the front of the head.
local HEAD, TORSO, RIGHT, LEFT, BOOT, LEG = "Head", "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg"
local v = Vector3.new
local SPOTS = {
	{ HEAD, v(0.42, 0.56, 0.2), v(0.75, 1, 0.3), 1, 1.35, "Stub" },
	{ HEAD, v(0.7, 0.3, 0.32), v(1, 0.5, 0.35), 0.62, 1.3, "Shard" },
	{ HEAD, v(-0.42, 0.42, 0.6), v(-0.6, 0.7, 1), 0.85, 1.35, "Shard" },
	{ RIGHT, v(0.1, 1.05, 0.05), v(0.25, 1, 0.2), 1.15, 1.25, "Shard" },
	{ RIGHT, v(0.5, 0.92, -0.12), v(0.9, 0.9, -0.25), 0.85, 1.35, "Stub" },
	{ RIGHT, v(0.5, -0.35, 0.2), v(1, 0.65, 0.4), 0.8, 1.35, "Stub" },
	{ LEFT, v(-0.3, 1.02, 0.1), v(-0.5, 1, 0.1), 1.05, 1.35, "Stub" },
	{ LEFT, v(-0.55, 0.7, -0.3), v(-1, 0.7, -0.6), 0.75, 1.3, "Shard" },
	{ LEFT, v(-0.5, -0.45, 0.1), v(-1, 0.55, 0.2), 0.75, 1.35, "Stub" },
	{ TORSO, v(-0.5, 0.8, 1.1), v(-0.45, 0.8, 1), 1.25, 1.2, "Shard" },
	{ TORSO, v(0.42, 0.15, 1.15), v(0.4, 0.5, 1), 0.95, 1.35, "Stub" },
	{ TORSO, v(0.75, -0.55, -0.55), v(0.7, 0.5, -1), 0.65, 1.35, "Stub" },
	{ BOOT, v(0.6, -0.5, -0.1), v(1, 0.8, -0.3), 0.85, 1.35, "Stub" },
	{ LEG, v(-0.55, 0.1, 0.3), v(-0.9, 0.8, 0.6), 0.7, 1.35, "Stub" },
} :: { { any } }

local function prismOf(name: string): BasePart?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = models and models:FindFirstChild("Events")
	local crystal = events and events:FindFirstChild("MeteorCrystal")
	local violet = crystal and crystal:FindFirstChild("violet")
	local prism = violet and violet:FindFirstChild(name)
	return if prism and prism:IsA("BasePart") then prism else nil
end

-- A loose piece of their crystal, `scale` of its size, for a scene that moves it (its CFrame alone); nil without the
-- model.
function Kit.Prism(name: string, scale: number): BasePart?
	local prism = prismOf(name)
	if not prism then return nil end
	local piece = prism:Clone()
	piece.Size *= scale
	piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true, false, false, false
	piece.CFrame = CFrame.new(0, -600, 0)
	return piece
end

-- Bits of their crystal knocked off at `at`, the way `way` goes.
function Kit.Chips(stage: any, at: Vector3, way: Vector3, size: number)
	run(stage, ONCE)
	throw(glitter, stage.Origin * at, stage.Origin:VectorToWorldSpace(way), {
		Motes = math.ceil(5 * size),
		Chips = math.ceil(8 * size),
		Drops = math.ceil(3 * size),
		Core = 1,
	})
end

-- On actor `name` from second `from`. Shed(share, strength): that share of what is left is shaken off (over 0.5 it cracks
-- with a glint and streaks, under it only drops). Clear(): whatever is left drops off by itself; safe right after a Shed.
function Kit.Crust(stage: any, name: string, from: number)
	local floorY = stage.Origin.Position.Y
	local actor = stage.Actors[name]
	local crust = { Shed = function(_share: number, _strength: number?) end, Clear = function() end }
	-- Called from a Setup, or before its trooper is made: it goes on when it is due.
	local rng = Random.new(97 + #name)
	local stuck: { any }, loose: { any }, leaving: { any } = {}, {}, {}
	local isClearing = false
	local torso: BasePart? = nil
	local lastYaw, turning = nil, 1

	local function put()
		local model = actor.Model
		torso = model:FindFirstChild("Torso")
		for _, spot in SPOTS do
			local limb = model:FindFirstChild(spot[1])
			local prism = prismOf(spot[6])
			if not limb or not prism then continue end
			local tall = spot[4] * rng:NextNumber(0.85, 1.15)
			local wide = spot[5] * rng:NextNumber(0.9, 1.15)
			local piece = prism:Clone()
			piece.Name = "Crust"
			piece.Size = prism.Size * (tall / prism.Size.Y) * Vector3.new(wide, 1, wide)
			piece.Anchored, piece.Massless, piece.CanCollide, piece.CanQuery, piece.CanTouch, piece.CastShadow =
				false, true, false, false, false, false
			local way = (spot[3] + rng:NextUnitVector() * 0.16).Unit
			local stand = CFrame.lookAt(Vector3.zero, way)
				* CFrame.Angles(-math.pi / 2, 0, 0)
				* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
			-- A quarter of it under the surface: it grew there.
			local at = CFrame.new(spot[2] + way * tall * 0.26) * stand
			piece.CFrame = limb.CFrame * at
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = limb, piece, at
			weld.Parent = piece
			piece.Parent = stage.Folder
			table.insert(stuck, {
				Part = piece,
				Weld = weld,
				Size = piece.Size,
				Was = piece.Position,
				Velocity = Vector3.zero,
				Height = piece.Position.Y,
			})
		end
	end

	local function crack(item, strength: number)
		local part = item.Part
		local at = part.Position
		local axis = if torso then torso.Position else at
		local out = (at - axis) * FLAT
		out = if out.Magnitude > 0.2 then out.Unit else (random:NextUnitVector() * FLAT).Unit
		local round = UP:Cross(out) * turning
		local carried = item.Velocity
		if carried.Magnitude > Tune.CARRY then carried = carried.Unit * Tune.CARRY end
		local velocity = (out * range(Tune.OUT) + round * Tune.ROUND + UP * range(Tune.LIFT)) * (0.55 + 0.45 * strength)
			+ carried * 0.6
		item.Weld:Destroy()
		part.Anchored = true
		item.Position, item.Fly, item.Turn = at, velocity, part.CFrame.Rotation
		item.Axis, item.Spin, item.Hit, item.Age = random:NextUnitVector(), range(Tune.SPIN), nil, 0
		table.insert(loose, item)
		throw(glitter, at, out + round * 0.5 + UP * 0.35, {
			Motes = if strength > 0.5 then 4 else 2,
			Chips = if strength > 0.5 then 2 else 1,
			Drops = if strength > 0.5 then 2 else 0,
			Core = if strength > 0.5 and item.Size.Y > 0.75 then 1 else 0,
		})
	end

	local function step(t: number, dt: number): boolean
		if isClearing and #stuck == 0 and #loose == 0 then return true end
		if t < from then return isClearing end
		if not torso then
			actor = actor or stage.Actors[name]
			if not actor then return false end
			put()
		end
		if torso and dt > 0 then
			local look = torso.CFrame.LookVector
			local yaw = math.atan2(-look.X, -look.Z)
			if lastYaw then
				local turned = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
				if math.abs(turned) > 0.4 * dt then turning = math.sign(turned) end
			end
			lastYaw = yaw
			for _, item in stuck do
				local now = item.Part.Position
				item.Velocity = (now - item.Was) / dt
				item.Was = now
			end
		end
		for i = #leaving, 1, -1 do
			local item = leaving[i]
			if t < item.Leaves then continue end
			table.remove(leaving, i)
			table.remove(stuck, table.find(stuck, item))
			crack(item, item.Strength)
		end
		for i = #loose, 1, -1 do
			local item = loose[i]
			item.Fly -= UP * Tune.GRAVITY * dt
			item.Position += item.Fly * dt
			item.Turn = CFrame.fromAxisAngle(item.Axis, item.Spin * dt) * item.Turn
			local half = item.Size.X * 0.5
			if item.Position.Y < floorY + half and item.Fly.Y < 0 then
				item.Position = Vector3.new(item.Position.X, floorY + half, item.Position.Z)
				item.Fly = Vector3.new(
					item.Fly.X * Tune.FRICTION,
					-item.Fly.Y * (if item.Hit then 0 else Tune.BOUNCE),
					item.Fly.Z * Tune.FRICTION
				)
				item.Spin *= 0.55
				item.Hit = item.Hit or t
			end
			local part = item.Part
			if item.Hit then
				local left = 1 - (t - item.Hit) / Tune.SHRINK
				if left <= 0.03 then
					part:Destroy()
					table.remove(loose, i)
					continue
				end
				part.Size = item.Size * math.min(left * 1.5, 1)
			end
			part.CFrame = CFrame.new(item.Position) * item.Turn
		end
		return false
	end
	run(stage, step)

	-- `share` of what is not already on its way off leaves over `over` seconds; how many did.
	local function drop(share: number, power: number, over: number): number
		-- What is not already on its way off, the highest first.
		local left = {}
		for _, item in stuck do
			if not table.find(leaving, item) then table.insert(left, item) end
		end
		if #left == 0 then return 0 end
		local count = math.clamp(math.round(#left * share), if share > 0 then 1 else 0, #left)
		for _, item in left do
			item.Rank = item.Part.Position.Y + random:NextNumber(-1.6, 1.6)
		end
		table.sort(left, function(a, b)
			return a.Rank > b.Rank
		end)
		for i = 1, count do
			left[i].Leaves, left[i].Strength = stage.Clock + (i - 1) / math.max(count - 1, 1) * over, power
			table.insert(leaving, left[i])
		end
		return count
	end
	function crust.Shed(share: number, strength: number?)
		local power = strength or 1
		if drop(share, power, Tune.SHED_OVER) == 0 then return end
		-- The spiral, down the body as it opens.
		local began, angle, way = stage.Clock, random:NextNumber(0, 2 * math.pi), turning
		local owed = 0
		run(stage, function(t: number, dt: number): boolean
			local u = (t - began) / Tune.SWIRL_SECONDS
			if u >= 1 or not torso then return true end
			owed += dt * (40 + 60 * share) * power
			local many = math.min(math.floor(owed), 6)
			owed -= many
			if many < 1 then return false end
			for arm = 0, 1 do
				local a = angle + way * (u * Tune.SWIRL_TURNS + arm * 0.5) * 2 * math.pi
				local out = Vector3.new(math.cos(a), 0, -math.sin(a))
				-- None where it would be born between the lens and the body: it never covers a face.
				if out:Dot(((stage.Lens() - torso.Position) * FLAT).Unit) > 0.55 then continue end
				local at = torso.Position + UP * (1.6 - 3.1 * u) + out * Tune.SWIRL_OUT
				throw(swirl, at, out + UP:Cross(out) * way * 1.1 + UP * 0.25, { Motes = math.ceil(many / 2) })
			end
			return false
		end)
	end
	-- The last of it drops off by itself; what is in the air finishes its fall. Nothing is ever taken away in sight.
	function crust.Clear()
		if #stuck > 0 then drop(1, 0.35, 0.3) end
		isClearing = true
	end
	return crust
end

-- ============================== Sand off a boot

local skid = newPool(8, function(layer)
	local dust = layer("Dust", PUFF)
	dust.SpreadAngle = Vector2.new(24, 24)
	dust.Lifetime = NumberRange.new(0.34, 0.55)
	dust.Speed = NumberRange.new(6, 17)
	dust.Drag = 6
	dust.Acceleration = Vector3.new(0, 2.5, 0)
	dust.Size = numbers({ 0, 0.35, 0.3, 0.8, 1, 1.35 })
	dust.Transparency = numbers({ 0, 0.38, 0.45, 0.55, 1, 1 })
	dust.Color = ramp(Sand.Lit, Sand.Pale)
	local grains = layer("Grains", BLOCK)
	grains.SpreadAngle = Vector2.new(20, 20)
	grains.Lifetime = NumberRange.new(0.28, 0.5)
	grains.Speed = NumberRange.new(9, 24)
	grains.Drag = 1.6
	grains.Acceleration = Vector3.new(0, -48, 0)
	grains.Size = numbers({ 0, 0.5, 0.7, 0.4, 1, 0 })
	grains.Color = ramp(Sand.Pale, Sand.Hue, Sand.Deep)
	grains.LightEmission = 0
	local shade = layer("Shade", BLOCK)
	shade.SpreadAngle = Vector2.new(26, 26)
	shade.Lifetime = NumberRange.new(0.25, 0.46)
	shade.Speed = NumberRange.new(7, 18)
	shade.Drag = 1.6
	shade.Acceleration = Vector3.new(0, -48, 0)
	shade.Size = numbers({ 0, 0.36, 0.7, 0.28, 1, 0 })
	shade.Color = ramp(Sand.Deep, Sand.Dark)
	shade.LightEmission = 0
end)

-- Forward in two banks either side of the boot, so they are seen past it; with no way to go (a landing), low out of it
-- on four sides.
function Kit.Skid(stage: any, at: Vector3, way: Vector3, size: number)
	run(stage, ONCE)
	at, way = stage.Origin * at, stage.Origin:VectorToWorldSpace(way)
	local flat = way * FLAT
	local banks = if flat.Magnitude > 0.05
		then { 0.5, -0.5 }
		elseif size < 0.5 then { 0.8, 3.94 }
		else { 0.8, 2.37, 3.94, 5.5 }
	local ahead = if flat.Magnitude > 0.05 then flat.Unit else Vector3.xAxis
	local share = size * 2 / #banks
	for _, turn in banks do
		local out = CFrame.Angles(0, turn, 0) * ahead
		throw(
			skid,
			at + UP * 0.2 + out * (if flat.Magnitude > 0.05 then 0.45 else 0.2),
			out + UP * 0.36,
			{ Dust = math.ceil(4 * share), Grains = math.round(6 * share), Shade = math.round(4 * share) }
		)
	end
end

-- ============================== Two bodies meeting

local clap = newPool(4, function(layer)
	local dust = layer("Dust", PUFF)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Lifetime = NumberRange.new(0.28, 0.48)
	dust.Speed = NumberRange.new(3, 8)
	dust.Drag = 5
	dust.Acceleration = Vector3.new(0, 1.2, 0)
	dust.Size = numbers({ 0, 0.4, 0.3, 0.95, 1, 1.5 })
	dust.Transparency = numbers({ 0, 0.4, 0.4, 0.6, 1, 1 })
	dust.Color = ramp(Cloth.Pale, Cloth.Hue)
	local bits = layer("Bits", BLOCK)
	bits.SpreadAngle = Vector2.new(180, 180)
	bits.Lifetime = NumberRange.new(0.3, 0.55)
	bits.Speed = NumberRange.new(9, 19)
	bits.Drag = 3
	bits.Acceleration = Vector3.new(0, -30, 0)
	bits.Size = numbers({ 0, 0.36, 0.7, 0.28, 1, 0 })
	bits.Color = ramp(Cloth.Pale, Cloth.Hue, Cloth.Deep)
	bits.LightEmission = 0
end)

-- 0.4 a pat, 0.8 a hand or a shoulder, 1.4 a body running into another.
function Kit.Clap(stage: any, at: Vector3, size: number)
	run(stage, ONCE)
	throw(clap, stage.Origin * at, UP, { Dust = math.ceil(3 * size), Bits = math.round(8 * size) })
end

-- ============================== The dap

-- Two palms meeting at a run (the user, 2026-12-24: "a big effect like the 'dap up' mod of minecraft"). What that mod's
-- best one is made of: the sound and the light go for a breath, two DRAWN frames (black ink on white, then the other
-- way round), then a white shell that opens and is gone in a quarter of a second, and a carpet of sparks that runs out
-- over the floor and hangs there. Ours in squares, and in the two colours of whoever did it. The view is only touched
-- for somebody within NEAR studs of it, for two frames and a push: nobody's camera is taken.
local DAP = table.freeze({
	NEAR = 60,
	Ink = 0.05,
	Light = 2,
	Range = 46,
	Fall = 0.42,
	Carpet = 30,
	Push = -7,
	PushSeconds = 0.32,
	-- The light of the grip after it, of the slap's.
	Grip = 0.35,
})
local dapTrail = newPool(12, function(layer)
	local core = layer("Core", BLOCK)
	core.SpreadAngle = Vector2.new(180, 180)
	core.Lifetime = NumberRange.new(0.16, 0.34)
	core.Speed = NumberRange.new(0.3, 2.6)
	core.Drag = 3
	core.Size = numbers({ 0, 0.8, 0.35, 0.6, 1, 0 })
	core.LightEmission, core.Brightness, core.ZOffset = 0.2, 1.15, 0.4
	local glow = layer("Glow", SOFT)
	glow.Lifetime, glow.Speed = NumberRange.new(0.12), NumberRange.new(0)
	glow.Size = numbers({ 0, 1.7, 1, 0.8 })
	glow.Transparency = numbers({ 0, 0.74, 1, 1 })
	glow.LightEmission = 1
end)
local dapSparks = newPool(30, function(layer)
	-- Out over the floor, fast, dragged to a stop, and there they hang and go out one by one.
	local carpet = layer("Carpet", BLOCK)
	carpet.SpreadAngle = Vector2.new(9, 7)
	carpet.Lifetime = NumberRange.new(0.75, 1.5)
	carpet.Speed = NumberRange.new(34, 98)
	carpet.Drag = 5.2
	carpet.Acceleration = Vector3.new(0, 1.1, 0)
	carpet.Size = numbers({ 0, 1.25, 0.12, 0.85, 0.7, 0.62, 1, 0 })
	carpet.LightEmission, carpet.Brightness = 0.5, 1.7
	-- Up and out, and down again.
	local spray = layer("Spray", BLOCK)
	spray.SpreadAngle = Vector2.new(24, 24)
	spray.Lifetime = NumberRange.new(0.5, 1.05)
	spray.Speed = NumberRange.new(26, 62)
	spray.Drag = 2.2
	spray.Acceleration = Vector3.new(0, -58, 0)
	spray.Size = numbers({ 0, 1.0, 0.6, 0.6, 1, 0 })
	spray.LightEmission, spray.Brightness = 0.4, 1.5
	local wall = layer("Wall", PUFF)
	wall.SpreadAngle = Vector2.new(12, 9)
	wall.Lifetime = NumberRange.new(0.6, 1.05)
	wall.Speed = NumberRange.new(34, 52)
	wall.Drag = 4.2
	wall.Acceleration = Vector3.new(0, 2, 0)
	wall.Size = numbers({ 0, 0.9, 0.25, 2.5, 1, 4 })
	wall.Transparency = numbers({ 0, 0.35, 0.4, 0.55, 1, 1 })
	wall.Color = ramp(Sand.Lit, Sand.Pale)
end)

-- A hand on its way: what it leaves in the air, once a frame. `share` 0 to 1 as it winds up to it.
function Kit.DapTrail(stage: any, at: Vector3, color: Color3, share: number)
	run(stage, ONCE)
	at = stage.Origin * at
	local copy = take(dapTrail, at, UP)
	copy.Layers.Core.Color = ramp(WHITE:Lerp(color, 0.35), color, color:Lerp(Color3.new(), 0.25))
	copy.Layers.Glow.Color = ramp(color, color)
	fxBudget.Emit(copy.Layers.Core, 1 + math.floor(share * 2.6), at)
	if share > 0.35 then fxBudget.Emit(copy.Layers.Glow, 1, at) end
end

-- The emote's own burst in Kane's and Doc's colours.
local DAP_BURST: { dapRays.TRing } = {
	dapRays.PLAIN[1],
	dapRays.PLAIN[2],
	{ Color = "Deep", Other = "Mint", Count = 14, Long = 8.8, Second = 0.72, Back = 1.7, Hold = 0.18, Delay = 0.02 },
}
-- The light its burst stands in (the burst itself is painted spikes, the emote's own: GlobalClient/Utils/dapRays).
local dapBlast = newPool(3, function(layer)
	local glow = layer("Glow", SOFT)
	glow.Lifetime, glow.Speed, glow.LightEmission, glow.ZOffset = NumberRange.new(0.34), NumberRange.new(0), 1, -2
	glow.Size = numbers({ 0, 20, 0.25, 15, 1, 6 })
	glow.Transparency = numbers({ 0, 0.4, 0.4, 0.7, 1, 1 })
	glow.Color = ramp(WHITE, rgb(255, 226, 170))
end)

-- Its copies made ahead, from well before the palms meet.
function Kit.WarmDap(stage: any)
	fill(stage, { dapTrail, dapBlast, dapSparks })
	dapRays.Warm(DAP_BURST)
end

-- `One` and `Other`: the colours of the two, `Way` the way the first came; and the gold in its spray.
type TDap = { At: Vector3, Way: Vector3, One: Color3, Other: Color3, Gold: Color3 }

local function dapOf(stage: any, at: Vector3, way: Vector3, one: Color3, other: Color3, gold: Color3): TDap
	return { At = stage.Origin * at, Way = stage.Origin:VectorToWorldSpace(way), One = one, Other = other, Gold = gold }
end

-- A lamp at the palms, `reach` studs round.
local function dapLamp(at: Vector3, reach: number): (PointLight, Attachment)
	local host = Instance.new("Attachment")
	host.WorldPosition, host.Parent = at, Workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 240, 214), reach, 0, false
	light.Parent = host
	return light, host
end
-- Its light `after` seconds past the blast.
local function dapGlow(after: number): number
	return if after < 0 then 0 else DAP.Light * math.max(1 - after / DAP.Fall, 0) ^ 1.5
end

-- The view as it is slapped: everything ink on paper, then paper on ink, then the light of it falling.
local function gradeDap(view: ColorCorrectionEffect, age: number)
	if age < DAP.Ink then
		view.Contrast, view.Saturation, view.Brightness = 4, -1, 0.62
	elseif age < DAP.Ink * 2 then
		view.Contrast, view.Saturation, view.Brightness = -4, -1, 0.1
	else
		view.Contrast, view.Saturation, view.Brightness = 0, 0, 0.5 * math.exp(-13 * (age - DAP.Ink * 2))
	end
end

-- Each half in the colour of the one who came from there, every third gold.
local function dapColor(dap: TDap, index: number, out: Vector3, gold: Color3): Color3
	return if index % 3 == 0 then gold elseif out:Dot(dap.Way) < 0 then dap.One else dap.Other
end

local function throwCarpet(dap: TDap, floor: number)
	local at = dap.At
	local turn = math.atan2(dap.Way.Z, dap.Way.X)
	for k = 1, DAP.Carpet do
		local a = turn + (k - 0.5) / DAP.Carpet * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local color = dapColor(dap, k, out, Gold.Pale)
		local copy = take(dapSparks, Vector3.new(at.X, floor + 0.55, at.Z) + out * 1.6, out + UP * 0.02)
		copy.Layers.Carpet.Color = ramp(WHITE, WHITE:Lerp(color, 0.7), color)
		fxBudget.Emit(copy.Layers.Carpet, 6, at)
		fxBudget.Emit(copy.Layers.Wall, 2, at)
	end
end

-- Sparks out of the palms `ways` ways, `count` each, between `low` and `high` up.
local function throwSpray(dap: TDap, ways: number, count: number, low: number, high: number)
	for k = 1, ways do
		local a = k / ways * 2 * math.pi
		local out = Vector3.new(math.cos(a), random:NextNumber(low, high), math.sin(a))
		local color = dapColor(dap, k, out, dap.Gold)
		local copy = take(dapSparks, dap.At, out)
		copy.Layers.Spray.Color = ramp(WHITE, color, color:Lerp(Color3.new(), 0.3))
		fxBudget.Emit(copy.Layers.Spray, count, dap.At)
	end
end

local function blowDap(stage: any, dap: TDap, floor: number)
	local at = dap.At
	dapRays.EndInk()
	dapRays.Burst(at, DAP_BURST, 1, dap.Way)
	throw(dapBlast, at, UP, { Glow = 1 })
	stage.Punch(DAP.Push, DAP.PushSeconds)
	stage.Shake(3.2, 0.55, at)
	throwCarpet(dap, floor)
end

-- The slap. `at` the palms, `floor` its height; `one` and `other` their colours, `way` the way `one` came.
function Kit.Dap(stage: any, at: Vector3, floor: number, way: Vector3, one: Color3, other: Color3)
	local dap = dapOf(stage, at, way, one, other, Gold.Hue)
	floor += stage.Origin.Position.Y
	local light, host = dapLamp(dap.At, DAP.Range)
	local view: ColorCorrectionEffect? = nil
	if (stage.Lens() - dap.At).Magnitude < DAP.NEAR then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name, made.Parent = "BravoDap", Lighting
		view = made
	end
	local began, drawn, isBlown, isSprayed = stage.Clock, 0, false, false
	run(stage, function(t: number): boolean
		local age = t - began
		-- The drawn frames, the second held on until the blast.
		local frame = if age < DAP.Ink then 1 else 2
		if drawn < frame and not isBlown and view then
			drawn = frame
			dapRays.Ink(dap.At, math.max((stage.Lens() - dap.At).Magnitude / 15, 0.8), frame == 1)
		end
		dapRays.Step(3)
		if view then gradeDap(view, age) end

		local after = age - DAP.Ink * 2
		if after >= 0 and not isBlown then
			isBlown = true
			blowDap(stage, dap, floor)
		elseif isBlown and not isSprayed then
			-- A frame later, off the same copies (an emitter is moved and fired once a frame).
			isSprayed = true
			throwSpray(dap, 14, 4, 0.5, 1.5)
		end
		light.Brightness = dapGlow(after)
		if after < 0.6 then return false end
		host:Destroy()
		if view then view:Destroy() end
		return true
	end)
end

-- The hands locking after it: no ink, no carpet.
function Kit.DapGrip(stage: any, at: Vector3, way: Vector3, one: Color3, other: Color3)
	local dap = dapOf(stage, at, way, one, other, Gold.Pale)
	local light, host = dapLamp(dap.At, DAP.Range / 2)
	dapRays.Burst(dap.At, dapRays.WINK, 1)
	throwSpray(dap, 10, 2, -0.3, 0.9)
	stage.Shake(0.9, 0.25, dap.At)
	local began = stage.Clock
	run(stage, function(t: number): boolean
		local after = t - began
		dapRays.Step(3)
		light.Brightness = DAP.Grip * dapGlow(after)
		if after < 0.6 then return false end
		host:Destroy()
		return true
	end)
end

-- ============================== The ring lifted and set down

local trickle = newPool(4, function(layer)
	local grains = layer("Grains", BLOCK)
	grains.SpreadAngle = Vector2.new(9, 9)
	grains.Lifetime = NumberRange.new(0.35, 0.6)
	grains.Speed = NumberRange.new(0.2, 2)
	grains.Acceleration = Vector3.new(0, -20, 0)
	grains.Size = numbers({ 0, 0.38, 0.8, 0.3, 1, 0 })
	grains.Color = ramp(Sand.Pale, Sand.Hue, Sand.Deep)
	grains.LightEmission = 0
	local veil = layer("Veil", PUFF)
	veil.SpreadAngle = Vector2.new(20, 20)
	veil.Lifetime = NumberRange.new(0.4, 0.65)
	veil.Speed = NumberRange.new(1, 3)
	veil.Acceleration = Vector3.new(0, -9, 0)
	veil.Size = numbers({ 0, 0.3, 1, 1 })
	veil.Transparency = numbers({ 0, 0.55, 0.5, 0.72, 1, 1 })
	veil.Color = ramp(Sand.Pale, Sand.Hue)
end)
local roll = newPool(14, function(layer)
	local dust = layer("Dust", PUFF)
	dust.SpreadAngle = Vector2.new(16, 12)
	dust.Lifetime = NumberRange.new(0.55, 0.95)
	dust.Speed = NumberRange.new(13, 21)
	dust.Drag = 5
	dust.Acceleration = Vector3.new(0, 1.6, 0)
	dust.Size = numbers({ 0, 0.5, 0.25, 1.25, 1, 2.1 })
	dust.Transparency = numbers({ 0, 0.45, 0.4, 0.62, 1, 1 })
	dust.Color = ramp(Sand.Lit, Sand.Pale)
	local grains = layer("Grains", BLOCK)
	grains.SpreadAngle = Vector2.new(16, 16)
	grains.Lifetime = NumberRange.new(0.3, 0.55)
	grains.Speed = NumberRange.new(14, 26)
	grains.Drag = 2.5
	grains.Acceleration = Vector3.new(0, -42, 0)
	grains.Size = numbers({ 0, 0.46, 0.7, 0.36, 1, 0 })
	grains.Color = ramp(Sand.Hue, Sand.Deep, Sand.Dark)
	grains.LightEmission = 0
end)

-- Every boot standing (or hanging) within `reach` of `at`, or a ring of eight places when nobody is there.
local function bootsOf(stage: any, at: Vector3, reach: number): { () -> Vector3 }
	local boots = {}
	for _, actor in stage.Actors do
		if not actor.Shown then continue end
		if ((stage.Origin * actor.Body.Frame.Position - at) * FLAT).Magnitude > reach then continue end
		for part = 5, 6 do
			table.insert(boots, function()
				return stage.Origin * Acts.Commander.PartNow(actor.Body, part) * Vector3.new(0, -1, 0)
			end)
		end
	end
	if #boots == 0 then
		for i = 1, 8 do
			local a = i / 8 * 2 * math.pi
			local place = at + Vector3.new(math.cos(a), 0, math.sin(a)) * reach * 0.75 + UP
			table.insert(boots, function()
				return place
			end)
		end
	end
	return boots
end

-- Its copies made ahead, from well before anybody is lifted.
function Kit.WarmRing(stage: any)
	fill(stage, { trickle, roll })
end

-- "Up" as the ring leaves the ground (0.75 s of sand off everybody's boots, wherever they are), "Down" as it lands.
function Kit.Squeeze(stage: any, at: Vector3, radius: number, way: ("Up" | "Down")?)
	local began = stage.Clock
	at = stage.Origin * at
	if way == "Up" then
		local boots = bootsOf(stage, at, radius + 2.5)
		local turn = random:NextInteger(1, #boots)
		local owed = 0
		run(stage, function(t: number, dt: number): boolean
			local u = (t - began) / 0.75
			if u >= 1 then return true end
			-- Little as they leave the ground, most as they hang.
			owed = math.min(owed + dt * 130 * math.sin(math.pi * math.min(0.2 + u, 1)), 4)
			while owed >= 1 do
				owed -= 1
				turn = (turn + 6) % #boots + 1
				local boot = boots[turn]()
				local out = (boot - at) * FLAT
				-- Off the outer edge of the sole, where it is seen.
				if out.Magnitude > 0.1 then
					boot += out.Unit * random:NextNumber(0.1, 0.6)
				end
				boot += Vector3.new(random:NextNumber(-0.45, 0.45), 0.05, random:NextNumber(-0.45, 0.45))
				throw(trickle, boot, -UP, { Grains = 2, Veil = if u < 0.4 and random:NextNumber() < 0.4 then 1 else 0 })
			end
			return false
		end)
		return
	end
	-- Set down: round the ring in a few frames, each puff its own way out along the floor.
	local start = random:NextNumber(0, 2 * math.pi)
	local done, places = 0, 14
	run(stage, function(): boolean
		for _ = 1, 7 do
			local a = start + (done * 5 % places) / places * 2 * math.pi
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			throw(
				roll,
				Vector3.new(at.X, at.Y + 0.35, at.Z) + out * radius * 0.9,
				out + UP * 0.1,
				{ Dust = 3, Grains = 2 }
			)
			done += 1
		end
		return done >= places
	end)
end

-- ============================== GOOBER's camera

local flash = newPool(1, function(layer)
	local core = layer("Core", BLOCK)
	core.Lifetime = NumberRange.new(0.05)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 5.5, 1, 4 })
	core.Color = ramp(WHITE, WHITE)
	core.LightEmission = 1
	core.Brightness = 3
	core.ZOffset = 1.5
	local glow = layer("Glow", SOFT)
	glow.Lifetime = NumberRange.new(0.3)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 12, 0.3, 6, 1, 2 })
	glow.Transparency = numbers({ 0, 0.1, 0.35, 0.4, 1, 1 })
	glow.Color = ramp(WHITE, rgb(255, 244, 220))
	glow.LightEmission = 1
	glow.ZOffset = 1
end, true)
local FLASH = table.freeze({
	Light = 0.8,
	Range = 34,
	Fall = 0.15,
	View = 0.22,
	ViewFall = 14,
	AtLens = 5,
	LensView = 0.8,
	LensFall = 11,
})

-- `from` at the lens itself: the view goes white and falls; elsewhere, a lamp of light there too.
function Kit.Flash(stage: any, from: Vector3)
	from = stage.Origin * from
	-- The picture taken by the lens we look through: the white is the view's, there is no lamp to see.
	local isLens = (stage.Lens() - from).Magnitude < FLASH.AtLens
	local most, fall = if isLens then FLASH.LensView else FLASH.View, if isLens then FLASH.LensFall else FLASH.ViewFall
	if not isLens then throw(flash, from, UP, { Core = 1, Glow = 1 }) end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 250, 238), FLASH.Range, FLASH.Light, false
	local host = Instance.new("Attachment")
	host.WorldPosition = from
	host.Parent = Workspace.Terrain
	light.Parent = host
	local view = Instance.new("ColorCorrectionEffect")
	view.Name, view.Brightness = "BravoFlash", most
	view.Parent = Lighting
	-- On the real clock: the scene may stand still from this very frame on (the photo).
	local began, frames = os.clock(), 0
	run(stage, function(): boolean
		local age = os.clock() - began
		frames += 1
		-- Whole for its first two frames, then falling.
		light.Brightness = if frames <= 2 then FLASH.Light else FLASH.Light * math.max(1 - age / FLASH.Fall, 0)
		view.Brightness = if frames <= 2 then most else most * math.exp(-fall * age)
		if age < 0.5 then return false end
		host:Destroy()
		view:Destroy()
		return true
	end)
end

-- ============================== The hug's own light

local WARM = table.freeze({ Light = 0.32, In = 0.7, Out = 1.2, Rate = 12, Steps = 32 })
local motes = newPool(3, function(layer)
	local hang = layer("Hang", BLOCK)
	hang.SpreadAngle = Vector2.new(180, 180)
	hang.Lifetime = NumberRange.new(1.8, 3)
	hang.Speed = NumberRange.new(0.2, 0.9)
	hang.Acceleration = Vector3.new(0.12, 0.18, 0)
	hang.Size = numbers({ 0, 0, 0.2, 0.2, 0.8, 0.18, 1, 0 })
	hang.Color = ramp(Violet.Hue, Gold.Hue, Gold.Hue, Gold.Deep)
	hang.LightEmission = 0.4
	hang.ZOffset = -0.5
end)

-- `at` the ring's middle on the floor; `seconds` with its ease in (0.7) and out (1.2).
function Kit.Warm(stage: any, at: Vector3, radius: number, seconds: number)
	at = stage.Origin * at
	local host = Instance.new("Attachment")
	host.WorldPosition = Vector3.new(at.X, at.Y + 3.6, at.Z)
	host.Parent = Workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows =
		rgb(255, 166, 90), math.max(radius * 2.4 + 6, 12), 0, false
	light.Parent = host
	local began, shown, owed = stage.Clock, 0, 0
	run(stage, function(t: number, dt: number): boolean
		local age = t - began
		if age >= seconds then
			host:Destroy()
			return true
		end
		local share = math.min(age / WARM.In, (seconds - age) / WARM.Out, 1)
		share = share * share * (3 - 2 * share)
		local step = math.round(share * WARM.Steps)
		if step ~= shown then
			shown = step
			light.Brightness = WARM.Light * step / WARM.Steps
		end
		if age > seconds - 2 then return false end
		owed += dt * WARM.Rate * fxBudget.Share()
		while owed >= 1 do
			owed -= 1
			local a = random:NextNumber(0, 2 * math.pi)
			local out = Vector3.new(math.cos(a), 0, math.sin(a)) * radius * random:NextNumber(1.35, 2.6)
			local place = Vector3.new(at.X, at.Y + random:NextNumber(0.6, 7.5), at.Z) + out
			-- None at the lens (a ball of light on the picture), nor between it and the ring: never over a face.
			local eye = stage.Lens()
			local lens = eye - place
			local isBefore = ((eye - at) * FLAT).Magnitude > radius and out.Unit:Dot(((eye - at) * FLAT).Unit) > 0.25
			if lens.Magnitude > 7 and not isBefore then throw(motes, place, UP, { Hang = 1 }) end
		end
		return false
	end)
end

return Kit
