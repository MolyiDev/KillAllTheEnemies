-- A new emote's toast (EmoteToastController/Toast) with a fixed state, for rur:
--   rur-native sequence --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/EmoteToast.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 \
--     --from 0 --to 3 --fps 30 --controls '{"Moment": "Enter"}' --dir <out>
-- Moment: Enter (the DAP's comes in 0.2 s in), Seven, Throws and Floss (three others'), Call (the light crossing TRY IT 1.6 s in), Try (TRY IT pressed 1.8 s in: it lifts
-- away), Close (the X 1.8 s in), Lapse (its time running out 0.6 s in).
-- Size: Desk, Phone (the page scale a phone held sideways draws it at, a third).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Toast = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteToastController.Toast)

local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)

local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SHOW_AT = 0.2
local ANSWER_AT = 1.8
local CALL_AT = 1.6
-- The rendered pages its pictures and their under-layers stand on.
local SWAPS = {
	[Icons.Pictures.Gem.Image] = ROOT .. "rendered/Pictures1.png",
	[Icons.Pictures.Stopwatch.Image] = ROOT .. "rendered/Pictures2.png",
	[Icons.Pictures.Player.Image] = ROOT .. "rendered/Pictures3.png",
	[Icons.Pictures.InviteGift.Image] = ROOT .. "rendered/Pictures5.png",
	[Icons.Pictures.GemWhite.Image] = ROOT .. "rendered/Pictures25.png",
	[Icons.Pictures.GemUnder60.Image] = ROOT .. "rendered/Pictures31.png",
	[Icons.Pictures.ArrowUnder135.Image] = ROOT .. "rendered/Pictures38.png",
	[Icons.Pictures.ArrowUnder60.Image] = ROOT .. "rendered/Pictures39.png",
	[Icons.Pictures.GemUnder100.Image] = ROOT .. "rendered/Pictures40.png",
	[Icons.Pictures.StopwatchUnder55.Image] = ROOT .. "rendered/Pictures41.png",
	[Icons.Pictures.GemUnder110.Image] = ROOT .. "rendered/Pictures42.png",
	[Icons.Pictures.GemUnder130.Image] = ROOT .. "rendered/Pictures44.png",
	[Icons.Pictures.StyleHatUnder90.Image] = ROOT .. "rendered/Pictures45.png",
	[Icons.Pictures.PlayerUnder80.Image] = ROOT .. "rendered/Pictures47.png",
	[Icons.Pictures.StopwatchUnder80.Image] = ROOT .. "rendered/Pictures48.png",
	["rbxassetid://135824539894385"] = ROOT .. "keys/art/ButtonL2.png",
	["rbxassetid://84122627218208"] = ROOT .. "keys/art/ButtonLT.png",
	[Icons.SHOWCASE] = ROOT .. "hud/Showcase.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{ROOT}rendered/Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
	end
	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

return {
	vide = vide,
	controls = {
		Moment = { "Enter", "Seven", "Throws", "Floss", "Call", "Try", "Close", "Lapse" },
		Size = { "Desk", "Phone" },
		-- Bright: over a bright map, where a card is hardest to read.
		Backdrop = { "None", "Bright" },
		-- On a gamepad: its key on the button.
		Pad = false,
	},
	story = function(props)
		local moment = props.controls.Moment()
		Pad.IsActive(props.controls.Pad())
		local start = UiClock.Now()
		-- Lapse: shown long enough ago that its time runs out 0.6 s in.
		local shownAt = if moment == "Lapse" then start + 0.6 - Toast.LAPSE_SECONDS else -math.huge
		local state = {
			Scale = source(if props.controls.Size() == "Phone" then 1 / 3 else 1),
			Now = source(start),
			Emote = source(
				if moment == "Seven"
					then EEmotesIds.SixSeven
					elseif moment == "Throws" then EEmotesIds.RockPaperScissors
					elseif moment == "Floss" then EEmotesIds.Floss
					else EEmotesIds.Dap
			),
			ShownAt = source(shownAt),
			GoneAt = source(-math.huge),
			Answer = source(""),
			CallAt = source(-math.huge),
			RightMargin = source(nil),
		}
		local phase = if moment == "Lapse" then 1 else 0
		local connection = RunService.Heartbeat:Connect(function()
			local now = UiClock.Now()
			state.Now(now)
			if phase == 0 and now >= start + SHOW_AT then
				phase = 1
				state.ShownAt(now)
			elseif phase == 1 and moment == "Call" and now >= start + CALL_AT then
				phase = 2
				state.CallAt(now)
			elseif phase == 1 and (moment == "Try" or moment == "Close") and now >= start + ANSWER_AT then
				phase = 2
				vide.batch(function()
					state.Answer(moment)
					state.GoneAt(now)
				end)
			elseif phase == 1 and moment == "Lapse" and now >= shownAt + Toast.LAPSE_SECONDS then
				phase = 2
				vide.batch(function()
					state.Answer("Aside")
					state.GoneAt(now)
				end)
			end
		end)
		local gui = Toast.Build(state, {
			Try = function() end,
			Close = function() end,
		})
		local root = vide.create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			vide.create("ImageLabel")({
				Name = "Backdrop",
				Size = UDim2.fromScale(1, 1),
				Image = ROOT .. "stalltip/backdrop/render.png",
				ScaleType = Enum.ScaleType.Crop,
				Visible = props.controls.Backdrop() == "Bright",
				ZIndex = 0,
			}),
		})
		for _, child in gui:GetChildren() do
			child.Parent = root
		end
		gui:Destroy()
		root.Destroying:Connect(function()
			connection:Disconnect()
		end)
		swapImages(root)
		return root
	end,
}
