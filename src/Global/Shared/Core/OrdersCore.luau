-- The orders' rules, the same in every place (the Game place counts progress, the lobby shows the boards and pays the
-- claims): two boards, Daily (a UTC day) and Weekly (a UTC week from Monday), of one order from each group. A board is
-- dealt from the player's UserId and the period, so every server deals the same one; the profile keeps it by Name
-- (TProfile.Orders) and the wire carries Ids. Progress is capped at the goal, and a order pays its Prizes the moment it
-- reaches it, wherever that happens (Claimed: paid).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- What a order counts. Kills (by the player, of `Enemy` or of `Shard`'s type when it names one), Bosses (defeated with the player in the
-- match, of `Enemy` when it names one), Waves (cleared with the player in the match), BestWave (the highest wave
-- cleared in one run: a high mark, not a sum), Runs (runs started), Abilities and Ultimates (cast).
export type TMetric = "Kills" | "Bosses" | "Waves" | "BestWave" | "Runs" | "Abilities" | "Ultimates"
-- A board holds one order of each group, in GROUPS order. A group is also the card's colour on the screen.
export type TGroup = "Slay" | "Hunt" | "Survive" | "Boss" | "Skill"

export type TOrder = {
	-- On the wire (u8). Never reused.
	Id: number,
	-- The saved key. Never renamed.
	Name: string,
	Title: string,
	-- What to do, in sentence case ("Kill 40 fast monsters"), and a short tip under it.
	Description: string,
	Note: string,
	-- Its card's picture (EIcons).
	Picture: string,
	Metric: TMetric,
	Goal: number,
	-- What finishing it pays (PrizesCore): its Gems, and XP as the level plate counts it.
	Prizes: { PrizesCore.TPrize },
	Group: TGroup,
	-- Which bodies it counts: this one, or every one that drops this type of shard (TEnemy.Shard: what a monster does,
	-- whichever family it is of, so an order can be done on any map). Neither: all of them.
	Enemy: number?,
	Shard: number?,
}

export type TBoardKind = "Daily" | "Weekly"

local OrdersCore = {}

OrdersCore.DAY_SECONDS = 86400
OrdersCore.WEEK_DAYS = 7
-- UTC day 0 (1970-01-01) was a Thursday: three days on, a week from Monday starts.
local MONDAY_SHIFT = 3

OrdersCore.GROUPS = table.freeze({ "Slay", "Hunt", "Survive", "Boss", "Skill" } :: { TGroup })
OrdersCore.BOARD_SIZE = #OrdersCore.GROUPS
OrdersCore.BOARDS = table.freeze({ "Daily", "Weekly" } :: { TBoardKind })
-- The board on the wire (u8).
OrdersCore.BoardIndex = table.freeze({ Daily = 1, Weekly = 2 })

local Pools: { [TBoardKind]: { TOrder } } = {
	Daily = {
		{
			Id = 1,
			Name = "ZombieSlayer",
			Title = "MONSTER SLAYER",
			Description = "Kill 150 monsters",
			Note = "They come in hordes. Bring a big gun.",
			Picture = EIcons.EnemyBasic,
			Metric = "Kills",
			Goal = 150,
			Prizes = { PrizesCore.Gems(40), PrizesCore.Xp(10) },
			Group = "Slay",
		},
		{
			Id = 2,
			Name = "CrowdControl",
			Title = "CROWD CONTROL",
			Description = "Kill 400 monsters",
			Note = "Guns that pierce hit the whole line.",
			Picture = EIcons.MonsterHorde,
			Metric = "Kills",
			Goal = 400,
			Prizes = { PrizesCore.Gems(70), PrizesCore.Xp(20) },
			Group = "Slay",
		},
		{
			Id = 3,
			Name = "SpeedBump",
			Title = "SPEED BUMP",
			Description = "Kill 40 fast monsters",
			Note = "They go for whoever is alone.",
			Picture = EIcons.EnemyFast,
			Metric = "Kills",
			Goal = 40,
			Prizes = { PrizesCore.Gems(50), PrizesCore.Xp(15) },
			Group = "Hunt",
			Shard = EShardsIds.Fast,
		},
		{
			Id = 4,
			Name = "BigGame",
			Title = "BIG GAME",
			Description = "Kill 20 armored monsters",
			Note = "Find where they are soft, or when.",
			Picture = EIcons.EnemySarcophagusGuard,
			Metric = "Kills",
			Goal = 20,
			Prizes = { PrizesCore.Gems(50), PrizesCore.Xp(15) },
			Group = "Hunt",
			Shard = EShardsIds.Armored,
		},
		{
			Id = 5,
			Name = "BombSquad",
			Title = "BOMB SQUAD",
			Description = "Kill 25 exploding monsters",
			Note = "Break them before they reach you.",
			Picture = EIcons.EnemyExploding,
			Metric = "Kills",
			Goal = 25,
			Prizes = { PrizesCore.Gems(50), PrizesCore.Xp(15) },
			Group = "Hunt",
			Shard = EShardsIds.Explosive,
		},
		{
			Id = 6,
			Name = "Grounded",
			Title = "GROUNDED",
			Description = "Kill 10 heavy monsters",
			Note = "Step out of the ring when they strike.",
			Picture = EIcons.EnemySlammer,
			Metric = "Kills",
			Goal = 10,
			Prizes = { PrizesCore.Gems(50), PrizesCore.Xp(15) },
			Group = "Hunt",
			Shard = EShardsIds.Heavy,
		},
		{
			Id = 7,
			Name = "Survivor",
			Title = "SURVIVOR",
			Description = "Clear wave 10",
			Note = "Ten waves without a wipe. Buy upgrades early.",
			Picture = EIcons.WaveFlag,
			Metric = "BestWave",
			Goal = 10,
			Prizes = { PrizesCore.Gems(60), PrizesCore.Xp(15) },
			Group = "Survive",
		},
		{
			Id = 8,
			Name = "WaveRider",
			Title = "WAVE RIDER",
			Description = "Clear 20 waves",
			Note = "Every wave your team clears counts.",
			Picture = EIcons.WaveTally,
			Metric = "Waves",
			Goal = 20,
			Prizes = { PrizesCore.Gems(50), PrizesCore.Xp(15) },
			Group = "Survive",
		},
		{
			Id = 9,
			Name = "Regular",
			Title = "REGULAR",
			Description = "Play 3 matches",
			Note = "Any map, any team. Just play.",
			Picture = EIcons.PlayCrest,
			Metric = "Runs",
			Goal = 3,
			Prizes = { PrizesCore.Gems(40), PrizesCore.Xp(10) },
			Group = "Survive",
		},
		{
			Id = 10,
			Name = "ChampionsFall",
			Title = "CHAMPION'S FALL",
			Description = "Defeat the Skeleton T-Rex",
			Note = "Watch the floor when it roars.",
			Picture = EIcons.SkeletonTRex,
			Metric = "Bosses",
			Goal = 1,
			Prizes = { PrizesCore.Gems(100), PrizesCore.Xp(25) },
			Group = "Boss",
			Enemy = EEnemiesIds.TRex,
		},
		{
			Id = 11,
			Name = "FaceTheBoss",
			Title = "FACE THE BOSS",
			Description = "Clear wave 20",
			Note = "Keep your team alive to get this far.",
			Picture = EIcons.BossSigil,
			Metric = "BestWave",
			Goal = 20,
			Prizes = { PrizesCore.Gems(90), PrizesCore.Xp(25) },
			Group = "Boss",
		},
		{
			Id = 12,
			Name = "AbilityAce",
			Title = "ABILITY ACE",
			Description = "Use 20 abilities",
			Note = "Your class is a weapon too.",
			Picture = EIcons.AbilityCast,
			Metric = "Abilities",
			Goal = 20,
			Prizes = { PrizesCore.Gems(40), PrizesCore.Xp(10) },
			Group = "Skill",
		},
		{
			Id = 13,
			Name = "Unleashed",
			Title = "UNLEASHED",
			Description = "Fire your ultimate 2 times",
			Note = "Kills fill your ultimate. Spend it.",
			Picture = EIcons.UltimateBurst,
			Metric = "Ultimates",
			Goal = 2,
			Prizes = { PrizesCore.Gems(50), PrizesCore.Xp(15) },
			Group = "Skill",
		},
	},
	Weekly = {
		{
			Id = 101,
			Name = "Exterminator",
			Title = "EXTERMINATOR",
			Description = "Kill 3,000 monsters",
			Note = "A week of monsters. Every kill counts.",
			Picture = EIcons.ZombieTarget,
			Metric = "Kills",
			Goal = 3000,
			Prizes = { PrizesCore.Gems(300), PrizesCore.Xp(30) },
			Group = "Slay",
		},
		{
			Id = 102,
			Name = "HordeBreaker",
			Title = "HORDE BREAKER",
			Description = "Kill 6,000 monsters",
			Note = "Pierce and splash clear crowds fastest.",
			Picture = EIcons.HordeBlast,
			Metric = "Kills",
			Goal = 6000,
			Prizes = { PrizesCore.Gems(500), PrizesCore.Xp(50) },
			Group = "Slay",
		},
		{
			Id = 103,
			Name = "RoadBlock",
			Title = "ROAD BLOCK",
			Description = "Kill 400 fast monsters",
			Note = "Hold a corner and let them come to you.",
			Picture = EIcons.RoadBlock,
			Metric = "Kills",
			Goal = 400,
			Prizes = { PrizesCore.Gems(300), PrizesCore.Xp(30) },
			Group = "Hunt",
			Shard = EShardsIds.Fast,
		},
		{
			Id = 104,
			Name = "TitanTamer",
			Title = "TITAN TAMER",
			Description = "Kill 200 armored monsters",
			Note = "Find where they are soft and hit them hard.",
			Picture = EIcons.ChainedBrute,
			Metric = "Kills",
			Goal = 200,
			Prizes = { PrizesCore.Gems(350), PrizesCore.Xp(35) },
			Group = "Hunt",
			Shard = EShardsIds.Armored,
		},
		{
			Id = 105,
			Name = "Demolition",
			Title = "DEMOLITION",
			Description = "Kill 250 exploding monsters",
			Note = "Pop them from far away.",
			Picture = EIcons.ZombieBlast,
			Metric = "Kills",
			Goal = 250,
			Prizes = { PrizesCore.Gems(300), PrizesCore.Xp(30) },
			Group = "Hunt",
			Shard = EShardsIds.Explosive,
		},
		{
			Id = 106,
			Name = "Aftershock",
			Title = "AFTERSHOCK",
			Description = "Kill 100 heavy monsters",
			Note = "Watch the floor and hit them back.",
			Picture = EIcons.SlamFist,
			Metric = "Kills",
			Goal = 100,
			Prizes = { PrizesCore.Gems(350), PrizesCore.Xp(35) },
			Group = "Hunt",
			Shard = EShardsIds.Heavy,
		},
		{
			Id = 107,
			Name = "Marathon",
			Title = "MARATHON",
			Description = "Play 15 matches",
			Note = "Fifteen matches over the week.",
			Picture = EIcons.MarathonCrest,
			Metric = "Runs",
			Goal = 15,
			Prizes = { PrizesCore.Gems(300), PrizesCore.Xp(30) },
			Group = "Survive",
		},
		{
			Id = 108,
			Name = "WaveBreaker",
			Title = "WAVE BREAKER",
			Description = "Clear 150 waves",
			Note = "Every wave your team clears counts.",
			Picture = EIcons.WaveSlash,
			Metric = "Waves",
			Goal = 150,
			Prizes = { PrizesCore.Gems(400), PrizesCore.Xp(40) },
			Group = "Survive",
		},
		{
			Id = 109,
			Name = "IronWill",
			Title = "IRON WILL",
			Description = "Clear wave 25",
			Note = "Upgrade your armor to last this long.",
			Picture = EIcons.Trophy,
			Metric = "BestWave",
			Goal = 25,
			Prizes = { PrizesCore.Gems(400), PrizesCore.Xp(40) },
			Group = "Survive",
		},
		{
			Id = 110,
			Name = "BossHunter",
			Title = "BOSS HUNTER",
			Description = "Defeat the Skeleton T-Rex 3 times",
			Note = "Three wins over the T-Rex this week.",
			Picture = EIcons.SkeletonTRex,
			Metric = "Bosses",
			Goal = 3,
			Prizes = { PrizesCore.Gems(600), PrizesCore.Xp(60) },
			Group = "Boss",
			Enemy = EEnemiesIds.TRex,
		},
		{
			Id = 111,
			Name = "DoubleTrouble",
			Title = "DOUBLE TROUBLE",
			Description = "Clear wave 40",
			Note = "Two bosses stand in the way.",
			Picture = EIcons.Crown,
			Metric = "BestWave",
			Goal = 40,
			Prizes = { PrizesCore.Gems(600), PrizesCore.Xp(60) },
			Group = "Boss",
		},
		{
			Id = 112,
			Name = "PowerUser",
			Title = "POWER USER",
			Description = "Use 150 abilities",
			Note = "Cast as soon as they are ready.",
			Picture = EIcons.TripleBolt,
			Metric = "Abilities",
			Goal = 150,
			Prizes = { PrizesCore.Gems(300), PrizesCore.Xp(30) },
			Group = "Skill",
		},
		{
			Id = 113,
			Name = "Overcharged",
			Title = "OVERCHARGED",
			Description = "Fire your ultimate 15 times",
			Note = "Kills fill your ultimate. Spend it.",
			Picture = EIcons.PrismCore,
			Metric = "Ultimates",
			Goal = 15,
			Prizes = { PrizesCore.Gems(350), PrizesCore.Xp(35) },
			Group = "Skill",
		},
	},
}

OrdersCore.ById = {} :: { [number]: TOrder }
OrdersCore.ByName = {} :: { [string]: TOrder }
-- Each board's orders of each group, in pool order: the deal picks from these.
local byGroup: { [TBoardKind]: { [TGroup]: { TOrder } } } = {}

-- Whether it can be done today: one asking for a boss that no mission's map has is kept but never dealt, and comes back
-- by itself once a map has it.
local function canBeDealt(order: TOrder): boolean
	local enemy = if order.Enemy then DataCore.Enemies.ById[order.Enemy] else nil
	return not enemy or not enemy.IsBoss or IndexCore.IsBossPlayed(enemy.Id)
end

for kind, pool in Pools do
	local groups = {}
	for _, group in OrdersCore.GROUPS do
		groups[group] = {}
	end
	for _, order in pool do
		table.freeze(order)
		if OrdersCore.ById[order.Id] or OrdersCore.ByName[order.Name] then
			warn(`[OrdersCore] {order.Name} reuses an Id or a Name`)
		end
		OrdersCore.ById[order.Id] = order
		OrdersCore.ByName[order.Name] = order
		if canBeDealt(order) then table.insert(groups[order.Group], order) end
	end
	for _, group in OrdersCore.GROUPS do
		if #groups[group] == 0 then warn(`[OrdersCore] the {kind} board has no {group} order`) end
	end
	byGroup[kind] = groups
end
table.freeze(OrdersCore.ById)
table.freeze(OrdersCore.ByName)

-- The period a board of `kind` is in at `time` (os.time()): the UTC day, or the UTC week from Monday.
function OrdersCore.Period(kind: TBoardKind, time: number): number
	local day = time // OrdersCore.DAY_SECONDS
	if kind == "Daily" then return day end
	return (day + MONDAY_SHIFT) // OrdersCore.WEEK_DAYS
end

-- Seconds from `time` until a board of `kind` is dealt again.
function OrdersCore.SecondsLeft(kind: TBoardKind, time: number): number
	local period = OrdersCore.Period(kind, time)
	local ends = if kind == "Daily"
		then (period + 1) * OrdersCore.DAY_SECONDS
		else ((period + 1) * OrdersCore.WEEK_DAYS - MONDAY_SHIFT) * OrdersCore.DAY_SECONDS
	return ends - time
end

-- Park-Miller: deterministic in every place, and its products stay inside a double's exact integers.
local MODULUS = 2147483647
local function nextSeed(seed: number): number
	return seed * 48271 % MODULUS
end

-- A fresh board of `kind` for `userId` in `period`: the same in every place and on every server.
function OrdersCore.Deal(kind: TBoardKind, userId: number, period: number): TProfile.TOrderBoard
	local seed = ((math.abs(userId) % 1000003) * 7919 + period * 104729 + OrdersCore.BoardIndex[kind] * 13) % MODULUS
	if seed == 0 then seed = 1 end
	-- A few turns first, so neighbouring days do not start from neighbouring seeds.
	for _ = 1, 4 do
		seed = nextSeed(seed)
	end

	local names = table.create(OrdersCore.BOARD_SIZE)
	local progress = table.create(OrdersCore.BOARD_SIZE)
	local claimed = table.create(OrdersCore.BOARD_SIZE)
	for index, group in OrdersCore.GROUPS do
		seed = nextSeed(seed)
		local choices = byGroup[kind][group]
		names[index] = choices[seed % #choices + 1].Name
		progress[index] = 0
		claimed[index] = false
	end

	return { Period = period, Names = names, Progress = progress, Claimed = claimed }
end

-- The board of `kind` as it stands at `time`: the saved one if it is this period's, else a fresh deal (not saved).
function OrdersCore.Current(
	orders: { Daily: TProfile.TOrderBoard?, Weekly: TProfile.TOrderBoard? },
	kind: TBoardKind,
	userId: number,
	time: number
): TProfile.TOrderBoard
	local period = OrdersCore.Period(kind, time)
	local board = orders[kind]
	if board and board.Period == period then return board end
	return OrdersCore.Deal(kind, userId, period)
end

-- The Gems `order` pays.
function OrdersCore.GemsOf(order: TOrder): number
	return PrizesCore.AmountOf(order.Prizes, "Gems")
end

-- Whether a order counts this event (`enemyId` 0 for an event about no body).
function OrdersCore.Counts(order: TOrder, metric: TMetric, enemyId: number): boolean
	if order.Metric ~= metric then return false end
	if order.Shard then
		local enemy = DataCore.Enemies.ById[enemyId]
		return enemy ~= nil and enemy.Shard ~= nil and enemy.Shard.Type == order.Shard
	end
	return order.Enemy == nil or order.Enemy == DataCore.KindOf(enemyId)
end

-- Adds `amount` of `metric` to every order on `board` it counts for (a BestWave raises its mark to `amount`), in place.
-- Returns whether anything moved.
function OrdersCore.Apply(board: TProfile.TOrderBoard, metric: TMetric, enemyId: number, amount: number): boolean
	local hasMoved = false
	for index, name in board.Names do
		local order = OrdersCore.ByName[name]
		if not order or board.Claimed[index] or not OrdersCore.Counts(order, metric, enemyId) then continue end
		local before = board.Progress[index] or 0
		local after = if metric == "BestWave" then math.max(before, amount) else before + amount
		after = math.min(after, order.Goal)
		if after == before then continue end
		board.Progress[index] = after
		hasMoved = true
	end

	return hasMoved
end

-- Whether the order in `slot` is done and not paid yet.
function OrdersCore.IsReady(board: TProfile.TOrderBoard, slot: number): boolean
	local order = OrdersCore.ByName[board.Names[slot]]
	if not order or board.Claimed[slot] then return false end
	return (board.Progress[slot] or 0) >= order.Goal
end

-- Marks every order on `board` that is done and not paid yet as paid, in place, and returns them: the caller pays
-- their Prizes in the same write.
function OrdersCore.TakeReady(board: TProfile.TOrderBoard): { TOrder }
	local taken = {}
	local count = 0
	for slot, name in board.Names do
		if not OrdersCore.IsReady(board, slot) then continue end
		board.Claimed[slot] = true
		count += 1
		taken[count] = OrdersCore.ByName[name]
	end

	return taken
end

return table.freeze(OrdersCore)
