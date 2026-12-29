-- SKIP THE TUTORIAL? (LessonSkipController/Question) as each lesson asks it, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/LessonSkip.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Lobby"}' --dir <out>
-- Moment: Lobby (GOOBER at CHARACTER), Gift (his lesson before the gift), Given (after it), Lab (the first brew). The
-- words are the controllers' own, copied: change them there first.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Question = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LessonSkipController.Question)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{ROOT}rendered/Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end

local ASKED = {
	Lobby = {
		"LookGooberHead",
		"You will never see it again,\nand you miss GOOBER's gift.\nA short version stays in the ? in CHARACTER.",
	},
	Gift = {
		"LookGooberHead",
		"You will never see it again,\nand you miss GOOBER's gift.\nA short version stays in the ? on this screen.",
	},
	Given = { "LookGooberHead", "You will never see it again.\nA short version stays in the ? on this screen." },
	Lab = { "GooberPortrait", "You will never see it again.\nA short version stays in the ? on this screen." },
}

local function noop() end

return {
	vide = vide,
	controls = { Moment = { "Lobby", "Gift", "Given", "Lab" } },
	story = function(props)
		local asked = ASKED[props.controls.Moment()]
		local start = UiClock.Now()
		local now = source(start)
		RunService.Heartbeat:Connect(function()
			now(UiClock.Now())
		end)
		local root = create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Question.Build({
				IsOpen = source(true),
				ToggledAt = source(start),
				Now = now,
				Picture = source(asked[1]),
				Body = source(asked[2]),
				Hold = HoldButton.Clock({
					Seconds = 0.9,
					DrainSeconds = 0.35,
					Ticks = 5,
					CanHold = source(true),
					OnDone = noop,
				}),
				OnBack = noop,
			}),
		})
		local function swap(instance: Instance)
			if not instance:IsA("ImageLabel") and not instance:IsA("ImageButton") then return end
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
		for _, instance in root:GetDescendants() do
			swap(instance)
		end
		root.DescendantAdded:Connect(swap)
		return root
	end,
}
