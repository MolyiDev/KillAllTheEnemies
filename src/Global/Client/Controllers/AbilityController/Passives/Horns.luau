-- The Horns passive as every client sees it: each time a holder shoulders bodies aside, a bar of light and a kick of
-- dust thrown from their side toward the body (minotaurFx's `Shoulder`), heard, and felt in the holder's own hands.
-- Small, since it happens all the time: no ring, nothing on the floor. And the Stampede: every body whose Movement look
-- is the Stampede (the server's word: EquipmentWearController.MovementOf) runs, stands and lands like a bull
-- (BodyPoseController.Stampede) on a heavy tread (FootstepsController.Tread), each hoof heard and seen as it lands, its
-- snorts steaming.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local bodyFit = require(script.Parent.Parent.Parent.Parent.Utils.bodyFit)
local frenzyFx = require(script.Parent.Parent.Parent.Parent.Utils.frenzyFx)
local minotaurFx = require(script.Parent.Parent.Parent.Parent.Utils.minotaurFx)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	SHOULDER = { Bar = NumberRange.new(1, 2), Sparks = NumberRange.new(2, 4), Puffs = NumberRange.new(1, 2) },
	-- Thrown from the holder's side at this height over the shoved body's feet, SHARE of the way out to it.
	HEIGHT = 2.6,
	SHARE = 0.55,
	BUZZ = 0.2,
	BUZZ_SECONDS = 0.06,
	-- Who stampedes is looked at this often (real seconds).
	LOOK_EVERY = 0.5,
	-- A snort: two jets of steam out of the nose (in the head's space, at an avatar's own size), down, ahead and apart.
	SNORT = { Steam = NumberRange.new(2, 3) },
	SNORT_SIZE = 0.35,
	NOSE = Vector3.new(0.16, -0.12, -0.66),
	NOSE_WAY = Vector3.new(0.35, -0.55, -1),
})

local Horns = {}

local lookedAt = -math.huge
-- The characters stampeding at the last look.
local stampeding: { [Model]: true } = {}
local seen: { [Model]: true } = {}

-- The stampede goes on every character whose movement it is, and off one whose movement it no longer is.
local function lookAtStampeders()
	table.clear(seen)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character or EquipmentWearController.MovementOf(player) ~= "Stampede" then continue end
		seen[character] = true
		if stampeding[character] then continue end
		stampeding[character] = true
		BodyPoseController.Stampede(character, true)
		FootstepsController.Tread(character, true)
	end
	for character in stampeding do
		if seen[character] then continue end
		stampeding[character] = nil
		BodyPoseController.Stampede(character, false)
		FootstepsController.Tread(character, false)
	end
end

local function snort(model: Model)
	local head = model:FindFirstChild("Head")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not head or not head:IsA("BasePart") or not root or not root:IsA("BasePart") then return end
	-- In first person it would blow across the view.
	if model == Local.Character and BodyPoseController.IsFirstPerson then return end
	local size = bodyFit.Of(root)
	for side = -1, 1, 2 do
		local mirror = Vector3.new(side, 1, 1)
		local way = head.CFrame:VectorToWorldSpace(Tune.NOSE_WAY * mirror)
		minotaurFx.Burst("Roar", Tune.SNORT, head.CFrame * (Tune.NOSE * mirror * size), way.Unit, Tune.SNORT_SIZE)
	end
end

BodyPoseController.StampedeCued:Connect(function(model: Model, cue: string, foot: string, strength: number)
	if cue == "Snort" then
		snort(model)
		FootstepsController.Snort(model, strength)
	elseif cue == "Paw" then
		FootstepsController.Paw(model, foot)
	else
		FootstepsController.Stomp(model, foot, strength)
		frenzyFx.Stepped(model, foot)
	end
end)

function Horns.Step()
	local now = os.clock()
	if now - lookedAt < Tune.LOOK_EVERY then return end
	lookedAt = now
	lookAtStampeders()
end

ServerNetworkAbilities.HornsShoved.On(function(casterId: number, at: Vector3, size: number)
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return end
	local out = Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z)
	if out.Magnitude < 0.1 then return end
	local from = Vector3.new(root.Position.X, at.Y + Tune.HEIGHT * size, root.Position.Z) + out * Tune.SHARE
	minotaurFx.Burst("Shoulder", Tune.SHOULDER, from, out.Unit, minotaurFx.Sized(size))
	Cues.Play("HornsShove", from)
	if casterId == Local.Id then GamepadController.Rumble(Tune.BUZZ, Tune.BUZZ_SECONDS) end
end)

return Horns :: Types.TPassive
