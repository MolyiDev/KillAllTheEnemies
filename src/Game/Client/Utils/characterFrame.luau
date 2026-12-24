-- Where a character named by its network id is drawn, for what the creatures' silk holds: its root part (an R6 body's
-- torso middle), and whether it is this client's own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)

local characterFrame = {}

-- Its root part, nil while it has none here.
function characterFrame.RootOf(characterId: number): BasePart?
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
	return if root and root.Parent then root else nil
end

function characterFrame.IsSelf(characterId: number): boolean
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	return entity ~= nil and getPlayerFromCharacterEntity(entity) == Players.LocalPlayer
end

return characterFrame
