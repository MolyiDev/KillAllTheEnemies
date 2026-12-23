-- The mix buses: SoundGroups under SoundService, named as in the project files. Focus, Crowd, Beds (the loops) and Clear
-- sit inside Effects, so its volume and its muffle reach them too; slow motion dulls all but Clear. Voice (what GOOBER
-- and Bravo say) stands beside Effects, so no muffle reaches it: neither a screen's, nor being down's, nor slow
-- motion's. The sound effects' slider turns both.
return table.freeze({
	UI = "UI",
	Effects = "Effects",
	Music = "Music",
	Focus = "Focus",
	Crowd = "Crowd",
	Beds = "Beds",
	Clear = "Clear",
	Voice = "Voice",
})
