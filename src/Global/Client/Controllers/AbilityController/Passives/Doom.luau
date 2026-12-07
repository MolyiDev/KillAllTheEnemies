-- The Doom passive as every client sees it (Utils/doomFx): the crystal skull over the body each Lich has marked,
-- flying on to the next when the mark moves and bursting when its body is killed, and the glide every Lich moves on
-- instead of walking, silent (their class is the server's word: EquipmentWearController.ClassOf). Its soul fire is the
-- Lich Aura, worn by whoever picks it in the Aura slot (EquipmentWearController), stepped here with the rest of doomFx.
-- The skulls of a Doomsday's line are doomFx's too, said by the Doomsday kind.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local doomFx = require(script.Parent.Parent.Parent.Parent.Utils.doomFx)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- Who glides is looked at this often (real seconds).
	GLIDE_EVERY = 0.5,
})

local Doom = {}

local glideAccumulator = 0
-- The characters gliding at the last look.
local worn: { [Model]: true } = {}
local seen: { [Model]: true } = {}

-- `character` glides as the class does, its steps hushed, or (false) walks again.
local function wear(character: Model, isOn: boolean)
	BodyPoseController.Glide(character, isOn)
	FootstepsController.Hush(character, isOn)
end

-- The look goes on every character whose class has this passive, and off one that no longer does.
local function lookAtGliders()
	table.clear(seen)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local class = DataCore.Classes.ById[EquipmentWearController.ClassOf(player)]
		local passive = if class then class.Passive else nil
		if not character or not passive or passive.Kind ~= "Doom" then continue end
		seen[character] = true
		if worn[character] then continue end
		worn[character] = true
		wear(character, true)
	end
	for character in worn do
		if seen[character] then continue end
		worn[character] = nil
		wear(character, false)
	end
end

function Doom.Step(_: number, dt: number)
	glideAccumulator += dt
	if glideAccumulator >= Tune.GLIDE_EVERY then
		glideAccumulator = 0
		lookAtGliders()
	end
	doomFx.Step(dt, TimeCore.TimeScale)
end

doomFx.BodyFrame = function(id: number): CFrame?
	return Bodies.GetCFrame(id)
end

doomFx.BodyShape = function(id: number): vector?
	return (Bodies.Shape(id))
end

BodyPoseController.GlideCued:Connect(doomFx.GlideCue)

doomFx.OnLanded = function(casterId: number, at: Vector3)
	Cues.Play("DoomLand", at)
	EquipmentWearController.CrownCue(Cues.ModelOf(casterId), "Mark", at)
end

doomFx.OnPopped = function(_: number, at: Vector3)
	Cues.Play("DoomPop", at)
end

ServerNetworkAbilities.DoomMoved.On(function(casterId: number, bodyId: number)
	doomFx.Mark(casterId, bodyId)
end)

Bodies.Killed:Connect(function(instanceId: number)
	doomFx.BodyGone(instanceId)
end)

return Doom :: Types.TPassive
