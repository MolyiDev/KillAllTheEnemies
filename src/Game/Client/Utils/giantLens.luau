-- A giant's scene as this client sees it (Shared's giantScenes): the lens through its keys, knocked by his blows, the scene's own light and grade. Whoever plays
-- one steps it with the scene's clock; nothing here knows what else the scene holds back.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local giantScenes = require(game:GetService("ReplicatedStorage").Shared.Utils.giantScenes)
local cameraPath = require(script.Parent.Parent.Parent.GlobalClient.Utils.cameraPath)
local clearView = require(script.Parent.clearView)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreLava = require(script.Parent.coreLava)
local giantClear = require(script.Parent.giantClear)
local giantLight = require(script.Parent.giantLight)
local giantNear = require(script.Parent.giantNear)
local giantSceneFx = require(script.Parent.giantSceneFx)
local giantStage = require(script.Parent.giantStage)
local MatchController = require(script.Parent.Parent.Controllers.MatchController)

local giantLens = {}

local playing = 0
local gliding = 0

local Tune = table.freeze({
	-- The black behind him: so far from the lens, past his back, and wider than any picture there.
	BACK_AWAY = 90,
	BACK_SIZE = Vector3.new(420, 280, 1),
	-- How a blow knocks the view, as every story scene has it (storyScene's Lens: a jolt is there at once and gone over about this long, on the real clock; all there
	-- are add up): the eye by so many studs for one so far off what it looks at, more from further off; the picture by so many degrees each way; its field of view.
	-- A body of his size: few wide swings, up and down more than across, and gone in a third of a second.
	JOLT_SECONDS = 0.13,
	JOLT_UP = 21,
	JOLT_ACROSS = 33,
	JOLT_GONE = 8,
	JOLT_STUDS = 0.35,
	JOLT_AT = 16,
	JOLT_TURN = 1.9,
	-- Never more of them at once than this.
	JOLT_MOST = 7.4,
	JOLT_ROLL = 0.4,
	JOLT_FOV = 5,
	JOLT_FOV_MOST = 1.3,
	-- A voice through the floor: so many degrees up and across at its most, so quick (radians a second).
	SWAY_UP = 1.5,
	SWAY_ACROSS = 0.8,
	SWAY_QUICK = 17,
	-- How much darker the picture is in the blink his eyes catch in.
	BLINK_DARK = 0.1,
	DRIFT_DEGREES = 6,
	-- What is left of the lava's light where it has run in to him (Drains).
	DRAINED = 0.06,
	-- Who stands small before him: from so near him to so far, no further to a side than this of the way ahead.
	BY_NEAR = 22,
	BY_FAR = 42,
	BY_SIDE = 1.1,
	-- A body so near the line from the lens to him, or so near the lens, is not drawn: nobody stands between.
	IN_WAY = 3.2,
	AT_LENS = 8,
	-- From his roar on, this long before his name: nobody nearer than this.
	AT_NAME = 17,
	NAME_BEFORE = 4,
	-- And is again once it is this much further off it.
	OUT_OF_WAY = 1.5,
	-- Inside the picture, corners and all: the cosine of the angle off its middle.
	IN_PICTURE = 0.45,
	-- From the player's own view onto a scene's first shot (Glide): over the heads of who stands before it by so much on the way; the way round to his front takes
	-- up to so long from right behind him; and nobody nearer than this meanwhile.
	GLIDE_LIFT = 4.5,
	GLIDE_OVER = 9,
	TAKES_OVER = 0.9,
	GLIDE_ROUND = 2.7,
	GLIDE_NEAR = 4.5,
	-- And as the blow lights the whole picture, everybody nearer than this is out of it.
	AT_BLOW = 26,
	-- How wide a body is there, past the picture's corner (radians).
	BODY_WIDE = 0.09,
	-- A side of him is taken where a body stands this near its line (the cosine of the angle at the lens).
	TAKEN = 0.955,
})

-- Where the player's own lens stood as the scene began, in his frame: its turn round him, how far out, how high; what it looked at.
type TFrom = { Turn: number, Out: number, High: number, Look: Vector3, Fov: number, Round: number }
type TLit = { Lamp: giantScenes.TLamp, Host: Attachment, Light: PointLight, Written: number }
export type TLens = {
	Light: giantLight.TLight?,
	Scene: giantScenes.TScene,
	Frame: CFrame,
	Bone: (name: string) -> CFrame?,
	Path: cameraPath.TPath,
	Follow: cameraPath.TFollow?,
	From: TFrom?,
	Shots: { { giantScenes.TKey } },
	IsCleared: boolean,
	Shot: number,
	-- The scene's jolts at their real seconds, and how many of them the place has answered.
	Jolts: { { number } },
	Jolted: number,
	-- Seconds since the scene began, its slow motion no slower.
	Real: number?,
	NextDim: number,
	NextBricks: number,
	Gui: ScreenGui,
	White: Frame,
	Stage: giantStage.TStage,
	Near: giantNear.TNear,
	Grade: ColorCorrectionEffect,
	Back: Part?,
	Lit: { TLit },
	Bodies: { TBody },
	Hidden: { boolean },
	View: clearView.TView,
	Sight: clearView.TShot,
}

-- A number of the scene's at `t`, eased from mark to mark.
local function at(marks: { { any } }, t: number): any
	if t <= marks[1][1] then return marks[1][2] end
	for index = 1, #marks - 1 do
		local a, b = marks[index], marks[index + 1]
		if t >= b[1] then continue end
		local u = (t - a[1]) / (b[1] - a[1])
		u = u * u * (3 - 2 * u)
		if typeof(a[2]) == "Color3" then return a[2]:Lerp(b[2], u) end
		return a[2] + (b[2] - a[2]) * u
	end
	return marks[#marks][2]
end

-- Somebody of the squad in a scene: where they stand, and how to put them out of the picture for as long as they are in its way.
export type TBody = { At: Vector3, Hide: (isHidden: boolean) -> () }

local FLAT = Vector3.new(1, 0, 1)
local MIRROR = Vector3.new(-1, 1, 1)

-- Who stands small before him, in his frame: the first of `places` (who watches) if they do, else the nearest that does.
local function whoIsBy(places: { Vector3 }): Vector3?
	local best, bestAway = nil, math.huge
	for index, place in places do
		local away = (place * FLAT).Magnitude
		if away < Tune.BY_NEAR or away > Tune.BY_FAR or math.abs(place.X) > place.Z * Tune.BY_SIDE then continue end
		if index == 1 then return place end
		if away < bestAway then
			best, bestAway = place, away
		end
	end
	return best
end

-- How many stand between `eye` and him (`look`), or nearly.
local function inWay(places: { Vector3 }, eye: Vector3, look: Vector3): number
	local count = 0
	local way = (look - eye).Unit
	for _, place in places do
		local to = place + Vector3.yAxis * 3 - eye
		if to.Unit:Dot(way) > Tune.TAKEN and to.Magnitude < (look - eye).Magnitude then
			count += 1
		end
	end
	return count
end

-- The scene's shots for a squad standing at `places`.
local function shotsFor(scene: giantScenes.TScene, places: { Vector3 }): { { giantScenes.TKey } }
	local by = whoIsBy(places)
	local last: giantScenes.TKey? = nil
	for _, keys in scene.Shots do
		for _, key in keys do
			if key.Turns then last = key end
		end
	end
	local isTurned = last ~= nil
		and inWay(places, last.Eye * MIRROR, last.Look * MIRROR) < inWay(places, last.Eye, last.Look)
	local shots = table.create(#scene.Shots)
	for shot, keys in scene.Shots do
		shots[shot] = table.create(#keys)
		for index, key in keys do
			local eye, look = key.Eye, key.Look
			local beside = key.Beside
			if beside and by then
				local away = (by * FLAT).Unit
				local side = Vector3.new(away.Z, 0, -away.X) * (if by.X > 0 then -1 else 1)
				eye = by + away * beside.Z + Vector3.yAxis * beside.Y + side * beside.X
			elseif key.Turns and isTurned then
				eye, look = eye * MIRROR, look * MIRROR
			end
			shots[shot][index] = { Time = key.Time, Eye = eye, Look = look, Fov = key.Fov, Roll = key.Roll }
		end
	end
	return shots
end

local function turnOf(place: Vector3): number
	return math.atan2(place.X, place.Z)
end

-- The player's own view, for a scene that goes on from it: round his pool, never through it.
local function fromView(scene: giantScenes.TScene, frame: CFrame, first: { giantScenes.TKey }): TFrom?
	local camera = Workspace.CurrentCamera
	if not scene.Glide or not camera then return nil end
	local eye = frame:PointToObjectSpace(camera.CFrame.Position)
	local way = frame:VectorToObjectSpace(camera.CFrame.LookVector)
	local out = (eye * FLAT).Magnitude
	if out < 1 then return nil end
	local turn = turnOf(eye) - turnOf(first[1].Eye)
	turn = (turn + math.pi) % (2 * math.pi) - math.pi
	return {
		Turn = turn,
		Out = out,
		High = eye.Y,
		Look = eye + way * out,
		Fov = camera.FieldOfView,
		Round = scene.Glide + (Tune.GLIDE_ROUND - scene.Glide) * math.clamp(math.abs(turn) / math.pi, 0, 1),
	}
end

-- How much of the way is still to go: it leaves at rest and comes in at rest.
local function leftOf(clock: number, seconds: number): number
	local u = math.clamp(clock / seconds, 0, 1)
	return 1 - u * u * u * (10 - 15 * u + 6 * u * u)
end

local function glided(from: TFrom, seconds: number, clock: number, eye: Vector3, look: Vector3, fov: number)
	local left, round = leftOf(clock, seconds), leftOf(clock, from.Round)
	local out = (eye * FLAT).Magnitude
	local turn = turnOf(eye) + from.Turn * round
	out += (from.Out - out) * left
	local high = eye.Y + (from.High - eye.Y) * left + Tune.GLIDE_LIFT * 4 * left * (1 - left)
	-- And over what stands round the pool, the further round the higher.
	high += Tune.GLIDE_OVER * math.min(math.abs(from.Turn) / math.pi, 1) * 4 * round * (1 - round)
	return Vector3.new(math.sin(turn) * out, high, math.cos(turn) * out),
		look:Lerp(from.Look, left),
		fov + (from.Fov - fov) * left
end

giantLens.At = at
-- What of him answers a knock of the view (its size): his own show's.
giantLens.OnKnock = function(_: number) end
-- How far off his face is while a scene keeps all that is loose behind it (its Clear), else 0.
giantLens.Clear = 0

-- A scene of a giant's is on, its lens close to him.
function giantLens.IsOn(): boolean
	return playing > 0
end

-- A scene is on that began with no cut: what was up in the fight goes out by itself.
function giantLens.IsGliding(): boolean
	return gliding > 0
end

-- The way a piece thrown from `from` goes in a scene: turned off the lens if it would come by nearer than `clear` (one right before it covers the picture).
function giantLens.Past(from: Vector3, velocity: Vector3, clear: number): Vector3
	if not giantLens.IsOn() then return velocity end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local nearest = math.huge
	for step = 1, 14 do
		local t = step * 0.1
		nearest = math.min(nearest, (from + velocity * t - Vector3.new(0, 35 * t * t, 0) - eye).Magnitude)
	end
	if nearest > clear then return velocity end
	local off = (from - eye) * Vector3.new(1, 0, 1)
	if off.Magnitude < 0.1 then return velocity end
	local toEye = velocity:Dot(off.Unit)
	return if toEye < 0 then velocity - off.Unit * 2 * toEye else velocity + off.Unit * 6
end

-- `frame`: his Root's place, looking the way he looks; `bone` where one of his bones is; `bodies` the squad, who watches first.
function giantLens.New(
	scene: giantScenes.TScene,
	frame: CFrame,
	bone: (name: string) -> CFrame?,
	instanceId: number,
	bodies: { TBody }
): TLens
	playing += 1
	coreLava.InScene(true)
	if scene.Dust then coreGiantLayers.Shade(scene.Dust) end
	-- What his light is, for all that is drawn of it from here on.
	giantScenes.LIGHT.Rays = scene.Hue or "Violet"
	giantSceneFx.Begin(frame, bone, giantScenes.LIGHT.Rays)
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "GiantScene"
	grade.Parent = Lighting
	local lit: { TLit } = {}
	for index, lamp in scene.Lamps do
		local host = Instance.new("Attachment")
		host.Name = `GiantSceneLamp{index}`
		local light = Instance.new("PointLight")
		light.Color = if lamp.Color == giantScenes.BLAZE then giantScenes.Blaze() else lamp.Color
		light.Range, light.Brightness, light.Shadows = lamp.Range, 0, false
		light.Parent = host
		host.Parent = Workspace.Terrain
		host.WorldPosition = frame * lamp.Offset
		table.insert(lit, { Lamp = lamp, Host = host, Light = light, Written = 0 })
	end
	local places = table.create(#bodies)
	for index, body in bodies do
		places[index] = frame:PointToObjectSpace(body.At)
	end
	local jolts = table.create(#scene.Jolts)
	for index, jolt in scene.Jolts do
		jolts[index] = { giantScenes.RealAt(scene, jolt[1]), jolt[2] }
	end
	-- The light of a blow, over the picture and under its bars.
	local gui = Instance.new("ScreenGui")
	gui.Name = "GiantLens"
	gui.ScreenInsets, gui.ResetOnSpawn, gui.DisplayOrder = Enum.ScreenInsets.None, false, 5
	local white = Instance.new("Frame")
	white.BackgroundColor3, white.BackgroundTransparency, white.BorderSizePixel = Color3.new(1, 1, 1), 1, 0
	white.Size = UDim2.fromScale(1, 1)
	white.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local shots = shotsFor(scene, places)
	if scene.Glide then
		gliding += 1
	end
	if scene.TakesOut and not scene.Glide then giantClear.Take(frame, shots) end
	return {
		Scene = scene,
		Light = giantLight.New(scene, MatchController.MapName, frame),
		Bodies = bodies,
		Hidden = table.create(#bodies, false),
		Frame = frame,
		Bone = bone,
		Path = cameraPath.new(shots :: any),
		Follow = nil,
		Shots = shots,
		IsCleared = scene.Glide == nil,
		From = fromView(scene, frame, shots[1]),
		Shot = 0,
		Jolts = jolts,
		Jolted = 0,
		Real = nil,
		NextDim = 1,
		NextBricks = 1,
		Gui = gui,
		White = white,
		Stage = giantStage.New(scene, frame),
		Near = giantNear.New(),
		Grade = grade,
		Lit = lit,
		View = clearView.new(instanceId, true, false),
		Sight = { Eye = frame.Position, Subjects = {}, Reaches = { 0 }, FloorY = frame.Position.Y },
	}
end

-- Nobody's body between the lens and him: his Heart, his face and what the lens is on.
local function clearBodies(
	lens: TLens,
	eye: Vector3,
	look: Vector3,
	isCut: boolean,
	atLens: number,
	isGliding: boolean,
	isWide: boolean,
	fov: number
)
	local heart, head = lens.Bone("Heart"), lens.Bone("Head")
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(16, 9)
	local corner = math.tan(math.rad(fov) / 2) * math.sqrt(1 + (size.X / math.max(size.Y, 1)) ^ 2)
	local inPicture = math.cos(math.min(math.atan(corner) + Tune.BODY_WIDE, 1.5))
	local marks = { look, if heart then heart.Position else look, if head then head.Position else look }
	for index, body in lens.Bodies do
		local chest = body.At + Vector3.yAxis * 3
		local nearest = (chest - eye).Magnitude - atLens + Tune.IN_WAY
		for _, mark in marks do
			local way = mark - eye
			local u = math.clamp((chest - eye):Dot(way) / math.max(way:Dot(way), 1e-3), 0, 1)
			nearest = math.min(nearest, (eye + way * u - chest).Magnitude)
		end
		local isIn = nearest < Tune.IN_WAY + (if lens.Hidden[index] then Tune.OUT_OF_WAY else 0)
		-- With no cut to go on, one is out of it only as the lens is over them, or once they are out of the picture.
		-- (And stays out: the lens draws back past them.)
		if isGliding and not lens.Hidden[index] then
			local away = (chest - eye).Magnitude
			isIn = away < Tune.GLIDE_NEAR
				or (
					(if isWide then away < Tune.AT_BLOW else isIn)
					and (chest - eye).Unit:Dot((look - eye).Unit) < inPicture
				)
		end
		-- (Back only once the scene is at his name: the lens still moves.)
		if isWide and (isGliding or atLens == Tune.AT_BLOW) and lens.Hidden[index] then continue end
		if isIn == lens.Hidden[index] then continue end
		-- Nobody comes back in the middle of a picture: on a cut, or once they are out of it.
		if not isIn and not isCut and (chest - eye).Unit:Dot((look - eye).Unit) > Tune.IN_PICTURE then continue end
		lens.Hidden[index] = isIn
		body.Hide(isIn)
	end
end

-- How dark it is round his eyes as they catch: the T-Rex's blink, with his line of light alone (giantScenes.LIGHT.Star).
local function darkOf(scene: giantScenes.TScene, clock: number): number
	local blink = scene.Blink
	return if blink and giantScenes.LIGHT.Star == "Line" then at(blink, clock) else 0
end

-- Black behind him, square to the lens and past all of him.
local function stepBack(lens: TLens, frame: CFrame, clock: number)
	local backs = lens.Scene.Backs
	local shown = math.max(if backs then at(backs, clock) else 0, darkOf(lens.Scene, clock))
	shown = math.round(shown * 16) / 16
	local part = lens.Back
	if shown <= 0 then
		if part then part:Destroy() end
		lens.Back = nil
		return
	end
	if not part then
		part = Instance.new("Part")
		part.Name = "GiantSceneDark"
		part.Size = Tune.BACK_SIZE
		part.Color = Color3.new()
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Parent = Workspace.Terrain
		lens.Back = part
	end
	local back = part :: Part
	back.CFrame = frame * CFrame.new(0, 0, -Tune.BACK_AWAY)
	if back.Transparency ~= 1 - shown then back.Transparency = 1 - shown end
end

-- The lens at `clock` of the scene, `dt` real seconds on: what the camera shows, and its field of view.
function giantLens.Step(lens: TLens, clock: number, dt: number): (CFrame, number)
	local scene = lens.Scene
	local follow = lens.Follow
	if not follow then
		local first = lens.Path.Shots[1]
		follow = cameraPath.From(first.Eye.Values[1], first.Look.Values[1], first.Fov.Values[1], clock)
		lens.Follow = follow
	end
	cameraPath.Step(lens.Path, follow, clock)

	local real = giantScenes.RealAt(scene, clock)
	local kept = scene.Clear
	local face = if kept and clock >= kept[1] and clock < kept[2] then lens.Bone("Head") else nil
	giantLens.Clear = if face then (face.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude else 0
	-- A blow shakes the view as fast in slow motion as out of it.
	local passed = if lens.Real then lens.Real + dt else real
	lens.Real = passed
	local jolt, up, across = 0, 0, 0
	for index, one in lens.Jolts do
		local age = (passed - one[1]) / Tune.JOLT_SECONDS
		if age < 0 then break end
		if age < Tune.JOLT_GONE then
			local size, since = one[2] * math.exp(-age), passed - one[1]
			jolt += size
			-- Each from its own first swing: up, and to the other side than the one before it.
			up += size * math.abs(math.sin(since * Tune.JOLT_UP))
			across += size * math.sin(since * Tune.JOLT_ACROSS) * (if index % 2 == 0 then 1 else -1)
		end
		if index <= lens.Jolted then continue end
		lens.Jolted = index
		giantStage.Knock(lens.Stage, one[2], giantLens.Clear)
		giantLens.OnKnock(one[2])
	end
	local held = if jolt > Tune.JOLT_MOST then Tune.JOLT_MOST / jolt else 1
	jolt, up, across = jolt * held, up * held, across * held
	for index = lens.NextDim, #(scene.Dims or {}) do
		local dim = (scene.Dims :: { { number } })[index]
		if clock < dim[1] then break end
		lens.NextDim = index + 1
		-- A fourth word: from his Heart outward.
		local heart = if dim[4] then lens.Bone("Heart") else nil
		coreLava.Dim(dim[2], dim[3], if heart then heart.Position else nil)
	end
	-- With no cut to go on, the webs and the posts in the way go in the light of the blow that would throw them down.
	local isBlown = not lens.IsCleared and clock >= (scene.Alone or 0)
	if isBlown then
		lens.IsCleared = true
		if scene.TakesOut then giantClear.Take(lens.Frame, lens.Shots, true) end
	end
	local drains = scene.Drains
	if drains then
		local reach = at(drains, clock)
		coreLava.Drain(lens.Frame.Position, math.round(reach), Tune.DRAINED)
	end
	local bricks = (scene.Bricks or {})[lens.NextBricks]
	if bricks and clock >= bricks.At then
		lens.NextBricks += 1
		coreLava.Bricks(bricks.IsOn, bricks.Seconds)
	end
	local whites = scene.White
	if whites then
		local clear = 1 - math.round(at(whites, clock) * 50) / 50
		if math.abs(lens.White.BackgroundTransparency - clear) > 1e-4 then lens.White.BackgroundTransparency = clear end
	end

	local dark = darkOf(scene, clock)
	local grade = lens.Grade
	-- With no cut to come on with, its own light comes over the place's.
	local over = if scene.Glide then 1 - leftOf(clock, Tune.TAKES_OVER) else 1
	grade.Saturation, grade.Contrast = at(scene.Saturation, clock) * over, at(scene.Contrast, clock) * over
	grade.Brightness = at(scene.Brightness, clock) * over - Tune.BLINK_DARK * dark
	grade.TintColor = Color3.new(1, 1, 1):Lerp(at(scene.Tint, clock), over)
	for _, one in lens.Lit do
		local name = one.Lamp.Bone
		local bone = if name then lens.Bone(name) else nil
		if bone then one.Host.WorldPosition = bone * one.Lamp.Offset end
		-- In the blink only his eyes light him.
		local share = if name == "Head" then 1 else 1 - dark
		local lit = math.round(at(one.Lamp.Lit, clock) * share * over * 50) / 50
		if lit ~= one.Written then
			one.Written = lit
			one.Light.Brightness = lit
		end
	end

	giantSceneFx.Step(clock)
	if lens.Light then giantLight.Step(lens.Light, clock, dt) end

	local ownEye, ownLook, ownFov = follow.Eye, follow.Look, follow.Fov
	local from = lens.From
	if from and scene.Glide then
		if clock < from.Round then
			ownEye, ownLook, ownFov = glided(from, scene.Glide, clock, ownEye, ownLook, ownFov)
		else
			lens.From = nil
		end
	end
	local look = lens.Frame * ownLook
	local sight = lens.Sight
	local eye = clearView.Eye(look, lens.Frame * ownEye, sight.FloorY)
	sight.Eye, sight.Subjects[1] = eye, look
	clearView.Step(lens.View, sight, dt, follow.Shot ~= lens.Shot)
	-- Where the lens draws back through where the squad stands and a blow goes off in its way (TakesOut), all of them are cleared, and for good; elsewhere
	-- somebody standing small in the picture is how great he is.
	local isWide = scene.Glide ~= nil and scene.TakesOut == true
	clearBodies(
		lens,
		eye,
		look,
		follow.Shot ~= lens.Shot,
		if isBlown and isWide
			then Tune.AT_BLOW
			elseif clock > (scene.Alone or scene.TitleAt - Tune.NAME_BEFORE) then Tune.AT_NAME
			else Tune.AT_LENS,
		scene.Glide ~= nil
			and not isBlown
			and clock < (if isWide then scene.TitleAt - Tune.NAME_BEFORE else scene.Glide),
		isWide,
		ownFov
	)
	lens.Shot = follow.Shot

	local now = os.clock()
	local wander = at(scene.Handheld, clock) * Tune.DRIFT_DEGREES
	local drift = CFrame.Angles(
		math.rad(math.noise(now * 0.7, 1.3) * wander),
		math.rad(math.noise(now * 0.6, 7.1) * wander),
		math.rad(math.noise(now * 0.5, 3.7) * wander / 2)
	)
	-- From further off by more, so the picture moves as much. Up, never down: it lies low, and what it lies over would stand before it.
	local far = Tune.JOLT_STUDS * (look - eye).Magnitude / Tune.JOLT_AT
	local view = CFrame.lookAt(eye, look)
	local knocked = eye + view.RightVector * across * 0.5 * far + Vector3.yAxis * up * far
	local turn = math.rad(Tune.JOLT_TURN)
	-- Up and tipped down with it, or the one takes the other back: 1 is some 2 degrees of the view, a fiftieth of the picture.
	local kick = CFrame.Angles(-up * turn, across * 0.5 * turn, across * math.rad(Tune.JOLT_ROLL))
	local sways = scene.Sway
	if sways then
		local sway = at(sways, clock)
		local much = sway * (0.8 + 0.2 * math.sin(passed * 2.3))
		kick *= CFrame.Angles(
			math.rad(Tune.SWAY_UP * much) * math.sin(passed * Tune.SWAY_QUICK),
			math.rad(Tune.SWAY_ACROSS * much) * math.sin(passed * Tune.SWAY_QUICK * 0.61 + 1),
			0
		)
	end
	local frame = CFrame.lookAt(knocked, look) * CFrame.Angles(0, 0, math.rad(follow.Roll)) * drift * kick
	stepBack(lens, frame, clock)
	giantStage.Step(lens.Stage, lens.Frame, clock, real, dt, frame)
	giantClear.Step(dt)
	giantNear.Step(lens.Near, frame.Position)
	giantSceneFx.StepLines(frame)
	return frame, ownFov + math.min(jolt, Tune.JOLT_FOV_MOST) * Tune.JOLT_FOV
end

-- The scene is over: its light and its grade go, and what stood in the way is whole again.
function giantLens.Release(lens: TLens)
	playing -= 1
	if lens.Scene.Glide then
		gliding -= 1
	end
	if playing <= 0 then coreLava.InScene(false) end
	giantSceneFx.End()
	if lens.Scene.TakesOut then giantClear.Release() end
	if lens.Scene.Dust then coreGiantLayers.Shade(nil) end
	if lens.Light then giantLight.Release(lens.Light) end
	giantStage.End(lens.Stage)
	giantNear.Release(lens.Near)
	lens.Gui:Destroy()
	-- Cut short in the dark, the map has its light back.
	giantLens.Clear = 0
	if lens.Scene.Dims or lens.Scene.Drains then coreLava.Dim(1, 0) end
	lens.Grade:Destroy()
	if lens.Back then lens.Back:Destroy() end
	for _, one in lens.Lit do
		one.Host:Destroy()
	end
	for index, body in lens.Bodies do
		if lens.Hidden[index] then body.Hide(false) end
	end
	clearView.Release(lens.View, true)
end

return giantLens
