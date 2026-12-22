-- What every ability kind's client side does the same way: its sounds, under ReplicatedStorage.Sounds.Abilities (each
-- one clip or a bag of takes, silent until it is there; a loop is one Looped clip), the view's shake by distance, and the
-- caster's model.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)

local Cues = {}

Cues.SOUND_GROUP = "Abilities"
Cues.SHAKE_ROUGHNESS = 0.35
-- Cues a story plays in its own way for now, by name (the tutorial's Cannon scene lands the beam itself).
Cues.Hushed = {} :: { [string]: boolean }

function Cues.Play(name: string, position: Vector3)
	if Cues.Hushed[name] then return end
	SoundsCore.PlayWorldNamed(Cues.SOUND_GROUP, name, position)
end

function Cues.PlayOnPart(name: string, part: BasePart)
	SoundsCore.PlayNamedOnPart(Cues.SOUND_GROUP, name, part)
end

-- Heard the same wherever the view is: a cast from a place the view is not at (a story's throw from the pod's door,
-- its view behind the door).
function Cues.PlayFlat(name: string)
	SoundsCore.PlayFlatNamed(Cues.SOUND_GROUP, name)
end

-- A loop (Looped in the tree) played under `parent` until it is faded out or its parent goes; nil when the tree has
-- none yet.
function Cues.Loop(name: string, parent: Instance): Sound?
	local source = SoundsCore.FindNamed(Cues.SOUND_GROUP, name)
	if not source then return nil end

	local sound = source:Clone()
	sound.Parent = parent
	sound:Play()
	return sound
end

-- `sound` brought down to nothing over `seconds` (never cut: a loop that stops dead reads as a snap), then `holder`
-- (what it was put under for it, or the sound itself) destroyed.
function Cues.FadeOut(sound: Sound, seconds: number, holder: Instance?)
	local tween = TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = 0 })
	tween.Completed:Once(function()
		(holder or sound):Destroy()
	end)
	tween:Play()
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
