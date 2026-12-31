-- The free rewards, as both sides see them: a step for each way of supporting the game (like it, favorite it, turn on
-- its notifications, join its community), each paying Gems once, and the prize for doing them all, the only way to
-- the SCAR (TGun.IsFreeReward). Opened from the plaza's gift (its prompt, PROMPT) and from the gun's slab on the
-- weapons screen.
--
-- Roblox lets a server check the community and the notifications. The like is done the way other games do it: a first
-- press asks the player to leave, like the game on its page and come back, and the claim opens only in a later visit
-- than the ask (Roblox gives a game no way to ask for or check a like). Notifications not seen on wait for a later visit
-- the same way: an account Roblox shows no prompt to (under 13) must still reach the prize. The favorite is Roblox's own
-- prompt answering on the client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)

local FreeRewardsCore = {}

export type TStep = {
	-- The profile's key (TProfile.FreeRewards), never renamed once live.
	Key: string,
	Title: string,
	-- How it is done, in a few words under the title.
	How: string,
	-- What the button says before it is done.
	Go: string,
	Gems: number,
}

-- In the order they are drawn and numbered. A step's index is what FreeRewards.Claim carries. Balance.md section 14:
-- a step pays a code's worth, the prize is the SCAR.
FreeRewardsCore.STEPS = table.freeze({
	table.freeze({ Key = "Like", Title = "LIKE THE GAME", How = "TAP THE THUMB UP", Go = "LIKE", Gems = 100 }),
	table.freeze({ Key = "Favorite", Title = "FAVORITE IT", How = "TAP THE STAR", Go = "FAVORITE", Gems = 100 }),
	table.freeze({ Key = "Notify", Title = "NOTIFICATIONS", How = "TURN ON THE BELL", Go = "TURN ON", Gems = 100 }),
	table.freeze({ Key = "Group", Title = "JOIN THE GROUP", How = "JOIN OUR COMMUNITY", Go = "JOIN", Gems = 100 }),
} :: { TStep })
FreeRewardsCore.LIKE = 1
FreeRewardsCore.NOTIFY = 3
-- The steps whose claim can wait for a later visit, and the profile's key for each one asked for (TProfile.FreeRewards).
FreeRewardsCore.ASKED_KEYS = table.freeze({
	[FreeRewardsCore.LIKE] = "LikeAsked",
	[FreeRewardsCore.NOTIFY] = "NotifyAsked",
}) :: { [number]: string }

-- The prize for every step done: FreeRewards.Claim's index for it, its profile key, its gun and its Gems.
FreeRewardsCore.GRAND = #FreeRewardsCore.STEPS + 1
FreeRewardsCore.GRAND_KEY = "Grand"
FreeRewardsCore.GRAND_GUN = "SCAR"
FreeRewardsCore.GRAND_GEMS = 200

-- The community the Group step joins: the group that owns the game.
FreeRewardsCore.GROUP_ID = 34796361

-- The plaza's pad (Workspace.Lobby.Map.Extra.<PAD>), the gift over it (a Model the client turns and bobs) and its
-- prompt's name. Built and worded in the place; it opens a screen, so it is pressed, never held.
FreeRewardsCore.PAD = "FreeRewards"
FreeRewardsCore.GIFT = "Gift"
FreeRewardsCore.PROMPT = "FreeRewards"

-- How a claim went, as FreeRewards.Claimed carries it.
FreeRewardsCore.Status = table.freeze({
	Paid = 1,
	-- Claimed before: nothing paid.
	Already = 2,
	-- The Group step from a player not in the group.
	NotInGroup = 3,
	-- The prize before every step is done.
	NotReady = 4,
	Failed = 5,
	-- A first press on the like, or on notifications not seen on: asked for, its claim opens after a rejoin.
	Asked = 6,
	-- Pressed again in the visit it was asked for.
	Rejoin = 7,
})

-- FreeRewards.State's bits past the claims (the steps' and the prize's), by step: asked for, and asked in an earlier
-- visit than this one (its claim open).
FreeRewardsCore.ASKED_BITS = table.freeze({
	[FreeRewardsCore.LIKE] = FreeRewardsCore.GRAND + 1,
	[FreeRewardsCore.NOTIFY] = FreeRewardsCore.GRAND + 3,
}) :: { [number]: number }
FreeRewardsCore.READY_BITS = table.freeze({
	[FreeRewardsCore.LIKE] = FreeRewardsCore.GRAND + 2,
	[FreeRewardsCore.NOTIFY] = FreeRewardsCore.GRAND + 4,
}) :: { [number]: number }

-- The steps (and the prize) claimed, a bit a claim, and the asked steps' two bits each: FreeRewards.State's mask.
-- `fresh` holds the steps asked for in this visit.
function FreeRewardsCore.Mask(claimed: { [string]: boolean }?, fresh: { [number]: boolean }?): number
	if not claimed then return 0 end
	local mask = 0
	for index, step in FreeRewardsCore.STEPS do
		if claimed[step.Key] then mask = bit32.bor(mask, bit32.lshift(1, index - 1)) end
	end
	if claimed[FreeRewardsCore.GRAND_KEY] then mask = bit32.bor(mask, bit32.lshift(1, FreeRewardsCore.GRAND - 1)) end
	for index, key in FreeRewardsCore.ASKED_KEYS do
		if not claimed[key] then continue end
		mask = bit32.bor(mask, bit32.lshift(1, FreeRewardsCore.ASKED_BITS[index] - 1))
		if fresh and fresh[index] then continue end
		mask = bit32.bor(mask, bit32.lshift(1, FreeRewardsCore.READY_BITS[index] - 1))
	end
	return mask
end

-- Whether claim `index` (a step or the prize) is in `mask`.
function FreeRewardsCore.Has(mask: number, index: number): boolean
	return bit32.btest(mask, bit32.lshift(1, index - 1))
end

-- How many of the steps `mask` has done (the prize left out).
function FreeRewardsCore.Done(mask: number): number
	local count = 0
	for index in FreeRewardsCore.STEPS do
		if FreeRewardsCore.Has(mask, index) then
			count += 1
		end
	end
	return count
end

-- The Gems claim `index` pays.
function FreeRewardsCore.GemsOf(index: number): number
	if index == FreeRewardsCore.GRAND then return FreeRewardsCore.GRAND_GEMS end
	local step = FreeRewardsCore.STEPS[index]
	return if step then step.Gems else 0
end

-- What claim `index` pays: its Gems, and the prize's the gun as well, put in its slot as a gun bought is (one owned
-- already keeps its level and pays nothing more).
function FreeRewardsCore.PrizesOf(index: number): { PrizesCore.TPrize }
	local gems = PrizesCore.Gems(FreeRewardsCore.GemsOf(index))
	if index ~= FreeRewardsCore.GRAND then return { gems } end
	return { gems, PrizesCore.Gun(FreeRewardsCore.GRAND_GUN, 0, true) }
end

-- The key claim `index` is saved under, nil for no claim.
function FreeRewardsCore.KeyOf(index: number): string?
	if index == FreeRewardsCore.GRAND then return FreeRewardsCore.GRAND_KEY end
	local step = FreeRewardsCore.STEPS[index]
	return if step then step.Key else nil
end

local gun = LoadoutCore.ByName[FreeRewardsCore.GRAND_GUN]
if not gun then
	warn(`[FreeRewardsCore] the prize names no gun: {FreeRewardsCore.GRAND_GUN}`)
elseif not gun.IsFreeReward then
	warn(`[FreeRewardsCore] {FreeRewardsCore.GRAND_GUN} is sold elsewhere: set its IsFreeReward`)
end

return table.freeze(FreeRewardsCore)
