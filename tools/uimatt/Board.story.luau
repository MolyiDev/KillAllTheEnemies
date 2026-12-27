-- The board over a pad (LobbyController/Party/Board), drawn flat at its laid-out size for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Board.story.luau --viewport 600x420 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Waiting"}' --dir <out>
-- Moment: Waiting (Baseplate on Nightmare, 2 of 4, 11 s), Full (4 of 4, 3 s), Going (teleporting), Join (a third
-- player stepping on 0.2 s in), for `rur-native sequence`; Invite (an empty pad: the words asking players in), InviteTaken
-- (somebody steps on it 2 s in and they go). Over the real hall: Assets/ui/party/pad_invite/mock.py.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Party.Parts)
local Board = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Party.Board)

local source = vide.source
local create = vide.create
local EPhase = PadsCore.EPhase

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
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
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
	["rbxassetid://131076345923453"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/effects/pistol/soft.png",
}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end
for _, mission in MissionsCore.LIST do
	SWAPS[mission.Picture] = `{ROOT}missionmap/game/Mission_{mission.Name}.png`
end

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local image = instance :: ImageLabel
		local function apply()
			local path = SWAPS[image.Image]
			if path then image.Image = path end
		end
		apply()
		image:GetPropertyChangedSignal("Image"):Connect(apply)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

return {
	vide = vide,
	controls = {
		Moment = { "Waiting", "Full", "Going", "Join", "Invite", "InviteTaken" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local isInvite = moment == "Invite" or moment == "InviteTaken"
		local part = Instance.new("Part")
		part.Size = Vector3.new(12, 1, 12)
		if isInvite and workspace.CurrentCamera then workspace.CurrentCamera.CFrame = CFrame.new(0, 10, 40) end
		local pad = {
			Index = 1,
			Part = part,
			Phase = source(
				if isInvite then EPhase.Empty elseif moment == "Going" then EPhase.Teleporting else EPhase.Open
			),
			Count = source(if moment == "Full" then 4 else 2),
			MaxPlayers = source(4),
			Mission = source(1),
			HostId = source(1),
			Total = source(15),
			IsTimeAdded = source(false),
			Difficulty = source(3),
			IsFriendsOnly = source(false),
			Seconds = source(if moment == "Full" then 3 else 11),
		}
		RunService.Heartbeat:Connect(function()
			if moment == "Join" and os.clock() >= start + 0.2 and pad.Count() == 2 then pad.Count(3) end
			if moment == "InviteTaken" and os.clock() >= start + 2 then pad.Phase(EPhase.Choosing) end
			-- On a clock from the story's start, so a film's floor light can keep its beat.
			if isInvite then Board.Step(os.clock() - start) end
		end)

		local gui = Board.Build({ Pads = { pad }, CurrentPad = source(0) } :: any)[if isInvite then 2 else 1]
		-- The billboard's Root, in a frame the board's own size, so it fits it at 1.
		local board = gui:FindFirstChild("Root") :: Frame
		local root = create("Frame")({
			Name = "Stage",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(600, 420),
			create("Frame")({
				Name = "Box",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = if isInvite then UDim2.fromOffset(320, 242) else UDim2.fromOffset(440, 340),
				BackgroundTransparency = 1,
			}),
		})
		board.Parent = root:FindFirstChild("Box")
		swapImages(root)
		return root
	end,
}
