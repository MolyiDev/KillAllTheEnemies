-- Counts what a run does that nothing else in the profile keeps (EFeats, TProfile.Feats), for the achievements: a sum
-- (Count) or a best (Reach). The counts gather in memory and are written every FLUSH_SECONDS, and once more as the
-- player leaves; AchievementsService judges them from the write. A run anybody used a console command in writes none.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local BotsService = require(script.Parent.BotsService)
local CharacterService = require(script.Parent.CharacterService)
local EnemiesService = require(script.Parent.EnemiesService)
local RoundService = require(script.Parent.RoundService)
local WeaponService = require(script.Parent.WeaponService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local FLUSH_SECONDS = 1
-- A squad of this many is a full one (PadsCore.MAX_PLAYERS is the lobby's).
local FULL_SQUAD = 4
-- The most one blow adds to a streak: what wipes the floor at once (a bought nuke, the Crusher) is no streak.
local STREAK_PER_BLOW = 20
-- Game seconds from the run's first wave to its first boss's death for a fast one (IN A HURRY's words say it). Skipping
-- all that can be, wave 20 cannot open before 165.
local FAST_BOSS_SECONDS = 360
-- The Decoy's dances and poses (decoyPose) that count, each once a doll.
local DANCES = table.freeze({ SixSeven = EFeats.DecoySixSeven, Gangnam = EFeats.DecoyGangnam, Dab = EFeats.DecoyDab })
local PISTOL = DataCore.Weapons.ById[EWeaponsIds.Glock19]

local FeatsService = {}

-- Per player, by feat: what to add, and the best reached, not written yet.
local sums: { [Player]: { [string]: number } } = {}
local bests: { [Player]: { [string]: number } } = {}
local nextFlushAt = 0
-- Per player: the monsters killed since a blow last landed on them, and the best of those already counted.
local streaks: { [Player]: number } = {}
local bestStreaks: { [Player]: number } = {}
-- Who is down, as against not in the run yet (a friend still loading in).
local downed: { [Player]: true } = {}
-- Who a blow has landed on this run, and while a boss was up since the last one fell.
local hitInRun: { [Player]: true } = {}
local hitByBoss: { [Player]: true } = {}
-- The waves each has cleared in a row since a blow last landed, -1 with one landed in the wave under way.
local cleanWaves: { [Player]: number } = {}
-- Who has held or killed with a weapon of their own that is no melee one since the run began.
local hasUsedGun: { [Player]: true } = {}
-- Whether anybody has gone down in the run.
local hasAnyFallen = false
-- Whether anybody has been in the run beside its first player: one who leaves again has helped all the same.
local wasShared = false
-- TimeCore.GameClock the run's first wave came at, and whether a boss has fallen in it.
local startedAt = 0
local hasBossFallen = false

-- Adds `amount` to `player`'s `feat`.
function FeatsService.Count(player: Player, feat: string, amount: number)
	if amount <= 0 or unsavedRun.IsOn then return end
	local counts = sums[player]
	if not counts then
		counts = {}
		sums[player] = counts
	end
	counts[feat] = (counts[feat] or 0) + amount
end

-- `player`'s best `feat` is at least `value`.
function FeatsService.Reach(player: Player, feat: string, value: number)
	if unsavedRun.IsOn then return end
	local counts = bests[player]
	if not counts then
		counts = {}
		bests[player] = counts
	end
	counts[feat] = math.max(counts[feat] or 0, value)
end

-- Kept when the profile is not open, so it goes in with the next flush.
local function flush(player: Player)
	local added, reached = sums[player], bests[player]
	if not added and not reached then return end
	-- Asked here, not as it is counted: the command that made it happen is marked only after it has.
	if not runCheats.IsRunTouched() then
		if not DatabaseService.Get(player) then return end
		DatabaseService.Update(player, function(profile)
			local feats = profile.Feats or {}
			local isMoved = false
			for feat, amount in added or {} do
				feats[feat] = (feats[feat] or 0) + amount
				isMoved = true
			end
			for feat, value in reached or {} do
				if value <= (feats[feat] or 0) then continue end
				feats[feat] = value
				isMoved = true
			end
			if not isMoved then return false end
			profile.Feats = feats

			return true
		end, { "Feats" })
	end

	sums[player] = nil
	bests[player] = nil
end

-- The only one of the squad still standing, nil while there is another (or nobody went down).
local function lastStanding(): Player?
	local standing: Player? = nil
	local isAnyDown = false
	for _, player in Players:GetPlayers() do
		if downed[player] then
			isAnyDown = true
		elseif CharacterService.IsAlive(player) then
			if standing then return nil end
			standing = player
		end
	end

	return if isAnyDown then standing else nil
end

-- The player of a run nobody else was ever in and nothing was bought for, nil in any other.
local function loner(): Player?
	if wasShared or PurchasesService.HasSoldForRun() then return nil end
	return Players:GetPlayers()[1]
end

local function isHardOrHarder(): boolean
	return RoundService.Difficulty ~= MapsCore.DIFFICULTIES[1]
end

-- Whether `player`'s own weapon now is a melee one (a loan of GOOBER's is not theirs).
local function isMeleeHeld(player: Player): boolean
	local gun = WeaponService.OwnGun(player)
	return gun ~= nil and gun.Kinds ~= nil and gun.Kinds[1] == "Melee"
end

-- Wave 100's boss beaten: this mission and difficulty of FINAL BOSS, for whoever was there from its first waves, standing or
-- down, in a run nothing was bought for with Robux.
local function countFinal(enemyData: TData.TEnemy, players: { Player })
	local missionName = RoundService.MissionName
	if enemyData.Id ~= MapsCore.LAST_BOSS or not missionName or PurchasesService.HasSoldForRun() then return end
	local feat = MissionsCore.FinalFeat(missionName, RoundService.Difficulty)
	for _, player in players do
		if not RoundService.IsLateJoiner(player) then FeatsService.Count(player, feat, 1) end
	end
end

-- A blow landed on `player`, standing or down by it.
local function noteHit(player: Player)
	streaks[player] = nil
	hitInRun[player] = true
	cleanWaves[player] = -1
	for _ in EnemyWorld:query(Tags.Boss):without(Tags.Ambush) do
		hitByBoss[player] = true
		break
	end
end

FeatsService.OnPlayerConnected = function(_: Player)
	if #Players:GetPlayers() > 1 then wasShared = true end
end :: TPlayerEvents.OnPlayerConnected

FeatsService.OnPlayerDisconnected = function(player: Player)
	flush(player)
	sums[player] = nil
	bests[player] = nil
	streaks[player] = nil
	bestStreaks[player] = nil
	downed[player] = nil
	hitInRun[player] = nil
	hitByBoss[player] = nil
	cleanWaves[player] = nil
	hasUsedGun[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextFlushAt or (next(sums) == nil and next(bests) == nil) then return end
	nextFlushAt = now + FLUSH_SECONDS
	for _, player in Players:GetPlayers() do
		flush(player)
	end
end)

EnemiesService.OnEnemyKilled:Connect(function(killer: Player?, count: number)
	if not killer then return end
	if WeaponService.IsLent(killer) then
		FeatsService.Count(killer, EFeats.LoanKills, count)
	elseif not hasUsedGun[killer] and not isMeleeHeld(killer) then
		hasUsedGun[killer] = true
	end
	local streak = (streaks[killer] or 0) + math.min(count, STREAK_PER_BLOW)
	streaks[killer] = streak
	if streak <= (bestStreaks[killer] or 0) then return end
	bestStreaks[killer] = streak
	FeatsService.Reach(killer, EFeats.Streak, streak)
end)

EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy)
	if not enemyData.IsBoss then return end
	local lone = loner()
	if lone and not hitByBoss[lone] then FeatsService.Count(lone, EFeats.CleanBosses, 1) end
	local players = Players:GetPlayers()
	if isHardOrHarder() then
		for _, player in players do
			if hitByBoss[player] or downed[player] or RoundService.IsLateJoiner(player) then continue end
			FeatsService.Count(player, EFeats.UnhitBosses, 1)
		end
	end
	table.clear(hitByBoss)
	countFinal(enemyData, players)

	local isFast = not hasBossFallen
		and TimeCore.GameClock - startedAt <= FAST_BOSS_SECONDS
		and isHardOrHarder()
		and not PurchasesService.HasSoldForRun()
	hasBossFallen = true
	if isFast then
		for _, player in players do
			if not RoundService.IsLateJoiner(player) then FeatsService.Count(player, EFeats.FastBosses, 1) end
		end
	end

	if #players < FULL_SQUAD then return end
	for _, player in players do
		FeatsService.Count(player, EFeats.SquadBosses, 1)
	end
end)

-- A new run starts from nothing.
RoundService.OnRoundStarted:Connect(function(round: number)
	if round > 1 then return end
	table.clear(streaks)
	table.clear(bestStreaks)
	table.clear(hitInRun)
	table.clear(hitByBoss)
	table.clear(cleanWaves)
	table.clear(hasUsedGun)
	hasAnyFallen = false
	-- A bot is company too.
	wasShared = #Players:GetPlayers() > 1 or BotsService.Count() > 0
	startedAt = TimeCore.GameClock
	hasBossFallen = false
end)

CharacterService.OnHurt:Connect(function(_, player: Player)
	noteHit(player)
end)

CharacterService.OnCharacterDied:Connect(function(_, player: Player?, source: any)
	if not player then return end
	noteHit(player)
	downed[player] = true
	hasAnyFallen = true
	local enemyData = if source and EnemyWorld:contains(source) then EnemyWorld:get(source, Components.Data) else nil
	if enemyData and enemyData.IsBoss then FeatsService.Count(player, EFeats.BossDowns, 1) end
end)

CharacterService.OnCharacterReady:Connect(function(_, player: Player)
	downed[player] = nil
end)

AbilityService.OnDecoyStood:Connect(function(player: Player, pose: string)
	-- A party bot's Decoy is nobody's feat: a stand-in (standIns) has no Parent.
	if not player.Parent then return end
	local feat = (DANCES :: { [string]: string })[pose]
	if feat then FeatsService.Count(player, feat, 1) end
end)

RoundService.OnRoundCleared:Connect(function(round: number)
	local last = lastStanding()
	if last then FeatsService.Count(last, EFeats.LastStands, 1) end

	local isHell = RoundService.Difficulty == "Hell"
	local lone = loner()
	if lone then
		FeatsService.Reach(lone, EFeats.WaveAlone, round)
		if WeaponService.FirstGun(lone) == PISTOL then FeatsService.Reach(lone, EFeats.WavePistol, round) end
		if not hitInRun[lone] then
			FeatsService.Reach(lone, EFeats.WaveUnhit, round)
			if isHell then FeatsService.Reach(lone, EFeats.WaveHellUnhit, round) end
		end
	end

	local players = Players:GetPlayers()
	local isTogether = #players >= FULL_SQUAD and not hasAnyFallen
	for _, player in players do
		if RoundService.IsLateJoiner(player) then continue end
		if isTogether then FeatsService.Reach(player, EFeats.WaveTogether, round) end
		if not isMeleeHeld(player) then hasUsedGun[player] = true end
		if not hasUsedGun[player] then FeatsService.Reach(player, EFeats.WaveMelee, round) end
		local clean = (cleanWaves[player] or 0) + 1
		cleanWaves[player] = clean
		if clean > 0 and isHardOrHarder() then FeatsService.Reach(player, EFeats.CleanWaves, clean) end
	end

	local isUnbought = not PurchasesService.HasSoldForRun()
	local feat = (EFeats :: { [string]: string })[`Wave{RoundService.Difficulty}`]
	if not feat then return end
	for _, player in players do
		-- As the records have it: a friend who came in part way did not clear the way here.
		if RoundService.IsLateJoiner(player) then continue end
		FeatsService.Reach(player, feat, round)
		if isHell and isUnbought then FeatsService.Reach(player, EFeats.WaveHellUnbought, round) end
	end
end)

return Ignis.Register(FeatsService)
