-- What each player wears (Equipment.Worn, EquipmentService: the looks their look slots draw, and what their movement
-- brings), drawn on every character by every client in both places: each look's accessories welded to the body by
-- their attachments (equipmentPieces), moved where ADJUST puts them, in a folder of their own outside the character
-- (wornLooks: a glow write inside a Humanoid's model rebuilds the whole avatar). Put on, a look falls onto its spot and
-- knocks; taken off, it is flicked away. The avatar's own accessories a piece's look covers (a helm over the hats and
-- hair) are hidden while it is on. First person hides the local player's looks with the head. A look with moving parts
-- (a tail, a jaw, the Lich's crown, the Gargoyle's wings, which beat on the body's wingbeat:
-- BodyPoseController.WingbeatOf, the Mandrake's spitter shoulders) moves them on every body near the camera. The Aura
-- slot's look is no model: its aura is worn (TCosmetic.Aura: the Lich's soul fire, doomFx; a champion's, championAura;
-- the Collector's toys, toyParade); the Movement slot's says how the body moves (MovementOf, read by the movements' own
-- code). A repainted look (the COLORS pass) is drawn in its paint (lookPaint), repainted in place when only its colours
-- change; only the nearest are painted (a client's editable images share about 78 MiB), the rest drawn in their own
-- colours until they come near.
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
local dragonWorn = require(script.Parent.Parent.Utils.dragonWorn)
local equipmentPieces = require(script.Parent.Parent.Utils.equipmentPieces)
local fxBudget = require(script.Parent.Parent.Utils.fxBudget)
local hiddenBodies = require(script.Parent.Parent.Utils.hiddenBodies)
local lookPaint = require(script.Parent.Parent.Utils.lookPaint)
local warmAssets = require(script.Parent.Parent.Utils.warmAssets)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local championAura = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.championAura)
local doomFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.doomFx)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local ownRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ownRide)
local toyParade = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.toyParade)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local Brood = require(script.Brood)
local Crown = require(script.Crown)
local CrystalHeart = require(script.CrystalHeart)
local DragonWings = require(script.DragonWings)
local DragonHoard = require(script.DragonHoard)
local EggSac = require(script.EggSac)
local GargoyleTail = require(script.GargoyleTail)
local Joints = require(script.Joints)
local MiniGoober = require(script.MiniGoober)
local Phylactery = require(script.Phylactery)
local SlimeHat = require(script.SlimeHat)
local WarHorn = require(script.WarHorn)
local Spitters = require(script.Spitters)
local Trophies = require(script.Trophies)
local Wings = require(script.Wings)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local LocalPlayer = Players.LocalPlayer

local PIECES = DataCore.Equipment.ById
-- The Animal Box look the Bats aura is.
local BATS = "BatSwarm"
-- What a Gargoyle's cast borrows on a body wearing no wings (WingsCue).
local LENT_WINGS = EquipmentCore.LookByName["Stone Wings"]
-- What the Dragon's wings do for a Gargoyle's cast, and for how long where it says no beat.
local DRAGON_ANSWERS = table.freeze({
	Ward = { Cue = "Open", Seconds = 0.35 },
	Shatter = { Cue = "Breath", Seconds = 0.5 },
	Awaken = { Cue = "Open", Seconds = 0.9 },
} :: { [Wings.TCue]: { Cue: dragonWorn.TCue, Seconds: number } })

local Tune = table.freeze({
	-- Further from the camera than this a piece goes on and off at once and silently.
	MOTION_RANGE = 120,
	-- Moving parts move on a body this near the camera, and not on the camera's own body in first person (hidden).
	JOINTS_RANGE = 150,
	FIRST_PERSON = 1.5,
	-- Past this much of the first-person fade the local body's aura throws nothing.
	HIDDEN_AURA = 0.5,
	-- A body that grows or shrinks (a class's size, an ultimate's) has its pieces fitted to its size once it has moved
	-- RESIZE_STEP of it, and exactly once it has held still RESIZE_SETTLE seconds, its aura then too.
	RESIZE_STEP = 0.05,
	RESIZE_SETTLE = 0.15,
	RESIZE_SAME = 1e-3,
	-- The most of a frame an aura is fed for: a hitch would throw its whole length's particles at once.
	AURA_MAX_DT = 0.1,
	-- Which of the others' auras are drawn is worked out again this often (pickAuras); one drawn counts as this much
	-- nearer than it is, so two at one distance never take turns.
	AURAS_EVERY = 0.5,
	AURAS_KEEP = 0.85,
	-- Painted looks (lookPaint): sorted by distance from the camera (the local player's first) every PAINT_EVERY
	-- seconds; the nearest PAINT_COUNT x the graphics scale painted, those within PAINT_NEAR studs at lookPaint's
	-- NEAR_SCALE and the rest at FAR_SCALE (a full lobby of 24 with four painted slots each would be well past the 80
	-- MiB). The worst case at the top graphics level: 26 looks, every one the biggest texture (the Spider Legs', 256 x
	-- 80: 1.25 MiB at NEAR_SCALE) in its own colours, 32.5 MiB, with every glowing model's mask (4.8 MiB) and the
	-- classes screen's own (1.25 MiB) 38.6 MiB, and up to four on their way beside what they replace (5 MiB): recount it
	-- for a texture past 256 x 80. One painted already holds its
	-- place and its scale for PAINT_HOLD times the distance, so two bodies at about one distance never swap paintings
	-- every pass.
	PAINT_EVERY = 0.5,
	PAINT_COUNT = 16,
	PAINT_NEAR = 40,
	PAINT_HOLD = 1.15,
	-- A look lent for a cast (WingsCue) stays this long past its cue.
	LEND_SECONDS = 1.2,
})

-- One look on a body: its accessories, and its motion while it has one.
type TWorn = {
	Character: Model,
	Look: EquipmentCore.TLook,
	-- The piece whose own look it is, for its trick's motion and glow; nil for a cosmetic (Data/Cosmetics).
	Item: TData.TEquipment?,
	Parts: { equipmentPieces.TPiece },
	-- ADJUST's values it was put on at, as one key: a change puts it on again.
	AdjustKey: string,
	-- Lent for a cast (Borrow: the Gargoyle's wings on a body wearing none) until this os.clock, nil when worn.
	LentUntil: number?,
	At: number,
	IsLeaving: boolean,
	HasKnocked: boolean,
	-- Its moving parts, nil for none; still while it falls on.
	Rig: Joints.TRig?,
	IsArriving: boolean,
	-- The painting last asked for it (paints and scale as one key, "" for its own colours) and its scale, nil for none:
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
	-- The ownRide.Version they were given it by.
	OwnVersion: number,
	-- What it wears is out of sight (dragonWorn.Hide): the effects switched off for it and whether each was on; and whether
	-- something has come on since.
	Out: { [Instance]: boolean }?,
	IsOutDue: boolean,
	-- By look Id (EquipmentCore.TLook).
	Worn: { [number]: TWorn },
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
	-- The Collector's.
	Parade: toyParade.TParade?,
	-- The body's size it was put on at.
	AuraScale: number,
}

-- The aura a body a screen stands up wears (StageAura): its kind, a champion's as championAura wears it, the Collector's
-- toys, and the watch that sheds it with its body.
type TStagedAura = {
	Kind: TData.TAuraKind,
	Aura: championAura.TAura?,
	Parade: toyParade.TParade?,
	Gone: RBXScriptConnection,
}

local EquipmentWearController = {}

-- The look Ids drawn on each player as the server last sent them, how each of those with colour slots is painted (a
-- paint a slot, EquipmentCore.PaintOf) and each adjustable one moved (ADJUST's values), and how the body moves.
local drawnIds: { [Player]: { number } } = {}
local drawnPaints: { [Player]: { [number]: { ColorsCore.TPaint } } } = {}
local drawnAdjusts: { [Player]: { [number]: { number } } } = {}
local drawnMovements: { [Player]: TData.TMovement } = {}
-- When the paint pass last ran, and whether something changed that it must see on the next frame.
local paintedAt = -math.huge
local isPaintDue = false
-- Each player's class (EClassesIds) as the server last sent it.
local drawnClasses: { [Player]: number } = {}
local wearers: { [Model]: TWearer } = {}
-- Every piece in motion, the leaving ones too: the frame loop runs only while this has any.
local moving: { TWorn } = {}
-- What the tricks last said of each body's Phylactery (how full, and whether it is in play) and Trophy Belt (skulls
-- shown, -1 every one), whether its Mini GOOBER frets, how many crystals its Crystal Heart has standing, how full its
-- Egg Sac is (0 to 1; under 0 out of play) and its Dragon's Hoard, so a piece put on again is drawn as it was.
local jarFills: { [Model]: number } = {}
local jarsInPlay: { [Model]: boolean } = {}
local trophiesShown: { [Model]: number } = {}
local goobersFretting: { [Model]: boolean } = {}
local heartFills: { [Model]: number } = {}
local sacFills: { [Model]: number } = {}
local hoardFills: { [Model]: number } = {}
local hoardsInPlay: { [Model]: boolean } = {}
-- The moving looks of the bodies a screen stands up (Stage) and each one's root, stepped while it is in the world.
local staged: { [Model]: { Rigs: { [any]: Joints.TRig }, Root: BasePart } } = {}
local stagedAuras: { [Model]: TStagedAura } = {}
-- The bodies whose aura is not drawn, others being nearer (pickAuras), and when that was last worked out.
local aurasOff: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local aurasPickedAt = -math.huge
-- The wings lent for a cast to a body wearing none (WingsCue), put on at the next frame with the cue they missed.
local lends: { [TWearer]: { Cue: Wings.TCue, Seconds: number? } } = {}
-- The looks out on lend, and whose body they are on.
local lentOut: { [TWorn]: TWearer } = {}

-- The class (an EClassesIds) the server last said `player` plays: 0 until its first word.
function EquipmentWearController.ClassOf(player: Player): number
	return drawnClasses[player] or 0
end

-- How the server last said `player`'s body moves (their Movement look: TMovement), nil for the plain walk.
function EquipmentWearController.MovementOf(player: Player): TData.TMovement?
	return drawnMovements[player]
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
			-- A screen is as bright whatever its piece's glow does.
			local surface = if part.Faces then nil else part.Handle:FindFirstChildOfClass("SurfaceAppearance")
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
		local slot = table.find(item.Colors, item.Glow)
		local look = paints[lookId]
		local paint = if look and slot then look[slot] else nil
		return if paint then paint.Top else nil
	end

	return nil
end

-- The paint of the glowing slot of the look of model `modelName` `character` is drawn wearing (EquipmentCore.GlowOf: the
-- Stone Wings' gem), for the effects it throws; nil for its own colour, a look lent for a cast or none worn.
function EquipmentWearController.LookGlowOf(character: Model, modelName: string): ColorsCore.TPaint?
	local wearer = wearers[character]
	local paints = if wearer then drawnPaints[wearer.Player] else nil
	if not wearer or not paints then return nil end
	for lookId, worn in wearer.Worn do
		if worn.Look.ModelName == modelName then return EquipmentCore.GlowOf(worn.Look, paints[lookId]) end
	end

	return nil
end

-- How `character`'s piece doing `trick` is painted, a paint a colour slot; nil in its own colours.
function EquipmentWearController.PaintsOf(character: Model, trick: TData.TEquipmentTrick): { ColorsCore.TPaint }?
	local wearer = wearers[character]
	local paints = if wearer then drawnPaints[wearer.Player] else nil
	if not wearer or not paints then return nil end
	for lookId, worn in wearer.Worn do
		local item = worn.Item
		if item and item.Trick == trick then return paints[lookId] end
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
end

-- `character` took a blow worth `share` of their health: the moving parts of what they wear flinch (the bull's tail
-- tucks in).
function EquipmentWearController.Flinch(character: Model, share: number)
	animalBox.Cue(character, "Hit")
	local wearer = wearers[character]
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Worn do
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

-- A leg of the Spider Legs `character` wears spears what is at `target` (world): the one stabbing it now, else the
-- nearest free one, its blade then held where `point` answers each frame (nil lets go). Returns that leg's side (1
-- right, -1 left) and the attachment at its blade's tip, or nil when no leg is drawn.
function EquipmentWearController.Skewer(
	character: Model,
	target: Vector3,
	point: () -> Vector3?
): (number?, Attachment?)
	local wearer = wearers[character]
	if not wearer then return nil, nil end
	local now = os.clock()
	for _, brood in broodOf(character, broods) do
		local leg = Brood.Skewer(brood, target, now, point)
		if leg then return leg.Side, Brood.TipPoint(leg) end
	end
	return nil, nil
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

-- What `character`'s Lich did, to the Lich Crown it wears (Crown: a cast, the Doom mark landing at `at`, a Doomsday
-- rising and settling, its ray fired); nothing on a body wearing none.
function EquipmentWearController.CrownCue(character: Model?, cue: Crown.TCue, at: Vector3?)
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		local crown = if rig then rig.Crown else nil
		if crown then Crown.Cue(crown, cue, at) end
	end
end

-- What `character`'s Gargoyle did, to the wings and the tail it wears (Wings, GargoyleTail: a Stone Ward's call, a
-- Shatter clenched until its fire beat `seconds` in, an Awakening's roar of `seconds`). A body wearing no wings is lent
-- them for the cast (an ability borrows its part: PlanCosmetics.md), put on as any look and taken off once the cue is
-- over; the Dragon's answer in their place, and a body wearing no tail does without.
function EquipmentWearController.WingsCue(character: Model?, cue: Wings.TCue, seconds: number?)
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	local now = os.clock()
	local isCued = false
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		local tail = if rig then rig.Gargoyle else nil
		if tail then GargoyleTail.Cue(tail, cue, now, seconds) end
		local dragon = if rig then rig.DragonWings else nil
		if dragon then
			local answer = DRAGON_ANSWERS[cue]
			DragonWings.Cue(dragon, answer.Cue, now, seconds or answer.Seconds)
			isCued = true
		end
		local wings = if rig then rig.Wings else nil
		if not wings then continue end
		Wings.Cue(wings, cue, now, seconds)
		isCued = true
		if worn.LentUntil then worn.LentUntil = math.max(worn.LentUntil, now + (seconds or 0) + Tune.LEND_SECONDS) end
	end
	if isCued or not LENT_WINGS then return end
	-- Lent on the next frame (lend), where putting a look on is.
	lends[wearer] = { Cue = cue, Seconds = seconds }
end

-- What `character`'s Mandrake did, to the spitter shoulders it wears (Spitters: Spitter Pod's toss, Big Bite's
-- beats from its cast, Overgrowth's roar and frenzy for `seconds`, its end); nothing on a body wearing none.
function EquipmentWearController.SpittersCue(character: Model?, cue: Spitters.TCue, seconds: number?)
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		local spitters = if rig then rig.Spitters else nil
		if spitters then Spitters.Cue(spitters, cue, now, seconds) end
	end
end

-- Whether a cast holds `character`'s wings off their beat now (Wings.IsHeld): its beats are not voiced or drawn then.
function EquipmentWearController.AreWingsHeld(character: Model?): boolean
	local wearer = if character then wearers[character] else nil
	if not wearer then return false end
	local now = os.clock()
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		local wings = if rig then rig.Wings else nil
		if wings and Wings.IsHeld(wings, now) then return true end
	end
	return false
end

-- Moves the moving parts of one look worn by `copy` (a body a screen stands up: the classes screen's avatar), its
-- `pieces` already put on, as a player's are, the wings beating on the copy's own wingbeat, until `copy` leaves the
-- world. One rig a look, by `key` (its look Id): a look's rig never reaches another's pieces (the Phylactery's welds
-- every piece it is handed to the root, and took the horns into the body), and changing one look leaves the others'
-- motion running. Nil `pieces` stops that look's. `glow`: its glowing slot's paint (EquipmentCore.GlowOf), which a
-- crown's fire is drawn in.
function EquipmentWearController.Stage(
	copy: Model,
	key: any,
	pieces: { equipmentPieces.TPiece }?,
	glow: ColorsCore.TPaint?
)
	local stage = staged[copy]
	local old = if stage then stage.Rigs[key] else nil
	if old then Joints.Drop(old) end
	if stage then stage.Rigs[key] = nil end
	local rig = if pieces then Joints.Rig(pieces) else nil
	if not rig then return end
	if rig.Crown then Crown.Paint(rig.Crown, glow) end
	if not stage then
		local root = copy:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then return end
		local made = { Rigs = {}, Root = root }
		stage = made
		staged[copy] = made
		copy.Destroying:Once(function()
			for _, each in made.Rigs do
				Joints.Drop(each)
			end
			staged[copy] = nil
		end)
	end
	(stage :: any).Rigs[key] = rig
end

-- A look staged on `copy` (Stage, by `key`) grown or shrunk where it stands (equipmentPieces.Readjust): its rig made
-- again, as its moving parts are measured as it is made, but a crown's, which follows its piece's size itself (made
-- again, it formed out of nothing on every step of a size dragged).
function EquipmentWearController.Restage(
	copy: Model,
	key: any,
	pieces: { equipmentPieces.TPiece },
	glow: ColorsCore.TPaint?
)
	local stage = staged[copy]
	local old = if stage then stage.Rigs[key] else nil
	if not old or old.Crown then return end
	EquipmentWearController.Stage(copy, key, pieces, glow)
end

-- A look staged on `copy` (Stage, by `key`) repainted where it stands: its glowing slot's paint now (nil: its own).
function EquipmentWearController.StageGlow(copy: Model, key: any, glow: ColorsCore.TPaint?)
	local stage = staged[copy]
	local rig = if stage then stage.Rigs[key] else nil
	if rig and rig.Crown then Crown.Paint(rig.Crown, glow) end
end

local function shedStaged(copy: Model, isGone: boolean)
	local worn = stagedAuras[copy]
	if not worn then return end
	stagedAuras[copy] = nil
	worn.Gone:Disconnect()
	if worn.Kind == "Lich" then doomFx.Aura(copy, false) end
	if worn.Aura then championAura.Shed(worn.Aura) end
	if worn.Parade then toyParade.Shed(worn.Parade, isGone) end
	if worn.Kind == "Bats" then animalBox.Shed(copy, BATS) end
end

-- Wears aura `kind` (TCosmetic.Aura) on `copy`, a body a screen stands up in the world (the dressing room's), in
-- `paints` (auraPaint), fed as the players' are until `copy` is destroyed; nil takes it off. Put on again in the same
-- kind, it is only repainted. `isRider`: the copy sits in a pod (StandIn).
function EquipmentWearController.StageAura(
	copy: Model,
	kind: TData.TAuraKind?,
	paints: { ColorsCore.TPaint }?,
	isRider: boolean?
)
	local worn = stagedAuras[copy]
	if worn and worn.Kind ~= kind then
		shedStaged(copy, false)
		worn = nil
	end
	if not kind then return end
	if not worn then
		-- Its boxes hang with the copy's worn pieces, beside it (the stage's wornLooks folder): never in the copy, whose
		-- every part is one FastCluster with its Humanoid.
		local folder = wornLooks.Of(copy) or copy
		worn = {
			Kind = kind,
			Aura = if kind == "Lich"
					or kind == "Collector"
					or kind == "Bats"
				then nil
				else championAura.Wear(kind, copy, equipmentPieces.BodyScale(copy), folder),
			Parade = if kind == "Collector"
				then toyParade.Wear(copy, equipmentPieces.BodyScale(copy), true, isRider)
				else nil,
			Gone = copy.Destroying:Connect(function()
				shedStaged(copy, true)
			end),
		}
		stagedAuras[copy] = worn
		-- A rider's came over with its worn folder (copyCharacter), hung at rest.
		if kind == "Bats" and not isRider then animalBox.Stage(copy, BATS, folder, equipmentPieces.BodyScale(copy)) end
	end

	local paint = auraPaint.Of(kind, paints)
	if kind == "Lich" then doomFx.Aura(copy, true, paint) end
	if worn.Aura then championAura.Paint(worn.Aura, paint) end
end

-- Each instance under `source` against its twin under `copy`, a clone of it with some children taken out since (a copy
-- loses its effects and sounds), matched by name and class in order.
local function pairTwins(source: Instance, copy: Instance, into: { [Instance]: Instance })
	local used: { [Instance]: true } = {}
	local twins = copy:GetChildren()
	for _, child in source:GetChildren() do
		for _, twin in twins do
			if used[twin] or twin.Name ~= child.Name or twin.ClassName ~= child.ClassName then continue end
			used[twin] = true
			into[child] = twin
			pairTwins(child, twin, into)
			break
		end
	end
end

-- `piece` as its twin worn by `copy` (twins: pairTwins'), nil when a part of it has none.
local function twinPiece(
	piece: equipmentPieces.TPiece,
	twins: { [Instance]: Instance },
	copy: Model
): equipmentPieces.TPiece?
	local accessory, handle, attachment = twins[piece.Accessory], twins[piece.Handle], twins[piece.Attachment]
	if not accessory or not handle or not attachment then return nil end
	local twin = table.clone(piece)
	twin.Accessory = accessory :: Accessory
	twin.Handle = handle :: BasePart
	twin.Attachment = attachment :: Attachment
	twin.Mesh = if piece.Mesh then (twins[piece.Mesh] :: any) :: SpecialMesh? else nil
	twin.Pivot = if piece.Pivot then (twins[piece.Pivot] :: any) :: Attachment? else nil
	twin.Faces = if piece.Faces then (twins[piece.Faces] :: any) :: Folder? else nil
	twin.Weld = if piece.Weld then (twins[piece.Weld] :: any) :: Motor6D? else nil
	local bodyAttachment = piece.BodyAttachment
	local limb = if bodyAttachment and bodyAttachment.Parent
		then copy:FindFirstChild(bodyAttachment.Parent.Name)
		else nil
	local found = if limb and bodyAttachment then limb:FindFirstChild(bodyAttachment.Name) else nil
	twin.BodyAttachment = if found and found:IsA("Attachment") then found else nil
	return twin
end

-- Moves the looks `copy` wears as `character` is drawn wearing them, `copy` standing in for it a while (a drop pod's
-- rider: copyCharacter's, its worn folder `folder`, wornLooks'): each moving look's pieces moved as the body's are
-- (Stage), a crown already formed, in their paint, and the aura it wears (StageAura). Returns the handles moved.
function EquipmentWearController.StandIn(copy: Model, character: Model, folder: Instance): { [BasePart]: true }
	local moved: { [BasePart]: true } = {}
	local wearer = wearers[character]
	if not wearer then return moved end
	local twins: { [Instance]: Instance } = {}
	pairTwins(wearer.Folder, folder, twins)
	local paints = drawnPaints[wearer.Player]

	for lookId, worn in wearer.Worn do
		if worn.IsLeaving or worn.LentUntil or not worn.Rig then continue end
		local pieces = {}
		for _, piece in worn.Parts do
			local twin = twinPiece(piece, twins, copy)
			if twin then table.insert(pieces, twin) end
		end
		local glow = EquipmentCore.GlowOf(worn.Look, if paints then paints[lookId] else nil)
		EquipmentWearController.Stage(copy, lookId, pieces, glow)
		local stage = staged[copy]
		local rig = if stage then stage.Rigs[lookId] else nil
		if not rig then continue end
		-- It is on the body already: never formed again over it.
		if rig.Crown then rig.Crown.FormAt = os.clock() - 60 end
		for _, piece in pieces do
			moved[piece.Handle] = true
		end
	end

	local kind = wearer.AuraKind
	if not kind then return moved end
	for _, lookId in drawnIds[wearer.Player] or {} do
		local look = EquipmentCore.LookById[lookId]
		local cosmetic = if look then look.Cosmetic else nil
		if not cosmetic or cosmetic.Aura ~= kind then continue end
		EquipmentWearController.StageAura(copy, kind, if paints then paints[lookId] else nil, true)
		break
	end

	return moved
end

-- The moving parts of kind `kind` (a field of Joints.TRig) among what `character` wears, or nil.
local function wornRig(character: Model, kind: string): any
	local wearer = wearers[character]
	if not wearer then return nil end
	for _, worn in wearer.Worn do
		local found = if worn.Rig then (worn.Rig :: any)[kind] else nil
		if found then return found end
	end
	return nil
end

-- The Phylactery `character` wears (its rig), or nil.
local function jarOf(character: Model): Phylactery.TRig?
	return wornRig(character, "Phylactery")
end

-- The Trophy Belt `character` wears (its rig), or nil.
local function beltOf(character: Model): Trophies.TRig?
	return wornRig(character, "Trophies")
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

-- The Mini GOOBER `character` wears (its rig), or nil.
local function gooberOf(character: Model): MiniGoober.TRig?
	return wornRig(character, "Goober")
end

-- Whether `character`'s Mini GOOBER frets over them.
function EquipmentWearController.GooberFret(character: Model, isFretting: boolean)
	goobersFretting[character] = isFretting
	local goober = gooberOf(character)
	if goober then MiniGoober.SetFretting(goober, isFretting) end
end

-- `character`'s Mini GOOBER starts throwing `good` toward `target` (world), `show` told each beat it is seen making.
function EquipmentWearController.GooberThrow(
	character: Model,
	good: TricksCore.TGood,
	target: Vector3,
	show: MiniGoober.TShow
)
	local goober = gooberOf(character)
	if goober then MiniGoober.Throw(goober, good, target, os.clock(), show) end
end

-- The Crystal Heart `character` wears (its rig), or nil.
local function heartOf(character: Model): CrystalHeart.TRig?
	return wornRig(character, "Heart")
end

-- How many of its crystals stand (0 to 1): `character`'s heart beats by it.
function EquipmentWearController.HeartFill(character: Model, fill: number)
	heartFills[character] = fill
	local heart = heartOf(character)
	if heart then CrystalHeart.SetFill(heart, fill) end
end

-- `character`'s heart holds its breath (its crystals shaking loose), or lets it go.
function EquipmentWearController.HeartClench(character: Model, isClenched: boolean)
	local heart = heartOf(character)
	if heart then CrystalHeart.Clench(heart, isClenched) end
end

-- A crystal goes into `character`'s heart, `strength` 1 for one, more for the last.
function EquipmentWearController.HeartKnock(character: Model, strength: number)
	local heart = heartOf(character)
	if heart then CrystalHeart.Knock(heart, strength, os.clock()) end
end

-- Where `character`'s heart is in the world and the beats it has had so far; nil with none drawn.
function EquipmentWearController.HeartPoints(character: Model): (Vector3?, number)
	local heart = heartOf(character)
	if not heart then return nil, 0 end
	return CrystalHeart.Middle(heart), heart.Beats
end

-- The Egg Sac `character` wears (its rig), or nil.
local function sacOf(character: Model): EggSac.TRig?
	return wornRig(character, "Eggs")
end

-- How full `character`'s sac is (0 to 1, under 0 out of play). Returns the egg it finishes, nil for none.
function EquipmentWearController.SacFill(character: Model, fill: number): number?
	sacFills[character] = fill
	local sac = sacOf(character)
	return if sac then EggSac.SetFill(sac, fill) else nil
end

-- `character`'s sac hatches: its eggs swell, and come open one by one (SacOpen).
function EquipmentWearController.SacHatch(character: Model)
	sacFills[character] = 0
	local sac = sacOf(character)
	if sac then EggSac.Hatch(sac) end
end

-- Egg `index` of `character`'s sac comes open.
function EquipmentWearController.SacOpen(character: Model, index: number)
	local sac = sacOf(character)
	if sac then EggSac.Open(sac, index, os.clock()) end
end

-- How many times one of the eggs of `character`'s full sac has stirred.
function EquipmentWearController.SacStirs(character: Model): number
	local sac = sacOf(character)
	return if sac then sac.Stirs else 0
end

-- The top of egg `index` of `character`'s sac in the world, and the way it looks; nil with none drawn.
function EquipmentWearController.EggTop(character: Model, index: number): (Vector3?, Vector3?)
	local sac = sacOf(character)
	if not sac then return nil, nil end
	return EggSac.Top(sac, index)
end

-- The War Horn `character` wears (its rig), or nil.
local function hornOf(character: Model): WarHorn.TRig?
	return wornRig(character, "Horn")
end

-- A mark of `character`'s horn has caught (`isLast`: the fifth): it nods.
function EquipmentWearController.HornNod(character: Model, isLast: boolean)
	local horn = hornOf(character)
	if horn then WarHorn.Nod(horn, isLast) end
end

-- `character`'s horn is full and holds its breath, or not.
function EquipmentWearController.HornFull(character: Model, isFull: boolean)
	local horn = hornOf(character)
	if horn then WarHorn.SetFull(horn, isFull, os.clock()) end
end

-- `character`'s horn draws its breath, and blows WarCall.WINDUP later.
function EquipmentWearController.HornBlow(character: Model)
	local horn = hornOf(character)
	if horn then WarHorn.Blow(horn, os.clock()) end
end

-- The middle of the mouth of `character`'s horn, its Y out of it, and the hole of its cup; nil with none drawn.
function EquipmentWearController.HornMouth(character: Model): CFrame?
	local horn = hornOf(character)
	return if horn then WarHorn.Mouth(horn) else nil
end
function EquipmentWearController.HornCup(character: Model): Vector3?
	local horn = hornOf(character)
	return if horn then WarHorn.Cup(horn) else nil
end

-- Mark `mark` of `character`'s horn: where it is and the way it faces; and the handle it is with the spot its light stands at in it.
function EquipmentWearController.HornMark(character: Model, mark: number): (Vector3?, Vector3?)
	local horn = hornOf(character)
	if not horn then return nil, nil end
	return WarHorn.Mark(horn, mark)
end
function EquipmentWearController.HornSpot(character: Model, mark: number): (BasePart?, CFrame?)
	local horn = hornOf(character)
	if not horn then return nil, nil end
	return WarHorn.Spot(horn, mark)
end

-- The Dragon's Hoard `character` wears (its rig), or nil: none of what follows asks for one to be there.
local function hoardOf(character: Model): DragonHoard.TRig?
	return wornRig(character, "Hoard")
end

-- How full `character`'s chest is drawn (0 to 1: its coins, their heat, its lid), and whether it is in play.
function EquipmentWearController.HoardFill(character: Model, fill: number, isInPlay: boolean)
	hoardFills[character] = fill
	hoardsInPlay[character] = isInPlay
	local hoard = hoardOf(character)
	if hoard then DragonHoard.SetFill(hoard, fill, isInPlay) end
end

-- A coin went into it; it holds its breath; it is thrown open or drops shut; a coin left it.
function EquipmentWearController.HoardCaught(character: Model)
	local hoard = hoardOf(character)
	if hoard then DragonHoard.Caught(hoard) end
end
function EquipmentWearController.HoardGather(character: Model)
	local hoard = hoardOf(character)
	if hoard then DragonHoard.Gather(hoard) end
end
function EquipmentWearController.HoardOpen(character: Model, isOpen: boolean)
	local hoard = hoardOf(character)
	if hoard then DragonHoard.SetOpen(hoard, isOpen) end
end
function EquipmentWearController.HoardThrew(character: Model)
	local hoard = hoardOf(character)
	if hoard then DragonHoard.Threw(hoard) end
end

-- How far over its own height it is to fly (studs).
function EquipmentWearController.HoardRise(character: Model, rise: number)
	local hoard = hoardOf(character)
	if hoard then DragonHoard.SetRise(hoard, rise) end
end

-- The gap under its lid in the world, and its open mouth with its Y out of it; its body; and how many times its wings have beaten
-- (0 again when it is put on again). Nil with none drawn.
function EquipmentWearController.HoardPoints(character: Model): (Vector3?, CFrame?)
	local hoard = hoardOf(character)
	if not hoard then return nil, nil end
	return DragonHoard.Points(hoard)
end
function EquipmentWearController.HoardPart(character: Model): BasePart?
	local hoard = hoardOf(character)
	return if hoard then hoard.Parts.Body.Piece.Handle else nil
end
function EquipmentWearController.HoardFlaps(character: Model): number
	local hoard = hoardOf(character)
	return if hoard then hoard.Flaps else 0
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

-- The handles a body coming back out of a dragon keeps out of sight (followReturn).
local heldBack: { [BasePart]: true } = {}

local function destroy(worn: TWorn)
	stop(worn)
	local rig = worn.Rig
	if rig then Joints.Drop(rig) end
	for _, part in worn.Parts do
		-- (it may go before the way back is over)
		heldBack[part.Handle] = nil
		part.Accessory:Destroy()
	end
	local animal = EquipmentCore.AnimalOf(worn.Look)
	if animal then animalBox.Shed(worn.Character, animal) end
end

-- Hides the avatar's accessories under the pieces on, coming on and still flicking off, and shows the rest: a hat
-- comes back once the helm that hid it is gone, not as it starts to go.
local function cover(wearer: TWearer)
	local attachments = {}
	local sitsOn = {}
	local lift: number? = nil
	local function mark(worn: TWorn)
		lift = EquipmentCore.LiftOf(worn.Look) or lift
		local isCovering = EquipmentCore.Covers(worn.Look)
		for _, part in worn.Parts do
			sitsOn[part.Attachment.Name] = true
			if isCovering then attachments[part.Attachment.Name] = true end
		end
		-- An animal worn as a hat covers what a hat does.
		if isCovering and EquipmentCore.AnimalOf(worn.Look) and worn.Look.Place == "Head" then
			attachments.HatAttachment = true
		end
	end
	for _, worn in wearer.Worn do
		mark(worn)
	end
	for _, worn in moving do
		if worn.IsLeaving and worn.Character == wearer.Character then mark(worn) end
	end
	equipmentPieces.CoverAvatar(wearer.Character, attachments, sitsOn, wearer.Kept, lift)
end

-- How `player` has `look` moved (ADJUST's values, at rest for none) and as a key.
local function adjustOf(player: Player, look: EquipmentCore.TLook): ({ number }, string)
	local adjusts = drawnAdjusts[player]
	local values = if adjusts then adjusts[look.Id] else nil
	if not values or EquipmentCore.IsAtRest(values) then return EquipmentCore.RestAdjust(), "" end
	return values, table.concat(values, ",")
end

-- The moving parts of pieces on `wearer` (nil for none), as full and as fretful as the body's are now.
local function rigOf(wearer: TWearer, parts: { equipmentPieces.TPiece }): Joints.TRig?
	local rig = Joints.Rig(parts)
	if not rig then return nil end
	local character = wearer.Character
	if rig.Phylactery then
		Phylactery.SetFill(rig.Phylactery, jarFills[character] or 1, jarsInPlay[character] == true)
	end
	if rig.Trophies then Trophies.Show(rig.Trophies, trophiesShown[character] or -1) end
	if rig.Goober then MiniGoober.SetFretting(rig.Goober, goobersFretting[character] == true) end
	if rig.Heart then CrystalHeart.SetFill(rig.Heart, heartFills[character] or 0) end
	if rig.Eggs then EggSac.SetFill(rig.Eggs, sacFills[character] or -1) end
	if rig.Hoard then DragonHoard.SetFill(rig.Hoard, hoardFills[character] or 1, hoardsInPlay[character] == true) end

	return rig
end

-- Puts `look` on the wearer where ADJUST moves it; `isMoved` plays its fall near the camera.
local function putOn(wearer: TWearer, look: EquipmentCore.TLook, isMoved: boolean): TWorn
	local values, key = adjustOf(wearer.Player, look)
	local adjust, size, spread = EquipmentCore.AdjustFrame(values, wearer.Scale)
	local parts = {}
	local animal = EquipmentCore.AnimalOf(look)
	if animal then animalBox.Wear(wearer.Character, animal, wearer.Folder, wearer.Scale) end
	for _, accessory in if animal then {} else equipmentPieces.CloneModel(look.ModelName) do
		local part = equipmentPieces.Attach(wearer.Character, accessory, wearer.Folder, adjust, size, spread)
		if part then
			table.insert(parts, part)
		else
			accessory:Destroy()
		end
	end

	local worn: TWorn = {
		Character = wearer.Character,
		Look = look,
		Item = look.Piece,
		Parts = parts,
		AdjustKey = key,
		LentUntil = nil,
		At = os.clock(),
		IsLeaving = false,
		HasKnocked = false,
		Rig = rigOf(wearer, parts),
		IsArriving = false,
	}
	local rig = worn.Rig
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

-- `isInstant`: the body is leaving, or the aura is put straight on again (the Collector's toys go with no show of it).
local function takeOffAura(wearer: TWearer, isInstant: boolean)
	if wearer.AuraKind == "Lich" then doomFx.Aura(wearer.Character, false) end
	if wearer.Aura then championAura.Shed(wearer.Aura) end
	if wearer.Parade then toyParade.Shed(wearer.Parade, isInstant) end
	if wearer.AuraKind == "Bats" then animalBox.Shed(wearer.Character, BATS) end
	wearer.AuraKind, wearer.Aura, wearer.Parade = nil, nil, nil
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
		takeOffAura(wearer, false)
		wearer.AuraKind = kind
		wearer.AuraScale = wearer.Scale
		if kind == "Collector" then
			wearer.Parade = toyParade.Wear(wearer.Character, wearer.Scale, false)
			warmAssets.Collector()
		elseif kind == "Bats" then
			animalBox.Wear(wearer.Character, BATS, wearer.Folder, wearer.Scale)
		elseif kind and kind ~= "Lich" then
			wearer.Aura = championAura.Wear(kind, wearer.Character, wearer.Scale, wearer.Folder)
		end
	end
	-- Put on again while it is on, it is only repainted.
	if kind == "Lich" then doomFx.Aura(wearer.Character, true, paint) end
	if wearer.Aura then championAura.Paint(wearer.Aura, paint) end
end

-- Puts on and takes off the wearer's looks to match what they show (a lent one kept until its cast is over), and puts
-- on again one ADJUST moved. `isMoved` false sets them straight there (a character just in), true plays their motion.
local function refresh(wearer: TWearer, isMoved: boolean)
	local wanted: { [number]: EquipmentCore.TLook } = {}
	for _, lookId in drawnIds[wearer.Player] or {} do
		local look = EquipmentCore.LookById[lookId]
		if look and (look.ModelName ~= "" or EquipmentCore.AnimalOf(look)) then wanted[lookId] = look end
	end

	local now = os.clock()
	for lookId, worn in wearer.Worn do
		local look = wanted[lookId]
		if look then
			worn.LentUntil = nil
			local _, key = adjustOf(wearer.Player, look)
			if key == worn.AdjustKey then continue end
			-- Moved by ADJUST: on again where it now sits, at once (the locker's own copy shows the move).
			destroy(worn)
			wearer.Worn[lookId] = putOn(wearer, look, false)
			continue
		end
		if worn.LentUntil and worn.LentUntil > now then continue end
		wearer.Worn[lookId] = nil
		takeOff(worn, isMoved)
	end
	for lookId, look in wanted do
		if wearer.Worn[lookId] then continue end
		wearer.Worn[lookId] = putOn(wearer, look, isMoved)
	end
	-- A crown's fire in its soul's paint: its effects follow every repaint, its texture only when the paint pass gets
	-- to it.
	local paints = drawnPaints[wearer.Player]
	for lookId, worn in wearer.Worn do
		local crown = if worn.Rig then worn.Rig.Crown else nil
		if crown then Crown.Paint(crown, EquipmentCore.GlowOf(worn.Look, if paints then paints[lookId] else nil)) end
	end
	-- What is painted, and how, is the paint pass's: on the next frame.
	isPaintDue = true

	cover(wearer)
	refreshAura(wearer)
end

-- Lends the wings asked for by WingsCue, playing the cue they were lent for.
local function lend(now: number)
	for wearer, ask in lends do
		lends[wearer] = nil
		if wearers[wearer.Character] ~= wearer or not LENT_WINGS or wearer.Worn[LENT_WINGS.Id] then continue end
		local lent = putOn(wearer, LENT_WINGS, true)
		lent.LentUntil = now + (ask.Seconds or 0) + Tune.LEND_SECONDS
		wearer.Worn[LENT_WINGS.Id] = lent
		lentOut[lent] = wearer
		local rig = lent.Rig
		if rig and rig.Wings then Wings.Cue(rig.Wings, ask.Cue, now, ask.Seconds) end
	end
end

-- Takes off every look lent for a cast whose cue is over (WingsCue). One the server has since said is worn (its
-- LentUntil cleared by refresh) or whose body has gone is only forgotten.
local function returnLent(now: number)
	for worn, wearer in lentOut do
		local untilAt = worn.LentUntil
		if untilAt and untilAt > now and wearers[wearer.Character] == wearer then continue end
		lentOut[worn] = nil
		if not untilAt or wearers[wearer.Character] ~= wearer then continue end
		wearer.Worn[worn.Look.Id] = nil
		takeOff(worn, true)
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

-- The wearer's body has changed size: every look is grown to it where it sits. Cloned again at each step of a frenzy's
-- growth, they held a phone 37 ms a frame of its leap. Its moving parts are measured as its rig is made, so that is made
-- again, but a crown's, which follows its piece's size itself.
local function resize(wearer: TWearer, scale: number)
	wearer.Scale = scale
	animalBox.Resize(wearer.Character, scale)
	for _, worn in wearer.Worn do
		local adjust, size, spread = EquipmentCore.AdjustFrame(adjustOf(wearer.Player, worn.Look), scale)
		for _, part in worn.Parts do
			-- Against the size it is drawn at, never the last one followed: a look put on as the body changed took the new
			-- size already, and was grown twice.
			equipmentPieces.Readjust(part, adjust, scale * size / part.Scale, spread)
		end
		local rig = worn.Rig
		if not rig or rig.Crown then continue end
		Joints.Drop(rig)
		worn.Rig = rigOf(wearer, worn.Parts)
	end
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
		local isStill = now - wearer.SeenAt >= Tune.RESIZE_SETTLE
		if off >= Tune.RESIZE_SAME and (isStill or off >= wearer.Scale * Tune.RESIZE_STEP) then
			resize(wearer, scale)
		elseif isStill and wearer.AuraKind and math.abs(wearer.AuraScale - scale) >= Tune.RESIZE_SAME then
			-- An aura is worn again at the body's new size, once, as it has stopped changing.
			takeOffAura(wearer, true)
			refreshAura(wearer)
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
		if (wearer.Head.Position - camera).Magnitude < Tune.FIRST_PERSON or wearer.Out then continue end
		local beat, flying = BodyPoseController.WingbeatOf(wearer.Character)
		for _, worn in wearer.Worn do
			local rig = worn.Rig
			if rig and not worn.IsArriving then Joints.Step(rig, dt, now, wearer.Root, beat, flying) end
		end
	end
	for copy, stage in staged do
		-- A copy waiting hidden on a stage (dressingRoom.Wait) moves nothing anybody sees.
		if not copy:IsDescendantOf(game) or hiddenBodies.Is(copy) then continue end
		local beat, flying = BodyPoseController.WingbeatOf(copy)
		for _, rig in stage.Rigs do
			Joints.Step(rig, dt, now, stage.Root, beat, flying)
		end
	end
end

type TOther = { Body: Model, Aura: championAura.TAura?, Away: number }

local function isNearer(a: TOther, b: TOther): boolean
	return a.Away < b.Away
end

local function otherAt(body: Model, aura: championAura.TAura?, at: Vector3, camera: Vector3): TOther
	local away = (at - camera).Magnitude
	return { Body = body, Aura = aura, Away = if aurasOff[body] then away else away * Tune.AURAS_KEEP }
end

-- Which other players' auras are drawn: the nearest to the camera (fxBudget.OthersAuras). The rest are fed nothing, and
-- what they threw lives out its life. The Bats are animals, not an aura of particles, and stay.
local function pickAuras(camera: Vector3)
	local now = os.clock()
	if now - aurasPickedAt < Tune.AURAS_EVERY then return end
	aurasPickedAt = now
	local most = fxBudget.OthersAuras()
	if most == math.huge and next(aurasOff) == nil then return end

	local others: { TOther } = {}
	for _, wearer in wearers do
		local kind = wearer.AuraKind
		if not kind or kind == "Bats" or wearer.Player == LocalPlayer then continue end
		table.insert(others, otherAt(wearer.Character, wearer.Aura, wearer.Root.Position, camera))
	end
	table.sort(others, isNearer)
	table.clear(aurasOff)
	for rank, other in others do
		local isOff = rank > most
		if isOff then aurasOff[other.Body] = true end
		doomFx.Hold(other.Body, isOff)
		local light = other.Aura and other.Aura.Light
		if light then light.Enabled = not isOff end
	end
end

-- Every aura worn, a frame's worth: not its own wearer's in first person, whose eye is inside it. The local body's
-- first person is its head's fade (hideOwn), never the distance alone: a shake or a cast's lean moves the camera off.
local function feedAuras(dt: number)
	local camera = Workspace.CurrentCamera.CFrame.Position
	local fed = math.min(dt, Tune.AURA_MAX_DT)
	pickAuras(camera)
	for _, wearer in wearers do
		local isOff = aurasOff[wearer.Character] == true or wearer.Out ~= nil
		-- The toys are put away for whoever looks out of their own head, so they are stepped all the same.
		if wearer.Parade then toyParade.Feed(wearer.Parade, fed, isOff or wearer.Hidden > Tune.HIDDEN_AURA) end
		local aura = wearer.Aura
		if not aura or isOff or wearer.Hidden > Tune.HIDDEN_AURA then continue end
		if (wearer.Head.Position - camera).Magnitude < Tune.FIRST_PERSON then continue end
		championAura.Feed(aura, fed)
	end
	for copy, worn in stagedAuras do
		if worn.Aura and copy:IsDescendantOf(Workspace) then championAura.Feed(worn.Aura, fed) end
		if worn.Parade then toyParade.Feed(worn.Parade, fed, false) end
	end
	toyParade.Step(fed)
end

-- Asks lookPaint for `worn`'s painting: `paints` at `scale`, or its own colours (nil scale). Asked again only when it
-- changes.
local function paint(worn: TWorn, look: EquipmentCore.TLook, paints: { ColorsCore.TPaint }, scale: number?)
	local key = if scale then `{ColorsCore.KeyOf(paints)}@{scale}` else ""
	if worn.Painted == key then return end
	worn.Painted = key
	worn.PaintScale = scale
	local handles = table.create(#worn.Parts)
	for _, part in worn.Parts do
		table.insert(handles, part.Handle)
	end
	local asked = if scale then paints else table.create(#paints, ColorsCore.OWN)
	lookPaint.Paint(handles, look.ModelName, asked, scale)
	-- A hat's other faces are painted beside it, each from a map of its own.
	local hat = if worn.Rig then worn.Rig.Slime else nil
	if not hat then return end
	for face, holder in if scale then SlimeHat.HoldersOf(hat) else hat.Holders do
		lookPaint.Paint({ holder }, look.ModelName .. face, asked, scale)
	end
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
			local painted = paints[lookId]
			local look = EquipmentCore.LookById[lookId]
			if not painted or not look or worn.IsLeaving then continue end
			if ColorsCore.IsAllOwn(painted) then
				paint(worn, look, painted, nil)
				continue
			end
			local distance = if wearer.Player == localPlayer then 0 else (wearer.Root.Position - eye).Magnitude
			local rank = if worn.PaintScale then distance / Tune.PAINT_HOLD else distance
			table.insert(candidates, { Worn = worn, Look = look, Paints = painted, Distance = distance, Rank = rank })
		end
	end
	table.sort(candidates, function(a, b)
		return a.Rank < b.Rank
	end)

	local budget = math.max(1, math.round(Tune.PAINT_COUNT * GraphicsQualityController.Scale()))
	for index, candidate in candidates do
		local worn = candidate.Worn
		if index > budget then
			paint(worn, candidate.Look, candidate.Paints, nil)
			continue
		end
		local reach = if worn.PaintScale == lookPaint.NEAR_SCALE
			then Tune.PAINT_NEAR * Tune.PAINT_HOLD
			else Tune.PAINT_NEAR
		local scale = if candidate.Distance <= reach then lookPaint.NEAR_SCALE else lookPaint.FAR_SCALE
		paint(worn, candidate.Look, candidate.Paints, scale)
	end
end

local function putOut(out: { [Instance]: boolean }, instance: Instance)
	if instance:IsA("BasePart") or instance:IsA("Decal") then
		(instance :: any).LocalTransparencyModifier = 1
	elseif
		instance:IsA("ParticleEmitter")
		or instance:IsA("Light")
		or instance:IsA("Beam")
		or instance:IsA("Trail")
	then
		local effect = instance :: any
		if out[instance] == nil then out[instance] = effect.Enabled end
		effect.Enabled = false
	end
end

-- Takes out of sight what the bodies a transformation asks for wear (dragonWorn.Hide), what they put on meanwhile too, and
-- gives it back. The local player's own goes back to what first person has it at (hideOwn, which runs after).
local function followHidden()
	for _, wearer in wearers do
		local isHidden = dragonWorn.IsHidden(wearer.Character)
		local out = wearer.Out
		if not isHidden and not out then continue end
		if isHidden then
			if out and not wearer.IsOutDue then continue end
			local taken = out or {}
			wearer.Out = taken
			wearer.IsOutDue = false
			for _, instance in wearer.Folder:GetDescendants() do
				putOut(taken, instance)
			end
			if wearer.AuraKind == "Lich" then doomFx.Hold(wearer.Character, true) end
			continue
		end
		wearer.Out = nil
		for effect, wasOn in out :: { [Instance]: boolean } do
			if effect.Parent then (effect :: any).Enabled = wasOn end
		end
		if wearer.AuraKind == "Lich" then doomFx.Hold(wearer.Character, aurasOff[wearer.Character] == true) end
		wearer.IsHideDue = true
		if wearer.Player == LocalPlayer or hiddenBodies.Is(wearer.Character) then continue end
		for _, instance in wearer.Folder:GetDescendants() do
			if instance:IsA("BasePart") or instance:IsA("Decal") then
				(instance :: any).LocalTransparencyModifier = 0
			end
		end
	end
end

-- What hangs on the back, by the spot it is worn on.
local BACK = table.freeze({ NeckAttachment = true, WaistCenterAttachment = true }) :: { [string]: boolean }
local returning: { [Model]: true } = {}

-- The looks of a body that comes back out of a dragon, drawn as large as dragonWorn.Return says: hidden or not, so none of them
-- is ever seen whole before it has grown.
local function followReturn()
	for character in returning do
		if dragonWorn.ReturnOf(character) then continue end
		returning[character] = nil
		local wearer = wearers[character]
		for _, worn in if wearer then wearer.Worn else {} do
			for _, part in worn.Parts do
				heldBack[part.Handle] = nil
				equipmentPieces.Grow(part, nil)
			end
		end
	end
	for character, to in dragonWorn.Returning() do
		local wearer = wearers[character]
		if not wearer or not to then continue end
		returning[character] = true
		for _, worn in wearer.Worn do
			if worn.IsArriving or worn.IsLeaving then continue end
			local rig = worn.Rig
			local own: number?, about: Vector3? = nil, nil
			if rig and rig.DragonWings then
				own, about = to.Wings, rig.DragonWings.From
			elseif rig and rig.DragonTail then
				own, about = to.Tail, rig.DragonTail.From
			elseif rig and rig.DragonChest then
				own, about = to.Chest, rig.DragonChest.From
			end
			local isHeld = to.IsHeld and rig ~= nil and (rig.DragonWings or rig.DragonTail) ~= nil
			for _, part in worn.Parts do
				if isHeld then
					heldBack[part.Handle] = true
				elseif heldBack[part.Handle] then
					heldBack[part.Handle] = nil
					part.Handle.LocalTransparencyModifier = if wearer.Player == LocalPlayer then wearer.Hidden else 0
				end
				local share = own or if BACK[part.Attachment.Name] then to.Back else to.Body
				-- (in steps: a size is a rebuild)
				share = math.round(share * 50) / 50
				equipmentPieces.Grow(part, if share == 1 then nil else math.max(share, 0.02), about)
			end
		end
	end
end

-- First person hides the body by its parts' LocalTransparencyModifier (the PlayerModule's TransparencyController,
-- which covers only the character's own descendants): the local player's pieces outside it take the head's, but for the
-- ride that carries them and what is on their legs, which they see (ownRide).
local function hideOwn()
	local character = LocalPlayer.Character
	local wearer = if character then wearers[character] else nil
	if not wearer or wearer.Out then return end
	-- Asked first: whether the ride is seen this frame is worked out here, and its version with it.
	ownRide.IsShown(wearer.Character)
	local amount = wearer.Head.LocalTransparencyModifier
	if amount == wearer.Hidden and not wearer.IsHideDue and wearer.OwnVersion == ownRide.Version then return end
	wearer.Hidden = amount
	wearer.IsHideDue = false
	wearer.OwnVersion = ownRide.Version
	for _, worn in wearer.Folder:GetChildren() do
		local fade = ownRide.WornFade(worn, amount)
		if worn:IsA("BasePart") or worn:IsA("Decal") then (worn :: any).LocalTransparencyModifier = fade end
		for _, piece in worn:GetDescendants() do
			if not piece:IsA("BasePart") and not piece:IsA("Decal") then continue end
			(piece :: any).LocalTransparencyModifier = if ownRide.IsOut(worn, piece.Name) then 1 else fade
		end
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
	lend(now)
	returnLent(now)
	followReturn()
	followHidden()
	hideOwn()
	for handle in heldBack do
		if handle.LocalTransparencyModifier ~= 1 then handle.LocalTransparencyModifier = 1 end
	end
	stepJoints(dt, now)
	animalBox.Step(dt)
	feedAuras(dt)
	paintPass(now)
end

-- The character whose network id is `killerId` killed something (an enemy, a range dummy) whose chest was at `at`:
-- the moving parts of what it wears lash (the bull's tail) and the crown takes its soul.
local function killed(killerId: number, at: Vector3?)
	local entity = CharacterCore.GetCharacterByInstanceId(killerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Worn do
		local rig = worn.Rig
		if rig then Joints.Lash(rig, now, at) end
	end
end

-- `tool`, in `wearer`'s hand, drawn outside the body once the body is in the world and the tool's model has arrived.
local holdTool = frameLabel("Held.worn", function(wearer: TWearer, tool: Tool)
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
end)

EquipmentWearController.OnStart = function()
	Spitters.GlowOf = function(character: Model): ColorsCore.TPaint?
		return EquipmentWearController.LookGlowOf(character, "SpitterShoulders")
	end
	GargoyleTail.GlowOf = function(character: Model): ColorsCore.TPaint?
		return EquipmentWearController.LookGlowOf(character, "GargoyleTail")
	end
	RunService.PreRender:Connect(frameLabel("EquipmentWearController", frame))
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
		OwnVersion = 0,
		Out = nil,
		IsOutDue = false,
		Worn = {},
		Kept = {},
		Connections = {},
		Scale = equipmentPieces.BodyScale(character),
		SeenScale = 0,
		AuraScale = 1,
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
			-- A package's CharacterMesh put back by CoverAvatar comes in here too: covering again leaves it.
			if child:IsA("Accessory") or child:IsA("CharacterMesh") then cover(wearer) end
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
			wearer.IsOutDue = true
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
end :: TCharacterEvents.OnCharacterAdded

EquipmentWearController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	jarFills[character] = nil
	jarsInPlay[character] = nil
	trophiesShown[character] = nil
	goobersFretting[character] = nil
	heartFills[character] = nil
	sacFills[character] = nil
	hoardFills[character] = nil
	hoardsInPlay[character] = nil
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
	takeOffAura(wearer, true)
	wornLooks.ReleaseAll(character)
	wornLooks.Set(character, nil)
	wearer.Folder:Destroy()
end :: TCharacterEvents.OnCharacterRemoving

EquipmentWearController.OnPlayerDisconnected = function(player: Player)
	drawnIds[player] = nil
	drawnPaints[player] = nil
	drawnAdjusts[player] = nil
	drawnMovements[player] = nil
	drawnClasses[player] = nil
	wornEquipment.Forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- The first word for a player is what they wore on joining, not a change: their character is often in before their
-- profile loads, so it goes straight on, silently.
ServerNetworkEquipment.Worn.On(
	function(player: Player, wornPieceIds: { number }, shownIds: { number }, classId: number, bytes: { number })
		if not player or player.Parent ~= Players then return end
		local looks = {}
		for _, lookId in shownIds do
			local look = EquipmentCore.LookById[lookId]
			if look then table.insert(looks, look) end
		end
		local paints, adjusts = EquipmentCore.UnpackLooks(looks, bytes, 1)
		drawnPaints[player] = paints
		drawnAdjusts[player] = adjusts
		drawnMovements[player] = EquipmentCore.MovementOf(looks)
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
		warmAssets.Class(classId)
		warmAssets.Pieces(pieces)
		warmAssets.Animals(looks)
		for _, wearer in wearers do
			if wearer.Player == player then refresh(wearer, isChange) end
		end
	end
)

return Ignis.Register(EquipmentWearController)
