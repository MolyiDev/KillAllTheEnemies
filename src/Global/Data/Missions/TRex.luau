local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

-- Kill the T-Rex (PlanMissions.md section 2): not built yet. The chapter after Bravo is home.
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
	At = { Yaw = -26.2, Pitch = -13 },
	Gems = 200,
	Xp = 40,
	Count = 3,
	StageRounds = { 4, 9, 14 },
	Level = 15,
	Story = "Bravo is home, but the T-Rex has grown his crystal armor back. It is the purest crystal on the planet, and the lab wants it.",
}

return table.freeze(data)
