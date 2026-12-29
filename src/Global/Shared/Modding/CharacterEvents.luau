local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local WorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.WorldRef)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local Butler = require(ReplicatedStorage.Packages.Butler)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)

local CharacterEvents = {}

local onCharacterAdded =
	Ignis.RegisterLifecycle("OnCharacterAdded") :: Ignis.Lifecycle<TCharacter.TCharacter, jecs.Entity<any>>
local onCharacterRemoving =
	Ignis.RegisterLifecycle("OnCharacterRemoving") :: Ignis.Lifecycle<TCharacter.TCharacter, jecs.Entity<any>>
-- Client only: the same two, for the local player's own rig (input, camera, his locomotion clips).
local onSelfCharacterAdded =
	Ignis.RegisterLifecycle("OnSelfCharacterAdded") :: Ignis.Lifecycle<TCharacter.TCharacter, jecs.Entity<any>>
local onSelfCharacterRemoving =
	Ignis.RegisterLifecycle("OnSelfCharacterRemoving") :: Ignis.Lifecycle<TCharacter.TCharacter, jecs.Entity<any>>

local LocalPlayer = if RunService:IsClient() then Players.LocalPlayer else nil

local function CharacterAdded(player: Player, playerEntity: jecs.Entity<any>, character: TCharacter.TCharacter)
	-- Everything TCharacter promises, before anything is made of it: each may replicate late.
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart")
	local animator = humanoid:WaitForChild("Animator")
	character:WaitForChild("Head")
	-- Left, or stood up anew, while it loaded. A pair with a player's deleted entity fails halfway inside jecs and leaves
	-- the world a record of an archetype never made: every later look for anybody's character may fail on it.
	if not World:contains(playerEntity) or player.Character ~= character or WorldRef:Search(character) then return end

	local characterEntity = WorldRef:EntityRef(character)
	local characterButler = Butler.new()

	if humanoid.Health > 0 then
		World:add(characterEntity, Tags.Alive)
		characterButler:Once(humanoid.Died, function()
			World:remove(characterEntity, Tags.Alive)
		end)
	end

	jecs.bulk_insert(World, characterEntity, {
		Components.Model,
		Components.Butler,
		Components.Humanoid,
		Components.HumanoidRootPart,
		Components.Animator,
		Components.Cleanup,
		jecs.pair(jecs.ChildOf, playerEntity),
		Tags.Character,
	}, {
		character,
		characterButler,
		humanoid,
		root,
		animator,
		function()
			characterButler:Destroy()
		end,
	})

	onCharacterAdded:Fire(character, characterEntity)
	if LocalPlayer and character == LocalPlayer.Character then onSelfCharacterAdded:Fire(character, characterEntity) end
end

CharacterEvents.OnPlayerConnected = function(player: Player, playerEntity: jecs.Entity<any>)
	local playerButler = World:get(playerEntity, Components.Butler) :: Butler.Butler

	playerButler:Connect(player.CharacterAdded, function(character)
		CharacterAdded(player, playerEntity, (character :: any) :: TCharacter.TCharacter)
	end)

	playerButler:Connect(player.CharacterRemoving, function(character: Model)
		local characterEntity = getCharacterEntityFromPlayer(player)
		if not characterEntity then return end

		onCharacterRemoving:Fire(character :: any, characterEntity)
		if player == LocalPlayer then onSelfCharacterRemoving:Fire(character :: any, characterEntity) end

		WorldRef:Nuke(character, characterEntity)
	end)

	-- Last, for it yields: the player may leave in the meantime (their Butler gone), or stand up as another body.
	if player.Character then CharacterAdded(player, playerEntity, player.Character :: TCharacter.TCharacter) end
end :: TPlayerEvents.OnPlayerConnected

return Ignis.Register(CharacterEvents)
