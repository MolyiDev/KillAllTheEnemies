-- Turns off Roblox's default UI in both places before anything else loads: the HUD draws its own health and kit, so
-- only the chat stays, and only once the loading screen lifts: Roblox draws it over every screen of ours, so its lines
-- lay across the title (a teleport's cover takes it off again: TeleportCoverController). Touch controls stay on: no custom mobile controls replace them. The default loading screen is
-- LoadingScreen.client's to remove, once its own cover is up. Its badge notices are off too: they come up over the
-- match's abilities, in a boss's scene as well, and say what the game's own notice of an achievement already does
-- (HudController/AchievementToast).

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

-- All rather than a list, so a CoreGuiType Roblox adds later is off too. It can error while the CoreGui is still
-- loading, so retry until it takes.
while not pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false) do
	task.wait()
end
-- A core script answers this one, and errors until it has started.
while not pcall(StarterGui.SetCore, StarterGui, "BadgesNotificationsActive", false) do
	task.wait()
end

local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("GlobalClient")
local LoadingGate = require(client:WaitForChild("UI"):WaitForChild("LoadingGate"))
LoadingGate.OnLifted(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
end)
