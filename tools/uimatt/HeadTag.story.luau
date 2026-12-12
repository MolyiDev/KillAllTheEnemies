-- Three head tags with fixed figures, for rur to render beside the designer's Player Head Tag render
-- (Assets/ui/UIMatt/renders/13_Player_Head_Tag.png, the same renderer and background), at his places and size:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/HeadTag.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 --dir <out>
-- Moment: Rest, Arrive (each dealt in, counting up), LevelUp, Trophy, Death, Vip (the middle one buys it), Sweep (the
-- light at rest); each plays MOMENT_AT seconds in, on every tag.
-- In the game each is drawn in a BillboardGui, scaled to it. The group-owned images 403 offline, so they are swapped
-- for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local RunService = game:GetService("RunService")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Tag = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HeadTagController.Tag)

local source = vide.source
local create = vide.create

local MOMENT_AT = 0.3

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
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- His three tags' corners, and their figures.
local TAGS = {
	{ At = Vector2.new(156, 296), Name = "Renkamens", Level = 9, Trophies = 21, Deaths = 7 },
	{ At = Vector2.new(736, 296), Name = "TurboTaco", Level = 24, Trophies = 88, Deaths = 31 },
	{ At = Vector2.new(1316, 296), Name = "NitroNana", Level = 57, Trophies = 240, Deaths = 64 },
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

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Arrive", "LevelUp", "Trophy", "Death", "Vip", "Sweep" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local room = (Tag.BOX.X - 448) / 2
		local tags = {}
		local frames = {}
		for index, spec in TAGS do
			local public = source({
				Level = spec.Level,
				ClassId = 1,
				Trophies = spec.Trophies,
				Deaths = spec.Deaths,
				Gems = 0,
			})
			local isVip = source(index == 1)
			local tag = Tag.Build(spec.Name, public, isVip)
			tags[index] = { Tag = tag, Public = public, IsVip = isVip }
			frames[index] = create("Frame")({
				Position = UDim2.fromOffset(spec.At.X - room, spec.At.Y - room),
				Size = UDim2.fromOffset(Tag.BOX.X, Tag.BOX.Y),
				BackgroundTransparency = 1,
				tag.Frame,
			})
		end

		-- Arrive deals in from nothing: hidden until it starts, as the billboard is off until then in the game.
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = moment ~= "Arrive",
			frames,
		})

		local function change(key: string, by: number)
			for _, entry in tags do
				local figures = table.clone(entry.Public())
				figures[key] += by
				entry.Public(figures)
			end
		end
		local steps = {
			Arrive = function()
				root.Visible = true
				for _, entry in tags do
					entry.Tag.Arrive(true)
				end
			end,
			LevelUp = function()
				change("Level", 1)
			end,
			Trophy = function()
				change("Trophies", 1)
			end,
			Death = function()
				change("Deaths", 1)
			end,
			Vip = function()
				tags[2].IsVip(true)
			end,
			Sweep = function()
				for _, entry in tags do
					entry.Tag.Sweep()
				end
			end,
		}
		local step = steps[moment]
		local start = os.clock()
		local connection
		connection = RunService.Heartbeat:Connect(function()
			if not step or os.clock() < start + MOMENT_AT then return end
			local current = step
			step = nil
			connection:Disconnect()
			current()
		end)

		swapImages(root)
		return root
	end,
}
