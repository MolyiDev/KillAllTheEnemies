-- The Core's ending as this client watches it (BossController's GiantShattered begins it at his last hit; DeepService/TheEnd is its
-- server side, on the same seconds): the camera, the bars and the dark, the HUD out of it and the music with it. What is seen of him
-- is Utils/shatteredShow's and GiantHands', which go on whether or not this client still watches. Held to skip, it hands this client
-- its own view back and the ending goes on round them: the server holds everybody safe until it is over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local CutsceneController = require(script.Parent.Parent.CutsceneController)
local clearView = require(script.Parent.Parent.Parent.Utils.clearView)
local giantEnding = require(script.Parent.Parent.Parent.Utils.giantEnding)
local MapParts = require(script.Parent.Parent.Parent.Utils.coreLava.MapParts)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)

local GiantEnd = {}

local create, source = vide.create, vide.source
local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- The picture is dark this long as the light goes out, the squad stood before him under it, and opens over that.
	DARK = 0.3,
	OPENS = 0.35,
	-- It closes on the sky, and the player's own view opens.
	CLOSES_AT = 22.8,
	CLOSES = 0.6,
	SKIP_CLOSES = 0.3,
	OPENS_AFTER = 0.8,
	BARS = 0.1,
	BARS_SECONDS = 0.6,
	-- The hand back looks at where he stood, this high.
	LOOK_HEIGHT = 6,
	-- How hard each beat knocks the view (clock, jolt), and how fast that dies away.
	JOLTS = table.freeze({ { 1.8, 0.5 }, { 1.9, 0.45 }, { 5, 0.3 }, { 8.8, 1.4 }, { 11.95, 0.55 }, { 15.5, 0.22 } }),
	JOLT_DECAY = 1.5,
	JOLT_FOV = 7,
	-- He strains to hold all of the map's light: the view shakes with him, more and more.
	STRAIN_FROM = 6,
	STRAIN_TO = 8.2,
	STRAIN = 0.42,
	DRIFT_DEGREES = 0.5,
	-- A post of the map is taken out where it stands so near the eye or the line from it. The map's Posts are its unseen boxes; what is
	-- seen is the model all of which stands so near one.
	POST_EYE = 12,
	POST_LINE = 2.5,
	POST_WIDE = 4,
	-- The line is looked at every so many studs, each move of the camera in so many places.
	POST_STUDS = 4,
	POST_PLACES = 3,
	-- The music goes with him, is out altogether as it goes dark, and comes back under the sky.
	MUSIC_LOW = 0.15,
	MUSIC_OUT_AT = 7.9,
	MUSIC_BACK_AT = 17.5,
	MUSIC_BACK_SECONDS = 3,
})

-- A key of a shot: seconds of his End, the eye and what it looks at in his own frame (ahead of him +Z, his left +X), degrees.
type TKey = { At: number, Eye: Vector3, Look: Vector3, Fov: number }
local V = Vector3.new
local function key(at: number, eye: Vector3, look: Vector3, fov: number): TKey
	return { At = at, Eye = eye, Look = look, Fov = fov }
end
-- One move each: over the squad's heads up to him, whole; the burst from far; his core alone and its fall; the sky.
local SHOTS: { { TKey } } = {
	{
		key(0, V(9, 8, 68), V(0, 15, 3), 64),
		key(2, V(8, 8.5, 66), V(0, 14, 4), 63),
		key(4.6, V(5, 9, 62), V(0, 20, 3), 62),
		key(6.4, V(2, 9.5, 58), V(0, 25, 3), 60),
		key(8.8, V(0.5, 10, 53), V(0, 26, 3), 56),
	},
	{
		key(8.8, V(-22, 26, 80), V(0, 23, 0), 62),
		key(9.6, V(-25, 29, 86), V(0, 22, 0), 66),
		key(11.2, V(-29, 32, 90), V(0, 19, 2), 64),
		key(12.3, V(-31, 33, 91), V(0, 14, 4), 62),
	},
	{
		key(12.3, V(11, 17, 40), V(0, 21, 1.5), 42),
		key(13.6, V(9, 16.5, 37), V(0, 20.4, 1.5), 39),
		key(14.7, V(7.5, 16, 35), V(0, 18.6, 1.5), 38),
		key(15.15, V(7.3, 15.8, 34.6), V(0, 10, 1.5), 40),
		key(15.6, V(7.1, 15.5, 34.4), V(0, 1.5, 1.5), 42),
		key(17, V(6, 15, 34), V(0, 0.5, 1.5), 42),
	},
}
local SKY: { TKey } = {
	key(17, V(3, 7, 52), V(0, 12, 0), 66),
	key(18.6, V(2, 7, 53), V(-2, 34, -8), 69),
	key(23.3, V(1, 7, 54), V(-4, 54, -16), 72),
}

export type TRoof = { At: Vector3, Radius: number }
type TScene = {
	Frame: CFrame,
	Shots: { { TKey } },
	StartedAt: number,
	SkippedAt: number?,
	Shot: number,
	Jolt: number,
	Jolted: number,
	IsMusicOut: boolean,
	IsMusicBack: boolean,
	View: clearView.TView,
	Sight: clearView.TShot,
}

local scene: TScene? = nil
local endedAt = 0
local isUp = source(false)
local black = source(0)
local bars = source(0)
local isMounted = false

local function overlay()
	local function bar(isTop: boolean)
		return create("Frame")({
			Name = if isTop then "Top" else "Bottom",
			AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
			Position = UDim2.fromScale(0, if isTop then 0 else 1),
			Size = function()
				return UDim2.fromScale(1, bars())
			end,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
		})
	end
	return create("ScreenGui")({
		Name = "GiantEnd",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 50,
		Enabled = isUp,
		bar(true),
		bar(false),
		create("Frame")({
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = function()
				return 1 - black()
			end,
			BorderSizePixel = 0,
			ZIndex = 2,
		}),
	})
end

-- Its screen, made ahead.
function GiantEnd.Warm()
	if isMounted then return end
	isMounted = true
	vide.mount(overlay, LocalPlayer:WaitForChild("PlayerGui"))
end

-- This client watches it, camera and all.
function GiantEnd.IsOn(): boolean
	return scene ~= nil
end

-- ============================== The camera ==============================

-- Through `a` and `b` at `at`, on a curve that also knows the keys before and after them and goes at the keys' own times.
local function through(
	before: Vector3,
	beforeAt: number,
	a: Vector3,
	aAt: number,
	b: Vector3,
	bAt: number,
	after: Vector3,
	afterAt: number,
	at: number
): Vector3
	local span = bAt - aAt
	local u = math.clamp((at - aAt) / span, 0, 1)
	local leaves = if aAt > beforeAt then (b - before) / (bAt - beforeAt) else Vector3.zero
	local lands = if afterAt > bAt then (after - a) / (afterAt - aAt) else Vector3.zero
	local u2, u3 = u * u, u * u * u
	return a * (2 * u3 - 3 * u2 + 1)
		+ leaves * span * (u3 - 2 * u2 + u)
		+ b * (3 * u2 - 2 * u3)
		+ lands * span * (u3 - u2)
end

local function evaluate(shot: { TKey }, at: number): (Vector3, Vector3, number)
	for index = 1, #shot - 1 do
		local a, b = shot[index], shot[index + 1]
		if at >= b.At and index < #shot - 1 then continue end
		local before, after = shot[index - 1] or a, shot[index + 2] or b
		local eye = through(before.Eye, before.At, a.Eye, a.At, b.Eye, b.At, after.Eye, after.At, at)
		local look = through(before.Look, before.At, a.Look, a.At, b.Look, b.At, after.Look, after.At, at)
		return eye, look, a.Fov + (b.Fov - a.Fov) * math.clamp((at - a.At) / (b.At - a.At), 0, 1)
	end
	return shot[1].Eye, shot[1].Look, shot[1].Fov
end

-- All of `model` is round `at`: a lantern or a needle of rock, and never what a post is only a part of.
local function standsAt(model: Instance, at: Vector3): boolean
	local hasAny = false
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		hasAny = true
		if ((part.Position - at) * Vector3.new(1, 0, 1)).Magnitude > Tune.POST_WIDE then return false end
	end
	return hasAny
end

-- The whole map is seen through these shots: its webs, and the posts in the way of any of them, are out of this client's world till it is over.
local function takeOut(frame: CFrame, shots: { { TKey } })
	local arena = Workspace:FindFirstChild("Arena")
	local silk = if arena then arena:FindFirstChild("Silk") else nil
	if silk then MapParts.Out(GiantEnd, silk) end
	local posts = if arena then arena:FindFirstChild("Posts") else nil
	local island = if arena then arena:FindFirstChild("Island") else nil
	if not posts or not island then return end

	local eyes: { Vector3 }, line: { Vector3 } = {}, {}
	for _, shot in shots do
		for index = 1, #shot - 1 do
			for place = 0, Tune.POST_PLACES do
				local at = shot[index].At + (shot[index + 1].At - shot[index].At) * place / Tune.POST_PLACES
				local eye, look = evaluate(shot, at)
				table.insert(eyes, frame * eye)
				local count = math.ceil((look - eye).Magnitude / Tune.POST_STUDS)
				for step = 1, count - 1 do
					table.insert(line, frame * eye:Lerp(look, step / count))
				end
			end
		end
	end
	local inWay: { Vector3 } = {}
	for _, part in posts:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local place, half = part.CFrame, part.Size / 2
		local function isNear(points: { Vector3 }, near: number): boolean
			for _, point in points do
				local off = (place:PointToObjectSpace(point):Abs() - half):Max(Vector3.zero)
				if off:Dot(off) < near * near then return true end
			end
			return false
		end
		if isNear(eyes, Tune.POST_EYE) or isNear(line, Tune.POST_LINE) then table.insert(inWay, part.Position) end
	end
	if #inWay == 0 then return end
	for _, model in island:GetChildren() do
		if not model:IsA("Model") then continue end
		for _, at in inWay do
			if not standsAt(model, at) then continue end
			MapParts.Out(GiantEnd, model)
			break
		end
	end
end

local function finish(one: TScene)
	scene = nil
	MapParts.Release(GiantEnd)
	clearView.Release(one.View, true)
	if not one.IsMusicBack then MusicController.Duck(1, Tune.MUSIC_BACK_SECONDS) end
	CameraController.Script(nil, one.Frame.Position + Vector3.yAxis * Tune.LOOK_HEIGHT)
	CutsceneController.End()
	UiFade.Cut(false)
	endedAt = os.clock()
end

local function cameraStep(dt: number): (CFrame, number)
	local one = scene
	local camera = Workspace.CurrentCamera
	if not one then return camera.CFrame, camera.FieldOfView end
	local clock = TimeCore.GameClock - one.StartedAt

	for index = one.Jolted + 1, #Tune.JOLTS do
		local beat = Tune.JOLTS[index]
		if clock < beat[1] then break end
		one.Jolted = index
		one.Jolt = math.max(one.Jolt, beat[2])
	end
	if not one.IsMusicOut and clock >= Tune.MUSIC_OUT_AT then
		one.IsMusicOut = true
		MusicController.Duck(0, 0.3)
	elseif not one.IsMusicBack and clock >= Tune.MUSIC_BACK_AT then
		one.IsMusicBack = true
		MusicController.Duck(1, Tune.MUSIC_BACK_SECONDS)
	end
	if clock > Tune.STRAIN_FROM and clock < Tune.STRAIN_TO then
		local share = (clock - Tune.STRAIN_FROM) / (Tune.STRAIN_TO - Tune.STRAIN_FROM)
		one.Jolt = math.max(one.Jolt, Tune.STRAIN * share)
	end
	one.Jolt = math.max(one.Jolt - dt * Tune.JOLT_DECAY, 0)

	bars(Tune.BARS * (1 - (1 - math.clamp(clock / Tune.BARS_SECONDS, 0, 1)) ^ 3))
	local dark = 1 - math.clamp((clock - Tune.DARK) / Tune.OPENS, 0, 1)
	dark = math.max(dark, math.clamp((clock - Tune.CLOSES_AT) / Tune.CLOSES, 0, 1))
	local skippedAt = one.SkippedAt
	if skippedAt then dark = math.max(dark, math.clamp((os.clock() - skippedAt) / Tune.SKIP_CLOSES, 0, 1)) end
	black(dark)

	local number = 1
	for index, shot in one.Shots do
		if clock >= shot[1].At then number = index end
	end
	local eye, look, fov = evaluate(one.Shots[number], clock)
	local lookAt = one.Frame:PointToWorldSpace(look)
	local eyeAt = clearView.Eye(lookAt, one.Frame:PointToWorldSpace(eye), one.Sight.FloorY)
	one.Sight.Eye = eyeAt
	one.Sight.Subjects[1] = lookAt
	clearView.Step(one.View, one.Sight, dt, number ~= one.Shot)
	one.Shot = number

	local now = os.clock()
	local wander = Tune.DRIFT_DEGREES
	local drift = CFrame.Angles(
		math.rad(math.noise(now * 0.6, 1.3) * wander),
		math.rad(math.noise(now * 0.5, 7.1) * wander),
		math.rad(math.noise(now * 0.4, 3.7) * wander / 2)
	)
	local jolt = one.Jolt * one.Jolt
	local kick = CFrame.new((math.random() - 0.5) * jolt * 0.5, (math.random() - 0.5) * jolt * 0.5, 0)
		* CFrame.Angles((math.random() - 0.5) * jolt * 0.05, (math.random() - 0.5) * jolt * 0.05, 0)

	if dark >= 1 and (skippedAt or clock > Tune.CLOSES_AT) then
		task.defer(function()
			if scene == one then finish(one) end
		end)
	end
	return CFrame.lookAt(eyeAt, lookAt) * drift * kick, fov + one.Jolt * Tune.JOLT_FOV
end

-- Once a frame: the player's own view opens again after it.
function GiantEnd.Step()
	if not isUp() or scene then return end
	local u = (os.clock() - endedAt) / Tune.OPENS_AFTER
	black(math.clamp(1 - u, 0, 1))
	bars(Tune.BARS * math.clamp(1 - u, 0, 1))
	if u >= 1 then isUp(false) end
end

-- ============================== Begun ==============================

-- `frame`: his Root's place, looking the way he looks; `roof` the hole in the map's roof, where it has one.
function GiantEnd.Begin(frame: CFrame, roof: TRoof?)
	-- (His ending as a scene has a lens of its own.)
	if scene or giantEnding.IsPlaying() then return end
	GiantEnd.Warm()
	local shots = table.clone(SHOTS)
	local sky = SKY
	if roof then
		local hole = frame:PointToObjectSpace(roof.At)
		-- Up from what is left of him to the hole over it.
		sky = {
			key(17, V(3, 7, 50), V(0, 12, 0), 66),
			key(18.8, V(-3, 6.5, 34), V(hole.X * 0.7, 48, hole.Z), 60),
			key(23.3, V(hole.X - 1, 6, 17), hole + V(0, 0, 2), 44),
		}
	end
	table.insert(shots, sky)
	local one: TScene = {
		Frame = frame,
		Shots = shots,
		StartedAt = TimeCore.GameClock,
		SkippedAt = nil,
		Shot = 0,
		Jolt = 0,
		Jolted = 0,
		IsMusicOut = false,
		IsMusicBack = false,
		View = clearView.new(0, false, false),
		Sight = { Eye = frame.Position, Subjects = {}, Reaches = { 0 }, FloorY = frame.Position.Y },
	}
	scene = one
	takeOut(frame, shots)
	-- Dark from this very frame: the light he was throwing goes out, and the squad is set before him under it.
	black(1)
	isUp(true)
	UiFade.Cut(true)
	MusicController.Duck(Tune.MUSIC_LOW, 0.2)
	CutsceneController.Begin(bars, function()
		one.SkippedAt = one.SkippedAt or os.clock()
	end)
	CameraController.Script(cameraStep)
end

-- The run is over or the map is itself again under it.
function GiantEnd.Stop()
	local one = scene
	if one then finish(one) end
end

return GiantEnd
