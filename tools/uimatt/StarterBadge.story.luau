-- An offer's badge on the right of the lobby (StarterPackController/Badge) with a fixed state, for rur; filmed on the lobby
-- by Assets/ui/starter_badge/scenes.py, the bundles' by Assets/ui/rendered/bundles/film.py.
-- Offer: the Starter Pack, or a bundle, which has a price and no clock (its atlas read from its file).
-- Moment: Rest, Enter (bursts in 0.2 s in), Call (its call 0.3 s in), Hand (for --actions: the pointer's hover and
-- press answer as in the game), End (its last 4 seconds, then gone), Last (its last ten seconds, then gone), Aside (a
-- screen opening over the lobby at 0.4 s, shut at 1.2). LastDay: under a day left. NoClock: the Starter Pack before the
-- first match, its price in its time's place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Badge = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.StarterPackController.Badge)
local Looks = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.StarterPackController.Looks)

local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Looks.StarterPack.Image] = ROOT .. "rendered/starter_layers.png",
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

-- Each bundle's atlas (bundles/layers.py).
local ATLASES = {
	MinotaurBundle = "minotaur",
	LichBundle = "lich",
	GargoyleBundle = "gargoyle",
	BogMonsterBundle = "mandrake",
	WitchBundle = "witch",
	SharkLauncher = "shark",
	ArsenalBundle = "arsenal",
}

local FULL = 4 * 86400 + 23 * 3600 + 59 * 60 + 12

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
		Offer = {
			"StarterPack",
			"MinotaurBundle",
			"LichBundle",
			"GargoyleBundle",
			"BogMonsterBundle",
			"WitchBundle",
			"SharkLauncher",
			"ArsenalBundle",
		},
		Moment = { "Rest", "Enter", "Call", "Hand", "End", "Last", "Aside" },
		LastDay = false,
		NoClock = false,
	},
	story = function(props)
		local offer = ShopCore.ByName[props.controls.Offer()]
		local atlas = ATLASES[offer.Name]
		local look = table.clone(Looks[offer.Name])
		if atlas then look.Image = `{ROOT}rendered/bundle_layers_{atlas}.png` end
		local moment = props.controls.Moment()
		local start = UiClock.Now()
		local isEnding = moment == "End" or moment == "Last"
		local from = if moment == "End"
			then 3.6
			elseif moment == "Last" then 10.6
			elseif props.controls.LastDay() then 5 * 3600 + 754
			else FULL
		local away = source(0)
		local state = {
			Scale = source(1),
			RightMargin = source(nil),
			Now = source(start),
			Idle = source(start),
			Away = away,
			ShownAt = source(if moment == "Enter" then start + 0.2 else -1000),
			CallAt = source(if moment == "Call" then start + 0.3 else -math.huge),
			FlickAt = source(-math.huge),
			PressedAt = source(-math.huge),
			EndedAt = source(math.huge),
			Left = source(math.ceil(from)),
			Robux = if atlas or props.controls.NoClock() then source(offer.Robux) else nil,
			Percent = math.floor(ShopCore.Saving(offer) * 100),
		}
		local connection = RunService.Heartbeat:Connect(function()
			local now = UiClock.Now()
			local since = now - start
			state.Now(now)
			state.Idle(now)
			local left = math.max(0, math.ceil(from - since))
			if left ~= state.Left() then state.Left(left) end
			if isEnding and since >= from and state.EndedAt() == math.huge then state.EndedAt(now) end
			if moment == "Aside" then
				away(
					if since < 1.2
						then Motion.Accelerate(Motion.Progress(since, 0.4, 0.22))
						else 1 - Motion.Decelerate(Motion.Progress(since, 1.2, 0.4))
				)
			end
		end)

		local badge = Badge.Build(state, {
			Hover = function()
				local now = UiClock.Now()
				if now >= state.FlickAt() + Badge.FLICK_SECONDS then state.FlickAt(now) end
			end,
			Press = function()
				state.PressedAt(UiClock.Now())
			end,
		}, look)
		local root = vide.create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			badge,
		})
		root.Destroying:Connect(function()
			connection:Disconnect()
		end)
		swapImages(root)
		return root
	end,
}
