local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

-- Guard the Drill (MissionsService/Kinds/Drill): hold a giant drill's ring at three sites.
local data: TData.TMission = {
	Id = 2,
	Name = "Drill",
	Enabled = true,
	Title = { "GUARD", "THE DRILL" },
	Short = "DRILL",
	Goal = "Stay in its ring until it is full.",
	CountLabel = "SITES",
	Picture = "rbxassetid://103268895933723",
	Hero = { X = -190, Y = 96, Size = 372 },
	Accent = Color3.fromRGB(255, 193, 59),
	MapName = "SpiderCave",
	At = { Yaw = -27.5, Pitch = -16 },
	Gems = 140,
	Xp = 25,
	Count = 3,
	StageRounds = { 3, 7, 12 },
	-- What was in the shell. She dies for good as she falls, and comes again all the same if the run goes on.
	Bosses = { EEnemiesIds.RedQueen },
	OpeningScene = EStoryScenes.RedOpening,
	Level = 5,
	Story = "Shooting Bravo's crystal open would hurt them. The lab can build a safer way, but it needs purer crystal, so deep that only a giant drill can reach it.",
	Brief = {
		Text = "The drill is on its way. <font color='#FFC13B'>Stay in its ring.</font> That keeps it running.",
		Mood = "Determined",
	},
	Debrief = {
		Text = "Samples secured. With these, the lab can build something <font color='#FFC13B'>stronger</font>.",
		Mood = "Glad",
	},
}

return table.freeze(data)
