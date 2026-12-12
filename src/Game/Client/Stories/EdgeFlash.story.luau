-- The screen's edge (HudController/Overlays) at the peak of each of its flashes, mixed as HudController mixes them,
-- over a still of a match: to judge its reach and colours beside the reference's own flash on the same frame
-- (Assets/ui/edgeflash). The strengths are HudController's Tune peaks: keep them in step by hand.
--
-- Offline with rur:
--   rur-native render --headless --offline --rojo .game.plain.project.json \
--     --story src/Game/Client/Stories/EdgeFlash.story.luau --viewport 1920x1080 --scale 1 \
--     --controls '{"Moment": "Kill", "Backdrop": "alone"}' --dir <out>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UILabs = require(ReplicatedStorage.Packages.UILabs)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Overlays = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController.Overlays)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/edgeflash/"
-- Each moment's strengths: kill, heal, wave done, red.
local MOMENTS = {
	Kill = { 0.24, 0, 0, 0 },
	KillFading = { 0.12, 0, 0, 0 },
	Hurt = { 0, 0, 0, 0.38 },
	HurtHeavy = { 0, 0, 0, 0.65 },
	HurtOverKills = { 0.2, 0, 0, 0.38 },
	Heal = { 0, 0.34, 0, 0 },
	HealBig = { 0, 0.5, 0, 0 },
	KillOverHeal = { 0.24, 0.25, 0, 0 },
	WaveDone = { 0, 0, 0.5, 0 },
}
local NAMES = {
	"Kill",
	"KillFading",
	"Hurt",
	"HurtHeavy",
	"HurtOverKills",
	"Heal",
	"HealBig",
	"KillOverHeal",
	"WaveDone",
}

return {
	vide = vide,
	controls = {
		Moment = UILabs.Choose(NAMES),
		Backdrop = UILabs.Choose({ "alone", "swarm", "heal" }),
	},
	story = function(props)
		local strengths = MOMENTS[props.controls.Moment()] or MOMENTS.Kill
		local edge, color = Overlays.EdgeMix(
			strengths[1],
			Theme.Palette.White,
			strengths[2],
			Color3.fromRGB(96, 255, 140),
			strengths[3],
			Theme.Palette.Green,
			strengths[4],
			Theme.Color.Hurt,
			0,
			Theme.Color.Hurt
		)
		local state = { Vignette = source(edge), VignetteColor = source(color) }
		local gui = Overlays.Vignette(state :: any)
		local holder = create("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("ImageLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 0,
				Image = ROOT .. "backdrop_" .. props.controls.Backdrop() .. ".png",
			}),
		})
		for _, child in gui:GetChildren() do
			child.Parent = holder
		end
		vide.cleanup(function()
			gui:Destroy()
		end)

		return holder
	end,
}
