-- The SHOP theatre's surfaces (TheatreController/Screens) laid flat on the screen, for rur: the marquee across the top
-- and the hologram under it, each at its surface's own canvas (60 px a stud, tools/lobby/theatre.py's sizes) scaled to
-- fit, over a stand-in of the glass.
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Theatre.story.luau --viewport 1920x1080 --scale 1 --background 40,44,58 --time 2 \
--     --controls '{"Moment": "MinotaurBundle"}' --dir <out>
-- Moment: MinotaurBundle, SharkLauncher (owned: SharkLauncherOwned; the sound on: MinotaurHeard).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Backdrop = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Backdrop)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Parts)
local Screens = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TheatreController.Screens)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)

local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = ROOT .. "rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = ROOT .. "rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = ROOT .. "rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = ROOT .. "rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = ROOT .. "rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = ROOT .. "rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = ROOT .. "rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = ROOT .. "rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = ROOT .. "rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = ROOT .. "rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = ROOT .. "rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = ROOT .. "rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = ROOT .. "rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = ROOT .. "rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = ROOT .. "rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = ROOT .. "rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = ROOT .. "rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = ROOT .. "rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = ROOT .. "rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
local BACKDROPS = ROOT .. "shop/backdrops/"
local BACKDROP_FILES = {
	Glow = "glow_soft.png",
	Rays = "rays.png",
	Sight = "sight.png",
	Bolted = "tex_bolted.png",
	Bricks = "tex_bricks.png",
	Tread = "tex_tread.png",
	Dots = "dots.png",
	Glint = "glint.png",
	SeaCaustics = "sea_caustics.png",
	SeaShafts = "sea_shafts.png",
	SeaWaves = "sea_waves.png",
	SeaSilhouette = "sea_silhouette.png",
	SeaTeeth = "sea_teeth.png",
}
for key, file in BACKDROP_FILES do
	Backdrop.IMAGES[key] = BACKDROPS .. file
end
-- The surfaces' faces, in studs (tools/lobby/theatre.py: Marquee.Face, Hologram).
local MARQUEE = Vector2.new(45.55, 2.39)
local HOLOGRAM = Vector2.new(22.2, 11.519)
local PX = 60

local faces: Screens.TFaces = {
	Face = function(name: string, size: Vector2, center: Vector2, isActive: () -> boolean): { Instance }
		local offer = ShopCore.ByName[name]
		local look = Parts.LOOKS[name]
		if not offer or not look then return {} end
		return Backdrop.Build({
			Look = "Themes",
			Offer = name,
			Section = offer.Section,
			Accent = function()
				return look.Accent
			end,
			Size = size,
			Edge = 0,
			Shown = function()
				return 1
			end,
			IsActive = isActive,
			Center = center,
			IsCentered = true,
		})
	end,
	LookOf = function(name: string)
		return Parts.LOOKS[name]
	end,
}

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

local function part(name: string, size: Vector2, parent: Instance): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = Vector3.new(size.X, size.Y, 0.06)
	made.Parent = parent
	return made
end

-- A surface's frames laid on the screen at its canvas size, scaled by `scale`, its top left at `at`.
local function lay(surface: SurfaceGui, root: Frame, at: Vector2, scale: number)
	local holder = Instance.new("Frame")
	holder.Name = surface.Name
	holder.Position = UDim2.fromOffset(at.X, at.Y)
	holder.Size = UDim2.fromOffset(surface.CanvasSize.X, surface.CanvasSize.Y)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	local uiScale = Instance.new("UIScale")
	uiScale.Scale = scale
	uiScale.Parent = holder
	for _, child in surface:GetChildren() do
		child.Parent = holder
	end
	holder.Parent = root
end

return {
	vide = vide,
	controls = {
		Moment = { "MinotaurBundle", "SharkLauncher", "SharkLauncherOwned", "MinotaurHeard" },
	},
	story = function(props)
		local pick = props.controls.Moment()
		local offer = if string.find(pick, "Shark") then "SharkLauncher" else "MinotaurBundle"
		local look = Parts.LOOKS[offer]
		local state = Screens.NewState(2)
		state.Offer(offer)
		state.Accent(if look then look.Accent else Color3.new(1, 1, 1))
		state.ChangedAt(UiClock.Now() - 5)
		state.IsOwned(pick == "SharkLauncherOwned")
		state.IsMuted(pick ~= "MinotaurHeard")
		state.Index(if offer == "SharkLauncher" then 2 else 1)
		state.IsActive(true)
		state.Now(UiClock.Now())

		local model = Instance.new("Model")
		local marquee = Instance.new("Model")
		marquee.Name = "Marquee"
		marquee.Parent = model
		part("Face", MARQUEE, marquee)
		part("Hologram", HOLOGRAM, model)
		local folder = Instance.new("Folder")
		local noop = function() end
		Screens.Mount(model, folder, state, { Previous = noop, Next = noop, Buy = noop, ToggleSound = noop }, faces)

		local root = create("Frame")({
			Name = "Theatre",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			-- The glass behind the hologram: the case's dark seen through it.
			create("Frame")({
				Name = "Glass",
				Position = UDim2.fromOffset(960 - HOLOGRAM.X * PX * 0.62 / 2, 250),
				Size = UDim2.fromOffset(HOLOGRAM.X * PX * 0.62, HOLOGRAM.Y * PX * 0.62),
				BackgroundColor3 = Color3.fromRGB(30, 32, 40),
				BorderSizePixel = 0,
			}),
		})
		local marqueeScale = 1880 / (MARQUEE.X * PX)
		for _, surface in folder:GetChildren() do
			if surface.Name == "TheatreMarquee" then
				lay(surface :: SurfaceGui, root, Vector2.new(20, 60), marqueeScale)
			elseif surface.Name == "TheatreHologram" then
				lay(surface :: SurfaceGui, root, Vector2.new(960 - HOLOGRAM.X * PX * 0.62 / 2, 250), 0.62)
			end
		end
		local connection = RunService.Heartbeat:Connect(function()
			state.Now(UiClock.Now())
		end)
		root.Destroying:Connect(function()
			connection:Disconnect()
		end)

		swapImages(root)
		return root
	end,
}
