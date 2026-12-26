-- The wave Turtle Surf rides: a sheet of sea laid under it and left behind, the bow's two waves turning over beside its nose, a fan of spray
-- off the edge that digs in, a crown thrown up all round where it lands, and a pinwheel of the same tongues as it spins. The waves are meshes
-- that go on under the floor: how high one stands is how far it is drawn up out of it.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local water = {}

-- The bow wave's bones: how tall it is over each, in studs (TurtleWave.py's LINE).
local TALL = { 2 / 8, 5.5 / 8, 8 / 8, 8.8 / 8, 7.4 / 8, 3.2 / 8 }
-- How far a tongue's foot is from the middle.
local RADIUS = 2.35
-- Each tongue's own share of the height, its own haste.
local SHARES = { 1, 0.74, 0.93, 0.68, 0.97, 0.78, 0.88, 0.7 }
local STEP = 1 / 120

local Tune = {
	-- The sheet: half its width, how far ahead of the middle it is laid.
	HALF = 2.05,
	AHEAD = 1.5,
	-- How much of the bow's wave stands at a full run, how much more on the outside of a turn.
	BOW = 0.95,
	OUTER = 0.75,
	CROWN_LONG = 0.62,
	PIN = 0.62,
}

function water.New(stage: any, scale: number): any
	local kit = stage.Fx and (stage.Fx:FindFirstChild("AnimalFx", true) or stage.Fx)
	if not kit then return nil end
	local holder = Instance.new("Part")
	holder.Name, holder.Anchored, holder.CanCollide, holder.CanQuery = "TurtleSea", true, false, false
	holder.Size, holder.Transparency = Vector3.one * 0.2, 1
	holder.Parent = stage.Folder
	local sea: any = {
		Holder = holder,
		Scale = scale,
		Points = {},
		Rates = {},
		IsLaid = false,
		Wide = 0,
		-- Each bow wave's height, as a share, and its speed.
		Bow = { 0, 0 },
		BowSpeed = { 0, 0 },
		Pin = 0,
		CrownAt = -9,

		SplashedAt = -9,
		Shown = {},
		Limbs = {},
	}
	local function point(name: string, template: string)
		local made = kit[template]:Clone()
		made.Name, made.Parent = name, holder
		made.Drops.Rate, made.Drops.Enabled = 0, true
		sea.Points[name], sea.Rates[name] = made, 0
	end
	point("BowL", "Bow")
	point("BowR", "Bow")
	point("Wake", "Wake")
	point("Carve", "Carve")
	sea.Splash = {}
	for index = 1, 6 do
		point(`Splash{index}`, "Splash")
		sea.Splash[index] = sea.Points[`Splash{index}`]
	end
	local sheet = kit.Sheet:Clone()
	sea.Left, sea.Right = Instance.new("Attachment"), Instance.new("Attachment")
	sea.Left.Parent, sea.Right.Parent = holder, holder
	sheet.Attachment0, sheet.Attachment1, sheet.Parent = sea.Left, sea.Right, holder
	sea.Sheet = sheet

	local model = stage.Extra("TurtleWave")
	local rig = if model then Rig.New(model, stage.ToldOf("TurtleWave"), stage.Body, scale) else nil
	if rig and model then
		model.Parent = stage.Folder
		sea.Rig = rig
		sea.Bones = { {}, {} }
		for side, name in { "Wave_L", "Wave_R" } do
			for index = 1, #TALL do
				sea.Bones[side][index] = `{name}.{index}`
			end
		end
		sea.Tongues, sea.Crown = {}, {}
		for index = 1, #SHARES do
			local name = `Crown_{index}`
			local joint = sea.Rig.Joints[name]
			sea.Tongues[index] = name
			sea.Crown[index] = {
				Turn = CFrame.Angles(0, math.rad(joint.Turn[2]), 0),
				-- From the tongue's own foot, on the ring.
				Middle = Vector3.new(joint.Mid[1], joint.Mid[2], joint.Mid[3] + RADIUS),
				Grown = Vector3.one,
			}
		end
		for name, part in sea.Rig.Parts do
			part.Transparency, part.CastShadow = 1, false
			sea.Shown[name] = false
		end
	end
	return sea
end

local function show(sea: any, name: string, isShown: boolean)
	if sea.Shown[name] == isShown then return end
	sea.Shown[name] = isShown
	sea.Rig.Parts[name].Transparency = if isShown then 0 else 1
end

-- A point of the sea: where, and which way its drops go.
local function put(sea: any, point: Attachment, at: Vector3, way: Vector3)
	local up = way.Unit
	local side = up:Cross(if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis).Unit
	point.WorldCFrame = CFrame.fromMatrix(at * sea.Scale, side, up)
end

-- Its rate in steps, so the emitter is written only when it changes.
local function pour(sea: any, name: string, rate: number)
	rate = math.round(rate / 4) * 4
	if sea.Rates[name] == rate then return end
	sea.Rates[name] = rate
	sea.Points[name].Drops.Rate = rate
end

-- A ring of drops thrown out of the floor round it; `lean`: how far out they fly.
local function burst(sea: any, centre: CFrame, radius: number, many: number, lean: number)
	for index, point in sea.Splash do
		local around = math.rad(60 * index + 30)
		local out = Vector3.new(math.sin(around), 0, math.cos(around))
		put(sea, point, centre * (out * radius), centre:VectorToWorldSpace(out * lean + Vector3.yAxis))
		fxBudget.Emit(point.Drops, many)
	end
end

-- The bow's waves: each bone up out of the floor by the wave's height there and a swell that runs back along it.
local function bow(sea: any, go: number, bank: number, dig: number, clock: number, dt: number)
	local rig = sea.Rig
	for side = 1, 2 do
		local sign = if side == 1 then 1 else -1
		-- `bank` is to its left: the wave on its right is the outer one then.
		local outer = math.max(0, -bank * sign)
		local inner = math.max(0, bank * sign)
		local want = go * (Tune.BOW * (0.75 + 0.25 * dig) + Tune.OUTER * outer - 0.35 * inner)
		local at, speed = sea.Bow[side], sea.BowSpeed[side]
		local left = dt
		while left > 1e-6 do
			local step = math.min(left, STEP)
			speed += (120 * (want - at) - 2 * 0.5 * 11 * speed) * step
			at += speed * step
			left -= step
		end
		at = math.clamp(at, -0.1, 1.75)
		sea.Bow[side], sea.BowSpeed[side] = at, speed
		show(sea, if side == 1 then "Wave_L" else "Wave_R", at > 0.03)
		for index, tall in TALL do
			-- Two swells of different lengths, so no lap of it is the last one's.
			local run = 0.13 * math.sin(clock * 12.5 - index * 1.25 + side) + 0.07 * math.sin(clock * 7.7 - index * 2.1)
			local up = (at + run * math.min(1, at * 2) - 1) * tall - 0.12 * (1 - math.min(1, at * 4))
			-- As it rises it throws its lip further out.
			local throw = math.rad(-4 - 9 * at + 60 * run) * sign
			Rig.Set(rig, sea.Bones[side][index], CFrame.new(0, up, 0) * CFrame.Angles(0, 0, -throw * 0.5))
		end
	end
end

-- The crown's tongues: up in a breath, falling back as water does; `pin` holds them half up, leant over the way it turns. Each grows out
-- of its own foot, so the ring they make is never broken.
local function crown(sea: any, stood: CFrame, clock: number, pin: number, way: number, holders: { [string]: CFrame })
	local since = clock - sea.CrownAt
	for index, share in SHARES do
		local long = Tune.CROWN_LONG * (0.82 + 0.25 * share)
		local u = math.clamp(since / long, 0, 1)
		local thrown = if since < long then 4 * u ^ 0.72 * (1 - u ^ 0.72) * share else 0
		local held = pin * (0.55 + 0.45 * share) * Tune.PIN + 0.06 * pin * math.sin(clock * 17 + index * 2.4)
		local high = math.max(thrown, held)
		show(sea, sea.Tongues[index], high > 0.05)
		if high <= 0.05 then continue end
		-- In steps, so a frame that changes nothing writes nothing.
		high = math.ceil(high * 32) / 32
		local tongue = sea.Crown[index]
		local open = math.min(1, thrown * 3)
		local grown = Vector3.new(0.92 + 0.12 * u * open, high, 0.55 + 0.45 * high)
		if tongue.Grown ~= grown then
			tongue.Grown = grown
			Rig.Stretch(sea.Rig, sea.Tongues[index], grown)
		end
		local at = stood
			* tongue.Turn
			* CFrame.new(0, 0, -RADIUS - 0.35 * u * open - 0.08 * pin)
			* CFrame.Angles(math.rad(-12 * u * open), 0, math.rad(26 * pin * way))
			* CFrame.new(tongue.Middle * grown)
		Rig.Put(sea.Rig, sea.Tongues[index], at, holders)
	end
end

-- `bank`: how far it leans to its left, 1 all the way; `pitch`: its nose's, in degrees.
function water.Step(sea: any, state: any, now: any, bank: number, pitch: number)
	local scale = state.Rig.Scale
	if sea.Scale ~= scale then
		sea.Scale = scale
		if sea.Rig then Rig.Resize(sea.Rig, scale) end
	end
	local clock, dt = now.Clock, math.min(now.Dt, 1 / 30)
	local ground = state.Base * CFrame.new(0, state.Floor - state.Base.Y, 0)
	local isAfloat = not now.InAir
	local go = if isAfloat then state.Go * math.clamp(now.Speed / 14, 0, 1.1) else 0
	-- The nose digs deepest as it comes down off a wave.
	local dig = math.clamp(1 - pitch / 9, 0.4, 1.6)

	-- The sheet: as wide as it goes fast; stopping, it is drawn in to nothing and no more of it is laid.
	sea.Wide += (math.min(go, 1) - sea.Wide) * (1 - math.exp(-dt * (if go > sea.Wide then 9 else 7)))
	local isLaid = isAfloat and sea.Wide > 0.06
	if sea.IsLaid ~= isLaid then
		sea.IsLaid = isLaid
		sea.Sheet.Enabled = isLaid
	end
	local wide = Tune.HALF * sea.Wide * (1 + 0.05 * math.sin(clock * 9.1))
	local slide = 0.25 * bank
	local laid = ground * CFrame.new(slide, 0.07, -Tune.AHEAD)
	sea.Left.WorldPosition = (laid * CFrame.new(-wide, 0, 0)).Position * sea.Scale
	sea.Right.WorldPosition = (laid * CFrame.new(wide, 0, 0)).Position * sea.Scale

	for side = -1, 1, 2 do
		local name = if side < 0 then "BowL" else "BowR"
		put(
			sea,
			sea.Points[name],
			(ground * CFrame.new(2.2 * side, 0.6, -1.2)).Position,
			ground:VectorToWorldSpace(Vector3.new(0.9 * side, 1, 0.5))
		)
		pour(sea, name, go * 7 * dig)
	end
	put(
		sea,
		sea.Points.Wake,
		(ground * CFrame.new(0, 0.1, 2.5)).Position,
		ground:VectorToWorldSpace(Vector3.new(0, 1, 0.5))
	)
	pour(sea, "Wake", go * 9)

	-- The fan: off the edge that digs in, or, spinning, off wherever the rim is flung to.
	local cut = math.clamp((math.abs(bank) - 0.35) / 0.65, 0, 1) * go
	if state.IsSpinning then
		local turned = CFrame.Angles(0, math.rad(state.Yaw * 1.7), 0)
		put(
			sea,
			sea.Points.Carve,
			ground * (turned * Vector3.new(0, 0.2, -2.6)),
			ground:VectorToWorldSpace(turned * Vector3.new(0.7, 1, -0.5))
		)
		cut = math.clamp((math.abs(state.YawSpeed) - 120) / 420, 0, 1) * 0.7
	else
		local inner = if bank > 0 then -1 else 1
		put(
			sea,
			sea.Points.Carve,
			(ground * CFrame.new(2.2 * inner, 0.1, 0.5)).Position,
			ground:VectorToWorldSpace(Vector3.new(0.5 * inner, 1, 0.42))
		)
	end
	pour(sea, "Carve", 44 * cut)

	if now.Landed then
		sea.CrownAt = clock
		burst(sea, ground, 2.2, 3, 0.55)
	end
	if now.Jumped then burst(sea, ground * CFrame.new(0, 0, 1.5), 0.9, 2, 0.4) end
	if clock - state.SurgeAt > 0.12 and sea.SplashedAt ~= state.SurgeAt then
		sea.SplashedAt = state.SurgeAt
		burst(sea, ground * CFrame.new(0, 0, 1.3), 1.4, 2, 0.8)
	end

	if not sea.Rig then return end
	bow(sea, math.min(go, 1), math.clamp(bank, -1.2, 1.2), dig, clock, dt)
	local pin = if state.IsSpinning then math.clamp(math.abs(state.YawSpeed) / 420, 0, 1) else 0
	sea.Pin += (pin - sea.Pin) * (1 - math.exp(-dt * 14))
	-- It stands on the floor, turned as the shell is: the waves go with a nose that leads, the pinwheel with the spin.
	local _, turn = state.Shell:ToOrientation()
	local stood = ground * CFrame.Angles(0, turn, 0) * CFrame.new(0, 3, 0)
	for name in Rig.LIMBS do
		sea.Limbs[name] = stood
	end
	Rig.Place(sea.Rig, sea.Limbs, now.Holders)
	crown(sea, stood * CFrame.new(0, -3, 0), clock, sea.Pin, math.sign(state.YawSpeed), now.Holders)
end

return water
