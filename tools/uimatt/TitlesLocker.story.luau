-- The cosmetics locker's TITLES section alone (its rail and its panel, the game's own Locker/Rail and Locker/Titles),
-- with a fixed state, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/TitlesLocker.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Titles"}' --dir <out>
-- Moment: Titles (eleven owned, two of them NEW, Legend worn), Wear (Riptide worn 0.4 s in: the head lights it, its
-- row punches), Scrolled (the list scrolled to its Epic rows), Bottom (to its end), Redeal (scrolled, the section
-- picked again 0.4 s in: the rows on show grow in from the first one in the window). The title over the head stands
-- left of the panel, where the stage's avatar would be.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local TitlesController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TitlesController)
local Bits = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Locker.Bits)
local Rail = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Locker.Rail)
local Titles = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Locker.Titles)
local dressingRoom = require(StarterPlayer.StarterPlayerScripts.Client.Utils.dressingRoom)

local create = vide.create
local source = vide.source
local Layout = Bits.Layout

local MOMENT_AT = 0.4
local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
local PICTURES = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures"
local SWAPS = {
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.MEDAL] = ROOT .. "Medal.png",
}
for page, picture in
	{ "Gem", "Potion", "Pointer", "UpArrow", "SurvivorVest", "BossSigil", "PassiveDoom", "AuraLichWhite", "WaveTally" }
do
	SWAPS[Icons.Pictures[picture].Image] = `{PICTURES}{page}.png`
end
for page, picture in
	{
		[10] = "MeteorCrystal",
		[11] = "RelicGolemPebble",
		[12] = "RelicHuntersTally",
		[13] = "WeaponBoombox",
		[14] = "WeaponLaserCannon",
		[15] = "WeaponUmp45",
		[16] = "PassiveSceneStoneHeart",
		[17] = "EnemySlammerSilhouette",
		[18] = "LookWitchHat",
	}
do
	SWAPS[Icons.Pictures[picture].Image] = `{PICTURES}{page}.png`
end

-- The gloss faces' baked atlas pages.
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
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

local function noop() end

return {
	vide = vide,
	controls = {
		Moment = { "Titles", "Wear", "Scrolled", "Bottom", "Redeal", "Hardest" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		-- No room in a story: the title over the head comes back to be placed here.
		dressingRoom.IsUsed = false
		local at = UiClock.Now() + MOMENT_AT

		local owned, seen, progress = {}, {}, {}
		for index, entry in TitlesCore.TITLES do
			local target = TitlesCore.TargetOf(entry)
			local isOwned = if moment == "Hardest"
				then entry.Look.Crest ~= nil
				else table.find({ 1, 2, 3, 4, 5, 6, 11, 16, 25, 32, 37 }, entry.Id) ~= nil
			progress[index] = if isOwned then target else math.floor(target * ((index * 37) % 90) / 100)
			if isOwned then
				owned[entry.Id] = true
				if entry.Id ~= 32 and entry.Id ~= 37 then seen[entry.Id] = true end
			end
		end
		vide.batch(function()
			TitlesController.State.Owned(owned)
			TitlesController.State.Seen(seen)
			TitlesController.State.Progress(progress)
			TitlesController.State.Worn(if moment == "Hardest" then 41 else 25)
			TitlesController.State.IsLoaded(true)
		end)

		local state = setmetatable({
			Now = source(UiClock.Now()),
			IsShown = source(true),
			ShownAt = source(-math.huge),
			GuideStage = source(0),
			ExitAway = source(0),
			IsHowToOpen = source(false),
			HowToAt = source(-math.huge),
			HowToShownAt = source(-math.huge),
			IsByScreen = source(false),
			Mode = source("Cosmetics"),
			ModeAt = source(-math.huge),
			Section = source("Titles"),
			SectionAt = source(-math.huge),
			IsScreenUp = source(true),
			RefusedAt = source(-math.huge),
		}, {
			-- Any other field: a source standing at nothing.
			__index = function(self, key)
				local value = source(nil)
				rawset(self, key, value)
				return value
			end,
		})
		local actions = setmetatable({ Stir = noop }, {
			__index = function()
				return noop
			end,
		})

		local panelHeight = function(): number
			return Layout.PANEL_SIZE.Y
		end
		local section, head = Titles.Build(state :: any, actions :: any, panelHeight)
		local panel = Components.Panel({ Tall = true, Brackets = true, BracketLength = Layout.BRACKET_LENGTH }, {
			Name = "Panel",
			Position = UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y),
			Size = UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y),
			section,
		})
		if head then
			head.AnchorPoint = Vector2.new(0.5, 0.5)
			head.Position = UDim2.fromOffset(Layout.PANEL.X - 480, 300)
		end

		local isDone = false
		local connection = RunService.Heartbeat:Connect(function()
			local now = UiClock.Now()
			state.Now(now)
			if isDone or now < at then return end
			isDone = true
			if moment == "Redeal" then state.SectionAt(now) end
			if moment == "Wear" then
				vide.batch(function()
					TitlesController.State.Worn(37)
					TitlesController.State.WornAt(now)
				end)
			end
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Rail.Build(state :: any, actions :: any),
			panel,
			head,
		})
		if moment == "Scrolled" or moment == "Bottom" or moment == "Redeal" then
			task.defer(function()
				local window = root:FindFirstChild("TitleRows", true)
				local frame = if window then window:FindFirstChildWhichIsA("ScrollingFrame", true) else nil
				if window and window:IsA("ScrollingFrame") then frame = window end
				if frame then frame.CanvasPosition = Vector2.new(0, if moment == "Bottom" then 99999 else 1700) end
			end)
		end
		root.Destroying:Connect(function()
			connection:Disconnect()
		end)
		swapImages(root)
		return root
	end,
}
