-- Three head tags with fixed figures, for rur, side by side at their size in px:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/HeadTag.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 --dir <out>
-- Moment: Rest, Arrive (each dealt in, counting up), LevelUp, Kills (a run's kills added), Wave (a new best wave), Vip
-- (the middle one buys it), Donate (the middle one gives its first, then climbs a tier), Sweep (the light at rest), Class
-- (each picks another class), Title (each puts on another title), TitleOff (the first takes its title off), Hardest (the hardest achievements' titles on); each plays MOMENT_AT seconds in, on every tag. The
-- left one wears VIP and the smallest donor's bill, the right one the biggest's.
-- In the game each is drawn in a BillboardGui, scaled to it. The group-owned images 403 offline, so they are swapped
-- for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local RunService = game:GetService("RunService")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Tag = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HeadTagController.Tag)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)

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
	[Icons.Pictures.Shard.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.Pictures.ClassLich.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures7.png",
	[Icons.MEDAL] = ROOT .. "Medal.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
-- The gloss faces' baked atlas pages.
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end

-- The three tags' middles, and their figures.
local TAGS = {
	{
		At = Vector2.new(330, 400),
		Name = "Renkamens",
		Level = 9,
		Kills = 2140,
		BestWave = 23,
		Title = 2,
		Next = 16,
		Class = 1,
		NextClass = 4,
	},
	{
		At = Vector2.new(960, 400),
		Name = "TurboTaco",
		Level = 24,
		Kills = 48210,
		BestWave = 61,
		Title = 35,
		Next = 31,
		Class = 2,
		NextClass = 5,
	},
	{
		At = Vector2.new(1590, 400),
		Name = "NitroNana",
		Level = 57,
		Kills = 1250400,
		BestWave = 152,
		Title = 36,
		Next = 0,
		Class = 3,
		NextClass = 6,
	},
}

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
			-- A picture changed after it is built (a donor's bill as its tier climbs) is swapped again.
			instance:GetPropertyChangedSignal("Image"):Connect(function()
				local changed = SWAPS[instance.Image]
				if changed then instance.Image = changed end
			end)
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
		Moment = {
			"Rest",
			"Marks",
			"Arrive",
			"LevelUp",
			"Kills",
			"Wave",
			"Vip",
			"Donate",
			"Sweep",
			"Class",
			"Title",
			"TitleOff",
			"Hardest",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		local clock = source(0)
		local clockStart = os.clock()
		local ticking = RunService.Heartbeat:Connect(function()
			clock(os.clock() - clockStart)
		end)
		local live = source(true)
		local tags = {}
		local frames = {}
		for index, spec in TAGS do
			local public = source({
				Level = spec.Level,
				ClassId = spec.Class,
				Kills = spec.Kills,
				BestWave = spec.BestWave,
				Gems = 0,
				Title = if moment == "Hardest" then 40 + index else spec.Title,
			})
			local isVip = source(index == 1)
			local donorTier = source(({ 1, 0, 6 })[index])
			-- "Marks": an owner's and a YouTuber's beside a plain VIP, the owner's come late, as Roblox answers.
			local marks = { false, NameMarksCore.OWNER, NameMarksCore.YOUTUBER }
			local worn = if moment == "Marks" then marks[index] or nil else nil
			local mark = source(if index == 2 then nil else worn)
			if index == 2 and worn then task.delay(0.4, mark, worn) end
			local tag = Tag.Build(spec.Name, public, isVip, mark, donorTier, clock, live)
			tags[index] = { Tag = tag, Public = public, IsVip = isVip, DonorTier = donorTier }
			frames[index] = create("Frame")({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(spec.At.X, spec.At.Y),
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
			Kills = function()
				change("Kills", 1340)
			end,
			Wave = function()
				change("BestWave", 4)
			end,
			Vip = function()
				tags[2].IsVip(true)
			end,
			Donate = function()
				tags[2].DonorTier(3)
				task.delay(1.2, function()
					tags[2].DonorTier(4)
				end)
			end,
			Sweep = function()
				for _, entry in tags do
					entry.Tag.Sweep()
				end
			end,
			Class = function()
				for index, entry in tags do
					local figures = table.clone(entry.Public())
					figures.ClassId = TAGS[index].NextClass
					entry.Public(figures)
				end
			end,
			Title = function()
				for index, entry in tags do
					local figures = table.clone(entry.Public())
					figures.Title = TAGS[index].Next
					entry.Public(figures)
				end
			end,
			TitleOff = function()
				local figures = table.clone(tags[1].Public())
				figures.Title = 0
				tags[1].Public(figures)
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
		root.Destroying:Connect(function()
			ticking:Disconnect()
		end)
		return root
	end,
}
