-- What the save's notice draws from: its controller's sources, or a story's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)

export type TState = {
	-- The 1920 x 1080 layout's scale on this screen, fitted whole.
	Scale: vide.Source<number>,
	-- UiClock, written only while something moves.
	Now: vide.Source<number>,
	IsOpen: vide.Source<boolean>,
	ToggledAt: vide.Source<number>,
	Hold: HoldButton.TClock,
}

return nil
