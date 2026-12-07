-- Doomsday as every client sees it (Utils/doomsdayFx, Utils/doomRayFx, and the line's skulls: Utils/doomFx): the
-- storm, the guards rising, striking where the server sends them and falling apart, and the ray charging in a ball
-- before the Lich and fired. The caster's own client keeps what the ultimate does to their abilities (Corpse Lance
-- alone free and quick: Local.Empowered*) and says where the ray goes: on the beat it is fired it asks for its own
-- slot's press (Wants), so the ray runs out along its own aim, and while it burns it asks again STEER_EVERY seconds,
-- so the server steers it after the aim. The ray has no warning on the floor: its charge is its warning, and the
-- ball rides the aim it will be fired down. The guards go where the server says (they hunt on their own).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local doomFx = require(script.Parent.Parent.Parent.Parent.Utils.doomFx)
local doomRayFx = require(script.Parent.Parent.Parent.Parent.Utils.doomRayFx)
local doomsdayFx = require(script.Parent.Parent.Parent.Parent.Utils.doomsdayFx)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local DoomTune = LichCore.Doomsday

local Tune = table.freeze({
	-- The caster's stance: thrown back with the head up at the sky while the storm gathers and the guards rise,
	-- thrown forward as the ray goes for RAY_STANCE seconds, then theirs again.
	CALL_CHEST = 0.26,
	CALL_NOD = 0.3,
	RAY_CHEST = -0.34,
	RAY_DROP = 0.3,
	RAY_NOD = -0.1,
	RAY_STANCE = 0.8,
	-- A guard clawing out shakes every view within RISE_REACH of it, hardest at RISE_NEAR or closer.
	RISE_SHAKE = 3,
	RISE_SHAKE_SECONDS = 0.5,
	RISE_NEAR = 24,
	RISE_REACH = 170,
	-- Its roar once it is up.
	ROAR_SHAKE = 1.6,
	ROAR_SHAKE_SECONDS = 0.5,
	-- The charge: its caster's lens is held CHARGE_FOV degrees wider as it fills (eased over CHARGE_FOV_SECONDS) and
	-- let go on the shot (FIRE_FOV_SECONDS); each step it takes shakes the views near it a little more and buzzes
	-- its caster's pad.
	CHARGE_FOV = 7,
	CHARGE_FOV_SECONDS = 1.1,
	FIRE_FOV_SECONDS = 0.09,
	NOTCH_SHAKE = 0.5,
	NOTCH_SHAKE_SECONDS = 0.18,
	NOTCH_REACH = 80,
	NOTCH_BUZZ = 0.22,
	NOTCH_BUZZ_SECONDS = 0.1,
	-- The ray: every view near its start, and its caster's pad.
	RAY_SHAKE = 5.5,
	RAY_SHAKE_SECONDS = 0.9,
	RAY_NEAR = 24,
	RAY_REACH = 200,
	RAY_BUZZ = 1,
	RAY_BUZZ_SECONDS = 0.6,
	-- What it kills is thrown off its line: a blast every THROW_EVERY studs down its first THROW_REACH, THROW_PAST
	-- its half width big.
	THROW_EVERY = 10,
	THROW_REACH = 160,
	THROW_PAST = 4,
	-- A guard's blow, a slam SLAM_MORE times a swing's.
	BLOW_SHAKE = 2.2,
	BLOW_SHAKE_SECONDS = 0.35,
	BLOW_NEAR = 18,
	BLOW_REACH = 130,
	SLAM_MORE = 1.7,
	-- A guard's death: its claws taking its weight on the floor, its ribs laid down (both gentle: it sinks, it does
	-- not fall), its bones a pile.
	CATCH_SHAKE = 0.6,
	CATCH_SHAKE_SECONDS = 0.25,
	THUD_SHAKE = 1,
	THUD_SHAKE_SECONDS = 0.35,
	DOWN_SHAKE = 1.6,
	DOWN_SHAKE_SECONDS = 0.3,
	DOWN_REACH = 100,
	-- A blow landing on a guard.
	HIT_SHAKE = 1.2,
	HIT_SHAKE_SECONDS = 0.25,
	-- Corpse Lance comes back this soon meanwhile, when the ability's data names no time (AbilityService's Doomsday).
	LANCE_SECONDS = 0.6,
	-- The local player's own Doomsday is forgotten this long past when it must have ended, whatever was heard of it.
	LOST_SECONDS = 3,
	-- While the ray burns, the aim is told this often.
	STEER_EVERY = 0.08,
})

local Doomsday = {}

-- The local player's own Doomsday: the GameClock it was cast, how long it lasts, and whether its ray's press is sent.
local own: { CastAt: number, Seconds: number, IsSent: boolean, SteerAt: number }? = nil
-- The casters whose stance is theirs for now, by the GameClock it is given back.
local stances: { [number]: number } = {}

local function feetOf(casterId: number): Vector3?
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root.Position - Vector3.yAxis * (root.Size.Y * 1.5) else nil
end

local function pose(casterId: number, chest: number, drop: number, nod: number, seconds: number)
	local model = Cues.ModelOf(casterId)
	if not model then return end
	BodyPoseController.Stance(model, chest, drop, nod)
	stances[casterId] = TimeCore.GameClock + seconds
end

-- Where a Lich's feet are and the flat way their ray would go now: the local player's own along their aim, anybody
-- else's the way their body faces.
local function standOf(casterId: number): (Vector3?, Vector3?)
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return nil, nil end
	local feet = root.Position - Vector3.yAxis * (root.Size.Y * 1.5)
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local aimPoint = Local.AimPoint
	if casterId == Local.Id and aimPoint then
		local aim = aimPoint(root)
		local toAim = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
		if toAim.Magnitude > 0.5 then flat = toAim end
	end
	return feet, if flat.Magnitude > 1e-3 then flat.Unit else nil
end

local function forget()
	own = nil
	fovPunch.Hold("Doomsday", 0, Tune.FIRE_FOV_SECONDS)
	Local.UltimateUntil = 0
	Local.EmpoweredUntil = 0
	Local.EmpoweredKinds = nil
end

function Doomsday.CastAhead(ability: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("DoomsdayCall", root)
	local now = TimeCore.GameClock
	local seconds = DoomTune.GUARD_AT + ability.Duration
	own = { CastAt = now, Seconds = seconds, IsSent = false, SteerAt = 0 }
	fovPunch.Hold("Doomsday", Tune.CHARGE_FOV, Tune.CHARGE_FOV_SECONDS)
	-- The bar burns down over the guards' time only: it holds full until they are up and hunting.
	Local.UltimateUntil = now + seconds
	Local.UltimateSeconds = ability.Duration
	Local.EmpoweredUntil = now + seconds
	Local.EmpoweredCooldown = ability.EmpoweredCooldown or Tune.LANCE_SECONDS
	Local.EmpoweredSize = 1
	Local.EmpoweredKinds = { CorpseLance = true }
	if Local.Id ~= 0 then pose(Local.Id, Tune.CALL_CHEST, 0, Tune.CALL_NOD, DoomTune.RAY_AT) end
end

-- Whether `mine`'s ray may still be steered (its burn, with the server's late firing to spare).
local function isSteering(mine: { CastAt: number }, now: number): boolean
	return now <= mine.CastAt + DoomTune.RAY_AT + DoomTune.RAY_LATE + DoomTune.RAY_SECONDS
end

-- The slot pressed while the Doomsday is out: the ray's press on its beat and its steering while it burns (asked for
-- by Wants), nothing otherwise.
function Doomsday.Recast(_: TData.TAbility, _: BasePart, _: Vector3): boolean?
	local mine = own
	if not mine then return nil end
	local now = TimeCore.GameClock
	if mine.IsSent then return isSteering(mine, now) end
	if now < mine.CastAt + DoomTune.RAY_AT then return false end
	mine.IsSent = true
	return true
end

function Doomsday.Wants(): boolean
	local mine = own
	if not mine then return false end
	local now = TimeCore.GameClock
	if not mine.IsSent then return now >= mine.CastAt + DoomTune.RAY_AT end
	if not isSteering(mine, now) or now - mine.SteerAt < Tune.STEER_EVERY then return false end
	mine.SteerAt = now
	return true
end

function Doomsday.Step(now: number, dt: number)
	local mine = own
	if mine and now > mine.CastAt + mine.Seconds + Tune.LOST_SECONDS then forget() end
	for casterId, untilAt in stances do
		if now < untilAt then continue end
		stances[casterId] = nil
		BodyPoseController.Stance(Cues.ModelOf(casterId), 0, 0, 0)
	end
	doomRayFx.OwnId = Local.Id
	doomRayFx.Step(dt, standOf)
	doomsdayFx.Step(dt, TimeCore.TimeScale, feetOf)
end

function Doomsday.SelfRemoving()
	if own then forget() end
end

-- The guard's clips, once they are uploaded: one at 0 is not played (doomsdayFx brings a guard up by code meanwhile).
local guardClips: { Instance } = {}
for name, id in LichCore.GUARD_CLIPS do
	if id == 0 then continue end
	local clip = Instance.new("Animation")
	clip.Name = name
	clip.AnimationId = `rbxassetid://{id}`
	doomsdayFx.Clips[name] = clip
	guardClips[#guardClips + 1] = clip
end
-- Fetched before the first Doomsday: a clip still coming down as it is played leaves its guard in its rest pose.
task.spawn(ContentProvider.PreloadAsync, ContentProvider, guardClips)

doomsdayFx.OnCalled = function(_: number, at: Vector3)
	Cues.Play("DoomsdaySky", at)
end

doomsdayFx.OnRise = function(_: number, at: Vector3)
	Cues.Play("GuardRise", at)
	Cues.ShakeBy(at, Tune.RISE_SHAKE, Tune.RISE_SHAKE_SECONDS, Tune.RISE_NEAR, Tune.RISE_REACH)
end

doomsdayFx.OnRoar = function(_: number, at: Vector3)
	Cues.Play("GuardRoar", at)
	Cues.ShakeBy(at, Tune.ROAR_SHAKE, Tune.ROAR_SHAKE_SECONDS, Tune.RISE_NEAR, Tune.RISE_REACH)
end

doomRayFx.OnNotch = function(casterId: number, at: Vector3, level: number)
	Cues.Play("DoomsdayCharge" .. level, at)
	Cues.ShakeBy(at, Tune.NOTCH_SHAKE * level, Tune.NOTCH_SHAKE_SECONDS, 0, Tune.NOTCH_REACH)
	if casterId == Local.Id then GamepadController.Rumble(Tune.NOTCH_BUZZ * level, Tune.NOTCH_BUZZ_SECONDS) end
end

doomRayFx.OnFired = function(
	casterId: number,
	from: Vector3,
	way: Vector3,
	length: number,
	halfWidth: number,
	far: Vector3,
	isWall: boolean
)
	Cues.Play("DoomsdayRay", from)
	if isWall then Cues.Play("DoomsdayRayBurn", far) end
	Cues.ShakeBy(from, Tune.RAY_SHAKE, Tune.RAY_SHAKE_SECONDS, Tune.RAY_NEAR, Tune.RAY_REACH)
	pose(casterId, Tune.RAY_CHEST, Tune.RAY_DROP, Tune.RAY_NOD, Tune.RAY_STANCE)
	-- What the ray kills is blown off its line: the kills reach this client about now.
	for along = 0, math.min(length, Tune.THROW_REACH), Tune.THROW_EVERY do
		blasts.Add(from + way * along - Vector3.yAxis * DoomTune.RAY_UP, halfWidth + Tune.THROW_PAST)
	end
	if casterId ~= Local.Id then return end
	-- The lens was held wider through the charge: it closes on the shot.
	fovPunch.Hold("Doomsday", 0, Tune.FIRE_FOV_SECONDS)
	GamepadController.Rumble(Tune.RAY_BUZZ, Tune.RAY_BUZZ_SECONDS)
end

-- What the ray kills as it is steered is blown off it where it burns.
doomRayFx.OnBurning = function(_: number, at: Vector3, halfWidth: number)
	blasts.Add(at, halfWidth + Tune.THROW_PAST)
end

doomRayFx.OnOut = function(_: number, at: Vector3)
	Cues.Play("DoomsdayRayOut", at)
end

doomsdayFx.OnSwing = function(_: number, at: Vector3, blowId: number)
	Cues.Play(if blowId == LichCore.SLAM then "GuardSlamUp" else "GuardSwing", at)
end

doomsdayFx.OnBlow = function(_: number, at: Vector3, blowId: number, _: number)
	local isSlam = blowId == LichCore.SLAM
	Cues.Play(if isSlam then "GuardSlam" else "GuardRake", at)
	local strength = if isSlam then Tune.SLAM_MORE else 1
	Cues.ShakeBy(at, Tune.BLOW_SHAKE * strength, Tune.BLOW_SHAKE_SECONDS, Tune.BLOW_NEAR, Tune.BLOW_REACH)
end

doomsdayFx.OnHit = function(_: number, at: Vector3)
	Cues.Play("GuardHit", at)
	Cues.ShakeBy(at, Tune.HIT_SHAKE, Tune.HIT_SHAKE_SECONDS, 0, Tune.DOWN_REACH)
end

doomsdayFx.OnDeath = function(_: number, at: Vector3)
	Cues.Play("GuardDeath", at)
end

doomsdayFx.OnCatch = function(_: number, at: Vector3)
	Cues.Play("GuardCatch", at)
	Cues.ShakeBy(at, Tune.CATCH_SHAKE, Tune.CATCH_SHAKE_SECONDS, 0, Tune.DOWN_REACH)
end

doomsdayFx.OnThud = function(_: number, at: Vector3)
	Cues.Play("GuardThud", at)
	Cues.ShakeBy(at, Tune.THUD_SHAKE, Tune.THUD_SHAKE_SECONDS, 0, Tune.DOWN_REACH)
end

doomsdayFx.OnDown = function(_: number, at: Vector3)
	Cues.Play("GuardFall", at)
	Cues.ShakeBy(at, Tune.DOWN_SHAKE, Tune.DOWN_SHAKE_SECONDS, 0, Tune.DOWN_REACH)
end

ServerNetworkAbilities.DoomsdayCalled.On(
	function(casterId: number, at: Vector3, way: Vector3, guards: number, guardSeconds: number)
		doomsdayFx.Call(casterId, casterId == Local.Id, at, way, guards, guardSeconds)
		doomRayFx.Charge(casterId, at, way)
		EquipmentWearController.CrownCue(Cues.ModelOf(casterId), "Rise")
		if casterId == Local.Id then return end
		local model = Cues.ModelOf(casterId)
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then Cues.PlayOnPart("DoomsdayCall", root) end
		pose(casterId, Tune.CALL_CHEST, 0, Tune.CALL_NOD, DoomTune.RAY_AT)
	end
)

ServerNetworkAbilities.DoomsdayRay.On(
	function(casterId: number, feet: Vector3, way: Vector3, reach: number, halfWidth: number)
		-- Fired by the server itself when this client's press never came: it is not asked for again.
		local mine = own
		if casterId == Local.Id and mine then mine.IsSent = true end
		doomRayFx.Fire(casterId, feet, way, reach, halfWidth)
		EquipmentWearController.CrownCue(Cues.ModelOf(casterId), "Fire")
	end
)

ServerNetworkAbilities.DoomsdayRaySteered.On(doomRayFx.Steer)

ServerNetworkAbilities.DoomsdayGuardsMoved.On(doomsdayFx.Move)

ServerNetworkAbilities.DoomsdayStruck.On(doomsdayFx.Strike)

ServerNetworkAbilities.DoomsdayGuardDied.On(doomsdayFx.Died)

ServerNetworkAbilities.DoomsdayEnded.On(function(casterId: number, isCollapse: boolean)
	doomsdayFx.End(casterId, isCollapse)
	doomRayFx.Cancel(casterId)
	EquipmentWearController.CrownCue(Cues.ModelOf(casterId), "Settle")
	if casterId == Local.Id then forget() end
end)

ServerNetworkAbilities.DoomedLine.On(function(_: number, bodyIds: { number }, seconds: number)
	doomFx.Line(bodyIds, seconds)
end)

return Doomsday :: Types.TKind
