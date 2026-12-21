-- The free trial's toast (TrialsController/Toast) with a fixed state, for rur:
--   rur-native sequence --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/TrialToast.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 \
--     --from 0 --to 3 --fps 30 --controls '{"Moment": "Enter"}' --dir <out>
-- Moment: Enter (comes in 0.2 s in), Call (the light crossing TRY 1.6 s in), Try (TRY pressed 1.8 s in: it lifts
-- away), Close (the X 1.8 s in), Lapse (its time running out 0.6 s in).
-- Size: Desk, Phone (the page scale a phone held sideways draws it at, a third).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Toast = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TrialsController.Toast)

local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SHOW_AT = 0.2
local ANSWER_AT = 1.8
local CALL_AT = 1.6
-- Every rendered picture page (Assets/ui/rendered/asset_ids.json).
local SWAPS = {
	["rbxassetid://121967489305929"] = ROOT .. "rendered/Pictures1.png",
	["rbxassetid://117255040886149"] = ROOT .. "rendered/Pictures2.png",
	["rbxassetid://120452785674769"] = ROOT .. "rendered/Pictures3.png",
	["rbxassetid://84372823898311"] = ROOT .. "rendered/Pictures4.png",
	["rbxassetid://137576137359805"] = ROOT .. "rendered/Pictures5.png",
	["rbxassetid://84093583395783"] = ROOT .. "rendered/Pictures6.png",
	["rbxassetid://124492245905449"] = ROOT .. "rendered/Pictures7.png",
	["rbxassetid://110939464584434"] = ROOT .. "rendered/Pictures8.png",
	["rbxassetid://123382832179720"] = ROOT .. "rendered/Pictures9.png",
	["rbxassetid://106001678436389"] = ROOT .. "rendered/Pictures10.png",
	["rbxassetid://94213135048917"] = ROOT .. "rendered/Pictures11.png",
	["rbxassetid://73715466579800"] = ROOT .. "rendered/Pictures12.png",
	["rbxassetid://80030088780804"] = ROOT .. "rendered/Pictures13.png",
	["rbxassetid://72418632004776"] = ROOT .. "rendered/Pictures14.png",
	["rbxassetid://94728833857317"] = ROOT .. "rendered/Pictures15.png",
	["rbxassetid://121447225157294"] = ROOT .. "rendered/Pictures16.png",
	["rbxassetid://122625634773757"] = ROOT .. "rendered/Pictures17.png",
	["rbxassetid://73951815601084"] = ROOT .. "rendered/Pictures18.png",
	["rbxassetid://134861248750456"] = ROOT .. "rendered/Pictures19.png",
	["rbxassetid://87763500382864"] = ROOT .. "rendered/Pictures20.png",
	["rbxassetid://108850650796149"] = ROOT .. "rendered/Pictures21.png",
	["rbxassetid://74542517321175"] = ROOT .. "rendered/Pictures22.png",
	["rbxassetid://70483376711172"] = ROOT .. "rendered/Pictures23.png",
	["rbxassetid://130520231991631"] = ROOT .. "rendered/Pictures24.png",
	["rbxassetid://91220899378421"] = ROOT .. "rendered/Pictures25.png",
	["rbxassetid://81364302867473"] = ROOT .. "rendered/Pictures26.png",
	["rbxassetid://106274802618206"] = ROOT .. "rendered/Pictures27.png",
	["rbxassetid://122951438714420"] = ROOT .. "rendered/Pictures28.png",
	["rbxassetid://136980880352305"] = ROOT .. "rendered/Pictures29.png",
	["rbxassetid://111646583803948"] = ROOT .. "rendered/Pictures30.png",
	["rbxassetid://71557606708291"] = ROOT .. "rendered/Pictures31.png",
	["rbxassetid://109872501300884"] = ROOT .. "rendered/Pictures32.png",
	["rbxassetid://131928580388528"] = ROOT .. "rendered/Pictures33.png",
	["rbxassetid://78635072684525"] = ROOT .. "rendered/Pictures34.png",
	["rbxassetid://112803821750913"] = ROOT .. "rendered/Pictures35.png",
	["rbxassetid://102247951479602"] = ROOT .. "rendered/Pictures36.png",
	["rbxassetid://95355472962562"] = ROOT .. "rendered/Pictures37.png",
	["rbxassetid://72779220358640"] = ROOT .. "rendered/Pictures38.png",
	["rbxassetid://123337707865289"] = ROOT .. "rendered/Pictures39.png",
	["rbxassetid://101098709408576"] = ROOT .. "rendered/Pictures40.png",
	["rbxassetid://130909373506694"] = ROOT .. "rendered/Pictures41.png",
	["rbxassetid://109286503302936"] = ROOT .. "rendered/Pictures42.png",
	["rbxassetid://122285910520372"] = ROOT .. "rendered/Pictures43.png",
	["rbxassetid://135277782888909"] = ROOT .. "rendered/Pictures44.png",
	["rbxassetid://74038240128332"] = ROOT .. "rendered/Pictures45.png",
	["rbxassetid://97872051579335"] = ROOT .. "rendered/Pictures46.png",
	["rbxassetid://78160854143210"] = ROOT .. "rendered/Pictures47.png",
	["rbxassetid://92656365779406"] = ROOT .. "rendered/Pictures48.png",
	["rbxassetid://135584391145210"] = ROOT .. "rendered/Pictures49.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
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
		Moment = { "Enter", "Call", "Try", "Close", "Lapse" },
		Size = { "Desk", "Phone" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = UiClock.Now()
		-- Lapse: shown long enough ago that its time runs out 0.6 s in.
		local shownAt = if moment == "Lapse" then start + 0.6 - Toast.LAPSE_SECONDS else -math.huge
		local state = {
			Scale = source(if props.controls.Size() == "Phone" then 1 / 3 else 1),
			Now = source(start),
			Look = source({ Title = "STYLE PASS", Picture = "StyleHat", Accent = Theme.Palette.Violet, Hours = 24 }),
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
