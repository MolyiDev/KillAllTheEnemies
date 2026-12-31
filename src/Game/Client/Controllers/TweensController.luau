-- The camera's field of view: the player's own (CameraController.BaseFov, the setting), a boost with the character's
-- speed, punches, and the push in while the aim is held and on each heavy shot (WeaponController's focus and ShotFov).
-- The match's writer of FieldOfView on the player's own camera; a scene or a held shot (CameraController) writes its
-- own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local Tune = table.freeze({
	-- Horizontal root speed (studs/s) at which the speed boost starts and where it is full. It starts above a walk, so
	-- walking leaves the view still.
	FOV_BOOST_FROM_SPEED = 20,
	FOV_BOOST_FULL_SPEED = 60,
	FOV_BOOST = 8,
	-- How fast the boost eases toward its target (per second).
	FOV_BOOST_RESPONSE = 6,
})

local TweensController = {}

local root: BasePart? = nil
local fovBoost = 0
-- The last FieldOfView written: standing still, the view does not change, and a write is a reflection call. nil while
-- another holds the camera, so it is written again once given back.
local fovWritten: number? = 0

-- Punch the FOV out by `degrees` and ease it back over `returnSeconds` (fovPunch).
function TweensController.PunchFov(degrees: number, returnSeconds: number)
	fovPunch.Punch(degrees, returnSeconds)
end

local function updateFov(dt: number)
	local boost = 0
	if root then
		local velocity = root.AssemblyLinearVelocity
		local speed = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
		local ramp = Tune.FOV_BOOST_FULL_SPEED - Tune.FOV_BOOST_FROM_SPEED
		boost = math.clamp((speed - Tune.FOV_BOOST_FROM_SPEED) / ramp, 0, 1) * Tune.FOV_BOOST
	end
	fovBoost += (boost - fovBoost) * math.clamp(dt * Tune.FOV_BOOST_RESPONSE, 0, 1)

	local fov = CameraController.BaseFov
		+ fovBoost
		+ fovPunch.Step(dt)
		- WeaponController.FocusFov()
		- WeaponController.ShotFov()
	local camera = Workspace.CurrentCamera
	-- A held shot writes its FOV only as it moves, so a punch written over it (the disco's every bar) stuck.
	if camera.CameraType ~= Enum.CameraType.Custom then
		fovWritten = nil
		return
	end
	if fov == fovWritten then return end
	fovWritten = fov
	camera.FieldOfView = fov
end

TweensController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	root = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

TweensController.OnSelfCharacterRemoving = function()
	root = nil
end :: TCharacterEvents.OnCharacterRemoving

TweensController.OnStart = function()
	RunService.PreSimulation:Connect(frameLabel("TweensController", function(dt: number)
		debug.profilebegin("TweensController")
		updateFov(dt)
		debug.profileend()
	end))
end

return Ignis.Register(TweensController)
