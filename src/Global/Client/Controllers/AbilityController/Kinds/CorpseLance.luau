-- Corpse Lance as every client sees it (Utils/corpseLanceFx, and the piles of bones it fires: Utils/bonePileFx): the
-- threads, the spikes bursting out one after another, the volley and each spike going in. What a spike kills is
-- thrown on along its flight (Utils/blasts).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local bonePileFx = require(script.Parent.Parent.Parent.Parent.Utils.bonePileFx)
local corpseLanceFx = require(script.Parent.Parent.Parent.Parent.Utils.corpseLanceFx)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local LanceTune = LichCore.Lance

local Tune = table.freeze({
	-- The caster's stance: thrown back as they call the dead up, then forward as the volley goes, given back
	-- STANCE_SECONDS after the last spike leaves.
	CALL_CHEST = 0.2,
	CALL_NOD = 0.18,
	THROW_CHEST = -0.24,
	THROW_NOD = -0.08,
	STANCE_SECONDS = 0.25,
	-- Each spike leaving jolts its caster's view and pad, a little harder each time up to LEAVE_MOST of them.
	LEAVE_SHAKE = 0.35,
	LEAVE_SHAKE_SECONDS = 0.1,
	LEAVE_MOST = 8,
	LEAVE_FOV = 0.6,
	LEAVE_FOV_RETURN = 0.25,
	LEAVE_BUZZ = 0.25,
	LEAVE_BUZZ_SECONDS = 0.05,
	-- A spike going into a body shakes the views near it.
	HIT_SHAKE = 0.8,
	HIT_SHAKE_SECONDS = 0.12,
	HIT_NEAR = 10,
	HIT_REACH = 70,
})

local CorpseLance = {}

-- The casters whose stance is theirs for now, by the GameClock it changes: thrown forward, then given back.
local throwsAt: { [number]: number } = {}
local backsAt: { [number]: number } = {}

local function chestOf(casterId: number): Vector3?
	local model = Cues.ModelOf(casterId)
	local torso = if model then model:FindFirstChild("Torso") else nil
	return if torso and torso:IsA("BasePart") then torso.Position else nil
end

function CorpseLance.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("LanceCall", root)
	if Local.Id == 0 then return end
	BodyPoseController.Stance(Local.Character, Tune.CALL_CHEST, 0, Tune.CALL_NOD)
	throwsAt[Local.Id] = TimeCore.GameClock + LanceTune.RISE
	backsAt[Local.Id] = TimeCore.GameClock + LanceTune.RISE + Tune.STANCE_SECONDS
end

function CorpseLance.Step(now: number, dt: number)
	for casterId, at in throwsAt do
		if now < at then continue end
		throwsAt[casterId] = nil
		BodyPoseController.Stance(Cues.ModelOf(casterId), Tune.THROW_CHEST, 0, Tune.THROW_NOD)
	end
	for casterId, at in backsAt do
		if now < at then continue end
		backsAt[casterId] = nil
		BodyPoseController.Stance(Cues.ModelOf(casterId), 0, 0, 0)
	end

	corpseLanceFx.Step(dt, TimeCore.TimeScale, chestOf)
	bonePileFx.Step(dt)
end

corpseLanceFx.BodyFrame = function(id: number): CFrame?
	return Bodies.GetCFrame(id)
end

corpseLanceFx.BodyShape = function(id: number): vector?
	return (Bodies.Shape(id))
end

corpseLanceFx.OnBurst = function(_: number, at: Vector3)
	Cues.Play("LanceBurst", at)
end

corpseLanceFx.OnLeft = function(casterId: number, at: Vector3, index: number, _: number)
	Cues.Play("LanceFly", at)
	if casterId ~= Local.Id then return end
	local strength = math.min(index, Tune.LEAVE_MOST) / Tune.LEAVE_MOST
	CameraController.Shake(Tune.LEAVE_SHAKE * (0.5 + strength), Cues.SHAKE_ROUGHNESS, Tune.LEAVE_SHAKE_SECONDS)
	fovPunch.Punch(Tune.LEAVE_FOV * (0.5 + strength), Tune.LEAVE_FOV_RETURN)
	GamepadController.Rumble(Tune.LEAVE_BUZZ, Tune.LEAVE_BUZZ_SECONDS)
end

corpseLanceFx.OnLanded = function(_: number, at: Vector3, way: Vector3, isBody: boolean)
	Cues.Play(if isBody then "LanceHit" else "LanceStick", at)
	if not isBody then return end
	-- What it kills is thrown on along its flight: the kill reaches this client about now.
	blasts.Add(at - way * LanceTune.THROW_BACK, LanceTune.THROW_RADIUS)
	Cues.ShakeBy(at, Tune.HIT_SHAKE, Tune.HIT_SHAKE_SECONDS, Tune.HIT_NEAR, Tune.HIT_REACH)
end

corpseLanceFx.OnPileSpent = bonePileFx.Spend

ServerNetworkAbilities.CorpseLanced.On(
	function(
		casterId: number,
		froms: { Vector3 },
		targets: { number },
		piles: { number },
		seconds: { number },
		ends: { Vector3 }
	)
		corpseLanceFx.Volley(casterId, chestOf(casterId), froms, targets, piles, seconds, ends)
		EquipmentWearController.CrownCue(Cues.ModelOf(casterId), "Cast")
		-- Another's cast is heard and posed from here; the caster's own was, as they pressed.
		local now = TimeCore.GameClock
		local last = LichCore.LanceLeaves(#froms)
		if casterId ~= Local.Id then
			local model = Cues.ModelOf(casterId)
			local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then Cues.PlayOnPart("LanceCall", root) end
			BodyPoseController.Stance(model, Tune.CALL_CHEST, 0, Tune.CALL_NOD)
			throwsAt[casterId] = now + LanceTune.RISE
		end
		backsAt[casterId] = now + last + Tune.STANCE_SECONDS
	end
)

ServerNetworkAbilities.BonePilesLaid.On(function(ids: { number }, places: { Vector3 }, cause: number, seconds: number)
	for index, id in ids do
		local at = places[index]
		if at then bonePileFx.Lay(id, at, cause, seconds) end
	end
end)

ServerNetworkAbilities.BonePilesGone.On(function(ids: { number })
	for _, id in ids do
		bonePileFx.Sink(id)
	end
	corpseLanceFx.Clear()
end)

return CorpseLance :: Types.TKind
