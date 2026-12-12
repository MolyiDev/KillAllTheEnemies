-- Ghost Candle: a blow that would down its holder is taken whole and leaves them at Share of their max health (or what
-- they had, if more), once a run for each copy; the bodies within Radius are thrown Push studs back on the next step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- How many saves each holder has spent this run, and where a save waits to throw the crowd back.
local spent: { [Player]: number } = {}
local throwAt: { [Player]: vector } = {}
local around: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)

local Candle: Types.TKind = {
	-- Last: it saves a life only from what the other guards left of the blow.
	GuardOrder = 3,

	Guard = function(
		player: Player,
		relic: TData.TRelic,
		copies: number,
		characterEntity: jecs.Entity<any>,
		amount: number
	): number
		local current = World:get(characterEntity, Components.CurrentHealth) or 0
		if current - amount > 0 then return amount end
		local saves = math.floor(RelicsCore.Number(relic, copies))
		if (spent[player] or 0) >= saves then return amount end

		spent[player] = (spent[player] or 0) + 1
		local max = World:get(characterEntity, Components.MaxHealth) or current
		local share = if relic.Numbers then relic.Numbers.Share or 0.5 else 0.5
		local wanted = max * share
		if wanted > current then CharacterService.Heal(characterEntity, wanted - current) end
		local root = World:get(characterEntity, Components.HumanoidRootPart)
		if root then
			local position = root.Position
			local at = vector.create(position.X, position.Y - 2, position.Z)
			throwAt[player] = at
			Shared.Tell(player, relic.Id, at, saves - spent[player], true)
		end

		return 0
	end,

	Step = function(player: Player, relic: TData.TRelic)
		local at = throwAt[player]
		if not at then return end
		throwAt[player] = nil
		local numbers = relic.Numbers
		Shared.Within(at, if numbers then numbers.Radius or 14 else 14, around)
		local push = if numbers then numbers.Push or 18 else 18
		for _, enemyEntity in around do
			local position = Shared.PositionOf(enemyEntity)
			if not position then continue end
			local away = position - at
			one[1] = enemyEntity
			EnemyMovementService.Push(
				one,
				if vector.magnitude(away) > 0.1 then Vector3.new(away.x, 0, away.z) else Vector3.xAxis,
				push
			)
		end
		table.clear(around)
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies == 0 then throwAt[player] = nil end
	end,

	Clear = function()
		table.clear(spent)
		table.clear(throwAt)
	end,
}

return Candle
