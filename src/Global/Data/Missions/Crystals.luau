local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

-- Break the Crystals (MissionsService/Kinds/Crystals): the first mission, and the easy one.
local data: TData.TMission = {
	Id = 1,
	Name = "Crystals",
	Enabled = true,
	Title = { "BREAK THE", "CRYSTALS" },
	Short = "CRYSTALS",
	Goal = "Six of them are waking the dead.",
	CountLabel = "CRYSTALS",
	Picture = "rbxassetid://85204616783340",
	Hero = { X = -196, Y = 88, Size = 388 },
	Accent = Color3.fromRGB(226, 110, 255),
	MapName = "Baseplate",
	At = { Yaw = 37, Pitch = -19 },
	Gems = 100,
	Xp = 20,
	Count = 6,
	StageRounds = { 3, 7, 12 },
	Level = 1,
}

return table.freeze(data)
