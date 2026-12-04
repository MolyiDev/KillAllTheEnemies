-- The Lightning Staff in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 3 Legendary): held
-- upright in the right hand as the reference pack holds it, a jab of its crystals at the target on each cast, raised high
-- and brought down on every thunder strike (Client/Utils/staffMotion), and its strike's charge shown on the model: a
-- cube of light among the crystals (its Charge cells, nested), one more cell lit a cast, pulsing while the strike is
-- due, flaring as it is spent. Its shots are guns' (WeaponController draws the bolts, lightningFx the lightning); this
-- poses the staff, lights its charge and voices the strike on the holder (its call, and its coming due: TGunStrike),
-- from each shot's count (WeaponController.ShotKicks.Staff), own and others'. In first person ViewmodelController draws it, posed from here (Posers.Staff), its copy following the held
-- tool's cells. The arm and the grip are written after the Animator, on each client, for every staff it sees.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local lightningFx = require(script.Parent.Parent.Utils.lightningFx)
local staffMotion = require(script.Parent.Parent.Utils.staffMotion)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer

local StaffController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
StaffController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The charge's cells (the model's Charge1 smallest to Charge5): one more lit a cast; with the strike due all
	-- pulse between FULL_LIT and lit at FULL_PULSE_RATE beats a second; spent, all flare for SPENT_SECONDS and go
	-- out. Written when a cell moves this much.
	CELLS = 5,
	FULL_LIT = 0.3,
	FULL_PULSE_RATE = 4,
	SPENT_SECONDS = 0.3,
	CELL_STEP = 0.02,
	-- First person's left hand, hanging out of the view (view space).
	FIRST_PERSON_LEFT = Vector3.new(-1.6, -3.6, -0.8),
	-- The strike due (TGunStrike.ReadySound) sounds this long after the cast that fills the charge, past its crack.
	READY_AFTER = 0.2,
})

local SOUND_GROUP = "Guns"

local HAND_END = CFrame.new(0, -1, 0)

type THeld = {
	Character: Model,
	Tool: Tool,
	Gun: TData.TGun,
	State: staffMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	Grip: Weld?,
	-- The charge's cells by size, and how lit each was last written.
	Cells: { BasePart },
	CellsLit: { number },
	-- Where the palm closes, in its Handle's space.
	Palm: Vector3,
	-- The last shot's count, and when the last strike was called (os.clock).
	Count: number,
	StrikeAt: number,
	-- When the strike due sounds (os.clock), math.huge when none is coming.
	ReadyAt: number,
}

local helds: { [Model]: THeld } = {}
-- Scratch: each third-person holder's torso frame this frame, for the arm written after the Animator.
local torsoFrames: { [Model]: CFrame } = {}

-- The model's Charge<n> cells (BlockyPack's `cells`), smallest first.
local function cellsOf(tool: Tool): { BasePart }
	local cells = {}
	for _, descendant in tool:GetDescendants() do
		local index = tonumber(string.match(descendant.Name, "^Charge(%d)$"))
		if index and descendant:IsA("BasePart") then cells[index] = descendant end
	end
	return cells
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	return {
		Character = character,
		Tool = tool,
		Gun = gun,
		State = staffMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Cells = cellsOf(tool),
		CellsLit = table.create(Tune.CELLS, -1),
		Palm = gunGrips(gun, handle, tool).Right,
		Count = 0,
		StrikeAt = -math.huge,
		ReadyAt = math.huge,
	}
end

local function drop(character: Model)
	if not helds[character] then return end
	helds[character] = nil
	torsoFrames[character] = nil
end

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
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

-- The crystal's tip of the staff as drawn: first person's copy's, else the held tool's own.
local function drawnTip(held: THeld): Attachment?
	if isOwnView(held) then return ViewmodelController.GetMuzzle() end
	local handle = held.Tool:FindFirstChild("Handle")
	local tip = if handle then handle:FindFirstChild("Tip") else nil
	return if tip and tip:IsA("Attachment") then tip else nil
end

-- The charge: a cell lit for each cast toward the strike, all pulsing while it is due, all flaring as it is spent. First
-- person's copy takes the held cells' Transparency (ViewmodelController's mirrors).
local function setCells(held: THeld, share: number, isFull: boolean, now: number)
	local spent = (now - held.StrikeAt) / Tune.SPENT_SECONDS
	local beat = 0.5 + 0.5 * math.cos(held.State.Clock * Tune.FULL_PULSE_RATE * math.pi * 2)
	local pulse = if isFull then Tune.FULL_LIT + (1 - Tune.FULL_LIT) * beat else 1
	for index, cell in held.Cells do
		local lit = if spent < 1 then 1 - spent else math.clamp(share * Tune.CELLS - (index - 1), 0, 1) * pulse
		if math.abs(lit - held.CellsLit[index]) < Tune.CELL_STEP then continue end
		held.CellsLit[index] = lit
		cell.Transparency = 1 - lit
	end
end

-- A strike sound of the staff's (TGunStrike), on its holder.
local function playOnHolder(held: THeld, sound: string?)
	local root = held.Root
	if sound and root then SoundsCore.PlayNamedOnPart(SOUND_GROUP, sound, root) end
end

local function stepHeld(held: THeld, dt: number, now: number)
	if now >= held.ReadyAt then
		held.ReadyAt = math.huge
		local strike = held.Gun.Strike
		playOnHolder(held, if strike then strike.ReadySound else nil)
	end

	local state = held.State
	staffMotion.Step(state, dt)
	local share, isFull = GunsCore.StrikeCharge(held.Gun, held.Count)
	setCells(held, share, isFull, now)
	if held.Character == LocalPlayer.Character then lightningFx.SetCharge(share, isFull) end

	local torsoFrame = torsoFrameOf(held)
	torsoFrames[held.Character] = if torsoFrame and not isOwnView(held) then torsoFrame else nil
end

-- Every character holding a staff gets one; one whose tool is gone, or whose holder is down, is dropped.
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
		if not held and tool and gun and gun.Hold == "Staff" then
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
	local dt = StaffController.GetDeltaTime(frameDt)
	local now = os.clock()
	for _, held in helds do
		stepHeld(held, dt, now)
	end
end

-- A shoulder turned so its arm's hand end points at `target` (world); returns the arm's frame.
local function reachArm(torso: BasePart, joint: Motor6D, target: Vector3): CFrame
	local jointWorld = torso.CFrame * joint.C0
	local c1Inverse = joint.C1:Inverse()
	local rest = (c1Inverse * HAND_END).Position
	local to = jointWorld:PointToObjectSpace(target)
	local rotation = CFrame.identity
	if rest.Magnitude > 1e-3 and to.Magnitude > 1e-3 then
		local axis = rest.Unit:Cross(to.Unit)
		local angle = math.acos(math.clamp(rest.Unit:Dot(to.Unit), -1, 1))
		if axis.Magnitude > 1e-5 then rotation = CFrame.fromAxisAngle(axis.Unit, angle) end
	end
	joint.Transform = rotation
	return jointWorld * rotation * c1Inverse
end

-- After the Animator: the right arm on the palm and the staff in its hand, through the tool's grip weld, turned as the
-- motion has it.
local function animate()
	for character, torsoFrame in torsoFrames do
		local held = helds[character]
		local torso, shoulder = if held then held.Torso else nil, if held then held.RightShoulder else nil
		if not held or not torso or not shoulder then continue end
		local heldFrame = torsoFrame * staffMotion.Held(held.State)
		local arm = reachArm(torso, shoulder, heldFrame.Position)

		local grip = held.Grip
		if not grip or not grip.Parent then
			local rightArm = character:FindFirstChild("Right Arm")
			local found = if rightArm then rightArm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- The palm is where the arm's hand is, so the staff never floats off it.
		local handle = CFrame.new((arm * HAND_END).Position) * heldFrame.Rotation * CFrame.new(-held.Palm)
		grip.C0 = arm:Inverse() * handle * grip.C1
	end
end

-- ViewmodelController's Poser for "Staff": the held staff's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local palm = staffMotion.HeldFirstPerson(held.State)
	return palm * CFrame.new(-held.Palm), palm.Position, Tune.FIRST_PERSON_LEFT
end

-- A shot of the staff (WeaponController.ShotKicks): a jab, or on a strike's count the staff raised to call it, its
-- crystals gathering it and its call heard. The cast that fills the charge has the strike due heard just after it.
local function kick(gun: TData.TGun, shooter: Model, count: number)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end

	held.Count = count
	if GunsCore.IsStrike(gun, count) then
		local strike = gun.Strike
		held.ReadyAt = math.huge
		playOnHolder(held, if strike then strike.CallSound else nil)
		held.StrikeAt = os.clock()
		staffMotion.Strike(held.State)
		local tip = drawnTip(held)
		if tip then lightningFx.Raise(tip, isOwnView(held)) end
		return
	end
	local rate = if shooter == LocalPlayer.Character then 1 + WeaponController.GetFireRateBonus() else 1
	staffMotion.Cast(held.State, gun.FireInterval / rate)
	local _, isDue = GunsCore.StrikeCharge(gun, count)
	if isDue then held.ReadyAt = os.clock() + Tune.READY_AFTER end
end

StaffController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

StaffController.OnStart = function()
	WeaponController.ShotKicks.Staff = kick
	ViewmodelController.Posers.Staff = pose
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(render)
	RunService.PreSimulation:Connect(animate)
end

return Ignis.Register(StaffController)
