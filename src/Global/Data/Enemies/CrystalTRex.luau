local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)
local TRex = require(script.Parent.TRex)

-- The T-Rex remade out of the crystal that held Bravo (PlanMissions.md, "Mission 4's fight"): that mission's boss, met
-- before it in ambushes. His armor breaks off him piece by piece, each break a fall to shoot him in and then a quicker
-- him, and with the last one his heart is bare (Server/Utils/crystalRex, which makes his "Own" moves too). His bite, his
-- charge and his dive are the T-Rex's; no stamp, no spines and no guards. Every time below is read off his clips and
-- every reach off his poses with the armor on (Assets/models/Bosses/TRex/story/moves): the club crosses his front 21
-- studs out, the breath meets the floor 26 to 28 studs ahead.

-- He takes more of a run's damage than the wreck by his health, never by a blow worth a full bar (Balance.md section 8).
local kit = table.clone(TRex.Boss :: TData.TEnemyBoss)
kit.Title = "CRYSTAL T-REX"
kit.Subtitle = "THE TYRANT REBORN"
kit.Icon = EIcons.CrystalTRex
kit.EntranceScene = EStoryScenes.CrystalEntrance
kit.EndingScene = EStoryScenes.CrystalDeath
kit.Rebuild = nil
-- His body is held back by its armor and let go piece by piece (Armor.Speed, Rest): the health behind it moves him less.
kit.TempoStart = 1
kit.TempoEnd = 0.75
kit.TurnRate = 85
kit.BodyFront = 25
kit.WalkSpeed = 10.25
kit.WalkSteps = { 0, 0.8 }
kit.DeathDown = 2.07
kit.DeathLength = 4.4
kit.Armor = table.freeze({
	Lines = table.freeze({ 0.75, 0.5, 0.25 }),
	StaggerLength = 4.6,
	StaggerDown = 0.86,
	StaggerUp = 2.75,
	-- 10.25, 11.5, 12.8 and 21 studs a second: whoever runs away from the bare heart is caught up with, never outrun.
	Speed = table.freeze({ 1, 1.12, 1.25, 2.05 }),
	Rest = table.freeze({ 1.2, 1.05, 0.9, 0.6 }),
	HeavyWalkSpeed = 10.25,
	HeartWalkSpeed = 21,
	BurstOut = 0.55,
	BurstSlam = 1.7,
	BurstLength = 2.9,
	UnderAt = 2.42,
	UnderLength = 2.8,
})

local data: TData.TEnemy = table.clone(TRex)
data.Pieces = {
	Of = "Bone",
	Bricks = {
		Color3.fromRGB(233, 213, 170),
		Color3.fromRGB(64, 214, 86),
		Color3.fromRGB(198, 174, 132),
		Color3.fromRGB(140, 246, 130),
		Color3.fromRGB(64, 214, 86),
	},
	Hero = Color3.fromRGB(64, 214, 86),
}
data.Id = EEnemiesIds.CrystalTRex
data.VersionOf = EEnemiesIds.TRex
data.Name = "Crystal T-Rex"
data.Description = "The ancient king, remade in crystal. It swings its tail like a club and breathes crystals."
data.IndexTags = { "ARMORED", "CRYSTALS", "CHARGES" }
data.ModelName = "CrystalTRex"
data.IndexIcon = EIcons.EnemyCrystalTRex
data.IndexSilhouette = EIcons.EnemyCrystalTRexSilhouette
data.AnimationSet = "CrystalTRex"
-- Trunk and legs first (its AimShape), then chest and neck, head, and the tail in two, tall enough for both the club that
-- drags on the floor and the light tail held up once the heart is bare.
data.AimPieces = {
	{ Ahead = 3, Bottom = 0, Height = 19, Radius = 6.5 },
	{ Ahead = 11.5, Bottom = 3.5, Height = 14, Radius = 5 },
	{ Ahead = 19.5, Bottom = 0.5, Height = 16, Radius = 6 },
	{ Ahead = -7.5, Bottom = 2, Height = 11, Radius = 3.5 },
	{ Ahead = -15.5, Bottom = 0, Height = 14, Radius = 4 },
}
data.BaseMaxHealth = 7400
data.BaseMovementSpeed = 10.25
data.Attacks = {
	{
		Kind = "Slam",
		Shape = "Cone",
		Angle = 60,
		Radius = 27.5,
		Facing = "Front",
		Range = 25,
		Delay = 0.9,
		Length = 2,
		Cooldown = 2.5,
		DamageScale = 1,
		AnimationName = "Chomp",
	},
	-- Turns his back and whips the club round his front, then its crystals fan out past it. The cone here is where it is
	-- made (BossService's aimedYaw); what it warns of and lands is crystalRex's SWING.
	{
		Kind = "Own",
		Shape = "Cone",
		Angle = 120,
		Radius = 21.5,
		Facing = "Front",
		Range = 21.5,
		Delay = 1.58,
		Length = 3.8,
		Cooldown = 6,
		DamageScale = 1,
		Broken = { 0, 2 },
		AnimationName = "ClubSwing",
	},
	-- The club slammed down behind him bucks the crystals off his back: a circle each, where his target is running.
	{
		Kind = "Slam",
		Radius = 5,
		IsVolley = true,
		Flight = 1.1,
		SpineCount = { 9, 13 },
		Lead = 0.85,
		Range = 90,
		MinRange = 12,
		Delay = 1.1,
		Beats = { 1.44, 1.62 },
		Length = 3.5,
		Cooldown = 9,
		DamageScale = 0.6,
		Broken = { 0, 2 },
		AnimationName = "CrystalRain",
	},
	-- Poured from his right to his left over the whole of its cone, leaving crystals standing where it met the floor.
	{
		Kind = "Own",
		Shape = "Cone",
		Angle = 90,
		Radius = 30,
		Facing = "Front",
		Range = 29,
		Delay = 1.7,
		Length = 4.6,
		Cooldown = 10,
		DamageScale = 0.9,
		AnimationName = "CrystalBreath",
	},
	{
		Kind = "Charge",
		Radius = 70,
		Width = 13,
		Speed = 50,
		Range = 90,
		MinRange = 25,
		Delay = 1.2,
		Lead = 1,
		Cooldown = 8,
		DamageScale = 1,
		Broken = { 0, 1 },
		AnimationName = "ChargeWindup",
	},
	{
		Kind = "Charge",
		Radius = 70,
		Width = 13,
		Speed = 50,
		Range = 90,
		MinRange = 25,
		Delay = 1.2,
		Lead = 1,
		Chains = 1,
		Cooldown = 7,
		DamageScale = 1,
		Broken = { 2, 3 },
		AnimationName = "ChargeWindup",
	},
	{
		Kind = "Dive",
		Radius = 15,
		Range = 400,
		MinRange = 35,
		Delay = 1.2,
		Lead = 0.85,
		Cooldown = 12,
		DamageScale = 0.9,
		AnimationName = "DiveSink",
	},
	-- Four beats, then every crystal standing in the floor is hauled back into him through whoever is in its way, and
	-- thrown out again with his roar.
	{
		Kind = "Own",
		Range = 70,
		MinRange = 0,
		Delay = 0.8,
		Length = 6,
		Cooldown = 22,
		DamageScale = 0.8,
		Broken = { 3, 3 },
		AnimationName = "CrystalPull",
	},
}
data.Boss = table.freeze(kit)

return table.freeze(data)
