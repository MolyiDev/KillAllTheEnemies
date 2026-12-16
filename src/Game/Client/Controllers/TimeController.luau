-- The client's half of the match clock: TimeCore follows the server's scale (TimeService), eased the same way, and the
-- local body is slowed with it. The body is the one thing this side leaves to the engine's physics, so its slow
-- motion is made here: gravity goes with the square of the scale and its speeds with the scale, which keeps every
-- fall and jump the same shape, only slower. While the upgrade cards cover the screen, or a spider's web holds it
-- (Bosses.Webbed), it neither walks nor jumps, and in a spider's web patch (Utils/spiderFx) it wades. The Speed card,
-- the WalkSpeed equipment add and an ability's pace (AbilityController/Steer) are laid on here too: the walk is the
-- client's.
--
-- This is the only writer of the local Humanoid's WalkSpeed, JumpPower and JumpHeight, and of Workspace.Gravity.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local UpgradePickController = require(script.Parent.UpgradePickController)
local Steer = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Steer)
local bodyPull = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bodyPull)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkGame = Network.Server.Game
local ServerNetworkBosses = Network.Server.Bosses

-- Under this scale the body's vertical speed is too small to read its full-speed fall back from (contact noise
-- divided by almost nothing), so the last one read is kept until the clock runs again.
local READABLE_SCALE = 0.05
-- A body in a web patch walks at this share of its speed.
local WEB_SLOW = 0.45
-- How far under full speed the match is when the world is heard at its dullest (SoundsCore.SetDulled).
local SLOWEST_DULL = 0.75

local TimeController = {}

local humanoid: Humanoid? = nil
local root: BasePart? = nil
-- The body's own walk and jump at full speed, read as it spawns. The jump is its JumpPower or its JumpHeight, as it
-- uses: a JumpPower is a speed, so it scales with the clock, while a JumpHeight is kept by the scaled gravity alone.
local baseWalkSpeed = 0
local baseJump = 0
local isJumpPower = false
-- What was last written, so a body at rest writes nothing.
local writtenWalkScale = 1
local writtenJumpScale = 1
-- The scale the body was last stepped at, and its vertical speed at full speed.
local steppedScale = 1
local fullFallSpeed = 0
-- The game clock a web holds the body until (Bosses.Webbed).
local webbedUntil = 0

local function stepBody()
	local body, part = humanoid, root
	if not body or not part then return end
	local scale = TimeCore.TimeScale
	local isStill = TimeCore.GameClock < webbedUntil
	-- An ability running the body (a charge, a leap) sets its own pace over the walk's.
	local speed = UpgradesCore.WalkScale(
		UpgradePickController.GetStat(EUpgradesIds.Speed) + wornEquipment.StatOf("WalkSpeed")
	) * Steer.Pace * bodyPull.Walk

	local walkScale = if isStill
		then 0
		elseif spiderFx.IsInWeb(getCharacterFeet(part, body, 0) :: any) then scale * WEB_SLOW * speed
		else scale * speed
	if walkScale ~= writtenWalkScale then
		writtenWalkScale = walkScale
		body.WalkSpeed = baseWalkSpeed * walkScale
	end
	-- A lighter body (bodyPull) leaves the floor at the same speed: a JumpHeight has to say so, a JumpPower already does.
	local jumpScale = if isStill then 0 elseif isJumpPower then scale else 1 / bodyPull.Gravity
	if jumpScale ~= writtenJumpScale then
		writtenJumpScale = jumpScale
		if isJumpPower then
			body.JumpPower = baseJump * jumpScale
		else
			body.JumpHeight = baseJump * jumpScale
		end
	end

	if scale == 1 and steppedScale == 1 then return end
	local velocity = part.AssemblyLinearVelocity
	if steppedScale >= READABLE_SCALE then fullFallSpeed = velocity.Y / steppedScale end
	part.AssemblyLinearVelocity = Vector3.new(velocity.X, fullFallSpeed * scale, velocity.Z)
	steppedScale = scale
end

TimeController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	local body = character.Humanoid
	humanoid = body
	root = character.HumanoidRootPart
	baseWalkSpeed = body.WalkSpeed
	isJumpPower = body.UseJumpPower
	baseJump = if isJumpPower then body.JumpPower else body.JumpHeight
	writtenWalkScale = 1
	writtenJumpScale = 1
	steppedScale = 1
	fullFallSpeed = 0
	webbedUntil = 0
end :: TCharacterEvents.OnCharacterAdded

TimeController.OnSelfCharacterRemoving = function()
	humanoid = nil
	root = nil
end :: TCharacterEvents.OnCharacterRemoving

ServerNetworkGame.TimeScale.On(function(scale: number, seconds: number, enemyScale: number)
	TimeCore.SetEnemyTimeScale(enemyScale)
	TimeCore.TweenTimeScale(scale, seconds)
end)

-- Caught in the middle of a Spider Queen's web: held where it stands. The body is this client's, so the server only
-- says for how long.
ServerNetworkBosses.Webbed.On(function(seconds: number)
	webbedUntil = math.max(webbedUntil, TimeCore.GameClock + seconds)
end)

local function writeGravity()
	Workspace.Gravity = TimeCore.GRAVITY * TimeCore.TimeScale * TimeCore.TimeScale * bodyPull.Gravity
end

bodyPull.OnGravity:Connect(writeGravity)

TimeCore.OnTimeScaleChange:Connect(function(scale: number)
	writeGravity()
	-- The world heard dull while the match is slowed; not while it is stopped (an intro's own sounds play over a
	-- stopped match, and the cards muffle theirs).
	SoundsCore.SetDulled(if scale > 0.01 and scale < 1 then math.min((1 - scale) / SLOWEST_DULL, 1) else 0)
end)

TimeController.OnStart = function()
	-- Before the physics step, so the speeds written are the ones it moves the body by.
	RunService.PreSimulation:Connect(frameLabel("TimeController", stepBody))
end

return Ignis.Register(TimeController)
