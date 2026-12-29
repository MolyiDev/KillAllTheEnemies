-- The lobby's results with a fixed state, for rur to render beside the designer's Lobby Entering render
-- (Assets/ui/UIMatt/renders/18_Lobby_Entering.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/LobbyEntering.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest", "Squad": 2}' --dir <out>
-- Moment: Rest (everything landed, his numbers), Tutorial (the same of the tutorial's run, for the checks),
-- Gift (the same with the first gun waiting behind it), Picking (SHARE pressed on it: the two pictures; W the screen's width), Open (the
-- screen going up 0.2 s in, for `rur-native sequence`).
-- Squad: 1 to 4. Bought: true for a run something was bought in with Robux. Tutorial: the tutorial's run (with Squad 1).
-- Photo: what the button under the squad's photo says, on the tutorial's (landed, or landing with Moment Open).
-- Gift: the gun waiting behind the tutorial's, with GET IT under it; Charge: how full its button is, about to press itself.
-- With Moment Open, TakeAt: seconds after it opens its button is pressed; IsAuto: by itself, the light filling it first.
-- Touch: as a touch screen has it.
-- Arrow: the tutorial's arrow by LOBBY, landed. The stage behind is a still of the recovery bay
-- (Assets/models/Lobby/RecoveryBay/preview/stage.png, its film's last frame) with stand-ins for avatars.
-- rur reads the project file as plain JSON, so strip its comments into a copy first. The group-owned images 403
-- offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Arrow = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyTutorialController.Arrow)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Controller = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyEnteringController
local Header = require(Controller.Header)
local OffBoards = require(Controller.OffBoards)
local Photo = require(Controller.Photo)
local Squad = require(Controller.Squad)
local Stats = require(Controller.Stats)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local PhotoPicker = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PhotoPicker)
local SquadPrint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)

local source = vide.source
local create = vide.create
local Progress = Motion.Progress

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
	[SquadPrint.PICTURE] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/cinematics/photo/preview/picture.png",
	["rbxassetid://106376011376706"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/cinematics/photo/preview/scene_1.png",
	["rbxassetid://96920354818907"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/cinematics/photo/preview/scene_2.png",
	["rbxassetid://79776686776657"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/cinematics/photo/preview/scene_3.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
local MOMENT_AT = 0.2
-- A clock at rest, far past every gesture.
local REST_NOW = 1000

local NAMES = { "RENKAMENS", "TURBOTACO", "NITRONANA", "BLOCKHEAD" }
local KILLS = { 1012, 1001, 640, 233 }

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

-- Where each slot's tag goes over the stage render (the bay's film, its bodies on Stage's spots, from Stage's camera): x,
-- y in px and the head's distance (studs), worked out from the same camera.
local HEADS = {
	Vector3.new(915, 481, 17.1),
	Vector3.new(604, 491, 21.1),
	Vector3.new(1239, 482, 20.8),
	Vector3.new(307, 481, 21.0),
}
local STAGE = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/Lobby/RecoveryBay/preview/stage.png"

local ACTIONS = {
	Close = function() end,
	OpenPicker = function() end,
	Take = function() end,
}

-- A plain body to stand in for the avatar in the photo, posed as Utils/squadFigure has it (which needs a running game).
local SKIN, SHIRT, TROUSERS = Color3.fromRGB(234, 184, 146), Color3.fromRGB(196, 62, 52), Color3.fromRGB(52, 74, 120)
local ROOT = CFrame.new(-1.75, 3, 1.2) * CFrame.Angles(0, math.pi, 0)
local LIMBS = {
	{ Vector3.new(2, 2, 1), SHIRT, CFrame.new(-0.05, 0.005, 0.02) * CFrame.Angles(0.0871, -0.0681, 0) },
	{ Vector3.one * 1.2, SKIN, CFrame.new(-0.035, 1.49, 0.21) * CFrame.Angles(0.2186, 0.3392, -0.0326) },
	{ Vector3.new(1, 2, 1), SKIN, CFrame.new(1.42, 1.02, 0.075) * CFrame.Angles(2.9751, 0.066, -0.052) },
	{ Vector3.new(1, 2, 1), SKIN, CFrame.new(-1.702, 0.24, 0.008) * CFrame.Angles(-0.2056, -0.0652, -0.4002) },
	{ Vector3.new(1, 2, 1), TROUSERS, CFrame.new(0.601, -1.993, 0.057) * CFrame.Angles(-0.06, -0.0238, 0.0986) },
	{ Vector3.new(1, 2, 1), TROUSERS, CFrame.new(-0.53, -1.999, -0.019) * CFrame.Angles(0.02, -0.0238, -0.0295) },
}

local function standIn(): Model
	local body = Instance.new("Model")
	for _, limb in LIMBS do
		local part = Instance.new("Part")
		part.Size = limb[1]
		part.Color = limb[2]
		part.CFrame = ROOT * limb[3]
		part.Parent = body
	end
	return body
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Open", "Tutorial", "Gift", "Picking" },
		Squad = 2,
		-- Something bought with Robux in the run: OFF THE LEADERBOARDS at the bottom left.
		Bought = false,
		Tutorial = false,
		Arrow = false,
		Photo = { "Share", "Save" },
		-- The tutorial's waves counted (TutorialCore.COUNTS_WAVES): a card more.
		Counted = false,
		Gift = false,
		Charge = 0,
		TakeAt = 0,
		IsAuto = false,
		-- With Gift: its button lit in the dark from this many seconds in (LobbyTutorialController.lightGift), 0 for never.
		LitAt = 0,
		Touch = false,
		W = 1920,
	},
	story = function(props)
		local moment = props.controls.Moment()
		local size = math.clamp(math.floor(props.controls.Squad()), 1, 4)
		local isRest = moment ~= "Open"
		local isTutorial = moment == "Tutorial" or moment == "Gift" or moment == "Picking" or props.controls.Tutorial()
		local photo = if isTutorial then props.controls.Photo() else ""

		local squad = table.create(size)
		for index = 1, size do
			squad[index] =
				{ UserId = index, Name = NAMES[index], ClassId = 1, Kills = if isTutorial then 34 else KILLS[index] }
		end

		local slots, turns, mvp = Squad.Arrange(squad)
		local members = table.create(size)
		for index, entry in squad do
			members[index] = {
				UserId = entry.UserId,
				Name = entry.Name,
				ClassId = entry.ClassId,
				Kills = entry.Kills,
				IsMvp = index == mvp,
				Slot = slots[index],
				Order = turns[index],
				Avatar = source(nil),
				LoadedAt = source(-math.huge),
				HeadAt = source(HEADS[slots[index]]),
				InfoWidth = source(0),
			}
		end

		-- His numbers where ours have the same thing: wave 21, 2,013 kills, 13:40, 7,505 Gems of 16,365, LV 8.
		local state = {
			Scale = source(1),
			Width = source(1920),
			Now = source(if isRest then REST_NOW else os.clock()),
			IsOpen = source(true),
			ToggledAt = source(if isRest then 0 else os.clock() + MOMENT_AT),
			Record = source({
				MapName = "Baseplate",
				Wave = if not isTutorial then 21 elseif props.controls.Counted() then 20 else 0,
				BestWaveBefore = if isTutorial then 0 else 18,
				Seconds = if isTutorial then 262 else 820,
				BestSecondsBefore = 700,
				Gems = 7505,
				BestGemsBefore = 5200,
				Kills = if isTutorial then 34 else 1001,
				BestKillsBefore = 1240,
				SquadKills = 2013,
				LevelBefore = 8,
				XpBefore = 30,
				XpWaves = 76,
				XpBosses = 4,
				Squad = squad,
				WasBought = if props.controls.Bought() then true else nil,
				TutorialGold = if isTutorial then 559 else nil,
			}),
			Members = source(members),
			TotalGems = source(16365),
			Figure = source(if photo ~= "" then standIn() else nil),
			PhotoAt = source(if photo == "" then math.huge elseif isRest then Photo.LANDS_AT else MOMENT_AT + 0.1),
			MayShare = source(photo ~= "Save"),
			Gift = source(if moment == "Gift" or props.controls.Gift() then LoadoutCore.ByName.Revolver else nil),
			GiftAt = source(0.95),
			TakenAt = source(math.huge),
			Charge = source(props.controls.Charge()),
		}
		if props.controls.Touch() then Pad.IsTouch(true) end

		if not isRest then
			RunService.Heartbeat:Connect(function()
				local now = os.clock()
				state.Now(now)
				local takeAt = props.controls.TakeAt()
				if takeAt <= 0 then return end
				if not state.IsOpen() then return end
				local up = now - state.ToggledAt()
				if props.controls.IsAuto() then state.Charge(math.clamp((up - takeAt + 3) / 3, 0, 1)) end
				if up >= takeAt and state.TakenAt() == math.huge then state.TakenAt(now) end
				if now - state.TakenAt() < 0.22 then return end
				vide.batch(function()
					state.IsOpen(false)
					state.ToggledAt(now)
				end)
			end)
		end

		local elapsed = vide.derive(function(): number
			return state.Now() - state.ToggledAt()
		end)
		local clock = {
			Elapsed = elapsed,
			Shown = function(): number
				if not state.IsOpen() then return ScreenMotion.Shown(false, elapsed()) end
				return Motion.Out(Progress(elapsed(), 0, 0.35))
			end,
			Since = function(delay: number, seconds: number): number
				if not state.IsOpen() then return 1 end
				return Progress(elapsed(), delay, seconds)
			end,
		}

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			create("ImageLabel")({
				Name = "Stage",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = STAGE,
				ZIndex = 0,
			}),
			create("Frame")({
				Name = "Dim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(),
				BackgroundTransparency = 0.85,
				BorderSizePixel = 0,
				ZIndex = 0,
			}),
			Squad.Build(state, clock),
			Header.Build(state, clock),
			Stats.Build(state, clock, ACTIONS),
			OffBoards.Build(state, clock),
			Photo.Build(state, clock, ACTIONS),
			if moment == "Picking"
				then create("Frame")({
					Name = "PhotoPicker",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 20,
					PhotoPicker.Build({
						IsOpen = function()
							return true
						end,
						Elapsed = elapsed,
						Width = props.controls.W,
						MayShare = state.MayShare,
						Figure = state.Figure,
						Pick = function() end,
						Close = function() end,
					}),
				})
				else nil,
		})
		swapImages(root)
		local litAt = props.controls.LitAt()
		if litAt > 0 then
			local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
			local light = Spotlight.New(52)
			local overlay = create("Frame")({
				Name = "Spotlight",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 50,
				Parent = root,
			})
			for _, child in playerGui:WaitForChild("Spotlight"):GetChildren() do
				child.Parent = overlay
			end
			playerGui.Spotlight.ChildAdded:Connect(function(child)
				child.Parent = overlay
			end)
			task.delay(litAt, function()
				light.Focus(root:FindFirstChild("Lobby", true) :: GuiObject, Theme.Palette.Green, {
					Word = "GET YOUR FREE WEAPON",
					Clear = 125,
				}, nil, 0.1)
				Arrow.Beside(53, root:FindFirstChild("Lobby", true), Theme.Palette.Green)
				local holder = playerGui.TutorialArrow:FindFirstChild("Arrow")
				holder.ZIndex = 60
				holder.Parent = root
			end)
			task.delay(litAt + 1.7, light.Leave)
		end
		if props.controls.Arrow() then
			task.defer(function()
				local button = root:FindFirstChild("Lobby", true)
				Arrow.Beside(53, button, Theme.Palette.Green)
				-- rur draws nothing of PlayerGui: its piece is moved onto the story, whose px are the screen's.
				local holder = game:GetService("Players").LocalPlayer.PlayerGui.TutorialArrow:FindFirstChild("Arrow")
				holder.ZIndex = 20
				holder.Parent = root
			end)
		end
		return root
	end,
}
