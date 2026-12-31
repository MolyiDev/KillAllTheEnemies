-- The free rewards screen with a scripted state, for rur to render:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/FreeRewards.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (open and settled, nothing done), Partway (two steps done), Asked (the like asked for this visit:
-- REJOIN), NotifyAsked (notifications not seen on this visit), LikeReady (the like asked for last visit: its claim open), Claim (the
-- favorite claimed at 0.4 s: flash, ring, stamp, notch), Ready (the last step claimed at 0.4 s, the prize lighting
-- after it), Grand (the prize claimed at 0.4 s: the gun's turn and the rays' burst), Open (the screen opened at 0.2 s from shut, written as the controller
-- writes it), Close (shut at 0.6 s), for `rur-native sequence`. It writes the controller's sources on FreeRewardsController's timings. The group-owned
-- images 403 offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local FreeRewardsCore = require(ReplicatedStorage.Shared.Core.FreeRewardsCore)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local RevealScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.RevealScreen)
local weaponReveal = require(StarterPlayer.StarterPlayerScripts.Client.Utils.weaponReveal)
local FreeRewardsUI = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.FreeRewardsController.FreeRewardsUI)
local Backdrop = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Backdrop)

local source = vide.source
local create = vide.create

local RENDERED = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/"
local HUD = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
-- Assets/ui/rendered/asset_ids.json's pages.
local PAGES = {
	["85673167496481"] = "Pictures1.png",
	["103977304531430"] = "Pictures2.png",
	["81313763264652"] = "Pictures3.png",
	["97937910191948"] = "Pictures4.png",
	["91545896495335"] = "Pictures5.png",
	["84093583395783"] = "Pictures6.png",
	["87745576291229"] = "Pictures7.png",
	["110939464584434"] = "Pictures8.png",
	["114057637707271"] = "Pictures9.png",
	["129454919232236"] = "Pictures10.png",
	["81714222981777"] = "Pictures11.png",
	["74447050121436"] = "Pictures12.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
}
local SWAPS = {
	[Icons.IMAGE] = HUD .. "Icons.png",
	[Icons.PANEL_TEXTURE] = HUD .. "PanelTexture.png",
	[Icons.SHOWCASE] = HUD .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = HUD .. "ShowcaseFloor.png",
}
-- FreeRewardsController's: a step's Gems leave after its stamp, the prize lights after the last step's.
local READY_DELAY = 0.55
local CLAIM_AT = 0.4

-- The shop's backdrops (Assets/ui/shop/backdrops), as the shop's story points them.
local BACKDROPS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/shop/backdrops/"
for key, file in { Glow = "glow_soft.png", Rays = "rays.png", Dots = "dots.png", Glint = "glint.png" } do
	Backdrop.IMAGES[key] = BACKDROPS .. file
end

-- The SCAR's meshes and map are the group's, which offline delivery refuses: as the shop's story does, each MeshPart is
-- swapped for a Part with a SpecialMesh reading the local copies, so the gun draws here (with ROR_ROBLOX_CONTENT set).
local MESHES = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/Guns/meshes/"
local SCAR_MAP = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Scar/color.png"
local scar = ReplicatedStorage.Models.Guns:FindFirstChild("Scar", true)
for _, handle in if scar then scar:GetDescendants() else {} do
	if not handle:IsA("MeshPart") then continue end
	local stand = Instance.new("Part")
	stand.Name = handle.Name
	stand.Size = handle.Size
	stand.CFrame = handle.CFrame
	stand.CanCollide = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = MESHES .. string.match(handle.MeshId, "%d+")
	mesh.TextureId = SCAR_MAP
	mesh.Parent = stand
	for _, child in handle:GetChildren() do
		if not child:IsA("SurfaceAppearance") then child.Parent = stand end
	end
	stand.Parent = handle.Parent
	local model = handle.Parent
	if model:IsA("Model") and model.PrimaryPart == nil then model.PrimaryPart = stand end
	handle:Destroy()
end

for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{page}.png`
end
SWAPS["rbxassetid://131076345923453"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/effects/pistol/soft.png"

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local path = SWAPS[instance.Image]
		if path then
			instance.Image = path
			return
		end
		local id = string.match(instance.Image, "rbxassetid://(%d+)")
		local page = if id then PAGES[id] else nil
		if page then instance.Image = RENDERED .. page end
	end

	-- A picture that changes later (a slab's glyph) is swapped again as it changes.
	local function watch(instance: Instance)
		swap(instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		instance:GetPropertyChangedSignal("Image"):Connect(function()
			swap(instance)
		end)
	end

	for _, instance in root:GetDescendants() do
		watch(instance)
	end
	root.DescendantAdded:Connect(watch)
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Partway", "Asked", "NotifyAsked", "LikeReady", "Claim", "Ready", "Grand", "Open", "Close" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local gunPicture: any
		local steps = {}
		for index in FreeRewardsCore.STEPS do
			steps[index] = {
				Status = source("Go"),
				DoneAt = source(-math.huge),
				NudgedAt = source(-math.huge),
			}
		end
		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			Breath = source(os.clock()),
			IsOpen = source(moment ~= "Open"),
			ToggledAt = source(-math.huge),
			Steps = steps,
			IsGrandDone = source(false),
			IsGrandWaiting = source(false),
			GrandAt = source(-math.huge),
			IsGunOut = source(false),
			ReadyAt = source(-math.huge),
			GrandNudgedAt = source(-math.huge),
			Message = source("EVERY STEP PAYS GEMS. DO THEM ALL FOR THE SCAR!"),
			MessageKind = source("Hint"),
			MessageAt = source(-math.huge),
		}
		local function at(seconds: number, callback: () -> ())
			task.delay(seconds, callback)
		end
		local function doneUpTo(count: number)
			for index = 1, count do
				steps[index].Status("Done")
			end
		end

		if moment == "Open" or moment == "Close" then
			local isOpening = moment == "Open"
			at(if isOpening then 0.2 else 0.6, function()
				vide.batch(function()
					state.IsOpen(isOpening)
					state.ToggledAt(os.clock())
				end)
			end)
		elseif moment == "Partway" then
			doneUpTo(2)
		elseif moment == "Asked" then
			steps[1].Status("Asked")
			steps[1].NudgedAt(os.clock())
			state.Message("LEAVE, LIKE THE GAME ON ITS PAGE, THEN COME BACK TO CLAIM")
		elseif moment == "NotifyAsked" then
			doneUpTo(2)
			steps[3].Status("Asked")
			steps[3].NudgedAt(os.clock())
			state.Message("TURN ON THE BELL ON THE GAME'S PAGE, THEN COME BACK TO CLAIM")
		elseif moment == "LikeReady" then
			steps[1].Status("Ready")
		elseif moment == "Claim" then
			doneUpTo(1)
			steps[2].Status("Waiting")
			at(CLAIM_AT, function()
				steps[2].Status("Done")
				steps[2].DoneAt(os.clock())
				state.Message("REWARD CLAIMED!")
				state.MessageKind("Good")
				state.MessageAt(os.clock())
			end)
		elseif moment == "Ready" then
			doneUpTo(3)
			steps[4].Status("Waiting")
			at(CLAIM_AT, function()
				steps[4].Status("Done")
				steps[4].DoneAt(os.clock())
				state.Message("EVERY STEP DONE! CLAIM YOUR SCAR!")
				state.MessageKind("Good")
				state.MessageAt(os.clock())
			end)
			at(CLAIM_AT + READY_DELAY, function()
				state.ReadyAt(os.clock())
			end)
		elseif moment == "Grand" then
			doneUpTo(4)
			state.IsGrandWaiting(true)
			at(CLAIM_AT, function()
				state.IsGunOut(true)
				weaponReveal.Play(LoadoutCore.ByName[FreeRewardsCore.GRAND_GUN], gunPicture, function()
					state.IsGunOut(false)
					state.IsGrandWaiting(false)
					state.IsGrandDone(true)
					state.GrandAt(os.clock())
					state.Message("THE SCAR IS YOURS! FIND IT IN WEAPONS")
					state.MessageKind("Good")
					state.MessageAt(os.clock())
				end, { IsWorn = true })
			end)
		end

		local connection = RunService.Heartbeat:Connect(function()
			-- Every moment moves: the steps not done bob, the gun bobs on its rays.
			state.Now(os.clock())
			state.Breath(os.clock())
		end)
		vide.cleanup(function()
			connection:Disconnect()
		end)

		local children, _, _, gunPiece = FreeRewardsUI.Build(state, {
			Close = function() end,
			Press = function() end,
		})
		gunPicture = gunPiece
		local root = create("Frame")({
			Name = "FreeRewards",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			children,
		})
		swapImages(root)
		RevealScreen.Host = root
		return root
	end,
}
