-- What each player shows of their equipment (Equipment.Worn, EquipmentService: each slot's cosmetic, else the piece it
-- holds, unless it is drawn bare), drawn on every character by every client in both places: each piece's accessories
-- welded to the body by their attachments (equipmentPieces), in a folder of their own. Put on, a piece falls onto its
-- spot and knocks; taken off, it is flicked away. The avatar's own accessories a shown piece covers (a helm over the
-- hats and hair) are hidden while it is on. The pieces are children of the character, so first person hides them with
-- the body. A piece with moving parts (a tail, a jaw: Joints) moves them on every body near the camera.
-- A player's class's marks (TClass.Marks: the Minotaur's horns and tail) are drawn the same way, as part of the body:
-- over whatever is worn, hiding none of the avatar's own accessories.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local equipmentPieces = require(script.Parent.Parent.Utils.equipmentPieces)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local Brood = require(script.Brood)
local Joints = require(script.Joints)
local Phylactery = require(script.Phylactery)
local Trophies = require(script.Trophies)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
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

local PIECES = DataCore.Equipment.ById

local Tune = table.freeze({
	-- Further from the camera than this a piece goes on and off at once and silently.
	MOTION_RANGE = 120,
	-- The folder each character's pieces are kept in.
	FOLDER = "Equipment",
	-- Moving parts move on a body this near the camera, and not on the camera's own body in first person (hidden).
	JOINTS_RANGE = 150,
	FIRST_PERSON = 1.5,
	-- A body that grows or shrinks (a class's size, an ultimate's) has its pieces put on again at its size once it
	-- has moved RESIZE_STEP of it, and exactly once it has held still RESIZE_SETTLE seconds: each time is every piece
	-- cloned again.
	RESIZE_STEP = 0.05,
	RESIZE_SETTLE = 0.15,
	RESIZE_SAME = 1e-3,
})

-- One piece of equipment on a body: its accessories, and its motion while it has one.
type TWorn = {
	Character: Model,
	-- The piece as it is drawn: its record in the look it is worn in (EquipmentCore.Look); nil for a class's mark
	-- (TClass.Marks), which covers nothing of the avatar's.
	Item: TData.TEquipment?,
	Parts: { equipmentPieces.TPiece },
	At: number,
	IsLeaving: boolean,
	HasKnocked: boolean,
	-- Its moving parts, nil for none; still while it falls on.
	Rig: Joints.TRig?,
	IsArriving: boolean,
}

type TWearer = {
	Player: Player,
	Character: Model,
	Root: BasePart,
	Head: BasePart,
	Folder: Folder,
	-- By piece Id, and the class's marks by model name.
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
}

local EquipmentWearController = {}

-- The piece Ids drawn on each player as the server last sent them, and the look each is drawn in.
local drawnIds: { [Player]: { number } } = {}
local drawnLooks: { [Player]: { number } } = {}
-- Each player's class (EClassesIds) as the server last sent it, whose marks are drawn on them.
local drawnClasses: { [Player]: number } = {}
local wearers: { [Model]: TWearer } = {}
-- Every piece in motion, the leaving ones too: the frame loop runs only while this has any.
local moving: { TWorn } = {}
-- What the tricks last said of each body's Phylactery (how full, and whether it is in play) and Trophy Belt (skulls
-- shown, -1 every one), so a piece put on again is drawn as it was.
local jarFills: { [Model]: number } = {}
local jarsInPlay: { [Model]: boolean } = {}
local trophiesShown: { [Model]: number } = {}

-- The class (an EClassesIds) the server last said `player` plays: 0 until its first word.
function EquipmentWearController.ClassOf(player: Player): number
	return drawnClasses[player] or 0
end

-- The accessories of the class's marks drawn on `character` (TClass.Marks): the classes screen copies the body
-- without them and puts on the marks of the class on show.
function EquipmentWearController.MarksOn(character: Model): { Accessory }
	local found = {}
	local wearer = wearers[character]
	if not wearer then return found end
	for _, worn in wearer.Marks do
		for _, part in worn.Parts do
			table.insert(found, part.Accessory)
		end
	end

	return found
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
	if isMoved and first and isNearCamera(first.Handle) then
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

-- Puts on and takes off the wearer's pieces to match what they wear. `isMoved` false sets them straight there (a
-- character just in), true plays their motion. A piece worn in another look is taken off and put on again.
local function refresh(wearer: TWearer, isMoved: boolean)
	local wanted = {}
	local looks = drawnLooks[wearer.Player] or {}
	for index, itemId in drawnIds[wearer.Player] or {} do
		local item = PIECES[itemId]
		if item then wanted[itemId] = EquipmentCore.Look(item, looks[index] or 0) end
	end

	for itemId, worn in wearer.Worn do
		if wanted[itemId] == worn.Item then continue end
		wearer.Worn[itemId] = nil
		takeOff(worn, isMoved)
	end
	for itemId, item in wanted do
		if wearer.Worn[itemId] then continue end
		wearer.Worn[itemId] = putOn(wearer, equipmentPieces.Clone(item), item, isMoved)
	end

	cover(wearer)
end

-- Puts on and takes off the marks of the wearer's class to match it, as refresh does the pieces.
local function refreshMarks(wearer: TWearer, isMoved: boolean)
	local class = DataCore.Classes.ById[drawnClasses[wearer.Player] or 0]
	local marks = if class then class.Marks else nil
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
		for _, worn in wearer.Marks do
			local rig = worn.Rig
			if rig and not worn.IsArriving then Joints.Step(rig, dt, now, wearer.Root) end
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
	stepJoints(dt, now)
end

-- The character whose network id is `killerId` killed something (an enemy, a range dummy): the moving parts of its
-- class's marks lash (the bull's tail).
local function killed(killerId: number)
	local entity = CharacterCore.GetCharacterByInstanceId(killerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local wearer = if character then wearers[character] else nil
	if not wearer then return end
	local now = os.clock()
	for _, worn in wearer.Marks do
		local rig = worn.Rig
		if rig then Joints.Lash(rig, now) end
	end
end

EquipmentWearController.OnStart = function()
	RunService.PreRender:Connect(frame)
	targetHits.Killed:Connect(function(_, killerId: number)
		killed(killerId)
	end)
end

EquipmentWearController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	local player = Players:GetPlayerFromCharacter(character)
	if not player then return end

	local folder = Instance.new("Folder")
	folder.Name = Tune.FOLDER
	folder.Parent = character
	local wearer: TWearer = {
		Player = player,
		Character = character,
		Root = character.HumanoidRootPart,
		Head = character.Head,
		Folder = folder,
		Worn = {},
		Marks = {},
		Kept = {},
		Connections = {},
		Scale = equipmentPieces.BodyScale(character),
		SeenScale = 0,
		SeenAt = 0,
	}
	wearers[character] = wearer
	-- The avatar's accessories can arrive after the body: each is covered as it comes.
	table.insert(
		wearer.Connections,
		character.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Accessory") then cover(wearer) end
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
end :: TCharacterEvents.OnCharacterRemoving

EquipmentWearController.OnPlayerDisconnected = function(player: Player)
	drawnIds[player] = nil
	drawnLooks[player] = nil
	drawnClasses[player] = nil
	wornEquipment.Forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- The first word for a player is what they wore on joining, not a change: their character is often in before their
-- profile loads, so it goes straight on, silently.
ServerNetworkEquipment.Worn.On(
	function(player: Player, wornPieceIds: { number }, shownIds: { number }, looks: { number }, classId: number)
		if not player or player.Parent ~= Players then return end
		local pieces = {}
		for _, itemId in wornPieceIds do
			local item = PIECES[itemId]
			if item then table.insert(pieces, item) end
		end
		wornEquipment.SetFor(player, pieces)
		local isChange = drawnIds[player] ~= nil
		drawnIds[player] = shownIds
		drawnLooks[player] = looks
		drawnClasses[player] = classId
		for _, wearer in wearers do
			if wearer.Player ~= player then continue end
			refresh(wearer, isChange)
			refreshMarks(wearer, isChange)
		end
	end
)

return Ignis.Register(EquipmentWearController)
