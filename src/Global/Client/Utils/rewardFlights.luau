-- Whether coins and Gems fly to the player: in a run the settings' REWARD FLIGHTS, in the lobby and the AFK world always.
-- SettingsController sets it, whatever throws them reads it as it throws. Off, nothing flies and what was paid is shown at once: every amount is
-- credited before any of it flies. Required by the StarterPlayer path everywhere (as the UI modules are), so every
-- reader shares the one copy SettingsController writes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)

local rewardFlights = {}

rewardFlights.IsShown = SettingsCore.Toggles[ESettings.ShouldShowRewardFlights].Default

return rewardFlights
