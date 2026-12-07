-- The lobby's classes screen on its EQUIPMENT or COSMETICS tab with a fixed state, for rur to render beside the designer's
-- Equipment render (Assets/ui/UIMatt/renders/06_Equipment.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Equipment.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (the page up and settled on the helmet, worn), Tab (EQUIPMENT picked 0.2 s in: the page fading in over
-- the classes page), Pick (the shoulders picked 0.2 s in), Equip (the shoulders put on 0.2 s in), Bundle (the Trophy
-- Belt, which only the Minotaur bundle gives: its slab names the bundle), Locked (the hip pack
-- picked and its slab pressed 0.2 s in: refused, where it comes from opened), Filter (TORSO picked 0.2 s in), Close
-- (the screen shutting 0.2 s in), Set (the Spider Legs picked with the whole Brood set worn), Part (the Queen's Fangs
-- picked, the only piece of its set worn), Skin (COSMETICS on the Witch Hat, not owned: its slab names the Starter
-- Pack), Cosmetic (COSMETICS: the helmet and the Spider Legs worn, the head drawn as the Rex Skull, the torso bare),
-- UseLook (COSMETICS: the Rex Skull put on the head 0.2 s in), Hat (COSMETICS: the Witch Hat owned and on the head, no
-- helmet worn), Looks (COSMETICS picked from EQUIPMENT 0.2 s in: the contents deal in again), Ghost (EQUIPMENT: the
-- Queen's Fangs put in the head slot 0.2 s in, under the Rex Skull's look: its ghost lands and melts), HideSlot
-- (COSMETICS: the head drawn bare 0.2 s in), Crown (COSMETICS on the Grand Crown, its ? opened 0.2 s in), Aura
-- (COSMETICS on its AURA tab, the Lich Aura owned and worn: the fifth slot and an aura's picture), Tyrant (the
-- Rex Legs picked with the whole Tyrant set worn: the longest trick sentence and the set's text row), Skull (the Rex
-- Skull alone), Plate (the Fossil Plate with the skull, two of its set), and COLORS on the Witch Hat (owned, worn): Paint (painting it with
-- the pass, RIBBON picked), PaintLocked (without the pass: a try-on, UNLOCK COLORS on the slab), PaintPick (Pink thrown at
-- the hat 1 s in: the card's pop, the paint's flight and the wave), Random (RANDOM rolled 1 s in), Unlocked (the pass
-- arriving 1 s into a try-on: the locks come off), PieceColors (COSMETICS on the Knight Helmet's own look, worn and
-- painted: COLORS beside OVERLAP), PaintPiece (painting the Spider Legs' own look with the pass, its four rows),
-- AuraColors (Aura's, the Lich Aura saved in Red fire and Gold souls: its white picture in Red) and PaintAura (painting
-- it with the pass, FIRE picked), for `rur-native sequence`.
-- Owned is what the player has got. The avatar is the classes story's blocky stand-in, with an R6 body's attachments
-- for the pieces. rur reads the project file as plain JSON, so strip its comments into a copy first. The group-owned
-- images 403 offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

-- The ECS world's debugger (jabby) waits on a client for the remotes its server makes, and offline there is no server.
-- The page reaches it (AbilityPicture, copyCharacter, BodyPoseController, the World), so they are made before it loads.
-- The names are jabby 0.2.3's (its modules/remotes.luau).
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
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local Classes = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Classes)
local EquipmentParts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Parts)
local EquipmentScreen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Screen)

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
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
local MOMENT_AT = 0.2
local PAINT_AT = 1
-- The equipment's meshes and textures are the group's, which offline asset delivery refuses, and a MeshPart's MeshId
-- cannot be written: each handle is swapped for a Part with a SpecialMesh reading the local copies, each named by its
-- id (Assets/models/Equipment/fetch_meshes.py). The mesh is drawn at its own size, as the MeshPart draws it.
local EQUIPMENT_FILES = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/Equipment/meshes/"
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
	-- The renderer knows the map by its Content property only.
	local map = if surface then surface.ColorMapContent.Uri else nil
	mesh.TextureId = if map then EQUIPMENT_FILES .. string.match(map, "%d+") .. ".png" else ""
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

-- A blocky R6 body in plain colours, its root at the origin, with the attachments an R6 body carries for accessories.
local function dummy(): Model
	local model = Instance.new("Model")
	model.Name = "Avatar"
	local parts = {
		{ "HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), Color3.fromRGB(255, 255, 255), 1 },
		{ "Torso", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), Color3.fromRGB(52, 142, 64), 0 },
		{ "Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), Color3.fromRGB(245, 205, 48), 0 },
		{ "Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), Color3.fromRGB(245, 205, 48), 0 },
		{ "Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), Color3.fromRGB(245, 205, 48), 0 },
		{ "Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), Color3.fromRGB(13, 105, 172), 0 },
		{ "Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), Color3.fromRGB(13, 105, 172), 0 },
	}
	local attachments = {
		Head = { HatAttachment = Vector3.new(0, 0.6, 0) },
		Torso = { WaistCenterAttachment = Vector3.new(0, -1, 0) },
		["Left Arm"] = { LeftShoulderAttachment = Vector3.new(0, 1, 0) },
		["Right Arm"] = { RightShoulderAttachment = Vector3.new(0, 1, 0) },
		["Left Leg"] = { LeftFootAttachment = Vector3.new(0, -1, 0) },
		["Right Leg"] = { RightFootAttachment = Vector3.new(0, -1, 0) },
	}
	for _, spec in parts do
		local part = Instance.new("Part")
		part.Name = spec[1]
		part.Size = spec[2]
		part.CFrame = CFrame.new(spec[3])
		part.Color = spec[4]
		part.Transparency = spec[5]
		part.Anchored = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		for name, at in attachments[spec[1]] or {} do
			local attachment = Instance.new("Attachment")
			attachment.Name = name
			attachment.Position = at
			attachment.Parent = part
		end
		if spec[1] == "HumanoidRootPart" then model.PrimaryPart = part end
	end
	return model
end

local function noop() end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Tab",
			"Pick",
			"Equip",
			"Locked",
			"Bundle",
			"Filter",
			"Close",
			"Set",
			"Part",
			"Skin",
			"Cosmetic",
			"UseLook",
			"Hat",
			"Overlap",
			"Looks",
			"Ghost",
			"HideSlot",
			"Crown",
			"Aura",
			"Tyrant",
			"Skull",
			"Plate",
			"Paint",
			"PaintLocked",
			"PaintPick",
			"Random",
			"Unlocked",
			"PieceColors",
			"PaintPiece",
			"AuraColors",
			"PaintAura",
		},
		-- What the player has got besides the helmet everybody has.
		Owned = { "Shoulders", "None", "All" },
		-- The art behind the avatar (Showcase.LOOKS); Game is the look the game draws.
		Look = { "Game", table.unpack(Showcase.LOOKS) },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local look = props.controls.Look()
		Showcase.Looks.Equipment = if look == "Game" then Showcase.GAME_LOOKS.Equipment else look
		local ownedPick = props.controls.Owned()
		-- A paint moment waits for the swatches to have dealt in.
		local at = UiClock.Now()
			+ (
				if string.find(moment, "Paint")
						or moment == "Random"
						or moment == "Unlocked"
					then PAINT_AT
					else MOMENT_AT
			)
		local helmet, shoulders, hipPack =
			EEquipmentIds.KnightHelmet, EEquipmentIds.KnightShoulders, EEquipmentIds.HipPack
		local brood = { EEquipmentIds.QueensFangs, EEquipmentIds.SpiderLegs, EEquipmentIds.SilkBoots }
		local tyrant = { EEquipmentIds.RexSkull, EEquipmentIds.FossilPlate, EEquipmentIds.RexLegs }
		local skull = tyrant[1]
		-- A piece's own look on COSMETICS, painted: the helmet's, or the Spider Legs' being painted.
		local pieceLook = if moment == "PieceColors" then helmet elseif moment == "PaintPiece" then brood[2] else nil
		-- The Lich Aura on the AURA tab, painted in AuraColors and PaintAura.
		local isAura = moment == "Aura" or moment == "AuraColors" or moment == "PaintAura"
		local isAuraPainted = moment == "AuraColors" or moment == "PaintAura"
		-- Painting the Witch Hat (COLORS), with the pass or trying colours on without it, or a piece's look.
		local isPaint = moment == "Paint"
			or moment == "PaintLocked"
			or moment == "PaintPick"
			or moment == "Random"
			or moment == "Unlocked"
			or moment == "PaintPiece"
			or moment == "PaintAura"
		local hasPass = moment == "Paint"
			or moment == "PaintPick"
			or moment == "Random"
			or moment == "PieceColors"
			or moment == "PaintPiece"
			or isAuraPainted
		-- The Witch Hat got and worn: Overlap wears it over the helmet, both drawn.
		local isHat = moment == "Hat" or moment == "Overlap" or (isPaint and not pieceLook and not isAura)
		local isLooks = moment == "Cosmetic" or moment == "UseLook" or moment == "Ghost" or isHat
		-- The moments on the COSMETICS tab.
		local isCosmeticsTab = moment == "Skin"
			or moment == "Cosmetic"
			or moment == "UseLook"
			or isHat
			or moment == "Looks"
			or moment == "HideSlot"
			or moment == "Crown"
			or isAura
			or pieceLook ~= nil
		local witchHat = EquipmentCore.LOOK_IDS + ECosmeticsIds.WitchHat
		local lichAura = EquipmentCore.LOOK_IDS + ECosmeticsIds.LichAura
		local byName = ColorsCore.ByName
		local saved = if hasPass then { byName.Navy, byName.Sky, byName.Silver } else { 0, 0, 0 }
		local pieceSaved = { byName.Black, byName.Crimson, byName.Silver, byName.Cyan }
		local auraSaved = { byName.Red, byName.Gold }
		local picks = if moment == "PaintLocked" or moment == "Unlocked"
			then { byName.Crimson, byName.Black, byName.Gold }
			elseif pieceLook then pieceSaved
			elseif isAuraPainted then auraSaved
			else saved
		local selectedLook = if pieceLook
			then pieceLook
			elseif moment == "Skin" or isHat then witchHat
			elseif moment == "Cosmetic" or moment == "UseLook" then skull
			elseif moment == "Crown" then EquipmentCore.LOOK_IDS + ECosmeticsIds.GrandCrown
			elseif isAura then lichAura
			else helmet
		local isSets = moment == "Set"
			or moment == "Part"
			or moment == "Skin"
			or moment == "Tyrant"
			or moment == "Skull"
			or moment == "Plate"
			or isLooks
			or pieceLook ~= nil
		local owned = { [helmet] = true }
		if ownedPick ~= "None" then owned[shoulders] = true end
		if ownedPick == "All" or isSets then
			for _, itemId in EEquipmentIds :: { [string]: number } do
				owned[itemId] = true
			end
		end

		local selected = if moment == "Pick"
				or moment == "Equip"
				or moment == "Filter"
			then shoulders
			elseif moment == "Locked" then hipPack
			elseif moment == "Bundle" then EEquipmentIds.TrophyBelt
			elseif moment == "Set" then brood[2]
			elseif moment == "Part" or moment == "Ghost" then brood[1]
			elseif moment == "Cosmetic" or moment == "UseLook" then skull
			elseif moment == "Tyrant" then tyrant[3]
			elseif moment == "Skull" then tyrant[1]
			elseif moment == "Plate" then tyrant[2]
			else helmet
		local equipped: { [string]: number } = if moment == "Set"
			then { Head = brood[1], Torso = brood[2], Legs = brood[3] }
			elseif moment == "Part" then { Head = brood[1] }
			elseif moment == "Cosmetic" then { Head = helmet, Torso = brood[2] }
			elseif moment == "Hat" then {}
			elseif moment == "Tyrant" then { Head = tyrant[1], Torso = tyrant[2], Legs = tyrant[3] }
			elseif moment == "Skull" then { Head = tyrant[1] }
			elseif moment == "Plate" then { Head = tyrant[1], Torso = tyrant[2] }
			elseif moment == "PaintPiece" then { Head = helmet, Torso = brood[2] }
			else { Head = helmet }
		local lobby = {
			Scale = source(1),
			PageScale = source(1),
			Now = source(os.clock()),
			IsClassesOpen = source(moment ~= "Close"),
			ClassesToggledAt = source(if moment == "Close" then at else -math.huge),
			ClassesPage = source(if isCosmeticsTab then "Cosmetics" else "Equipment"),
			ClassesPageAt = source(if moment == "Tab" then at else -math.huge),
			ClassesTabAt = source(if moment == "Tab" or moment == "Looks" then at else -math.huge),
			ShownClass = source(EClassesIds.Human),
			ClassPickedAt = source(-math.huge),
			OwnedClasses = source({ [EClassesIds.Human] = true }),
			EquippedClass = source(EClassesIds.Human),
			ClassEquippedAt = source(-math.huge),
			HiddenMarks = source({}),
			MarksAsked = source(0),
			MarksChangedFor = source(0),
			MarksChangedAt = source(-math.huge),
			ShownAbility = source(1),
			IsAbilityHelpOpen = source(false),
			AbilityPickedAt = source(-math.huge),
			ClassLevels = source({ [EClassesIds.Human] = { 1, 1, 1 } }),
			Gems = source(0),
			UpgradeAsks = source({}),
			UpgradeFlights = source({}),
			UpgradeRefusedAt = source(-math.huge),
			GemsGlyph = source(nil),
			Avatar = source(dummy()),
			Doll = source(dummy()),
			WornLooks = source({}),
		}
		local state = {
			Now = source(os.clock()),
			IsShown = source(moment ~= "Close"),
			ShownAt = source(if moment == "Tab" or moment == "Close" then at else -math.huge),
			IsByScreen = source(moment == "Close"),
			Mode = source(if isCosmeticsTab then "Cosmetics" else "Equipment"),
			ModeAt = source(if moment == "Looks" then at else -math.huge),
			Filter = source(if moment == "Filter" then "Torso" elseif isAura then "Aura" else "All"),
			FilterAt = source(if moment == "Filter" then at else -math.huge),
			Selected = source(selected),
			SelectedAt = source(
				if moment == "Pick" or moment == "Locked" or moment == "Filter" then at else -math.huge
			),
			SelectedLook = source(selectedLook),
			Owned = source(owned),
			OwnedLooks = source(if isHat then { [witchHat] = true } elseif isAura then { [lichAura] = true } else {}),
			Equipped = source(equipped),
			Hidden = source(if moment == "Cosmetic" then { Torso = true } else {}),
			Looks = source(
				if moment == "Cosmetic" or moment == "Ghost"
					then { Head = skull }
					elseif isHat then { Head = witchHat }
					elseif isAura then { Aura = lichAura }
					else {}
			),
			Overlaid = source(if moment == "Overlap" then { Head = true } else {}),
			Pending = source(nil),
			ChangedItem = source(if moment == "Overlap" then witchHat else 0),
			ChangedSlot = source(if moment == "Overlap" then "Head" else ""),
			Change = source(if moment == "Overlap" then "Overlap" else "Equip"),
			ChangedAt = source(if moment == "Overlap" then at else -math.huge),
			RefusedAt = source(if moment == "Locked" then at else -math.huge),
			IsHelpOpen = source(false),
			HelpAt = source(-math.huge),
			IsPainting = source(isPaint),
			PaintingAt = source(-math.huge),
			PaintSlot = source(if moment == "Paint" then 2 else 1),
			PaintSlotAt = source(-math.huge),
			Paints = source(
				if pieceLook
					then { [pieceLook] = pieceSaved }
					elseif isAuraPainted then { [lichAura] = auraSaved }
					else { [witchHat] = saved }
			),
			Picks = source(picks),
			Brushed = source(picks),
			BrushedAt = source(-math.huge),
			Stroke = source(nil),
			Roll = source(nil),
			HasPass = source(hasPass),
			UnlockedAt = source(-math.huge),
			Avatar = source(dummy()),
			BodyClass = source(0),
			AreMarksHidden = source(false),
		}
		local actions = {
			Filter = noop,
			Select = noop,
			Press = noop,
			Overlap = noop,
			PickSlot = noop,
			TakeOffSlot = noop,
			ToggleHelp = noop,
			TogglePaint = noop,
			PickPaintSlot = noop,
			PickSwatch = noop,
			Randomize = noop,
			ResetPaint = noop,
			BuyPass = noop,
			Stir = noop,
		}
		local isDone = false
		RunService.Heartbeat:Connect(function()
			local now = UiClock.Now()
			lobby.Now(now)
			state.Now(now)
			if isDone or now < at then return end
			isDone = true
			if moment == "PaintPick" then
				local picked = table.clone(picks)
				picked[1] = byName.Pink
				state.Picks(picked)
				-- Painted at once, as init's throw has it.
				state.Stroke({ Kind = "Pick", Swatch = byName.Pink, Slot = 1, At = now })
				state.Brushed(picked)
				state.BrushedAt(now)
			elseif moment == "Random" then
				local final = ColorsCore.Harmony(3, Random.new(5))
				local timing = EquipmentParts.Timing
				local steps = {}
				local shown, stepAt = table.clone(picks), now
				local random = Random.new(9)
				for index = 1, timing.ROLL_STEPS do
					local share = (index - 1) / (timing.ROLL_STEPS - 1)
					stepAt += timing.ROLL_FIRST + (timing.ROLL_LAST - timing.ROLL_FIRST) * share * share
					local step = table.clone(shown)
					for slot = 1, 3 do
						step[slot] = if index >= timing.ROLL_STEPS - (3 - slot)
							then final[slot]
							else random:NextInteger(1, #ColorsCore.SWATCHES)
					end
					shown = step
					steps[index] = { At = stepAt, Picks = step }
				end
				state.Picks(final)
				state.Roll({ At = now, Steps = steps })
				task.delay(stepAt - now, function()
					local thrownAt = UiClock.Now()
					state.Stroke({ Kind = "Random", Swatch = 0, Slot = 0, At = thrownAt })
					state.Brushed(final)
					state.BrushedAt(thrownAt)
				end)
			elseif moment == "Unlocked" then
				state.HasPass(true)
				state.UnlockedAt(now)
			end
			if moment == "Equip" then
				vide.batch(function()
					state.Equipped({ Head = helmet, Torso = shoulders })
					state.ChangedItem(shoulders)
					state.ChangedSlot("Torso")
					state.Change("Equip")
					state.ChangedAt(now)
				end)
			elseif moment == "UseLook" or moment == "Ghost" or moment == "HideSlot" then
				vide.batch(function()
					if moment == "UseLook" then
						state.Looks({ Head = skull })
					elseif moment == "Ghost" then
						state.Equipped({ Head = brood[1] })
					else
						state.Hidden({ Head = true })
					end
					state.ChangedItem(if moment == "UseLook" then skull elseif moment == "Ghost" then brood[1] else 0)
					state.ChangedSlot("Head")
					state.Change(
						if moment == "UseLook" then "Cosmetic" elseif moment == "Ghost" then "Equip" else "Hide"
					)
					state.ChangedAt(now)
				end)
			elseif moment == "Locked" or moment == "Crown" then
				state.IsHelpOpen(true)
				state.HelpAt(now)
			end
		end)

		local gui = Classes.Build(lobby, {
			CloseClasses = noop,
			PickClass = noop,
			PickAbility = noop,
			UpgradeAbility = noop,
			EquipClass = noop,
			GetClass = noop,
			PickClassesPage = noop,
		}, {
			Pieces = EquipmentScreen.Build(state, actions),
			FadeSeconds = EquipmentParts.Timing.FADE,
		})
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		})
		for _, child in gui:GetChildren() do
			child.Parent = root
		end
		swapImages(root)
		return root
	end,
}
