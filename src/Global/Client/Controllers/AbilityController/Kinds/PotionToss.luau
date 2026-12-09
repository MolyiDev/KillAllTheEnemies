-- Potion Toss as every client sees it (Utils/potionFx): the Witch's throw (wound back, then forward, a hand at a time
-- when empowered) and the bottle lobbed onto its teammate (or herself, a hurt structure, a monster near the crosshair),
-- smashing there as the server heals what stands round it and burns the monsters there. A healed local player feels
-- it land.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local potionFx = require(script.Parent.Parent.Parent.Parent.Utils.potionFx)
local statueFx = require(script.Parent.Parent.Parent.Parent.Utils.statueFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local PotionTune = WitchCore.Potion
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The throw: the chest wound back WIND_CHEST, then thrown forward THROW_CHEST WIND_SECONDS later, given back
	-- STANCE_SECONDS after; the arm's jolt.
	WIND_CHEST = 0.22,
	WIND_NOD = 0.12,
	WIND_SECONDS = 0.09,
	THROW_CHEST = -0.2,
	THROW_NOD = -0.06,
	STANCE_SECONDS = 0.22,
	KICK = 1.4,
	-- A bottle landing on the local player: a breath of the lens and the pad.
	HEALED_FOV = 1.6,
	HEALED_FOV_RETURN = 0.3,
	HEALED_BUZZ = 0.2,
	HEALED_BUZZ_SECONDS = 0.08,
	-- A body's chest when its shape is unknown.
	CHEST = 2.5,
	-- The crosshair is on a teammate when its ray passes this near their root (an avatar is about 2 wide, 5 tall).
	TEAMMATE_WIDTH = 2.2,
})

local PotionToss = {}

-- The casters whose stance changes next, by the os.clock it does: thrown forward, then given back.
local throwsAt: { [Model]: number } = {}
local backsAt: { [Model]: number } = {}

local function windUp(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.WIND_CHEST, 0, Tune.WIND_NOD)
	local now = os.clock()
	throwsAt[model] = now + Tune.WIND_SECONDS
	backsAt[model] = now + Tune.WIND_SECONDS + Tune.STANCE_SECONDS
end

-- Where a bottle leaves `model`: its right hand, or its left for the second of an empowered throw.
local function handOf(model: Model?, index: number): Vector3?
	if not model then return nil end
	local arm = model:FindFirstChild(if index == 2 then "Left Arm" else "Right Arm")
	if arm and arm:IsA("BasePart") then return (arm.CFrame * CFrame.new(0, -1.1, 0)).Position end
	return model:GetPivot().Position
end

-- The root of the teammate the crosshair's ray passes over (the nearest along it), or nil: players come first, so the
-- splash's aim is never moved off one onto monsters.
local function aimedTeammate(): Vector3?
	local eye, direction = WeaponController.PointerRay()
	local best, bestAlong = nil, math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character or character == Local.Character then continue end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end
		local offset = root.Position - eye
		local along = offset:Dot(direction)
		if along <= 0 or along >= bestAlong then continue end
		if (offset - direction * along).Magnitude > Tune.TEAMMATE_WIDTH then continue end
		best, bestAlong = root.Position, along
	end
	return best
end

-- Whether the crosshair's point `aim` is on the floor at the local body's own feet (`root`'s): looking down at them
-- heals the Witch herself, as the server judges it.
local function isOwnFeet(aim: Vector3, root: BasePart): boolean
	local feet = root.Position - Vector3.yAxis * PotionTune.ROOT_UP
	if math.abs(aim.Y - feet.Y) > PotionTune.SELF_HEIGHT then return false end
	return ((aim - feet) * FLAT).Magnitude <= PotionTune.SELF_REACH
end

-- Where the bottle goes: a teammate the crosshair is on, else the floor at the Witch's own feet she looks down at, else
-- a worn statue the crosshair is on, else where its splash does most among the monsters near the
-- crosshair (the body under it kept in the splash), else the body under the crosshair, else the crosshair's point: the
-- server picks what the bottle goes to by what that point is on, a teammate aimed at first.
function PotionToss.AimAt(ability: TData.TAbility, aim: Vector3, root: BasePart): Vector3
	local teammate = aimedTeammate()
	if teammate then return teammate end
	if isOwnFeet(aim, root) then return aim end
	-- A statue is not the arena's, so it is not in the aim's way: the server heals the hurt one the point is on.
	local eye, direction = WeaponController.PointerRay()
	local statue = statueFx.Hit(eye, direction, (aim - eye).Magnitude, true)
	if statue then return statue end
	local radius = ability.BlastRadius or 0
	local area = if radius > 0 then WeaponController.AreaAim(radius, ability.Range, false) else nil
	return area or WeaponController.AimOnBody or aim
end

function PotionToss.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("PotionThrow", root)
	windUp(Local.Character)
end

function PotionToss.Step(_: number, dt: number)
	local now = os.clock()
	for model, at in throwsAt do
		if now < at then continue end
		throwsAt[model] = nil
		BodyPoseController.Stance(model, Tune.THROW_CHEST, 0, Tune.THROW_NOD)
		BodyPoseController.Kick(model, Tune.KICK)
	end
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	potionFx.Step(dt, TimeCore.TimeScale)
end

-- A heal heard on a body (its root), and felt when it is the local player's.
local function healed(root: BasePart)
	Cues.PlayOnPart("PotionHeal", root)
	if root.Parent ~= Local.Character then return end
	fovPunch.Punch(Tune.HEALED_FOV, Tune.HEALED_FOV_RETURN)
	GamepadController.Rumble(Tune.HEALED_BUZZ, Tune.HEALED_BUZZ_SECONDS)
end

potionFx.OnLanded = function(at: Vector3, target: BasePart?)
	Cues.Play("PotionSmash", at)
	if target then healed(target) end
end

-- Another's throw is posed and heard from here; the caster's own first was, as they pressed.
local function thrown(casterId: number, index: number)
	if casterId == Local.Id and index == 1 then return end
	local caster = Cues.ModelOf(casterId)
	windUp(caster)
	local casterRoot = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
	if casterRoot and casterRoot:IsA("BasePart") then Cues.PlayOnPart("PotionThrow", casterRoot) end
end

-- Where body `id` is drawn now, raised to its chest; nil once it is not.
local function bodyChest(id: number): Vector3?
	local frame = Bodies.GetCFrame(id)
	if not frame then return nil end
	local shape = Bodies.Shape(id)
	return frame.Position + Vector3.yAxis * (if shape then shape.x else Tune.CHEST)
end

ServerNetworkAbilities.PotionThrown.On(
	function(casterId: number, targetId: number, seconds: number, index: number, reach: number)
		local target = Cues.ModelOf(targetId)
		local root = if target then target:FindFirstChild("HumanoidRootPart") else nil
		local from = handOf(Cues.ModelOf(casterId), index)
		if not root or not root:IsA("BasePart") or not from then return end
		potionFx.Throw(from, root, seconds, reach)
		thrown(casterId, index)
	end
)

ServerNetworkAbilities.PotionThrownAtBody.On(
	function(casterId: number, bodyId: number, seconds: number, index: number, reach: number)
		local from = handOf(Cues.ModelOf(casterId), index)
		if not from or not bodyChest(bodyId) then return end
		potionFx.ThrowAt(from, function(): Vector3?
			return bodyChest(bodyId)
		end, nil, seconds, reach)
		thrown(casterId, index)
	end
)

ServerNetworkAbilities.PotionThrownAtSpot.On(
	function(casterId: number, spot: Vector3, seconds: number, index: number, reach: number)
		local from = handOf(Cues.ModelOf(casterId), index)
		if not from then return end
		potionFx.ThrowAt(from, function(): Vector3?
			return spot
		end, nil, seconds, reach)
		thrown(casterId, index)
	end
)

ServerNetworkAbilities.PotionHealed.On(function(ids: { number })
	local roots = {}
	for _, id in ids do
		local model = Cues.ModelOf(id)
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then roots[#roots + 1] = root end
	end
	potionFx.Splashed(roots)
	for _, root in roots do
		healed(root)
	end
end)

ServerNetworkAbilities.PotionMended.On(function(tops: { Vector3 })
	potionFx.Mended(tops)
	if tops[1] then Cues.Play("PotionHeal", tops[1]) end
end)

ServerNetworkAbilities.PotionBurned.On(function(ids: { number })
	local chests = {}
	for _, id in ids do
		local chest = bodyChest(id)
		if chest then chests[#chests + 1] = chest end
	end
	potionFx.Burned(chests)
	if chests[1] then Cues.Play("PotionBurn", chests[1]) end
end)

return PotionToss :: Types.TKind
