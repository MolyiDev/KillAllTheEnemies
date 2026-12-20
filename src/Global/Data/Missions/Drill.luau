local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

-- Guard the Drill (MissionsService/Kinds/Drill): hold a giant drill's ring at three sites.
local data: TData.TMission = {
	Id = 2,
	Name = "Drill",
	Enabled = true,
	Title = { "GUARD", "THE DRILL" },
	Short = "DRILL",
	Goal = "Stay close. Kills are its fuel.",
	CountLabel = "SITES",
	Picture = "rbxassetid://103268895933723",
	Hero = { X = -190, Y = 96, Size = 372 },
	Accent = Color3.fromRGB(255, 193, 59),
	MapName = "FossilDig",
	At = { Yaw = -38, Pitch = 21 },
	Gems = 140,
	Xp = 25,
	Count = 3,
	StageRounds = { 3, 7, 12 },
	Level = 3,
}

return table.freeze(data)
