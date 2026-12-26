-- The acting engine of Bravo's scenes (bravoHome; the films' own, Assets/cinematics/bravo_home/README.md, which is its
-- manual): any R6 body stood, run, thrown, sat or carried from keys through a curve, each part late on its own and
-- sprung by Commander. A stage steps it (Stage): everything here is in that stage's own space, floor at 0.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Clips = require(script.Parent.Parent.Parent.Controllers.StationController.Clips)
local Commander = require(script.Parent.Parent.Parent.Controllers.StationController.Commander)
local Curve = require(script.Parent.Parent.Parent.Controllers.StationController.Curve)

local Acts = { Commander = Commander, Curve = Curve, Pose = Commander.MakePose, Channel = Commander.CHANNELS }
local ease = Curve.Ease
local UP = Vector3.yAxis
local ROOT_UP = Vector3.new(0, 3, 0)
local AWAY = CFrame.new(0, -600, 0)
local GROUPS = { Torso = { 1, 6 }, Head = { 7, 9 }, ArmR = { 10, 12 }, ArmL = { 13, 15 }, Legs = { 16, 21 } }
local LAG = { Torso = 0, Head = 0.05, ArmR = 0.03, ArmL = 0.07, Legs = 0 }
-- Points on a body by name, in a part's frame ("Kane.Chest", "Doc.HandL"...).
local POINTS: { [string]: { any } } = {
	Head = { 2, Vector3.zero },
	Helmet = { 2, Vector3.new(0, 0.75, 0) },
	Chest = { 1, Vector3.new(0, 0.3, -0.6) },
	HandL = { 4, Vector3.new(0, -1, 0) },
}

-- A scene's own last layer over an actor (its spec's Settle): Before its frame is worked out, After over the parts (the
-- torso in the root's frame, the rest in the torso's).
export type TLayer = {
	Before: (body: any, t: number, dt: number) -> (),
	After: (body: any, parts: { CFrame }, t: number, dt: number) -> (),
}

-- For a spec's list that is not there.
local NONE = table.freeze({}) :: { any }

-- The last key by `t` and the one before it.
local function due(list: any, t: number)
	local now, was = nil, nil
	for _, entry in list do
		if entry[1] > t then break end
		was, now = now, entry
	end
	return now, was
end

-- Down on one knee as an R6 body goes (Assets/animations/R6Reference/drawn/ref_Crouch.png, Animations.md 20): one leg
-- stands whole and upright under the front of the chest, its sole flat; the other lies back along the ground from the
-- hip; the chest sinks about a stud and leans over them. NEVER both legs folded back under the body: with no knees they
-- go into the floor and she looks cut off at the hips. With Mode "Stand", and a Torso y of about -1 in the pose.
-- KNEEL_R: the right knee is the one down.
Acts.KNEEL_R = table.freeze({ { 0.52, -1.75, 1.3 }, { -0.56, 0.72, 0.06 } })
Acts.KNEEL_L = table.freeze({ { 0.56, 0.72, 0.06 }, { -0.52, -1.75, 1.3 } })

-- The pod's clips and the seat's (Mode "Clip"), found as a body first needs them.
local held: Clips.TClips? = nil
local function clips(): Clips.TClips?
	local found = held
	if found then return found end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = models and models:FindFirstChild("StationClips")
	if not folder then return nil end
	found = Clips.From(folder)
	held = found
	return found
end

function Acts.YawTo(from: Vector3, to: Vector3): number
	return math.atan2(-(to.X - from.X), -(to.Z - from.Z))
end

-- A pose by its name is one of Commander.POSES.
local function resolve(keys: any)
	local out = {}
	for i, key in keys do
		local pose = key[2]
		out[i] = { key[1], if type(pose) == "string" then (Commander.POSES :: any)[pose] else pose }
		assert(out[i][2], `no pose {tostring(pose)}`)
	end
	return out
end

function Acts.New(stage: any, name: string, model: Model, spec: any, trooper)
	-- Nothing else writes its joints (its Animator, a player's own scripts).
	for _, item in model:GetDescendants() do
		if item:IsA("Animator") then item:Destroy() end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.PlatformStand = true end
	local body = Commander.New(model, clips())
	body.Origin = stage.Origin
	local keys = resolve(spec.Keys)
	Commander.Snap(body, keys[1][2])
	local spring = spec.Spring or { 15, 0.72 }
	body.Frequency, body.Damping = spring[1], spring[2]
	-- Turns are written as any angles: each is taken the short way from the one before.
	local turns = {}
	for i, turn in spec.Turn or { { 0, 0 } } do
		local yaw = turn[2]
		if i > 1 then yaw = turns[i - 1][2] + (yaw - turns[i - 1][2] + math.pi) % (2 * math.pi) - math.pi end
		turns[i] = { turn[1], yaw }
	end
	local actor: any = {
		Name = name,
		Model = model,
		Body = body,
		Spec = spec,
		Trooper = trooper,
		Index = trooper and trooper.Index,
		Keys = keys,
		Turns = turns,
		Target = table.create(21, 0),
		Mode = nil,
		Kicked = 0,
		Mooded = 0,
		Clipped = 0,
		Gun = nil,
		Shown = false,
	}
	if trooper and trooper.Gun then
		local handle = trooper.Gun:FindFirstChild("Handle") :: BasePart
		local grip = (model:FindFirstChild("Right Arm") :: any):FindFirstChild("RightGrip")
		local muzzle = handle:FindFirstChild("Muzzle") :: Attachment?
		actor.Gun =
			{ Handle = handle, Grip = grip, C0 = grip.C0, C1 = grip.C1, Muzzle = muzzle, Free = nil, Taken = nil }
	end
	local lag = table.clone(LAG)
	for key, value in spec.Lag or {} do
		lag[key] = value
	end
	actor.Lag = lag
	if spec.Breath then Commander.Breathe(body, spec.Breath[1], spec.Breath[2], spec.Breath[3]) end
	return actor
end

-- Where a named point is now: "Kane.Chest" (POINTS), a Vector3, "Lens", "Ahead", "Fore" (the actor's own gun's fore
-- end), "Gun" (its middle), or a function(stage: any, actor: any).
function Acts.Point(stage: any, actor: any, thing: any): Vector3?
	if typeof(thing) == "Vector3" then return thing end
	if type(thing) == "function" then return thing(stage, actor) end
	if thing == "Lens" then return stage.Eye end
	if thing == "Ahead" then return actor.Body.Frame * Vector3.new(0, 1.5, -10) end
	if thing == "Fore" or thing == "Gun" then
		local gun = actor.Gun
		if not gun then return nil end
		local tip = if gun.Muzzle then gun.Muzzle.Position else Vector3.new(0, 0, -2)
		local handle = if gun.Free or gun.Taken
			then stage.Origin:ToObjectSpace(gun.Handle.CFrame)
			else Commander.PartNow(actor.Body, 3) * gun.Grip.C0 * gun.C1:Inverse()
		return handle * (tip * (if thing == "Fore" then 0.55 else 0.3))
	end
	if thing == "Goober" then return if stage.Robot then stage.Robot.At else nil end
	local who, point = string.match(thing, "^(%w+)%.?(%w*)$")
	local other = stage.Actors[who]
	if not other then return nil end
	local spec = POINTS[if point == "" then "Head" else point]
	assert(spec, `no point {thing}`)
	return Commander.PartNow(other.Body, spec[1]) * spec[2]
end

local function bearing(body: any, point: Vector3)
	local to = (body.Frame * CFrame.new(0, 1.5, 0)):PointToObjectSpace(point)
	return math.atan2(-to.X, -to.Z), math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), math.max(to.Magnitude, 1)
end
-- The eyes: from one thing to the next over 0.3 s, never past what a neck turns (1 radian, 0.6 up or down).
local function lookOf(stage: any, actor: any, t: number): Vector3?
	local now, was = due(actor.Spec.Looks or NONE, t)
	if not now or now[2] == nil then return nil end
	local point = Acts.Point(stage, actor, now[2])
	if not point then return nil end
	local body = actor.Body
	local yaw, pitch, far = bearing(body, point)
	local share = if was then ease((t - now[1]) / (now[3] or 0.3)) else 1
	local from = if was and share < 1 and was[2] then Acts.Point(stage, actor, was[2]) else nil
	if from then
		local a, b, c = bearing(body, from)
		yaw, pitch, far = a + (yaw - a) * share, b + (pitch - b) * share, c + (far - c) * share
	end
	yaw, pitch = 1.0 * math.tanh(yaw / 1.0), 0.6 * math.tanh(pitch / 0.6)
	return body.Frame
		* CFrame.new(0, 1.5, 0)
		* (CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * Vector3.new(0, 0, -far))
end

-- The body's place at `t`: its feet along Way (x, 0, z), Lift off the floor, turned by Turn, tipped by Tilt about its
-- middle; or wherever On says.
function Acts.FrameAt(stage: any, actor: any, t: number): CFrame
	local spec = actor.Spec
	if spec.On then
		local on = spec.On(t, stage, actor)
		if on then return on end
	end
	local feet = Curve.At(spec.Way, t)
	if spec.Lift then
		feet += UP * Curve.At(spec.Lift, t)
	end
	local yaw = Curve.At(actor.Turns, t)
	local frame = CFrame.new(feet + ROOT_UP) * CFrame.Angles(0, yaw, 0)
	if spec.Tilt then
		local tilt = Curve.At(spec.Tilt, t)
		frame *= CFrame.Angles(tilt.X, tilt.Y, tilt.Z)
	end
	return frame
end

-- A gun out of the hand is where its scene has it (actor.Gun.Free = { Frame }); this closes the hand on it and turns it
-- in.
function Acts.Take(stage: any, actor: any, seconds: number?)
	local gun = actor.Gun
	if not gun or not gun.Free then return end
	gun.Taken =
		{ From = Commander.HandNow(actor.Body):ToObjectSpace(gun.Free.Frame), At = stage.Clock, For = seconds or 0.22 }
	gun.Free = nil
end
local function stepGun(stage: any, actor: any, t: number)
	local gun = actor.Gun
	if not gun then return end
	if actor.Spec.Gun then
		local now, was = due(actor.Spec.Gun, t)
		if now then
			local share = if was then ease((t - now[1]) / (now[3] or 0.3)) else 1
			local turn = if was then was[2]:Lerp(now[2], share) else now[2]
			gun.Grip.C0 = gun.C0 * turn
		end
	end
	if gun.Free then
		gun.Handle.CFrame = stage.Origin * gun.Free.Frame
		return
	end
	local taken = gun.Taken
	if taken then
		local hand = Commander.HandNow(actor.Body)
		local inHand = CFrame.new(0, 1, 0) * gun.Grip.C0 * gun.C1:Inverse()
		local u = ease((t - taken.At) / taken.For)
		gun.Handle.CFrame = stage.Origin * hand * taken.From:Lerp(inHand, u)
		if u >= 1 then
			gun.Taken = nil
			gun.Handle.Anchored = false
			gun.Grip.Enabled = true
		end
	end
end

-- The legs of a slide (Skate), stood on the floor under the body as Commander's own feet are.
local function skateLegs(body: any, parts: any, now, was, t: number)
	local share = ease((t - now[1]) / (now[3] or 0.12))
	local torso = body.Frame * parts[1]
	local floor = body.Frame.Position.Y - 3
	local yaw = math.atan2(-body.Frame.LookVector.X, -body.Frame.LookVector.Z)
	local function legOf(stance, i: number): CFrame?
		if not stance then return nil end
		local foot = stance[i]
		local at = body.Frame * Vector3.new(foot[1], 0, -foot[2])
		return torso:ToObjectSpace(
			CFrame.new(at.X, floor + 0.5 * math.abs(math.sin(foot[3])), at.Z)
				* CFrame.Angles(0, yaw, 0)
				* CFrame.Angles(-foot[3], 0, 0)
				* CFrame.new(0, 1, 0)
		)
	end
	for i = 1, 2 do
		local posed = parts[4 + i]
		local from = legOf(was and was[2], i) or posed
		parts[4 + i] = from:Lerp(legOf(now[2], i) or posed, share)
	end
end

-- Carry = true: the arms as last worked out (pose and Hands), carried there by their shoulders and never put there. A
-- hand kept on a point turns its arm right over in one frame as that point goes by behind the shoulder; here the arm
-- swings after it, at most so hard. An arm that is not thrown so stays on its point (its speed is fed forward). The
-- legs the same off the floor (Mode "Air"): a stride's legs go on into it at the speed they had. On the floor they are
-- only watched.
local CARRY = { Rate = 20, Most = 420, Jump = 15 }
local function turnOf(from: CFrame, to: CFrame): Vector3
	local axis, angle = (to * from:Inverse()):ToAxisAngle()
	if angle > math.pi then
		angle -= 2 * math.pi
	end
	return if angle ~= angle or math.abs(angle) < 1e-6 then Vector3.zero else axis * angle
end
local function carryLimbs(actor: any, parts: any, dt: number, isAir: boolean)
	local carried = actor.Carried
	if not carried then
		carried = {}
		actor.Carried = carried
	end
	for i = 3, 6 do
		local side = if i % 2 == 1 then 1 else -1
		local isLeg = i > 4
		local socket = if isLeg then Vector3.new(0.5 * side, -1, 0) else Vector3.new(side, 0.5, 0)
		local middle = if isLeg then Vector3.new(0, -1, 0) else Vector3.new(0.5 * side, -0.5, 0)
		local want = parts[i].Rotation
		local slide = parts[i].Position - socket - want * middle
		local arm = carried[i]
		if not arm then
			carried[i] = { At = want, Was = want, Speed = Vector3.zero, Slide = slide }
			continue
		end
		if isLeg and not isAir then
			arm.Speed, arm.At, arm.Was, arm.Slide = turnOf(arm.Was, want) / dt, want, want, slide
			continue
		end
		local goes = turnOf(arm.Was, want) / dt
		if goes.Magnitude > CARRY.Jump then goes = Vector3.zero end
		local push = turnOf(arm.At, want) * CARRY.Rate * CARRY.Rate + (goes - arm.Speed) * 2 * CARRY.Rate
		if push.Magnitude > CARRY.Most then push = push.Unit * CARRY.Most end
		arm.Speed += push * dt
		local turn = arm.Speed * dt
		if turn.Magnitude > 1e-6 then
			arm.At = (CFrame.fromAxisAngle(turn.Unit, turn.Magnitude) * arm.At):Orthonormalize()
		end
		arm.Slide = arm.Slide:Lerp(slide, 1 - math.exp(-25 * dt))
		arm.Was = want
		parts[i] = CFrame.new(socket + arm.At * middle + arm.Slide) * arm.At
	end
end

-- Every group of its pose sampled as late as it lags, its laughs shaken over it.
local function poseAt(actor: any, t: number)
	local target = actor.Target
	for group, range in GROUPS do
		local a, b, c, d, wa, wb, wc, wd = Curve.Shares(actor.Keys, t - actor.Lag[group])
		local pa, pb, pc, pd = actor.Keys[a][2], actor.Keys[b][2], actor.Keys[c][2], actor.Keys[d][2]
		for i = range[1], range[2] do
			target[i] = pa[i] * wa + pb[i] * wb + pc[i] * wc + pd[i] * wd
		end
	end

	-- { from, seconds, how much, shakes a second (3.3) }
	for _, laugh in actor.Spec.Laughs or NONE do
		local since = t - laugh[1]
		if since <= 0 or since >= laugh[2] then continue end
		local shake = laugh[3]
			* math.sin(math.pi * since / laugh[2])
			* math.sin(2 * math.pi * (laugh[4] or 3.3) * since)
		target[4] += shake
		target[2] += shake * 0.5
		target[7] += shake * 1.3
	end
end

-- From one Mode to the next: the body as it was last drawn is blended out over `seconds`.
local function changeMode(stage: any, actor: any, t: number, mode: string, seconds: number?)
	local spec, body = actor.Spec, actor.Body
	if actor.Mode and actor.Mode ~= "Away" and body.Last and mode ~= "Clip" then
		body.Blend =
			{ From = table.clone(body.Last), Root = body.LastFrame, Age = 0, For = seconds or 0.16, Offsets = nil }
		-- IsSmooth (a spec's own): it goes on at the speed it has. Without, the body stands still in the world for the
		-- frame of the change and then catches up.
		if spec.IsSmooth then
			body.Blend.Root = Acts.FrameAt(stage, actor, t)
			local before = actor.LastWas
			for i = 1, if before then 6 else 0 do
				body.Blend.From[i] = body.Last[i] * (before[i]:Inverse() * body.Last[i])
			end
		end
	end
	if actor.Mode == "Clip" then body.Clip = nil end
	if mode == "Stand" then
		Commander.Stand(body)
	else
		body.Stood = nil
		if Commander.STYLES[mode] then body.Style = mode end
	end
	actor.Mode = mode
end

-- Where a standing body's feet want to be.
local function stepFeet(actor: any, t: number)
	local spec, body = actor.Spec, actor.Body
	Commander.Footing(body, actor.Target)
	-- (Carry) Its stride is over at once, the blend above eases it out: left to run down, it held the breath, the sway
	-- and the chest's look back for 0.8 s and then let them in in one frame.
	if spec.Carry then body.Gait = 0 end
	local stood = body.Stood
	if not stood then return end
	-- Where a pose's legs cannot say it (a kneel): Feet = { { second, Acts.KNEEL_R | KNEEL_L | false } }, each { right,
	-- left }: across, ahead of the root, the leg's lean.
	local feet = due(spec.Feet or NONE, t)
	if feet and feet[2] then stood.Want = feet[2] end
	if not spec.IsSmooth then return end
	-- A foot already on its way lands where it was going: a new stance is for the next step (its goal moved under it
	-- threw it there in a frame).
	local wanted, goal, made = stood.Want, actor.FeetHeld, stood.Feet
	local now = table.create(2)
	for i = 1, 2 do
		now[i] = if goal and made and made[i].Age then goal[i] else wanted[i]
	end
	actor.FeetHeld, stood.Want = now, now
end

-- Hands put on what they touch: Hands = { { Arm = "R" | "L", On = a point, Keys = { { second, share } ... } } }.
local function putHands(stage: any, actor: any, parts: { CFrame }, t: number)
	local body = actor.Body
	for _, hand in actor.Spec.Hands or NONE do
		local share = math.clamp(Curve.At(hand.Keys, t), 0, 1)
		if share <= 0 then continue end
		local point = Acts.Point(stage, actor, hand.On)
		if not point then continue end
		local isLeft = hand.Arm == "L"
		local index = if isLeft then 4 else 3
		local arm = Commander.ArmTo((body.Frame * parts[1]):PointToObjectSpace(point), isLeft)
		parts[index] = parts[index]:Lerp(arm, share)
	end
end

-- (IsSmooth) The hips of a stride drop from one leg to the other in a frame or two: eased, the feet left where they
-- are.
local function easeHips(actor: any, parts: { CFrame }, dt: number)
	local high = parts[1].Y
	local ride = if Commander.STYLES[actor.Mode] and actor.Ride
		then actor.Ride + (high - actor.Ride) * (1 - math.exp(-26 * dt))
		else high
	actor.Ride = ride
	local off = ride - high
	if math.abs(off) <= 1e-4 then return end
	parts[1] += Vector3.new(0, off, 0)
	local back = parts[1].Rotation:Inverse() * Vector3.new(0, -off, 0)
	parts[5] += back
	parts[6] += back
end

-- What is laid over an actor's parts once Commander has worked them out (its Over): one for as long as the actor lives,
-- reading what Step left on it (At, Dt).
local function overlayOf(stage: any, actor: any): (parts: { CFrame }) -> ()
	local spec = actor.Spec
	return function(parts: { CFrame })
		local t, dt = actor.At, actor.Dt
		-- A slide on the kneel's legs (Mode "Air", the body low over the floor): Skate = { { second, Acts.KNEEL_R |
		-- KNEEL_L | { right, left } | false, blend } }, as Feet, but carried along with the body and not stepped. Mode
		-- "Stand" with the same Feet takes over from it with no jump.
		local skate, skated = due(spec.Skate or NONE, t)
		if skate and actor.Mode ~= "Stand" then skateLegs(actor.Body, parts, skate, skated, t) end
		putHands(stage, actor, parts, t)
		if spec.Carry then carryLimbs(actor, parts, dt, actor.Mode == "Air") end
		if spec.IsSmooth then easeHips(actor, parts, dt) end
		if spec.Settle then spec.Settle.After(actor.Body, parts, t, dt) end
	end
end

-- Whether `actor` is in the scene at `t`; out of sight when not.
local function isThere(actor: any, t: number): boolean
	if t >= (actor.Spec.Appears or -1) then return true end
	if actor.Shown or actor.Mode == nil then
		actor.Body.Root.CFrame = AWAY
		actor.Mode, actor.Shown = "Away", false
	end

	return false
end

-- One frame of `actor` at `t`.
function Acts.Step(stage: any, actor: any, t: number, dt: number)
	if not isThere(actor, t) then return end
	local spec, body = actor.Spec, actor.Body
	local isFirst = not actor.Shown
	actor.Shown, actor.At, actor.Dt = true, t, dt

	poseAt(actor, t)
	local target = actor.Target
	if spec.Layer then spec.Layer(target, t, dt, stage, actor) end
	if isFirst then
		Commander.Snap(body, table.clone(target))
		body.Over = overlayOf(stage, actor)
	end
	body.Target = target
	local spring = due(spec.Springs or NONE, t)
	if spring then
		body.Frequency, body.Damping = spring[2], spring[3]
	end
	local kicks = spec.Kicks or NONE
	while kicks[actor.Kicked + 1] and kicks[actor.Kicked + 1][1] <= t do
		actor.Kicked += 1
		local kick = kicks[actor.Kicked]
		Commander.Kick(body, kick[2], kick[3])
	end

	-- What its legs do: "Stand" (feet of its own, each kept on its spot and stepped), "Run" / "Jog" / "Stalk"... (a
	-- stride of Commander.STYLES, as fast as it goes), "Air" (the pose's legs: off the floor, sat, carried), "Clip" (a
	-- pod clip).
	local entry = due(spec.Mode or NONE, t)
	local mode = if entry then entry[2] else "Stand"
	if isFirst then actor.Mode = nil end
	if mode ~= actor.Mode then changeMode(stage, actor, t, mode, if entry then entry[3] else nil) end
	-- { second, name, rate, from, blend seconds }
	local clip = if spec.Clips then spec.Clips[actor.Clipped + 1] else nil
	if clip and clip[1] <= t then
		actor.Clipped += 1
		Commander.Clip(body, clip[2], clip[3], clip[4], clip[5])
	end
	if mode == "Stand" then
		stepFeet(actor, t)
	else
		actor.FeetHeld = nil
	end

	body.Frame = Acts.FrameAt(stage, actor, t)
	if mode == "Air" or mode == "Clip" or isFirst then
		body.WasAt = nil
		if mode ~= "Stand" then
			body.Gait *= if spec.Carry then 0 else math.exp(-10 * dt)
		end
	end
	local keep = due(spec.Keep or NONE, t)
	body.KeepR, body.KeepL = if keep then keep[2] else 0, if keep then keep[3] else 0
	body.LookPoint = lookOf(stage, actor, t)
	if spec.IsSmooth and not Commander.STYLES[mode] then
		-- What a stride's planted foot was held off by is let go of slowly, not as its gait runs out.
		for _, plant in body.Planted do
			plant.At = nil
			plant.Off *= math.exp(-14 * dt)
		end
	end
	actor.LastWas = body.Last
	if spec.Settle then spec.Settle.Before(body, t, dt) end
	Commander.Step(body, dt)
	stepGun(stage, actor, t)

	local mood = if actor.Index and spec.Moods then spec.Moods[actor.Mooded + 1] else nil
	if mood and mood[1] <= t then
		actor.Mooded += 1
		stage.SetMood(actor.Index, mood[2])
	end
end

return Acts
