-- HOLD [Q] TO BREATHE FIRE as a dragon stands up (UI/DragonHint, the real one), for rur:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/DragonHint.story.luau --viewport 1920x1080 --scale 1 --background 150,130,90 --time 2 \
--     --controls '{"Moment":"Rest"}' --dir <out>
-- Moment: Rest, Pseudo (the pseudo-language, 40% longer), Pad (a pad's button), Touch (no key to name).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

-- What runs is under the player's own scripts, as in a place.
local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
if not scripts then
	scripts = Instance.new("Folder")
	scripts.Name = "PlayerScripts"
	scripts.Parent = Players.LocalPlayer
end
if not scripts:FindFirstChild("GlobalClient") then
	StarterPlayer.StarterPlayerScripts.GlobalClient:Clone().Parent = scripts
end
local DragonHint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DragonHint)

return {
	vide = vide,
	controls = { Moment = { "Rest", "Pseudo", "Pad", "Touch" } },
	story = function(props)
		local moment = props.controls.Moment()
		Translate.SetPseudo(moment == "Pseudo")
		Pad.IsActive(moment == "Pad")
		Pad.IsTouch(moment == "Touch")
		DragonHint.Show(true)
		-- (rur draws the story's own tree alone)
		local hint = Players.LocalPlayer.PlayerGui.DragonHint.Hint
		return vide.create("Frame")({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, hint })
	end,
}
