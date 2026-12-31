-- The Toad Ride as every client sees it: every body whose Movement look is it (the server's word:
-- EquipmentWearController.MovementOf) rides the Mandrake's toad (Utils/toadRide), its own steps hushed and the toad's
-- heard, each from its rider's root on voices kept there. A rider on a broom (lent one for Midnight Ride) has no toad
-- under them meanwhile, and one that goes down loses it in a splash.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local rideFx = require(script.Parent.Parent.Parent.Parent.Utils.rideFx)
local toadRide = require(script.Parent.Parent.Parent.Parent.Utils.toadRide)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Types = require(script.Parent.Parent.Types)

local Tune = table.freeze({
	-- Who rides is looked at this often (real seconds).
	LOOK_EVERY = 0.5,
	-- Its sounds (Assets/sounds/Review/ToadRide): a hop's are this share of their volume at their softest, and each is
	-- played this much faster or slower.
	GROUP = "Footsteps.Toad",
	SOFTEST = 0.6,
	PITCH = 0.03,
	-- Cues this far from the camera are not played.
	HEARD = 150,
})

local ToadRide = {}

local lookedAt = -math.huge
local riding: { [Model]: Humanoid } = {}
local seen: { [Model]: true } = {}
-- Each rider's own voices, on their root: template take -> its voice.
local voices: { [BasePart]: { [Sound]: Sound } } = setmetatable({}, { __mode = "k" }) :: any

-- Up and drawn: not down, not hidden (a revived body is built from its pile before it shows), and not held in a clip's
-- pose (a lobby drop pod's seat: the toad waits for it out of the pod).
local function isUp(character: Model, humanoid: Humanoid): boolean
	if humanoid.Health <= 0 or not character.Parent or BodyPoseController.IsHeld(character) then return false end
	local torso = character:FindFirstChild("Torso")
	return torso ~= nil and torso:IsA("BasePart") and torso.Transparency < 0.99
end

local function lookAtRiders()
	table.clear(seen)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character or EquipmentWearController.MovementOf(player) ~= "ToadRide" then continue end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or not isUp(character, humanoid) or rideFx.IsRidden(character) then continue end
		seen[character] = true
		riding[character] = humanoid
		toadRide.Wear(character)
	end
	for character in riding do
		if seen[character] then continue end
		riding[character] = nil
		toadRide.Unwear(character)
	end
end

function ToadRide.Step()
	for character, humanoid in riding do
		if humanoid.Health > 0 then continue end
		riding[character] = nil
		toadRide.Unwear(character, true)
	end
	local now = os.clock()
	if now - lookedAt >= Tune.LOOK_EVERY then
		lookedAt = now
		lookAtRiders()
	end
	toadRide.Step(TimeCore.TimeScale)
end

toadRide.OnSeat = function(character: Model, isSeated: boolean)
	-- A broom or one of the Animal Box's rides under them now has the seat.
	if not isSeated and (rideFx.IsRidden(character) or animalBox.IsRidden(character)) then return end
	BodyPoseController.Seat(character, isSeated)
	FootstepsController.Hush(character, isSeated)
end

toadRide.OnCue = function(root: BasePart, name: string, strength: number)
	if (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > Tune.HEARD then return end
	local takes = SoundsCore.FindTakes(Tune.GROUP, name)
	if not takes then return end
	local take = SoundsCore.RollTake(takes)
	local own = voices[root]
	if not own then
		own = {}
		voices[root] = own
	end
	local voice = own[take]
	if not voice then
		voice = take:Clone()
		voice.Parent = root
		own[take] = voice
	end
	local isHop = name == "Land" or name == "Shove"
	voice.Volume = take.Volume * (if isHop then Tune.SOFTEST + (1 - Tune.SOFTEST) * math.min(strength, 1.1) else 1)
	voice.PlaybackSpeed = take.PlaybackSpeed * (1 + (math.random() * 2 - 1) * Tune.PITCH)
	voice:Play()
end

BodyPoseController.AddSeat(toadRide.SeatPose)

-- Looked at again on the next step, so a body sat in a pod never sits on its toad there.
BodyPoseController.HeldChanged:Connect(function()
	lookedAt = -math.huge
end)

return ToadRide :: Types.TPassive
