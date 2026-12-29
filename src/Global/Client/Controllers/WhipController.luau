-- The Whip in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 2 Epic): carried coiled in the
-- right hand and cracked down the aim (Client/Utils/whipMotion), its lash's bones turned every frame to unroll, throw,
-- crack, fall, hang and roll back up, never under the floor, its cracker lit, and every crack drawn
-- (Client/Utils/whipFx): the ribbon behind the lash's end, the crack where the cracker breaks, the bodies it catches.
-- The cracks come from WeaponController (SpellCasters.Crack), own and others'; what they hit is the server's
-- (WeaponService's Spells/Crack, RangeService, on WhipCore's numbers), and the lash breaks where the server deals it,
-- from the same feet, way and reach. In first person ViewmodelController draws it, posed and bent from here
-- (Posers.Whip, Benders.Whip), its copy following the held tool's bones. The arm and the grip are written after the
-- Animator, on each client, for every whip it sees. Its sounds (Sounds.Guns.Whip) are played here: the throw at the
-- press, the crack where the cracker breaks, a snap on the first body caught at the sweet spot (Sounds.md, "The
-- Whip"). A bag the tree lacks plays nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local whipFx = require(script.Parent.Parent.Utils.whipFx)
local whipLash = require(script.Parent.Parent.Utils.whipLash)
local whipMotion = require(script.Parent.Parent.Utils.whipMotion)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local WhipCore = require(ReplicatedStorage.GlobalShared.Core.WhipCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local WhipTune = WhipCore.Tune
-- Every body drawn here, the match's and the range's dummies alike.
local DrawnBodiesQuery = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()

local WhipController = {}

local SOUND_GROUP = "Guns.Whip"

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
WhipController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The cracker's light is written when it moves this much.
	GLOW_STEP = 0.05,
	-- A body's own width and its chest over its feet, for which bodies the crack shows catching (the server decides).
	BODY_RADIUS = 1,
	CHEST = 2.5,
	-- The view's answer to its own crack: a small jolt, more when its sweet spot caught a body.
	CRACK_SHAKE = 0.35,
	SNAP_SHAKE = 0.8,
	SHAKE_ROUGHNESS = 0.06,
	SHAKE_SECONDS = 0.18,
	-- The sounds: voices a take in each pool.
	SOUND_VOICES = 3,
	-- The floor under the cracker, and under the knot (the lash lies on it), is looked for this far down; the crack
	-- marks it only within MARK_HEIGHT of it.
	FLOOR_PROBE = 12,
	MARK_HEIGHT = 4,
	-- The ribbon runs from the cracker to the joint this many back up the lash.
	RIBBON_JOINTS = 3,
	-- In first person the ribbon is lit only from this share of the way to the crack: through the wind-up the lash's
	-- end passes by the eye and its ribbon filled the view.
	CLOSE_RIBBON_FROM = 0.6,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
})

-- Where the whip's palm closes in a third-person arm (its space): inside the fist, not on the arm's end face (there
-- the whip read as held at the fingertips, 2026-12-03).
local HAND_GRIP = CFrame.new(0, -0.65, 0)
-- The holder's feet under the head a crack leaves from (WeaponService's origin).
local FEET_UNDER_EYE = 3 + GunsCore.Tune.EYE_HEIGHT
-- A target ahead when no crack has been thrown yet (torso space): the hand only aims at one through a crack.
local NO_TARGET = Vector3.new(0, -1, -12)

-- A crack thrown: the whip as its holder has it (its sweet spot's size), the feet, way and reach the server took, and
-- where its cracker breaks.
type TCrack = {
	Gun: TData.TGun,
	Feet: Vector3,
	Way: Vector3,
	Reach: number,
	Target: Vector3,
	IsOwn: boolean,
	HasBroken: boolean,
}

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Lash: whipLash.TLash,
	State: whipMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	Surfaces: { SurfaceAppearance },
	Glow: number,
	-- Where the palm closes, in its Handle's space at the tool's unit size (the lash is read at that size too), and
	-- how many times an avatar's own size the holder's body is this frame (bodyFit: the motion is keyed for an avatar,
	-- and grown as it is written).
	Palm: Vector3,
	Scale: number,
	Crack: TCrack?,
	-- The crack's target and the world's down in the lash's plane.
	Plane: whipLash.TPlane,
	-- The bones written at rest last frame (nothing to write again).
	IsAtRest: boolean,
	NextGlintAt: number,
}

local helds: { [Model]: THeld } = {}
-- The tool each character held when last looked at (a holder downed keeps it there, so it is not taken up again
-- until its next crack, which cast takes up).
local seenTools: { [Model]: Tool? } = {}
-- What the whip's casts look at in the lobby, which has no arena: its own world (made on first use).
local lobbyParams: RaycastParams? = nil
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}
-- Sound pools by bag; the holder's own cracks have pools of their own (SoundsCore merges a cue's repeats).
local soundPools: { [string]: { SoundsCore.TSoundPool } } = {}
local ownSoundPools: { [string]: { SoundsCore.TSoundPool } } = {}

-- ================================================================ Building

local function surfacesOf(tool: Tool): { SurfaceAppearance }
	local surfaces = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("SurfaceAppearance") then surfaces[#surfaces + 1] = descendant end
	end
	return surfaces
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local unit = bodyFit.Unit(tool)
	local lash = whipLash.Read(handle, unit)
	if not lash then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Lash = lash,
		State = whipMotion.New(lash.Rest),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Surfaces = surfacesOf(tool),
		Glow = -1,
		Palm = gunGrips(gun, handle, tool).Right / unit,
		Scale = 1,
		Crack = nil,
		Plane = whipLash.NewPlane(),
		IsAtRest = false,
		NextGlintAt = 0,
	}
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	torsoFrames[character] = nil
	if held.Tool.Parent then whipLash.Rest(held.Lash) end
	whipFx.Drop(character)
end

-- ================================================================ Posing

-- The torso's frame the motion is written in: the torso's place, the body's facing (it faces the aim while armed).
local function torsoFrameOf(held: THeld): CFrame?
	local torso, root = held.Torso, held.Root
	if not torso or not root then return nil end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(torso.Position, torso.Position + flat)
end

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the whip is drawn this frame and its part: first person's copy, else the held tool's own.
local function drawnHandle(held: THeld): (CFrame?, BasePart?)
	if isOwnView(held) then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

-- How many times its unit size the whip is drawn this frame: the body's size, or 1 for first person's copy.
local function drawnScale(held: THeld): number
	return if isOwnView(held) then 1 else held.Scale
end

-- The lash part's frame for the whip drawn at `handle`, `scale` times its unit size.
local function lashFrame(held: THeld, handle: CFrame, scale: number): CFrame
	return handle * bodyFit.Sized(held.Lash.Offset, scale)
end

local function setGlow(held: THeld)
	local glow = whipMotion.Glow(held.State)
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- ================================================================ Sounds

local function playPooled(node: string, at: Vector3, isOwn: boolean)
	local cache = if isOwn then ownSoundPools else soundPools
	local pools = cache[node] or {}
	-- Asked again while empty: the bag may not be in the tree yet.
	if #pools == 0 then
		pools = SoundsCore.CreateVariantPools(SOUND_GROUP, node, Tune.SOUND_VOICES)
		cache[node] = pools
	end
	SoundsCore.PlayPooledRandom(pools, at)
end

-- ================================================================ Casts

-- The arena in a match (sightCast's own), the lobby's world in the lobby (its range's walls and floor).
local function castParams(): RaycastParams?
	if Workspace:FindFirstChild("Arena") then return nil end
	if lobbyParams then return lobbyParams end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	lobbyParams = params
	return params
end

local function worldCast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, castParams())
end

-- ================================================================ The crack

-- The bodies drawn at the crack's sweet spot and along its lash: each shown caught (whipFx), the sweet spot's heard.
-- What it hits is still the server's; this only puts the snap on the cracker instead of a round trip after it.
-- Returns whether any body was at the sweet spot.
local function showCaught(crack: TCrack): boolean
	local feet, way = crack.Feet, crack.Way
	local isSnapped = false
	for _, cframe in DrawnBodiesQuery do
		local position = (cframe :: CFrame).Position
		if math.abs(position.Y - feet.Y) > WhipTune.HEIGHT then continue end
		local place = WhipCore.Place(
			position.X - feet.X,
			position.Z - feet.Z,
			Tune.BODY_RADIUS,
			way.X,
			way.Z,
			crack.Reach,
			crack.Gun
		)
		if place == "None" then continue end
		local chest = position + Vector3.yAxis * Tune.CHEST
		local isTip = place == "Tip"
		whipFx.Struck(chest, way, isTip)
		if not isTip then continue end
		if not isSnapped then playPooled("Snap", chest, crack.IsOwn) end
		isSnapped = true
	end
	return isSnapped
end

-- The cracker has broken at `tip`: its burst, the floor's footprint, the bodies it caught, the sound, the jolt.
local function breakCrack(held: THeld, crack: TCrack, tip: Vector3, knot: Vector3)
	local isClose = isOwnView(held)
	local way = (tip - knot).Unit
	-- The footprint lies where the blow is dealt, on the floor under the cracker's target, when it breaks near it.
	local hit = worldCast(crack.Target, -Vector3.yAxis * Tune.MARK_HEIGHT)
	local floor = if hit then hit.Position + Vector3.yAxis * 0.1 else nil
	whipFx.Crack(tip, way, knot, floor, WhipCore.TipRadius(crack.Gun), isClose)
	playPooled("Crack", tip, crack.IsOwn)
	local isSnapped = showCaught(crack)
	if held.Character ~= LocalPlayer.Character then return end
	CameraController.Shake(
		if isSnapped then Tune.SNAP_SHAKE else Tune.CRACK_SHAKE,
		Tune.SHAKE_ROUGHNESS,
		Tune.SHAKE_SECONDS
	)
end

-- ================================================================ Frames

-- The lash's shape for the whip drawn at `handle` this frame, after the hand has stepped: the crack's target and the
-- floor (the lash lies on it rather than through it) taken in the plane it is drawn in, then written on its bones.
-- Taken in last frame's plane, the handle turning 20 degrees a frame through the throw put the lash's end studs under
-- the floor around the crack.
local function bendLash(held: THeld, handle: CFrame)
	local lash, state, plane = held.Lash, held.State, held.Plane
	local isCoiled = whipMotion.IsCoiled(state)
	if isCoiled and held.IsAtRest then return end

	local crack = held.Crack
	if crack and not isCoiled then
		local scale = drawnScale(held)
		local partFrame = lashFrame(held, handle, scale)
		local floorHit = worldCast(whipLash.Knot(lash, partFrame, scale), -Vector3.yAxis * Tune.FLOOR_PROBE)
		whipLash.Plane(lash, plane, partFrame, crack.Target, if floorHit then floorHit.Position.Y else nil, scale)
	end
	whipMotion.StepLash(state, lash.Rest, plane.Distance, plane.Angle, plane.Down, plane.Floor)
	-- The bones written are the held tool's own, grown with the body.
	held.IsAtRest = whipLash.Write(lash, state, bodyFit.Unit(held.Tool))
end

local function stepHeld(held: THeld, dt: number, now: number)
	held.Scale = bodyFit.Of(held.Root)
	local torsoFrame = torsoFrameOf(held)
	local isOwn = isOwnView(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwn then torsoFrame else nil
	local crack = held.Crack
	local target = if crack then crack.Target else nil
	-- The hand aims at the target in the space its motion is written in: first person's view, or the torso's.
	local aim = NO_TARGET
	if target then
		if isOwn then
			aim = whipMotion.FromFirstPerson(Workspace.CurrentCamera.CFrame:PointToObjectSpace(target))
		elseif torsoFrame then
			-- The motion's studs are an avatar's.
			aim = torsoFrame:PointToObjectSpace(target) / held.Scale
		end
	end
	local state = held.State
	state.IsFirstPerson = isOwn
	whipMotion.StepHand(state, dt, aim)
	setGlow(held)

	-- Third person draws the held tool's Handle where it is now (the arm moves it after the render, at PreSimulation);
	-- first person's copy is posed after this, and bends its lash itself (bend).
	if not isOwn then bendLash(held, held.Handle.CFrame) end

	-- The cracker's point is only worked out for what needs it: the ribbon, the crack, a spark at rest.
	local isLashing = whipMotion.IsLashing(state)
	local isRibbonOn = if isOwn then whipMotion.IsLashing(state, Tune.CLOSE_RIBBON_FROM) else isLashing
	local isBreaking = crack ~= nil and not crack.HasBroken and whipMotion.SinceBreak(state) >= 0
	local isGlinting = not isLashing and now >= held.NextGlintAt
	if not isRibbonOn then whipFx.LashOff(held.Character) end
	if not isRibbonOn and not isBreaking and not isGlinting then return end
	local handle, host = drawnHandle(held)
	if not handle or not host then return end

	local lash = held.Lash
	local scale = drawnScale(held)
	local partFrame = lashFrame(held, handle, scale)
	local tip, behind = whipLash.Points(lash, state, partFrame, Tune.RIBBON_JOINTS, scale)
	if isRibbonOn then whipFx.Lash(held.Character, host, tip, behind) end
	if crack and isBreaking then
		crack.HasBroken = true
		breakCrack(held, crack, tip, whipLash.Knot(lash, partFrame, scale))
	end
	if isGlinting then
		held.NextGlintAt = now + whipFx.GlintGap()
		whipFx.Glint(tip, isOwn)
	end
end

-- Every character holding a whip gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		-- A tool is looked up only when the character's changes.
		local tool = character:FindFirstChildOfClass("Tool")
		if seenTools[character] == tool then continue end
		seenTools[character] = tool
		if helds[character] then drop(character) end
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		if not tool or not gun or gun.Hold ~= "Whip" then continue end
		-- As its holder has it (their passives, the crowd's bigger area: PassivesCore.Shape), as the server deals it.
		local made = newHeld(character, tool, wornEquipment.Shape(gun, Players:GetPlayerFromCharacter(character)))
		if made then helds[character] = made end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = WhipController.GetDeltaTime(frameDt)
	local now = os.clock()
	for _, held in helds do
		stepHeld(held, dt, now)
	end
	whipFx.Step()
end

-- The least turn from `from` to `to`.
local function turnBetween(from: Vector3, to: Vector3): CFrame
	local axis = from.Unit:Cross(to.Unit)
	if axis.Magnitude < 1e-5 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from.Unit:Dot(to.Unit), -1, 1)))
end

-- A shoulder turned so its arm's grip (`handGrip`, in the arm's space) points at `target` (world); returns the arm's
-- frame. The arm is pitched first,
-- about the torso's side to side, then turned the least the rest of the way: the least turn alone raised an arm
-- overhead by way of its side, and an R6 arm hangs from its inner edge, so it lay over the head (2026-12-03, the
-- crack's wind-up). The pitch runs from -90 degrees (straight back) to 270, so it never flips overhead.
local function reachArm(torso: BasePart, joint: Motor6D, target: Vector3, handGrip: CFrame): CFrame
	local torsoFrame = torso.CFrame
	local jointWorld = torsoFrame * joint.C0
	local c1Inverse = joint.C1:Inverse()
	local rest = (c1Inverse * handGrip).Position
	local to = jointWorld:PointToObjectSpace(target)
	if to.Magnitude < 1e-3 then return jointWorld * joint.Transform * c1Inverse end

	local side = jointWorld:VectorToObjectSpace(torsoFrame.RightVector)
	local restFlat = rest - side * rest:Dot(side)
	local toFlat = to - side * to:Dot(side)
	local pitched = CFrame.identity
	if restFlat.Magnitude > 1e-3 and toFlat.Magnitude > 1e-3 then
		local angle = math.atan2(restFlat:Cross(toFlat):Dot(side), restFlat:Dot(toFlat))
		if angle < -math.pi / 2 then
			angle += 2 * math.pi
		end
		pitched = CFrame.fromAxisAngle(side, angle)
	end
	local rotation = turnBetween(pitched * rest, to) * pitched
	joint.Transform = rotation
	return jointWorld * rotation * c1Inverse
end

-- After the Animator: the right arm on the palm and the whip in its hand, through the tool's grip weld, turned as the
-- motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handGrip = bodyFit.Sized(HAND_GRIP, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(whipMotion.Held(held.State), scale)
		local arm = reachArm(torso, shoulder, heldFrame.Position, handGrip)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is where the arm's grip is, so the whip never floats off it.
		local handle = CFrame.new((arm * handGrip).Position) * heldFrame.Rotation * CFrame.new(-held.Palm * scale)
		jointWrites.Grip(grip, arm, handle)
	end
end

-- ViewmodelController's Bender for "Whip": the own whip's lash bent for the copy's Handle as first person draws it
-- this frame.
local function bend(tool: Tool, handle: CFrame)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return end
	bendLash(held, handle)
end

-- ViewmodelController's Poser for "Whip": the held whip's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = whipMotion.HeldFirstPerson(held.State)
	local sunk = palm * CFrame.new(0, 0, whipMotion.Tune.FIRST_PERSON_SINK) * CFrame.new(-held.Palm)
	return sunk, palm.Position, Tune.FIRST_PERSON_LEFT
end

local function cast(gun: TData.TGun, shooter: Model, target: Vector3, _: number, isOwn: boolean)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end
	local root = held.Root
	if not root then return end

	-- The same feet, way and reach the server takes (Spells/Crack), so the cracker breaks where the blow lands.
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local feet = head - Vector3.yAxis * FEET_UNDER_EYE
	local way = WhipCore.Way(head, target, root.CFrame.LookVector)
	local reach = WhipCore.Reach(feet, way, target, worldCast)
	held.Crack = {
		Gun = gun,
		Feet = feet,
		Way = way,
		Reach = reach,
		Target = WhipCore.Tip(head, feet, way, reach, target),
		IsOwn = isOwn,
		HasBroken = false,
	}
	-- A Fire Rate card brings the crack a little sooner, as it brings the server's next.
	local rate = if isOwn then 1 + WeaponController.GetFireRateBonus() else 1
	whipMotion.Crack(held.State, WhipTune.CRACK_AFTER / math.max(rate, 1))
	playPooled("Throw", head, isOwn)
	-- Before the first frame of the throw: the motion starts from the knot's real plane, not last crack's.
	local handle = drawnHandle(held)
	local scale = drawnScale(held)
	if handle then
		whipLash.Plane(held.Lash, held.Plane, lashFrame(held, handle, scale), held.Crack.Target, nil, scale)
	end
end

WhipController.OnCharacterRemoving = function(character: Model)
	drop(character)
	seenTools[character] = nil
end

WhipController.OnStart = function()
	WeaponController.SpellCasters.Crack = cast
	ViewmodelController.Posers.Whip = pose
	ViewmodelController.Benders.Whip = bend
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("WhipController1", render))
	RunService.PreSimulation:Connect(frameLabel("WhipController2", animate))
end

return Ignis.Register(WhipController)
