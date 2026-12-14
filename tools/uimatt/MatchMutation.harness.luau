-- The server side of MatchMutation.story.luau: fires the real Mutation events at the times below (seconds since the
-- player joined), as MutationService does in a match. Each lands on the client 3 frames after its time (the loopback's
-- latency): where its sound goes on the film (the chip's punch in the sequence's trace.json marks each drop).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

-- The run starts: two potions drunk. Then the fight: a stream of Basic shards that stacks, a Heavy's, a blast's mixed
-- shards in one frame (they land a kind at a time), and the boss's. Each flies from where its body died, round the
-- world's origin where the camera looks.
local TIMELINE = {
	{ At = 0.5, Drunk = { { EPotionsIds.GoldenPulse, ERarities.Rare }, { EPotionsIds.IronHide, ERarities.Epic } } },
	{ At = 6.2, Shard = EEnemiesIds.Basic, Where = Vector3.new(-6, 0, 0) },
	{ At = 6.7, Shard = EEnemiesIds.Basic, Where = Vector3.new(4, 0, -4) },
	{ At = 7.0, Shard = EEnemiesIds.Basic, Where = Vector3.new(0, 0, 3) },
	{ At = 7.6, Shard = EEnemiesIds.Basic, Where = Vector3.new(-3, 0, -8) },
	{ At = 7.9, Shard = EEnemiesIds.Basic, Where = Vector3.new(7, 0, 2) },
	{ At = 8.8, Shard = EEnemiesIds.Heavy, Where = Vector3.new(-9, 0, -3) },
	{
		At = 10.0,
		Blast = {
			{ EEnemiesIds.Exploding, Vector3.new(-2, 0, -2) },
			{ EEnemiesIds.Fast, Vector3.new(1, 0, -1) },
			{ EEnemiesIds.Exploding, Vector3.new(3, 0, -3) },
			{ EEnemiesIds.Slammer, Vector3.new(-1, 0, 1) },
			{ EEnemiesIds.Exploding, Vector3.new(0, 0, -4) },
			{ EEnemiesIds.Fast, Vector3.new(2, 0, 1) },
		},
	},
	{ At = 13.2, Shard = EEnemiesIds.TRex, Where = Vector3.new(0, 4, -14) },
}

return {
	Server = function()
		local Mutation = require(ServerScriptService.GlobalServer.NetworkMeta).Server.Mutation
		local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
		local start = os.clock()

		for _, step in TIMELINE do
			local ahead = step.At - (os.clock() - start)
			if ahead > 0 then task.wait(ahead) end
			if step.Drunk then
				local recipeIds, rarities = table.create(#step.Drunk), table.create(#step.Drunk)
				for index, pair in step.Drunk do
					recipeIds[index] = pair[1]
					rarities[index] = pair[2]
				end
				Mutation.Drunk.Fire(player, recipeIds, rarities)
			elseif step.Blast then
				for _, pair in step.Blast do
					Mutation.EnergyDropped.Fire(player, pair[1], pair[2])
				end
			else
				Mutation.EnergyDropped.Fire(player, step.Shard, step.Where)
			end
			print(
				`[MatchMutation] fire {if step.Drunk then "Drunk" elseif step.Blast then "Blast" else "Shard"} {os.clock() - start}`
			)
		end
	end,
}
