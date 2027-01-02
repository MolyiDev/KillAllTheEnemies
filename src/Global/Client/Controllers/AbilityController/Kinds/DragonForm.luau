-- Dragon Form as every client sees it (Utils/dragonFormShow draws each one, dragonFormFx what it throws, dragonBody the
-- dragon). The caster's own client flies their body: along DragonFormCore's arc as they leap and change, steered through
-- the pass, lower under a roof and down early before a wall or the map's edge, then walked by the stick as heavily as the
-- dragon turns; it tells the server how it stands ten times a second and when its hands came down. Everybody else's is drawn
-- from where their body is and what the server passes on (Moved), so one who comes in late sees the dragon as it is.
-- While it lasts the caster's view goes with the dragon (CameraController.Ride: out of first person and back in after), their
-- gun is put by, and the fire button and the breath's own key both breathe for as long as they are held.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local DragonHint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DragonHint)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local bodyView = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyView)
local dragonFireFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonFireFx)
local dragonFormBack = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonFormBack)
local dragonFormFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonFormFx)
local dragonFormShow = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonFormShow)
local floorMap = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.floorMap)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local springStep = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.springStep)
local worldParams = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.worldParams)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Steer = require(script.Parent.Parent.Steer)
local DragonFormCore = require(ReplicatedStorage.GlobalShared.Core.DragonFormCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkForm = NetworkClasses.Server.DragonForm
local ClientNetworkForm = NetworkClasses.Client.DragonForm

local Back = DragonFormCore.Back
local Beats = DragonFormCore.Beats
local Flags = DragonFormCore.Flags
local FormTune = DragonFormCore.Tune
local smooth = DragonFormCore.Smooth
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local EMPOWERED_KINDS = table.freeze({ FireTornado = true })

local Tune = table.freeze({
	-- An avatar's root over its feet.
	STAND = 3,
	-- Its flame over, the roar it left with dies away over this (seconds).
	ROAR_AWAY = 1.1,
	-- The floor is looked for this far under a body, and a roof this far over it.
	FLOOR_REACH = 80,
	FLOOR_UP = 2,
	ROOF_REACH = 80,
	-- In the air the floor under it is followed this fast (a second), the higher of the one under it and the one AHEAD studs on:
	-- it rises over a ledge before it is there, and never bobs over every stone.
	FLOOR_RATE = 5,
	FLOOR_AHEAD = 14,
	-- How fast its room overhead is taken in, looked for this often.
	LIFT_RATE = 2.2,
	LIFT_SECONDS = 0.1,
	-- The root is flown onto its path at this pull a second, and the path waits for a root held back further than SLACK (a
	-- wall).
	PULL = 11,
	SLACK = 4,
	-- And it is drawn no further than this off the root.
	OFF_ROOT = 1.5,
	-- What is open ahead of it is looked for this often, as far as it takes to come down and ROOM more, its own head before the
	-- wall: along the way it will really turn, in legs of LEG seconds (LEG_LEAST studs or more), and in one from where it has
	-- turned to within STRAIGHT of its way (each leg is two rays). Its cruising height is looked along, and UNDER it; the floor
	-- each FLOOR_STEP studs.
	AHEAD_SECONDS = 0.08,
	LEG = 0.35,
	LEG_LEAST = 6,
	STRAIGHT = math.rad(3),
	FLOOR_STEP = 23,
	ROOM = 16,
	UNDER = 5,
	-- It lets go of the air at the last of its beats that still leaves that room, this long before it would be too late; found
	-- too late SHUT_LOOKS times running (a glance at a wall is no way into it).
	LATEST = 0.25,
	SHUT_LOOKS = 2,
	-- Where there is less room than coming down takes it goes the whole way slower, its pace eased to that by a spring at this
	-- rate, and never faster than it could brake from at BRAKE studs a second each second.
	EASE_RATE = 4,
	BRAKE = 60,
	-- A step of floor this far under the last is an edge it does not fly out over.
	EDGE = 45,
	-- Pressed in the air, this far over the floor or more, it is let down over LAG_SECONDS; it is off the floor for its legs this
	-- far over it.
	LAG_LEAST = 0.3,
	LAG_SECONDS = 0.5,
	CLEAR = 1.6,
	-- The range's edge is looked for in steps of this.
	WITHIN_STEP = 6,
	-- On its feet, its head reaches this far ahead of its middle: it goes along a wall that near instead of into it, and gives
	-- ground, up to BACK_OFF studs a second, where its turn would put its head in one.
	CHEST_ROOM = 13,
	BACK_EASE = 2,
	BACK_OFF = 7,
	CHEST_UP = 5,
	-- Flown, it heads for what is this far off under the crosshair, or beside the lens it would fly past it.
	AIM_FAR = 78,
	AIM_NEAR = 12,
	-- One the server never says it took (the match stopped, its caster down, the meter short as the press came in) is over this long
	-- after the press, still in its leap; as long as a Fire Breath waits, which no ping anybody plays with comes to.
	CONFIRM = 1.2,
	-- The hint: this long on its feet at most.
	HINT_SECONDS = 6,
	-- On its way back the view opens as its wings do and closes as they come down on their feet, a push down on the view's own
	-- spring with a small shake on it.
	BACK_OPENS = 0.32 * Back.SLOWER,
	BACK_LANDS = 0.98 * Back.SLOWER,
	BACK_FOV = 4,
	BACK_FOV_SECONDS = 0.45,
	BACK_SHAKE = table.freeze({ 0.4, 0.45, 0.45 }) :: { number },
	BACK_PUSH = -7,
	BACK_BUZZ = 0.45,
	BACK_BUZZ_SECONDS = 0.16,
	-- A player who was in first person: from here on in the way back the lens goes into their head, their body fainter from FADE_FROM
	-- studs behind it and gone at FADE_IN; it is let go this near.
	HEAD_FROM = 0.72,
	FADE_FROM = 9.5,
	FADE_IN = 3.6,
	HOME = 0.9,
	-- On their feet again and faster than this they walk: the last of the way back lets go of their body sooner.
	GOING = 3,
	-- A word of a dragon that has just gone is an old one.
	GONE_SECONDS = 2,
	-- Shakes (magnitude, roughness, seconds; one of 1 throws the lens three quarters of a stud, whichever way it falls, so they
	-- stay under that: the flame's at 3.8 was good in the film, which had it sideways, and four studs up in play): the push off, each part as it comes, the flame's start with its kick on the recoil's
	-- spring, the rumble under it each RUMBLE_EVERY.
	LEAP_SHAKE = table.freeze({ 0.55, 0.45, 0.5 }) :: { number },
	PART_SHAKE = table.freeze({ 0.35, 0.4, 0.32 }) :: { number },
	PARTS_AT = table.freeze({ 0.62, 0.8, 0.98 }) :: { number },
	FLAME_SHAKE = table.freeze({ 1, 0.6, 1 }) :: { number },
	RUMBLE_SHAKE = table.freeze({ 0.35, 0.8, 0.9 }) :: { number },
	RUMBLE_FROM = 0.8,
	RUMBLE_EVERY = 0.55,
	-- On its feet a breath begins smaller.
	BREATH_SHAKE = table.freeze({ 0.6, 0.6, 0.5 }) :: { number },
	RECOIL_FREQUENCY = 9,
	RECOIL_DAMPING = 0.6,
	RECOIL_ROLL = 0.1,
	-- By how near it is: the landing (hind feet, then all of it), a footfall, a wing beat in the air.
	-- The landing is a push down on the view's own spring (its caster's) with a slow, small shake on it: the big one threw the lens
	-- two studs either way.
	HIND_SHAKE = 0.5,
	LAND_SHAKE = 1.3,
	LAND_SECONDS = 0.8,
	LAND_PUSH = -16,
	LAND_NEAR = 34,
	LAND_REACH = 260,
	STEP_SHAKE = 0.35,
	STEP_SECONDS = 0.22,
	STEP_NEAR = 14,
	STEP_REACH = 60,
	-- The view opens as the wings throw open and closes on the blow.
	LAND_FOV = 5,
	LAND_FOV_SECONDS = 0.35,
	-- The pad's buzz.
	LEAP_BUZZ = 0.6,
	LEAP_BUZZ_SECONDS = 0.2,
	FLAME_BUZZ = 0.8,
	FLAME_BUZZ_SECONDS = 0.4,
	LAND_BUZZ_SECONDS = 0.45,
	STEP_BUZZ = 0.12,
	STEP_BUZZ_SECONDS = 0.05,
	-- What the landing kills is thrown out of a blast this far under it.
	BLAST_UNDER = 2,
	-- And those of the leap, by one so often, this much wider than what it struck.
	BLAST_EVERY = 0.08,
	BLAST_PAST = 6,
})

type TShow = dragonFormShow.TShow
type TForm = {
	Id: number,
	Show: TShow,
	-- As last heard (radians): others' alone.
	Look: Vector3,
	Facing: number?,
	Stick: Vector3,
	Flags: number,
	Lift: number,
	FloorY: number?,
	-- Each joint of its caster's body with where its part goes, from the root, while it is posed.
	Motors: { [string]: Motor6D },
	Joints: { [string]: CFrame }?,
	Loop: Sound?,
	Roar: Sound?, -- its voice as the flame starts, riding the jaws beside the flame's own loop
	-- What the last of them is heard from, dying away too.
	Throat: BasePart?,
	-- Seconds into its breath, as of the last frame: less, and it begins one.
	FireAge: number,
	-- Cut short in the last of its way back, which goes on by itself.
	IsCut: boolean,
	-- Its body is no longer held (letGo).
	IsLetGo: boolean,
	-- The next blast under it, for its dead.
	BlastAt: number,
}

type TOwn = {
	Form: TForm,
	Ability: TData.TAbility,
	-- The GameClock it was pressed, and whether the server has said it took it (Leapt).
	StartAt: number,
	IsConfirmed: boolean,
	-- Where its place should be across the floor, flown; and last frame's.
	Path: Vector3,
	Goal: Vector3,
	Climb: number,
	-- It has let go of the air, its hands are down, its time is up.
	IsDown: boolean,
	HasLanded: boolean,
	LandedAt: number,
	HasRoom: boolean,
	LiftWanted: number,
	LiftAt: number,
	AheadAt: number,
	-- The studs open ahead of it (huge: all it needs), and the looks running that found too few.
	Open: number,
	Shut: number,
	-- The share of its pace it goes at, for the room it has, and how fast that changes.
	Ease: number,
	EaseSpeed: number,
	Walk: number,
	-- How far over its feet's floor it was as it was pressed (in a jump of its own), let down by the leap.
	Lag: number,
	View: bodyView.TView?,
	TapUntil: number,
	SentAt: number,
	RumbleAt: number,
	HasBreathed: boolean,
	HasLeft: boolean,
}

local DragonForm = {}

local forms: { [number]: TForm } = {}
local own: TOwn? = nil
-- Those cut short, each on its way into the body it had (dragonFormShow.CutShort).
local leaving: { TShow } = {}
-- The os.clock each dragon went, by its caster: what is heard of it after that is old.
local goneAt: { [number]: number } = {}
-- The keys held that breathe, by action.
local held: { [string]: boolean } = {}

local JOINTS = table.freeze({
	Torso = "RootJoint",
	Head = "Neck",
	["Left Arm"] = "Left Shoulder",
	["Right Arm"] = "Right Shoulder",
	["Left Leg"] = "Left Hip",
	["Right Leg"] = "Right Hip",
}) :: { [string]: string }

local function wayOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function yawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function floorAt(x: number, z: number, fromY: number): number?
	local found = floorMap.Under(Vector3.new(x, fromY + Tune.FLOOR_UP, z), Tune.FLOOR_REACH, worldParams())
	return if found then found.Y else nil
end

-- Studs from the floor under `root` to the roof over it, nil under the open sky.
local function roomOver(root: BasePart): number?
	local sight = Local.Sight
	if not sight then return nil end
	local floor = root.Position - UP * Tune.STAND
	local hit, distance = sight(floor + UP * 2, UP * (dragonFormBack.Tune.TALL - 2))
	return if hit then distance + 2 else nil
end

local function shake(of: { number })
	CameraController.Shake(of[1], of[2], of[3])
end

-- ============================== The caster's own body, posed ==============================

local function motorsOf(model: Model): { [string]: Motor6D }
	local motors = {}
	for limb, name in JOINTS do
		local joint = model:FindFirstChild(name, true)
		if joint and joint:IsA("Motor6D") then motors[limb] = joint end
	end
	return motors
end

-- Where each part goes this frame, kept from the root: the root has moved by the time the joints are written.
local function keepJoints(form: TForm)
	local limbs = form.Show.Limbs
	local root = rootOf(form.Show.Model)
	if not limbs or not root then
		form.Joints = nil
		return
	end
	local joints = form.Joints or {}
	form.Joints = joints
	local undone = root.CFrame:Inverse()
	for name, frame in limbs do
		joints[name] = undone * frame
	end
end

-- After whatever else poses a body (BodyPoseController's own arms' pass): connected as this loads, before any OnStart, it is
-- the last to write.
RunService.PreSimulation:Connect(frameLabel("DragonFormPose", function()
	for _, form in forms do
		local joints = form.Joints
		if not joints then continue end
		local torso = joints.Torso
		if not torso then continue end
		local fromTorso = torso:Inverse()
		local share = form.Show.Pose
		if share <= 0 then continue end
		for name, motor in form.Motors do
			local wanted = joints[name]
			if not wanted then continue end
			local relative = if name == "Torso" then wanted else fromTorso * wanted
			local transform = motor.C0:Inverse() * relative * motor.C1
			motor.Transform = if share >= 1 then transform else motor.Transform:Lerp(transform, share)
		end
	end
end))

-- This kind acts a body whole while it poses it, before whoever asked last (an emote's).
local isActing = false
local function actBodies()
	if isActing then return end
	isActing = true
	local before = BodyPoseController.ActedOf
	BodyPoseController.ActedOf = function(model: Model): number?
		for _, form in forms do
			if form.Show.Model == model then return if form.Joints then form.Show.Pose else nil end
		end
		return if before then before(model) else nil
	end
end

-- ============================== One of them ==============================

-- An unseen part at its jaws for a sound of its fire.
local function soundPart(form: TForm): BasePart
	local part = Instance.new("Part")
	part.Name = "DragonFlameSound"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = form.Show.Body:Mouth()
	part.Parent = form.Show.Folder
	return part
end

local function flameCue(form: TForm, isOn: boolean, startCue: string?)
	local loop, roar = form.Loop, form.Roar
	form.Loop, form.Roar = nil, nil
	-- (its throat dies away after the flame, on a part of its own that goes with it: silenced with the flame it was cut in the
	-- middle of itself, as loud as ever; the user, 2026-12-31)
	if roar and roar.Parent then Cues.FadeOut(roar, Tune.ROAR_AWAY, roar.Parent) end
	if loop then
		Cues.FadeOut(loop, 0.25, loop.Parent)
		-- (its way back has a sound of its own, that starts with the fire going)
		-- Two seconds of breath, and it may still be flying: it rides the root as the change does.
		local root = rootOf(form.Show.Model)
		if not isOn and root and form.Show.Stage ~= "Back" then Cues.PlayOnPart("DragonFlameEnd", root) end
	end
	if not isOn then return end
	local holder = soundPart(form)
	form.Loop = Cues.Loop("DragonFlame", holder)
	if not form.Loop then
		holder:Destroy()
		return
	end
	if not startCue then return end
	local throat = soundPart(form)
	local started = Cues.PlayOnPart(startCue, throat)
	form.Roar, form.Throat = started, throat
	if not started then
		throat:Destroy()
		return
	end
	started.Destroying:Once(function()
		throat:Destroy()
	end)
end

local function begin(id: number, model: Model, floor: Vector3, way: Vector3, isGrown: boolean): TForm
	local old = forms[id]
	if old then dragonFormShow.Destroy(old.Show, false) end
	for index = #leaving, 1, -1 do
		if leaving[index].Model ~= model then continue end
		dragonFormShow.Destroy(leaving[index], false)
		table.remove(leaving, index)
	end
	actBodies()
	local show = dragonFormShow.New(model, floor, way, isGrown)
	local form: TForm = {
		Id = id,
		Show = show,
		Look = way,
		Facing = nil,
		Stick = Vector3.zero,
		Flags = if isGrown then 0 else Flags.FLYING,
		Lift = 1,
		FloorY = floor.Y,
		Motors = motorsOf(model),
		Joints = nil,
		Loop = nil,
		Roar = nil,
		Throat = nil,
		FireAge = 0,
		IsCut = false,
		IsLetGo = false,
		BlastAt = 0,
	}
	forms[id] = form
	-- A Fire Breath still going as they leapt goes on from its jaws (FireBreath asks).
	dragonFireFx.Mouths[id] = {
		Frame = function(): CFrame
			return if show.Age > Beats.BODY then show.Body:Mouth() else CFrame.lookAlong(show.At, wayOf(show.Facing))
		end,
		Reach = FormTune.BREATH_REACH,
		Width = FormTune.BREATH_WIDTH,
	}
	BodyPoseController.Hold(model, true, true)
	FootstepsController.Hush(model, true)
	show.OnFlame = function(isOn: boolean, _mouth: CFrame)
		local isAloft = dragonFormShow.IsAloft(show)
		if isOn and own and own.Form == form then
			if isAloft then
				shake(Tune.FLAME_SHAKE)
				CameraController.SetRecoilSpring(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING, Tune.RECOIL_ROLL)
				CameraController.AddRecoil(22, 5)
				GamepadController.Rumble(Tune.FLAME_BUZZ, Tune.FLAME_BUZZ_SECONDS)
			else
				shake(Tune.BREATH_SHAKE)
				GamepadController.Rumble(Tune.LEAP_BUZZ, Tune.LEAP_BUZZ_SECONDS)
			end
			own.RumbleAt = TimeCore.GameClock + Tune.RUMBLE_FROM
		end
		flameCue(form, isOn, if isAloft then "DragonFlameStart" else "DragonBreathStart")
	end
	show.OnFootfall = function(at: Vector3, weight: number, isHand: boolean)
		Cues.Play(if isHand then "DragonStepHand" else "DragonStep", at)
		Cues.ShakeBy(at, Tune.STEP_SHAKE * weight, Tune.STEP_SECONDS, Tune.STEP_NEAR, Tune.STEP_REACH)
		if own and own.Form == form and weight > 0.6 then
			GamepadController.Rumble(Tune.STEP_BUZZ, Tune.STEP_BUZZ_SECONDS)
		end
	end
	show.OnBeat = function(at: Vector3)
		Cues.Play("DragonWingBeat", at)
	end
	return form
end

-- The landing's look, wherever its word comes from: its own client's frame, or the server's.
local function drawLanding(at: Vector3, reach: number)
	dragonFormFx.Land(at, reach, true)
	blasts.Add(at - UP * Tune.BLAST_UNDER, reach * 1.2)
	Cues.Play("DragonLand", at)
	Cues.ShakeBy(at, Tune.LAND_SHAKE, Tune.LAND_SECONDS, Tune.LAND_NEAR, Tune.LAND_REACH)
end

-- Whom the leap and the stroke's air kill is thrown off its way: a blast under it as it goes, and one with the front of its
-- air (blasts: the kill's word comes a round trip after).
local function throwDead(form: TForm, now: number)
	local show = form.Show
	local age = show.Age
	if show.Stage ~= "Change" or now < form.BlastAt or age < Beats.LEAP or age > FormTune.GUST_UNTIL then return end
	form.BlastAt = now + Tune.BLAST_EVERY
	local floor = Vector3.new(show.At.X, (form.FloorY or show.At.Y) - Tune.BLAST_UNDER, show.At.Z)
	if age <= FormTune.STRIP_UNTIL then
		blasts.Add(floor, (DragonFormCore.Strip(age)) + Tune.BLAST_PAST)
	elseif age >= Beats.STROKE then
		blasts.Add(
			floor + show.Way * ((age - Beats.STROKE) * FormTune.GUST_SPEED),
			FormTune.GUST_HALF + Tune.BLAST_PAST
		)
	end
end

-- Its body is posed and heard by whoever else has it again: once, or one it was given to since would lose it.
local function letGo(form: TForm)
	if form.IsLetGo then return end
	form.IsLetGo = true
	BodyPoseController.Hold(form.Show.Model, false)
	FootstepsController.Hush(form.Show.Model, false)
end

local function finish(form: TForm, isAtOnce: boolean)
	if forms[form.Id] ~= form then return end
	local show = form.Show
	if
		isAtOnce
		and show.Stage == "Back"
		and show.Age >= Back.SHOWN - 0.1
		and rootOf(show.Model)
		and show.Model.Parent
	then
		-- They are half out of it: it goes in as it was going, and their body is whoever's asks for it.
		form.IsCut = true
		letGo(form)
		return
	end
	forms[form.Id] = nil
	dragonFireFx.Mouths[form.Id] = nil
	goneAt[form.Id] = os.clock()
	flameCue(form, false)
	if isAtOnce and dragonFormShow.CutShort(form.Show) then
		table.insert(leaving, form.Show)
	else
		dragonFormShow.Destroy(form.Show, isAtOnce)
	end
	letGo(form)
end

-- ============================== The caster's own ==============================

-- The lens on its way back into the head of a player who was in first person, after all else is theirs.
type THoming = { View: bodyView.TView, Show: TShow }
local homing: THoming? = nil

local function letView(view: bodyView.TView?)
	homing = nil
	CameraController.Ride(nil)
	if view then bodyView.Release(view) end
	fovPunch.Hold("DragonForm", 0, Tune.LAND_FOV_SECONDS)
end

-- The caster's hands, view and gun are theirs again. `isHoming`: the lens still comes home, into their head (stepHome).
local function giveBack(isHoming: boolean?)
	local mine = own
	if not mine then return end
	own = nil
	fovPunch.Hold("DragonFormLand", 0, 0.14)
	Local.TakesPress = nil
	Local.IsDragon = false
	Steer.IsUnmoved = false
	Steer.Run(nil)
	local view = mine.View
	if isHoming and view and CameraController.RidesToFirstPerson() then
		homing = { View = view, Show = mine.Form.Show }
	else
		letView(view)
	end
	CameraController.HoldLock("DragonForm", false)
	WeaponController.SetMounted("DragonForm", false)
	DragonHint.Show(false)
	Local.UltimateUntil = 0
	Local.EmpoweredUntil = 0
	Local.EmpoweredKinds = nil
end

-- How faint the player's own body is with the lens `distance` studs behind its head.
local function fadeAt(distance: number): number
	return 1 - smooth((distance - Tune.FADE_IN) / (Tune.FADE_FROM - Tune.FADE_IN))
end

local function stepHome()
	local home = homing
	if not home then return end
	local isOver = home.Show.Stage == "Done"
	if not isOver and home.View.Distance > Tune.HOME then return end
	letView(home.View)
end

-- The lens goes with the dragon: where the show has it, a frame on.
local function rideStep(mine: TOwn): CameraController.TRide
	return function(
		dt: number,
		framed: CFrame,
		zoom: number,
		shoulder: number,
		springs: CameraController.TSprings
	): CFrame
		local show = mine.Form.Show
		local pitch, yaw = framed:ToEulerAnglesYXZ()
		local at = show.At + show.Velocity * (dt * TimeCore.TimeScale)
		local view = mine.View
		if not view then
			view = bodyView.New(at, Vector3.zero, zoom, shoulder)
			mine.View = view
		end
		local flat = show.Velocity * FLAT * TimeCore.TimeScale
		if show.Stage ~= "Back" or not show.IsLensIn then show.IsLensIn = CameraController.RidesToFirstPerson() end
		local isHead = show.Stage == "Back" and show.Age > Tune.HEAD_FROM and show.IsLensIn
		show.Fade = if isHead then fadeAt((view :: bodyView.TView).Distance) else 0
		local frame, wider = bodyView.Step(view :: bodyView.TView, springs, dt, {
			At = at,
			Grown = show.Grown,
			Velocity = flat,
			Bank = show.Bank,
			Heading = show.Facing,
			IsHead = isHead,
		}, yaw, pitch, zoom, shoulder, worldParams())
		fovPunch.Hold("DragonForm", wider, 1e-3)
		return frame
	end
end

local function isAskedForFire(mine: TOwn, now: number): boolean
	if CameraController.IsPointing or CameraController.IsMouseFreed() then return false end
	if now < mine.TapUntil or WeaponController.IsTriggerHeld() then return true end
	if WeaponController.IsAutoFire and WeaponController.AutoTarget ~= nil then return true end
	for _, isDown in held do
		if isDown then return true end
	end
	return false
end

-- The way the dragon is to look: at what the crosshair is on; flown, at what is far off under it.
local function lookOf(mine: TOwn, root: BasePart): Vector3
	local show = mine.Form.Show
	local view = CameraController.AimCFrame
	local look = view.LookVector
	local flat = look * FLAT
	if flat.Magnitude < 1e-3 then return mine.Form.Look end
	if dragonFormShow.IsAloft(show) then
		local far = view.Position + look * (Tune.AIM_FAR / flat.Magnitude)
		local toward = (far - show.At) * FLAT
		return if toward.Magnitude > 1 then (toward.Unit + UP * look.Y).Unit else flat.Unit
	end
	local aimPoint = Local.AimAlong
	local target = if WeaponController.IsAutoFire then WeaponController.AutoTarget else nil
	local point = target or (if aimPoint then aimPoint(root) else view.Position + look * Tune.AIM_FAR)
	local toward = point - show.At
	if (toward * FLAT).Magnitude < Tune.AIM_NEAR then return look end
	return toward.Unit
end

-- How far along one leg of its way until a wall, until abilities may not go on, or until the floor ends.
local function openLeg(from: Vector3, way: Vector3, reach: number, floorY: number): number
	local sight = Local.Sight
	if not sight then return reach end
	local open = reach
	for _, under in { 0, Tune.UNDER } do
		local hit, distance = sight(from - UP * under, way * reach)
		if hit then open = math.min(open, distance) end
	end
	local isWithin = Local.IsWithin
	if isWithin then
		for along = 0, reach, Tune.WITHIN_STEP do
			if along >= open then break end
			if not isWithin(from + way * along) then
				open = math.max(along - Tune.WITHIN_STEP, 0)
				break
			end
		end
	end
	local steps = math.ceil(reach / Tune.FLOOR_STEP)
	for step = 1, steps do
		local along = reach * step / steps
		if along > open then break end
		local spot = from + way * along
		local floor = floorAt(spot.X, spot.Z, math.max(from.Y, floorY))
		if not floor or floor < floorY - Tune.EDGE then
			open = reach * (step - 1) / steps
			break
		end
	end
	return open
end

-- What is open ahead of it, up to `reach` studs of the way it will go (huge: all of it): turning toward where it looks for
-- `turns` seconds more, then straight on.
local function openAhead(mine: TOwn, position: Vector3, floorY: number, reach: number, turns: number): number
	local form = mine.Form
	local show = form.Show
	local cruise = math.max(DragonFormCore.Height(math.max(show.Age, Beats.FREE), form.Lift), Tune.STAND + Tune.UNDER)
	local at = Vector3.new(position.X, floorY + cruise, position.Z)
	local yaw, turning = show.Facing, show.Body.Mind.Turning
	local wanted = yawOf(form.Look)
	local leg = math.max(FormTune.PACE * mine.Ease * Tune.LEG, Tune.LEG_LEAST)
	local gone = 0
	while gone < reach do
		local long = reach - gone
		local err = DragonFormCore.Wrap(wanted - yaw)
		if turns > 0 and math.max(math.abs(err), math.abs(turning)) > Tune.STRAIGHT then
			turns -= Tune.LEG
			long = math.min(long, leg)
			turning = dragonFormShow.AirTurning(turning, err, Tune.LEG, 1, 0)
			yaw += turning * Tune.LEG
		elseif turns > 0 then
			turns, yaw = 0, wanted
		end
		local way = wayOf(yaw)
		local open = openLeg(at, way, long, floorY)
		if open < long then return gone + open end
		gone += long
		at += way * long
	end
	return math.huge
end

-- The room overhead, taken in slowly.
local function stepRoom(mine: TOwn, root: BasePart, floorY: number, now: number, dt: number)
	local form = mine.Form
	if now >= mine.LiftAt then
		mine.LiftAt = now + Tune.LIFT_SECONDS
		local sight = Local.Sight
		local from = Vector3.new(root.Position.X, floorY + 6, root.Position.Z)
		local ahead = form.Show.Way * 24
		local least: number? = nil
		if sight then
			for _, off in { Vector3.zero, ahead } do
				local hit, distance = sight(from + off, UP * Tune.ROOF_REACH)
				if hit then least = math.min(least or math.huge, distance + 6) end
			end
		end
		local lift, hasRoom = DragonFormCore.LiftUnder(least)
		mine.LiftWanted = lift
		if form.Show.Age < Beats.HAND then mine.HasRoom = hasRoom end
	end
	form.Lift += (mine.LiftWanted - form.Lift) * (1 - math.exp(-Tune.LIFT_RATE * dt))
end

-- It lets go of the air: down on its next beat.
local function comeDown(mine: TOwn)
	if mine.IsDown or not dragonFormShow.EndChange(mine.Form.Show) then return end
	mine.IsDown = true
	mine.Form.Flags = 0
	fovPunch.Hold("DragonFormLand", Tune.LAND_FOV, 0.5)
end

local function landed(mine: TOwn, at: Vector3, now: number)
	if mine.HasLanded then return end
	mine.HasLanded = true
	mine.LandedAt = now
	local ability = mine.Ability
	ClientNetworkForm.Landed.Fire(at)
	drawLanding(at, ability.BlastRadius or 14)
	fovPunch.Hold("DragonFormLand", 0, 0.12)
	CameraController.SetRecoilSpring(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING, Tune.RECOIL_ROLL)
	CameraController.AddRecoil(Tune.LAND_PUSH, 0)
	GamepadController.Rumble(1, Tune.LAND_BUZZ_SECONDS)
	Local.UltimateUntil = now + ability.Duration
	Local.UltimateSeconds = ability.Duration
	Local.EmpoweredUntil = now + ability.Duration
	Local.EmpoweredCooldown = FormTune.TORNADO_SECONDS
	Local.EmpoweredSize = 1
	Local.EmpoweredKinds = EMPOWERED_KINDS
	Local.IsDragon = true
	DragonHint.Show(true)
end

-- What is left of the height it was pressed at.
local function lagOf(mine: TOwn): number
	if mine.Lag <= 0 then return 0 end
	return mine.Lag * (1 - smooth(mine.Form.Show.Age / Tune.LAG_SECONDS))
end

-- What coming down takes of the way ahead, let go of `late` seconds from now: the seconds until it begins to, and studs in all.
local function needOf(show: TShow, late: number): (number, number)
	local seconds, slide = dragonFormShow.ComesDown(show, late)
	return seconds, seconds * FormTune.PACE + slide
end

-- The share of its pace it goes at: all of it where there is room to come down, else what has it standing where the room ends, so
-- it slows over the whole way and not at the wall.
local function easeOf(mine: TOwn, dt: number): number
	local room = math.max(mine.Open - Tune.ROOM, 0)
	local goal = 1
	if room < math.huge then
		local _, need = needOf(mine.Form.Show, if mine.IsDown then 0 else dragonFormShow.FreeIn(mine.Form.Show))
		if need > room then goal = room / need end
	end
	local ease, speed = springStep(mine.Ease, mine.EaseSpeed, goal, Tune.EASE_RATE, 1, dt)
	mine.Ease, mine.EaseSpeed = math.clamp(ease, 0, 1), speed
	return math.min(mine.Ease, math.sqrt(2 * Tune.BRAKE * room) / FormTune.PACE)
end

-- Looks at what is open ahead of it, and lets go of the air at the end of its pass, under a roof too low for it, or once what is
-- open is no more than coming down takes.
local function lookAhead(mine: TOwn, position: Vector3, floorY: number, now: number)
	if now < mine.AheadAt then return end
	mine.AheadAt = now + Tune.AHEAD_SECONDS
	local show = mine.Form.Show
	if show.Age <= Beats.LEAP then return end

	local seconds, need = needOf(show, if mine.IsDown then 0 else dragonFormShow.FreeIn(show) + Tune.LATEST)
	local reach = need + Tune.ROOM
	mine.Open = openAhead(mine, position, floorY, reach, seconds)
	mine.Shut = if mine.Open < reach then mine.Shut + 1 else 0
	local isOver = show.Age >= DragonFormCore.PassEnd(mine.Ability.Range)
	local isShut = mine.Shut >= Tune.SHUT_LOOKS and show.Age > Beats.FLAME
	if isOver or isShut or not mine.HasRoom then comeDown(mine) end
end

-- The root flown along its path in the air: onto it across the floor, and to its height.
local function fly(mine: TOwn, root: BasePart, floorY: number, dt: number)
	local form = mine.Form
	local show = form.Show
	local age = show.Age
	local wants: Vector3
	if show.Stage == "Change" and age < Beats.WINGS then
		wants = show.Way * DragonFormCore.Pace(age)
	else
		wants = show.Wants * FLAT
	end
	wants *= easeOf(mine, dt)
	mine.Path += wants * dt
	mine.Open -= wants.Magnitude * dt
	local goal = mine.Path + wayOf(show.Facing) * show.Lead
	local position = root.Position
	local off = goal - position * FLAT
	-- A wall holds the root: its path waits there, not on the other side.
	if off.Magnitude > Tune.SLACK then
		mine.Path -= off - off.Unit * Tune.SLACK
		goal = position * FLAT + off.Unit * Tune.SLACK
		off = goal - position * FLAT
	end
	local across = if dt > 0 then (goal - mine.Goal) / dt else Vector3.zero
	if across.Magnitude > 90 then across = wants end
	mine.Goal = goal

	local stand = Tune.STAND
	local height = math.max(DragonFormCore.Height(age, form.Lift), stand)
	if mine.IsDown and show.Body.State == "land" then
		height = stand + (height - stand) * (1 - smooth(show.Body.StateAt / 0.95))
	elseif mine.IsDown and show.Body.State == "ground" then
		height = stand
	end
	local wanted = floorY + height + lagOf(mine)
	local climb = if dt > 0 then math.clamp((wanted - mine.Climb) / dt, -90, 90) else 0
	mine.Climb = wanted
	local scale = TimeCore.TimeScale
	local velocity = (across + off * Tune.PULL) * FLAT
	local up = climb + (wanted - position.Y) * Tune.PULL
	local isOff = age > Beats.LEAP - 0.03 or mine.Lag > Tune.LAG_LEAST
	Steer.Run(
		if velocity.Magnitude > 0.5 then velocity.Unit else Vector3.zero,
		velocity.Magnitude / math.max(mine.Walk, 1)
	)
	Steer.Face = wayOf(show.Facing)
	if not isOff then return end
	-- Off the floor by its own path: never by a jump's push, which throws it up, drops it and starts it again. It is told it
	-- falls for as long as it flies, or its legs hold it down.
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local isFalling = humanoid ~= nil and humanoid:GetState() == Enum.HumanoidStateType.Freefall
	if humanoid and not isFalling and (not mine.IsDown or position.Y - floorY > stand + Tune.CLEAR) then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, up, velocity.Z) * scale
end

-- The root walked as the dragon goes, along a wall and never into it.
local function walk(mine: TOwn, root: BasePart)
	local show = mine.Form.Show
	local wants = show.Wants * FLAT
	local facing = wayOf(show.Facing)
	local sight = Local.Sight
	if sight then
		local from = root.Position + UP * (Tune.CHEST_UP - Tune.STAND)
		local asked = wants.Magnitude
		local beside = if asked > 0.5 then sight(from, wants / asked * Tune.CHEST_ROOM) else nil
		if beside and math.abs(beside.Normal.Y) < 0.5 then
			local out = (beside.Normal * FLAT).Unit
			wants -= out * math.min(wants:Dot(out), 0)
		end
		local before, open = sight(from, facing * Tune.CHEST_ROOM)
		if before and math.abs(before.Normal.Y) < 0.5 then
			wants -= facing * math.min((Tune.CHEST_ROOM - open) * Tune.BACK_EASE, Tune.BACK_OFF)
		end
	end
	-- Stood still by its way, never by a pace of nothing.
	local speed = wants.Magnitude
	local isStill = speed < 0.4
	Steer.Run(if isStill then Vector3.zero else wants / speed, if isStill then 1 else speed / math.max(mine.Walk, 1))
	Steer.Face = facing
end

local function tell(mine: TOwn)
	local form = mine.Form
	local clock = os.clock()
	if clock < mine.SentAt then return end
	mine.SentAt = clock + 1 / FormTune.SYNCS_PER_SECOND
	local look = form.Look
	ClientNetworkForm.Moved.Fire(
		DragonFormCore.PackYaw(form.Show.Facing),
		DragonFormCore.PackYaw(yawOf(look)),
		DragonFormCore.PackPitch(math.asin(math.clamp(look.Y, -1, 1))),
		DragonFormCore.PackStick(yawOf(form.Stick)),
		form.Flags
	)
end

local input: dragonFormShow.TInput = {
	Place = Vector3.zero,
	Lift = 1,
	Stick = Vector3.zero,
	Look = -Vector3.zAxis,
	IsFiring = false,
	IsFlying = false,
	FloorAt = floorAt,
}

-- The blows of the change that are the caster's own to feel, each with its cause.
local function feelChange(mine: TOwn, now: number)
	local show = mine.Form.Show
	local age, last = show.Age, show.Last
	if age < Beats.FLAME + 0.1 then
		local leapt = Beats.LEAP + 0.04
		if last < leapt and age >= leapt then
			shake(Tune.LEAP_SHAKE)
			GamepadController.Rumble(Tune.LEAP_BUZZ, Tune.LEAP_BUZZ_SECONDS)
		end
		for _, at in Tune.PARTS_AT do
			if last < at and age >= at then shake(Tune.PART_SHAKE) end
		end
	end
	if show.IsBreathing and now >= mine.RumbleAt then
		mine.RumbleAt = now + Tune.RUMBLE_EVERY
		shake(Tune.RUMBLE_SHAKE)
	end
end

local function feelBack(show: TShow)
	local age, last = show.Age, show.Last
	if last < Tune.BACK_OPENS and age >= Tune.BACK_OPENS then
		fovPunch.Hold("DragonFormLand", Tune.BACK_FOV, Tune.BACK_FOV_SECONDS)
	end
	if last >= Tune.BACK_LANDS or age < Tune.BACK_LANDS then return end
	fovPunch.Hold("DragonFormLand", 0, 0.14)
	shake(Tune.BACK_SHAKE)
	CameraController.SetRecoilSpring(Tune.RECOIL_FREQUENCY, Tune.RECOIL_DAMPING, Tune.RECOIL_ROLL)
	CameraController.AddRecoil(Tune.BACK_PUSH, 0)
	GamepadController.Rumble(Tune.BACK_BUZZ, Tune.BACK_BUZZ_SECONDS)
end

local function stepOther(form: TForm, dt: number)
	local show = form.Show
	local root = rootOf(show.Model)
	local humanoid = show.Model:FindFirstChildOfClass("Humanoid")
	local isDown = show.Stage == "Back" and humanoid ~= nil and humanoid.Health <= 0
	if not root or not show.Model.Parent or (isDown and not form.IsCut) then
		finish(form, true)
		if not root or forms[form.Id] ~= form then return end
	end
	local position = root.Position
	local floorY = floorAt(position.X, position.Z, position.Y) or form.FloorY or position.Y - Tune.STAND
	local isUp = dragonFormShow.IsAloft(show)
	if isUp and show.Age > Beats.LEAP then
		-- What its client flies it at, read back off the root.
		local wanted = floorY
		local before = form.FloorY or wanted
		floorY = before + (wanted - before) * (1 - math.exp(-Tune.FLOOR_RATE * dt))
		if show.Age > Beats.FLAME and show.Body.State == "air" then
			local open = DragonFormCore.Height(show.Age, 1)
			local lift = math.clamp((position.Y - floorY) / open, 0.4, 1)
			form.Lift += (lift - form.Lift) * (1 - math.exp(-Tune.LIFT_RATE * dt))
		end
	end
	form.FloorY = floorY
	if show.Stage == "Back" and show.Age >= Back.FREE then letGo(form) end
	local isFlying = bit32.band(form.Flags, Flags.FLYING) ~= 0
	if not isFlying and show.Stage == "Change" then dragonFormShow.EndChange(show) end
	input.Place = Vector3.new(position.X, floorY, position.Z)
	input.Lift = form.Lift
	input.Stick = form.Stick
	input.Look = form.Look
	input.IsFiring = bit32.band(form.Flags, Flags.FIRE) ~= 0
	-- (its first word may come after its first step)
	input.Facing = form.Facing or form.Show.Facing
	input.IsFlying = isFlying
	input.Heading = yawOf(root.CFrame.LookVector)
	input.IsGoing = form.IsCut or (root.AssemblyLinearVelocity * FLAT).Magnitude > Tune.GOING
	dragonFormShow.Step(show, dt, input)
end

local function stepOwn(mine: TOwn, now: number, dt: number)
	local form = mine.Form
	local show = form.Show
	local root = rootOf(show.Model)
	local humanoid = show.Model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		-- (the server's word follows; the view is theirs at once)
		giveBack()
		finish(form, true)
		return
	end
	-- The server never took it: they are theirs again, their gun and keys with them.
	if not mine.IsConfirmed and now - mine.StartAt > Tune.CONFIRM then
		giveBack()
		finish(form, true)
		return
	end
	-- A scene took the camera: nobody is left a dragon under one.
	if CameraController.IsScripted() and not mine.HasLeft then
		mine.HasLeft = true
		ClientNetworkForm.Left.Fire(true)
		giveBack()
		finish(form, true)
		return
	end

	local position = root.Position
	local isUp = dragonFormShow.IsAloft(show)
	local here = floorAt(position.X, position.Z, position.Y)
	local floorY = form.FloorY or position.Y - Tune.STAND
	if isUp and show.Age > Beats.LEAP then
		local ahead = position + show.Velocity * FLAT * (Tune.FLOOR_AHEAD / math.max(show.Velocity.Magnitude, 20))
		local there = floorAt(ahead.X, ahead.Z, position.Y)
		local wanted = math.max(here or -math.huge, there or -math.huge)
		-- Down onto the floor that is really there as it lands.
		if mine.IsDown then wanted = here or wanted end
		if wanted > -math.huge then
			floorY += (wanted - floorY) * (1 - math.exp(-Tune.FLOOR_RATE * dt))
		end
	elseif here then
		floorY = here
	end
	form.FloorY = floorY

	if isUp then
		stepRoom(mine, root, floorY, now, dt)
		lookAhead(mine, position, floorY, now)
	else
		mine.Open = math.huge
	end

	if show.Stage == "Back" and show.Age >= Back.FREE then
		-- On their own feet: the body and the view are theirs, what is left of the way back is drawn over it.
		giveBack(true)
		letGo(form)
		stepOther(form, dt)
		return
	end

	local isFiring = show.Body.State == "ground" and mine.HasLanded and isAskedForFire(mine, now)
	form.Stick = if mine.HasLanded and show.Stage == "Dragon" then Steer.Keys else Vector3.zero
	form.Look = lookOf(mine, root)
	local flags = 0
	if isFiring or (not mine.IsDown and show.Stage ~= "Back") then
		flags += Flags.FIRE
	end
	if not mine.IsDown and show.Stage ~= "Back" then
		flags += Flags.FLYING
	end
	if form.Stick.Magnitude > 0.1 then
		flags += Flags.PUSHED
	end
	if form.Stick.Magnitude < 0.75 then
		flags += Flags.HALF
	end
	form.Flags = flags

	-- Flown, it is drawn on its path, not on the root, which stands still for a frame as its legs let go of the floor.
	local at = position
	if isUp then
		local off = (mine.Goal - position) * FLAT
		at += if off.Magnitude > Tune.OFF_ROOT then off.Unit * Tune.OFF_ROOT else off
	end
	input.Place = Vector3.new(at.X, floorY + lagOf(mine), at.Z)
	input.Lift = form.Lift
	input.Stick = form.Stick
	input.Look = form.Look
	input.IsFiring = isFiring or not mine.IsDown
	input.Facing = nil
	input.IsFlying = not mine.IsDown
	input.Heading, input.IsGoing = nil, nil
	dragonFormShow.Step(show, dt, input)
	if show.Stage == "Change" or dragonFormShow.IsAloft(show) then
		fly(mine, root, floorY, dt)
	else
		walk(mine, root)
	end
	if show.Stage == "Back" then
		feelBack(show)
	else
		feelChange(mine, now)
	end
	if isFiring then mine.HasBreathed = true end
	if mine.HasLanded and (mine.HasBreathed or now - mine.LandedAt > Tune.HINT_SECONDS) then DragonHint.Show(false) end
	if show.Stage ~= "Back" and show.Stage ~= "Done" then tell(mine) end
end

-- ============================== The kind ==============================

function DragonForm.CastAhead(ability: TData.TAbility, root: BasePart, aim: Vector3)
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or Local.Id == 0 then return end
	if own then giveBack() end
	-- The lens still on its way home from the last one goes with this one from where it is: coming home would let this one's go.
	local home = homing
	if home then
		homing = nil
		bodyView.Release(home.View)
	end
	local now = TimeCore.GameClock
	local position = root.Position
	local toward = (aim - position) * FLAT
	local look = root.CFrame.LookVector * FLAT
	local way = if toward.Magnitude > 1 then toward.Unit elseif look.Magnitude > 1e-3 then look.Unit else -Vector3.zAxis
	local sight = Local.Sight
	if sight then way = DragonFormCore.WayFrom(sight, position, way) end
	local floorY = floorAt(position.X, position.Z, position.Y) or position.Y - Tune.STAND
	local form = begin(Local.Id, character, Vector3.new(position.X, floorY, position.Z), way, false)
	local mine: TOwn = {
		Form = form,
		Ability = ability,
		StartAt = now,
		IsConfirmed = false,
		Path = position * FLAT,
		Goal = position * FLAT,
		Climb = floorY + Tune.STAND,
		IsDown = false,
		HasLanded = false,
		LandedAt = 0,
		HasRoom = true,
		LiftWanted = 1,
		LiftAt = 0,
		AheadAt = 0,
		Open = math.huge,
		Shut = 0,
		Ease = 1,
		EaseSpeed = 0,
		Walk = Steer.Walk,
		Lag = math.max(position.Y - floorY - Tune.STAND, 0),
		View = nil,
		TapUntil = 0,
		SentAt = 0,
		RumbleAt = math.huge,
		HasBreathed = false,
		HasLeft = false,
	}
	own = mine
	form.Show.OnLand = function(at: Vector3, isWhole: boolean)
		if isWhole then
			landed(mine, at, TimeCore.GameClock)
			return
		end
		dragonFormFx.Land(at, ability.BlastRadius or 14, false)
		Cues.Play("DragonLandHind", at)
		Cues.ShakeBy(at, Tune.HIND_SHAKE, Tune.STEP_SECONDS * 2, Tune.LAND_NEAR, Tune.LAND_REACH)
	end
	CameraController.HoldLock("DragonForm", true)
	WeaponController.SetMounted("DragonForm", true)
	Steer.IsUnmoved = true
	CameraController.Ride(rideStep(mine))
	local seconds = DragonFormCore.LandsBy(ability.Range) + ability.Duration
	Local.UltimateUntil = now + seconds
	Local.UltimateSeconds = seconds
	-- The keys of what a dragon does another way: a press of either breathes a moment, held it goes on; its tornado waits until
	-- it stands.
	Local.TakesPress = function(pressed: TData.TAbility): boolean
		if pressed.Kind == "FireTornado" then return not mine.HasLanded or form.Show.Stage ~= "Dragon" end
		if pressed.Kind ~= "FireBreath" and pressed.Kind ~= "DragonForm" then return not mine.HasLanded end
		mine.TapUntil = TimeCore.GameClock + FormTune.TAP_SECONDS
		return true
	end
	Cues.PlayOnPart("DragonFormPress", root)
	Cues.PlayOnPart("DragonFormChange", root)
end

function DragonForm.Ready()
	DragonHint.Ready()
end

function DragonForm.Step(now: number, dt: number)
	for index = #leaving, 1, -1 do
		if dragonFormShow.StepShort(leaving[index], dt) then continue end
		dragonFormShow.Destroy(leaving[index], false)
		table.remove(leaving, index)
	end
	stepHome()
	if next(forms) == nil then
		if leaving[1] then dragonFormFx.EndFrame() end
		return
	end
	local mine = own
	for _, form in forms do
		if mine and form == mine.Form then
			stepOwn(mine, now, dt)
		else
			stepOther(form, dt)
		end
		if forms[form.Id] ~= form then continue end
		keepJoints(form)
		throwDead(form, now)
		dragonFormShow.Dress(form.Show, dt)
		-- On its feet it draws the air in first; in its leap that is in the change's own cue.
		local fireAge = form.Show.Body.Mind.Fire.Age
		if fireAge < form.FireAge and not dragonFormShow.IsAloft(form.Show) then
			Cues.Play("DragonBreathIn", form.Show.Body:Mouth().Position)
		end
		form.FireAge = fireAge
		local loop = form.Loop
		local holder = if loop then loop.Parent else nil
		if holder and holder:IsA("BasePart") then holder.CFrame = form.Show.Body:Mouth() end
		local throat = form.Throat
		if throat and throat.Parent then throat.CFrame = form.Show.Body:Mouth() end
		if form.Show.Stage ~= "Done" then continue end
		if mine and form == mine.Form then giveBack() end
		finish(form, false)
	end
	dragonFormFx.EndFrame()
end

function DragonForm.SelfRemoving()
	local mine = own
	if not mine then return end
	giveBack()
	finish(mine.Form, true)
end

for _, action in { EKeybinds.AbilityOne, EKeybinds.Ultimate } do
	KeybindsController.Bind(action, function(isDown: boolean)
		held[action] = isDown and not GamepadController.IsMenuOpen()
	end)
end

ServerNetworkForm.Leapt.On(function(casterId: number, way: Vector3, _: number)
	-- The caster drew their own as they pressed: it is the server's too now. One given up meanwhile is told so, or its caster would
	-- be a dragon there, with no gun, and their own body here.
	if casterId == Local.Id then
		local mine = own
		if mine then
			mine.IsConfirmed = true
		else
			ClientNetworkForm.Left.Fire(true)
		end
		return
	end
	local model = Cues.ModelOf(casterId)
	local root = if model then rootOf(model) else nil
	if not model or not root then return end
	local position = root.Position
	local floorY = floorAt(position.X, position.Z, position.Y) or position.Y - Tune.STAND
	local form = begin(casterId, model, Vector3.new(position.X, floorY, position.Z), way, false)
	form.Show.OnLand = function(at: Vector3, isWhole: boolean)
		if isWhole then return end
		dragonFormFx.Land(at, 14, false)
		Cues.Play("DragonLandHind", at)
	end
	Cues.PlayOnPart("DragonFormPress", root)
	Cues.PlayOnPart("DragonFormChange", root)
end)

ServerNetworkForm.Moved.On(
	function(casterId: number, facing: number, look: number, pitch: number, stick: number, flags: number)
		if casterId == Local.Id then return end
		local form = forms[casterId]
		if not form then
			-- One that came in while it stands a dragon; never one in the air, whose own word is on its way, nor one that has just gone.
			if bit32.band(flags, Flags.FLYING) ~= 0 then return end
			if os.clock() - (goneAt[casterId] or -math.huge) < Tune.GONE_SECONDS then return end
			local model = Cues.ModelOf(casterId)
			local root = if model then rootOf(model) else nil
			if not model or not root then return end
			local position = root.Position
			local floorY = floorAt(position.X, position.Z, position.Y) or position.Y - Tune.STAND
			local at = Vector3.new(position.X, floorY, position.Z)
			form = begin(casterId, model, at, wayOf(DragonFormCore.UnpackYaw(facing)), true)
		end
		form.Facing = DragonFormCore.UnpackYaw(facing)
		local up = DragonFormCore.UnpackPitch(pitch)
		form.Look = wayOf(DragonFormCore.UnpackYaw(look)) * math.cos(up) + UP * math.sin(up)
		local isPushed = bit32.band(flags, Flags.PUSHED) ~= 0
		local much = if bit32.band(flags, Flags.HALF) ~= 0 then 0.5 else 1
		form.Stick = if isPushed then wayOf(DragonFormCore.UnpackStick(stick)) * much else Vector3.zero
		form.Flags = flags
	end
)

ServerNetworkForm.Landed.On(function(casterId: number, at: Vector3, reach: number)
	local form = forms[casterId]
	local mine = own
	if mine and form == mine.Form then
		-- Drawn as its hands came down; the server's own clock brought it down here if it is still up.
		if not mine.HasLanded then comeDown(mine) end
		return
	end
	if form then drawLanding(at, reach) end
end)

ServerNetworkForm.Ended.On(function(casterId: number, isAtOnce: boolean)
	local form = forms[casterId]
	if not form then return end
	if not isAtOnce then
		local root = rootOf(form.Show.Model)
		dragonFormShow.TurnBack(form.Show, if root then roomOver(root) else nil)
		if root then Cues.PlayOnPart("DragonFormBack", root) end
		if own and own.Form == form then
			own.IsDown = true
			DragonHint.Show(false)
			Local.EmpoweredUntil = 0
		end
		return
	end
	if own and own.Form == form then giveBack() end
	finish(form, true)
end)

task.delay(6, dragonFormShow.Warm)

return DragonForm :: Types.TKind
