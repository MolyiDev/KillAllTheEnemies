-- The banner of what an admin sets loose (AbuseBanner), for rur to render as Admin.story is (its header has the command).
-- Moment: Disco, GemRain (a thing begun), Speech and LongSpeech (an announcement, one of the most letters), for `render`
-- at 1.5 s or `sequence` from 0. Under: what stands over it, its bottom edge in px (the boss's bar: 274 on a phone, 219
-- on a PC).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local AbuseBanner = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbuseBanner)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.Pictures.Megaphone.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures28.png",
	[Icons.Pictures.CritDamage.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures29.png",
	[Icons.Pictures.Horseshoe.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures30.png",
	[Icons.Pictures.Admin.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures27.png",
	[Icons.Pictures.WeaponBoomboxEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures20.png",
	[Icons.Pictures.WeaponFireballEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures21.png",
	[Icons.Pictures.WeaponLaserCannonEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures22.png",
	[Icons.Pictures.WeaponRocketLauncherEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures23.png",
	[Icons.Pictures.WeaponEyeBookEvenWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures26.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- The gloss faces' atlas pages are group-owned and 403 offline: without their files every baked face drew only its glow.
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local function take()
				local path = SWAPS[instance.Image]
				if path then instance.Image = path end
			end
			take()
			-- The picked card's picture and the pieces in the air change theirs.
			instance:GetPropertyChangedSignal("Image"):Connect(take)
		end
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function banner(title: string, text: string, isSpeech: boolean, icon: string, accent: Color3)
	return {
		Title = title,
		Text = text,
		IsSpeech = isSpeech,
		By = "Molyi",
		ById = 1,
		Icon = icon,
		Accent = accent,
		Seconds = 3.6,
	}
end

local BANNERS = {
	Disco = banner("DISCO TIME", "Everybody dance", false, EIcons.DiscoBall, Theme.Palette.Pink),
	GemRain = banner("IT'S RAINING GEMS", "They're all yours", false, EIcons.GemRain, Color3.fromRGB(80, 205, 255)),
	Speech = banner("MOLYI SAYS", "Boss fight in two minutes, get ready!", true, EIcons.Megaphone, Theme.Palette.Pink),
	LongSpeech = banner(
		"THEREALDRAGONSLAYER SAYS",
		"The new update is out tonight at eight, stay in the server and everybody here gets a free pack of Gems, tell friends now",
		true,
		EIcons.Megaphone,
		Theme.Palette.Pink
	),
}

return {
	vide = vide,
	controls = { Moment = { "Disco", "GemRain", "Speech", "LongSpeech" }, Under = 0 },
	story = function(props)
		local from = UiClock.Now() + 0.1
		local now = source(UiClock.Now())
		RunService.Heartbeat:Connect(function()
			now(UiClock.Now())
		end)
		local moment = props.controls.Moment()
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			AbuseBanner.Build(function()
				return BANNERS[moment]
			end, function()
				return from
			end, now, props.controls.Under),
		})
		swapImages(root)
		return root
	end,
}
