--!nonstrict
-- A class bundle's show on its hero page, live (the "Show" hero look, Parts.Looks.Hero): the scene its film is made
-- from (Assets/ui/shop/show films the same Director, moves, hero and zombies with the game's effects) played in a
-- ViewportFrame over the card's face, with only the effects a viewport can draw (a viewport draws no particles, Beams
-- or lights): the Minotaur's through Silent (the floor the blows break and the ghost axe), the Lich's and the
-- Gargoyle's, the Mandrake's and the Witch's through copies of the game's own modules drawing in the viewport
-- (LichCard: the hand, spikes, piles, guards, skulls; GargoyleCard: the statues, rocks, shards, broken floor; BogCard:
-- the pods, the giant, the roots and jaws, the toads; WitchCard: the broom, the bottles, the cauldron, the flasks). The hero is the player's own avatar wearing the class's pieces and holding
-- the bundle's weapon as a character holds it; the zombies are the match's rigs on the match's clips. Each time its
-- page comes on show it plays from the start; its last beat plays on until the page turns. Off show nothing of it
-- runs.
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
local bonePileFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bonePileFx)
local corpseLanceFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.corpseLanceFx)
local doomFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.doomFx)
local doomRayFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.doomRayFx)
local doomsdayFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.doomsdayFx)
local graspFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.graspFx)
local lichFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.lichFx)
local skullFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.skullFx)
local skullStaffMotion = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.skullStaffMotion)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local boulderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.boulderFx)
local boulderMotion = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.boulderMotion)
local equipmentPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.equipmentPieces)
local gargoyleFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gargoyleFx)
local statueFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.statueFx)
local wingsFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wingsFx)
local biteFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.biteFx)
local bogFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bogFx)
local frogAction = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frogAction)
local frogFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frogFx)
local podFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.podFx)
local cauldronFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cauldronFx)
local flaskFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.flaskFx)
local flaskMotion = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.flaskMotion)
local potionFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.potionFx)
local rideFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.rideFx)
local toadRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.toadRide)
local witchFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.witchFx)
local Spitters = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController.Spitters)
local Joints = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController.Joints)
local Wingbeat = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController.Wingbeat)
local Wings = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController.Wings)
local bullRushFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bullRushFx)
local cameraPath = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cameraPath)
local enemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local floorWarning = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.floorWarning)
local frenzyFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frenzyFx)
local ghostAxeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ghostAxeFx)
local gunGrips = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gunGrips)
local minotaurFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.minotaurFx)
local ragdoll = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ragdoll)
local roarPose = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.roarPose)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local BullRushCore = require(ReplicatedStorage.GlobalShared.Core.BullRushCore)
local FrenzyCore = require(ReplicatedStorage.GlobalShared.Core.FrenzyCore)
local FlaskCore = require(ReplicatedStorage.GlobalShared.Core.FlaskCore)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local GhostAxeCore = require(ReplicatedStorage.GlobalShared.Core.GhostAxeCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)
local buildGunTool = require(ReplicatedStorage.buildGunTool)
local BogCard = require(script.BogCard)
local Director = require(script.Director)
local GargoyleCard = require(script.GargoyleCard)
local LichCard = require(script.LichCard)
local Silent = require(script.Silent)
local WitchCard = require(script.WitchCard)
local Zombies = require(script.Zombies)
local Backdrop = require(script.Parent.Parent.Backdrop)
local Parts = require(script.Parent.Parent.Parts)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local effect = vide.effect
local cleanup = vide.cleanup

local Show = {}

-- The rig standing in for a model the place has not got (Models.Enemies), and its clip set (Animations.Enemies').
local STAND_IN = "Mummy"
-- How long after a card comes up its show starts.
local START_SECONDS = 0.12

-- Whether `offer` has a show.
function Show.Has(offer: string): boolean
	return Parts.SHOWS[offer] ~= nil
end

-- The class's pieces put on `avatar` where they hang (their Handle's attachment on the body's of that name), as
-- Accessories, so Hero rides them on the parts they hang on.
function Show.Dress(avatar: Model, worn: { string })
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

-- The monsters' kit (Show/Zombies.TKit) from the place's rigs and clip sets; `extra` sets its other fields (the
-- lobby's theatre: flashed, falling in). Their bodies and clips are fetched with the place (warmAssets' Lobby).
function Show.Kit(extra: { [string]: any }?): any
	local models = ReplicatedStorage:FindFirstChild("Models")
	local enemies = if models then models:FindFirstChild("Enemies") else nil
	local animations = ReplicatedStorage:FindFirstChild("Animations")
	local sets = if animations then animations:FindFirstChild("Enemies") else nil
	local bySet: { [string]: { [string]: Animation } } = {}
	local function clipsOf(setName: string): { [string]: Animation }
		local found = bySet[setName]
		if found then return found end
		local set = if sets then sets:FindFirstChild(setName) or sets:FindFirstChild(STAND_IN) else nil
		found = Zombies.PickClips(function(name: string): Animation?
			local clip = if set then set:FindFirstChild(name) else nil
			return if clip and clip:IsA("Animation") then clip else nil
		end)
		bySet[setName] = found
		return found
	end
	local made = {
		Template = function(model: string): Model
			return (enemies:FindFirstChild(model) or enemies:FindFirstChild(STAND_IN)) :: Model
		end,
		Clips = clipsOf,
		Ragdoll = ragdoll,
		Blasts = blasts.List(),
		Gravity = Workspace.Gravity,
		Rigs = {},
		-- Highlights are the match's (its cap of bodies is theirs): a show's body has its flash unparented.
		IsFlashed = false,
		IsReady = enemies ~= nil and enemies:FindFirstChild(STAND_IN) ~= nil and clipsOf(STAND_IN).Idle ~= nil,
	}
	for key, value in extra or {} do
		made[key] = value
	end
	return made
end

-- The weapon's mesh for Silent's ghost axe: its model's Body (the mesh ghostAxeFx's ghost is made of; the model's
-- other parts, a Frame among them, are not the axe).
function Show.GhostPart(gun): BasePart?
	local model = GunsCore.GetModel(gun)
	local body = if model then model:FindFirstChild("Body", true) else nil
	return if body and body:IsA("BasePart") then body else nil
end

-- What every show's Director is handed whatever its class: the modules posing the hero (its hold's motion and pieces,
-- its wings' joints and beat, its spitter shoulders), the Cores, the abilities' data the Lich's, the Gargoyle's, the
-- Mandrake's and the Witch's moves deal by.
local HERO_MODULES = table.freeze({
	axeMotion = axeMotion,
	skullStaffMotion = skullStaffMotion,
	boulderMotion = boulderMotion,
	flaskMotion = flaskMotion,
	gunGrips = gunGrips,
	buildGunTool = buildGunTool,
	equipmentPieces = equipmentPieces,
	Joints = Joints,
	Wings = Wings,
	Wingbeat = Wingbeat,
	frogAction = frogAction,
	Spitters = Spitters,
})
local CORES = table.freeze({
	BullRushCore = BullRushCore,
	GhostAxeCore = GhostAxeCore,
	FrenzyCore = FrenzyCore,
	AxeCore = AxeCore,
	LichCore = LichCore,
	SkullStaffCore = SkullStaffCore,
	GargoyleCore = GargoyleCore,
	BoulderCore = BoulderCore,
	GunsCore = GunsCore,
	BogCore = BogCore,
	FrogCore = FrogCore,
	WitchCore = WitchCore,
	FlaskCore = FlaskCore,
})
local function abilities(): { [string]: any }
	local folder = ReplicatedStorage.Data.Abilities
	return {
		GraveGrasp = require(folder:FindFirstChild("GraveGrasp")),
		CorpseLance = require(folder:FindFirstChild("CorpseLance")),
		Doomsday = require(folder:FindFirstChild("Doomsday")),
		StoneWard = require(folder:FindFirstChild("StoneWard")),
		Shatter = require(folder:FindFirstChild("Shatter")),
		Awakening = require(folder:FindFirstChild("Awakening")),
		SpitterPod = require(folder:FindFirstChild("SpitterPod")),
		BigBite = require(folder:FindFirstChild("BigBite")),
		Overgrowth = require(folder:FindFirstChild("Overgrowth")),
		PotionToss = require(folder:FindFirstChild("PotionToss")),
		Cauldron = require(folder:FindFirstChild("Cauldron")),
		MidnightRide = require(folder:FindFirstChild("MidnightRide")),
	}
end
-- The game's own effects modules a class's moves draw through, in the world.
local function gameFx(scene): { [string]: any }
	if scene.Class == "Lich" then
		return {
			lichFx = lichFx,
			doomFx = doomFx,
			skullFx = skullFx,
			graspFx = graspFx,
			corpseLanceFx = corpseLanceFx,
			bonePileFx = bonePileFx,
			doomsdayFx = doomsdayFx,
			doomRayFx = doomRayFx,
		}
	end
	if scene.Class == "Gargoyle" then
		return { gargoyleFx = gargoyleFx, statueFx = statueFx, boulderFx = boulderFx, wingsFx = wingsFx }
	end
	if scene.Class == "BogMonster" then
		return { bogFx = bogFx, podFx = podFx, biteFx = biteFx, frogFx = frogFx, toadRide = toadRide }
	end
	if scene.Class == "Witch" then
		return { witchFx = witchFx, potionFx = potionFx, cauldronFx = cauldronFx, rideFx = rideFx, flaskFx = flaskFx }
	end
	return {
		bullRushFx = bullRushFx,
		ghostAxeFx = ghostAxeFx,
		frenzyFx = frenzyFx,
		axeFx = axeFx,
		minotaurFx = minotaurFx,
		roarPose = roarPose,
		floorWarning = floorWarning,
		ETelegraphs = ETelegraphs,
	}
end

-- The keys of a scene's vectors that are ways or offsets (turned with it), not places (turned and moved). A new
-- offset key goes here: a flight's Bow laid as a place threw the hero out of the case and back in one arc.
local WAYS = table.freeze({ Way = true, Face = true, SweepTo = true, Bow = true })
-- Where the card lays a show whose effects are copies of the game's (LichCard): far from everything in the place.
Show.CARD_FAR = Vector3.new(30000, 0, 30000)

-- `scene` laid on the floor at `frame` (its origin the scene's, turned about Y only): every place in it moved there,
-- every way turned, every lens key's turn turned with it. A new table; the scene module stays as it is.
function Show.Placed(scene: any, frame: CFrame): any
	local _, yaw, _ = frame:ToEulerAnglesYXZ()
	local function placed(value: any, key: any): any
		if typeof(value) == "Vector3" then
			return if WAYS[key] then frame:VectorToWorldSpace(value) else frame:PointToWorldSpace(value)
		end
		if type(value) ~= "table" then return value end
		local copy = {}
		for innerKey, inner in value do
			copy[innerKey] = placed(inner, innerKey)
		end
		if type(value.Turn) == "number" and typeof(value.Look) == "Vector3" then copy.Turn = value.Turn + yaw end
		return copy
	end
	return placed(scene, nil)
end

-- What a scene played in the world is given (Show.InWorld): the scene laid in the world (Show.Placed), the folder its
-- cast is made in (in the Workspace, out of the effects' floor casts), the hero's body (a bare avatar: it is dressed in
-- the scene's pieces here), how the effects find the floor, and the world show's sound, landing dust and what to do as
-- a zombie comes down (Director.TSpec's Cue, Landed, Stepped and Loop).
export type TWorldSpec = {
	Scene: any,
	World: Instance,
	Avatar: Model,
	FloorParams: RaycastParams?,
	Cue: (kind: string, name: string, at: Vector3, volume: number?) -> (),
	Landed: (at: Vector3, size: number) -> (),
	Stepped: (at: Vector3, gait: string, way: Vector3) -> (),
	Loop: (name: string, part: BasePart) -> Sound?,
	ZombieLanded: (zombie: any) -> (),
	Struck: (zombie: any, isKilled: boolean) -> (),
	Swung: (zombie: any) -> (),
	Room: { Min: Vector2, Max: Vector2 }?,
	IsHeard: (() -> boolean)?,
}

-- A bundle's scene played in the world (the lobby's theatre) with the game's own effects, which the lobby's
-- controllers already step: the player's avatar dressed as the class, the match's zombies flashing when hit and
-- falling in from Scene.Fall over their spots. Returns the show (Director's), its step to call once a frame and its
-- end (its beats let go; the World is the caller's to clear). Nil when the place lacks the zombies' rigs or clips.
function Show.InWorld(spec: TWorldSpec): (any?, () -> (), () -> ())
	local scene = spec.Scene
	local zombies = Show.Kit({
		IsFlashed = true,
		Fall = scene.Fall,
		Landed = spec.ZombieLanded,
		Struck = spec.Struck,
		Swung = spec.Swung,
		Room = spec.Room,
	})
	if not zombies.IsReady then
		return nil, function() end, function() end
	end
	Show.Dress(spec.Avatar, scene.Worn)
	local gun = require(ReplicatedStorage.Data.Weapons:FindFirstChild(scene.Weapon))
	local show, _, step = Director.New({
		Scene = scene,
		World = spec.World,
		Camera = nil,
		Aspect = 16 / 9,
		FloorPicture = "",
		Now = os.clock,
		HeroModel = spec.Avatar,
		Gun = gun,
		HeroModules = HERO_MODULES,
		Kit = zombies,
		EnemyData = function(name: string)
			return require(ReplicatedStorage.Data.Enemies:FindFirstChild(name))
		end,
		Fx = gameFx(scene),
		Impacts = enemyImpacts,
		Cores = CORES,
		CameraPath = cameraPath,
		Blasts = zombies.Blasts,
		IsStaged = false,
		IsFxStepped = true,
		FloorParams = spec.FloorParams,
		Cue = spec.Cue,
		Landed = spec.Landed,
		Stepped = spec.Stepped,
		Loop = spec.Loop,
		Abilities = abilities(),
		IsHeard = spec.IsHeard,
	})
	spec.Avatar:Destroy()

	return show, step, function()
		Director.Clear(show)
	end
end

-- The bundle's show on a ViewportFrame sized and placed by `props`, the card's face showing through round it. `spec`:
-- the bundle (Bundle), whether its page is on show (IsActive), where across the frame the scene's middle stands
-- (FocusX, the scene's own unless given). `avatar` makes a fresh copy of the hero's body each time it plays.
function Show.Bundle(spec, props: { [any]: any }, avatar: () -> Model?): GuiObject
	local scene = Parts.SHOWS[spec.Bundle]
	-- A class whose effects the card draws through copies of the game's own modules, and how they are made.
	local card = if scene.Class == "Lich"
		then LichCard
		elseif scene.Class == "Gargoyle" then GargoyleCard
		elseif scene.Class == "BogMonster" then BogCard
		elseif scene.Class == "Witch" then WitchCard
		else nil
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

	-- The world and the copies of the effects of a class drawn through them are kept while the card is (LichCard,
	-- GargoyleCard: made once); a show in it is let go by its moves, its stage and cast destroyed. Every other show's
	-- world is made for each play.
	local kept: WorldModel? = nil
	local cardSet: { [string]: any }? = nil
	local world: WorldModel? = nil
	local show = nil
	local stepping: RBXScriptConnection? = nil
	local function stop()
		if stepping then
			stepping:Disconnect()
			stepping = nil
		end
		if show then
			Director.Clear(show)
			show = nil
		end
		if cardSet and cardSet.corpseLanceFx then cardSet.corpseLanceFx.Clear() end
		if world and world == kept then
			for _, name in { "Arena", "Cast" } do
				local found = world:FindFirstChild(name)
				if found then found:Destroy() end
			end
		elseif world then
			world:Destroy()
		end
		world = nil
	end

	local function play()
		local zombies = Show.Kit()
		local body = avatar()
		if not zombies.IsReady or not body then return end
		Show.Dress(body, scene.Worn)
		local gun = require(ReplicatedStorage.Data.Weapons:FindFirstChild(scene.Weapon))
		local made: WorldModel
		local playing = scene
		local fx
		if card then
			made = kept or Instance.new("WorldModel")
			made.Parent = viewport
			kept = made
			-- Laid far off: what the effects' copies leave in the Workspace (their emitters, which emit nothing, and
			-- their Beams) is nowhere near the lobby.
			playing = Show.Placed(scene, CFrame.new(Show.CARD_FAR))
			cardSet = cardSet or card.New(made, camera, playing.Floor.Middle.Y, scene.Floor.Color)
			if not cardSet then
				body:Destroy()
				return
			end
			fx = cardSet
		else
			made = Instance.new("WorldModel")
			made.Parent = viewport
			fx = Silent.New({
				World = made,
				FloorColor = scene.Floor.Color,
				Now = UiClock.Now,
				GhostPart = Show.GhostPart(gun),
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
			})
		end
		world = made
		local size = viewport.AbsoluteSize
		local running, _, step = Director.New({
			Scene = playing,
			World = made,
			Camera = camera,
			Aspect = if size.Y > 0 then size.X / size.Y else 1770 / 434,
			FloorPicture = Backdrop.IMAGES.ShowFloor,
			Now = UiClock.Now,
			HeroModel = body,
			Gun = gun,
			HeroModules = HERO_MODULES,
			Kit = zombies,
			EnemyData = function(name: string)
				return require(ReplicatedStorage.Data.Enemies:FindFirstChild(name))
			end,
			Fx = fx,
			Impacts = nil,
			Cores = CORES,
			CameraPath = cameraPath,
			Blasts = zombies.Blasts,
			Abilities = abilities(),
			-- The card plays no sound.
			IsHeard = function()
				return false
			end,
		})
		show = running
		body:Destroy()
		stepping = RunService.Heartbeat:Connect(frameLabel("ShopController.Stage.Show", step))
	end

	-- Its cast is a frame of its own a moment after its card comes up: in the frame a screen or an offer opened, it was a
	-- quarter of it.
	local asked = 0
	local function playSoon()
		asked += 1
		local mine = asked
		local at = UiClock.Now() + START_SECONDS
		UiClock.Wake(function(now: number): boolean
			if mine ~= asked then return false end
			if now < at then return true end
			play()
			return false
		end)
	end

	effect(function()
		asked += 1
		stop()
		if spec.IsActive() then playSoon() end
	end)
	cleanup(function()
		asked += 1
		stop()
		if kept then kept:Destroy() end
	end)

	return viewport
end

return Show
