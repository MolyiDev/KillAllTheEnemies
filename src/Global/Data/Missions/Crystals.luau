local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

-- Break the Crystals (MissionsService/Kinds/Crystals): the first mission, and the easy one.
local data: TData.TMission = {
	Id = 1,
	Name = "Crystals",
	Enabled = true,
	Title = { "BREAK THE", "CRYSTALS" },
	Short = "CRYSTALS",
	Goal = "Six of them are feeding Bravo's.",
	CountLabel = "CRYSTALS",
	Picture = "rbxassetid://85204616783340",
	Hero = { X = -196, Y = 88, Size = 388 },
	Accent = Color3.fromRGB(226, 110, 255),
	MapName = "SpiderCave",
	At = { Yaw = -26.5, Pitch = 6 },
	Gems = 100,
	Xp = 20,
	Count = 6,
	StageRounds = { 3, 7, 12 },
	-- Her old shell: what is in it comes in Guard the Drill.
	Bosses = { EEnemiesIds.SpiderQueen },
	OpeningScene = EStoryScenes.QueenOpening,
	Level = 1,
	Story = "Bullets made from your shard can crack Bravo's crystal, but it grows right back. Something under the dig is feeding it. Go down and break it.",
	Brief = {
		Text = "The crystals down here are feeding Bravo's. Break <font color='#FFC13B'>all six</font>.",
		Mood = "Determined",
	},
	Debrief = {
		Text = "It worked! Bravo's crystal stopped growing back. Now we need a <font color='#FFC13B'>safe way</font> to open it.",
		Mood = "Glad",
	},
}

return table.freeze(data)
