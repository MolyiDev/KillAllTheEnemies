-- The Grasp of the Grave as every client sees it (Utils/graspFx): the hand clawing out, sliding where the server
-- moves it (what its forearm ploughs through and kills thrown aside: Utils/blasts), and coming down. What dies under
-- its palm is pulled under the floor instead of falling (Utils/sinks, which the place's bodies read), and the piles of
-- bones it leaves are the server's word (the Corpse Lance kind lays them).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local graspFx = require(script.Parent.Parent.Parent.Parent.Utils.graspFx)
local lichFx = require(script.Parent.Parent.Parent.Parent.Utils.lichFx)
local sinks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.sinks)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local GraspTune = LichCore.Grasp
local UP = Vector3.yAxis

local Tune = table.freeze({
	PULL = { Pool = NumberRange.new(1, 1), Drag = NumberRange.new(8, 12), Puffs = NumberRange.new(2, 3) },
	-- The caster's stance: sunk and leant forward as they call the hand up (a hand driven into the ground), given
	-- back as it starts to slide; thrown forward again as it comes down.
	CALL_CHEST = -0.3,
	CALL_DROP = 0.5,
	CALL_NOD = -0.1,
	SLAM_CHEST = -0.2,
	SLAM_DROP = 0.2,
	SLAM_SECONDS = 0.35,
	-- The hand clawing out shakes every view within BURST_REACH of it, hardest at BURST_NEAR or closer; its caster's
	-- lens jumps and their pad buzzes.
	BURST_SHAKE = 2.4,
	BURST_SHAKE_SECONDS = 0.4,
	BURST_NEAR = 14,
	BURST_REACH = 120,
	BURST_FOV = 3,
	BURST_FOV_RETURN = 0.4,
	BURST_BUZZ = 0.5,
	BURST_BUZZ_SECONDS = 0.2,
	-- The floor torn as it slides rumbles the views near it.
	TEAR_SHAKE = 0.5,
	TEAR_SHAKE_SECONDS = 0.14,
	TEAR_REACH = 55,
	-- What the plough kills is thrown from its hole out to this past its reach.
	PLOUGH_THROW = 3,
	-- The palm's blow, by how big the hand is (its reach over GraspTune.HAND_RADIUS).
	SLAM_SHAKE = 5,
	SLAM_SHAKE_SECONDS = 0.6,
	SLAM_NEAR = 22,
	SLAM_REACH = 170,
	SLAM_FOV = 8,
	SLAM_FOV_RETURN = 0.6,
	SLAM_BUZZ = 0.9,
	SLAM_BUZZ_SECONDS = 0.3,
})

local GraveGrasp = {}

-- The casters whose stance is theirs for now, by the GameClock it is given back.
local stances: { [number]: number } = {}

local function pose(casterId: number, chest: number, drop: number, nod: number, seconds: number)
	local model = Cues.ModelOf(casterId)
	if not model then return end
	BodyPoseController.Stance(model, chest, drop, nod)
	stances[casterId] = TimeCore.GameClock + seconds
end

function GraveGrasp.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("GraspCall", root)
	if Local.Id ~= 0 then pose(Local.Id, Tune.CALL_CHEST, Tune.CALL_DROP, Tune.CALL_NOD, GraspTune.BURST) end
end

function GraveGrasp.Step(now: number, dt: number)
	for casterId, untilAt in stances do
		if now < untilAt then continue end
		stances[casterId] = nil
		BodyPoseController.Stance(Cues.ModelOf(casterId), 0, 0, 0)
	end
	graspFx.Step(dt, TimeCore.TimeScale)
end

graspFx.OnBurst = function(casterId: number, at: Vector3, _: number)
	Cues.Play("GraspBurst", at)
	Cues.ShakeBy(at, Tune.BURST_SHAKE, Tune.BURST_SHAKE_SECONDS, Tune.BURST_NEAR, Tune.BURST_REACH)
	if casterId ~= Local.Id then return end
	fovPunch.Punch(Tune.BURST_FOV, Tune.BURST_FOV_RETURN)
	GamepadController.Rumble(Tune.BURST_BUZZ, Tune.BURST_BUZZ_SECONDS)
end

graspFx.OnTorn = function(_: number, at: Vector3)
	-- What the forearm ploughs through and kills is thrown off its way: the kill reaches this client about now.
	blasts.Add(at, GraspTune.PLOUGH_REACH + Tune.PLOUGH_THROW)
	Cues.Play("GraspTear", at)
	Cues.ShakeBy(at, Tune.TEAR_SHAKE, Tune.TEAR_SHAKE_SECONDS, 0, Tune.TEAR_REACH)
end

graspFx.OnFalling = function(casterId: number, palm: Vector3, radius: number, seconds: number)
	Cues.Play("GraspFall", palm)
	-- What dies under the palm goes down into the floor: the kill reaches this client about as the palm lands.
	sinks.Add(palm, radius + GraspTune.GRACE + 2, seconds)
	pose(casterId, Tune.SLAM_CHEST, Tune.SLAM_DROP, 0, seconds + Tune.SLAM_SECONDS)
end

graspFx.OnLanded = function(casterId: number, palm: Vector3, radius: number)
	local strength = math.clamp(radius / GraspTune.HAND_RADIUS, 0.6, 1.6)
	Cues.Play("GraspSlam", palm)
	Cues.ShakeBy(palm, Tune.SLAM_SHAKE * strength, Tune.SLAM_SHAKE_SECONDS, Tune.SLAM_NEAR, Tune.SLAM_REACH)
	if casterId ~= Local.Id then return end
	fovPunch.Punch(Tune.SLAM_FOV * strength, Tune.SLAM_FOV_RETURN)
	GamepadController.Rumble(math.min(Tune.SLAM_BUZZ * strength, 1), Tune.SLAM_BUZZ_SECONDS)
end

ServerNetworkAbilities.GraspBurst.On(function(casterId: number, at: Vector3, way: Vector3, size: number)
	graspFx.Burst(casterId, at, way, size)
	EquipmentWearController.CrownCue(Cues.ModelOf(casterId), "Cast")
	if casterId == Local.Id then return end
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then Cues.PlayOnPart("GraspCall", root) end
	pose(casterId, Tune.CALL_CHEST, Tune.CALL_DROP, Tune.CALL_NOD, GraspTune.BURST)
end)

ServerNetworkAbilities.GraspMoved.On(graspFx.Move)

ServerNetworkAbilities.GraspSlammed.On(graspFx.Slam)

ServerNetworkAbilities.GraspGone.On(graspFx.Gone)

-- A body pulled under: the floor drinks it.
Bodies.Killed:Connect(function(_: number, at: Vector3)
	if not sinks.Near(at) then return end
	lichFx.Burst("Pull", Tune.PULL, at, UP)
	Cues.Play("GraspPull", at)
end)

return GraveGrasp :: Types.TKind
