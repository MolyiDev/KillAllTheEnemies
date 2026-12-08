-- What each player shows of their equipment (Equipment.Worn, EquipmentService: each slot's cosmetic, else the piece it
-- holds, unless it is drawn bare), drawn on every character by every client in both places: each piece's accessories
-- welded to the body by their attachments (equipmentPieces), in a folder of their own outside the character
-- (wornLooks: a glow write inside a Humanoid's model rebuilds the whole avatar). Put on, a piece falls onto its spot
-- and knocks; taken off, it is flicked away. The avatar's own accessories a shown piece covers (a helm over the hats
-- and hair) are hidden while it is on. First person hides the local player's pieces with the head. A piece with moving
-- parts (a tail, a jaw: Joints) moves them on every body near the camera. A player's
-- class's marks (TClass.Marks: the Minotaur's horns and tail, the Lich's crown, the Gargoyle's wings, which beat on its
-- body's wingbeat: BodyPoseController.WingbeatOf) are drawn the same way, as part of the body: over whatever is worn,
-- hiding none of the avatar's own accessories. The Aura slot's look is no model: its aura is worn (TCosmetic.Aura: the
-- Lich's soul fire, doomFx; a champion's, championAura). A repainted look (the COLORS pass) is drawn in its swatches
-- (lookPaint), repainted in place when only its colours change; only the nearest are painted (a client's editable
-- images share about 78 MiB), the rest drawn in their own colours until they come near.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local BodyPoseController = require(script.Parent.BodyPoseController)
local GraphicsQualityController = require(script.Parent.GraphicsQualityController)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local auraPaint = require(script.Parent.Parent.Utils.auraPaint)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local equipmentPieces = require(script.Parent.Parent.Utils.equipmentPieces)
local lookPaint = require(script.Parent.Parent.Utils.lookPaint)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local championAura = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.championAura)
local doomFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.doomFx)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local Brood = require(script.Brood)
local Crown = require(script.Crown)
local Joints = require(script.Joints)
local Phylactery = require(script.Phylactery)
local Trophies = require(script.Trophies)
local Wings = require(script.Wings)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local LocalPlayer = Players.LocalPlayer

local PIECES = DataCore.Equipment.ById

local Tune = table.freeze({
	-- Further from the camera than this a piece goes on and off at once and silently.
	MOTION_RANGE = 120,
	-- Moving parts move on a body this near the camera, and not on the camera's own body in first person (hidden).
	JOINTS_RANGE = 150,
	FIRST_PERSON = 1.5,
	-- A body that grows or shrinks (a class's size, an ultimate's) has its pieces put on again at its size once it
	-- has moved RESIZE_STEP of it, and exactly once it has held still RESIZE_SETTLE seconds: each time is every piece
	-- cloned again.
	RESIZE_STEP = 0.05,
	RESIZE_SETTLE = 0.15,
	RESIZE_SAME = 1e-3,
	-- The most of a frame an aura is fed for: a hitch would throw its whole length's particles at once.
	AURA_MAX_DT = 0.1,
	-- Painted looks (lookPaint): sorted by distance from the camera (the local player's first) every PAINT_EVERY
	-- seconds; the nearest PAINT_COUNT x the graphics scale painted, those within PAINT_NEAR studs at lookPaint's
	-- NEAR_SCALE and the rest at FAR_SCALE (a full lobby of 24 with four painted slots each would be well past the 78
	-- MiB). The worst case at the top graphics level: 26 looks, every one the biggest texture (the Spider Legs', 256 x
	-- 80: 1.25 MiB at NEAR_SCALE) in its own colours, 32.5 MiB, with every glowing model's mask (4.8 MiB) and the
	-- classes screen's own (1.25 MiB) 38.6 MiB: recount it for a texture past 256 x 80. One painted already holds its
	-- place and its scale for PAINT_HOLD times the distance, so two bodies at about one distance never swap paintings
	-- every pass.
	PAINT_EVERY = 0.5,
	PAINT_COUNT = 16,
	PAINT_NEAR = 40,
	PAINT_HOLD = 1.15,
})

-- One piece of equipment on a body: its accessories, and its motion while it has one.
type TWorn = {
	Character: Model,
	-- The piece whose own look is drawn, for its trick's motion and glow; nil for a cosmetic (Data/Cosmetics) or a
	-- class's mark (TClass.Marks).
	Item: TData.TEquipment?,
	Parts: { equipmentPieces.TPiece },
	At: number,
	IsLeaving: boolean,
	HasKnocked: boolean,
	-- Its moving parts, nil for none; still while it falls on.
	Rig: Joints.TRig?,
	IsArriving: boolean,
	-- The painting last asked for it (picks and scale as one key, "" for its own colours) and its scale, nil for none:
	-- set by the paint pass only.
	Painted: string?,
	PaintScale: number?,
}

type TWearer = {
	Player: Player,
	Character: Model,
	Root: BasePart,
	Head: BasePart,
	-- Its pieces' folder (wornLooks); for the local player, the head's LocalTransparencyModifier its pieces were last
	-- given, and whether a piece has come since.
	Folder: Folder,
	Hidden: number,
	IsHideDue: boolean,
	-- By look Id (EquipmentCore.TLook), and the class's marks by model name.
	Worn: { [number]: TWorn },
	Marks: { [string]: TWorn },
	-- The avatar's own handles hidden under a piece, and their transparency before.
	Kept: { [BasePart]: number },
	Connections: { RBXScriptConnection },
	-- The body's size its pieces were last put on at (equipmentPieces.BodyScale), the size it was last seen at and the
	-- os.clock that last changed.
	Scale: number,
	SeenScale: number,
	SeenAt: number,
	-- The aura its Aura slot shows (TCosmetic.Aura), nil for none, and a champion's as championAura wears it (the
	-- Lich's is doomFx's own).
	AuraKind: TData.TAuraKind?,
	Aura: championAura.TAura?,
}

local EquipmentWearController = {}

-- The look Ids drawn on each player as the server last sent them, and what each of those with colour slots is painted
-- (a swatch a slot, EquipmentCore.PaintOf).
local drawnIds: { [Player]: { number } } = {}
local drawnPaints: { [Player]: { [number]: { number } } } = {}
-- When the paint pass last ran, and whether something changed that it must see on the next frame.
local paintedAt = -math.huge
local isPaintDue = false
-- Each player's class (EClassesIds) as the server last sent it, whose marks are drawn on them.
local drawnClasses: { [Player]: number } = {}
-- The players whose class's marks are drawn off (TProfile.HiddenMarks), as the server last sent it.
local marksHidden: { [Player]: boolean } = {}
local wearers: { [Model]: TWearer } = {}
-- Every piece in motion, the leaving ones too: the frame loop runs only while this has any.
local moving: { TWorn } = {}
-- What the tricks last said of each body's Phylactery (how full, and whether it is in play) and Trophy Belt (skulls
-- shown, -1 every one), so a piece put on again is drawn as it was.
local jarFills: { [Model]: number } = {}
local jarsInPlay: { [Model]: boolean } = {}
local trophiesShown: { [Model]: number } = {}
-- The moving marks of the bodies a screen stands up (Stage) and each one's root, stepped while it is in the world.
local staged: { [Model]: { Rig: Joints.TRig, Root: BasePart } } = {}

-- The class (an EClassesIds) the server last said `player` plays: 0 until its first word.
function EquipmentWearController.ClassOf(player: Player): number
	return drawnClasses[player] or 0
end

-- Whether `player`'s class's own parts are drawn on them (TProfile.HiddenMarks: its marks, and the Witch's broom on
-- foot, AbilitiesCore.HasMarks), as the server last sent it.
function EquipmentWearController.AreMarksShown(player: Player): boolean
	return marksHidden[player] ~= true
end

-- The SurfaceAppearances of the pieces drawn on `character` whose trick is `trick` (TEquipment.Trick), for their glow
-- (EquipmentTricksController); empty when none is drawn (a slot drawn bare, or as a cosmetic of another piece).
function EquipmentWearController.SurfacesOf(character: Model, trick: TData.TEquipmentTrick): { SurfaceAppearance }
	local found = {}
	local wearer = wearers[character]
	if not wearer then return found end
	for _, worn in wearer.Worn do
		local item = worn.Item
		if not item or item.Trick ~= trick then continue end
		for _, part in worn.Parts do
			local surface = part.Handle:FindFirstChildOfClass("SurfaceAppearance")
			if surface then table.insert(found, surface) end
		end
	end

	return found
end

-- The colour `character`'s piece doing `trick` has its glow painted (TEquipment.Glow, as Equipment.Worn last said), for
-- its trick's effects; nil for its own colour, or a piece not drawn as itself (its paint is not sent then).
function EquipmentWearController.GlowOf(character: Model, trick: TData.TEquipmentTrick): Color3?
	local wearer = wearers[character]
	local paints = if wearer then drawnPaints[wearer.Player] else nil
	if not wearer or not paints then return nil end
	for lookId, worn in wearer.Worn do
		local item = worn.Item
		if not item or item.Trick ~= trick or not item.Glow or not item.Colors then continue end
		local picks = paints[lookId]
		local slot = table.find(item.Colors, item.Glow)
		local swatch = if picks and slot then ColorsCore.SWATCHES[picks[slot]] else nil
		return if swatch then swatch.Color else nil
	end

	return nil
end

-- The characters drawn wearing a piece whose trick is `trick` (into `into`, emptied first).
function EquipmentWearController.Wearing(trick: TData.TEquipmentTrick, into: { Model }): { Model }
	table.clear(into)
	for character, wearer in wearers do
		for _, worn in wearer.Worn do
			local item = worn.Item
			if not item or item.Trick ~= trick then continue end
			table.insert(into, character)
			break
		end
	end

	return into
end

-- A trick's jolt (Joints) to the moving parts of whatever `character` wears: a stomp's slam, a roar's open jaw for
-- `seconds`, the shield bursting or growing.
function EquipmentWearController.Jolt(character: Model, jolt: Joints.TJolt, seconds: number?)
	local wearer = wearers[character]
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		if rig then Joints.Jolt(rig, jolt, now, seconds) end
	end
	for _, worn in wearer.Marks do
		local rig = worn.Rig
		if rig then Joints.Jolt(rig, jolt, now, seconds) end
	end
end

-- `character` took a blow worth `share` of their health: the moving parts of their class's marks flinch (the bull's
-- tail tucks in).
function EquipmentWearController.Flinch(character: Model, share: number)
	local wearer = wearers[character]
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Marks do
		local rig = worn.Rig
		if rig then Joints.Flinch(rig, now, share) end
	end
end

-- The Brood rigs of what `character` wears (legs, abdomen, fangs: one a piece), into `into` (emptied first).
local function broodOf(character: Model, into: { Brood.TRig }): { Brood.TRig }
	table.clear(into)
	local wearer = wearers[character]
	if not wearer then return into end
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		local brood = if rig then rig.Brood else nil
		if brood then table.insert(into, brood) end
	end
	return into
end

local broods: { Brood.TRig } = {}

-- A leg of the Spider Legs `character` wears stabs at `target` (world): whether a leg is drawn to do it.
function EquipmentWearController.Stab(character: Model, target: Vector3): boolean
	local wearer = wearers[character]
	if not wearer then return false end
	local now = os.clock()
	local isStabbed = false
	for _, brood in broodOf(character, broods) do
		if Brood.Stab(brood, target, now) then isStabbed = true end
	end
	return isStabbed
end

-- Every leg `character` wears rears and slams, the abdomen and fangs with them.
function EquipmentWearController.Impale(character: Model)
	local now = os.clock()
	for _, brood in broodOf(character, broods) do
		Brood.Impale(brood, now)
	end
end

-- A leg of the Spider Legs `character` wears spears a head at `target` (world): the one stabbing it now, else the
-- nearest free one, its blade then held where `point` answers each frame (nil lets go). Returns that leg's side (1
-- right, -1 left), or nil when no leg is drawn.
function EquipmentWearController.Skewer(character: Model, target: Vector3, point: () -> Vector3?): number?
	local wearer = wearers[character]
	if not wearer then return nil end
	local now = os.clock()
	for _, brood in broodOf(character, broods) do
		local leg = Brood.Skewer(brood, target, now, point)
		if leg then return leg.Side end
	end
	return nil
end

-- Whether `character` is drawn wearing the Spider Legs.
function EquipmentWearController.HasLegs(character: Model): boolean
	for _, brood in broodOf(character, broods) do
		if #brood.Legs > 0 then return true end
	end
	return false
end

-- Where the blades of `character`'s Spider Legs are now, into `into` (emptied first), upper ones first.
function EquipmentWearController.Blades(character: Model, into: { Vector3 }): { Vector3 }
	table.clear(into)
	for _, brood in broodOf(character, broods) do
		for _, leg in brood.Legs do
			local tip = Brood.TipOf(leg)
			if tip then table.insert(into, tip) end
		end
	end
	return into
end

-- The fangs `character` wears spread and snap shut `seconds` later, then chew.
function EquipmentWearController.Bite(character: Model, seconds: number)
	local now = os.clock()
	for _, brood in broodOf(character, broods) do
		Brood.Bite(brood, now, seconds)
	end
end

-- How hungry `character`'s legs are (0 to 1): they twitch more, and tremble near full.
function EquipmentWearController.Hunger(character: Model, share: number)
	for _, brood in broodOf(character, broods) do
		Brood.SetHunger(brood, share)
	end
end

-- The abdomen `character` wears flicks as it spins silk.
function EquipmentWearController.Spin(character: Model)
	for _, brood in broodOf(character, broods) do
		Brood.Spin(brood)
	end
end

-- What `character`'s Lich did, to the crown of its class (Crown: a cast, the Doom mark landing at `at`, a Doomsday
-- rising and settling, its ray fired).
function EquipmentWearController.CrownCue(character: Model?, cue: Crown.TCue, at: Vector3?)
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	for _, worn in wearer.Marks do
		local rig = worn.Rig
		local crown = if rig then rig.Crown else nil
		if crown then Crown.Cue(crown, cue, at) end
	end
end

-- What `character`'s Gargoyle did, to the wings of its class (Wings: a Stone Ward's call, a Shatter clenched until its
-- fire beat `seconds` in, an Awakening's roar of `seconds`).
function EquipmentWearController.WingsCue(character: Model?, cue: Wings.TCue, seconds: number?)
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Marks do
		local rig = worn.Rig
		local wings = if rig then rig.Wings else nil
		if wings then Wings.Cue(wings, cue, now, seconds) end
	end
end

-- Whether a cast holds `character`'s wings off their beat now (Wings.IsHeld): its beats are not voiced or drawn then.
function EquipmentWearController.AreWingsHeld(character: Model?): boolean
	local wearer = if character then wearers[character] else nil
	if not wearer then return false end
	local now = os.clock()
	for _, worn in wearer.Marks do
		local rig = worn.Rig
		local wings = if rig then rig.Wings else nil
		if wings and Wings.IsHeld(wings, now) then return true end
	end
	return false
end

-- Moves the marks among `pieces` (already put on `copy`, a body a screen stands up: the classes screen's avatar) as a
-- player's are, the wings beating on its own wingbeat, until `copy` leaves the world.
function EquipmentWearController.Stage(copy: Model, pieces: { equipmentPieces.TPiece })
	local rig = Joints.Rig(pieces)
	local root = copy:FindFirstChild("HumanoidRootPart")
	if not rig or not root or not root:IsA("BasePart") then return end
	staged[copy] = { Rig = rig, Root = root }
	copy.Destroying:Once(function()
		staged[copy] = nil
	end)
end

-- The Phylactery `character` wears (its rig), or nil.
local function jarOf(character: Model): Phylactery.TRig?
	local wearer = wearers[character]
	if not wearer then return nil end
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		if rig and rig.Phylactery then return rig.Phylactery end
	end
	return nil
end

-- The Trophy Belt `character` wears (its rig), or nil.
local function beltOf(character: Model): Trophies.TRig?
	local wearer = wearers[character]
	if not wearer then return nil end
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		if rig and rig.Trophies then return rig.Trophies end
	end
	return nil
end

-- How full `character`'s Phylactery is drawn (0 to 1: its fire's height, its skull's), and whether it is in play (its
-- lid clinks near full only then).
function EquipmentWearController.JarFill(character: Model, fill: number, isInPlay: boolean)
	jarFills[character] = fill
	jarsInPlay[character] = isInPlay
	local jar = jarOf(character)
	if jar then Phylactery.SetFill(jar, fill, isInPlay) end
end

-- A soul went into `character`'s Phylactery: the fire surges, the skull nods, the lid hops.
function EquipmentWearController.JarCaught(character: Model)
	local jar = jarOf(character)
	if jar then Phylactery.Caught(jar) end
end

-- `character`'s Phylactery is thrown open, or slammed shut.
function EquipmentWearController.JarOpen(character: Model, isOpen: boolean)
	local jar = jarOf(character)
	if jar then Phylactery.SetOpen(jar, isOpen) end
end

-- A ray flew out of `character`'s Phylactery at `target`: the skull looks at it, the lid kicks.
function EquipmentWearController.JarRay(character: Model, target: Vector3)
	local jar = jarOf(character)
	if jar then Phylactery.Ray(jar, target, os.clock()) end
end

-- Where `character`'s Phylactery's middle is in the world, and its skull's eyes (looking out); nil with none drawn.
function EquipmentWearController.JarPoints(character: Model): (Vector3?, CFrame?)
	local jar = jarOf(character)
	if not jar then return nil, nil end
	return Phylactery.Points(jar)
end

-- How many skulls `character`'s Trophy Belt shows (-1: every one).
function EquipmentWearController.TrophiesShown(character: Model, count: number)
	trophiesShown[character] = count
	local belt = beltOf(character)
	if belt then Trophies.Show(belt, count) end
end

-- The `index`th skull of `character`'s Trophy Belt: its hook's frame in the world as it hangs at rest, and its handle
-- (what a flying copy is cloned from); nil with none drawn.
function EquipmentWearController.TrophyHook(character: Model, index: number): (CFrame?, BasePart?)
	local belt = beltOf(character)
	if not belt then return nil, nil end
	return Trophies.Hook(belt, index), Trophies.Skull(belt, index)
end

-- The `index`th skull lands on `character`'s belt, popped on and swinging.
function EquipmentWearController.TrophyHang(character: Model, index: number)
	trophiesShown[character] = math.max(trophiesShown[character] or 0, index)
	local belt = beltOf(character)
	if belt then Trophies.Hang(belt, index, os.clock()) end
end

-- The `index`th skull on `character`'s belt breaks off.
function EquipmentWearController.TrophyBreak(character: Model, index: number)
	trophiesShown[character] = math.min(trophiesShown[character] or index, index - 1)
	local belt = beltOf(character)
	if belt then Trophies.Break(belt, index) end
end

local function isNearCamera(part: BasePart): boolean
	local offset = part.Position - Workspace.CurrentCamera.CFrame.Position
	return offset:Dot(offset) < Tune.MOTION_RANGE * Tune.MOTION_RANGE
end

local function stop(worn: TWorn)
	local index = table.find(moving, worn)
	if not index then return end
	moving[index] = moving[#moving]
	moving[#moving] = nil
end

local function destroy(worn: TWorn)
	stop(worn)
	local rig = worn.Rig
	if rig then Joints.Drop(rig) end
	for _, part in worn.Parts do
		part.Accessory:Destroy()
	end
end

-- Hides the avatar's accessories under the pieces on, coming on and still flicking off, and shows the rest: a hat
-- comes back once the helm that hid it is gone, not as it starts to go.
local function cover(wearer: TWearer)
	local attachments = {}
	local function mark(worn: TWorn)
		for _, part in worn.Parts do
			attachments[part.Attachment.Name] = true
		end
	end
	for _, worn in wearer.Worn do
		mark(worn)
	end
	for _, worn in moving do
		if worn.IsLeaving and worn.Item and worn.Character == wearer.Character then mark(worn) end
	end
	equipmentPieces.CoverAvatar(wearer.Character, attachments, wearer.Kept)
end

-- `item` the piece put on, or nil for a class's mark (`accessories` its model's).
local function putOn(wearer: TWearer, accessories: { Accessory }, item: TData.TEquipment?, isMoved: boolean): TWorn
	local parts = {}
	for _, accessory in accessories do
		local part = equipmentPieces.Attach(wearer.Character, accessory, wearer.Folder)
		if part then
			table.insert(parts, part)
		else
			accessory:Destroy()
		end
	end

	local worn: TWorn = {
		Character = wearer.Character,
		Item = item,
		Parts = parts,
		At = os.clock(),
		IsLeaving = false,
		HasKnocked = false,
		Rig = Joints.Rig(parts),
		IsArriving = false,
	}
	local rig = worn.Rig
	if rig and rig.Phylactery then
		local character = wearer.Character
		Phylactery.SetFill(rig.Phylactery, jarFills[character] or 1, jarsInPlay[character] == true)
	end
	if rig and rig.Trophies then Trophies.Show(rig.Trophies, trophiesShown[wearer.Character] or -1) end
	local first = parts[1]
	-- The crown forms itself over the head: it never falls on.
	local isFormed = rig ~= nil and rig.Crown ~= nil
	if isMoved and first and not isFormed and isNearCamera(first.Handle) then
		for _, part in parts do
			equipmentPieces.Step(part, 0, false)
		end
		worn.IsArriving = true
		table.insert(moving, worn)
	end

	return worn
end

local function takeOff(worn: TWorn, isMoved: boolean)
	local first = worn.Parts[1]
	if not isMoved or not first or not isNearCamera(first.Handle) then
		destroy(worn)
		return
	end

	worn.At = os.clock()
	worn.IsLeaving = true
	if not table.find(moving, worn) then table.insert(moving, worn) end
end

-- The aura a look draws (TCosmetic.Aura), nil for a look with a model.
local function auraOf(look: EquipmentCore.TLook): TData.TAuraKind?
	local cosmetic = look.Cosmetic
	return if cosmetic then cosmetic.Aura else nil
end

local function takeOffAura(wearer: TWearer)
	if wearer.AuraKind == "Lich" then doomFx.Aura(wearer.Character, false) end
	if wearer.Aura then championAura.Shed(wearer.Aura) end
	wearer.AuraKind, wearer.Aura = nil, nil
end

-- Puts on the aura the wearer's Aura slot shows in its paint (auraPaint), and takes it off when it shows none.
local function refreshAura(wearer: TWearer)
	local kind: TData.TAuraKind? = nil
	local paint = nil
	for _, lookId in drawnIds[wearer.Player] or {} do
		local look = EquipmentCore.LookById[lookId]
		kind = if look then auraOf(look) else nil
		if not kind then continue end
		local paints = drawnPaints[wearer.Player]
		paint = auraPaint.Of(kind, if paints then paints[lookId] else nil)
		break
	end

	if kind ~= wearer.AuraKind then
		takeOffAura(wearer)
		wearer.AuraKind = kind
		if kind and kind ~= "Lich" then
			wearer.Aura = championAura.Wear(kind, wearer.Character, wearer.Scale, wearer.Folder)
		end
	end
	-- Put on again while it is on, it is only repainted.
	if kind == "Lich" then doomFx.Aura(wearer.Character, true, paint) end
	if wearer.Aura then championAura.Paint(wearer.Aura, paint) end
end

-- Puts on and takes off the wearer's looks to match what they show. `isMoved` false sets them straight there (a
-- character just in), true plays their motion.
local function refresh(wearer: TWearer, isMoved: boolean)
	local wanted: { [number]: EquipmentCore.TLook } = {}
	for _, lookId in drawnIds[wearer.Player] or {} do
		local look = EquipmentCore.LookById[lookId]
		if look and not auraOf(look) then wanted[lookId] = look end
	end

	for lookId, worn in wearer.Worn do
		if wanted[lookId] then continue end
		wearer.Worn[lookId] = nil
		takeOff(worn, isMoved)
	end
	for lookId, look in wanted do
		if wearer.Worn[lookId] then continue end
		wearer.Worn[lookId] = putOn(wearer, equipmentPieces.CloneModel(look.ModelName), look.Piece, isMoved)
	end
	-- What is painted, and how, is the paint pass's: on the next frame.
	isPaintDue = true

	cover(wearer)
	refreshAura(wearer)
end

-- Puts on and takes off the marks of the wearer's class to match it, as refresh does the pieces.
local function refreshMarks(wearer: TWearer, isMoved: boolean)
	local class = DataCore.Classes.ById[drawnClasses[wearer.Player] or 0]
	local marks = if class and not marksHidden[wearer.Player] then class.Marks else nil
	local wanted = {}
	if marks then
		for _, modelName in marks do
			wanted[modelName] = true
		end
	end

	for modelName, worn in wearer.Marks do
		if wanted[modelName] then continue end
		wearer.Marks[modelName] = nil
		takeOff(worn, isMoved)
	end
	for modelName in wanted do
		if wearer.Marks[modelName] then continue end
		wearer.Marks[modelName] = putOn(wearer, equipmentPieces.CloneModel(modelName), nil, isMoved)
	end
end

-- One frame of a piece's motion; true once it is over.
local function step(worn: TWorn, now: number): boolean
	local elapsed = now - worn.At
	local isDone = true
	for _, part in worn.Parts do
		if not equipmentPieces.Step(part, elapsed, worn.IsLeaving) then isDone = false end
	end

	local first = worn.Parts[1]
	if not worn.IsLeaving and not worn.HasKnocked and first and elapsed >= equipmentPieces.ARRIVE_SECONDS then
		worn.HasKnocked = true
		SoundsCore.PlayNamedOnPart("Equip", "Cloth", first.Handle)
	end

	return isDone
end

-- The wearer's body has changed size: every piece and mark is put on again at it, straight there (a piece's own size
-- and every measure of its moving parts are taken as it is put on).
local function resize(wearer: TWearer, scale: number)
	wearer.Scale = scale
	for _, worn in wearer.Worn do
		destroy(worn)
	end
	for _, worn in wearer.Marks do
		destroy(worn)
	end
	table.clear(wearer.Worn)
	table.clear(wearer.Marks)
	-- An aura is sized to the body: worn again at its new size.
	takeOffAura(wearer)
	refresh(wearer, false)
	refreshMarks(wearer, false)
end

-- Every wearer's size against what its pieces were fitted to: one read of its root a frame.
local function followSizes(now: number)
	for _, wearer in wearers do
		local scale = bodyFit.Of(wearer.Root)
		if scale ~= wearer.SeenScale then
			wearer.SeenScale = scale
			wearer.SeenAt = now
		end
		local off = math.abs(scale - wearer.Scale)
		if off < Tune.RESIZE_SAME then continue end
		if off >= wearer.Scale * Tune.RESIZE_STEP or now - wearer.SeenAt >= Tune.RESIZE_SETTLE then
			resize(wearer, scale)
		end
	end
end

-- Every moving part on the bodies near the camera, after the bodies have moved.
local function stepJoints(dt: number, now: number)
	local camera = Workspace.CurrentCamera.CFrame.Position
	local range = Tune.JOINTS_RANGE * Tune.JOINTS_RANGE
	for _, wearer in wearers do
		local offset = wearer.Root.Position - camera
		if offset:Dot(offset) > range then continue end
		if (wearer.Head.Position - camera).Magnitude < Tune.FIRST_PERSON then continue end
		for _, worn in wearer.Worn do
			local rig = worn.Rig
			if rig and not worn.IsArriving then Joints.Step(rig, dt, now, wearer.Root) end
		end
		local beat, flying = BodyPoseController.WingbeatOf(wearer.Character)
		for _, worn in wearer.Marks do
			local rig = worn.Rig
			if rig and not worn.IsArriving then Joints.Step(rig, dt, now, wearer.Root, beat, flying) end
		end
	end
	for copy, stage in staged do
		if not copy:IsDescendantOf(game) then continue end
		local beat, flying = BodyPoseController.WingbeatOf(copy)
		Joints.Step(stage.Rig, dt, now, stage.Root, beat, flying)
	end
end

-- Every aura worn, a frame's worth: not its own wearer's in first person, whose eye is inside it.
local function feedAuras(dt: number)
	local camera = Workspace.CurrentCamera.CFrame.Position
	local fed = math.min(dt, Tune.AURA_MAX_DT)
	for _, wearer in wearers do
		local aura = wearer.Aura
		if not aura or (wearer.Head.Position - camera).Magnitude < Tune.FIRST_PERSON then continue end
		championAura.Feed(aura, fed)
	end
end

-- Asks lookPaint for `worn`'s painting: `picks` at `scale`, or its own colours (nil scale). Asked again only when it
-- changes.
local function paint(worn: TWorn, look: EquipmentCore.TLook, picks: { number }, scale: number?)
	local key = if scale then `{table.concat(picks, ",")}@{scale}` else ""
	if worn.Painted == key then return end
	worn.Painted = key
	worn.PaintScale = scale
	local handles = table.create(#worn.Parts)
	for _, part in worn.Parts do
		table.insert(handles, part.Handle)
	end
	lookPaint.Paint(handles, look.ModelName, if scale then picks else table.create(#picks, ColorsCore.ORIGINAL), scale)
end

-- Paints the nearest painted looks within the budget, the rest in their own colours (Tune.PAINT_*).
local function paintPass(now: number)
	if not isPaintDue and now - paintedAt < Tune.PAINT_EVERY then return end
	isPaintDue = false
	paintedAt = now
	local eye = Workspace.CurrentCamera.CFrame.Position
	local localPlayer = Players.LocalPlayer

	local candidates = {}
	for _, wearer in wearers do
		local paints = drawnPaints[wearer.Player]
		if not paints then continue end
		for lookId, worn in wearer.Worn do
			local picks = paints[lookId]
			local look = EquipmentCore.LookById[lookId]
			if not picks or not look or worn.IsLeaving then continue end
			if ColorsCore.IsPlain(picks) then
				paint(worn, look, picks, nil)
				continue
			end
			local distance = if wearer.Player == localPlayer then 0 else (wearer.Root.Position - eye).Magnitude
			local rank = if worn.PaintScale then distance / Tune.PAINT_HOLD else distance
			table.insert(candidates, { Worn = worn, Look = look, Picks = picks, Distance = distance, Rank = rank })
		end
	end
	table.sort(candidates, function(a, b)
		return a.Rank < b.Rank
	end)

	local budget = math.max(1, math.round(Tune.PAINT_COUNT * GraphicsQualityController.Scale()))
	for index, candidate in candidates do
		local worn = candidate.Worn
		if index > budget then
			paint(worn, candidate.Look, candidate.Picks, nil)
			continue
		end
		local reach = if worn.PaintScale == lookPaint.NEAR_SCALE
			then Tune.PAINT_NEAR * Tune.PAINT_HOLD
			else Tune.PAINT_NEAR
		local scale = if candidate.Distance <= reach then lookPaint.NEAR_SCALE else lookPaint.FAR_SCALE
		paint(worn, candidate.Look, candidate.Picks, scale)
	end
end

-- First person hides the body by its parts' LocalTransparencyModifier (the PlayerModule's TransparencyController,
-- which covers only the character's own descendants): the local player's pieces outside it take the head's.
local function hideOwn()
	local character = LocalPlayer.Character
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	local amount = wearer.Head.LocalTransparencyModifier
	if amount == wearer.Hidden and not wearer.IsHideDue then return end
	wearer.Hidden = amount
	wearer.IsHideDue = false
	for _, piece in wearer.Folder:GetDescendants() do
		if piece:IsA("BasePart") or piece:IsA("Decal") then (piece :: any).LocalTransparencyModifier = amount end
	end
end

local function frame(dt: number)
	local now = os.clock()
	for index = #moving, 1, -1 do
		local worn = moving[index]
		if not step(worn, now) then continue end
		moving[index] = moving[#moving]
		moving[#moving] = nil
		worn.IsArriving = false
		if not worn.IsLeaving then continue end
		destroy(worn)
		local wearer = wearers[worn.Character]
		if wearer then cover(wearer) end
	end

	followSizes(now)
	hideOwn()
	stepJoints(dt, now)
	feedAuras(dt)
	paintPass(now)
end

-- The character whose network id is `killerId` killed something (an enemy, a range dummy) whose chest was at `at`:
-- the moving parts of its class's marks lash (the bull's tail) and the crown takes its soul.
local function killed(killerId: number, at: Vector3?)
	local entity = CharacterCore.GetCharacterByInstanceId(killerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Marks do
		local rig = worn.Rig
		if rig then Joints.Lash(rig, now, at) end
	end
end

-- `tool`, in `wearer`'s hand, drawn outside the body once the body is in the world and the tool's model has arrived.
local function holdTool(wearer: TWearer, tool: Tool)
	local character = wearer.Character
	if not character:IsDescendantOf(Workspace) or wornLooks.Hold(tool, character) then return end
	local waiting: RBXScriptConnection
	waiting = tool.ChildAdded:Connect(function()
		if tool.Parent ~= character or not character:IsDescendantOf(Workspace) then
			waiting:Disconnect()
			return
		end
		if wornLooks.Hold(tool, character) then waiting:Disconnect() end
	end)
	table.insert(wearer.Connections, waiting)
end

EquipmentWearController.OnStart = function()
	RunService.PreRender:Connect(frame)
	targetHits.Killed:Connect(function(_, killerId: number, _, _, at: Vector3?)
		killed(killerId, at)
	end)
end

EquipmentWearController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then return end

	local folder = Instance.new("Folder")
	folder.Name = player.Name
	folder.Parent = wornLooks.Root()
	wornLooks.Set(character, folder)
	local wearer: TWearer = {
		Player = player,
		Character = character,
		Root = character.HumanoidRootPart,
		Head = character.Head,
		Folder = folder,
		Hidden = 0,
		IsHideDue = false,
		Worn = {},
		Marks = {},
		Kept = {},
		Connections = {},
		Scale = equipmentPieces.BodyScale(character),
		SeenScale = 0,
		SeenAt = 0,
		AuraKind = nil,
		Aura = nil,
	}
	wearers[character] = wearer
	-- The avatar's accessories can arrive after the body: each is covered as it comes. A tool taken in hand draws its
	-- model outside the body (wornLooks.Hold), and put away takes it back.
	table.insert(
		wearer.Connections,
		character.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Accessory") then cover(wearer) end
			if child:IsA("Tool") then holdTool(wearer, child) end
		end)
	)
	table.insert(
		wearer.Connections,
		character.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Tool") then wornLooks.Release(child) end
		end)
	)
	for _, child in character:GetChildren() do
		if child:IsA("Tool") then holdTool(wearer, child) end
	end
	table.insert(
		wearer.Connections,
		folder.DescendantAdded:Connect(function()
			wearer.IsHideDue = true
		end)
	)
	-- Out of the world with its body (a body taken out of the Workspace for a scene, or streamed out), back with it.
	table.insert(
		wearer.Connections,
		character.AncestryChanged:Connect(function()
			local isInWorld = character:IsDescendantOf(Workspace)
			folder.Parent = if isInWorld then wornLooks.Root() else nil
			if not isInWorld then
				wornLooks.ReleaseAll(character)
				return
			end
			for _, child in character:GetChildren() do
				if child:IsA("Tool") then holdTool(wearer, child) end
			end
		end)
	)
	refresh(wearer, false)
	refreshMarks(wearer, false)
end :: TCharacterEvents.OnCharacterAdded

EquipmentWearController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	jarFills[character] = nil
	jarsInPlay[character] = nil
	trophiesShown[character] = nil
	local wearer = wearers[character]
	if not wearer then return end
	wearers[character] = nil
	for _, connection in wearer.Connections do
		connection:Disconnect()
	end

	-- Its leaving pieces go with it.
	for index = #moving, 1, -1 do
		local worn = moving[index]
		if worn.Character == character then destroy(worn) end
	end
	for _, worn in wearer.Worn do
		destroy(worn)
	end
	for _, worn in wearer.Marks do
		destroy(worn)
	end
	takeOffAura(wearer)
	wornLooks.ReleaseAll(character)
	wornLooks.Set(character, nil)
	wearer.Folder:Destroy()
end :: TCharacterEvents.OnCharacterRemoving

EquipmentWearController.OnPlayerDisconnected = function(player: Player)
	drawnIds[player] = nil
	drawnPaints[player] = nil
	drawnClasses[player] = nil
	marksHidden[player] = nil
	wornEquipment.Forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- The first word for a player is what they wore on joining, not a change: their character is often in before their
-- profile loads, so it goes straight on, silently.
ServerNetworkEquipment.Worn.On(
	function(
		player: Player,
		wornPieceIds: { number },
		shownIds: { number },
		classId: number,
		areMarksShown: boolean,
		paintIds: { number }
	)
		if not player or player.Parent ~= Players then return end
		local paints = {}
		local at = 1
		for _, lookId in shownIds do
			local look = EquipmentCore.LookById[lookId]
			local count = if look then #EquipmentCore.ColorSlotsOf(look) else 0
			if count == 0 then continue end
			paints[lookId] = table.move(paintIds, at, at + count - 1, 1, table.create(count))
			at += count
		end
		drawnPaints[player] = paints
		isPaintDue = true
		local pieces = {}
		for _, itemId in wornPieceIds do
			local item = PIECES[itemId]
			if item then table.insert(pieces, item) end
		end
		wornEquipment.SetFor(player, pieces)
		local isChange = drawnIds[player] ~= nil
		drawnIds[player] = shownIds
		drawnClasses[player] = classId
		marksHidden[player] = if areMarksShown then nil else true
		for _, wearer in wearers do
			if wearer.Player ~= player then continue end
			refresh(wearer, isChange)
			refreshMarks(wearer, isChange)
		end
	end
)

return Ignis.Register(EquipmentWearController)
