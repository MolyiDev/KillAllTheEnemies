-- The rest after each boss (RestService): how long it lasts, the choices a player makes in it, and what extracting
-- pays. Pure numbers and functions, so the rest panel shows what the server pays without being told.
local RestCore = {}

-- Game seconds the rest lasts unless everybody has chosen sooner. A pause stops it.
RestCore.SECONDS = 45
-- Once everybody has chosen, the rest ends this many game seconds later: the last one to sit is seen to walk in, sit
-- and have the door shut on them (podClips' GetIn is 3.3 s), and may still get out.
RestCore.CHOSEN_SECONDS = 5
-- Each boss beaten adds this share of the run's Gems on top when the run is extracted. Paid only by extracting: a squad
-- that falls keeps what it earned and no more, so each boss pushed past is a bigger prize and a bigger risk.
RestCore.EXTRACT_BONUS_PER_BOSS = 0.2

-- A player's choice in the rest (its number on the network). Continue is the run going on; any other is one of the
-- rest's options, which take the player out of it (today only Extract).
RestCore.EChoices = table.freeze({
	None = 0,
	Continue = 1,
	Extract = 2,
})

-- The share of the run's Gems extracting adds after `bossesBeaten` bosses.
function RestCore.ExtractBonus(bossesBeaten: number): number
	return RestCore.EXTRACT_BONUS_PER_BOSS * math.max(bossesBeaten, 0)
end

-- The Gems extracting adds to `runGems` after `bossesBeaten` bosses.
function RestCore.BonusGems(runGems: number, bossesBeaten: number): number
	return math.floor(runGems * RestCore.ExtractBonus(bossesBeaten) + 0.5)
end

-- How many bosses a run cleared up to `round` has beaten, one every `bossEvery` waves.
function RestCore.BossesBeaten(round: number, bossEvery: number): number
	return round // bossEvery
end

return table.freeze(RestCore)
