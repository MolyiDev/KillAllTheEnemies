-- The settings screen's rows, as they go over the wire (Settings.SetSlider / SetToggle). Never reused.
return table.freeze({
	MusicVolume = 1,
	SoundEffectsVolume = 2,
	MenuSoundsVolume = 3,
	IsCameraShakeReduced = 4,
	IsDragFireToAim = 5,
	ShouldShowDamageNumbers = 6,
	ShouldShowDebugInfo = 7,
	ShouldShowHeadTags = 8,
	ShouldShowRewardFlights = 9,
	-- Staff only, this client's alone: never sent or saved (SettingsController's megaDebugRow).
	ShouldRunMegaDebug = 10,
	FieldOfView = 11,
})
