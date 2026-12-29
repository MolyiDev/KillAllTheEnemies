-- GOOBER's loaners as this client draws them (PlanLoaner.md, VFX.md 143; LoanerController steps it): the capsule down out of the
-- sky or through a cave's roof, its slam, straining and bursting open, the weapon thrown up, shining and slamming into
-- the hands, the power that rides its holder, its coughs as it runs out, the throw and its burst, and the capsule putting its own
-- lid back on and leaving. This player's in full, a teammate's thinner and with nothing done to the view.
-- Every move is worked out from the match's clock and LoanerCore's beats, so a slow frame lands where a fast one does, and
-- whatever ends one early (LoanerController's EndedAt, a player gone) is met wherever it stood. The model is
-- ReplicatedStorage.Models.Events.Loaner (Assets/models/Events/Loaner); what is thrown is loanerFx's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
local fallLean = require(script.Parent.fallLean)
local loanerColors = require(script.Parent.loanerColors)
local loanerFx = require(script.Parent.loanerFx)
local roofBreak = require(script.Parent.roofBreak)
local skyExit = require(script.Parent.skyExit)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ViewmodelController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local bodyFit = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyFit)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local heldSize = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.heldSize)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local wholeTool = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wholeTool)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer
local UP = Vector3.yAxis
local SOUNDS = "Events.Loaner"
local PARK = CFrame.new(0, -400, 0)
local PETALS = 4
-- The spells that swing the weapon itself: its edge draws them, nothing leaves its front.
local SWINGS: { [string]: boolean } = table.freeze({ Chop = true, Smack = true, Crack = true })

local loanerShow = {}

local Tune = table.freeze({
	-- Its fall: SPEED studs a second down a way LEAN degrees off straight, from behind its place as this player sees it, so it
	-- comes toward them; turning SPIN radians a second onto its face.
	SPEED = 155,
	LEAN = 44,
	SPIN = 9,
	-- Through a rock roof it is this tall and this wide.
	TALL = 5,
	RADIUS = 1.9,
	-- The crowd is thrown back this far (LoanerService's push).
	REACH = 14,
	-- Down: it sinks and springs back out, rocking upright.
	SINK = 0.7,
	SETTLE = 7,
	SETTLE_HZ = 13,
	-- Straining: its shudder at the end (studs), its petals forced this far open (radians).
	SHUDDER = 0.13,
	STRAIN = 0.065,
	-- Its petals thrown down onto the floor this far (radians) over FLOP, one PETAL_GAP after another, and bouncing.
	OPEN = 1.95,
	FLOP = 0.13,
	PETAL_GAP = 0.018,
	-- Its nose is clear of their tips this long after it is blown off.
	CLEAR = 0.06,
	BOUNCE = 0.3,
	BOUNCE_SECONDS = 0.4,
	-- Its nose blown off: up and aside, turning end over end, falling at PULL, two bounces, then lying.
	NOSE_UP = 31,
	NOSE_ASIDE = 19,
	NOSE_AWAY = 7,
	NOSE_SPIN = 13,
	NOSE_LIE = 0.6,
	PULL = 90,
	-- The weapon's flight (shares of FLY_SECONDS): up until RISE, hanging until HANG, then into the hands. It hangs this high
	-- over the capsule's foot and this share of the way to its player, COPY times the size it is held at, its barrel climbing
	-- ROLL degrees, after TURNS whole turns.
	RISE = 0.4,
	HANG = 0.66,
	HIGH = 7.4,
	NEARER = 0.22,
	COPY = 1.3,
	-- A weapon in first person against the Tool's own size (ViewmodelController), until its own is measured.
	VIEW = 0.65,
	ROLL = 16,
	TURNS = 1,
	-- A late Tool: the copy waits in the hands this long for it.
	WAIT = 0.6,
	-- The view, this player's own: its shake by how near the slam is, the squeeze in as the weapon hangs, the punch out as it
	-- lands, and the kicks.
	SLAM_SHAKE = 1.2,
	SHAKE_NEAR = 12,
	SHAKE_FAR = 60,
	BURST_SHAKE = 0.5,
	POWER_SHAKE = 1,
	SQUEEZE = -4.5,
	PUNCH = 11,
	PUNCH_SECONDS = 0.6,
	KICK = 3.2,
	RECOIL_HZ = 14,
	RECOIL_DAMP = 0.55,
	RECOIL_PEAK = 0.5,
	RECOIL_ROLL = 0.12,
	-- The body takes its weight: sunk and leaning back for CATCH seconds, then up out of it.
	CATCH = 0.16,
	CATCH_LEAN = 0.3,
	CATCH_DROP = 0.5,
	CATCH_NOD = 0.25,
	-- The pulse it throws round the body.
	POWER_REACH = 13,
	-- Its shots stoke the fire no oftener than this; one fired slower than SHOT_WHOLE throws all of it, a stream's
	-- ticks at least SHOT_LEAST of it.
	SHOT_GAP = 0.09,
	SHOT_WHOLE = 0.4,
	SHOT_LEAST = 0.3,
	-- This player's own blows count as the weapon's this long after its last shot: an ability's are its own.
	HIT_WINDOW = 1.2,
	-- What it has just killed: a kill adds this much, gone over COOL seconds.
	KILL_HEAT = 0.16,
	COOL = 2.2,
	-- Its copy as it leaves the cradle, no taller nor wider than fits between the claws and the opening petals, then grown as it
	-- climbs: its low end leaves the cradle at this share of its own way up.
	CRADLE_TALL = 2.3,
	CRADLE_WIDE = 1.15,
	CLEARS = 0.4,
	-- A teammate's share of every count, and of every cue.
	MATE = 0.45,
	MATE_VOLUME = 0.5,
	-- Its loop is let down over this, however it ends.
	LOOP_FADE = 0.18,
	-- Thrown away dry: off the hands after CLICK seconds, ahead, up and aside (studs a second), end over end, bursting BREAK_AT
	-- after.
	CLICK = 0.1,
	THROW_AHEAD = 13,
	THROW_UP = 13,
	THROW_ASIDE = 6,
	THROW_SPIN = 15,
	THROW_PULL = 38,
	-- In first person it bursts here from the eyes (right, up, ahead), wherever it was held; it is its own size THROW_GROW after.
	THROW_TO = Vector3.new(2.2, 0.5, 11),
	THROW_GROW = 0.42,
	BREAK_AT = 0.46,
	-- One that bursts nearer its player's own eyes than this does it this much further out.
	NEAR = 7,
	NEAR_OUT = 3.5,
	-- The capsule leaves STAY seconds after its weapon is in hand: its lid hops back on as its petals clap shut, then it goes up.
	STAY = 0.9,
	FOLD = 0.2,
	LID = 0.34,
	GO = 0.5,
	CLIMB = 105,
	CLIMB_SECONDS = 1.1,
	-- What ends it before it has opened: it stands this long, then leaves shut.
	DUD = 0.5,
	-- The most of a squad whose sets and capsules are built ahead.
	SQUAD = 4,
})

-- Seconds of the charge left at each cough.
local COUGHS = table.freeze({ 4, 3.1, 2.35, 1.7, 1.15, 0.72, 0.4, 0.18 })
-- The holds a weapon is looked along in, in first person: its fire leaves its top and the aim clear (loanerFlames).
local LOOKED: { [string]: true } =
	table.freeze({ Rifle = true, Pistol = true, Cannon = true, Launcher = true, Heavy = true })
local RECOIL = Tune.RECOIL_PEAK / CameraController.RecoilPeakPerImpulse(Tune.RECOIL_HZ, Tune.RECOIL_DAMP)

-- What this reads of LoanerController's TLoan.
export type TLoan = {
	Gun: TData.TGun,
	At: Vector3,
	LandAt: number,
	HeldAt: number,
	StartedAt: number?,
	EndsAt: number?,
	EndedAt: number?,
	Why: number?,
}

type TCapsule = {
	Model: Model,
	Body: BasePart,
	Petals: { Motor6D },
	-- Each petal's angle as last written.
	Angles: { number },
	Nose: Motor6D?,
	-- Where the nose's joint holds it over the body.
	NoseRest: CFrame,
	Foot: CFrame,
	Cradle: Vector3,
	Jet: Vector3,
	Top: Vector3,
}

-- The weapon's copy, its parts by their place about its middle, barrel along X.
type TCopy = {
	Folder: Folder,
	Parts: { BasePart },
	Offsets: { CFrame },
	Sizes: { Vector3 },
	Frames: { CFrame },
	-- Its box along its barrel, up and across, and the share of it it is drawn at.
	Box: Vector3,
	Share: number,
	IsParked: boolean,
}
-- One being made, a step a frame.
type TMaking = { Gun: TData.TGun, Model: Model?, Picture: any, Step: number, Copy: TCopy? }

type TNose = { At: Vector3, Velocity: Vector3, Axis: Vector3, Angle: number, Bounces: number, From: CFrame? }

type TShow = {
	Player: Player,
	IsOwn: boolean,
	Loan: TLoan,
	Kit: loanerFx.TKit,
	Capsule: TCapsule?,
	-- Standing: its foot on the floor, its face (+Z) to its player. The way back up its fall, and its lean along it.
	Stand: CFrame,
	Way: Vector3,
	Lean: CFrame,
	Color: Color3,
	Frame: CFrame,
	Roof: roofBreak.TFall?,
	-- How far over the floor the rock over it is, nil under a sky.
	High: number?,
	Exit: skyExit.TExit?,
	Nose: TNose?,
	IsLanded: boolean,
	IsOpen: boolean,
	-- The sound of its fire in the hands, once started.
	Loop: Sound?,
	HasLoop: boolean,
	IsLeaving: boolean,
	IsShut: boolean,
	IsGoing: boolean,
	IsAway: boolean,
	-- Where its weapon is: "In" the capsule, "Flying", "Waiting" for the Tool, "Held", "Thrown", "Over".
	Weapon: string,
	Copy: TCopy?,
	CopyAt: CFrame,
	Making: TMaking?,
	HasShone: boolean,
	HasCaught: boolean,
	IsUpright: boolean,
	-- The Handle its light was last fitted to, how big that is drawn against the Tool's own, the weapon's middle in its space,
	-- and where the weapon was last drawn (baseOf's space, its barrel along X).
	Handle: BasePart?,
	Share: number,
	Middle: CFrame,
	Held: CFrame?,
	-- How much of its light rides it now, and how much it has just killed, 0 to 1.
	Power: number,
	Heat: number,
	-- Their character's id as it was last frame, a blow's attacker.
	HolderId: number?,
	Coughs: number,
	CoughedAt: number,
	ShotAt: number,
	ThrownAt: number,
	ThrownFrom: CFrame,
	ThrownWay: Vector3,
	HasReturned: boolean,
}

local random = Random.new()
local shows: { TShow } = {}
local freeCapsules: { TCapsule } = {}
local isMissing = false
-- The gun fetched ahead for this player's next, its copy built before it falls.
local readyGun: TData.TGun? = nil
local readyCopy: TCopy? = nil
local readyMaking: TMaking? = nil
local lastClock = 0
-- Whether the last frame had anything to draw: what was thrown is stepped until it is under the floor.
local settleUntil = 0

-- One of `show`'s cues at `at`, a teammate's quieter: the sound it started, for one that starts part way.
local function play(show: TShow, name: string, at: Vector3): Sound?
	local _, sound = SoundsCore.PlayWorldNamed(SOUNDS, name, at, if show.IsOwn then nil else Tune.MATE_VOLUME)
	return sound
end

local function smooth(u: number): number
	local t = math.clamp(u, 0, 1)
	return t * t * (3 - 2 * t)
end

local function flatOf(way: Vector3, other: Vector3): Vector3
	local flat = Vector3.new(way.X, 0, way.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else other
end

-- ============================== The capsule

local function templateOf(): Model?
	if isMissing then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("Loaner") else nil
	if found and not found:FindFirstChild("Body") then found = found:FindFirstChild("Loaner", true) end
	if found and found:IsA("Model") and found:FindFirstChild("Body") then return found end
	isMissing = true
	warn("[loanerShow] no ReplicatedStorage.Models.Events.Loaner: a loaner comes down with no capsule")
	return nil
end

local function pointOf(body: BasePart, foot: CFrame, name: string, otherwise: Vector3): Vector3
	local point = body:FindFirstChild(name)
	return if point and point:IsA("Attachment") then foot:PointToObjectSpace(point.WorldPosition) else otherwise
end

local function newCapsule(): TCapsule?
	local template = templateOf()
	if not template then return nil end
	local model = template:Clone()
	local body = model:FindFirstChild("Body") :: BasePart
	local foot = model:GetPivot()
	local joints: { [string]: Motor6D } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") then joints[item.Name] = item end
		if not item:IsA("BasePart") then continue end
		item.Anchored = item == body
		item.CanCollide = false
		item.CanQuery = false
		item.CanTouch = false
		item.CastShadow = false
	end
	local petals = table.create(PETALS)
	for index = 1, PETALS do
		petals[index] = joints[`Petal{index}`]
	end
	local nose = joints.Nose
	local capsule: TCapsule = {
		Model = model,
		Body = body,
		Petals = petals,
		Angles = table.create(PETALS, 0),
		Nose = nose,
		NoseRest = if nose then nose.C0 * nose.C1:Inverse() else CFrame.identity,
		Foot = foot:ToObjectSpace(body.CFrame),
		Cradle = pointOf(body, foot, "Cradle", UP * 2.4),
		Jet = pointOf(body, foot, "Jet", Vector3.zero),
		Top = UP * Tune.TALL,
	}
	body.CFrame = PARK
	model.Parent = loanerFx.Folder()
	return capsule
end

local function placeCapsule(capsule: TCapsule, frame: CFrame)
	capsule.Body.CFrame = frame * capsule.Foot
end

-- Its petal `index` turned `angle` radians out about its hinge.
local function turnPetal(capsule: TCapsule, index: number, angle: number)
	local petal = capsule.Petals[index]
	if not petal or capsule.Angles[index] == angle then return end
	capsule.Angles[index] = angle
	petal.Transform = CFrame.Angles(angle, 0, 0)
end

-- Its nose at `world`; nil: on its body.
local function placeNose(capsule: TCapsule, world: CFrame?)
	local joint = capsule.Nose
	if not joint then return end
	joint.Transform = if world
		then joint.C0:Inverse() * capsule.Body.CFrame:Inverse() * world * joint.C1
		else CFrame.identity
end

local function freeCapsule(capsule: TCapsule)
	for index = 1, PETALS do
		turnPetal(capsule, index, 0)
	end
	placeNose(capsule, nil)
	capsule.Body.CFrame = PARK
	table.insert(freeCapsules, capsule)
end

-- ============================== The weapon's copy

local function newMaking(gun: TData.TGun): TMaking
	return { Gun = gun, Model = nil, Picture = nil, Step = 0, Copy = nil }
end

-- One more step of a copy of a gun's own model, COPY times the size it is held at: true once it is made (nil still when the place
-- has no such model).
local function make(making: TMaking): boolean
	making.Step += 1
	local gun = making.Gun
	if making.Step == 1 then
		local picture = GunPicture.FromGun(gun.Id)
		making.Picture = picture
		if not picture then return true end
		local model = picture.Model:Clone()
		GunPicture.HideTwins(model)
		making.Model = model
		return false
	end
	local model = making.Model :: Model
	if making.Step == 2 then
		heldSize(model, gun)
		model:ScaleTo(model:GetScale() * Tune.COPY)
		return false
	end

	local box, size = model:GetBoundingBox()
	local axes = CFrame.fromMatrix(box.Position, making.Picture.Barrel, making.Picture.Up)
	local folder = Instance.new("Folder")
	folder.Name = "LoanerWeapon"
	local turned = axes:ToObjectSpace(box)
	local copy: TCopy = {
		Folder = folder,
		Parts = {},
		Offsets = {},
		Sizes = {},
		Frames = {},
		Box = turned.XVector:Abs() * size.X + turned.YVector:Abs() * size.Y + turned.ZVector:Abs() * size.Z,
		Share = 1,
		IsParked = true,
	}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			if part:IsA("JointInstance") or part:IsA("WeldConstraint") then part:Destroy() end
			continue
		end
		if part.Transparency >= 1 then continue end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		table.insert(copy.Parts, part)
		table.insert(copy.Offsets, axes:ToObjectSpace(part.CFrame))
		table.insert(copy.Sizes, part.Size)
		table.insert(copy.Frames, PARK)
		part.CFrame = PARK
	end
	model.Parent = folder
	folder.Parent = loanerFx.Folder()
	making.Copy = copy
	return true
end

-- Drawn at `share` of its size from here on.
local function sizeCopy(copy: TCopy, share: number)
	if copy.Share == share then return end
	copy.Share = share
	for index, part in copy.Parts do
		part.Size = copy.Sizes[index] * share
	end
end

-- The copy with its middle at `frame`, its barrel along its X; nil: out of sight.
local function placeCopy(copy: TCopy, frame: CFrame?)
	if not frame and copy.IsParked then return end
	copy.IsParked = frame == nil
	local at = frame or PARK
	for index, offset in copy.Offsets do
		copy.Frames[index] = at * (offset.Rotation + offset.Position * copy.Share)
	end
	Workspace:BulkMoveTo(copy.Parts, copy.Frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ============================== Its holder

local function characterOf(show: TShow): Model?
	local character = show.Player.Character
	return if character and character.Parent then character else nil
end

local function rootOf(show: TShow): BasePart?
	local character = characterOf(show)
	local entity = if character then getCharacterEntityFromPlayer(show.Player) else nil
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

local function idOf(show: TShow): number?
	local entity = getCharacterEntityFromPlayer(show.Player)
	return if entity then World:get(entity, Components.InstanceId) else nil
end

local function isFirstPerson(show: TShow): boolean
	return show.IsOwn and ViewmodelController.IsActive
end

-- In this player's own eyes: their view, whether or not a weapon is drawn in it now (none is between two).
local function isInEyes(show: TShow): boolean
	local camera = Workspace.CurrentCamera
	-- Its own look before a shake or a kick, as ViewmodelController reads it.
	local aim = CameraController.AimCFrame.Position
	return show.IsOwn and camera ~= nil and (aim - camera.Focus.Position).Magnitude < 1.2
end

-- Where a weapon is in their hands, its barrel along X.
local function handsOf(show: TShow): CFrame?
	local camera = Workspace.CurrentCamera
	if isInEyes(show) then
		local eye = camera.CFrame
		return CFrame.fromMatrix(eye * Vector3.new(1.3, -1.4, -4.4), eye.LookVector, eye.UpVector)
	end
	local root = rootOf(show)
	if not root then return nil end
	local size = bodyFit.Of(root)
	local frame = root.CFrame
	return CFrame.fromMatrix(frame * (Vector3.new(0.7, 0.4, -1.7) * size), frame.LookVector, frame.UpVector)
end

-- The Tool in their hands when it is the loaner itself, all of it here.
local function toolOf(show: TShow): Tool?
	local character = characterOf(show)
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	if not tool then return nil end
	local gun = GunsCore.FromToolName(tool.Name)
	return if gun and gun.Id == show.Loan.Gun.Id and wholeTool(tool) then tool else nil
end

local function handleOf(show: TShow, tool: Tool): BasePart?
	local drawn = if show.IsOwn then ViewmodelController.GetHandlePart() else nil
	return drawn or tool:FindFirstChild("Handle") :: BasePart?
end

-- The fire fitted to the weapon in hand: its box in the space of the Handle it is drawn at, `share` of the Tool's own size
-- in first person, measured once a weapon and a view.
local function fit(show: TShow, tool: Tool, drawn: BasePart)
	if show.Handle == drawn then return end
	show.Handle = drawn
	local handle = tool:FindFirstChild("Handle") :: BasePart
	local share = drawn.Size.X / handle.Size.X
	local origin = handle.CFrame
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in wornLooks.ToolDescendants(tool) do
		if not part:IsA("BasePart") or part == handle or part.Transparency >= 1 then continue end
		local offset = origin:ToObjectSpace(part.CFrame)
		local half = part.Size / 2
		local reach = offset.XVector:Abs() * half.X + offset.YVector:Abs() * half.Y + offset.ZVector:Abs() * half.Z
		low = low:Min(offset.Position - reach)
		high = high:Max(offset.Position + reach)
	end
	if low.X > high.X then return end
	show.Share = share
	show.Middle = CFrame.new((low + high) / 2 * share)
	loanerFx.FitGun(
		show.Kit,
		show.Loan.Gun.ModelName,
		(high - low) * share,
		share,
		isInEyes(show),
		LOOKED[show.Loan.Gun.Hold] == true
	)
end

-- What the weapon's place is kept against, for the moment it leaves the hands: their view, or their root.
local function baseOf(show: TShow): CFrame?
	if isInEyes(show) then return Workspace.CurrentCamera.CFrame end
	local root = rootOf(show)
	return if root then root.CFrame else nil
end

-- Where the copy takes over from the weapon last drawn in their hands, its barrel along X.
local function gripOf(show: TShow): CFrame?
	local base, held = baseOf(show), show.Held
	if not base or not held then return handsOf(show) end
	local at = held.Position
	return base * (held.Rotation + at)
end

-- The held one out of sight for as long as it lasts: what is thrown is its copy, and the Tool goes a little after it.
local function hideHeld(show: TShow)
	local tool = toolOf(show)
	if not tool then return end
	for _, part in wornLooks.ToolDescendants(tool) do
		if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
	end
	local drawn = if show.IsOwn then ViewmodelController.GetHandlePart() else nil
	local view = if drawn then drawn.Parent else nil
	if not view then return end
	for _, part in view:GetDescendants() do
		if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
	end
end

local function floorUnder(at: Vector3): number
	return thrownPieces.FloorUnder(at + UP)
end

local function shake(magnitude: number, seconds: number)
	CameraController.Shake(magnitude, 0.4, seconds)
end

-- What is heard of its fire goes quiet over LOOP_FADE, whatever it is.
local function hush(show: TShow)
	local sound = show.Loop
	if not sound then return end
	show.Loop = nil
	local fade = TweenService:Create(sound, TweenInfo.new(Tune.LOOP_FADE, Enum.EasingStyle.Sine), { Volume = 0 })
	fade.Completed:Once(function()
		sound:Destroy()
	end)
	fade:Play()
end

-- Its fire is heard as cue `name` on its holder's body from here, in place of what was.
local function hear(show: TShow, name: string): Sound?
	hush(show)
	local root = rootOf(show)
	local heard = if root then SoundsCore.PlayNamedOnPart(SOUNDS, name, root) else nil
	if heard and not show.IsOwn then
		heard.Volume *= Tune.MATE_VOLUME
	end
	show.Loop = heard
	return heard
end

-- The fire heard for as long as it is held: one steady loop.
local function burnLoud(show: TShow)
	if show.HasLoop then return end
	show.HasLoop = true
	local loop = hear(show, "Held")
	if loop then loop.Looped = true end
end

-- The fire heard dying: one cue over the whole of LoanerCore.LOW_SECONDS, baked on COUGHS and how long the fire is out at each
-- (stepHeld), taken up part way by who comes to it late.
local function dieLoud(show: TShow, left: number)
	show.HasLoop = true
	local dying = hear(show, "Low")
	if dying then dying.TimePosition = math.max(LoanerCore.LOW_SECONDS - left, 0) end
end

-- ============================== Its beats

local function land(show: TShow)
	show.IsLanded = true
	local at = show.Loan.At
	local roof = show.Roof
	if roof then
		roofBreak.Free(roof)
		show.Roof = nil
	end
	loanerFx.Tail(show.Kit, nil)
	loanerFx.Slam(show.Kit, at, show.Color, Tune.REACH)
	play(show, "Slam", at)
	if not show.IsOwn then return end
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - at).Magnitude else 0
	local share = 1 - math.clamp((distance - Tune.SHAKE_NEAR) / (Tune.SHAKE_FAR - Tune.SHAKE_NEAR), 0, 1)
	if share > 0 then shake(Tune.SLAM_SHAKE * share, 0.4) end
end

local function burst(show: TShow, capsule: TCapsule?)
	show.IsOpen = true
	local top = show.Stand * (if capsule then capsule.Cradle else UP * 2.4)
	loanerFx.Burst(show.Kit, top)
	play(show, "Burst", top)
	if capsule and capsule.Nose then
		-- Aside, so it never crosses the weapon hanging over the middle.
		local aside = show.Stand.RightVector * (if random:NextNumber() < 0.5 then -1 else 1)
		show.Nose = {
			At = (capsule.Body.CFrame * capsule.NoseRest).Position,
			Velocity = UP * Tune.NOSE_UP + aside * Tune.NOSE_ASIDE + show.Stand.LookVector * Tune.NOSE_AWAY,
			Axis = show.Stand.LookVector,
			Angle = 0,
			Bounces = 0,
			From = nil,
		}
	end
	if not show.IsOwn then return end
	shake(Tune.BURST_SHAKE, 0.25)
	fovPunch.Hold("Loaner", Tune.SQUEEZE, 0.12)
end

-- The body sinks and leans back under what lands in its hands, and comes up out of it.
local function catch(show: TShow)
	if show.HasCaught then return end
	show.HasCaught = true
	BodyPoseController.Stance(characterOf(show), Tune.CATCH_LEAN, Tune.CATCH_DROP, Tune.CATCH_NOD)
end

local function standUp(show: TShow)
	if show.IsUpright or not show.HasCaught then return end
	show.IsUpright = true
	BodyPoseController.Stance(characterOf(show), 0, 0, 0)
end

local function powerUp(show: TShow, hands: CFrame)
	local root = rootOf(show)
	local feet = if root then root.Position - UP * 3 * bodyFit.Of(root) else hands.Position - UP * 3
	local isFirst = isInEyes(show)
	-- By the lens a burst at the hands is a white screen: a little ahead of them.
	local at = if isFirst then hands.Position + Workspace.CurrentCamera.CFrame.LookVector * 3 else hands.Position
	loanerFx.PowerUp(show.Kit, at, feet, Tune.POWER_REACH, isFirst)
	play(show, "PowerUp", hands.Position)
	BodyPoseController.Kick(characterOf(show), Tune.KICK)
	if not show.IsOwn then return end
	ViewmodelController.Flourish()
	fovPunch.Hold("Loaner", 0, 0.05)
	fovPunch.Punch(Tune.PUNCH, Tune.PUNCH_SECONDS)
	shake(Tune.POWER_SHAKE, 0.35)
	CameraController.SetRecoilSpring(Tune.RECOIL_HZ, Tune.RECOIL_DAMP, Tune.RECOIL_ROLL)
	CameraController.AddRecoil(RECOIL, RECOIL * 0.3 * random:NextNumber(-1, 1))
end

-- ============================== The capsule's frame

local function shudder(clock: number, size: number): CFrame
	return CFrame.new(math.noise(clock * 27, 1.7) * size, 0, math.noise(clock * 25, 6.1) * size)
		* CFrame.Angles(math.noise(clock * 22, 3.3) * size, 0, math.noise(clock * 24, 8.9) * size)
end

local function stepFall(show: TShow, capsule: TCapsule?, left: number, dt: number)
	local at = show.Loan.At
	local share = 1 - left / LoanerCore.FALL_SECONDS
	loanerFx.DrawMark(show.Kit, at, math.clamp(share, 0, 1), left, dt)
	if not capsule then return end
	local roof = show.Roof
	local spin = CFrame.Angles(0, Tune.SPIN * left, 0)
	local foot
	if roof then
		if roofBreak.Step(roof, left) then
			-- Its clip is the whole fall's and ends on the slam: through the rock, what is left of it.
			local sound = play(show, "Fall", at)
			if sound then sound.TimePosition = math.max(LoanerCore.FALL_SECONDS - left, 0) end
			local magnitude, seconds = roofBreak.Feel(roof)
			if show.IsOwn and magnitude > 0 then shake(magnitude, seconds) end
		end
		foot = at + UP * roofBreak.HeightAt(roof, left)
		-- In the rock nothing burns.
		if not roof.IsBroken then
			placeCapsule(capsule, PARK)
			return
		end
	else
		foot = at + show.Way * Tune.SPEED * left
	end
	local frame = CFrame.new(foot) * show.Lean * show.Stand.Rotation * spin
	show.Frame = frame
	placeCapsule(capsule, frame)
	loanerFx.Tail(show.Kit, frame * CFrame.new(capsule.Jet + UP * 1.2))
end

-- Down, `age` seconds: sunk and sprung back, coming upright, shuddering harder until it bursts.
local function stepStand(show: TShow, capsule: TCapsule, clock: number, age: number, dt: number)
	local decay = math.exp(-Tune.SETTLE * age)
	local wave = decay * math.cos(age * Tune.SETTLE_HZ)
	local lean = show.Lean:Lerp(CFrame.identity, 1 - wave)
	local frame = CFrame.new(show.Loan.At - UP * (Tune.SINK * wave)) * lean * show.Stand.Rotation
	local open = age - LoanerCore.OPEN_SECONDS
	local isDud = show.Weapon == "Over" and not show.IsOpen
	if open < 0 and not isDud then
		local strain = math.clamp(age / LoanerCore.OPEN_SECONDS, 0, 1) ^ 2
		frame *= shudder(clock, Tune.SHUDDER * strain)
		for index = 1, PETALS do
			turnPetal(capsule, index, Tune.STRAIN * strain * (0.5 + math.abs(math.noise(clock * 19, index * 3.7))))
		end
		loanerFx.Strain(show.Kit, frame * (capsule.Cradle + UP * 0.6), strain, dt)
	elseif show.IsOpen and not show.IsGoing then
		-- Thrown down onto the floor, knocking on it.
		for index = 1, PETALS do
			local t = open - Tune.CLEAR - (index - 1) * Tune.PETAL_GAP
			local down = math.clamp(t / Tune.FLOP, 0, 1)
			local angle = Tune.STRAIN + (Tune.OPEN - Tune.STRAIN) * down * down
			local since = t - Tune.FLOP
			if since > 0 and since < Tune.BOUNCE_SECONDS then
				local u = since / Tune.BOUNCE_SECONDS
				angle -= Tune.BOUNCE * math.abs(math.sin(u * math.pi * 2)) * (1 - u) ^ 2
			end
			turnPetal(capsule, index, angle)
		end
	end
	show.Frame = frame
	placeCapsule(capsule, frame)
end

-- Its nose on its arc, down, bouncing, lying on its side.
local function stepNose(show: TShow, capsule: TCapsule, nose: TNose, dt: number)
	if nose.From then return end
	if nose.Bounces < 3 then
		nose.Velocity -= UP * Tune.PULL * dt
		nose.At += nose.Velocity * dt
		nose.Angle += Tune.NOSE_SPIN * dt / (1 + nose.Bounces)
		local floor = show.Loan.At.Y + Tune.NOSE_LIE
		if nose.At.Y < floor and nose.Velocity.Y < 0 then
			nose.At = Vector3.new(nose.At.X, floor, nose.At.Z)
			nose.Velocity = Vector3.new(nose.Velocity.X * 0.4, -nose.Velocity.Y * 0.34, nose.Velocity.Z * 0.4)
			nose.Bounces += 1
			if nose.Bounces == 3 then
				-- Over onto its side.
				nose.Angle = math.round(nose.Angle / math.pi) * math.pi + math.pi / 2
			end
		end
	end
	placeNose(capsule, CFrame.new(nose.At) * CFrame.fromAxisAngle(nose.Axis, nose.Angle) * show.Stand.Rotation)
end

-- Leaving, `t` seconds in: its petals clap shut under its lid hopping back on, it crouches, and goes up the way it came.
local function stepLeave(show: TShow, capsule: TCapsule, clock: number, t: number)
	if not show.IsLeaving then
		show.IsLeaving = true
		play(show, "Leave", show.Loan.At)
	end
	for index = 1, PETALS do
		local from = if show.IsOpen then Tune.OPEN else 0
		local u = math.clamp((t - (index - 1) * Tune.PETAL_GAP) / Tune.FOLD, 0, 1)
		turnPetal(capsule, index, from * (1 - u * u))
	end
	local crouch = 0
	local nose = show.Nose
	if nose then
		local rest = capsule.Body.CFrame * capsule.NoseRest
		nose.From = nose.From or CFrame.new(nose.At) * CFrame.fromAxisAngle(nose.Axis, nose.Angle) * show.Stand.Rotation
		local u = math.clamp((t - 0.06) / Tune.LID, 0, 1)
		if u < 1 then
			-- A hop of its own up and over, faster as it drops onto the shell.
			local along = u * u * (1.4 - 0.4 * u)
			local from = nose.From :: CFrame
			placeNose(capsule, from:Lerp(rest, along) + UP * (5.4 * u * (1 - u) * 2))
		else
			show.Nose = nil
			placeNose(capsule, nil)
		end
	end
	if not show.IsShut and t >= 0.06 + Tune.LID then
		show.IsShut = true
		loanerFx.Clap(show.Kit, show.Stand * capsule.Top)
	end
	if show.IsShut then
		local since = t - 0.06 - Tune.LID
		crouch = 0.42 * math.exp(-9 * since) * math.cos(since * 20)
	end

	local climb = t - Tune.GO
	if climb <= 0 then
		placeCapsule(capsule, show.Stand * CFrame.new(0, -crouch, 0) * shudder(clock, 0.05 * smooth(t / Tune.GO)))
		return
	end
	if not show.IsGoing then
		show.IsGoing = true
		loanerFx.Lift(show.Kit, show.Loan.At)
	end
	local height = 0.5 * Tune.CLIMB * climb * climb
	local frame = show.Stand * CFrame.new(0, height, 0) * CFrame.Angles(0, Tune.SPIN * climb * climb, 0)
	local high = show.High
	local exit = show.Exit
	if high then
		-- Back out through the rock over it.
		if height + Tune.TALL >= high then
			local rock = boreFx.NewRunner(Tune.RADIUS)
			local roof = show.Loan.At + UP * high
			boreFx.Break(rock, roof, show.Loan.At.Y, nil, true)
			boreFx.Through(rock, show.Loan.At.Y)
			boreFx.FreeRunner(rock)
			show.IsAway = true
		end
	elseif climb >= Tune.CLIMB_SECONDS then
		if not exit then
			exit = skyExit.NewAround(UP * Tune.TALL / 2, Tune.TALL / 2, clock)
			show.Exit = exit
			loanerFx.Tail(show.Kit, nil)
		end
		local pushed = skyExit.Step(exit :: skyExit.TExit, frame, clock)
		if pushed then
			placeCapsule(capsule, pushed)
			return
		end
		show.IsAway = true
	end
	if show.IsAway then
		loanerFx.Tail(show.Kit, nil)
		show.Capsule = nil
		freeCapsule(capsule)
		return
	end
	placeCapsule(capsule, frame)
	loanerFx.Tail(show.Kit, frame * CFrame.new(capsule.Jet - UP * 0.4))
end

local function stepCapsule(show: TShow, clock: number, dt: number)
	if show.IsAway then return end
	local loan = show.Loan
	local capsule = show.Capsule
	local left = loan.LandAt - clock
	if left > 0 then
		stepFall(show, capsule, left, dt)
		return
	end
	if not show.IsLanded then land(show) end
	local age = -left
	loanerFx.FlashMark(show.Kit, loan.At, age)
	if not capsule then
		show.IsAway = age > 1
		return
	end
	local leaveAt = if show.IsOpen then loan.HeldAt + Tune.STAY else math.huge
	if show.Weapon == "Over" and not show.IsOpen then leaveAt = loan.LandAt + Tune.DUD end
	if clock < leaveAt then
		stepStand(show, capsule, clock, age, dt)
	else
		stepLeave(show, capsule, clock, clock - leaveAt)
	end
	local nose = show.Nose
	if nose and show.Capsule then stepNose(show, capsule, nose, dt) end
end

-- ============================== The weapon's frame

-- Side on to the eye, its barrel climbing `rollDeg`, turned `turn` radians about the upright.
local function sideOn(at: Vector3, rollDeg: number, turn: number): CFrame
	local camera = Workspace.CurrentCamera
	local away = if camera then flatOf(camera.CFrame.Position - at, Vector3.zAxis) else Vector3.zAxis
	return CFrame.fromMatrix(at, UP:Cross(away).Unit, UP)
		* CFrame.Angles(0, turn, 0)
		* CFrame.Angles(0, 0, math.rad(rollDeg))
end

local function hangPoint(show: TShow): Vector3
	local at = show.Loan.At
	local hands = handsOf(show)
	local toward = if hands then hands.Position - at else Vector3.zero
	return at + UP * Tune.HIGH + Vector3.new(toward.X, 0, toward.Z) * Tune.NEARER
end

-- `u` of the way from the capsule to the hands.
-- What a copy in the hands is drawn at, so nothing jumps as the Tool takes its place or leaves it.
local function handShare(show: TShow): number
	local share = if show.Handle then show.Share elseif isInEyes(show) then Tune.VIEW else 1
	return share / Tune.COPY
end

local function stepFlight(show: TShow, copy: TCopy, u: number)
	local cradle = show.Stand * (if show.Capsule then show.Capsule.Cradle else UP * 2.4)
	local hang = hangPoint(show)
	local frame
	if u < Tune.HANG then
		local rise = math.clamp(u / Tune.RISE, 0, 1)
		local out = 1 - (1 - rise) ^ 3
		-- Still easing over the top as it hangs: nothing in the air stops dead.
		local over = math.sin(math.clamp((u - Tune.RISE) / (Tune.HANG - Tune.RISE), 0, 1) * math.pi) * 0.25
		frame = sideOn(
			cradle:Lerp(hang, out) + UP * over,
			90 + (Tune.ROLL - 90) * out,
			(1 - out) * Tune.TURNS * 2 * math.pi
		)
		if u >= Tune.RISE and not show.HasShone then
			show.HasShone = true
			loanerFx.Shine(show.Kit, frame.Position)
		end
	else
		local hands = handsOf(show)
		if not hands then return end
		if u > 0.84 then catch(show) end
		local dive = ((u - Tune.HANG) / (1 - Tune.HANG)) ^ 2.4
		local from = sideOn(hang, Tune.ROLL, 0)
		frame = from:Lerp(hands, dive) + UP * (1.2 * (1 - dive) * math.sin(dive * math.pi))
	end
	-- Standing on its end between the claws it is small enough to, and it grows only as fast as it climbs: a long one came up
	-- through the nose and down through the floor. In the hands it is the size it is held at.
	local size
	if u < Tune.HANG then
		local small = math.min(Tune.CRADLE_TALL / copy.Box.X, Tune.CRADLE_WIDE / math.max(copy.Box.Y, copy.Box.Z), 1)
		local climbed = (frame.Position.Y - cradle.Y) * (1 - Tune.CLEARS) / (copy.Box.X / 2)
		size = math.min(math.max(small + climbed, smooth(u / Tune.HANG)), 1)
	else
		local dive = (u - Tune.HANG) / (1 - Tune.HANG)
		size = 1 + (handShare(show) - 1) * dive ^ 3
	end
	sizeCopy(copy, size)
	show.CopyAt = frame
	placeCopy(copy, frame)
	loanerFx.Fly(show.Kit, frame)
end

-- It bursts where it is, whatever ended it.
local function shatter(show: TShow, at: Vector3)
	show.Weapon = "Over"
	local copy = show.Copy
	if copy then placeCopy(copy, nil) end
	loanerFx.Fly(show.Kit, nil)
	loanerFx.LetGo(show.Kit)
	local eye = Workspace.CurrentCamera
	local isNear = isInEyes(show) and (at - eye.CFrame.Position).Magnitude < Tune.NEAR
	-- Out from the lens, or its bricks are the whole picture.
	if isNear then
		at += eye.CFrame.LookVector * Tune.NEAR_OUT
	end
	loanerFx.Break(
		show.Kit,
		at,
		loanerColors[show.Loan.Gun.ModelName] or { loanerFx.Power.Hue },
		floorUnder(at),
		isNear
	)
end

-- What rides it in the hands, and its coughs over the last of the charge.
local function stepHeld(show: TShow, clock: number, dt: number)
	local tool = toolOf(show)
	local root = rootOf(show)
	local handle = if tool then handleOf(show, tool) else nil
	if tool and handle then
		fit(show, tool, handle)
		local base = baseOf(show)
		local at = handle.CFrame
		if base then
			show.Held = base:ToObjectSpace(CFrame.fromMatrix(at * show.Middle.Position, at.LookVector, at.UpVector))
		end
	end
	show.HolderId = idOf(show)
	show.Heat = math.max(show.Heat - dt / Tune.COOL, 0)
	local isFirst = isFirstPerson(show)

	local endsAt = show.Loan.EndsAt
	local left = if endsAt then math.max(endsAt - clock, 0) else math.huge
	local power = 1
	if left < LoanerCore.LOW_SECONDS then
		local gone = 1 - left / LoanerCore.LOW_SECONDS
		local due = 0
		for index, at in COUGHS do
			if left <= at then due = index end
		end
		if show.Coughs == 0 then dieLoud(show, left) end
		if due > show.Coughs then
			show.Coughs = due
			show.CoughedAt = clock
			loanerFx.Cough(show.Kit, gone)
			BodyPoseController.Kick(characterOf(show), 0.5 + 0.7 * gone)
			if show.IsOwn then
				ViewmodelController.Kick(0.35 + 0.5 * gone)
				shake(0.12 + 0.2 * gone, 0.16)
			end
		end
		-- Out for a blink at each cough, a longer one each time, and thinner between them.
		power = if clock - show.CoughedAt < 0.1 + 0.16 * gone then 0 else 1 - 0.55 * gone
	end
	loanerFx.Ride(
		show.Kit,
		if isInEyes(show) then nil else root,
		handle,
		show.Middle,
		power,
		isFirst,
		show.Heat,
		if isFirst then WeaponController.SightsUp() else 0
	)
	show.Power = if tool then power else 0

	if not show.IsOwn or not handle or power <= 0 then return end
	local firedAt = WeaponController.FiredAt
	local since = firedAt - show.ShotAt
	if since < Tune.SHOT_GAP then return end
	show.ShotAt = firedAt
	local gun = show.Loan.Gun
	loanerFx.Shot(show.Kit, math.clamp(since / Tune.SHOT_WHOLE, Tune.SHOT_LEAST, 1), SWINGS[gun.Spell or ""] == true)
end

-- Thrown away, `t` seconds after it left the hands.
local function stepThrown(show: TShow, copy: TCopy, t: number)
	local from = show.ThrownFrom
	local at = from.Position + show.ThrownWay * t - UP * (0.5 * Tune.THROW_PULL * t * t)
	local axis = UP:Cross(flatOf(show.ThrownWay, Vector3.zAxis))
	if t >= Tune.BREAK_AT then
		shatter(show, at)
		return
	end
	local small = handShare(show)
	sizeCopy(copy, small + (1 - small) * smooth(t / Tune.THROW_GROW))
	placeCopy(copy, CFrame.new(at) * CFrame.fromAxisAngle(axis, Tune.THROW_SPIN * t) * from.Rotation)
end

-- Over: dry, it clicks and is thrown; anything else and it bursts where it is.
local function stepEnd(show: TShow, clock: number, endedAt: number)
	hush(show)
	local copy = show.Copy
	local state = show.Weapon
	local isDry = show.Loan.Why == LoanerCore.EEnds.Dry
	if state == "In" then
		show.Weapon = "Over"
		if copy then placeCopy(copy, nil) end
	elseif state == "Flying" then
		shatter(show, show.CopyAt.Position)
	elseif state == "Waiting" or state == "Held" then
		local hands = gripOf(show)
		if not hands or not isDry or not copy then
			shatter(show, if hands then hands.Position else show.CopyAt.Position)
			return
		end
		if show.ThrownAt < 0 then
			show.ThrownAt = endedAt + Tune.CLICK
			loanerFx.Click(show.Kit)
			loanerFx.Rest(show.Kit)
			play(show, "Dry", hands.Position)
			BodyPoseController.Kick(characterOf(show), 1)
			if show.IsOwn then ViewmodelController.Kick(0.9) end
		end
		if clock < show.ThrownAt then
			-- The Tool may be gone at the server's word: until it is thrown the copy is what they hold.
			if not toolOf(show) then
				sizeCopy(copy, handShare(show))
				placeCopy(copy, hands)
			end
			return
		end
		show.Weapon = "Thrown"
		show.ThrownFrom = hands
		local ahead, aside = hands.XVector, hands.XVector:Cross(UP)
		show.ThrownWay = flatOf(ahead, Vector3.zAxis) * Tune.THROW_AHEAD + UP * Tune.THROW_UP + aside * Tune.THROW_ASIDE
		if isInEyes(show) then
			local eye, to = CameraController.AimCFrame, Tune.THROW_TO
			local out = flatOf(eye.LookVector, Vector3.zAxis)
			local goal = eye.Position + out:Cross(UP) * to.X + UP * to.Y + out * to.Z
			show.ThrownWay = (goal - hands.Position) / Tune.BREAK_AT + UP * (0.5 * Tune.THROW_PULL * Tune.BREAK_AT)
		end
		loanerFx.LetGo(show.Kit)
		hideHeld(show)
		play(show, "Throw", hands.Position)
		if show.IsOwn then shake(0.3, 0.2) end
	end
	if show.Weapon == "Thrown" and copy then stepThrown(show, copy, clock - show.ThrownAt) end
end

local function stepWeapon(show: TShow, clock: number, dt: number)
	local loan = show.Loan
	if clock > loan.HeldAt + Tune.CATCH or loan.EndedAt then standUp(show) end
	local endedAt = loan.EndedAt
	if endedAt then
		stepEnd(show, clock, endedAt)
		if show.HasReturned or loan.Why ~= LoanerCore.EEnds.Dry or clock < endedAt + LoanerCore.DRY_SECONDS then
			return
		end
		show.HasReturned = true
		local hands = handsOf(show)
		if hands then play(show, "Return", hands.Position) end
		BodyPoseController.Kick(characterOf(show), 1.6)
		return
	end

	local openAt = loan.LandAt + LoanerCore.OPEN_SECONDS
	local copy = show.Copy
	if show.Weapon == "In" then
		if clock < openAt then return end
		if not show.IsOpen then burst(show, show.Capsule) end
		show.Weapon = "Flying"
	end
	if show.Weapon == "Flying" then
		if clock < loan.HeldAt then
			if copy then stepFlight(show, copy, (clock - openAt) / (loan.HeldAt - openAt)) end
			return
		end
		show.Weapon = "Waiting"
		loanerFx.Fly(show.Kit, nil)
		catch(show)
		local hands = handsOf(show)
		if hands then powerUp(show, hands) end
		burnLoud(show)
	end
	if show.Weapon == "Waiting" then
		-- The Tool may be a moment behind it: until then the copy is what they hold.
		local hands = handsOf(show)
		if toolOf(show) or clock > loan.HeldAt + Tune.WAIT then
			show.Weapon = "Held"
			if copy then placeCopy(copy, nil) end
		elseif copy and hands then
			show.CopyAt = hands
			sizeCopy(copy, handShare(show))
			placeCopy(copy, hands)
		end
	end
	stepHeld(show, clock, dt)
end

-- ============================== Public

-- This player's next is `gun` (nil: none): its copy and a set are built before it falls.
function loanerShow.Ready(gun: TData.TGun?)
	if gun == readyGun then return end
	readyGun = gun
	readyMaking = if gun then newMaking(gun) else nil
	if readyCopy then readyCopy.Folder:Destroy() end
	readyCopy = nil
end

-- What is built ahead, a piece a frame: a set and a capsule for each of the squad, this player's own weapon, what is thrown.
local function warm()
	if not readyGun then return end
	local making = readyMaking
	if making then
		if not make(making) then return end
		readyMaking = nil
		readyCopy = making.Copy
		return
	end
	local count = math.clamp(#Players:GetPlayers(), 1, Tune.SQUAD)
	if not loanerFx.Warm(count) then return end
	if #freeCapsules < count and not isMissing then
		local made = newCapsule()
		if made then table.insert(freeCapsules, made) end
		return
	end
	if loanerFx.WarmLandings() then loanerFx.WarmPieces() end
end

local function free(show: TShow)
	local capsule = show.Capsule
	if capsule then freeCapsule(capsule) end
	hush(show)
	if show.Copy then show.Copy.Folder:Destroy() end
	if show.Roof then roofBreak.Free(show.Roof) end
	loanerFx.LetGo(show.Kit)
	loanerFx.FreeKit(show.Kit)
	if show.IsOwn then fovPunch.Hold("Loaner", 0, 0.1) end
	if show.HasCaught and not show.IsUpright then BodyPoseController.Stance(characterOf(show), 0, 0, 0) end
end

-- `player`'s capsule is on its way (`loan` is LoanerController's own: its end is read off it).
function loanerShow.Drop(player: Player, loan: TLoan)
	for index, show in shows do
		if show.Player ~= player then continue end
		free(show)
		table.remove(shows, index)
		break
	end

	local isOwn = player == LocalPlayer
	local at = loan.At
	local camera = Workspace.CurrentCamera
	local entity = getCharacterEntityFromPlayer(player)
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	local holder = if root then root.Position elseif camera then camera.CFrame.Position else at + Vector3.zAxis
	local toward = flatOf(holder - at, Vector3.zAxis)
	local eye = if camera then camera.CFrame.Position else holder
	local high = bore.RoofOver(at)
	local lean = math.rad(Tune.LEAN)
	local way = if high then UP else UP * math.cos(lean) - flatOf(eye - at, toward) * math.sin(lean)

	local copy = nil
	if isOwn and readyGun == loan.Gun then
		copy, readyCopy = readyCopy, nil
		readyGun, readyMaking = nil, nil
	end
	local show: TShow = {
		Player = player,
		IsOwn = isOwn,
		Loan = loan,
		Kit = loanerFx.TakeKit(if isOwn then 1 else Tune.MATE),
		Capsule = table.remove(freeCapsules) or newCapsule(),
		Stand = CFrame.lookAt(at, at - toward),
		Way = way,
		Lean = fallLean(way),
		Color = boreFx.FloorColor(at),
		Frame = PARK,
		Roof = if high then roofBreak.New(at, Tune.TALL, Tune.RADIUS, {}) else nil,
		High = high,
		Exit = nil,
		Nose = nil,
		IsLanded = false,
		IsOpen = false,
		Loop = nil,
		HasLoop = false,
		IsLeaving = false,
		IsShut = false,
		IsGoing = false,
		IsAway = false,
		Weapon = "In",
		Copy = copy,
		CopyAt = PARK,
		Making = if copy then nil else newMaking(loan.Gun),
		HasShone = false,
		HasCaught = false,
		IsUpright = false,
		Handle = nil,
		Share = 1,
		Middle = CFrame.identity,
		Held = nil,
		Power = 0,
		Heat = 0,
		HolderId = nil,
		Coughs = 0,
		CoughedAt = -math.huge,
		ShotAt = os.clock(),
		ThrownAt = -1,
		ThrownFrom = PARK,
		ThrownWay = Vector3.zero,
		HasReturned = false,
	}
	table.insert(shows, show)
	if not high then play(show, "Fall", at) end
	if isOwn then SoundsCore.PlayUINamed(SOUNDS, "Call") end
end

-- Everything of `player`'s gone at once: they left.
function loanerShow.Leave(player: Player)
	for index, show in shows do
		if show.Player ~= player then continue end
		free(show)
		table.remove(shows, index)
		return
	end
end

-- Everything gone at once (a run starting over).
function loanerShow.Clear()
	for _, show in shows do
		free(show)
	end
	table.clear(shows)
	-- What it threw is still under way: seen under the floor by the clock as it is now.
	settleUntil = 0
	loanerFx.Clear()
end

-- The loan whose weapon threw the blow of the body `attackerId`, in hand and burning now: this player's only by its own shots,
-- a teammate's by any.
local function chargedBy(attackerId: number): TShow?
	if attackerId == 0 then return nil end
	for _, show in shows do
		if show.Weapon ~= "Held" or show.Power <= 0 or show.HolderId ~= attackerId then continue end
		if show.IsOwn and os.clock() - WeaponController.FiredAt > Tune.HIT_WINDOW then return nil end
		return show
	end
	return nil
end

targetHits.Damaged:Connect(function(_bodyId: number, attackerId: number, _damage: number, chest: Vector3)
	if #shows == 0 then return end
	local show = chargedBy(attackerId)
	if show then loanerFx.Hit(show.Kit, chest) end
end)

targetHits.Killed:Connect(
	function(_bodyId: number, killerId: number, _damage: number, _isOverkill: boolean, chest: Vector3)
		if #shows == 0 then return end
		local show = chargedBy(killerId)
		if not show then return end
		show.Heat = math.min(show.Heat + Tune.KILL_HEAT, 1)
		loanerFx.Kill(show.Kit, chest)
	end
)

-- Once a frame at `clock` (TimeCore.GameClock) and `scale` (its speed).
function loanerShow.Step(clock: number, scale: number)
	-- A run starting over sets the match's clock back.
	if clock < lastClock then
		loanerShow.Clear()
		lastClock = clock
	end
	local dt = math.min(clock - lastClock, 1 / 10)
	lastClock = clock
	if #shows == 0 then
		warm()
		if clock > settleUntil and not loanerFx.IsBusy() then return end
	else
		settleUntil = clock + 3
	end

	local isCopying = false
	for index = #shows, 1, -1 do
		local show = shows[index]
		-- One step of one copy a frame: four at once is a long one.
		local making = show.Making
		if making and not isCopying then
			isCopying = true
			if make(making) then
				show.Making = nil
				show.Copy = making.Copy
			end
		end
		stepCapsule(show, clock, dt)
		stepWeapon(show, clock, dt)
		loanerFx.StepLight(show.Kit, show.Power, dt)
		local endedAt = show.Loan.EndedAt
		if show.Weapon == "Over" and show.IsAway and endedAt and clock > endedAt + 1.2 then
			free(show)
			table.remove(shows, index)
		end
	end
	loanerFx.Step(scale)
	if bore.HasRoof() then boreFx.Step(scale) end
end

return loanerShow
