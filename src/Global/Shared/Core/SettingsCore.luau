-- What the settings screen's rows are, for both sides: each one's id, the key it is saved under in TProfile.Settings
-- and its default. A setting is saved only while it is not its default, so a default changed here reaches everybody
-- who never moved it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)

export type TSlider = { Id: number, Key: string, Default: number, Min: number, Max: number }
export type TToggle = { Id: number, Key: string, Default: boolean }

local SettingsCore = {}

-- Whole percents of each bus's own level in the place.
SettingsCore.MAX_VOLUME = 100

SettingsCore.Sliders = table.freeze({
	[ESettings.MusicVolume] = table.freeze({
		Id = ESettings.MusicVolume,
		Key = "MusicVolume",
		Default = 100,
		Min = 0,
		Max = SettingsCore.MAX_VOLUME,
	}),
	[ESettings.SoundEffectsVolume] = table.freeze({
		Id = ESettings.SoundEffectsVolume,
		Key = "SoundEffectsVolume",
		Default = 100,
		Min = 0,
		Max = SettingsCore.MAX_VOLUME,
	}),
	[ESettings.MenuSoundsVolume] = table.freeze({
		Id = ESettings.MenuSoundsVolume,
		Key = "MenuSoundsVolume",
		Default = 100,
		Min = 0,
		Max = SettingsCore.MAX_VOLUME,
	}),
	-- Whole degrees, top to bottom of the screen. Its most leaves room under the engine's 120 for what widens the view
	-- on top of it (a run, an ability, a punch).
	[ESettings.FieldOfView] = table.freeze({
		Id = ESettings.FieldOfView,
		Key = "FieldOfView",
		Default = 70,
		Min = 60,
		Max = 100,
	}),
}) :: { [number]: TSlider }

SettingsCore.Toggles = table.freeze({
	[ESettings.IsCameraShakeReduced] = table.freeze({
		Id = ESettings.IsCameraShakeReduced,
		Key = "IsCameraShakeReduced",
		Default = false,
	}),
	[ESettings.IsDragFireToAim] = table.freeze({
		Id = ESettings.IsDragFireToAim,
		Key = "IsDragFireToAim",
		Default = true,
	}),
	[ESettings.ShouldShowDamageNumbers] = table.freeze({
		Id = ESettings.ShouldShowDamageNumbers,
		Key = "ShouldShowDamageNumbers",
		Default = true,
	}),
	[ESettings.ShouldShowDebugInfo] = table.freeze({
		Id = ESettings.ShouldShowDebugInfo,
		Key = "ShouldShowDebugInfo",
		Default = false,
	}),
	[ESettings.ShouldShowHeadTags] = table.freeze({
		Id = ESettings.ShouldShowHeadTags,
		Key = "ShouldShowHeadTags",
		Default = true,
	}),
	[ESettings.ShouldShowRewardFlights] = table.freeze({
		Id = ESettings.ShouldShowRewardFlights,
		Key = "ShouldShowRewardFlights",
		Default = true,
	}),
}) :: { [number]: TToggle }

return table.freeze(SettingsCore)
