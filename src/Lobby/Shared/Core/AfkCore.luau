-- The AFK world, as both sides see it: a place of its own (EPlaceIds.Afk) that runs the lobby's code on a map made from
-- the lobby's (Maps.md section 10), where every player earns Gems and XP each interval just for being there. The plaza's AFK keeper (an
-- avatar on a disc under Workspace.Lobby.Map.Extra.AFKWorld, its prompt named PROMPT) takes a player there from the
-- lobby and back. Roblox drops a player after 20 minutes without input, so a client idle for REJOIN_IDLE_SECONDS asks
-- to be moved to another server of the AFK world, and its session's totals go with it.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)

local AfkCore = {}

export type TRates = {
	IntervalSeconds: number,
	Gems: number,
	XpPercent: number,
	PremiumGems: number,
	SnackEvery: number,
}

-- The prompt on the keeper's disc. Its key, words and reach are set on it in each place (Studio).
AfkCore.PROMPT = "Travel"
-- Held, never pressed: it takes the player to another place, a long way back from a slip. Set by the server in both
-- places, so the lobby, the AFK world and its map's source copy cannot disagree.
AfkCore.PROMPT_HOLD_SECONDS = 0.8

-- What an interval pays (Balance.md section 13): a seventh of the Gems an hour of waves pays, a twelfth of its XP.
-- The live values are MainConfig's Afk key (EConfigKeys.Afk); these are what an unset key leaves.
AfkCore.DEFAULTS = table.freeze({
	IntervalSeconds = 60,
	Gems = 2,
	-- In percents of a level, as every XP figure.
	XpPercent = 0.5,
	-- A Roblox Premium member's Gems are multiplied by this.
	PremiumGems = 2,
	-- A BOX SNACK by luck, one in so many intervals: about one every 100 hours (PlanCosmeticBoxes.md 5b). 0 for none.
	SnackEvery = 6000,
})

-- Roblox's idle kick lands at 20 minutes without input; asked a minute before, the move has time to happen and once
-- more to be tried again.
AfkCore.REJOIN_IDLE_SECONDS = 19 * 60
-- A client still idle after asking asks again this often (a refused or failed teleport).
AfkCore.REJOIN_RETRY_SECONDS = 20
-- How long before the move the panel says it is coming.
AfkCore.REJOIN_WARNING_SECONDS = 60

-- Why a move did not happen, as Afk.Failed carries it.
AfkCore.EFail = table.freeze({
	-- Teleports only work in the published game.
	Studio = 1,
	-- Roblox refused or dropped it.
	Teleport = 2,
})

-- A session's totals carried by a rejoin are only a picture of what was paid (the profile has every Gem), but they
-- come back in the client's teleport data, so they are capped before they are shown.
AfkCore.MAX_CARRIED = table.freeze({
	Seconds = 7 * 24 * 60 * 60,
	Gems = 1_000_000,
	Xp = 100_000,
	Snacks = 50,
})

-- Whether this server or client is the AFK world.
function AfkCore.IsAfkWorld(): boolean
	return game.PlaceId ~= 0 and game.PlaceId == EPlaceIds.Afk
end

-- The keeper's prompt, nil in a place without one.
function AfkCore.FindPrompt(): ProximityPrompt?
	local lobby = Workspace:FindFirstChild("Lobby")
	local map = if lobby then lobby:FindFirstChild("Map") else nil
	local extra = if map then map:FindFirstChild("Extra") else nil
	local keeper = if extra then extra:FindFirstChild("AFKWorld") else nil
	local prompt = if keeper then keeper:FindFirstChild(AfkCore.PROMPT, true) else nil
	return if prompt and prompt:IsA("ProximityPrompt") then prompt else nil
end

-- What an interval pays a player, from the live config's values.
function AfkCore.Payout(rates: TRates, isPremium: boolean): (number, number)
	local gems = rates.Gems * (if isPremium then rates.PremiumGems else 1)
	return math.floor(gems), rates.XpPercent
end

-- Whether an interval gives a BOX SNACK too, by luck, Premium or not.
function AfkCore.RollsSnack(rates: TRates, random: Random): boolean
	return rates.SnackEvery >= 1 and random:NextNumber() * rates.SnackEvery < 1
end

-- The config's Afk value read over the defaults: a missing or broken field keeps its default.
function AfkCore.ReadRates(raw: any): TRates
	local rates = table.clone(AfkCore.DEFAULTS) :: any
	if type(raw) ~= "table" then return table.freeze(rates) end
	for key, default in AfkCore.DEFAULTS do
		local value = raw[key]
		if type(value) == "number" and value >= 0 and value < 1e6 then rates[key] = value end
		if key == "IntervalSeconds" and rates[key] < 10 then rates[key] = default end
	end
	return table.freeze(rates)
end

return table.freeze(AfkCore)
