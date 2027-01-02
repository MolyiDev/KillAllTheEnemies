-- What orders and achievements have paid and their player has not got yet (TProfile.Waiting). Finishing one keeps its
-- prizes here, their amounts as they are that day, in the write that marks it finished; opening its tab of ORDERS in
-- the lobby gets them (`Redeem`). Until then nobody has them: not the counter, the level, a leaderboard nor what can be
-- spent (the user, 2026-12-26). Taking one off the list and paying it are one write, so nothing that happens around it
-- (leaving, a crash, a second look) loses it or pays it twice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- A tab of ORDERS.
export type TTab = OrdersCore.TBoardKind | "Achievements"

local SOURCES: { [TTab]: string } = table.freeze({
	Daily = EEconomySources.Order,
	Weekly = EEconomySources.Order,
	Achievements = EEconomySources.Achievement,
})

local waitingPrizes = {}

-- One finished, as it is kept.
export type TKept = {
	Name: string,
	Prizes: { PrizesCore.TPrize },
	-- The board an order was on.
	Period: number?,
	-- By a console command.
	IsGiven: boolean?,
	-- The title an achievement gives.
	Title: string?,
}

-- Keeps `kept` for the next look at `tab`, inside the caller's write. An order left over from an earlier board and
-- finished again joins it, so whoever never looks keeps no more of them than there are orders.
function waitingPrizes.Keep(profile: TProfile.TProfile, tab: TTab, kept: TKept)
	local waiting = profile.Waiting or {}
	profile.Waiting = waiting
	local onTab = waiting[tab] or {}
	waiting[tab] = onTab
	local given = if kept.IsGiven then true else nil
	for _, entry in onTab do
		if entry.Name ~= kept.Name or entry.IsGiven ~= given then continue end
		entry.Prizes = PrizesCore.Merge({ entry.Prizes, kept.Prizes })
		entry.Period = kept.Period
		entry.Times = (entry.Times or 1) + 1
		return
	end

	table.insert(onTab, {
		Name = kept.Name,
		Prizes = PrizesCore.Merge({ kept.Prizes }),
		Period = kept.Period,
		IsGiven = given,
		Title = kept.Title,
	})
end

-- Marks every order on `board` (of `kind`) that is done as finished and keeps its prizes, inside the caller's write.
-- Returns them.
function waitingPrizes.KeepReady(
	profile: TProfile.TProfile,
	kind: OrdersCore.TBoardKind,
	board: TProfile.TOrderBoard,
	isGiven: boolean?
): { OrdersCore.TOrder }
	local finished = OrdersCore.TakeReady(board)
	for _, order in finished do
		waitingPrizes.Keep(profile, kind, {
			Name = order.Name,
			Prizes = order.Prizes,
			Period = board.Period,
			IsGiven = isGiven,
		})
	end

	return finished
end

-- What waits on `tab`.
function waitingPrizes.On(profile: TProfile.TProfile, tab: TTab): { TProfile.TWaitingPrize }
	local waiting = profile.Waiting
	return if waiting then waiting[tab] or {} else {}
end

-- Takes the ones `isTaken` says off `tab`, inside the caller's write, and returns their prizes.
function waitingPrizes.Take(
	profile: TProfile.TProfile,
	tab: TTab,
	isTaken: (entry: TProfile.TWaitingPrize) -> boolean
): { { PrizesCore.TPrize } }
	local taken, left = {}, {}
	for _, entry in waitingPrizes.On(profile, tab) do
		if isTaken(entry) then
			table.insert(taken, entry.Prizes :: any)
		else
			table.insert(left, entry)
		end
	end
	local waiting = profile.Waiting
	if not waiting or #taken == 0 then return taken end
	waiting[tab] = if #left > 0 then left else nil
	if next(waiting) == nil then profile.Waiting = nil end

	return taken
end

-- `player` looks at `tab`: what waits on it (those of the names in `told`, or all) is theirs, paid here and counted
-- now. Returns whether anything was, and whether a weapon was among it (the lobby's loadout is then to be told). The save
-- is only written, a copy of all of it each time, for what there is to take.
function waitingPrizes.Redeem(player: Player, tab: TTab, told: { [string]: boolean }?): (boolean, boolean)
	local isPaid, hasGun = false, false
	-- A write names one source, so a command's are paid apart.
	for _, isGiven in { false, true } do
		local function isTaken(entry: TProfile.TWaitingPrize): boolean
			return (entry.IsGiven == true) == isGiven and (told == nil or told[entry.Name] == true)
		end
		local saved = DatabaseService.Get(player)
		if not saved then break end
		local hasAny = false
		for _, entry in waitingPrizes.On(saved, tab) do
			if isTaken(entry) then hasAny = true end
		end
		if not hasAny then continue end

		local isWritten = DatabaseService.Update(player, function(profile)
			local paid = prizes.Grant(profile, PrizesCore.Merge(waitingPrizes.Take(profile, tab, isTaken)))
			if #paid.GunIds > 0 then hasGun = true end
			AnalyticsEventsService.SetSource(profile, if isGiven then EEconomySources.Console else SOURCES[tab])

			return true
		end)
		if isWritten then isPaid = true end
	end

	return isPaid, hasGun
end

return table.freeze(waitingPrizes)
