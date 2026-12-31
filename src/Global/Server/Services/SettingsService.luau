-- The settings screen's saved values (TProfile.Settings, SettingsCore), in both places. The client applies a change
-- at once and sends it here to be saved; a setting is stored only while it is not its default. Key bindings are kept by
-- list and action name (TProfile.Settings.Keybinds) by KeybindsCore's rules, the client's own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkSettings = NetworkMeta.Server.Settings
local ClientNetworkSettings = NetworkMeta.Client.Settings

local SLIDERS = SettingsCore.Sliders
local TOGGLES = SettingsCore.Toggles
-- Each list's key in the profile: its EKeybindsPlatform name, so a save never depends on the wire's numbers.
local LIST_NAMES: { [number]: string } = {}
for name, platform in EKeybindsPlatform do
	LIST_NAMES[platform] = name
end
local NO_BINDINGS: { [string]: TProfile.TKeybind } = table.freeze({})

local SettingsService = {}

local function send(player: Player, profile: TProfile.TProfile)
	local saved = profile.Settings
	ServerNetworkSettings.Sync.Fire(
		player,
		saved.MusicVolume or SLIDERS[ESettings.MusicVolume].Default,
		saved.SoundEffectsVolume or SLIDERS[ESettings.SoundEffectsVolume].Default,
		saved.MenuSoundsVolume or SLIDERS[ESettings.MenuSoundsVolume].Default,
		saved.FieldOfView or SLIDERS[ESettings.FieldOfView].Default,
		-- False by default; `or false` only makes a boolean of a missing key.
		saved.IsCameraShakeReduced or false,
		-- True by default: false is saved, so `or` cannot stand in for the missing key.
		if saved.IsDragFireToAim == nil then TOGGLES[ESettings.IsDragFireToAim].Default else saved.IsDragFireToAim,
		if saved.ShouldShowDamageNumbers == nil
			then TOGGLES[ESettings.ShouldShowDamageNumbers].Default
			else saved.ShouldShowDamageNumbers,
		saved.ShouldShowDebugInfo or false,
		if saved.ShouldShowHeadTags == nil
			then TOGGLES[ESettings.ShouldShowHeadTags].Default
			else saved.ShouldShowHeadTags,
		if saved.ShouldShowRewardFlights == nil
			then TOGGLES[ESettings.ShouldShowRewardFlights].Default
			else saved.ShouldShowRewardFlights
	)
	local keybinds = saved.Keybinds or {}
	ServerNetworkSettings.SyncKeybinds.Fire(
		player,
		keybinds[LIST_NAMES[EKeybindsPlatform.PC]] or NO_BINDINGS,
		keybinds[LIST_NAMES[EKeybindsPlatform.Gamepad]] or NO_BINDINGS
	)
end

-- Writes one key of the profile's settings, nil for its default. Nothing is written when it already holds that.
local function save(player: Player, key: string, value: (number | boolean)?)
	DatabaseService.Update(player, function(profile)
		local saved = profile.Settings :: { [string]: any }
		if saved[key] == value then return false end
		saved[key] = value
		return true
	end)
end

SettingsService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

-- The handlers below need no character: a setting is the player's own, changed from either place, alive or down.
ClientNetworkSettings.SetSlider.On(function(player: Player, id: number, value: number)
	local setting = SLIDERS[id]
	if not setting or value < setting.Min or value > setting.Max then return end
	save(player, setting.Key, if value == setting.Default then nil else value)
end)

ClientNetworkSettings.SetToggle.On(function(player: Player, id: number, isOn: boolean)
	local setting = TOGGLES[id]
	if not setting then return end
	save(player, setting.Key, if isOn == setting.Default then nil else isOn)
end)

ClientNetworkSettings.SetKeybind.On(
	function(player: Player, platform: number, action: string, slot: number, value: number)
		local listName = LIST_NAMES[platform]
		if not listName or not KeybindsCore.IsAction(action) or not KeybindsCore.IsValue(value) then return end
		if slot ~= KeybindsCore.SLOT_PRIMARY and slot ~= KeybindsCore.SLOT_ALT then return end
		DatabaseService.Update(player, function(profile)
			local keybinds = profile.Settings.Keybinds or {}
			local list = keybinds[listName] or {}
			local current = list[action] or KeybindsCore.GetDefault(platform, action)
			local binding = KeybindsCore.Apply(current, slot, value)
			if binding.Primary == current.Primary and binding.Alt == current.Alt then return false end
			local stored = KeybindsCore.Stored(platform, action, binding)
			list[action] = if stored then { Primary = stored.Primary, Alt = stored.Alt } else nil
			keybinds[listName] = if next(list) then list else nil
			profile.Settings.Keybinds = if next(keybinds) then keybinds else nil
			return true
		end)
	end
)

-- `platform` is the list of bindings the screen shows: the other list was not in front of the player.
ClientNetworkSettings.ResetAll.On(function(player: Player, platform: number)
	DatabaseService.Update(player, function(profile)
		local saved = profile.Settings :: { [string]: any }
		local hasChanged = false
		local listName = LIST_NAMES[platform]
		local keybinds = saved.Keybinds
		if listName and keybinds and keybinds[listName] then
			hasChanged = true
			keybinds[listName] = nil
			if not next(keybinds) then saved.Keybinds = nil end
		end
		for _, setting in SLIDERS do
			hasChanged = hasChanged or saved[setting.Key] ~= nil
			saved[setting.Key] = nil
		end
		for _, setting in TOGGLES do
			hasChanged = hasChanged or saved[setting.Key] ~= nil
			saved[setting.Key] = nil
		end

		return hasChanged
	end)
end)

return Ignis.Register(SettingsService)
