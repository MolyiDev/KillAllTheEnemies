-- The drop pods of Bravo's goodbyes (bravoHome: Home, SeeOff) in a stage's own space: the game's own pods
-- (dropPodShow), stepped on the stage's clock before whoever sits in one is placed, so a rider is never a frame behind
-- the seat; the point on a visor a hand holds it by; and what lets a body go on at the speed it had as it goes from its
-- own legs into a clip.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acts = require(script.Parent.Acts)
local dropPodShow = require(script.Parent.Parent.dropPodShow)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)

local Pods = {}

local ease = Acts.Curve.Ease
-- Lifting off at once: this many are heard, each this share of the one before (3 dB), and as many hum as they stand.
local HEARD, QUIETER = 3, 0.708
local LAMP_COLOR = Color3.fromRGB(255, 240, 214)

export type TSpec = {
	Name: string,
	-- Where it stands, in the stage's space.
	Rest: CFrame,
	Label: string,
	-- Seconds of the stage: shut, its bells lit so long before it lifts, off the floor, and its walls "boarded" (nil:
	-- never).
	Shut: number,
	Bells: number,
	Lift: number,
	Accel: number,
	Green: number?,
	-- Its lights on as it stands, and how bright the lamp over its seat is: a face behind the glass is seen by it.
	Lit: number,
	Lamp: number,
	Visor: ((t: number) -> number)?,
	-- Where it is `height` up its climb, in the stage's space (nil: straight up).
	Fly: ((t: number, height: number) -> CFrame?)?,
	Feel: ((at: Vector3, strength: number) -> ())?,
}
type TOne = { Pod: dropPodShow.TPod, Spec: TSpec }
export type TField = {
	By: { [string]: TOne },
	Last: number,
	Rest: (name: string) -> CFrame,
	On: (name: string, x: number, z: number) -> Vector3,
	FrameOf: (name: string) -> CFrame,
	Step: (t: number) -> (),
	Riding: (name: string, from: number) -> (t: number) -> CFrame?,
	OnBody: (x: number, y: number, z: number) -> (stage: any, actor: any) -> Vector3,
	Destroy: () -> (),
}

-- A pod that has stood open at `frame` (the world's), for New to take: each is a long frame, so a scene makes its own
-- ahead.
function Pods.Make(frame: CFrame, label: string): dropPodShow.TPod?
	return dropPodShow.New(frame, -math.huge, label)
end

-- `made`: those built ahead (Make), by name.
function Pods.New(stage: any, list: { TSpec }, made: { [string]: dropPodShow.TPod }?): TField
	local origin: CFrame = stage.Origin
	local by: { [string]: TOne } = {}
	local field: TField = { By = by, Last = -math.huge } :: any

	for i, spec in list do
		local pod = (if made then made[spec.Name] else nil) or Pods.Make(origin * spec.Rest, spec.Label)
		if not pod then continue end
		-- It has always stood here, open: none of that is heard now.
		dropPodShow.Open(pod, -1000)
		pod.IsOpen, pod.IsVisorHeard, pod.IsSlammed = spec.Shut > stage.Clock, true, true
		dropPodShow.Shut(pod, spec.Shut)
		dropPodShow.Lift(pod, spec.Lift, spec.Accel, math.huge)
		pod.LightsShown = PodCore.LIGHTS
		dropPodShow.Timer(pod, spec.Lit, dropPodRig.Colors.Ready)
		pod.IsHumTried = i > HEARD
		pod.LiftVolume = if i > HEARD then 0 else QUIETER ^ (i - 1)
		pod.BellsBefore = spec.Bells
		pod.VisorAt = spec.Visor
		pod.Feel = spec.Feel
		local fly = spec.Fly
		if fly then
			pod.Flight = function(t: number, height: number): CFrame?
				local at = fly(t, height)
				return if at then origin * at else nil
			end
		end
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = LAMP_COLOR, 7, spec.Lamp, false
		local holder = Instance.new("Attachment")
		holder.Position = Vector3.new(0, 6.6, -2.4)
		holder.Parent = pod.Rig.Heart
		lamp.Parent = holder
		by[spec.Name] = { Pod = pod, Spec = spec }
	end

	-- Its frame on the floor, whatever it does now.
	function field.Rest(name: string): CFrame
		return by[name].Spec.Rest
	end
	-- A place on the floor round it: `x` to its own right as it looks out of its door, `z` under 0 toward its door.
	function field.On(name: string, x: number, z: number): Vector3
		local at = by[name].Spec.Rest * Vector3.new(x, 0, z)
		return Vector3.new(at.X, 0, at.Z)
	end
	-- Its frame as it is drawn now, in the stage's space.
	function field.FrameOf(name: string): CFrame
		return origin:ToObjectSpace(by[name].Pod.Frame)
	end
	-- Once a frame, whoever asks first.
	function field.Step(t: number)
		if t == field.Last then return end
		local dt = if field.Last == -math.huge then 1 / 60 else math.clamp(t - field.Last, 0, 0.1)
		field.Last = t
		for _, one in by do
			local green = one.Spec.Green
			if green and t >= green then dropPodShow.Timer(one.Pod, PodCore.LIGHTS, dropPodRig.Colors.Boarded) end
			dropPodShow.Step(one.Pod, t, dt)
		end
	end
	-- For an actor's `On`: in the seat of `name` from `from`.
	function field.Riding(name: string, from: number): (t: number) -> CFrame?
		return function(t: number): CFrame?
			field.Step(t)
			return if t >= from then PodCore.SeatRoot(field.FrameOf(name)) else nil
		end
	end
	-- A point held on a rider's own body in the seat, in its root's frame: for a hand that goes with the pod.
	function field.OnBody(x: number, y: number, z: number): (stage: any, actor: any) -> Vector3
		return function(_, actor)
			return actor.Body.Frame * Vector3.new(x, y, z)
		end
	end
	function field.Destroy()
		for name, one in by do
			by[name] = nil
			dropPodShow.Destroy(one.Pod)
		end
	end
	table.insert(stage.Steps, field.Step)

	return field
end

-- How far a part is from where it is wanted, as a move and a turn.
local function gapOf(source: CFrame, wanted: CFrame): (Vector3, Vector3)
	local axis, angle = (source.Rotation:Inverse() * wanted.Rotation):ToAxisAngle()
	local turn = if angle < 1e-5 or angle ~= angle then Vector3.zero else axis * angle
	return wanted.Position - source.Position, turn
end

local function closed(source: CFrame, move: Vector3, turn: Vector3): CFrame
	local rotation = if turn.Magnitude > 1e-5 then CFrame.fromAxisAngle(turn.Unit, turn.Magnitude) else CFrame.identity
	return CFrame.new(source.Position + move) * source.Rotation * rotation
end

-- Where a part is a frame on, going as it goes.
local function onward(before: CFrame, last: CFrame): CFrame
	return CFrame.new(last.Position * 2 - before.Position) * last.Rotation * (before.Rotation:Inverse() * last.Rotation)
end

-- An actor's last layer (Acts: Settle): it goes on at the speed every part of it had as its Mode or Clip changes, each
-- part's gap to what comes next closed over `seconds`. Commander's own blend starts from a body at rest, so a limb in
-- the middle of a move stopped dead for a frame. `also`: { { second, seconds } } for any other change made all at once
-- (a hand let go of in one step). `held(t)`: where the right hand is on something with a way of its own (a point of the
-- stage's, or nil), put back on it last, its shoulder having settled elsewhere.
function Pods.Settle(seconds: number, also: { { number } }?, held: ((t: number) -> Vector3?)?): Acts.TLayer
	local before: { CFrame }?, last: { CFrame }? = nil, nil
	local age: number?, frames, long, nextAt = nil, 0, seconds, 1
	local moves, turns, moveSpeeds, turnSpeeds = {}, {}, {}, {}

	local function start(body: any, t: number)
		local asked = if body.Blend then seconds else nil
		body.Blend = nil
		-- Come to a stand: what is left of a stride hides the stood body's sway and the chest's look, which all came on
		-- at once as it ran out.
		if body.Stood then body.Gait = 0 end
		local at = if also then also[nextAt] else nil
		if at and t >= at[1] then
			nextAt += 1
			asked = math.max(asked or 0, at[2])
		end
		if asked and before then
			age, frames, long = 0, 0, asked
		end
	end

	-- Two frames on as it was going: the second says how fast what comes next moves itself.
	local function goOn(now: { CFrame }, was: { CFrame }, latest: { CFrame }, dt: number)
		frames += 1
		for i = 1, 6 do
			local wanted = onward(was[i], latest[i])
			local move, turn = gapOf(now[i], wanted)
			if frames == 2 then
				-- The same turn told the other way round.
				if turn.Magnitude > 1e-4 and (turn - turns[i]).Magnitude > math.pi then
					turn -= turn.Unit * 2 * math.pi
				end
				moveSpeeds[i], turnSpeeds[i] = (move - moves[i]) / dt, (turn - turns[i]) / dt
				age = 0
			end
			moves[i], turns[i] = move, turn
			now[i] = wanted
		end
	end

	local function close(now: { CFrame }, since: number)
		local s = math.min(since / long, 1)
		local left, speed = 1 - ease(s), s * (1 - s) * (1 - s) * long
		for i = 1, 6 do
			now[i] = closed(now[i], moves[i] * left + moveSpeeds[i] * speed, turns[i] * left + turnSpeeds[i] * speed)
		end
		if s >= 1 then age = nil end
	end

	return {
		Before = start,
		After = function(body: any, parts: { CFrame }, t: number, dt: number)
			dt = math.clamp(dt, 1e-4, 1 / 30)
			local now = { body.Frame * parts[1], parts[2], parts[3], parts[4], parts[5], parts[6] }
			local since, was, latest = age, before, last
			if since and was and latest then
				since += dt
				age = since
				if frames < 2 then
					goOn(now, was, latest, dt)
				else
					close(now, since)
				end
				parts[1] = body.Frame:Inverse() * now[1]
				for i = 2, 6 do
					parts[i] = now[i]
				end
			end
			local point = if held then held(t) else nil
			if point then
				parts[3] = Acts.Commander.ArmTo((body.Frame * parts[1]):PointToObjectSpace(point), false)
				now[3] = parts[3]
			end
			before, last = latest, now
		end,
	}
end

-- The visor's tip in its pod's frame at `share` of its way up (the model's own numbers), `across` its middle: for the
-- hand under it.
function Pods.VisorTip(share: number, across: number): Vector3
	local angle = math.rad(96) * share + math.rad(3.6)
	return Vector3.new(across, 7.82 - 4.7 * math.cos(angle), -3.455 - 4.7 * math.sin(angle) + 0.27)
end

return Pods
