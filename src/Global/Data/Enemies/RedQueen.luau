local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)
local SpiderQueen = require(script.Parent.SpiderQueen)

-- What was inside the bone Queen all along: Guard the Drill's boss, in her own red body, with a fight of her own
-- (Server/Utils/redQueen), an entrance and an ending. Out of her shell she is light and always coming (PlanMissions.md, "The Queen's story"). At each quarter of her health she
-- throws her young out of the eggs on her back and swings through the arena on a thread while they hold her shield, until
-- it gives; and what her webs leave on the floor she hauls in, with whoever stands on it, under her blades. No stabs and
-- no egg sacs: those are the bone Queen's. Every time is read off her clips
-- (Assets/models/Bosses/Spider/story/fight/clips.json, and the bone Queen's own for the moves she keeps).

-- The bone Queen's attack played by clip `name`, with `changes` (false takes a field off it).
local function like(name: string, changes: { [string]: any }): TData.TEnemyAttack
	for _, attack in SpiderQueen.Attacks do
		if attack.AnimationName ~= name then continue end
		local own: any = table.clone(attack)
		for field, value in changes do
			own[field] = if value == false then nil else value
		end
		return own
	end
	error(`the Spider Queen has no {name}`)
end

local kit = table.clone(SpiderQueen.Boss :: TData.TEnemyBoss)
kit.Title = "RED QUEEN"
kit.Subtitle = "OUT OF HER SHELL"
kit.Icon = EIcons.RedQueen
kit.EntranceScene = EStoryScenes.RedEntrance
kit.EndingScene = EStoryScenes.RedEnding
-- Quicker than the bone Queen from the start, and quicker again with each quarter gone (Swings.Rest).
kit.TempoStart = 1.08
kit.TempoEnd = 0.76
kit.WindupTempoMin = 0.95
kit.TurnRate = 190
kit.LateWalkScale = 1.35
-- She darts straight at whoever she is after until she is right by them, then round them close.
local skitter = table.clone(kit.Skitter :: any)
skitter.Dart = 1.75
skitter.HoldSeconds = table.freeze({ 0.12, 0.3 })
skitter.Range = 20
skitter.Circle = 55
kit.Skitter = table.freeze(skitter)
-- Her webs lie long already (PatchSeconds).
kit.LatePatchScale = 1.4
-- What a gun hits of her on her thread, round Root as it swings: her body whichever way she leans.
kit.BroodAimPieces = { { Ahead = 0, Bottom = -2, Height = 15, Radius = 9 } }
kit.Swings = table.freeze({
	Bursts = table.freeze({
		table.freeze({ 0.75, 0.95, 1.15 }),
		table.freeze({ 0.75, 0.95, 1.15 }),
		table.freeze({ 0.75, 0.95, 1.15, 1.3 }),
	}),
	BurstLength = 1.9,
	BurstTempo = table.freeze({ 1, 0.92, 0.85 }),
	ThreadUp = table.freeze({ 1.3, 1.22, 1.14 }),
	ThreadLeaves = 0.577,
	Daze = 2.2,
	GetUp = 1.1,
	EggsGrow = 2.4,
	Rest = table.freeze({ 1, 0.88, 0.78, 0.7 }),
	Pull = 0.9,
	LetGo = 1.95,
})

local data: TData.TEnemy = table.clone(SpiderQueen)
data.Pieces = {
	Of = "Ember",
	Bricks = {
		Color3.fromRGB(190, 198, 216),
		Color3.fromRGB(233, 213, 170),
		Color3.fromRGB(233, 213, 170),
		Color3.fromRGB(233, 213, 170),
	},
	Hero = Color3.fromRGB(233, 213, 170),
}
data.Id = EEnemiesIds.RedQueen
data.VersionOf = EEnemiesIds.SpiderQueen
data.Name = "Red Queen"
data.Description = "What was inside the bone Queen all along. She swings on a thread and hauls you in by her webs."
data.IndexTags = { "SWINGS", "HAULS WEBS", "THROWS YOUNG" }
data.ModelName = "RedQueen"
data.IndexIcon = EIcons.EnemyRedQueen
data.IndexSilhouette = EIcons.EnemyRedQueenSilhouette
data.IdleName = "RedIdle"
data.BaseMaxHealth = 4600
data.BaseMovementSpeed = 15
data.Attacks = {
	like("ScytheCross", { Cooldown = 2 }),
	like("ScytheFlurry", { HealthBelow = 0.75, Cooldown = 3.5 }),
	like("WebStorm", { Cooldown = 22, DamageScale = 0.35 }),
	-- She lands and is off again, twice more with half her health gone.
	like("PounceCrouch", { HealthAbove = 0.5, Chains = 1, Cooldown = 7, DamageScale = 1 }),
	like("PounceCrouch", { HealthAbove = false, HealthBelow = 0.5, Chains = 2, Cooldown = 7, DamageScale = 1 }),
	-- Two or three globs a spit: where they are running, on the side they would cut to, and where they stand. The webs lie
	-- long enough for the Haul.
	like("WebVolley", { PatchSeconds = 7.5, DamageScale = 0.5, SpineCount = { 6, 7 }, HealthAbove = 0.75 }),
	like("WebVolley5", { PatchSeconds = 7.5, DamageScale = 0.5, SpineCount = { 8, 10 }, HealthBelow = 0.75 }),
	-- Every web in reach taken up on a thread and ripped off the floor with whoever still stands on it, dragged in before
	-- her, and both her blades brought down there. Its Strikes are the Scythe Cross's own, at the end of the same clip:
	-- shown from her second heave, so whoever she lets go of has had them under their feet for a while.
	{
		Kind = "Own",
		Shape = "Line",
		Width = 7,
		Range = 60,
		MinRange = 0,
		Delay = 1.3,
		Length = 3.8,
		Cooldown = 6,
		DamageScale = 1,
		AnimationName = "Haul",
		Strikes = {
			{ At = 2.75, From = Vector3.new(0.49, 0, 16.23), To = Vector3.new(10.31, 0, 10.77) },
			{ At = 2.75, From = Vector3.new(-0.49, 0, 16.23), To = Vector3.new(-10.31, 0, 10.77) },
		},
	},
	-- At each quarter of her health gone (BossesCore.RED_EGGS, TEnemyBoss.Swings): a lane is Width across.
	{
		Kind = "Own",
		Shape = "Line",
		Width = 16,
		Range = 400,
		Delay = 1.9,
		Cooldown = 0,
		DamageScale = 0.9,
		HealthLines = { 0.75, 0.5, 0.25 },
		Summons = EEnemiesIds.Spiderling,
		Raised = { Health = 1.4, Damage = 1, Gold = 1 },
		ShieldSeconds = 20,
		AnimationName = "EggBurst",
	},
}
data.Boss = table.freeze(kit)

return table.freeze(data)
