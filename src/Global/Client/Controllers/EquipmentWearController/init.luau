-- What each player shows of their equipment (Equipment.Worn, EquipmentService: each slot's cosmetic, else the piece it
-- holds, unless it is drawn bare), drawn on every character by every client in both places: each piece's accessories
-- welded to the body by their attachments (equipmentPieces), in a folder of their own. Put on, a piece falls onto its
-- spot and knocks; taken off, it is flicked away. The avatar's own accessories a shown piece covers (a helm over the
-- hats and hair) are hidden while it is on. The pieces are children of the character, so first person hides them with
-- the body. A piece with moving parts (a tail, a jaw: Joints) moves them on every body near the camera.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local equipmentPieces = require(script.Parent.Parent.Utils.equipmentPieces)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local Joints = require(script.Joints)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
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
})

-- One piece of equipment on a body: its accessories, and its motion while it has one.
type TWorn = {
	Character: Model,
	-- The piece as it is drawn: its record in the look it is worn in (EquipmentCore.Look).
	Item: TData.TEquipment,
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
	-- By piece Id.
	Worn: { [number]: TWorn },
	-- The avatar's own handles hidden under a piece, and their transparency before.
	Kept: { [BasePart]: number },
	Connections: { RBXScriptConnection },
}

local EquipmentWearController = {}

-- The piece Ids drawn on each player as the server last sent them, and the look each is drawn in.
local drawnIds: { [Player]: { number } } = {}
local drawnLooks: { [Player]: { number } } = {}
local wearers: { [Model]: TWearer } = {}
-- Every piece in motion, the leaving ones too: the frame loop runs only while this has any.
local moving: { TWorn } = {}

-- The SurfaceAppearances of the pieces drawn on `character` whose trick is `trick` (TEquipment.Trick), for their glow
-- (EquipmentTricksController); empty when none is drawn (a slot drawn bare, or as a cosmetic of another piece).
function EquipmentWearController.SurfacesOf(character: Model, trick: TData.TEquipmentTrick): { SurfaceAppearance }
	local found = {}
	local wearer = wearers[character]
	if not wearer then return found end
	for _, worn in wearer.Worn do
		if worn.Item.Trick ~= trick then continue end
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
			if worn.Item.Trick ~= trick then continue end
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
		if worn.IsLeaving and worn.Character == wearer.Character then mark(worn) end
	end
	equipmentPieces.CoverAvatar(wearer.Character, attachments, wearer.Kept)
end

local function putOn(wearer: TWearer, item: TData.TEquipment, isMoved: boolean): TWorn
	local parts = {}
	for _, accessory in equipmentPieces.Clone(item) do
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
		wearer.Worn[itemId] = putOn(wearer, item, isMoved)
	end

	cover(wearer)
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

	stepJoints(dt, now)
end

EquipmentWearController.OnStart = function()
	RunService.PreRender:Connect(frame)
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
		Kept = {},
		Connections = {},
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
end :: TCharacterEvents.OnCharacterAdded

EquipmentWearController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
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
end :: TCharacterEvents.OnCharacterRemoving

EquipmentWearController.OnPlayerDisconnected = function(player: Player)
	drawnIds[player] = nil
	drawnLooks[player] = nil
	wornEquipment.Forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- The first word for a player is what they wore on joining, not a change: their character is often in before their
-- profile loads, so it goes straight on, silently.
ServerNetworkEquipment.Worn.On(
	function(player: Player, wornPieceIds: { number }, shownIds: { number }, looks: { number })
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
		for _, wearer in wearers do
			if wearer.Player == player then refresh(wearer, isChange) end
		end
	end
)

return Ignis.Register(EquipmentWearController)
