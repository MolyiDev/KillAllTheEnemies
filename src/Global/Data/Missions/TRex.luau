local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

-- Kill the T-Rex (MissionsService/Kinds/TRex): three ambushes, each to crack a piece of his armor, then he comes as the
-- boss, and the mission is done as he falls. The chapter after Bravo is home.
local data: TData.TMission = {
	Id = 3,
	Name = "TRex",
	Enabled = false,
	Title = { "KILL", "THE T-REX" },
	Short = "T-REX",
	Goal = "Break his armor, then beat him.",
	CountLabel = "ARMOR",
	Picture = "rbxassetid://133053819103867",
	Hero = { X = -200, Y = 92, Size = 384 },
	Accent = Color3.fromRGB(74, 235, 120),
	MapName = "FossilDig",
	At = { Yaw = -6.5, Pitch = -21.5 },
	Gems = 200,
	Xp = 40,
	Count = 3,
	StageRounds = { 4, 9, 14 },
	-- He dies for good. After him comes the bone Queen of the first mission (the red one died in the second).
	Bosses = { EEnemiesIds.CrystalTRex, EEnemiesIds.SpiderQueen },
	BossesOnce = { EEnemiesIds.CrystalTRex },
	OpeningScene = EStoryScenes.CrystalOpening,
	Level = 15,
	Story = "Bravo is home, but the T-Rex got away with the crystal that held them. He has built himself a new heart and new armor out of it. Break them and take him down.",
	Brief = {
		Text = "The T-Rex is awake, and he remembers you. Break his <font color='#FFC13B'>armor</font> first.",
		Mood = "Determined",
	},
	Debrief = {
		Text = "His heart has gone dark. <font color='#FFC13B'>Well done</font>, Commander.",
		Mood = "Glad",
	},
}

return table.freeze(data)
