-- The tip and the TAKE plate over a vase of the upgrade pod, drawn with the game's own pieces (the HUD's relic tip,
-- WorldPrompt's plate) where the game puts them by the film's own camera, on one flat colour: laid over the pod's film
-- by Assets/effects/upgradepod/show.sh, which writes what each pick's tip said (Spec: "x,y,z|title|tag|line|foot|prompt
-- x,y,z", from the film's log) and the camera (Camera: "eye|target|fov"). For rur, as StallTip.story is rendered.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
if not ReplicatedStorage:FindFirstChild("JABBY_REMOTES") then
	local folder = Instance.new("Folder")
	folder.Name = "JABBY_REMOTES"
	folder.Parent = ReplicatedStorage
end
local vide = require(ReplicatedStorage.Packages.vide)
local Relics = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController.Relics)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)

local create = vide.create
local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local RENDERED = ROOT .. "rendered/"
local SWAPS: { [string]: string } = {
	["rbxassetid://121967489305929"] = RENDERED .. "Pictures1.png",
	["rbxassetid://103977304531430"] = RENDERED .. "Pictures2.png",
	["rbxassetid://120452785674769"] = RENDERED .. "Pictures3.png",
	["rbxassetid://97937910191948"] = RENDERED .. "Pictures4.png",
	["rbxassetid://91545896495335"] = RENDERED .. "Pictures5.png",
	["rbxassetid://124492245905449"] = RENDERED .. "Pictures7.png",
	["rbxassetid://84093583395783"] = RENDERED .. "Pictures6.png",
	["rbxassetid://110939464584434"] = RENDERED .. "Pictures8.png",
	["rbxassetid://123382832179720"] = RENDERED .. "Pictures9.png",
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

local VIEW = Vector2.new(1920, 1080)
local PLATE_HEIGHT = 100
local UNDER_GAP = 12
local NEAR_GAP = 10
local PROMPT_AROUND = 0.2

local function numbersOf(text: string): { number }
	local list = {}
	for _, one in string.split(text, ",") do
		table.insert(list, tonumber(one) :: number)
	end
	return list
end

local function vectorOf(text: string): Vector3
	return Vector3.new(table.unpack(numbersOf(text)))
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
		Spec = "0,9,-7|FIRE RATE|LEGENDARY|Shoot 68% faster|LV 3, HOT +1|0,2.7,-7.5",
		Camera = "12.3,9,18.6|1.6,5.6,2|62",
		Ground = "000000",
		Held = 0,
	},
	story = function(props)
		local spec = string.split(props.controls.Spec(), "|")
		local lens = string.split(props.controls.Camera(), "|")
		local camera = CFrame.lookAt(vectorOf(lens[1]), vectorOf(lens[2]))
		local focal = (VIEW.Y / 2) / math.tan(math.rad(tonumber(lens[3]) :: number) / 2)
		local function project(at: Vector3): Vector2
			local here = camera:PointToObjectSpace(at)
			return Vector2.new(VIEW.X / 2 - here.X / here.Z * focal, VIEW.Y / 2 + here.Y / here.Z * focal)
		end
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex(props.controls.Ground()),
			BorderSizePixel = 0,
		})
		swapImages(stage)

		local title, tag, line, foot = spec[2], spec[3], spec[4], spec[5]
		local look = Theme.Rarities.Common
		for _, one in Theme.RaritiesByNumber do
			if one.Text == tag then look = one end
		end
		local now = source(os.clock())
		local tl = WorldPrompt.Timeline(now)
		tl.Arrive(os.clock() - 5)
		local held = props.controls.Held()
		if held > 0 then tl.Hold(os.clock() - held, 1) end
		local plate = WorldPrompt.Plate({
			Title = "TAKE",
			Sub = title,
			Key = Enum.KeyCode.F,
			PadKey = Enum.KeyCode.ButtonL3,
			WordsWidth = WorldPrompt.Measure("TAKE", title),
			Hold = function() end,
		}, tl)
		local under = project(vectorOf(spec[6]) - Vector3.yAxis * PROMPT_AROUND)
		plate.Position = UDim2.fromOffset(math.round(under.X), math.round(under.Y + UNDER_GAP + PLATE_HEIGHT / 2))
		plate.Parent = stage

		local tip = Relics.Tip({
			Scale = function()
				return 1
			end,
			Relic = function()
				return nil
			end,
			Info = function()
				return { Title = title, Tag = tag, Accent = look.Accent, IsInk = look.IsInk, Line = line, Foot = foot }
			end,
			Copies = function()
				return 1
			end,
			Foot = function()
				return foot
			end,
			CanDrop = function()
				return false
			end,
			Shown = function()
				return 1
			end,
		}, {})
		local at = project(vectorOf(spec[1]))
		tip.AnchorPoint = Vector2.new(0.5, 1)
		tip.Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y - NEAR_GAP + Relics.TIP_PAD))
		tip.Parent = stage
		return stage
	end,
}
