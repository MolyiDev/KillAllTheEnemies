-- What every ability kind's client side does the same way: its sounds, under ReplicatedStorage.Sounds.Abilities (each
-- one clip or a bag of takes, silent until it is there), the view's shake by distance, and the caster's model.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)

local Cues = {}

Cues.SOUND_GROUP = "Abilities"
Cues.SHAKE_ROUGHNESS = 0.35

function Cues.Play(name: string, position: Vector3)
	SoundsCore.PlayWorldNamed(Cues.SOUND_GROUP, name, position)
end

function Cues.PlayOnPart(name: string, part: BasePart)
	SoundsCore.PlayNamedOnPart(Cues.SOUND_GROUP, name, part)
end

-- Shakes the view by how near `position` is: in full within `near`, nothing past `reach`.
function Cues.ShakeBy(position: Vector3, magnitude: number, seconds: number, near: number, reach: number)
	local distance = (Workspace.CurrentCamera.CFrame.Position - position).Magnitude
	local share = 1 - math.clamp((distance - near) / (reach - near), 0, 1)
	if share <= 0 then return end
	CameraController.Shake(magnitude * share, Cues.SHAKE_ROUGHNESS, seconds)
end

-- The character model a wire id names, if this client has it.
function Cues.ModelOf(characterId: number): Model?
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	return if entity then World:get(entity, Components.Model) else nil
end

return Cues
