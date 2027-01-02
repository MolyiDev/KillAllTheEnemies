local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.DragonClaw,
	Name = "Dragon Claw",
	Enabled = true,
	ModelName = "DragonClaw",
	Icon = EIcons.WeaponDragonClaw,
	Rarity = "Mythic",
	Tier = 4,
	-- Its worth in the tier's order: the Dragon bundle is the only way to get it (PlanAbilities.md, "Dragon").
	Price = 27000,
	Bundle = "Dragon",
	Kinds = { "Melee" },
	-- Every rake is one claw of three edges that flies on through everybody (a boss takes the three), every 6th an X of two and
	-- the giant's (MeleeRules/DragonClaw).
	Damage = 420,
	Spell = "Special",
	FireInterval = 0.5,
	Pellets = 1,
	SpreadDeg = 0,
	-- How far the aim assist and auto-fire look for a body: as the rule's (MeleeRules/DragonClaw, LOOK).
	Range = 27,
	Pierce = 0,
	Knockback = 2.5,
	HitRadius = 0.5,
	Length = 5.003,
	IsPixelArt = true,
	Hold = "Special",
	-- From over its outer side, the talons down: its spurs and its fire seen.
	PictureView = { YawDeg = -126, PitchDeg = 27 },
	Hands = { Right = Vector2.new(0.598, 0.396), Left = Vector2.new(0.598, 0.396) },
	Barrel = 0.396,
	HasCasing = false,
	-- A rake's own kick and what it hits jolt the view (MeleeController), not the shot.
	RecoilDeg = 0,
	Shake = 0,
}

return table.freeze(data)
