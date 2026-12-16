-- Counts what a run does that nothing else in the profile keeps (EFeats, TProfile.Feats), for the achievements: a sum
-- (Count) or a best (Reach). The counts gather in memory and are written every FLUSH_SECONDS, and once more as the
-- player leaves; AchievementsService judges them from the write. A run anybody used a console command in writes none.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local CharacterService = require(script.Parent.CharacterService)
local EnemiesService = require(script.Parent.EnemiesService)
local RoundService = require(script.Parent.RoundService)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local FLUSH_SECONDS = 1
-- A squad of this many is a full one (PadsCore.MAX_PLAYERS is the lobby's).
local FULL_SQUAD = 4
-- The most one blow adds to a streak: what wipes the floor at once (a bought nuke, the Crusher) is no streak.
local STREAK_PER_BLOW = 20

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

-- Adds `amount` to `player`'s `feat`.
function FeatsService.Count(player: Player, feat: string, amount: number)
	if amount <= 0 then return end
	local counts = sums[player]
	if not counts then
		counts = {}
		sums[player] = counts
	end
	counts[feat] = (counts[feat] or 0) + amount
end

-- `player`'s best `feat` is at least `value`.
function FeatsService.Reach(player: Player, feat: string, value: number)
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
		end)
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

FeatsService.OnPlayerDisconnected = function(player: Player)
	flush(player)
	sums[player] = nil
	bests[player] = nil
	streaks[player] = nil
	bestStreaks[player] = nil
	downed[player] = nil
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
	local streak = (streaks[killer] or 0) + math.min(count, STREAK_PER_BLOW)
	streaks[killer] = streak
	if streak <= (bestStreaks[killer] or 0) then return end
	bestStreaks[killer] = streak
	FeatsService.Reach(killer, EFeats.Streak, streak)
end)

EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy)
	local players = Players:GetPlayers()
	if not enemyData.IsBoss or #players < FULL_SQUAD then return end
	for _, player in players do
		FeatsService.Count(player, EFeats.SquadBosses, 1)
	end
end)

-- A new run's streak starts from nothing.
RoundService.OnRoundStarted:Connect(function(round: number)
	if round > 1 then return end
	table.clear(streaks)
	table.clear(bestStreaks)
end)

CharacterService.OnHurt:Connect(function(_, player: Player)
	streaks[player] = nil
end)

CharacterService.OnCharacterDied:Connect(function(_, player: Player?, source: any)
	if not player then return end
	streaks[player] = nil
	downed[player] = true
	local enemyData = if source and EnemyWorld:contains(source) then EnemyWorld:get(source, Components.Data) else nil
	if enemyData and enemyData.IsBoss then FeatsService.Count(player, EFeats.BossDowns, 1) end
end)

CharacterService.OnCharacterReady:Connect(function(_, player: Player)
	downed[player] = nil
end)

RoundService.OnRoundCleared:Connect(function(round: number)
	local last = lastStanding()
	if last then FeatsService.Count(last, EFeats.LastStands, 1) end

	local feat = (EFeats :: { [string]: string })[`Wave{RoundService.Difficulty}`]
	if not feat then return end
	for _, player in Players:GetPlayers() do
		-- As the records have it: a friend who came in part way did not clear the way here.
		if not RoundService.IsLateJoiner(player) then FeatsService.Reach(player, feat, round) end
	end
end)

return Ignis.Register(FeatsService)
