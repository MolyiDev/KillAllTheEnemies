-- The Ghost Axe as every client sees it (Utils/ghostAxeFx): the ghost rising over its caster and growing in jumps,
-- its rectangle, and the blow. The caster's own client draws theirs ahead of the server's word, aims the rectangle
-- with the crosshair, brings the axe down on their second press, and asks for that press itself a beat after the
-- axe's last jump (Wants), so it comes down along their own aim.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local ghostAxeFx = require(script.Parent.Parent.Parent.Parent.Utils.ghostAxeFx)
local GhostAxeCore = require(ReplicatedStorage.GlobalShared.Core.GhostAxeCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local AxeTune = GhostAxeCore.Tune
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The caster's stance: looking up at the axe while it grows (the chest a little back, the head up, JUMP_CHEST and
	-- JUMP_NOD further for each jump it has made: the stance's spring is the jolt), thrown forward and down with it as
	-- it falls (SLAM_*), given back SLAM_STANCE_SECONDS after it lands.
	RAISE_CHEST = 0.14,
	RAISE_NOD = 0.22,
	JUMP_CHEST = 0.07,
	JUMP_NOD = 0.06,
	-- Each jump jolts its caster's view and pad, harder each time: the shake, its seconds and the buzz of the first,
	-- times the jump's number; and the lens opens JUMP_FOV wider a jump (easing there over JUMP_FOV_SECONDS), held
	-- until the axe lands.
	JUMP_SHAKE = 0.7,
	JUMP_SHAKE_SECONDS = 0.16,
	JUMP_FOV = 3,
	JUMP_FOV_SECONDS = 0.1,
	JUMP_BUZZ = 0.22,
	JUMP_BUZZ_SECONDS = 0.1,
	SLAM_CHEST = -0.38,
	SLAM_DROP = 0.25,
	SLAM_NOD = -0.15,
	SLAM_STANCE_SECONDS = 0.3,
	-- The blow shakes every view within SHAKE_REACH of it, by how big the axe was (the rectangle's half width over
	-- FULL_HALF), hardest at SHAKE_NEAR or closer; its caster's lens, opened by the jumps, closes over FOV_SECONDS and
	-- their pad buzzes.
	SHAKE = 4,
	SHAKE_SECONDS = 0.55,
	SHAKE_NEAR = 20,
	SHAKE_REACH = 140,
	FULL_HALF = 6,
	FOV_SECONDS = 0.16,
	BUZZ = 0.9,
	BUZZ_SECONDS = 0.25,
	-- What the blow kills is thrown up: blasts under the floor at BLASTS places along the rectangle.
	BLASTS = 3,
	BLAST_UNDER = 3,
	-- The local player's own axe is forgotten this long past when it must have landed, whatever was heard of it.
	LOST_SECONDS = 1.5,
})

local GhostAxe = {}

-- The local player's own axe: the GameClock it rose, how long it grows, its rectangle at full size, and whether its
-- press has been sent.
local own: {
	RaisedAt: number,
	GrowSeconds: number,
	Size: number,
	Ability: TData.TAbility,
	IsSent: boolean,
}? =
	nil
-- The casters whose stance is theirs for now, by the os.clock it is given back (math.huge while the axe stands).
local stances: { [number]: number } = {}

local function rootOf(casterId: number): (Model?, BasePart?)
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	return model, if root and root:IsA("BasePart") then root else nil
end

local function raise(casterId: number, growSeconds: number, length: number, halfWidth: number, from: number)
	local model, root = rootOf(casterId)
	if not model or not root then return end
	ghostAxeFx.Raise(casterId, root, growSeconds, length, halfWidth, from, from / AxeTune.FROM)
	stances[casterId] = math.huge
	BodyPoseController.Stance(model, Tune.RAISE_CHEST, 0, Tune.RAISE_NOD)
	Cues.PlayOnPart("GhostAxeRise", root)
end

local function slam(
	casterId: number,
	feet: Vector3,
	way: Vector3,
	from: number,
	length: number,
	halfWidth: number,
	seconds: number
)
	local model, root = rootOf(casterId)
	ghostAxeFx.Slam(casterId, feet, way, from, length, halfWidth, seconds)
	if not model or not root then return end
	stances[casterId] = os.clock() + seconds + Tune.SLAM_STANCE_SECONDS
	BodyPoseController.Stance(model, Tune.SLAM_CHEST, Tune.SLAM_DROP, Tune.SLAM_NOD)
	Cues.PlayOnPart("GhostAxeFall", root)
end

-- The way the local player aims from `root`: flat, toward what the crosshair is over.
local function aimWay(root: BasePart, aim: Vector3?): Vector3
	local aimPoint = Local.AimPoint
	local point = aim or (if aimPoint then aimPoint(root) else nil)
	local look = root.CFrame.LookVector
	local toAim = if point then Vector3.new(point.X - root.Position.X, 0, point.Z - root.Position.Z) else Vector3.zero
	local flat = if toAim.Magnitude > 0.5 then toAim else Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
end

function GhostAxe.CastAhead(ability: TData.TAbility, _: BasePart, _: Vector3)
	if Local.Id == 0 then return end
	local now = TimeCore.GameClock
	local size = if now < Local.EmpoweredUntil then Local.EmpoweredSize else 1
	local growSeconds = GhostAxeCore.GrowSeconds(ability, size)
	local from, length, halfWidth = GhostAxeCore.Rect(ability, size, 1)
	own = { RaisedAt = now, GrowSeconds = growSeconds, Size = size, Ability = ability, IsSent = false }
	raise(Local.Id, growSeconds, length, halfWidth, from)
end

-- The second press: the axe comes down along the aim, as grown as it is, ahead of the server's word.
function GhostAxe.Recast(_: TData.TAbility, root: BasePart, aim: Vector3): boolean?
	local mine = own
	if not mine then return nil end
	local now = TimeCore.GameClock
	if mine.IsSent or now - mine.RaisedAt < AxeTune.MIN_SECONDS then return false end
	mine.IsSent = true
	local growth = GhostAxeCore.Growth(now - mine.RaisedAt, mine.GrowSeconds)
	local from, length, halfWidth = GhostAxeCore.Rect(mine.Ability, mine.Size, growth)
	slam(Local.Id, root.Position, aimWay(root, aim), from, length, halfWidth, AxeTune.SLAM_SECONDS)
	return true
end

-- A beat after its last jump it comes down by itself: this client asks for the press, so it falls along its own aim.
function GhostAxe.Wants(): boolean
	local mine = own
	return mine ~= nil
		and not mine.IsSent
		and TimeCore.GameClock - mine.RaisedAt >= GhostAxeCore.FullSeconds(mine.GrowSeconds)
end

function GhostAxe.Step(now: number, dt: number)
	local mine = own
	local lostAfter = AxeTune.LATE + AxeTune.SLAM_SECONDS + Tune.LOST_SECONDS
	if mine and now - mine.RaisedAt > GhostAxeCore.FullSeconds(mine.GrowSeconds) + lostAfter then
		own = nil
		mine = nil
	end
	local character = Local.Character
	local root = if mine and character then character:FindFirstChild("HumanoidRootPart") else nil
	if mine and not mine.IsSent and root and root:IsA("BasePart") then ghostAxeFx.Aim(Local.Id, aimWay(root, nil)) end

	local clock = os.clock()
	for casterId, untilAt in stances do
		if clock < untilAt then continue end
		stances[casterId] = nil
		BodyPoseController.Stance(Cues.ModelOf(casterId), 0, 0, 0)
	end
	ghostAxeFx.Step(dt, TimeCore.TimeScale)
end

function GhostAxe.SelfRemoving()
	own = nil
	fovPunch.Hold("GhostAxe", 0, Tune.FOV_SECONDS)
	if Local.Id ~= 0 then ghostAxeFx.Drop(Local.Id) end
end

-- The axe has jumped a size (`jump`: 1 to GhostAxeCore's JUMPS): its caster leans further back under it, and their
-- own view and pad take the jolt.
ghostAxeFx.OnJumped = function(casterId: number, jump: number)
	local model, root = rootOf(casterId)
	if not model or not root then return end
	-- A bag a jump: the axe bigger each time, each a step deeper and louder in its files (GhostAxeGrow1 to 3).
	Cues.PlayOnPart("GhostAxeGrow" .. jump, root)
	-- Only while the axe still stands (its stance held): a jump on the frame it is brought down has nothing to lean under.
	if stances[casterId] == math.huge then
		BodyPoseController.Stance(
			model,
			Tune.RAISE_CHEST + Tune.JUMP_CHEST * jump,
			0,
			Tune.RAISE_NOD + Tune.JUMP_NOD * jump
		)
	end
	if casterId ~= Local.Id then return end
	CameraController.Shake(Tune.JUMP_SHAKE * jump, Cues.SHAKE_ROUGHNESS, Tune.JUMP_SHAKE_SECONDS)
	fovPunch.Hold("GhostAxe", Tune.JUMP_FOV * jump, Tune.JUMP_FOV_SECONDS)
	GamepadController.Rumble(math.min(Tune.JUMP_BUZZ * jump, 1), Tune.JUMP_BUZZ_SECONDS)
end

ghostAxeFx.OnLanded = function(casterId: number, middle: Vector3, way: Vector3, length: number, halfWidth: number)
	for index = 1, Tune.BLASTS do
		local along = (index - 0.5) / Tune.BLASTS - 0.5
		blasts.Add(middle + way * (length * along) - UP * Tune.BLAST_UNDER, halfWidth * 1.6 + Tune.BLAST_UNDER)
	end
	local strength = math.clamp(halfWidth / Tune.FULL_HALF, 0.4, 1.6)
	Cues.Play("GhostAxeSlam", middle)
	Cues.ShakeBy(middle, Tune.SHAKE * strength, Tune.SHAKE_SECONDS, Tune.SHAKE_NEAR, Tune.SHAKE_REACH)
	if casterId ~= Local.Id then return end
	own = nil
	fovPunch.Hold("GhostAxe", 0, Tune.FOV_SECONDS)
	GamepadController.Rumble(math.min(Tune.BUZZ * strength, 1), Tune.BUZZ_SECONDS)
end

ServerNetworkAbilities.GhostAxeRaised.On(
	function(casterId: number, growSeconds: number, length: number, halfWidth: number, from: number)
		-- The caster drew their own as they pressed.
		if casterId == Local.Id and own then return end
		raise(casterId, growSeconds, length, halfWidth, from)
	end
)

ServerNetworkAbilities.GhostAxeSlammed.On(
	function(
		casterId: number,
		feet: Vector3,
		way: Vector3,
		from: number,
		length: number,
		halfWidth: number,
		seconds: number
	)
		local mine = own
		if casterId == Local.Id and mine then
			-- Already coming down on this client's own press, onto the rectangle the server deals (a press sent on
			-- the beat of a jump can land a jump later there); a fall the server started itself is drawn now.
			if mine.IsSent then
				ghostAxeFx.Fit(casterId, from, length, halfWidth)
				return
			end
			mine.IsSent = true
		end
		slam(casterId, feet, way, from, length, halfWidth, seconds)
	end
)

ServerNetworkAbilities.GhostAxeDropped.On(function(casterId: number)
	if casterId == Local.Id then own = nil end
	ghostAxeFx.Drop(casterId)
	if not stances[casterId] then return end
	stances[casterId] = nil
	BodyPoseController.Stance(Cues.ModelOf(casterId), 0, 0, 0)
end)

return GhostAxe :: Types.TKind
