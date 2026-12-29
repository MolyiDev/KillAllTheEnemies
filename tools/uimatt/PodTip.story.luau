-- The tip over a rest's drop pod while its EXTRACT prompt is up (RestController.ChoiceTip, drawn by the HUD's relic tip),
-- with the game's own words (RestController/Panel). For rur:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/PodTip.story.luau --viewport 1920x1080 --scale 1 --time 1.5 \
--     --controls '{"Moment": "Early"}' --dir <out>
-- Moments: Early (the run's mission not done: MISSION NOT DONE under the line, a squad of two), Solo (the same alone),
-- Done (the mission done or none: no warning), Finish (Early, the mission done 0.8 s in: the warning goes), Stay (KEEP
-- GOING at the lever, the mission done: what dying loses), Deep and Last (the same after wave 20 and after wave 100:
-- what staying brings and pays, DeepCore).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
if not ReplicatedStorage:FindFirstChild("JABBY_REMOTES") then
	local folder = Instance.new("Folder")
	folder.Name = "JABBY_REMOTES"
	folder.Parent = ReplicatedStorage
end
local vide = require(ReplicatedStorage.Packages.vide)
local escapeWords = require(StarterPlayer.StarterPlayerScripts.Client.Utils.escapeWords)
local Relics = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController.Relics)
local RestPanel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.RestController.Panel)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)

local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local RENDERED = ROOT .. "rendered/"
local BACKDROP = ROOT .. "stalltip/backdrop/render.png"
local SWAPS: { [string]: string } = {
	["rbxassetid://85673167496481"] = RENDERED .. "Pictures1.png",
	["rbxassetid://103977304531430"] = RENDERED .. "Pictures2.png",
	["rbxassetid://81313763264652"] = RENDERED .. "Pictures3.png",
	["rbxassetid://97937910191948"] = RENDERED .. "Pictures4.png",
	["rbxassetid://91545896495335"] = RENDERED .. "Pictures5.png",
	["rbxassetid://124492245905449"] = RENDERED .. "Pictures7.png",
	["rbxassetid://84093583395783"] = RENDERED .. "Pictures6.png",
	["rbxassetid://110939464584434"] = RENDERED .. "Pictures8.png",
	["rbxassetid://71967892150721"] = RENDERED .. "Pictures9.png",
	["rbxassetid://106001678436389"] = RENDERED .. "Pictures10.png",
	["rbxassetid://94213135048917"] = RENDERED .. "Pictures11.png",
	["rbxassetid://73715466579800"] = RENDERED .. "Pictures12.png",
	["rbxassetid://80030088780804"] = RENDERED .. "Pictures13.png",
	["rbxassetid://72418632004776"] = RENDERED .. "Pictures14.png",
	["rbxassetid://94728833857317"] = RENDERED .. "Pictures15.png",
	["rbxassetid://121447225157294"] = RENDERED .. "Pictures16.png",
	["rbxassetid://122625634773757"] = RENDERED .. "Pictures17.png",
	["rbxassetid://73951815601084"] = RENDERED .. "Pictures18.png",
	["rbxassetid://134861248750456"] = RENDERED .. "Pictures19.png",
	["rbxassetid://87763500382864"] = RENDERED .. "Pictures20.png",
	["rbxassetid://108850650796149"] = RENDERED .. "Pictures21.png",
	["rbxassetid://74542517321175"] = RENDERED .. "Pictures22.png",
	["rbxassetid://70483376711172"] = RENDERED .. "Pictures23.png",
	["rbxassetid://118086943966427"] = RENDERED .. "Pictures24.png",
	["rbxassetid://107276802797029"] = RENDERED .. "Pictures25.png",
	["rbxassetid://118417306332909"] = RENDERED .. "Pictures26.png",
	["rbxassetid://125849709889551"] = RENDERED .. "Pictures27.png",
	["rbxassetid://114120935242675"] = RENDERED .. "Pictures28.png",
	["rbxassetid://134125407778272"] = RENDERED .. "Pictures29.png",
	["rbxassetid://125477601436109"] = RENDERED .. "Pictures30.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local function apply()
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
		apply()
		instance:GetPropertyChangedSignal("Image"):Connect(apply)
	end
	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

return {
	vide = vide,
	controls = {
		Moment = { "Early", "Solo", "Done", "Finish", "Stay", "Deep", "Last", "Escape" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local stage = Instance.new("ImageLabel")
		stage.Name = "Stage"
		stage.Size = UDim2.fromScale(1, 1)
		stage.Image = BACKDROP
		stage.BorderSizePixel = 0
		swapImages(stage)

		local isStay = moment == "Stay" or moment == "Deep" or moment == "Last"
		local isEarly = source(moment ~= "Done" and moment ~= "Escape" and not isStay)
		escapeWords.IsOn = moment == "Deep" or moment == "Last" or moment == "Escape"
		local comes = if moment == "Deep" then 1 elseif moment == "Last" then 5 else 0
		if moment == "Finish" then task.delay(0.8, isEarly, false) end
		local bosses = 1
		local tip = Relics.Tip({
			Scale = function()
				return 1
			end,
			Relic = function()
				return nil
			end,
			Info = function()
				local early = isEarly()
				local choice = if isStay then RestCore.EChoices.Continue else RestCore.EChoices.Extract
				local title, accent, line, danger =
					RestPanel.Option(choice, bosses, if early or isStay then 100 else 0, comes, 450)
				return {
					Title = title,
					Tag = if comes == 5 then "NEXT POD" elseif isStay then "NEXT BOSS" else "HOME",
					Accent = accent,
					IsInk = false,
					Line = line,
					Warning = if early then "MISSION NOT DONE" else danger,
					Foot = if moment == "Solo"
						then ""
						else Translate.F("{count} OF {total} CHOSE THIS", { count = 1, total = 2 }),
				} :: any
			end,
			Copies = function()
				return 1
			end,
			Foot = function()
				return if moment == "Solo" then "" else "1 OF 2 CHOSE THIS"
			end,
			CanDrop = function()
				return false
			end,
			Shown = function()
				return 1
			end,
		}, {})
		tip.AnchorPoint = Vector2.new(0.5, 1)
		tip.Position = UDim2.fromOffset(960, 560)
		tip.Parent = stage
		return stage
	end,
}
