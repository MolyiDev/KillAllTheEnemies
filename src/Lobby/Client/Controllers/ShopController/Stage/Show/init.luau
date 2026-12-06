--!nonstrict
-- A class bundle's show on its hero page, live (the "Show" hero look, Parts.Looks.Hero): the scene its film is made
-- from (Assets/ui/shop/show films the same Director, moves, hero and zombies with the game's effects) played in a
-- ViewportFrame over the card's face, with only the effects a viewport can draw (Silent: the floor the blows break
-- and the ghost axe; a viewport draws no particles, Beams or lights, and the game's effects are made in the
-- Workspace). The hero is the player's own avatar wearing the class's pieces and holding the bundle's weapon as a
-- character holds it; the zombies are the match's rigs on the match's clips. Each time its page comes on show it plays
-- from the start; its last beat plays on until the page turns. Off show nothing of it runs.
-- The effects' modules are required by the PlayerScripts path: they reach controllers (fxBudget's
-- GraphicsQualityController), and a second copy by the StarterPlayer path registers them twice and stops the client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local axeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.axeFx)
local axeMotion = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.axeMotion)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local bullRushFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bullRushFx)
local cameraPath = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cameraPath)
local floorWarning = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.floorWarning)
local frenzyFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frenzyFx)
local ghostAxeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ghostAxeFx)
local gunGrips = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gunGrips)
local minotaurFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.minotaurFx)
local ragdoll = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ragdoll)
local roarPose = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.roarPose)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)
local BullRushCore = require(ReplicatedStorage.GlobalShared.Core.BullRushCore)
local FrenzyCore = require(ReplicatedStorage.GlobalShared.Core.FrenzyCore)
local GhostAxeCore = require(ReplicatedStorage.GlobalShared.Core.GhostAxeCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local buildGunTool = require(ReplicatedStorage.buildGunTool)
local Director = require(script.Director)
local Silent = require(script.Silent)
local Backdrop = require(script.Parent.Parent.Backdrop)
local Parts = require(script.Parent.Parent.Parts)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local create = vide.create
local effect = vide.effect
local cleanup = vide.cleanup

local Show = {}

-- The clips the zombies play (ReplicatedStorage.Animations.Enemies' sets), and the rig standing in for a kind the
-- place has not got (Models.Enemies).
local CLIP_SET = "MonsterR6"
local STAND_IN = "Walker"

-- Whether `offer` has a show.
function Show.Has(offer: string): boolean
	return Parts.SHOWS[offer] ~= nil
end

-- The class's pieces put on `avatar` where they hang (their Handle's attachment on the body's of that name), as
-- Accessories, so Hero rides them on the parts they hang on.
local function dress(avatar: Model, worn: { string })
	local models = ReplicatedStorage:FindFirstChild("Models")
	local equipment = if models then models:FindFirstChild("Equipment") else nil
	if not equipment then return end
	for _, setName in worn do
		local set = equipment:FindFirstChild(setName)
		if not set then continue end
		for _, piece in set:GetChildren() do
			local handle = piece:FindFirstChild("Handle")
			if not handle or not handle:IsA("BasePart") then continue end
			local own = nil
			for _, child in handle:GetChildren() do
				if child:IsA("Attachment") and child.Name ~= "Pivot" then own = child end
			end
			if not own then continue end
			local on = nil
			for _, part in avatar:GetChildren() do
				local found = if part:IsA("BasePart") then part:FindFirstChild(own.Name) else nil
				if found and found:IsA("Attachment") then on = found end
			end
			if not on then continue end
			local accessory = Instance.new("Accessory")
			accessory.Name = piece.Name
			local copy = handle:Clone()
			copy.Anchored = true
			copy.CanCollide = false
			copy.CFrame = (on.Parent :: BasePart).CFrame * on.CFrame * own.CFrame:Inverse()
			copy.Parent = accessory
			accessory.Parent = avatar
		end
	end
end

-- The zombies' kit (Show/Zombies.TKit) from the place's rigs and clips.
local function kit(): any
	local models = ReplicatedStorage:FindFirstChild("Models")
	local enemies = if models then models:FindFirstChild("Enemies") else nil
	local animations = ReplicatedStorage:FindFirstChild("Animations")
	local sets = if animations then animations:FindFirstChild("Enemies") else nil
	local set = if sets then sets:FindFirstChild(CLIP_SET) else nil
	local clips = {}
	for _, name in { "Idle", "Walk", "Attack" } do
		local clip = if set then set:FindFirstChild(name) else nil
		if clip and clip:IsA("Animation") then clips[name] = clip end
	end
	clips.Walk = clips.Walk or clips.Idle
	clips.Attack = clips.Attack or clips.Idle
	return {
		Template = function(kind: string): Model
			return (enemies:FindFirstChild(kind) or enemies:FindFirstChild(STAND_IN)) :: Model
		end,
		Clips = function()
			return clips
		end,
		Ragdoll = ragdoll,
		Blasts = blasts.List(),
		Gravity = Workspace.Gravity,
		Rigs = {},
		-- Highlights are the match's (its cap of bodies is theirs): a show's body has its flash unparented.
		IsFlashed = false,
		IsReady = enemies ~= nil and enemies:FindFirstChild(STAND_IN) ~= nil and clips.Idle ~= nil,
	}
end

-- The weapon's mesh for Silent's ghost axe: its model's Body (the mesh ghostAxeFx's ghost is made of; the model's
-- other parts, a Frame among them, are not the axe).
local function ghostPart(gun): BasePart?
	local model = GunsCore.GetModel(gun)
	local body = if model then model:FindFirstChild("Body", true) else nil
	return if body and body:IsA("BasePart") then body else nil
end

-- The bundle's show on a ViewportFrame sized and placed by `props`, the card's face showing through round it. `spec`:
-- the bundle (Bundle), whether its page is on show (IsActive), where across the frame the scene's middle stands
-- (FocusX, the scene's own unless given). `avatar` makes a fresh copy of the hero's body each time it plays.
function Show.Bundle(spec, props: { [any]: any }, avatar: () -> Model?): GuiObject
	local scene = Parts.SHOWS[spec.Bundle]
	local viewport = create("ViewportFrame")({
		Name = "Show",
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 140, 160),
		LightColor = Color3.fromRGB(255, 244, 236),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	})
	for key, value in props do
		viewport[key] = value
	end
	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local world: WorldModel? = nil
	local stepping: RBXScriptConnection? = nil
	local function stop()
		if stepping then
			stepping:Disconnect()
			stepping = nil
		end
		if world then
			world:Destroy()
			world = nil
		end
	end

	local function play()
		local zombies = kit()
		local body = avatar()
		if not zombies.IsReady or not body then return end
		dress(body, scene.Worn)
		local gun = require(ReplicatedStorage.Data.Guns:FindFirstChild(scene.Weapon))
		local made = Instance.new("WorldModel")
		made.Parent = viewport
		world = made
		local size = viewport.AbsoluteSize
		local _, _, step = Director.New({
			Scene = scene,
			World = made,
			Camera = camera,
			Aspect = if size.Y > 0 then size.X / size.Y else 1770 / 434,
			FloorPicture = Backdrop.IMAGES.ShowFloor,
			Now = UiClock.Now,
			HeroModel = body,
			Gun = gun,
			HeroModules = { axeMotion = axeMotion, gunGrips = gunGrips, buildGunTool = buildGunTool },
			Kit = zombies,
			EnemyData = function(name: string)
				return require(ReplicatedStorage.Data.Enemies:FindFirstChild(name))
			end,
			Fx = Silent.New({
				World = made,
				FloorColor = scene.Floor.Color,
				Now = UiClock.Now,
				GhostPart = ghostPart(gun),
				roarPose = roarPose,
				GhostAxeCore = GhostAxeCore,
				Game = {
					bullRushFx = bullRushFx,
					ghostAxeFx = ghostAxeFx,
					frenzyFx = frenzyFx,
					axeFx = axeFx,
					minotaurFx = minotaurFx,
					floorWarning = floorWarning,
					ETelegraphs = ETelegraphs,
				},
			}),
			Impacts = nil,
			Cores = {
				BullRushCore = BullRushCore,
				GhostAxeCore = GhostAxeCore,
				FrenzyCore = FrenzyCore,
				AxeCore = AxeCore,
			},
			CameraPath = cameraPath,
			Blasts = zombies.Blasts,
		})
		body:Destroy()
		stepping = RunService.Heartbeat:Connect(step)
	end

	effect(function()
		stop()
		if spec.IsActive() then play() end
	end)
	cleanup(stop)

	return viewport
end

return Show
