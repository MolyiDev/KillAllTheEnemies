-- Whether this client's run is a story told by the server (the tutorial: TutorialController sets it), so the HUD's
-- pieces for a round (its countdown, SKIP WAVE) stay away. The story counts waves of its own over its beats where
-- TutorialCore.COUNTS_WAVES has it: the wave plate then shows Wave, struck in at WaveAt and drawn on Now.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

-- Past every gesture of the plate's on a new wave (HudController/Wave's Story).
local MOVES = 1

-- 0 with none counted: no plate.
local wave = vide.source(0)
local waveAt = vide.source(-math.huge)
local now = vide.source(UiClock.Now())
local stir = UiClock.Motion(now)

return table.freeze({
	IsOn = vide.source(false),
	Wave = wave,
	WaveAt = waveAt,
	Now = now,
	-- The count goes up to `number`, never down (whoever is late with one says nothing); 0 takes the plate away.
	SetWave = function(number: number): boolean
		if number > 0 and number <= wave() then return false end
		local at = UiClock.Now()
		now(at)
		waveAt(at)
		wave(number)
		stir(at + MOVES)
		return true
	end,
})
