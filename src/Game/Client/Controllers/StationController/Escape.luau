-- The tutorial's escape (PlanTutorial.md section 4), played as a held scene once EXTRACT is held at the one pod: the
-- commander climbs in and the door shuts, the pod lifts off on its fire out of the canyon, up into the dark; inside, at
-- its window, the green shard in their hand lights their face over the planet the crystals' light has run over, and
-- ECHO says the one thing there is to say. Then the dig, nobody left on it: a knock from inside Reyes's crystal, and in
-- the pit the T-Rex's bones, his crystal beating once, his eye lighting. Black, and the results (the beat "Results").
-- A plain module: StationController makes it and steps it as the camera's script.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Clips = require(script.Parent.Clips)
local Commander = require(script.Parent.Commander)
local Fall = require(script.Parent.Fall)
local Look = require(script.Parent.Look)
local Overlay = require(script.Parent.Overlay)
local Planet = require(script.Parent.Planet)
local dropPodShow = require(script.Parent.Parent.Parent.Utils.dropPodShow)
local greenShard = require(script.Parent.Parent.Parent.Utils.greenShard)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local Escape = {}

-- Where it is played: the pod's frame, Reyes's crystal, and the hooks for its line, its beats and its results.
export type TArgs = {
	Pod: CFrame,
	Reyes: Vector3,
	Name: string,
	Say: (text: string, hold: number?) -> (),
	OnBeat: (name: string) -> (),
}

local T = table.freeze({
	SHUT = 2.5,
	LIFT = 3.3,
	CUT_HIGH = 8.2,
	CUT_INSIDE = 11.2,
	SAY = 13.4,
	CUT_FACE = 15.6,
	NOD = 17.0,
	TURN = 18.1,
	CUT_DIG = 21.2,
	KNOCK = 23.1,
	CUT_PIT = 24.9,
	BEAT = 26.0,
	EYE = 26.9,
	BLACK = 28.4,
	RESULTS = 29.0,
})
Escape.LENGTH = TutorialCore.ESCAPE_SECONDS

local Tune = table.freeze({
	-- The planet seen through the window: below and ahead of the cabin, its top toward it.
	PLANET_OUT = CFrame.new(0, -520, -1350),
	-- The shard in the left hand, and its light on the face (VFX.md 86: a light that stays peaks at 0.35).
	SHARD_GRIP = CFrame.new(0, -1.15, -0.35) * CFrame.Angles(math.rad(20), 0, math.rad(15)),
	SHARD_LIGHT = 0.35,
	-- The eye's light in the pit: a flash, then held low.
	EYE_FLASH = 0.8,
	EYE_HELD = 0.3,
})
local UP = Vector3.yAxis

export type TEscape = {
	Args: TArgs,
	Clock: number,
	Done: { [string]: boolean },
	Overlay: Overlay.TOverlay,
	Pod: dropPodShow.TPod?,
	Body: Commander.TBody?,
	Model: Model?,
	Cabin: any?,
	Planet: Planet.TPlanet?,
	Shard: Model?,
	ShardLight: PointLight?,
	EyeLight: PointLight?,
	Shake: number,
	IsInside: boolean,
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3
	return CFrame.new(x * 0.4 * magnitude, y * 0.4 * magnitude, 0)
		* CFrame.Angles(y * 0.015 * magnitude, x * 0.015 * magnitude, 0)
end

local function once(escape: TEscape, name: string, at: number): boolean
	if escape.Clock < at or escape.Done[name] then return false end
	escape.Done[name] = true
	return true
end

-- The escape for `character` (the player's own body, copied as the commander) from the pod at `args.Pod`.
function Escape.New(character: Model?, args: TArgs): TEscape
	local escape: TEscape = {
		Args = args,
		Clock = 0,
		Done = {},
		Overlay = Overlay.New(),
		Pod = dropPodShow.New(args.Pod, -math.huge, args.Name),
		Body = nil,
		Model = nil,
		Cabin = nil,
		Planet = nil,
		Shard = nil,
		ShardLight = nil,
		EyeLight = nil,
		Shake = 0,
		IsInside = false,
	}
	-- Out of the black onto the pod's door.
	Overlay.Black(escape.Overlay, 0, 3)
	local pod = escape.Pod
	if pod then
		dropPodShow.Stand(pod, 0)
		dropPodShow.Open(pod, -10)
	end
	local copy = if character then Commander.Copy(character) else nil
	local models = ReplicatedStorage:FindFirstChild("Models")
	local clips = if models then models:FindFirstChild("StationClips") else nil
	if copy then
		copy.Parent = Workspace
		local body = Commander.New(copy, if clips then Clips.From(clips) else nil)
		Commander.Place(body, PodCore.SeatRoot(args.Pod))
		Commander.Clip(body, "GetIn", 1, 0, 0.05)
		escape.Body, escape.Model = body, copy
	end
	return escape
end

-- The shard in the commander's left hand, its light on their face.
local function holdShard(escape: TEscape)
	local model = escape.Model
	local arm = if model then model:FindFirstChild("Left Arm") else nil
	if not arm or not arm:IsA("BasePart") then return end
	local shard = greenShard.New(0.7)
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = arm, shard.PrimaryPart
	weld.C0 = Tune.SHARD_GRIP
	weld.Parent = shard.PrimaryPart
	shard.Parent = model
	local light = Instance.new("PointLight")
	light.Color = TutorialCore.GREEN
	light.Range = 9
	light.Brightness = Tune.SHARD_LIGHT
	light.Shadows = false
	light.Parent = shard.PrimaryPart
	escape.Shard, escape.ShardLight = shard, light
end

-- Out of the world into the pod at the window: the cabin stood apart, lit as inside, the planet ahead and below.
local function goInside(escape: TEscape)
	if escape.IsInside then return end
	escape.IsInside = true
	local pod = escape.Pod
	if pod then
		dropPodShow.Destroy(pod)
		escape.Pod = nil
	end
	Look.On()
	Look.Shot("Inside")
	local cabin = dropPodRig.New()
	if cabin then
		dropPodRig.Place(cabin, Fall.CABIN)
		dropPodRig.Name(cabin, escape.Args.Name)
		dropPodRig.Legs(cabin, 0)
		dropPodRig.Visor(cabin, 1)
		dropPodRig.Ramp(cabin, 0)
		dropPodRig.Cabin(cabin, 0.35)
		cabin.Model.Parent = Workspace
	end
	escape.Cabin = cabin
	local planetAt = Fall.CABIN * Tune.PLANET_OUT
	local planet = Planet.New(CFrame.lookAt(planetAt.Position, Fall.CABIN.Position) * CFrame.Angles(-math.pi / 2, 0, 0))
	if planet then
		Planet.Spread(planet, 1)
		planet.Model.Parent = Workspace
	end
	escape.Planet = planet
	local body = escape.Body
	if body then
		Commander.Place(body, PodCore.SeatRoot(Fall.CABIN))
		Commander.Clip(body, "PoseCommand", 0.55, 2, 0.05)
		holdShard(escape)
	end
end

-- Back out of the cabin, onto the dig.
local function goOut(escape: TEscape)
	if not escape.IsInside then return end
	escape.IsInside = false
	Look.Off()
	if escape.Cabin then dropPodRig.Destroy(escape.Cabin) end
	escape.Cabin = nil
	if escape.Planet then Planet.Destroy(escape.Planet) end
	escape.Planet = nil
	if escape.Model then escape.Model.Parent = nil end
end

-- The T-Rex's eye in the pit: the heap's skull end, where his head lies.
local function eyeOf(): (Vector3?, CFrame?)
	local heap = BossesCore.FindHeap()
	if not heap then return nil, nil end
	local frame = (heap.PrimaryPart :: BasePart).CFrame
	local skull = frame * CFrame.new(0, 2.2, BossesCore.HEAP_SIZE.Z * 0.42)
	return skull.Position, frame
end

local function outside(escape: TEscape, t: number): (Vector3, Vector3, number)
	local frame = escape.Args.Pod
	local pod = escape.Pod
	local podAt = if pod then pod.Frame.Position else frame.Position
	if t < T.LIFT then
		-- At its door as they climb in and it shuts.
		local u = ease(t / T.LIFT)
		local eye = frame * Vector3.new(3.5 - u * 1.5, 3.2 + u * 0.6, -15 + u * 2)
		return eye, frame.Position + UP * (4 + u * 0.5), 50
	elseif t < T.CUT_HIGH then
		-- Low on the floor off its side, looking up as it climbs on its fire.
		local u = ease(span(t, T.LIFT, T.CUT_HIGH))
		local eye = frame * Vector3.new(-16, 1.5, -18)
		return eye, podAt + UP * (4 + u * 10), 62 + u * 6
	end
	-- High over the dig, the pod climbing past.
	local u = ease(span(t, T.CUT_HIGH, T.CUT_INSIDE))
	local eye = frame.Position + Vector3.new(36, 120 + u * 80, 30)
	return eye, podAt:Lerp(frame.Position, 0.3 * (1 - u)), 60
end

local function inside(t: number): (Vector3, Vector3, number)
	local cabin = Fall.CABIN
	local head = (cabin * PodCore.SEAT).Position + UP * 1.2
	if t < T.CUT_FACE then
		-- Over the shoulder, out of the window at the planet, the shard's light in the foreground.
		local u = ease(span(t, T.CUT_INSIDE, T.CUT_FACE))
		local eye = head + cabin:VectorToWorldSpace(Vector3.new(0.9, 0.5 - u * 0.1, 1.6 - u * 0.3))
		local look = (cabin * CFrame.new(0, 3.5 - u * 2.5, -40)).Position
		return eye, look, 58
	end
	-- From the window's side, on their face lit green, the planet behind them.
	local u = ease(span(t, T.CUT_FACE, T.CUT_DIG))
	local eye = head + cabin:VectorToWorldSpace(Vector3.new(1.4 - u * 0.2, -0.1, -1.9 + u * 0.2))
	return eye, head - UP * 0.1, 46 - u * 4
end

local function dig(escape: TEscape, t: number): (Vector3, Vector3, number)
	local reyes = escape.Args.Reyes
	if t < T.CUT_PIT then
		-- Slowly in on the four in their crystals, nobody else there.
		local u = ease(span(t, T.CUT_DIG, T.CUT_PIT))
		local eye = reyes + Vector3.new(18 - u * 5, 6 - u * 1.5, 18 - u * 5)
		return eye, reyes + UP * (6 - u), 50
	end
	-- In the pit, low on the bones, in on the skull as the crystal beats and the eye lights.
	local eye, heap = eyeOf()
	if not eye or not heap then return reyes + Vector3.new(20, 8, 20), reyes, 50 end
	local u = ease(span(t, T.CUT_PIT, T.BLACK))
	local from = eye + heap.RightVector * (12 - u * 4) + UP * (3 - u) + heap.LookVector * 6
	return from, eye, 44 - u * 8
end

-- A frame of the escape; gives back the camera.
function Escape.Step(escape: TEscape, dt: number): (CFrame, number)
	escape.Clock += dt
	local t = escape.Clock
	local args = escape.Args
	local body = escape.Body
	local pod = escape.Pod
	if once(escape, "seat", podClips.CLIPS.GetIn.Seconds) and body then Commander.Clip(body, "Seat", 1, 0, 0.2) end
	if once(escape, "shut", T.SHUT) and pod then dropPodShow.Shut(pod, T.SHUT) end
	if once(escape, "lift", T.LIFT) and pod then
		dropPodShow.Lift(pod, T.LIFT + 0.5)
		escape.Shake = 1.4
		args.OnBeat("Lift")
	end
	if pod then dropPodShow.Step(pod, t, dt) end
	-- The commander rides in it: the copy goes with the pod's frame until the cut inside.
	if body and pod and not escape.IsInside then Commander.Place(body, PodCore.SeatRoot(pod.Frame)) end
	if t >= T.LIFT + 0.5 and t < T.CUT_INSIDE then escape.Shake = math.max(escape.Shake, 0.5) end

	if once(escape, "inside", T.CUT_INSIDE) then
		goInside(escape)
		args.OnBeat("Clear")
	end
	if once(escape, "say", T.SAY) then args.Say("<font color='#59FFAA'>We'll go back for them.</font>", 3.2) end
	if once(escape, "nod", T.NOD) and body then Commander.Kick(body, Commander.CHANNELS.HEAD, -2.4) end
	if once(escape, "turn", T.TURN) and body then Commander.Kick(body, Commander.CHANNELS.ARM_L, 1.8) end
	if once(escape, "dig", T.CUT_DIG) then goOut(escape) end
	if once(escape, "knock", T.KNOCK) then args.OnBeat("Knock") end
	if once(escape, "beat", T.BEAT) then args.OnBeat("Beat") end
	if once(escape, "eye", T.EYE) then
		local eye = eyeOf()
		if eye then
			local part = Instance.new("Part")
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
			part.Transparency = 1
			part.Size = Vector3.one * 0.2
			part.CFrame = CFrame.new(eye)
			local light = Instance.new("PointLight")
			light.Color = TutorialCore.GREEN
			light.Range = 12
			light.Brightness = Tune.EYE_FLASH
			light.Shadows = false
			light.Parent = part
			part.Parent = Workspace
			escape.EyeLight = light
		end
		args.OnBeat("Eye")
	end
	local eyeLight = escape.EyeLight
	if eyeLight then eyeLight.Brightness = Tune.EYE_HELD + (eyeLight.Brightness - Tune.EYE_HELD) * math.exp(-dt * 3) end
	if once(escape, "black", T.BLACK) then Overlay.Black(escape.Overlay, 1, 1.6) end
	if once(escape, "results", T.RESULTS) then args.OnBeat("Results") end

	local eye, look, fov
	if t < T.CUT_INSIDE then
		eye, look, fov = outside(escape, t)
	elseif t < T.CUT_DIG then
		eye, look, fov = inside(t)
	else
		eye, look, fov = dig(escape, t)
	end
	if body and (t < T.CUT_DIG) then Commander.Step(body, dt) end
	upgradePodFx.Step(1)
	meteorFx.Step(1)
	Overlay.Step(escape.Overlay, dt)
	escape.Shake = math.max(0, escape.Shake - dt * 1.2)
	local frame = CFrame.lookAt(eye, look) * shake(t, escape.Shake)
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	return frame, fov
end

function Escape.Destroy(escape: TEscape)
	goOut(escape)
	if escape.Pod then dropPodShow.Destroy(escape.Pod) end
	escape.Pod = nil
	if escape.Model then escape.Model:Destroy() end
	if escape.EyeLight then (escape.EyeLight.Parent :: Instance):Destroy() end
	escape.Overlay.Destroy()
end

return Escape
