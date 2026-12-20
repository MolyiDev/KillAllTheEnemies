local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

-- Kill the T-Rex (PlanMissions.md section 2): not built yet.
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
	At = { Yaw = 64, Pitch = -11 },
	Gems = 200,
	Xp = 40,
	Count = 3,
	StageRounds = { 4, 9, 14 },
	Level = 8,
}

return table.freeze(data)
