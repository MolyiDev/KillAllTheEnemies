-- The client's half of the character id handshake (GlobalServer CharacterIdsService): map each id the
-- server announces to the local entity for that player's rig, then answer CharacterReady so the server can
-- register it. The rig may replicate after the announcement, so the mapping waits for it. Roblox's Reset button is
-- ours too: nobody dies by it, the server stands the body again where it started (Characters.Restart), at most once a
-- cooldown (characterRestart). The button is never greyed out for it: SetCore("ResetButtonCallback", false) after a reset
-- leaves Roblox's menu counted open with nothing on the screen, and a host's open menu holds the match (PauseService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local characterRestart = require(ReplicatedStorage.GlobalShared.Utils.characterRestart)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ServerNetworkCharacters = Network.Server.Characters
local ClientNetworkCharacters = Network.Client.Characters

-- Matches the server's ACK_TIMEOUT: past it the server has stopped waiting, so this stops too.
local MAP_TIMEOUT_SECONDS = 5
-- The core scripts take a SetCore only once they have registered it, some time after the join: asked again this often.
local CORE_RETRY_SECONDS = 0.5

local CharacterController = {}

local LocalPlayer = Players.LocalPlayer
-- The local character's entity, looked up again only once it is gone: the lookup walks the players and builds a query,
-- and the damage numbers ask every frame.
local localEntity: jecs.Entity<any>? = nil
-- The local body, for Reset to tell whether the server would stand it again.
local selfRoot: BasePart? = nil
local selfHumanoid: Humanoid? = nil
-- What Roblox's Reset button fires, and when it may next stand the body again (os.clock).
local resetPressed = Instance.new("BindableEvent")
local restartReadyAt = 0

function CharacterController.GetLocalCharacterId(): number?
	local entity = localEntity
	if not entity or not World:contains(entity) then
		entity = getCharacterEntityFromPlayer(LocalPlayer)
		localEntity = entity
	end
	return if entity then World:get(entity, Components.InstanceId) else nil
end

-- Gives Roblox's Reset button to resetPressed once the core scripts take it.
local function takeResetButton()
	while not pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", resetPressed) do
		task.wait(CORE_RETRY_SECONDS)
	end
end

-- A press inside the cooldown, or on a body something holds (down, a pod's seat, the market's Queen), does nothing:
-- the server's refusal seen ahead. Only a press sent starts the cooldown.
local function restart()
	if os.clock() < restartReadyAt then return end
	local root, humanoid = selfRoot, selfHumanoid
	if not root or not humanoid or root.Anchored or humanoid.Health <= 0 then return end
	restartReadyAt = os.clock() + characterRestart.COOLDOWN_SECONDS
	ClientNetworkCharacters.Restart.Fire()
end

ServerNetworkCharacters.Added.On(function(player: Player, instanceId: number)
	local deadline = os.clock() + MAP_TIMEOUT_SECONDS
	local entity = getCharacterEntityFromPlayer(player)

	while not entity or World:get(entity, Components.Model) ~= player.Character do
		if os.clock() > deadline or not player.Parent then return end
		task.wait()
		entity = getCharacterEntityFromPlayer(player)
	end

	CharacterCore.AddCharacter(entity, instanceId)
	ClientNetworkCharacters.CharacterReady.Fire(instanceId)
end)

ServerNetworkCharacters.Removed.On(function(instanceId: number)
	CharacterCore.RemoveCharacter(instanceId)
end)

resetPressed.Event:Connect(restart)

CharacterController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
	selfHumanoid = character.Humanoid
end :: TCharacterEvents.OnCharacterAdded

CharacterController.OnSelfCharacterRemoving = function()
	selfRoot = nil
	selfHumanoid = nil
end :: TCharacterEvents.OnCharacterRemoving

CharacterController.OnStart = function()
	task.spawn(takeResetButton)
end

return Ignis.Register(CharacterController)
