-- The emotes' rules, the same on both sides (EmotesService decides, EmotesController shows): who owns which, the wheel's
-- slots, and a pair's beats. PlanEmotes.md has the design.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local EmotesCore = {}

-- The wheel's slots, clockwise from the top: the odd ones (up, right, down, left) are everybody's. Of the diagonals,
-- the right ones are bought, each the same developer product (EProducts.EmoteSlot), and the left ones only levels give.
EmotesCore.SLOTS = 8
EmotesCore.FREE_SLOTS = 4
EmotesCore.SLOT_ROBUX = 49
-- The slots no Robux open, and the level whose reward does (LevelRewardsCore), first to last.
EmotesCore.REWARD_SLOTS = table.freeze({
	table.freeze({ Slot = 6, Level = 25 }),
	table.freeze({ Slot = 8, Level = 75 }),
})
-- What a layout holds in a slot not bought (0: open and empty). No emote has this Id.
EmotesCore.CLOSED = 255
-- Which empty slots a wheel held in a match goes without first: the bought ones, so what is left stands as everybody's.
local SHED_ORDER = table.freeze({ 8, 6, 4, 2, 7, 5, 3, 1 })
-- What a slot never set holds, by slot: everybody's alone. One got later is NEW in the locker and put on by hand, as every
-- look is.
EmotesCore.DEFAULT = table.freeze({ [5] = EEmotesIds.Wave })

-- How long a hand stays out for somebody to answer, and how far apart the two may stand then (studs).
EmotesCore.OFFER_SECONDS = 8
EmotesCore.REACH = 16
-- One others join (TEmote.Joins) with less than this left of it is not joined any more (seconds).
EmotesCore.JOIN_LEAST = 1.7
-- The two stand this far apart, chest to chest, as the hands meet: nearer than 3.3 reads as a hug whatever the arms do.
EmotesCore.APART = 3.7
-- With nobody to answer (EmotesService.DapAlone, EmotesController.ShowPair): how far off a player's own copy starts.
EmotesCore.COPY_FROM = EmotesCore.REACH * 0.7
-- The run at each other: its speed, and the least and most it takes, from the answer to the hands meeting (seconds).
EmotesCore.RUN_SPEED = 15
EmotesCore.MEET_LEAST = 0.95
EmotesCore.MEET_MOST = 1.45

-- One dap in this many is a super one, or a mega one. A pair rolls once a wave.
EmotesCore.SUPER_ODDS = 100
EmotesCore.MEGA_ODDS = 1000
-- What a pair's own clock runs at while the drawn frames are up (INK seconds of it), by luck: the match goes slow with it.
EmotesCore.INK = 0.1
EmotesCore.INK_SPEED = table.freeze({ [EDapLuck.Plain] = 1, [EDapLuck.Super] = 0.4, [EDapLuck.Mega] = 0.17 })
-- Its front over the floor (studs a second), and how long it rolls before it takes whoever is left.
EmotesCore.BLAST_SPEED = 95
EmotesCore.BLAST_SECONDS = 1
-- A super dap's part of a boss's whole health.
EmotesCore.BOSS_SHARE = 0.25

-- What each of a dap's hands leaves in the air, One's and Two's.
EmotesCore.COLOR_ONE = Color3.fromRGB(89, 191, 255)
EmotesCore.COLOR_TWO = Color3.fromRGB(255, 96, 164)

EmotesCore.ROCK, EmotesCore.PAPER, EmotesCore.SCISSORS = 1, 2, 3
-- A throw of rock, paper, scissors: three shakes and the hands shown, then again after a draw (seconds).
EmotesCore.THROW_SECONDS = 1.5
EmotesCore.MOST_THROWS = 3

function EmotesCore.Owns(profile: TProfile.TProfile, emote: TData.TEmote): boolean
	local save = profile.Emotes
	if save and save.Granted and save.Granted[emote.Name] then return true end
	local from = emote.From
	if from.Kind == "Everybody" then return true end
	if from.Kind == "Level" then return profile.Level >= (from.Level or 1) end
	-- Paid with it, so among those granted.
	if from.Kind == "Achievement" then return false end
	-- An achievement for the mission shows it among its prizes: theirs with the rest, not while they wait in ORDERS.
	local waiting = profile.Waiting
	for _, entry in if waiting then waiting.Achievements or {} else {} do
		for _, prize in entry.Prizes do
			if prize.Kind == "Emote" and prize.Name == emote.Name then return false end
		end
	end
	return MissionsCore.Has(profile, from.Mission :: string, "IsDone")
end

function EmotesCore.IsOpen(save: TProfile.TEmotesSave?, slot: number): boolean
	if slot < 1 or slot > EmotesCore.SLOTS then return false end
	if slot % 2 == 1 then return true end
	local bought = if save then save.Bought else nil
	return bought ~= nil and bought[tostring(slot)] == true
end

-- How many slots are open.
function EmotesCore.SlotsOf(save: TProfile.TEmotesSave?): number
	local count = 0
	for slot = 1, EmotesCore.SLOTS do
		if EmotesCore.IsOpen(save, slot) then
			count += 1
		end
	end

	return count
end

-- The level whose reward opens `slot`, nil for one that is everybody's or sold.
function EmotesCore.LevelOf(slot: number): number?
	for _, reward in EmotesCore.REWARD_SLOTS do
		if reward.Slot == slot then return reward.Level end
	end

	return nil
end

-- How many slots are left to buy.
function EmotesCore.LeftToBuy(save: TProfile.TEmotesSave?): number
	local left = 0
	for slot = 1, EmotesCore.SLOTS do
		if not EmotesCore.IsOpen(save, slot) and not EmotesCore.LevelOf(slot) then
			left += 1
		end
	end

	return left
end

local function mark(save: TProfile.TEmotesSave, slot: number)
	local bought = save.Bought or {}
	bought[tostring(slot)] = true
	save.Bought = bought
end

-- Opens the slots of the levels up to `level`, whose rewards were claimed before they gave one (2026-12-29), in place.
-- Whether any was closed.
function EmotesCore.SettleRewards(save: TProfile.TEmotesSave, level: number): boolean
	local hasChanged = false
	for _, reward in EmotesCore.REWARD_SLOTS do
		if reward.Level > level or EmotesCore.IsOpen(save, reward.Slot) then continue end
		mark(save, reward.Slot)
		hasChanged = true
	end

	return hasChanged
end

-- Opens the next of the levels' slots in `save`, in place. False with all of them open.
function EmotesCore.OpenReward(save: TProfile.TEmotesSave): boolean
	for _, reward in EmotesCore.REWARD_SLOTS do
		if EmotesCore.IsOpen(save, reward.Slot) then continue end
		mark(save, reward.Slot)
		return true
	end

	return false
end

-- Opens slot `asked` of `save`, in place, or the first closed one if that is no closed slot, of those sold. False with
-- all of them open.
function EmotesCore.Open(save: TProfile.TEmotesSave, asked: number?): boolean
	local slot = if asked
			and asked >= 1
			and asked <= EmotesCore.SLOTS
			and not EmotesCore.IsOpen(save, asked)
			and not EmotesCore.LevelOf(asked)
		then asked
		else nil
	if not slot then
		for index = 1, EmotesCore.SLOTS do
			if EmotesCore.IsOpen(save, index) or EmotesCore.LevelOf(index) then continue end
			slot = index
			break
		end
	end
	if not slot then return false end
	mark(save, slot)

	return true
end

-- Whether slots are sold at all: only with more emotes in the game than everybody's slots hold.
function EmotesCore.IsSelling(): boolean
	return #DataCore.Emotes.All > EmotesCore.FREE_SLOTS
end

local byName: { [string]: TData.TEmote } = {}
for _, emote in DataCore.Emotes.Every do
	byName[emote.Name] = emote
end

function EmotesCore.Named(name: string): TData.TEmote?
	return byName[name]
end

-- The emote's Id in each of the SLOTS: 0 for an empty one, CLOSED for one not bought. Never one the player has not got.
function EmotesCore.LayoutOf(profile: TProfile.TProfile): { number }
	local save = profile.Emotes
	local layout = table.create(EmotesCore.SLOTS, EmotesCore.CLOSED)
	local set = if save then save.Layout else nil
	local isPlaced: { [number]: boolean } = {}
	for slot = 1, EmotesCore.SLOTS do
		if not EmotesCore.IsOpen(save, slot) then continue end
		layout[slot] = 0
		local name = if set then set[tostring(slot)] else nil
		local emote = if name then byName[name] else nil
		if emote and emote.Enabled and EmotesCore.Owns(profile, emote) then
			layout[slot] = emote.Id
			isPlaced[emote.Id] = true
		end
	end
	for slot, id in EmotesCore.DEFAULT do
		if set and set[tostring(slot)] ~= nil then continue end
		local emote = DataCore.Emotes.ById[id]
		if emote and emote.Enabled and not isPlaced[id] then layout[slot] = id end
	end

	return layout
end

-- Empties each slot of `profile`'s wheel set to an emote the player has not got, in place: a save from when locked ones
-- stood on it (2026-12-26) still names them, and one of those would come up in its slot by itself once it is got. False
-- with none.
function EmotesCore.DropLocked(profile: TProfile.TProfile): boolean
	local set = if profile.Emotes then profile.Emotes.Layout else nil
	if not set then return false end
	local isChanged = false
	for slot, name in set do
		local emote = byName[name]
		if not emote or EmotesCore.Owns(profile, emote) then continue end
		set[slot] = ""
		isChanged = true
	end

	return isChanged
end

-- How many slots of `layout` are open, filled or not.
local function openIn(layout: { number }): number
	local count = 0
	for _, id in layout do
		if id ~= EmotesCore.CLOSED then
			count += 1
		end
	end

	return count
end

-- What the wheel held in a match shares its circle among, clockwise: the open slots of `layout` with an emote in them, and
-- empty ones only to make up FREE_SLOTS.
function EmotesCore.WheelOf(layout: { number }): { number }
	local spare = openIn(layout) - EmotesCore.FREE_SLOTS
	local isShed: { [number]: boolean } = {}
	for _, slot in SHED_ORDER do
		if spare <= 0 then break end
		if layout[slot] ~= 0 then continue end
		isShed[slot] = true
		spare -= 1
	end

	local shown = {}
	for slot, id in layout do
		if id ~= EmotesCore.CLOSED and not isShed[slot] then table.insert(shown, id) end
	end

	return shown
end

-- Puts emote `id` (0: nothing) in the open `slot` of `profile`'s wheel, in place. One already in another slot changes
-- places with what was here.
function EmotesCore.Place(profile: TProfile.TProfile, slot: number, id: number)
	local layout = EmotesCore.LayoutOf(profile)
	local was = table.find(layout, id)
	if id ~= 0 and was then layout[was] = layout[slot] end
	layout[slot] = id
	local set = {}
	for index, held in layout do
		if held == EmotesCore.CLOSED then continue end
		local emote = DataCore.Emotes.ById[held]
		set[tostring(index)] = if emote then emote.Name else ""
	end
	local save = profile.Emotes or {}
	save.Layout = set
	profile.Emotes = save
end

-- From the answer to the hands meeting, for two bodies `distance` studs apart.
function EmotesCore.MeetSeconds(distance: number): number
	local run = math.max(distance - EmotesCore.APART, 0) / EmotesCore.RUN_SPEED
	return math.clamp(run + 0.45, EmotesCore.MEET_LEAST, EmotesCore.MEET_MOST)
end

-- Where one who daps their own copy meets it: right ahead of `root`, which hardly moves.
function EmotesCore.CopyMiddle(root: BasePart): Vector3
	local ahead = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local way = if ahead.Magnitude > 0.1 then ahead.Unit else Vector3.zAxis
	return root.Position + way * EmotesCore.APART / 2
end

function EmotesCore.Roll(random: Random): number
	if random:NextInteger(1, EmotesCore.MEGA_ODDS) == 1 then return EDapLuck.Mega end
	return if random:NextInteger(1, EmotesCore.SUPER_ODDS) == 1 then EDapLuck.Super else EDapLuck.Plain
end

-- 1 if the first throw wins, 2 if the second, 0 for a draw.
function EmotesCore.WinnerOf(one: number, two: number): number
	if one == two then return 0 end
	return if (one - two) % 3 == 1 then 1 else 2
end

-- A whole game: both throws of each go, one after another, the last one never a draw.
function EmotesCore.Throws(random: Random): { number }
	local throws = {}
	for go = 1, EmotesCore.MOST_THROWS do
		local one, two = random:NextInteger(1, 3), random:NextInteger(1, 3)
		if go == EmotesCore.MOST_THROWS and one == two then two = (two - 1 + random:NextInteger(1, 2)) % 3 + 1 end
		table.insert(throws, one)
		table.insert(throws, two)
		if one ~= two then break end
	end

	return throws
end

-- How long a pair plays from the hands meeting on, on its own clock.
function EmotesCore.PairSeconds(emote: TData.TEmote, throws: { number }): number
	return emote.Seconds + math.max(#throws // 2, 1) * (if #throws > 0 then EmotesCore.THROW_SECONDS else 0)
end

return table.freeze(EmotesCore)
