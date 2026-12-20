-- Whether this client's run is a story told by the server (the tutorial: TutorialController sets it), so the HUD's
-- pieces for waves (the wave plate, its countdown, SKIP WAVE) stay away: the tutorial has no wave count.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

return table.freeze({
	IsOn = vide.source(false),
})
