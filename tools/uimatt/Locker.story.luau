-- A MOCK-UP of the remade COSMETICS tab (PlanCosmetics: the locker after Just Volleyball's), built from the game's
-- own parts with a fixed state, for rur to render. Nothing in the game uses it: it is a picture to pick from.
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Locker.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Head"}' --dir <out>
-- Moment: Head (HEAD, its first slot on the Witch Hat, ITEMS), Extras (EXTRAS on the wings), Colors (the Witch Hat's
-- COLORS, its HAT slot a gradient being built), Adjust (the horns' ADJUST), Movement (MOVEMENT, Broom Ride picked
-- and locked: the Witch is not owned). Slots: Pictures (each slot tile a picture of what it holds, Roblox's row) or
-- Numbers (Just Volleyball's 1 2 3 over the picture).
-- The avatar is the equipment story's blocky stand-in wearing the Witch Hat (painted Violet to Pink down its hat:
-- Assets/ui/equipment/preview/locker/gradient_paint.py), the Minotaur's horns and tail and the Gargoyle's wings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

-- The ECS world's debugger (jabby) waits on a client for the remotes its server makes, and offline there is no server.
if not ReplicatedStorage:FindFirstChild("JABBY_REMOTES") then
	local folder = Instance.new("Folder")
	folder.Name = "JABBY_REMOTES"
	for _, name in
		{
			"server_registered",
			"ping",
			"client_registered",
			"update_server_data",
			"send_mouse_pointer",
			"send_mouse_entity",
			"validate_query",
			"validate_result",
			"replicate_query",
			"disconnect_query",
			"advance_query_page",
			"pause_query",
			"refresh_query",
			"update_query_result",
			"count_total_entities",
			"initiate_replicate_scheduler",
			"disconnect_replicate_scheduler",
			"scheduler_system_update_static",
			"append_frame_system",
			"scheduler_pause",
			"validate_entity_component",
			"validate_entity_component_result",
			"inspect_entity",
			"delete_entity",
			"stop_inspect_entity",
			"update_entity",
			"inspect_entity_settings_update",
			"inspect_entity_update",
			"create_watch",
			"remove_watch",
			"request_watch_data",
			"update_watch_data",
			"start_record_watch",
			"stop_watch",
			"clear_watch",
			"connect_to_watch",
			"disconnect_watch",
			"update_watch_overview",
		}
	do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		local actor = Instance.new("BindableEvent")
		actor.Name = "actor"
		actor.Parent = remote
		local peer = Instance.new("RemoteEvent")
		peer.Name = "peer"
		peer.Parent = remote
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

local vide = require(ReplicatedStorage.Packages.vide)
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local Components = require(UI.Components)
local ExitButton = require(UI.ExitButton)
local Hand = require(UI.Hand)
local Heading = require(UI.Heading)
local Icons = require(UI.Icons)
local ItemCard = require(UI.ItemCard)
local GunPicture = require(UI.GunPicture)
local Scrollbar = require(UI.Scrollbar)
local Showcase = require(UI.Showcase)
local TabBar = require(UI.TabBar)
local Theme = require(UI.Theme)
local UiClock = require(UI.UiClock)
local Controls = require(UI.SettingsUI.Controls)
local equipmentPieces = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.equipmentPieces)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EquipmentParts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Parts)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font

local REPO = "file:///home/molyi/Projects/KillAllTheMonsters/"
local ROOT = REPO .. "Assets/ui/hud/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = REPO .. "Assets/ui/rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = REPO .. "Assets/ui/rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = REPO .. "Assets/ui/rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = REPO .. "Assets/ui/rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = REPO .. "Assets/ui/rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = REPO .. "Assets/ui/rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = REPO .. "Assets/ui/rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = REPO .. "Assets/ui/rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = REPO .. "Assets/ui/rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = REPO .. "Assets/ui/rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = REPO .. "Assets/ui/rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = REPO .. "Assets/ui/rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = REPO .. "Assets/ui/rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = REPO .. "Assets/ui/rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = REPO .. "Assets/ui/rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = REPO .. "Assets/ui/rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = REPO .. "Assets/ui/rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = REPO .. "Assets/ui/rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = REPO .. "Assets/ui/rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
local LOCKER = REPO .. "Assets/ui/equipment/preview/locker/"
-- The Witch Hat's texture painted with its HAT slot Violet at the top to Pink at the brim (gradient_paint.py).
local HAT_GRADIENT = LOCKER .. "WitchHat_violet_pink.png"
local GRADIENT = {
	Top = ColorsCore.SWATCHES[ColorsCore.ByName.Violet].Color,
	Bottom = ColorsCore.SWATCHES[ColorsCore.ByName.Pink].Color,
}

-- The equipment's meshes and textures are the group's, which offline asset delivery refuses: each handle becomes a
-- Part with a SpecialMesh reading the local copies (Assets/models/Equipment/fetch_meshes.py), drawn at its own size.
local EQUIPMENT_FILES = REPO .. "Assets/models/Equipment/meshes/"
for _, handle in ReplicatedStorage.Models.Equipment:GetDescendants() do
	if not handle:IsA("MeshPart") then continue end
	local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
	local stand = Instance.new("Part")
	stand.Name = handle.Name
	stand.Size = handle.Size
	stand.CanCollide = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = EQUIPMENT_FILES .. string.match(handle.MeshId, "%d+")
	local map = if surface then surface.ColorMapContent.Uri else nil
	mesh.TextureId = if map then EQUIPMENT_FILES .. string.match(map, "%d+") .. ".png" else ""
	if handle:FindFirstAncestor("WitchHat") then mesh.TextureId = HAT_GRADIENT end
	mesh.Parent = stand
	for _, child in handle:GetChildren() do
		if child:IsA("Attachment") then child.Parent = stand end
	end
	stand.Parent = handle.Parent
	handle:Destroy()
end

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

-- ============================== Layout (px at 1080) ==============================

local Layout = table.freeze({
	TAB_TOP = 52,
	TAB_SCALE = 1.3,
	-- The section rail at the far left, from under Roblox's top-left buttons (159 px on the phone's 1080) down to the
	-- panels' bottom (1040, as the classes and equipment pages' panels): six cards 28 apart (a Take card 120 tall needs
	-- 22, UI.md "Brackets, picked and side by side").
	RAIL_X = 40,
	RAIL_TOP = 180,
	RAIL_CARD = Vector2.new(150, 120),
	RAIL_STEP = 148,
	-- The avatar's stage, centred between the rail and the panel.
	STAGE = Vector2.new(292, 140),
	STAGE_SIZE = Vector2.new(780, 690),
	TOOLS_Y = 852,
	TOOL = Vector2.new(170, 56),
	TOOL_GAP = 22,
	-- The panel: everything of the section, down to 1040 as the other pages' panels. It starts right of EXIT (770 to
	-- 1150 at the bottom, every screen's one way out): 30 off it, as EXIT's brackets reach 18 at a press and the
	-- panel's stand 6 out.
	PANEL = Vector2.new(1180, 165),
	PANEL_SIZE = Vector2.new(700, 875),
	HEADER = Vector2.new(24, 38),
	RULE_Y = 64,
	-- The slots, centred: what is worn.
	SLOT_TOP = 84,
	SLOT = Vector2.new(124, 140),
	SLOT_STEP = 146,
	-- ITEMS | COLORS | ADJUST across the panel, 40 under the slots; their rule parts what is worn from what to pick.
	PILLS_TOP = 264,
	PILL_RULE_Y = 334,
	-- A section with nothing to paint or adjust has its rule right under the slots.
	PLAIN_RULE_Y = 248,
	-- The first row under the rule stands as far under it as the slots stand over it (24).
	CONTENT_TOP = 358,
	PLAIN_CONTENT_TOP = 272,
	-- What the tab does, across the panel's foot (the info panel's slab: WEAR, WORN, how a locked thing is got).
	FOOT = Vector2.new(652, 60),
	FOOT_Y = 791,
	-- Four cards across, 24 apart, clear of the scrollbar's room.
	CARD = Vector2.new(140, 182),
	CARD_STEP = Vector2.new(164, 207),
	PICTURE_BOX = 112,
})

local function label(text: any, size: number, props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextSize = size,
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutomaticSize = Enum.AutomaticSize.XY,
		ZIndex = 5,
		props,
	})
end

local function always(): number
	return 1
end

local function never(): number
	return 0
end

-- ============================== Pictures ==============================

-- A model's picture, as the cards draw a look's: from its front-left a little above (205), or from behind (25) for
-- what is worn on the back.
local pictureCache: { [string]: any } = {}
local function modelPicture(name: string, yawDeg: number, isLocked: boolean, box: number): Frame
	local key = name .. yawDeg
	local picture = pictureCache[key]
	if not picture then
		local model
		if name == "Broom" then
			model = Instance.new("Model")
			local body = Instance.new("Part")
			body.Size = Vector3.new(7.5, 1.05, 1.05)
			body.Anchored = true
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = REPO .. "Assets/models/Abilities/Witch/meshes/Broom.Body.mesh"
			mesh.TextureId = REPO .. "Assets/models/Abilities/Witch/export/tex/Broom_color.png"
			mesh.Parent = body
			body.Parent = model
		else
			model = equipmentPieces.Arrange(equipmentPieces.CloneModel(name), 0.5)
		end
		picture = GunPicture.FromModel(model, yawDeg, 14)
		pictureCache[key] = picture
	end

	return GunPicture.Build(function()
		return picture
	end, {
		Tint = if isLocked then EquipmentParts.LOCKED_TINT else Palette.White,
		Transparency = if isLocked then EquipmentParts.LOCKED_TRANSPARENCY else 0,
	}, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(box, box),
	})
end

local function lookPicture(lookId: number, isLocked: boolean, box: number): Frame
	return EquipmentParts.Picture(function()
		return lookId
	end, {
		Tint = if isLocked then EquipmentParts.LOCKED_TINT else Palette.White,
		Transparency = if isLocked then EquipmentParts.LOCKED_TRANSPARENCY else 0,
	}, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(box, box),
	})
end

local function glyphPicture(glyph: string, isLocked: boolean, box: number): ImageLabel
	return Components.Picture(glyph, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(box, box),
		ImageColor3 = if isLocked then EquipmentParts.LOCKED_TINT else Palette.White,
		ImageTransparency = if isLocked then EquipmentParts.LOCKED_TRANSPARENCY else 0,
	})
end

-- An item of the mock: what it is called, its rarity, and how its picture is made.
type TItem = {
	Name: string,
	Rarity: string,
	Look: number?,
	Model: string?,
	Yaw: number?,
	Glyph: string?,
	Locked: boolean?,
	-- Where a locked one comes from, on the detail beside the slots.
	From: string?,
	Worn: boolean?,
}

-- NONE's picture: a ring struck through.
local function nonePicture(box: number): Frame
	local size = math.round(box * 0.56)
	return create("Frame")({
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke")({ Color = Palette.Lavender, Thickness = 7, Transparency = 0.15 }),
		create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 0, 0, 7),
			Rotation = -45,
			BackgroundColor3 = Palette.Lavender,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 5,
		}),
	})
end

local function pictureOf(item: TItem, box: number): Instance
	local isLocked = item.Locked == true
	if item.Name == "None" then return nonePicture(box) end
	if item.Look then return lookPicture(item.Look, isLocked, box) end
	if item.Model then return modelPicture(item.Model, item.Yaw or 205, isLocked, box) end
	return glyphPicture(item.Glyph or EIcons.Grid, isLocked, box)
end

local LOOK = EquipmentCore.LOOK_IDS
local ITEMS = {
	None = { Name = "None", Rarity = "Common", Glyph = EIcons.Grid },
	WitchHat = {
		Name = "Witch Hat",
		Rarity = "Rare",
		Look = LOOK + ECosmeticsIds.WitchHat,
		From = "Starter Pack",
		Worn = true,
	},
	Horns = { Name = "Horns", Rarity = "Legendary", Model = "Horns", From = "Minotaur", Worn = true },
	LichCrown = { Name = "Lich Crown", Rarity = "Mythic", Model = "LichCrown", From = "Lich" },
	CommanderHeadset = { Name = "Commander Headset", Rarity = "Common", Look = EEquipmentIds.CommanderHeadset },
	RexSkull = { Name = "Rex Skull", Rarity = "Epic", Look = EEquipmentIds.RexSkull },
	QueensFangs = { Name = "Queen's Fangs", Rarity = "Legendary", Look = EEquipmentIds.QueensFangs },
	KillsCrown = {
		Name = "Kills Crown",
		Rarity = "Mythic",
		Look = LOOK + ECosmeticsIds.KillsCrown,
		Locked = true,
		From = "#1 on MOST KILLS",
	},
	WaveCrown = {
		Name = "Wave Crown",
		Rarity = "Mythic",
		Look = LOOK + ECosmeticsIds.WaveCrown,
		Locked = true,
		From = "#1 on HIGHEST WAVE",
	},
	GrandCrown = {
		Name = "Grand Crown",
		Rarity = "Mythic",
		Look = LOOK + ECosmeticsIds.GrandCrown,
		Locked = true,
		From = "#1 on both boards",
	},
	Wings = { Name = "Stone Wings", Rarity = "Epic", Model = "GargoyleWings", Yaw = 20, From = "Gargoyle", Worn = true },
	Tail = { Name = "Bull Tail", Rarity = "Legendary", Model = "BullTail", Yaw = 120, From = "Minotaur", Worn = true },
	BravoPack = { Name = "Bravo Pack", Rarity = "Epic", Look = EEquipmentIds.BravoPack },
	Phylactery = { Name = "Phylactery", Rarity = "Mythic", Look = EEquipmentIds.Phylactery },
	TrophyBelt = {
		Name = "Trophy Belt",
		Rarity = "Mythic",
		Look = EEquipmentIds.TrophyBelt,
		Locked = true,
		From = "the Minotaur Bundle",
	},
	Walk = { Name = "Walk", Rarity = "Common", Glyph = EIcons.Player },
	Glide = { Name = "Glide", Rarity = "Mythic", Glyph = EIcons.ClassLich, From = "Lich", Worn = true },
	WingFlight = { Name = "Gargoyle Flight", Rarity = "Epic", Model = "GargoyleWings", Yaw = 20, From = "Gargoyle" },
	BroomRide = { Name = "Broom Ride", Rarity = "Uncommon", Model = "Broom", Yaw = 200, Locked = true, From = "Witch" },
} :: { [string]: TItem }

-- ============================== Sections ==============================

type TSection = {
	Word: string,
	Glyph: string,
	-- How many slots it has, and what each holds (an ITEMS key, or nil for empty).
	Slots: { string? },
	Items: { string },
	-- Nothing in it is painted or adjusted: no ITEMS | COLORS | ADJUST, the grid right under the slots.
	Plain: boolean?,
}

local SECTIONS: { [string]: TSection } = {
	Head = {
		Word = "HEAD",
		Glyph = EIcons.OpenHelmet,
		Slots = { "WitchHat", "Horns", false :: any },
		Items = {
			"None",
			"WitchHat",
			"Horns",
			"LichCrown",
			"CommanderHeadset",
			"RexSkull",
			"QueensFangs",
			"KillsCrown",
			"WaveCrown",
			"GrandCrown",
		},
	},
	Body = { Word = "BODY", Glyph = EIcons.Chestplate, Slots = { false :: any, false :: any }, Items = {} },
	Extras = {
		Word = "EXTRAS",
		Glyph = EIcons.Amulet,
		Slots = { "Wings", "Tail", false :: any },
		Items = { "None", "Wings", "Tail", "BravoPack", "Phylactery", "TrophyBelt" },
	},
	Aura = { Word = "AURA", Glyph = EIcons.Soul, Slots = { false :: any }, Items = {} },
	Movement = {
		Word = "MOVEMENT",
		Glyph = EIcons.Footprints,
		Slots = { "Glide" },
		Items = { "Walk", "Glide", "WingFlight", "BroomRide" },
		Plain = true,
	},
	Outfits = { Word = "OUTFITS", Glyph = EIcons.Hanger, Slots = {}, Items = {}, Plain = true },
}
local RAIL = { "Head", "Body", "Extras", "Aura", "Movement", "Outfits" }

-- ============================== Pieces ==============================

local function rail(picked: string): { Instance }
	local cards = {}
	for index, key in RAIL do
		local section = SECTIONS[key]
		local isPicked = key == picked
		cards[index] = ItemCard.Build({
			Name = section.Word,
			Size = Layout.RAIL_CARD,
			Position = UDim2.fromOffset(
				Layout.RAIL_X + Layout.RAIL_CARD.X / 2,
				Layout.RAIL_TOP + (index - 1) * Layout.RAIL_STEP + Layout.RAIL_CARD.Y / 2
			),
			Hand = Hand.React("Take"),
			Accent = if isPicked then Palette.Pink else Palette.Violet,
			Title = section.Word,
			IsSelected = function()
				return isPicked
			end,
			Picture = glyphPicture(section.Glyph, false, 52),
		})
	end
	return cards
end

-- The avatar on the stage: drawn by ror on its own (Assets/ui/equipment/preview/locker/avatar.luau: the stand-in body
-- wearing what the slots hold) and laid over the stage's art, its feet on the art's floor.
local AVATAR = table.freeze({
	SIZE = 760,
	-- The picture's feet and the body's middle across, in its own px.
	FEET_Y = 626,
	MIDDLE_X = 325,
	-- The art's floor under the stage's middle.
	FLOOR = 250,
	LIFT = 20,
})

local function stage(moment: string): Instance
	local showcase = Showcase.Build({
		Look = Showcase.GAME_LOOKS.Equipment,
		Diameter = 700,
		Floor = AVATAR.FLOOR,
		FloorSize = Vector2.new(520, 120),
		Accent = function()
			return Palette.Pink
		end,
		Shown = always,
		CheeredAt = function()
			return -math.huge
		end,
		IsActive = function()
			return true
		end,
	}, {
		Position = UDim2.new(0.5, 0, 0.5, -AVATAR.LIFT),
	}, {
		Position = UDim2.new(0.5, 0, 0.5, -AVATAR.LIFT),
		ZIndex = 4,
	})
	local floorY = Layout.STAGE_SIZE.Y / 2 - AVATAR.LIFT + AVATAR.FLOOR

	return create("Frame")({
		Name = "Stage",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(Layout.STAGE.X, Layout.STAGE.Y),
		Size = UDim2.fromOffset(Layout.STAGE_SIZE.X, Layout.STAGE_SIZE.Y),
		showcase,
		create("ImageLabel")({
			Name = "Avatar",
			BackgroundTransparency = 1,
			Image = LOCKER .. (if moment == "Adjust" then "avatar_adjust.png" else "avatar_rest.png"),
			Position = UDim2.fromOffset(Layout.STAGE_SIZE.X / 2 - AVATAR.MIDDLE_X, floorY - AVATAR.FEET_Y),
			Size = UDim2.fromOffset(AVATAR.SIZE, AVATAR.SIZE),
			ZIndex = 3,
		}),
	})
end

-- What is under the stage (the Bar control): Now (the locker's five worded plates as built, UNDO | REDO | RANDOM |
-- RESET | FRONT), Grouped (UNDO and REDO a pair of square marks, RANDOM and RESET worded apart from them, FRONT only
-- while the avatar is turned, at the disc's edge: GroupedTurned) and Corner (UNDO and REDO up at the stage's top left,
-- RANDOM and RESET under the avatar) and WithFront (Grouped with FRONT a square mark of its own at the row's end,
-- always there, dim until the avatar is turned: WithFrontTurned). The new marks are drawn from their local takes (BAR_MARKS) until they are uploaded.
local BAR_MARKS = REPO .. "Assets/ui/equipment/preview/locker/bar/"
local SQUARE = 64
local GROUP_GAP = 64

local function mark(glyph: string, size: number, props: { [any]: any }?): Instance
	local isFile = string.sub(glyph, 1, 5) == "file:"
	if not isFile then return Components.Picture(glyph, { Size = UDim2.fromOffset(size, size), ZIndex = 5, props }) end
	return create("ImageLabel")({
		BackgroundTransparency = 1,
		Image = glyph,
		Size = UDim2.fromOffset(size, size),
		ZIndex = 5,
		props,
	})
end

local function toolPlate(word: string?, glyph: string, x: number, y: number, width: number, isIdle: boolean?): Instance
	local fade = if isIdle then 0.55 else 0
	return Components.DarkPlate({ Brackets = true }, {
		Name = word or glyph,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, Layout.TOOL.Y),
		create("Frame")({
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 10),
			}),
			mark(glyph, if word then 28 else 34, { ImageTransparency = fade }),
			if word then label(word, 24, { TextTransparency = fade, ZIndex = 5 }) else nil,
		}),
	})
end

local function tools(bar: string): Frame
	local middle = Layout.STAGE.X + Layout.STAGE_SIZE.X / 2
	local y = Layout.TOOLS_Y
	local undo, redo, reset = BAR_MARKS .. "undo.png", BAR_MARKS .. "redo.png", BAR_MARKS .. "reset.png"
	local pieces = {}
	if bar == "Now" then
		local width, gap = 164, 22
		local words = {
			{ "UNDO", undo },
			{ "REDO", redo, true },
			{ "RANDOM", EIcons.Dice },
			{ "RESET", reset },
			{ "FRONT", EIcons.Player, true },
		}
		local left = middle - (#words * width + (#words - 1) * gap) / 2
		for index, entry in words do
			pieces[index] = toolPlate(entry[1], entry[2], left + (index - 1) * (width + gap), y, width, entry[3])
		end
	else
		local randomWidth, resetWidth = 190, 170
		local looks = randomWidth + Layout.TOOL_GAP + resetWidth
		local history = 2 * SQUARE + Layout.TOOL_GAP
		local hasFront = bar == "WithFront" or bar == "WithFrontTurned"
		local front = if hasFront then GROUP_GAP + SQUARE else 0
		local left = if bar == "Corner" then middle - looks / 2 else middle - (history + GROUP_GAP + looks + front) / 2
		local historyX = if bar == "Corner" then Layout.STAGE.X + 24 else left
		local historyY = if bar == "Corner" then Layout.STAGE.Y + 40 else y
		local looksX = if bar == "Corner" then left else left + history + GROUP_GAP
		table.insert(pieces, toolPlate(nil, undo, historyX, historyY, SQUARE))
		table.insert(pieces, toolPlate(nil, redo, historyX + SQUARE + Layout.TOOL_GAP, historyY, SQUARE, true))
		table.insert(pieces, toolPlate("RANDOM", EIcons.Dice, looksX, y, randomWidth))
		table.insert(pieces, toolPlate("RESET", reset, looksX + randomWidth + Layout.TOOL_GAP, y, resetWidth))
		if hasFront then
			-- Always there, dim until the avatar is turned.
			local frontX = looksX + looks + GROUP_GAP
			table.insert(pieces, toolPlate(nil, EIcons.Player, frontX, y, SQUARE, bar == "WithFront"))
		end
		if bar == "GroupedTurned" then
			-- A map's recentre button: there only while the view is off its rest.
			table.insert(pieces, toolPlate(nil, EIcons.Player, middle + 250, Layout.TOOLS_Y - 150, SQUARE))
		end
	end
	return create("Frame")({ Name = "Tools", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), pieces })
end

-- A slot tile: what the slot holds (its picture, its name), or a + when empty. `numbered` draws Just Volleyball's
-- slot number over it.
local function slotTile(index: number, count: number, key: string?, isPicked: boolean, numbered: boolean): Instance
	local item = if key then ITEMS[key] else nil
	local picture = if item
		then pictureOf(item, 92)
		else create("TextLabel")({
			Name = "Plus",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(80, 80),
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			Text = "+",
			TextSize = 64,
			TextColor3 = Palette.Lavender,
			TextTransparency = 0.2,
		})
	local accent = if item then Theme.Rarities[item.Rarity].Accent else Palette.Grey
	return ItemCard.Build({
		Name = "Slot" .. index,
		Size = Layout.SLOT,
		Position = UDim2.fromOffset(
			(Layout.PANEL_SIZE.X - (count - 1) * Layout.SLOT_STEP - Layout.SLOT.X) / 2
				+ (index - 1) * Layout.SLOT_STEP
				+ Layout.SLOT.X / 2,
			Layout.SLOT_TOP + Layout.SLOT.Y / 2
		),
		Hand = Hand.React("Take"),
		Accent = accent,
		Title = if item then string.upper(item.Name) else "EMPTY",
		Lit = function()
			return if item then 1 else 0
		end,
		IsSelected = function()
			return isPicked
		end,
		Picture = picture,
		Children = if numbered
			then {
				create("TextLabel")({
					Name = "Number",
					Position = UDim2.fromOffset(10, 6),
					Size = UDim2.fromOffset(30, 30),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					Text = tostring(index),
					TextSize = 26,
					TextColor3 = Palette.White,
					ZIndex = 7,
				}),
			}
			else nil,
	})
end

-- The grid of what a slot can hold, NONE first, owned before locked, in a scrolling window from `top` down to the foot.
local function grid(section: TSection, slotKey: string?, selected: string?, top: number): Frame
	local cards = {}
	for order, key in section.Items do
		local item = ITEMS[key]
		local column = (order - 1) % 4
		local row = (order - 1) // 4
		local rarity = Theme.Rarities[item.Rarity]
		local corner = ItemCard.TopRight(Layout.CARD.X)
		cards[order] = ItemCard.Build({
			Name = item.Name,
			Size = Layout.CARD,
			Position = UDim2.fromOffset(
				Layout.HEADER.X + column * Layout.CARD_STEP.X + Layout.CARD.X / 2,
				18 + row * Layout.CARD_STEP.Y + Layout.CARD.Y / 2
			),
			Hand = Hand.React("Take"),
			Accent = rarity.Accent,
			Title = string.upper(item.Name),
			Lit = function()
				return if item.Locked then 0 else 1
			end,
			IsSelected = function()
				return key == (selected or slotKey)
			end,
			Picture = pictureOf(item, Layout.PICTURE_BOX),
			Children = {
				EquipmentParts.Badge("Lock", ItemCard.BADGE, {
					Name = "Lock",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(corner.X, corner.Y),
					Visible = item.Locked == true,
					ZIndex = 6,
				}),
				EquipmentParts.Badge("Cosmetic", ItemCard.BADGE, {
					Name = "Worn",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(corner.X, corner.Y),
					Visible = item.Worn == true,
					ZIndex = 6,
				}),
			},
		})
	end
	local rows = math.ceil(#section.Items / 4)
	local window = Scrollbar.Window({
		Name = "Grid",
		Width = Layout.PANEL_SIZE.X,
		Top = top,
		Height = function()
			return Layout.FOOT_Y - 20 - top
		end,
		Canvas = 18 + (rows - 1) * Layout.CARD_STEP.Y + Layout.CARD.Y + Scrollbar.Room.UNDER,
		Shown = always,
	}, cards)
	return window
end

-- A colour slot's row: a chip of its colour (a gradient's two), its name and what it is painted. Rows 18 apart (an
-- Operate row reaches 10 px at a press, UI.md COLORS).
local function colorRow(
	index: number,
	name: string,
	colorA: Color3,
	colorB: Color3?,
	words: string,
	isPicked: boolean
): Instance
	local chip = create("Frame")({
		Name = "Chip",
		Position = UDim2.fromOffset(14, 9),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIGradient")({
			Rotation = 90,
			Color = ColorSequence.new(colorA, colorB or colorA),
		}),
	})
	return Components.DarkPlate({
		Brackets = true,
		BracketsClosed = function()
			return isPicked
		end,
	}, {
		Name = name,
		Position = UDim2.fromOffset(Layout.HEADER.X, Layout.CONTENT_TOP + (index - 1) * 68),
		Size = UDim2.fromOffset(300, 50),
		chip,
		label(string.upper(name), 22, { Position = UDim2.fromOffset(58, 12) }),
		label(words, 18, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 15),
			TextColor3 = Palette.Gold,
			TextXAlignment = Enum.TextXAlignment.Right,
		}),
	})
end

local function switchRow(name: string, isOn: boolean, top: number, x: number, width: number): { Instance }
	local row = {
		Id = 0,
		Label = name,
		Description = "",
		Default = false,
		Section = 1,
		IsOn = source(isOn),
		ChangedAt = source(-math.huge),
		ResetAt = source(-math.huge),
	}
	return {
		label(name, 22, { Position = UDim2.fromOffset(x, top - 13), FontFace = Font.DisplayBold }),
		Controls.Switch({ Now = UiClock.Now } :: any, row :: any, { SetToggle = function() end } :: any, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x + width - Controls.Layout.SWITCH.X / 2, top),
		}),
	}
end

-- A compact slider for a gradient's MIDDLE and BLEND: the settings slider's look (pale track, pink fill, white knob)
-- at the width a half column holds. Its name, the track and the value, `value` 0 to 1, its middle at `top`.
local function miniSlider(name: string, value: number, top: number, x: number, width: number): { Instance }
	local trackX = x + 112
	local track = width - 112 - 52
	return {
		label(name, 20, { Position = UDim2.fromOffset(x, top - 12), FontFace = Font.DisplayBold }),
		create("Frame")({
			Name = name .. "Track",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(trackX, top),
			Size = UDim2.fromOffset(track, 12),
			BackgroundColor3 = Palette.Lavender,
			BackgroundTransparency = 0.7,
			BorderSizePixel = 0,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("Frame")({
				Name = "Fill",
				Size = UDim2.fromScale(value, 1),
				BackgroundColor3 = Palette.Pink,
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			}),
		}),
		create("Frame")({
			Name = name .. "Knob",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(trackX + math.round(track * value), top),
			Size = UDim2.fromOffset(20, 34),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		}),
		label(tostring(math.round(value * 100)), 20, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromOffset(x + width, top - 12),
			TextXAlignment = Enum.TextXAlignment.Right,
		}),
	}
end

-- The colour picker: a square of the picked hue (white across, black down) with its ring where the colour is, the hue
-- bar under it, then quick picks (the slot's own colour first, then a curated few). `x` and `top` its top left.
local function picker(color: Color3, x: number, top: number, width: number): { Instance }
	local hue, saturation, value = color:ToHSV()
	local squareHeight = 196
	local pieces = {
		create("Frame")({
			Name = "Square",
			Position = UDim2.fromOffset(x, top),
			Size = UDim2.fromOffset(width, squareHeight),
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
			create("UIStroke")({ Color = Palette.Lavender, Transparency = 0.6, Thickness = 2 }),
			create("Frame")({
				Name = "White",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				create("UIGradient")({
					Transparency = NumberSequence.new(0, 1),
				}),
			}),
			create("Frame")({
				Name = "Black",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				create("UIGradient")({
					Rotation = 90,
					Transparency = NumberSequence.new(1, 0),
				}),
			}),
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(saturation, 1 - value),
				Size = UDim2.fromOffset(26, 26),
				BackgroundColor3 = color,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke")({ Color = Palette.White, Thickness = 4 }),
			}),
		}),
	}
	local hueKeys = {}
	for index = 0, 6 do
		hueKeys[index + 1] = ColorSequenceKeypoint.new(index / 6, Color3.fromHSV((index / 6) % 1, 1, 1))
	end
	local barTop = top + squareHeight + 18
	table.insert(
		pieces,
		create("Frame")({
			Name = "Hue",
			Position = UDim2.fromOffset(x, barTop),
			Size = UDim2.fromOffset(width, 26),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIGradient")({ Color = ColorSequence.new(hueKeys) }),
			create("Frame")({
				Name = "Knob",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(hue, 0.5),
				Size = UDim2.fromOffset(14, 38),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			}),
		})
	)
	-- Quick picks: six across, 18 apart (a bracketed chip's reach and its neighbour's outset, UI.md).
	local quick = { "Red", "Orange", "Gold", "Green", "Cyan", "Blue", "Violet", "Pink", "White", "Grey", "Black" }
	local chip, gap = 38, 18
	local chipsTop = barTop + 26 + 22
	for place = 0, #quick do
		local column = place % 6
		local row = place // 6
		local position = UDim2.fromOffset(x + 2 + column * (chip + gap), chipsTop + row * (chip + gap))
		if place == 0 then
			-- The slot's own colour, as COLORS' ORIGINAL.
			table.insert(
				pieces,
				Components.DarkPlate({ Brackets = true }, {
					Name = "Own",
					Position = position,
					Size = UDim2.fromOffset(chip, chip),
					Components.Picture(EIcons.Replay, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(24, 24),
						ZIndex = 5,
					}),
				})
			)
			continue
		end
		local name = quick[place]
		local isPicked = name == "Violet"
		table.insert(
			pieces,
			Components.FlatSlab({
				Face = ColorsCore.SWATCHES[ColorsCore.ByName[name]].Color,
				Marks = false,
				Brackets = isPicked,
				BracketsClosed = function()
					return isPicked
				end,
			}, {
				Name = name,
				Position = position,
				Size = UDim2.fromOffset(chip, chip),
			})
		)
	end
	return pieces
end

-- COLORS: the slots' rows, the picked one's gradient (two stops, where they meet, how soft) on the left; the picker for
-- the stop picked on the right.
local function colors(): Frame
	local violet, pink = GRADIENT.Top, GRADIENT.Bottom
	local plum = ColorsCore.SWATCHES[ColorsCore.ByName.Plum].Color
	local gold = ColorsCore.SWATCHES[ColorsCore.ByName.Gold].Color
	local left, column = Layout.HEADER.X, 300
	local pieces = {
		colorRow(1, "Hat", violet, pink, "VIOLET > PINK", true),
		colorRow(2, "Ribbon", plum, nil, "PLUM", false),
		colorRow(3, "Trim", gold, nil, "GOLD", false),
	}
	local top = Layout.CONTENT_TOP + 3 * 68 - 18 + 30
	for _, piece in switchRow("GRADIENT", true, top + 10, left, column) do
		table.insert(pieces, piece)
	end
	-- The two stops, 24 apart (16, the rule's least, read as touching): TOP picked, the picker's colour.
	for index, stop in { { "TOP", violet, true }, { "BOTTOM", pink, false } } do
		table.insert(
			pieces,
			Components.DarkPlate({
				Brackets = true,
				BracketsClosed = function()
					return stop[3]
				end,
			}, {
				Name = stop[1],
				Position = UDim2.fromOffset(left + (index - 1) * 162, top + 48),
				Size = UDim2.fromOffset(138, 50),
				create("Frame")({
					Position = UDim2.fromOffset(10, 13),
					Size = UDim2.fromOffset(24, 24),
					BackgroundColor3 = stop[2],
					BorderSizePixel = 0,
					ZIndex = 5,
					create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
				}),
				label(stop[1], 20, { Position = UDim2.fromOffset(42, 13) }),
			})
		)
	end
	for _, piece in miniSlider("MIDDLE", 0.55, top + 132, left, column) do
		table.insert(pieces, piece)
	end
	for _, piece in miniSlider("BLEND", 0.8, top + 174, left, column) do
		table.insert(pieces, piece)
	end
	local pickerX = left + column + 30
	for _, piece in picker(violet, pickerX, Layout.CONTENT_TOP, Layout.PANEL_SIZE.X - 24 - pickerX) do
		table.insert(pieces, piece)
	end
	return create("Frame")({ Name = "Colors", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), pieces })
end

-- ADJUST: a settings row a slider, each with its own reset, 16 apart (settings' pitch).
local ROW_ACCENT = Color3.fromRGB(118, 93, 180)
local ROW_FACE = Color3.fromRGB(26, 17, 48)
local function adjust(): Frame
	local pieces = {}
	local rows = { { "HEIGHT", 62 }, { "FORWARD", 64 }, { "SIDEWAYS", 50 }, { "TURN", 50 }, { "SIZE", 50 } }
	local width, height, pitch = Layout.PANEL_SIZE.X - 48, 62, 78
	for index, pair in rows do
		local value = pair[2]
		local row = {
			Id = 0,
			Label = pair[1],
			Default = 50,
			Min = 0,
			Max = 100,
			Value = source(value),
			IsDragging = source(false),
			ResetAt = source(-math.huge),
		}
		local actions = { DragSlider = function() end, ReleaseSlider = function() end, ResetSlider = function() end }
		table.insert(
			pieces,
			Components.Card({ Accent = ROW_ACCENT, Face = ROW_FACE, Tint = 0.1, Edge = 2, Wide = true }, {
				Name = pair[1],
				Position = UDim2.fromOffset(Layout.HEADER.X, Layout.CONTENT_TOP + (index - 1) * pitch),
				Size = UDim2.fromOffset(width, height),
				label(pair[1], 24, { Position = UDim2.fromOffset(20, 18) }),
				Controls.Slider(row :: any, actions :: any, always, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					-- The track's middle: its left end 170 in, so its value stands clear of the reset.
					Position = UDim2.fromOffset(170 + Controls.Layout.TRACK.X / 2, height / 2),
				}, function()
					return false
				end),
				Controls.Reset({ Now = UiClock.Now } :: any, function()
					return value ~= 50
				end, function()
					return -math.huge
				end, function() end, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(width - 36, height / 2),
				}, function()
					return false
				end),
			})
		)
	end
	return create("Frame")({ Name = "Adjust", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), pieces })
end

-- The panel's foot: what the tab does. ITEMS: WORN / WEAR, or how a locked thing is got; COLORS: RANDOM | RESET; ADJUST:
-- RESET ALL, centred.
local function foot(pill: number, item: TItem?): Instance
	local x, y = Layout.HEADER.X, Layout.FOOT_Y
	if pill == 3 then
		return Controls.ResetSlab("RESET ALL", function()
			return true
		end, function() end, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.PANEL_SIZE.X / 2, y),
			Size = UDim2.fromOffset(360, Layout.FOOT.Y),
		})
	end
	if pill == 2 then
		local half = (Layout.FOOT.X - 22) / 2
		local function plate(index: number, word: string, glyph: string): Instance
			return Components.DarkPlate({ Brackets = true }, {
				Name = word,
				Position = UDim2.fromOffset(x + (index - 1) * (half + 22), y),
				Size = UDim2.fromOffset(half, Layout.FOOT.Y),
				create("Frame")({
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 4,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 12),
					}),
					Components.Picture(glyph, { Size = UDim2.fromOffset(30, 30), ZIndex = 5 }),
					label(word, 25, { ZIndex = 5 }),
				}),
			})
		end
		return create("Frame")({
			Name = "Foot",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			plate(1, "RANDOM", EIcons.Dice),
			plate(2, "RESET", EIcons.Replay),
		})
	end
	local isLocked = item ~= nil and item.Locked == true
	local isClass = isLocked
		and (item.From == "Witch" or item.From == "Gargoyle" or item.From == "Minotaur" or item.From == "Lich")
	local words = if not item
		then "EMPTY"
		elseif isClass then `GET THE {string.upper(item.From or "")}`
		elseif isLocked then "LOCKED"
		elseif item.Worn then "WORN"
		else "WEAR"
	local kind = if isClass then "Gold" elseif isLocked or not item then "Off" else "Go"
	return Components.Slab({ Kind = kind, Marks = true, Brackets = true }, {
		Name = "Foot",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(Layout.FOOT.X, Layout.FOOT.Y),
		create("Frame")({
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 12),
			}),
			if item
					and item.Worn
					and not isLocked
				then Components.Picture(EIcons.Check, { Size = UDim2.fromOffset(32, 32), ZIndex = 6 })
				else nil,
			label(words, 30, {
				ZIndex = 6,
				TextColor3 = if isClass then Palette.Ink else Palette.White,
			}),
		}),
	})
end

-- OUTFITS: the looks saved, each a picture of the avatar wearing it (slots, aura, movement and colours, never the
-- class), three across, 24 apart and 24 under the header's rule; the empty ones a + to save the look worn into.
local OUTFIT = table.freeze({
	CARD = Vector2.new(196, 236),
	STEP = Vector2.new(220, 260),
	TOP = 88,
	PICTURE = 200,
	SAVED = { "WITCH WINGS", "LICH KING", "KNIGHT", "T-REX" },
	SLOTS = 6,
	WORN = 1,
	PICKED = 2,
})

local function outfits(): Frame
	local cards = {}
	for index = 1, OUTFIT.SLOTS do
		local name = OUTFIT.SAVED[index]
		local column = (index - 1) % 3
		local row = (index - 1) // 3
		local picture = if name
			then create("ImageLabel")({
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(OUTFIT.PICTURE, OUTFIT.PICTURE),
				BackgroundTransparency = 1,
				Image = LOCKER .. `outfit_{index}.png`,
				ZIndex = 4,
			})
			else create("TextLabel")({
				Name = "Plus",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(90, 90),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				Text = "+",
				TextSize = 80,
				TextColor3 = Palette.Lavender,
				TextTransparency = 0.2,
			})
		local corner = ItemCard.TopRight(OUTFIT.CARD.X)
		cards[index] = ItemCard.Build({
			Name = name or "Empty",
			Size = OUTFIT.CARD,
			Position = UDim2.fromOffset(
				Layout.HEADER.X + column * OUTFIT.STEP.X + OUTFIT.CARD.X / 2,
				OUTFIT.TOP + row * OUTFIT.STEP.Y + OUTFIT.CARD.Y / 2
			),
			Hand = Hand.React("Take"),
			Accent = if name then Palette.Violet else Palette.Grey,
			Title = name or "SAVE HERE",
			Lit = function()
				return if name then 1 else 0
			end,
			IsSelected = function()
				return index == OUTFIT.PICKED
			end,
			Picture = picture,
			Children = {
				EquipmentParts.Badge("Cosmetic", ItemCard.BADGE, {
					Name = "Worn",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(corner.X, corner.Y),
					Visible = index == OUTFIT.WORN,
					ZIndex = 6,
				}),
			},
		})
	end
	return create("Frame")({ Name = "Outfits", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), cards })
end

-- OUTFITS' foot: WEAR the one picked, or save the look worn over it.
local function outfitFoot(): Instance
	local half = (Layout.FOOT.X - 22) / 2
	return create("Frame")({
		Name = "Foot",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Components.Slab({ Kind = "Go", Marks = true, Brackets = true }, {
			Name = "Wear",
			Position = UDim2.fromOffset(Layout.HEADER.X, Layout.FOOT_Y),
			Size = UDim2.fromOffset(half, Layout.FOOT.Y),
			label("WEAR", 30, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 6,
			}),
		}),
		Components.DarkPlate({ Brackets = true }, {
			Name = "Save",
			Position = UDim2.fromOffset(Layout.HEADER.X + half + 22, Layout.FOOT_Y),
			Size = UDim2.fromOffset(half, Layout.FOOT.Y),
			label("SAVE OVER", 25, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			}),
		}),
	})
end

local function panel(moment: string, sectionKey: string, numbered: boolean): Instance
	local section = SECTIONS[sectionKey]
	local pickedSlot = if moment == "Adjust" then 2 else 1
	local slotKey = section.Slots[pickedSlot] or nil
	local selected = if moment == "Movement" then "BroomRide" else slotKey
	local item = if selected then ITEMS[selected] else nil
	local pill = if moment == "Colors" then 2 elseif moment == "Adjust" then 3 else 1

	local owned, total = 0, 0
	for _, key in section.Items do
		if key == "None" then continue end
		total += 1
		if not ITEMS[key].Locked then
			owned += 1
		end
	end

	local slots = {}
	for index, key in section.Slots do
		slots[index] = slotTile(index, #section.Slots, key or nil, index == pickedSlot, numbered)
	end

	-- The grid's window starts a card's top margin (18) over its first row.
	local top = (if section.Plain then Layout.PLAIN_CONTENT_TOP else Layout.CONTENT_TOP) - 18
	local isOutfits = sectionKey == "Outfits"
	local content = if isOutfits
		then outfits()
		elseif pill == 2 then colors()
		elseif pill == 3 then adjust()
		else grid(section, slotKey, selected, top)
	local now = UiClock.Now()

	return Components.Panel({ Tall = true, Brackets = true, BracketLength = 24 }, {
		Name = "Panel",
		Position = UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y),
		Size = UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y),
		ZIndex = 2,
		Heading.Title("Panel", { Text = section.Word, Glyph = section.Glyph }, {
			Position = UDim2.fromOffset(Layout.HEADER.X, Layout.HEADER.Y),
		}),
		Heading.Info({ Text = if isOutfits then `{#OUTFIT.SAVED} / 9 SAVED` else `{owned} / {total} OWNED` }, {
			Position = UDim2.fromOffset(Layout.PANEL_SIZE.X - 24, Layout.HEADER.Y + 2),
		}),
		Heading.Rule({ Width = Layout.PANEL_SIZE.X - 48, Drawn = always }, {
			Position = UDim2.fromOffset(Layout.HEADER.X, Layout.RULE_Y),
			ZIndex = 4,
		}),
		slots,
		if isOutfits
			then nil
			elseif section.Plain then Heading.Rule({ Width = Layout.PANEL_SIZE.X - 48, Drawn = always }, {
				Position = UDim2.fromOffset(Layout.HEADER.X, Layout.PLAIN_RULE_Y),
				ZIndex = 4,
			})
			else TabBar.Build({
				Tabs = {
					{ Word = "ITEMS", Glyph = EIcons.Grid },
					{ Word = "COLORS", Glyph = EIcons.Pencil },
					{ Word = "ADJUST", Glyph = EIcons.Gear },
				},
				Picked = function()
					return pill
				end,
				PickedAt = function()
					return -math.huge
				end,
				Pick = function() end,
				IsOpen = function()
					return true
				end,
				OpenedAt = function()
					return now - 10
				end,
				Now = UiClock.Now,
				Elapsed = function()
					return 10
				end,
				Origin = function()
					return Vector2.new(0, Layout.PILLS_TOP - TabBar.Layout.TAB_Y)
				end,
				Width = Layout.PANEL_SIZE.X,
				Fill = true,
				-- Fill keeps a tab's least width (186), wider than this panel's share: centred, the bar stays even.
				Centered = true,
				HasRule = true,
			}),
		content,
		if isOutfits then outfitFoot() else foot(pill, item),
	})
end

local function topTabs(): { Instance }
	local now = UiClock.Now()
	return TabBar.Build({
		Tabs = {
			{ Word = "CLASSES", Glyph = EIcons.Helmet },
			{ Word = "EQUIPMENT", Glyph = EIcons.UpgradeArmor },
			{ Word = "COSMETICS", Glyph = EIcons.Hanger },
		},
		Picked = function()
			return 3
		end,
		PickedAt = function()
			return -math.huge
		end,
		Pick = function() end,
		IsOpen = function()
			return true
		end,
		OpenedAt = function()
			return now - 10
		end,
		Now = UiClock.Now,
		Elapsed = function()
			return 10
		end,
		Origin = function()
			return Vector2.new(0, Layout.TAB_TOP - TabBar.Layout.TAB_Y)
		end,
		Width = 1920,
		Centered = true,
		Scale = Layout.TAB_SCALE,
	})
end

return {
	vide = vide,
	controls = {
		Moment = { "Head", "Extras", "Colors", "Adjust", "Movement", "Outfits" },
		Slots = { "Pictures", "Numbers" },
		Bar = { "Now", "Grouped", "GroupedTurned", "Corner", "WithFront", "WithFrontTurned" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local numbered = props.controls.Slots() == "Numbers"
		local sectionKey = if moment == "Extras" or moment == "Movement" or moment == "Outfits" then moment else "Head"

		-- Laid out on his 1920 x 1080 and spread to a wider screen as the classes page is (pageSpread): the rail keeps
		-- the left edge, the panel the right, the stage, tabs and EXIT the middle.
		local width = math.max(1920, (workspace.CurrentCamera :: Camera).ViewportSize.X)
		local spread = math.floor((width - 1920) / 2)
		local function band(name: string, x: number, children: { any }): Frame
			return create("Frame")({
				Name = name,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(x, 0),
				Size = UDim2.fromOffset(1920, 1080),
				children,
			})
		end
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(width, 1080),
			band("Left", 0, { rail(sectionKey) }),
			band("Middle", spread, {
				topTabs(),
				stage(moment),
				tools(props.controls.Bar()),
				ExitButton.Build(never, function() end),
			}),
			band("Right", 2 * spread, { panel(moment, sectionKey, numbered) }),
		})
		swapImages(root)
		return root
	end,
}
