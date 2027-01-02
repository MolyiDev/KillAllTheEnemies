-- The Dragon bundle's two movements as every client sees them (the server's word on who has which:
-- EquipmentWearController.MovementOf): Dragon Ride, a young dragon under its rider (Utils/dragonRide), and Dragon Flight, the
-- body lying forward on its own dragon wings (Utils/dragonFlight). Their own steps are hushed and the dragon's, or the
-- wings', heard, each from its root on voices kept there. Both step aside for a broom lent for Midnight Ride, a body that is
-- down or not shown, and one held in a pose of its own (a pod's seat, the Dragon's change: BodyPoseController.Hold), and
-- are back once it is let go.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local dragonFlight = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonFlight)
local dragonRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonRide)
local rideFx = require(script.Parent.Parent.Parent.Parent.Utils.rideFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Types = require(script.Parent.Parent.Types)

local Tune = table.freeze({
	-- Who goes how is looked at this often (real seconds).
	LOOK_EVERY = 0.5,
	-- A cue is this share of its volume at its softest, and each is played this much faster or slower.
	SOFTEST = 0.55,
	PITCH = 0.04,
	-- Cues this far from the camera are not played.
	HEARD = 130,
})

type TMove = {
	-- Its sounds: Sounds.Cosmetics.<Group>.<cue>.
	Group: string,
	Wear: (Model) -> (),
	Unwear: (Model, boolean?) -> (),
}

local MOVES: { [string]: TMove } = table.freeze({
	DragonRide = { Group = "Cosmetics.DragonRide", Wear = dragonRide.Wear, Unwear = dragonRide.Unwear },
	DragonFlight = { Group = "Cosmetics.DragonFlight", Wear = dragonFlight.Wear, Unwear = dragonFlight.Unwear },
})

local DragonMoves = {}

local lookedAt = -math.huge
type TMoving = { Name: string, Humanoid: Humanoid }
local moving: { [Model]: TMoving } = {}
local seen: { [Model]: true } = {}
-- Each body's own voices, on its root: template take -> its voice.
local voices: { [BasePart]: { [Sound]: Sound } } = setmetatable({}, { __mode = "k" }) :: any

-- Up and drawn: not down, not hidden, not held in a clip's pose.
local function isUp(character: Model, humanoid: Humanoid): boolean
	if humanoid.Health <= 0 or not character.Parent or BodyPoseController.IsHeld(character) then return false end
	local torso = character:FindFirstChild("Torso")
	return torso ~= nil and torso:IsA("BasePart") and torso.Transparency < 0.99
end

local function look()
	table.clear(seen)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local name = EquipmentWearController.MovementOf(player)
		local move = if name then MOVES[name] else nil
		if not character or not name or not move then continue end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or not isUp(character, humanoid) or rideFx.IsRidden(character) then continue end
		local now = moving[character]
		if now and now.Name ~= name then MOVES[now.Name].Unwear(character, false) end
		seen[character] = true
		moving[character] = { Name = name, Humanoid = humanoid }
		move.Wear(character)
	end
	for character, now in moving do
		if seen[character] then continue end
		moving[character] = nil
		MOVES[now.Name].Unwear(character, false)
	end
end

function DragonMoves.Step()
	for character, now in moving do
		if now.Humanoid.Health > 0 then continue end
		moving[character] = nil
		MOVES[now.Name].Unwear(character, true)
	end
	local now = os.clock()
	if now - lookedAt >= Tune.LOOK_EVERY then
		lookedAt = now
		look()
	end
	dragonRide.Step(TimeCore.TimeScale)
	dragonFlight.Step(TimeCore.TimeScale)
end

local function seat(character: Model, isSeated: boolean)
	-- Another ride under them now has the seat.
	if not isSeated and (rideFx.IsRidden(character) or animalBox.IsRidden(character)) then return end
	BodyPoseController.Seat(character, isSeated)
	FootstepsController.Hush(character, isSeated)
end
dragonRide.OnSeat = seat
dragonFlight.OnSeat = seat

local function play(group: string, root: BasePart, name: string, strength: number)
	if (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > Tune.HEARD then return end
	local takes = SoundsCore.FindTakes(group, name)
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
	voice.Volume = take.Volume * (Tune.SOFTEST + (1 - Tune.SOFTEST) * math.clamp(strength, 0, 1))
	voice.PlaybackSpeed = take.PlaybackSpeed * (1 + (math.random() * 2 - 1) * Tune.PITCH)
	voice:Play()
end

dragonRide.OnCue = function(root: BasePart, name: string, strength: number)
	play(MOVES.DragonRide.Group, root, name, strength)
end
dragonFlight.OnCue = function(root: BasePart, name: string, strength: number)
	play(MOVES.DragonFlight.Group, root, name, strength)
end

BodyPoseController.AddSeat(dragonRide.SeatPose)
-- Let go of eased where the body is only on its way to being held: from lying to upright in a frame is a snap.
BodyPoseController.AddSeat(dragonFlight.SeatPose, true)

-- Looked at again on the next step, so a body sat in a pod is never on its dragon there.
BodyPoseController.HeldChanged:Connect(function()
	lookedAt = -math.huge
end)

return DragonMoves :: Types.TPassive
