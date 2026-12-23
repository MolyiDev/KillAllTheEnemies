-- A weapon's blow on bodies: dealt as one figure (EnemiesService.DamageMultiple), then the marks of the weapon as its
-- holder holds it (TGun.Marks after PassivesCore.Shape) laid on what it left standing (DebuffsService.Mark), then its
-- holder's relics told (RelicsService.Hit). Every shot and spell deals through here; what its blow sets off (a bowl, a
-- strike, a puddle's tick) deals plain, so a debuff is never laid by a debuff, nor a relic set off by one. A Potion Flask's puddle lays its own potion's marks on its mark ticks
-- (Spells/Flask): the puddle is the potion, not a debuff.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local DebuffsService = require(script.Parent.Parent.DebuffsService)
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local RelicsService = require(script.Parent.Parent.RelicsService)
local squadShare = require(ServerScriptService.Server.Utils.squadShare)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local TData = require(ReplicatedStorage.Types.TData)

local Hit = {}

-- Returns how many it killed.
function Hit.Multiple(
	caster: jecs.Entity<any>,
	gun: TData.TGun,
	enemyEntities: { jecs.Entity<any> },
	damage: number,
	isCrit: boolean?
): number
	-- A shot in flight outlives its caster leaving.
	local player = if World:contains(caster) then getPlayerFromCharacterEntity(caster) else nil
	if player then squadShare.Fought(player) end
	-- A fire that travels is lit first, so a body the blow kills dies burning and passes it on.
	if gun.Marks then DebuffsService.Prime(caster, gun, enemyEntities, damage) end
	local killCount = EnemiesService.DamageMultiple(caster, enemyEntities, damage, isCrit)
	if gun.Marks then DebuffsService.Mark(caster, gun, enemyEntities, damage) end
	RelicsService.Hit(caster, gun, enemyEntities, damage)
	return killCount
end

return Hit
