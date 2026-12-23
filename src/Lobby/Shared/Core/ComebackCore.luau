-- The gift for coming back (WELCOME BACK), the same rules on both sides: ComebackService decides, ComebackController
-- shows. A player away AWAY_DAYS or more is owed it, once in EVERY_DAYS at most, until it is taken. How long they were
-- away is told by the last UTC day they were seen in the lobby (TProfile.Comeback), never by the daily rewards' last
-- claim: somebody who plays every day and forgets to claim was not away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ComebackCore = {}

-- UTC days, as the daily rewards count them (DailyRewardsCore.Today).
ComebackCore.AWAY_DAYS = 3
ComebackCore.EVERY_DAYS = 14
ComebackCore.GIFT = table.freeze({ PrizesCore.Gems(500), PrizesCore.Spins(2), PrizesCore.Brews(1) })

-- The next weapon is shown once the gift takes its player at least this far to it; further off, it is their next level.
local CLOSE_SHARE = 0.5

-- Notes in `profile` that they are here on UTC day `today`, and whether that owes them the gift. Returns whether
-- anything changed; run inside a write, on its draft.
function ComebackCore.See(profile: TProfile.TProfile, today: number): boolean
	local comeback = profile.Comeback
	if comeback and comeback.LastSeen >= today then return false end

	local lastGift = if comeback then comeback.LastGift else nil
	local isDue = comeback ~= nil
		and today - comeback.LastSeen >= ComebackCore.AWAY_DAYS
		and (lastGift == nil or today - lastGift >= ComebackCore.EVERY_DAYS)
	local isOwed = isDue or (comeback ~= nil and comeback.IsOwed == true)
	profile.Comeback = { LastSeen = today, LastGift = lastGift, IsOwed = if isOwed then true else nil }
	return true
end

function ComebackCore.IsOwed(profile: TProfile.TProfile): boolean
	return profile.Comeback ~= nil and profile.Comeback.IsOwed == true
end

-- Marks the gift taken on `today`: the EVERY_DAYS count from here, not from the day it was owed. Whether it was owed.
function ComebackCore.Take(profile: TProfile.TProfile, today: number): boolean
	local comeback = profile.Comeback
	if not comeback or not comeback.IsOwed then return false end
	comeback.IsOwed = nil
	comeback.LastGift = today
	return true
end

-- What the gift pays, as prizes.Grant pays it: its spins and brews as Gems where paid random items are restricted.
function ComebackCore.PrizesOf(isRandomRestricted: boolean): { PrizesCore.TPrize }
	if not isRandomRestricted then return ComebackCore.GIFT end
	local gems = 0
	for _, prize in ComebackCore.GIFT do
		local amount = prize.Amount or 0
		gems += if PrizesCore.IsRandom(prize.Kind) then amount * ShopCore.RANDOM_ITEM_GEMS else amount
	end
	return { PrizesCore.Gems(gems) }
end

-- The cheapest weapon `profile` cannot pay for yet and nearly can once it holds `gift` Gems more, nil when none is
-- close.
function ComebackCore.NextGun(profile: TProfile.TProfile, gift: number): TData.TGun?
	local nearest: TData.TGun? = nil
	for _, guns in LoadoutCore.ByTier do
		for _, gun in guns do
			if gun.Price <= profile.Gems or not LoadoutCore.IsForGems(gun) then continue end
			if not SwitchesCore.IsOn("Weapons", gun.Name) then continue end
			if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then continue end
			if not nearest or gun.Price < nearest.Price then nearest = gun end
		end
	end

	if not nearest or profile.Gems + gift < nearest.Price * CLOSE_SHARE then return nil end
	return nearest
end

return table.freeze(ComebackCore)
