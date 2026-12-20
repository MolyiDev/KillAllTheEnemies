local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

-- Rescue Bravo (PlanMissions.md section 2): not built yet.
local data: TData.TMission = {
	Id = 4,
	Name = "Bravo",
	Enabled = false,
	Title = { "RESCUE", "BRAVO" },
	Short = "BRAVO",
	Goal = "Free the four troopers. They fight with you.",
	CountLabel = "BRAVO",
	Picture = "rbxassetid://138668974191370",
	Hero = { X = -196, Y = 84, Size = 372 },
	Accent = Color3.fromRGB(89, 191, 255),
	MapName = "FossilDig",
	At = { Yaw = -13, Pitch = 14 },
	Gems = 180,
	Xp = 35,
	Count = 4,
	StageRounds = { 3, 6, 9, 12 },
	Level = 5,
}

return table.freeze(data)
