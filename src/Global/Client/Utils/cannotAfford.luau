-- Tells the server this player pressed to buy something they cannot pay for: the press is refused here, so it never
-- hears of it otherwise, and the analytics want to know what is out of reach (AnalyticsEventsService.LogCannotAfford).
-- Once a session for each thing: a press is repeated. Nothing is answered.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local ECannotAfford = require(ReplicatedStorage.Types.Enums.ECannotAfford)

local ClientNetworkAnalytics = NetworkMeta.Client.Analytics

local told: { [number]: true } = {}

-- `name` is an ECannotAfford key, `id` the thing's data Id (0 for a kind with only one).
return function(name: string, id: number?)
	local kind = (ECannotAfford :: { [string]: number })[name]
	local thing = id or 0
	local key = kind * 256 + thing
	if told[key] then return end
	told[key] = true
	ClientNetworkAnalytics.CannotAfford.Fire(kind, thing)
end
