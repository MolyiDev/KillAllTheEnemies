-- Corpse Lance as every client sees it (Utils/corpseLanceFx, and the piles of bones it fires: Utils/bonePileFx): the
-- ring of bone bursting out round the Lich and up through the bodies it spears, then the threads, the spikes bursting
-- out of the piles one after another, the volley and each spike going in. What a spike kills is thrown on along its
-- flight, what the ring kills out from the Lich (Utils/blasts).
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
	-- The caster's stance: thrown back as they call the dead up, then forward as the ring bursts out of the floor,
	-- given back STANCE_SECONDS after the last spike leaves.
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
	-- The ring bursting out round its caster: a jolt of their view, lens and pad, and the views near it; each spike up
	-- under a body a small one more, up to SPEAR_MOST of them. A spike is heard once each SPEAR_GAP seconds a caster at
	-- most: ten land within 0.05 s on a close crowd, and things landing that close are one sound (Sounds.md 8).
	RING_SHAKE = 1.1,
	RING_SHAKE_SECONDS = 0.22,
	RING_FOV = 1.6,
	RING_FOV_RETURN = 0.32,
	RING_BUZZ = 0.6,
	RING_BUZZ_SECONDS = 0.12,
	RING_NEAR = 12,
	RING_REACH = 80,
	SPEAR_SHAKE = 0.25,
	SPEAR_SHAKE_SECONDS = 0.08,
	SPEAR_MOST = 6,
	SPEAR_GAP = 0.15,
	-- What a spike up through a body kills is thrown on out and up: the blast this far behind it, this big.
	SPEAR_THROW_BACK = 2.5,
	SPEAR_THROW_RADIUS = 6,
})

local CorpseLance = {}

-- The casters whose stance is theirs for now, by the GameClock it changes: thrown forward, then given back.
local throwsAt: { [number]: number } = {}
local backsAt: { [number]: number } = {}
-- When each caster's ring last voiced a spike, by the GameClock.
local spearHeardAt: { [number]: number } = {}

local function chestOf(casterId: number): Vector3?
	local model = Cues.ModelOf(casterId)
	local torso = if model then model:FindFirstChild("Torso") else nil
	return if torso and torso:IsA("BasePart") then torso.Position else nil
end

function CorpseLance.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("LanceCall", root)
	if Local.Id == 0 then return end
	BodyPoseController.Stance(Local.Character, Tune.CALL_CHEST, 0, Tune.CALL_NOD)
	throwsAt[Local.Id] = TimeCore.GameClock + LanceTune.RING_AT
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

corpseLanceFx.OnRing = function(casterId: number, at: Vector3, _: number)
	Cues.Play("LanceRing", at)
	if casterId ~= Local.Id then
		Cues.ShakeBy(at, Tune.RING_SHAKE, Tune.RING_SHAKE_SECONDS, Tune.RING_NEAR, Tune.RING_REACH)
		return
	end
	CameraController.Shake(Tune.RING_SHAKE, Cues.SHAKE_ROUGHNESS, Tune.RING_SHAKE_SECONDS)
	fovPunch.Punch(Tune.RING_FOV, Tune.RING_FOV_RETURN)
	GamepadController.Rumble(Tune.RING_BUZZ, Tune.RING_BUZZ_SECONDS)
end

corpseLanceFx.OnSpear = function(casterId: number, at: Vector3, out: Vector3, index: number)
	local now = TimeCore.GameClock
	if now - (spearHeardAt[casterId] or -math.huge) >= Tune.SPEAR_GAP then
		spearHeardAt[casterId] = now
		Cues.Play("LanceSpear", at)
	end
	-- What it kills is thrown on out from the Lich: the kill reaches this client about now.
	blasts.Add(at - out * Tune.SPEAR_THROW_BACK, Tune.SPEAR_THROW_RADIUS)
	if casterId ~= Local.Id or index > Tune.SPEAR_MOST then return end
	CameraController.Shake(Tune.SPEAR_SHAKE, Cues.SHAKE_ROUGHNESS, Tune.SPEAR_SHAKE_SECONDS)
end

ServerNetworkAbilities.CorpseLanced.On(
	function(
		casterId: number,
		froms: { Vector3 },
		targets: { number },
		piles: { number },
		seconds: { number },
		ends: { Vector3 },
		ground: Vector3,
		reach: number,
		ringTargets: { number },
		ringDelays: { number }
	)
		corpseLanceFx.Ring(casterId, ground, reach, ringTargets, ringDelays)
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
			throwsAt[casterId] = now + LanceTune.RING_AT
		end
		backsAt[casterId] = now + math.max(last, LanceTune.RISE) + Tune.STANCE_SECONDS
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
