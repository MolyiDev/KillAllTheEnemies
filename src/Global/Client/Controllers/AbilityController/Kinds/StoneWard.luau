-- Stone Ward as every client sees it (Utils/statueFx): its Gargoyle throwing an arm down to call it, the statue falling
-- out of the sky and slamming onto its spot, standing as stone, and breaking. This kind also gives statueFx its
-- sounds (Cues), its shakes and where bodies and characters are: every Gargoyle kind draws through it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local statueFx = require(script.Parent.Parent.Parent.Parent.Utils.statueFx)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The call: the chest thrown forward and the head down as an arm is thrown at the floor, given back STANCE_SECONDS
	-- later.
	CALL_CHEST = -0.22,
	CALL_NOD = -0.2,
	STANCE_SECONDS = 0.4,
	KICK = 2.4,
	-- A shake reaches in full within SHAKE_NEAR studs of the eye, nothing past SHAKE_REACH.
	SHAKE_NEAR = 16,
	SHAKE_REACH = 120,
	-- What a landing or a swoop kills is thrown out of a blast this far under it, this big.
	BLAST_UNDER = 1.5,
	BLAST_REACH = 11,
	-- The caster's pad on their own statue's landing.
	LAND_BUZZ = 0.55,
	LAND_BUZZ_SECONDS = 0.22,
	-- A body's chest when its shape is unknown.
	CHEST = 2.5,
	-- A statue cue heard again within its gap (s) only from at most half as far from the camera as the last: a
	-- Gargoyle's eight statues gather, wake, roar and beat their wings together, and eight of one sound at once is
	-- noise (two in step still doubled every roar and slam with "any nearer" passing).
	CUE_GAPS = table.freeze({
		StatueGather = 0.2,
		StatueShatter = 0.15,
		ShardsThrown = 0.15,
		ShardHit = 0.083,
		StatueChip = 0.083,
		StatueCrack = 0.25,
		StatueShake = 0.25,
		StatueRoar = 0.5,
		StatueLeap = 0.15,
		StatueWings = 0.2,
		StatueFlap = 0.12,
		StatueBrake = 0.2,
		StatueDive = 0.15,
		StatueSettle = 0.2,
	}),
})

local StoneWard = {}

-- The casters whose call is given back at an os.clock.
local backsAt: { [Model]: number } = {}
-- The statues the local player dropped (their pad buzzes as each lands).
local mine: { [number]: number } = {}
-- Each gapped cue's last play: when (os.clock) and how far from the camera (squared).
local cuePlayedAt: { [string]: number } = {}
local cueDistSq: { [string]: number } = {}

local function call(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.CALL_CHEST, 0, Tune.CALL_NOD)
	BodyPoseController.Kick(model, Tune.KICK)
	EquipmentWearController.WingsCue(model, "Ward")
	backsAt[model] = os.clock() + Tune.STANCE_SECONDS
end

-- The crosshair on a standing statue aims at its point on it, not the floor behind it (statues are in no aim's way):
-- the server puts the new one on the side aimed at.
function StoneWard.AimAt(_: TData.TAbility, aim: Vector3): Vector3
	local eye, direction = WeaponController.PointerRay()
	return statueFx.Hit(eye, direction, (aim - eye).Magnitude) or aim
end

function StoneWard.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("StoneWardCall", root)
	call(Local.Character)
end

function StoneWard.Step(_: number, dt: number)
	local now = os.clock()
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	-- The local player's own statues land on their pad.
	for id, landsAt in mine do
		if now < landsAt then continue end
		mine[id] = nil
		GamepadController.Rumble(Tune.LAND_BUZZ, Tune.LAND_BUZZ_SECONDS)
	end
	statueFx.Step(dt)
end

-- Whether statue cue `name` at `at` is heard (Tune.CUE_GAPS).
local function isHeard(name: string, at: Vector3): boolean
	local gap = Tune.CUE_GAPS[name]
	if not gap then return true end
	local now = os.clock()
	local offset = at - Workspace.CurrentCamera.CFrame.Position
	local distSq = offset:Dot(offset)
	local last = cuePlayedAt[name]
	if last and now - last < gap and distSq * 4 >= cueDistSq[name] then return false end
	cuePlayedAt[name] = now
	cueDistSq[name] = distSq
	return true
end

statueFx.OnCue = function(name: string, at: Vector3)
	if isHeard(name, at) then Cues.Play(name, at) end
	if name ~= "StatueLand" and name ~= "StatueSlam" then return end
	blasts.Add(at - Vector3.yAxis * Tune.BLAST_UNDER, Tune.BLAST_REACH)
end

statueFx.OnShake = function(at: Vector3, strength: number, seconds: number)
	Cues.ShakeBy(at, strength, seconds, Tune.SHAKE_NEAR, Tune.SHAKE_REACH)
end

statueFx.BodyChest = function(id: number): Vector3?
	local frame = Bodies.GetCFrame(id)
	if not frame then return nil end
	local shape = Bodies.Shape(id)
	return frame.Position + Vector3.yAxis * (if shape then shape.x else Tune.CHEST)
end

statueFx.CharacterChest = function(id: number): Vector3?
	local model = Cues.ModelOf(id)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root.Position + Vector3.yAxis * 0.6 else nil
end

ServerNetworkAbilities.StatueDropped.On(
	function(id: number, ownerId: number, at: Vector3, yaw: number, pose: number, seconds: number, reach: number)
		statueFx.Drop(id, at, yaw, pose, seconds, reach)
		if ownerId == Local.Id then
			mine[id] = os.clock() + seconds
			GamepadController.Rumble(Tune.LAND_BUZZ * 0.4, 0.1)
			return
		end
		local caster = Cues.ModelOf(ownerId)
		call(caster)
		local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then Cues.PlayOnPart("StoneWardCall", root) end
	end
)

ServerNetworkAbilities.StatueWorn.On(function(id: number, health: number)
	statueFx.Worn(id, health / 255)
end)

ServerNetworkAbilities.StatueCrumbled.On(function(id: number, isQuiet: boolean)
	mine[id] = nil
	statueFx.Crumble(id, isQuiet)
end)

return StoneWard :: Types.TKind
