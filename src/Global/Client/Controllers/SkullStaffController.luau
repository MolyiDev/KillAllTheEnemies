-- The Skull Staff in every hand, in the match and the lobby's range (PlanWeapons.md, the Lich bundle's tier 4 Mythic):
-- carried upright on its grip and planted by its foot, the skull lunging at the crowd as its jaw snaps open on every
-- cast, raised high and thrust on every Death's Head (Client/Utils/skullStaffMotion); its jaw a piece of its own on its
-- Weld, its crystal spun and its mask heated by each cast (gunSpin), the Death's Head's charge climbing its spine (its
-- Charge cells, the lowest first), embers and wisps off its skull and soul fire while the Death's Head is due. What leaves
-- it is skullFx's: every cast's skulls and every Death's Head, own and others', started on the cast and steered by the
-- server's word (Weapons.Skulled, DeathsHead, Chomped). In first person ViewmodelController draws it, posed from here
-- (Posers.Skull), its copy following the held tool's Welds and cells. The arm and the grip are written after the
-- Animator, on each client, for every staff it sees. Its sounds are Client/Utils/skullSounds, on skullFx's beats.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(script.Parent.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Bodies = require(script.Parent.AbilityController.Bodies)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local fovPunch = require(script.Parent.Parent.Utils.fovPunch)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local gunSpin = require(script.Parent.Parent.Utils.gunSpin)
local heldRide = require(script.Parent.Parent.Utils.heldRide)
local skullFx = require(script.Parent.Parent.Utils.skullFx)
local skullSounds = require(script.Parent.Parent.Utils.skullSounds)
local skullStaffMotion = require(script.Parent.Parent.Utils.skullStaffMotion)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkWeapons = Network.Server.Weapons
local LocalPlayer = Players.LocalPlayer

local SkullStaffController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
SkullStaffController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The charge's cells (the model's Charge1, the lowest disc, to Charge5 under the skull): one more lit a cast; with
	-- the Death's Head due all pulse between FULL_LIT and lit at FULL_PULSE_RATE beats a second; spent, all flare for
	-- SPENT_SECONDS and go out. Written when a cell moves this much.
	CELLS = 5,
	FULL_LIT = 0.35,
	FULL_PULSE_RATE = 3,
	SPENT_SECONDS = 0.35,
	CELL_STEP = 0.02,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- What rides the skull while it is carried (the kit's `Held`), a second: embers and wisps always, soul fire and its
	-- glow while the Death's Head is due. Its box sits this far into the skull from its fangs (the Handle's space: +X is
	-- the skull's back), this big.
	EMBERS = 4,
	WISPS = 1.6,
	DUE_FIRE = 16,
	DUE_GLOW = 6,
	HELD_INTO = Vector3.new(0.4, 0.45, 0),
	HELD_SIZE = Vector3.new(1, 1, 1),
	-- The holder's own Death's Head: the lens held wider as it grows (degrees), shut on the release with a jolt; a
	-- burst or a chomp shakes the view by how near it is (BLOW_SHAKE at its middle to nothing BLOW_REACH studs off, the
	-- burst BURST_SCALE as hard, CLOSE_SCALE in first person).
	GROW_FOV = 6,
	RELEASE_SHAKE = 0.9,
	RELEASE_SECONDS = 0.3,
	BLOW_SHAKE = 0.6,
	BLOW_REACH = 40,
	BURST_SCALE = 3.2,
	CLOSE_SCALE = 0.55,
	SHAKE_ROUGHNESS = 0.08,
	SHAKE_SECONDS = 0.4,
	BUZZ = 0.45,
	-- The Death's Head due: its sound this long after the cast that fills the charge, past that cast's own burst.
	DUE_AFTER = 0.3,
})

local HAND_END = CFrame.new(0, -1, 0)
local FOV_KEY = "SkullStaffHead"
-- The jaw's whole turn about its hinge (the bake's `turn`, GunSources/SkullStaff: its chin down and back).
local JAW_TURN = math.rad(30)

-- The jaw on its Weld off the Handle: its rest and its hinge (an Attachment whose X is the turn's axis), at the tool's
-- unit size.
type TJaw = { Weld: Weld, Rest: CFrame, Pivot: CFrame }

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	-- Where its skulls leave, between its fangs.
	Tip: Attachment?,
	Gun: TData.TGun,
	State: skullStaffMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	Jaw: TJaw?,
	JawWritten: number,
	-- The charge's cells by height, and how lit each was last written.
	Cells: { BasePart },
	CellsLit: { number },
	-- Where the palm closes, in its Handle's space at the tool's unit size, and how many times an avatar's own size the
	-- holder's body is this frame (bodyFit).
	Palm: Vector3,
	Scale: number,
	-- The last cast's count, when the last Death's Head was let go (os.clock), and the holder's own one growing (its
	-- cast's os.clock, nil when none).
	Count: number,
	SpentAt: number,
	GrowingAt: number?,
	-- When the Death's Head due sounds (os.clock), after the cast that filled the charge; nil when none is owed.
	DueAt: number?,
	-- What rides the skull: its box on its Weld (and the host and size its Weld was last written for), its emitters by
	-- name, and what each still owes of a particle.
	Carrier: BasePart?,
	CarrierWeld: Weld?,
	CarrierHost: BasePart?,
	CarrierUnit: number,
	Emitters: { [string]: ParticleEmitter },
	Owed: { [string]: number },
}

local helds: { [Model]: THeld } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}

local function jawOf(handle: BasePart, unit: number): TJaw?
	local weld = handle:FindFirstChild("Jaw")
	if not weld or not weld:IsA("Weld") or not weld.Part1 then return nil end
	local pivot = weld.Part1:FindFirstChild("Pivot")
	if not pivot or not pivot:IsA("Attachment") then return nil end
	return { Weld = weld, Rest = bodyFit.Sized(weld.C0, 1 / unit), Pivot = bodyFit.Sized(pivot.CFrame, 1 / unit) }
end

-- The model's Charge<n> cells (BlockyPack's `cells`), the lowest first.
local function cellsOf(tool: Tool): { BasePart }
	local cells = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		local index = tonumber(string.match(descendant.Name, "^Charge(%d)$"))
		if index and descendant:IsA("BasePart") then cells[index] = descendant end
	end
	return cells
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local unit = bodyFit.Unit(tool)
	local tip = handle:FindFirstChild("Tip")
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Tip = if tip and tip:IsA("Attachment") then tip else nil,
		Gun = gun,
		State = skullStaffMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Jaw = jawOf(handle, unit),
		JawWritten = -1,
		Cells = cellsOf(tool),
		CellsLit = table.create(Tune.CELLS, -1),
		Palm = gunGrips(gun, handle, tool).Right / unit,
		Scale = 1,
		Count = 0,
		SpentAt = -math.huge,
		GrowingAt = nil,
		Carrier = nil,
		CarrierWeld = nil,
		CarrierHost = nil,
		CarrierUnit = 0,
		Emitters = {},
		Owed = {},
	}
end

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	torsoFrames[character] = nil
	if held.CarrierWeld then heldRide.Leave(held.CarrierWeld) end
	local carrier = held.Carrier
	if carrier then task.delay(2, carrier.Destroy, carrier) end
	if held.Character == LocalPlayer.Character then fovPunch.Hold(FOV_KEY, 0, 0.2) end
end

-- The torso's frame the motion is written in: the torso's place, the body's facing (it faces the aim while armed).
local function torsoFrameOf(held: THeld): CFrame?
	local torso, root = held.Torso, held.Root
	if not torso or not root then return nil end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(torso.Position, torso.Position + flat)
end

-- The fangs of the staff as drawn (first person's copy's, else the held tool's own), and the way its skull looks.
local function mouthOf(held: THeld): (Vector3?, Vector3?)
	local tip = if isOwnView(held) then ViewmodelController.GetMuzzle() else held.Tip
	if not tip then return nil, nil end
	local host = tip.Parent
	-- The skull looks out of the Handle's -X (buildGunTool: its +X is the model's back).
	local look = if host and host:IsA("BasePart") then -host.CFrame.XVector else nil
	return tip.WorldPosition, look
end

local function mouthFn(held: THeld): () -> (Vector3?, Vector3?)
	return function()
		return mouthOf(held)
	end
end

local function closeFn(held: THeld): () -> boolean
	return function()
		return isOwnView(held)
	end
end

-- The Death's Head's charge: a cell lit for each cast toward it, all pulsing while it is due, all flaring as it is
-- spent. First person's copy takes the held cells' Transparency (ViewmodelController's mirrors).
local function setCells(held: THeld, share: number, isFull: boolean, now: number)
	local spent = (now - held.SpentAt) / Tune.SPENT_SECONDS
	local beat = 0.5 + 0.5 * math.cos(held.State.Clock * Tune.FULL_PULSE_RATE * math.pi * 2)
	local pulse = if isFull then Tune.FULL_LIT + (1 - Tune.FULL_LIT) * beat else 1
	for index, cell in held.Cells do
		local lit = if spent < 1 then 1 - spent else math.clamp(share * Tune.CELLS - (index - 1), 0, 1) * pulse
		if math.abs(lit - held.CellsLit[index]) < Tune.CELL_STEP then continue end
		held.CellsLit[index] = lit
		cell.Transparency = 1 - lit
	end
end

-- The jaw turned `open` of its way (0 shut, 1 its 30 degrees), on a tool `grown` times its own size.
local function setJaw(held: THeld, open: number)
	local jaw = held.Jaw
	if not jaw or not jaw.Weld.Parent or math.abs(open - held.JawWritten) < 0.01 then return end
	held.JawWritten = open
	local grown = bodyFit.Unit(held.Tool)
	local pivot = bodyFit.Sized(jaw.Pivot, grown)
	jaw.Weld.C0 = bodyFit.Sized(jaw.Rest, grown) * pivot * CFrame.Angles(JAW_TURN * open, 0, 0) * pivot:Inverse()
end

-- What rides the skull, on the Handle as it is drawn: embers and wisps, and soul fire while the Death's Head is due.
local function feedHeld(held: THeld, isDue: boolean, dt: number)
	local host = if isOwnView(held) then ViewmodelController.GetHandlePart() else held.Handle
	if not host then return end
	if not held.Carrier then
		local template = skullFx.HeldTemplate()
		if not template then return end
		local carrier, weld = heldRide.Carrier("SkullStaffHeld")
		carrier.Size = Tune.HELD_SIZE
		for _, child in template:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			local copy = child:Clone()
			copy.Parent = carrier
			held.Emitters[copy.Name] = copy
		end
		held.Carrier, held.CarrierWeld = carrier, weld
	end
	-- Into the skull from its fangs, written when its host or its size changes (a new host's Weld starts at its frame).
	local weld = held.CarrierWeld :: Weld
	heldRide.Carry(weld, host)
	local unit = bodyFit.Unit(held.Tool)
	if host ~= held.CarrierHost or unit ~= held.CarrierUnit then
		held.CarrierHost, held.CarrierUnit = host, unit
		local tip = held.Tip
		weld.C0 = CFrame.new((if tip then tip.Position else Vector3.zero) + Tune.HELD_INTO * unit)
	end

	local at = (held.Carrier :: BasePart).Position
	local owed, emitters = held.Owed, held.Emitters
	owed.Embers = skullFx.Feed(emitters.Embers, Tune.EMBERS, dt, owed.Embers or 0, at)
	owed.Wisps = skullFx.Feed(emitters.Wisps, Tune.WISPS, dt, owed.Wisps or 0, at)
	if isDue then
		owed.DueFire = skullFx.Feed(emitters.DueFire, Tune.DUE_FIRE, dt, owed.DueFire or 0, at)
		owed.DueGlow = skullFx.Feed(emitters.DueGlow, Tune.DUE_GLOW, dt, owed.DueGlow or 0, at)
	end
end

local function stepHeld(held: THeld, dt: number, now: number)
	held.Scale = bodyFit.Of(held.Root)
	local state = held.State
	skullStaffMotion.Step(state, dt)
	setJaw(held, state.Jaw)
	local share, isFull = SkullStaffCore.Charge(held.Count, held.Gun)
	setCells(held, share, isFull, now)
	feedHeld(held, isFull, dt)

	local dueAt = held.DueAt
	if dueAt and now >= dueAt then
		held.DueAt = nil
		local at = mouthOf(held)
		if at then skullSounds.Due(at) end
	end

	-- The holder's own Death's Head: the lens held wide as it grows, shut with a jolt as it is let go.
	local growingAt = held.GrowingAt
	if growingAt and now - growingAt >= SkullStaffCore.Tune.HEAD_RELEASE then
		held.GrowingAt = nil
		fovPunch.Hold(FOV_KEY, 0, 0.12)
		local shake = Tune.RELEASE_SHAKE * (if ViewmodelController.IsActive then Tune.CLOSE_SCALE else 1)
		CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, Tune.RELEASE_SECONDS)
		GamepadController.Rumble(Tune.BUZZ, Tune.RELEASE_SECONDS)
	end

	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwnView(held) then torsoFrame else nil
end

-- Every character holding the staff gets one; one whose tool is gone, or whose holder is down, is dropped.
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
		if not held and tool and gun and gun.Hold == "Skull" then
			local made = newHeld(character, tool, gun)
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
	local dt = SkullStaffController.GetDeltaTime(frameDt)
	local now = os.clock()
	for _, held in helds do
		stepHeld(held, dt, now)
	end
	skullFx.Step(dt, if frameDt > 0 then dt / frameDt else 1)
end

-- After the Animator: the right arm on the palm and the staff in its hand, through the tool's grip weld, turned as the
-- motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local scale = held.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local heldFrame = torsoFrame * bodyFit.Sized(skullStaffMotion.Held(held.State), scale)
		local arm = bodyFit.ReachArm(torso, shoulder, heldFrame.Position, handEnd)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is where the arm's hand is, so the staff never floats off it.
		local handle = CFrame.new((arm * handEnd).Position) * heldFrame.Rotation * CFrame.new(-held.Palm * scale)
		jointWrites.Grip(grip, arm, handle)
	end
end

-- ViewmodelController's Poser for "Skull": the held staff's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = skullStaffMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-held.Palm), palm.Position, Tune.FIRST_PERSON_LEFT
end

local function heldFor(gun: TData.TGun, shooter: Model): THeld?
	local held = helds[shooter]
	if held then return held end
	local tool = shooter:FindFirstChildOfClass("Tool")
	local made = if tool then newHeld(shooter, tool, gun) else nil
	if made then helds[shooter] = made end
	return made
end

-- A cast of the staff (WeaponController's SpellCasters.Skulls), own or another's: the lunge and its skulls, or on its
-- count the Death's Head raised and grown in the jaws.
local function cast(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	local held = heldFor(gun, shooter)
	if not held then return end
	held.Count = count
	gunSpin.Kick(held.Tool)
	if SkullStaffCore.IsHead(count, gun) then
		held.SpentAt = os.clock()
		skullStaffMotion.Head(held.State)
		skullFx.Head(shooter, count, mouthFn(held), isOwn, closeFn(held))
		if isOwn then
			held.GrowingAt = os.clock()
			fovPunch.Hold(FOV_KEY, Tune.GROW_FOV, SkullStaffCore.Tune.HEAD_RELEASE)
		end
		return
	end
	local rate = if isOwn then 1 + WeaponController.GetFireRateBonus() else 1
	skullStaffMotion.Cast(held.State, gun.FireInterval / rate)
	skullFx.Cast(shooter, count, mouthFn(held), target)
	local _, isFull = SkullStaffCore.Charge(count, gun)
	if isFull then held.DueAt = os.clock() + Tune.DUE_AFTER end
end

-- A Death's Head's chomp or burst shakes the view by how near it is.
local function headBlow(at: Vector3, isBurst: boolean, isOwn: boolean)
	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / Tune.BLOW_REACH
	if share <= 0 then return end
	local shake = Tune.BLOW_SHAKE * share * share * (if isBurst then Tune.BURST_SCALE else 1)
	if ViewmodelController.IsActive then
		shake *= Tune.CLOSE_SCALE
	end
	CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
	if isOwn and isBurst then GamepadController.Rumble(Tune.BUZZ, Tune.SHAKE_SECONDS) end
end

local function modelOf(characterId: number): Model?
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	return if entity then World:get(entity, Components.Model) :: Model? else nil
end

SkullStaffController.OnCharacterRemoving = function(character: Model)
	drop(character)
	skullFx.Drop(character)
end

SkullStaffController.OnStart = function()
	WeaponController.SpellCasters.Skulls = cast
	ViewmodelController.Posers.Skull = pose
	skullFx.Bodies = {
		GetCFrame = function(id: number): CFrame?
			return Bodies.GetCFrame(id)
		end,
		Shape = function(id: number): (vector?, boolean)
			return Bodies.Shape(id)
		end,
	}
	skullFx.OnHeadBlow = headBlow
	skullFx.OnCast = skullSounds.Cast
	skullFx.OnBite = skullSounds.Bite
	skullFx.OnBurnOut = skullSounds.BurnOut
	skullFx.OnGrow = skullSounds.Grow
	skullFx.OnRelease = skullSounds.Release
	skullFx.OnChomp = skullSounds.Chomp
	skullFx.OnGulp = skullSounds.Gulp
	skullFx.OnBurst = skullSounds.Burst
	skullFx.OnHeadGone = skullSounds.Gone

	ServerNetworkWeapons.Skulled.On(
		function(characterId: number, count: number, from: Vector3, isSwarm: boolean, hunts: { any })
			local model = modelOf(characterId)
			if model then skullFx.Hunt(model, count, from, isSwarm, hunts) end
		end
	)
	ServerNetworkWeapons.DeathsHead.On(
		function(characterId: number, count: number, start: Vector3, way: Vector3, reach: number)
			local model = modelOf(characterId)
			if not model then return end
			local tool = model:FindFirstChildOfClass("Tool")
			local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
			local held = if gun and gun.Hold == "Skull" then heldFor(gun, model) else nil
			local mouth = if held
				then mouthFn(held)
				else function(): (Vector3?, Vector3?)
					return start, way
				end
			local isClose = if held
				then closeFn(held)
				else function(): boolean
					return false
				end
			skullFx.HeadLine(model, count, start, way, reach, mouth, isClose)
		end
	)
	ServerNetworkWeapons.Chomped.On(function(characterId: number, count: number, ids: { number })
		local model = modelOf(characterId)
		if model then skullFx.Chomp(model, count, ids) end
	end)

	-- After the camera's and WeaponController's PreRender: the view, the aim and the held staff are this frame's.
	RunService.PreRender:Connect(frameLabel("SkullStaffController1", render))
	RunService.PreSimulation:Connect(frameLabel("SkullStaffController2", animate))
end

return Ignis.Register(SkullStaffController)
