local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

-- Rescue Bravo (MissionsService/Kinds/Bravo): marked monsters carry the breaker's key, and it opens the four's crystals
-- one by one. The third chapter, after the drill.
local data: TData.TMission = {
	Id = 4,
	Name = "Bravo",
	Enabled = true,
	Title = { "RESCUE", "BRAVO" },
	Short = "BRAVO",
	Goal = "Free the four troopers. They fight with you.",
	CountLabel = "BRAVO",
	Picture = "rbxassetid://131596605617861",
	Hero = { X = -196, Y = 84, Size = 372 },
	Accent = Color3.fromRGB(89, 191, 255),
	MapName = "FossilDig",
	At = { Yaw = -4.2, Pitch = 0 },
	Gems = 180,
	Xp = 35,
	Count = 4,
	StageRounds = { 3, 6, 9, 12 },
	-- The wreck the tutorial left of him. He gets away each time, so he comes again.
	Bosses = { EEnemiesIds.BrokenTRex },
	OpeningScene = EStoryScenes.BrokenOpening,
	-- He gets away: it stays a red evening (missionDusk's EVENING), and is dark again each time he comes.
	Sunset = 0.6,
	Level = 7,
	Story = "With your samples the lab built the breaker. It opens the big crystals without hurting what is inside. Bravo has waited long enough.",
	Brief = {
		Text = "Kill monsters to charge the <font color='#FFC13B'>breaker</font>. Free them one by one.",
		Mood = "Determined",
	},
	Debrief = {
		Text = "All four are out. Welcome back, <font color='#FFC13B'>Bravo</font>.",
		Mood = "Tender",
	},
}

return table.freeze(data)
