-- The Boombox in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 2 Legendary): carried on the
-- right shoulder, its base on the forearm held out level under it (Client/Utils/boomboxMotion), and every beat drawn
-- (Client/Utils/boomboxFx): the box pumps, its woofers' cones and end radiators punch out of their rings (the model's
-- own pieces, on their Welds), the antenna whips, its lamps flash, the head nods; its ring runs out over the floor from
-- the holder's feet as the server's front does (WeaponService's Spells/Beat, RangeService), and the drop's charge fills
-- the deck's meter and the display, a cell a beat; every body a holder's beat hits throws a note (targetHits). The beats come from WeaponController (SpellCasters.Beat), own and
-- others', with the server's count, so every client knows which is the drop. In first person ViewmodelController draws
-- it, posed from here (Posers.Shoulder), its copy following the held tool's Welds, transparency and glow. The arm, the
-- grip and the nod are written after the Animator, on each client, for every boombox it sees. Its sounds are
-- Client/Utils/boomboxSounds': each beat's (and the build into the drop) on its punch, the idle music at rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local boomboxFx = require(script.Parent.Parent.Utils.boomboxFx)
local boomboxMotion = require(script.Parent.Parent.Utils.boomboxMotion)
local boomboxSounds = require(script.Parent.Parent.Utils.boomboxSounds)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local kitLayers = require(script.Parent.Parent.Utils.kitLayers)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local BoomboxCore = require(ReplicatedStorage.GlobalShared.Core.BoomboxCore)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local RELEASE = BoomboxCore.Tune.RELEASE

local BoomboxController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
BoomboxController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The lights' strength is written when it moves this much.
	GLOW_STEP = 0.04,
	-- The view's answer: a thump a beat and a shake on the drop for the holder (half in first person, where the eye
	-- is the box), and the drop of anybody near shaking it by how near (to nothing DROP_SHAKE_REACH studs off).
	BEAT_SHAKE = 0.12,
	DROP_SHAKE = 1.0,
	DROP_SHAKE_REACH = 40,
	SHAKE_CLOSE = 0.5,
	SHAKE_ROUGHNESS = 0.07,
	BEAT_SHAKE_SECONDS = 0.12,
	DROP_SHAKE_SECONDS = 0.35,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- Each woofer's middle along its piece (the model's WOOFER_X, 5.625 units at 0.2 studs a unit), and how far out of
	-- the cone's face its rings and notes leave.
	WOOFER_ALONG = 1.12,
	FACE_OUT = 0.15,
	-- The box plays its idle music once it has not beaten for this long.
	IDLE_BACK = 1.2,
})

-- One of the box's pieces on its Weld off the Handle: its rest, the way it punches (Handle space), and for the
-- antenna its foot's frame in the rest's space. Rest and Pivot are at the tool's unit size (the tool is grown with the
-- body that holds it, bodyFit) and written at the size it is now.
type TPiece = { Weld: Weld, Rest: CFrame, Out: Vector3, Pivot: CFrame? }

-- A beat whose punch is still to come (RELEASE after it, on the motion's clock): its count and the holder's feet.
type TPunch = { Count: number, At: number, Feet: Vector3 }

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	State: boomboxMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Neck: Motor6D?,
	Grip: Weld?,
	Surfaces: { SurfaceAppearance },
	Glow: number,
	Cones: TPiece?,
	BassFront: TPiece?,
	BassBack: TPiece?,
	Antenna: TPiece?,
	-- The drop's charge cells by row (Charge1 to Charge3), and how many rows are lit.
	Cells: { { BasePart } },
	Lit: number,
	-- Where the palm closes under the base, and the deck's middle (the light and the notes), in the Handle's space at
	-- the tool's unit size; and how many times an avatar's own size the holder's body is this frame (the motion is
	-- keyed for an avatar, and grown as it is written).
	Palm: Vector3,
	Deck: Vector3,
	Scale: number,
	Count: number,
	Punch: TPunch?,
}

local helds: { [Model]: THeld } = {}
-- Every third-person holder this frame, for the arm written after the Animator.
local posed: { [Model]: true } = {}
-- The place's clock the rings run on (GetDeltaTime's).
local clock = 0

-- ================================================================ Building

local function pieceOf(handle: BasePart, name: string, outAxis: Vector3, unit: number): TPiece?
	local weld = handle:FindFirstChild(name)
	if not weld or not weld:IsA("Weld") or not weld.Part1 then return nil end
	local rest = weld.C0
	local pivot = weld.Part1:FindFirstChild("Pivot")
	return {
		Weld = weld,
		Rest = bodyFit.Sized(rest, 1 / unit),
		-- A piece's body is unturned in the model, so its own axes are the model's (make_boombox.py's frame).
		Out = rest:VectorToWorldSpace(outAxis),
		Pivot = if pivot and pivot:IsA("Attachment") then bodyFit.Sized(pivot.CFrame, 1 / unit) else nil,
	}
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local surfaces = {}
	local cells: { { BasePart } } = { {}, {}, {} }
	local body: BasePart? = nil
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("SurfaceAppearance") then
			surfaces[#surfaces + 1] = descendant
		elseif descendant:IsA("BasePart") then
			local row = tonumber(string.match(descendant.Name, "^Charge(%d)$"))
			if row and cells[row] then
				local list = cells[row]
				list[#list + 1] = descendant
			elseif descendant.Name == "Body" then
				body = descendant
			end
		end
	end
	local unit = bodyFit.Unit(tool)
	local deck = if body
		then handle.CFrame:PointToObjectSpace(body.Position + Vector3.yAxis * body.Size.Y / 2) / unit
		else Vector3.yAxis
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		State = boomboxMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Neck = if torso then torso:FindFirstChild("Neck") :: Motor6D? else nil,
		Grip = nil,
		Surfaces = surfaces,
		Glow = -1,
		Cones = pieceOf(handle, "Cones", -Vector3.zAxis, unit),
		BassFront = pieceOf(handle, "BassFront", -Vector3.xAxis, unit),
		BassBack = pieceOf(handle, "BassBack", Vector3.xAxis, unit),
		Antenna = pieceOf(handle, "Antenna", Vector3.zero, unit),
		Cells = cells,
		Lit = 0,
		Palm = gunGrips(gun, handle, tool).Right / unit,
		Deck = deck,
		Scale = 1,
		Count = 0,
		Punch = nil,
	}
end

-- `piece` out `studs` (at the tool's unit size) along its punch, on a tool `grown` times its own size.
local function slide(piece: TPiece?, studs: number, grown: number)
	if not piece or not piece.Weld.Parent then return end
	local rest = bodyFit.Sized(piece.Rest, grown)
	jointWrites.C0(piece.Weld, if studs > 0 then CFrame.new(piece.Out * (studs * grown)) * rest else rest)
end

local function turn(piece: TPiece?, angle: number, grown: number)
	local pivot = if piece and piece.Pivot then bodyFit.Sized(piece.Pivot, grown) else nil
	if not piece or not pivot or not piece.Weld.Parent then return end
	jointWrites.C0(piece.Weld, bodyFit.Sized(piece.Rest, grown) * pivot * CFrame.Angles(angle, 0, 0) * pivot:Inverse())
end

local function setLit(held: THeld, lit: number)
	if lit == held.Lit then return end
	held.Lit = lit
	for row, parts in held.Cells do
		local transparency = if row <= lit then 0 else 1
		for _, part in parts do
			part.Transparency = transparency
		end
	end
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	posed[character] = nil
	-- A tool handed back (a revive, the range) rests: its pieces home, its meter dark.
	local grown = bodyFit.Unit(held.Tool)
	slide(held.Cones, 0, grown)
	slide(held.BassFront, 0, grown)
	slide(held.BassBack, 0, grown)
	turn(held.Antenna, 0, grown)
	setLit(held, 0)
	local neck = held.Neck
	if neck and neck.Parent then neck.Transform = CFrame.identity end
	boomboxFx.Drop(character)
	boomboxSounds.Stop(character)
end

-- ================================================================ Posing

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the box is drawn this frame and its part: first person's copy (`isOwn`), else the held
-- tool's own.
local function drawnHandle(held: THeld, isOwn: boolean): (CFrame?, BasePart?)
	if isOwn then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

local function setGlow(held: THeld)
	local glow = boomboxMotion.Glow(held.State)
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- Each speaker of the box drawn with its Handle at `handle`, `drawn` times its unit size (the body's size, or 1 for
-- first person's copy), +Y out of its face, from where the held pieces are now on the held tool.
local function speakersOf(held: THeld, handle: CFrame, drawn: number): boomboxFx.TSpeakers
	local woofers, basses = {}, {}
	local held0 = held.Handle.CFrame
	-- A piece's place off the held Handle is the grown tool's: brought to the size the box is drawn at.
	local ratio = drawn / bodyFit.Unit(held.Tool)
	local cones = held.Cones
	local coneBody = if cones then cones.Weld.Part1 else nil
	if coneBody then
		local frame = handle * bodyFit.Sized(held0:ToObjectSpace(coneBody.CFrame), ratio)
		local out = frame:VectorToWorldSpace(-Vector3.zAxis)
		for _, side in { -1, 1 } do
			local at = frame * Vector3.new(side * Tune.WOOFER_ALONG * drawn, 0, 0) + out * (Tune.FACE_OUT * drawn)
			woofers[#woofers + 1] = kitLayers.Aimed(at, out)
		end
	end
	for _, piece in { held.BassFront, held.BassBack } do
		local bassBody = if piece then piece.Weld.Part1 else nil
		if not piece or not bassBody then continue end
		local frame = handle * bodyFit.Sized(held0:ToObjectSpace(bassBody.CFrame), ratio)
		local out = handle:VectorToWorldSpace(piece.Out)
		basses[#basses + 1] = kitLayers.Aimed(frame.Position + out * (Tune.FACE_OUT * drawn), out)
	end
	return { Woofers = woofers, Basses = basses }
end

-- The beat's punch lands: the effects out of the speakers where the box is drawn, and the view's answer.
local function punch(held: THeld, beat: TPunch, isOwn: boolean, handle: CFrame)
	local speakers = speakersOf(held, handle, if isOwn then 1 else held.Scale)
	boomboxFx.Punch(beat.Feet, beat.Count, speakers, isOwn, held.Gun)
	boomboxSounds.Punch(beat.Count, held.Handle, held.Gun)
	local isDrop = BoomboxCore.IsDrop(beat.Count, held.Gun)
	local close = if ViewmodelController.IsActive then Tune.SHAKE_CLOSE else 1
	if held.Character == LocalPlayer.Character then
		if isDrop then
			CameraController.Shake(Tune.DROP_SHAKE * close, Tune.SHAKE_ROUGHNESS, Tune.DROP_SHAKE_SECONDS)
		else
			CameraController.Shake(Tune.BEAT_SHAKE * close, Tune.SHAKE_ROUGHNESS, Tune.BEAT_SHAKE_SECONDS)
		end
		return
	end
	if not isDrop then return end
	local distance = (Workspace.CurrentCamera.CFrame.Position - beat.Feet).Magnitude
	local share = 1 - distance / Tune.DROP_SHAKE_REACH
	if share <= 0 then return end
	CameraController.Shake(Tune.DROP_SHAKE * share * share * close, Tune.SHAKE_ROUGHNESS, Tune.DROP_SHAKE_SECONDS)
end

local function stepHeld(held: THeld, dt: number)
	held.Scale = bodyFit.Of(held.Root)
	local state = held.State
	boomboxMotion.Step(state, dt)
	setGlow(held)
	local cone, front, back, antenna = boomboxMotion.Pieces(state)
	-- A Weld written at the size it was measured at stays there as the tool grows: written at the tool's size now.
	local grown = bodyFit.Unit(held.Tool)
	slide(held.Cones, cone, grown)
	slide(held.BassFront, front, grown)
	slide(held.BassBack, back, grown)
	turn(held.Antenna, antenna, grown)
	setLit(held, boomboxMotion.Lit(state))
	boomboxSounds.Idle(held.Character, held.Handle, state.Clock - state.BeatAt >= Tune.IDLE_BACK, dt)

	local isOwn = isOwnView(held)
	posed[held.Character] = if isOwn then nil else true
	local handle, host = drawnHandle(held, isOwn)
	if not handle or not host then return end
	local beat = held.Punch
	if beat and state.Clock >= beat.At then
		held.Punch = nil
		punch(held, beat, isOwn, handle)
	end
	local isBuilding = state.Build > 0
	boomboxFx.Held(
		held.Character,
		host,
		handle * (held.Deck * (if isOwn then 1 else held.Scale)),
		boomboxFx.Lamp(math.max(held.Count, 1)),
		held.Glow,
		isBuilding,
		true
	)
end

-- Every character holding a boombox gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		local held = helds[character]
		if held and held.Tool ~= tool then
			drop(character)
			held = nil
		end
		if not held and tool and gun and gun.Hold == "Shoulder" then
			local made = newHeld(character, tool, wornEquipment.Shape(gun, player))
			if made then helds[character] = made end
		end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = BoomboxController.GetDeltaTime(frameDt)
	clock += dt
	for _, held in helds do
		stepHeld(held, dt)
	end
	boomboxFx.Step(clock)
end

-- After the Animator: the right forearm held out under the box, the box riding it and the shoulder through the tool's
-- grip weld, and the head nodding to the beat.
local function animate()
	for character in posed do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local torsoFrame = torso.CFrame
		-- Worked out for an avatar's own size, grown as it is written.
		local scale = held.Scale
		local palm = boomboxMotion.Held(held.State)
		local arm = torsoFrame * bodyFit.Sized(boomboxMotion.ArmFrame(boomboxMotion.ArmPitch(palm.Position)), scale)
		shoulder.Transform = (torsoFrame * shoulder.C0):Inverse() * arm * shoulder.C1
		local neck = held.Neck
		if neck then neck.Transform = CFrame.Angles(boomboxMotion.Nod(held.State), 0, 0) end

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		jointWrites.Grip(grip, arm, torsoFrame * bodyFit.Sized(palm, scale) * CFrame.new(-held.Palm * scale))
	end
end

-- ViewmodelController's Poser for "Shoulder": the held box's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = boomboxMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-held.Palm), boomboxMotion.HandFirstPerson(palm), Tune.FIRST_PERSON_LEFT
end

-- Beat number `count` of `gun` by `shooter`: its pump begins, and its ring runs out from the holder's feet now, as the
-- server's front does. The aim is not read: a beat goes all round.
local function cast(gun: TData.TGun, shooter: Model, _: Vector3, count: number, _: boolean)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end
	local root, humanoid = held.Root, held.Humanoid
	if not root or not humanoid then return end

	-- A beat caught before the last one's punch lands that one now.
	local waiting = held.Punch
	if waiting then
		local isOwn = isOwnView(held)
		local handle = drawnHandle(held, isOwn)
		held.Punch = nil
		if handle then punch(held, waiting, isOwn, handle) end
	end
	local feet = root.Position - Vector3.yAxis * (root.Size.Y / 2 + humanoid.HipHeight)
	boomboxMotion.Beat(held.State, count, gun)
	held.Gun = gun
	held.Count = count
	held.Punch = { Count = count, At = held.State.Clock + RELEASE, Feet = feet }
	boomboxFx.Ring(feet, count, gun.SplashRadius or 0, isOwnView(held), clock, gun)
end

-- A blow by character `attackerId` landed on a body whose chest is at `at`: a holder's beat throws a note off it.
local function struck(attackerId: number, at: Vector3, isKill: boolean)
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local held = if character then helds[character] else nil
	if not held or held.Count < 1 then return end
	boomboxFx.Struck(at, held.Count, isKill)
end

BoomboxController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

BoomboxController.OnStart = function()
	WeaponController.SpellCasters.Beat = cast
	ViewmodelController.Posers.Shoulder = pose
	targetHits.Damaged:Connect(function(_, attackerId: number, _, chest: Vector3)
		struck(attackerId, chest, false)
	end)
	targetHits.Killed:Connect(function(_, killerId: number, _, _, chest: Vector3)
		struck(killerId, chest, true)
	end)
	-- After the camera's and WeaponController's PreRender: the view is this frame's.
	RunService.PreRender:Connect(frameLabel("BoomboxController1", render))
	RunService.PreSimulation:Connect(frameLabel("BoomboxController2", animate))
end

return Ignis.Register(BoomboxController)
