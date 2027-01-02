--!nonstrict
-- The player's avatar on a screen's stage as a class draws it and in the looks it wears: the classes screen's stage (the
-- class on show) and the equipment pages' (the class worn). Each dresses a copy taken bare (no worn looks), so a look
-- or a class changed on one page shows on the other. How the copy moves is its Movement look's (Move), not the class's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local equipmentPieces = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.equipmentPieces)
local lookPaint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.lookPaint)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local rideFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.rideFx)
local toadRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.toadRide)
local dragonFlight = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonFlight)
local dragonRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonRide)
local wornFolder = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornFolder)
local avatarTurntable = require(script.Parent.avatarTurntable)
local dressingRoom = require(script.Parent.dressingRoom)
local TData = require(ReplicatedStorage.Types.TData)

-- How the dressing room looks at a copy by how it moves (dressingRoom.TView). Only what an avatar's own framing hides or
-- cuts has one; any other is seen as an avatar on foot is.
local VIEWS: { [string]: dressingRoom.TView } = table.freeze({
	-- Nine studs from its nose to its tail, its head higher than its rider's: head on, it was all that was seen. Turned the
	-- other way its head goes behind EQUIPMENT's slots.
	DragonRide = table.freeze({ Far = 1.45, Turn = 40, Aside = 1, Up = 40, Grab = Vector2.new(660, 580) }),
	-- Its wings are wider than the room between CLASSES' panels, head on.
	DragonFlight = table.freeze({ Far = 1.2, Turn = 25, Aside = -0.4, Up = 0, Grab = Vector2.new(480, 440) }),
	-- Its head stands before its rider's chest, the cart's front before their legs.
	GhostFox = table.freeze({ Far = 1.1, Turn = 35, Aside = 0.3, Up = 25, Grab = Vector2.new(440, 440) }),
	MineCart = table.freeze({ Far = 1.15, Turn = 30, Aside = 0, Up = 25, Grab = Vector2.new(440, 440) }),
})

-- What each copy moves as (Move).
local movements: { [Model]: TData.TMovement? } = setmetatable({}, { __mode = "k" }) :: any

local classAvatar = {}

-- The folder `copy`'s worn pieces hang in, beside it.
classAvatar.WornFolder = wornFolder

-- `copy` (copyCharacter's of the body) bare for a stage: without the looks the body wears, which the stage puts on
-- itself.
function classAvatar.Bare(copy: Model): Model
	local worn = copy:FindFirstChild(avatarTurntable.WORN_FOLDER)
	if worn then worn:Destroy() end
	return copy
end

-- A copy of `base` (a bare avatar) grown to `class`'s BodySize, posed by BodyPoseController so a movement can be set
-- on it (Move), with its worn folder (WornFolder) made at once: a copy waiting hidden watches it (dressingRoom.Wait).
function classAvatar.Dress(base: Model, class: TData.TClass): Model
	local copy = base:Clone()
	local size = class.BodySize or 1
	if math.abs(copy:GetScale() - size) > 1e-3 then copy:ScaleTo(size) end
	BodyPoseController.Adopt(copy)
	classAvatar.WornFolder(copy)

	return copy
end

-- Moves `copy` (a Dress) as `movement` does, as players' bodies do (BodyPoseController's glide, winged for Wing
-- Flight; rideFx's broom), nil for the plain walk. Changed on the same copy, a glide eases in or out and a broom goes
-- in a puff; the Stampede, the Toad Ride and the Dragon's two run on the spot a moment as they are put on, then stand.
function classAvatar.Move(copy: Model, movement: TData.TMovement?)
	movements[copy] = movement
	BodyPoseController.Glide(copy, movement == "Glide" or movement == "WingFlight", movement == "WingFlight")
	BodyPoseController.Stampede(copy, movement == "Stampede")
	if movement == "BroomRide" then
		rideFx.Stage(copy, classAvatar.WornFolder(copy))
	else
		rideFx.Unwear(copy)
	end
	if movement == "ToadRide" then
		toadRide.Stage(copy, classAvatar.WornFolder(copy))
	else
		toadRide.Unwear(copy)
	end
	if movement == "DragonRide" then
		dragonRide.Stage(copy, classAvatar.WornFolder(copy))
	else
		dragonRide.Unwear(copy)
	end
	if movement == "DragonFlight" then
		dragonFlight.Stage(copy)
	else
		dragonFlight.Unwear(copy)
	end
	animalBox.StageRide(copy, movement, classAvatar.WornFolder(copy), equipmentPieces.BodyScale(copy))
end

-- How high `copy`'s pose holds it over the floor at the lowest of its bob (studs: a glide, a broom), which every stage
-- frames alike (avatarTurntable's Hover), so a tab change never moves it.
function classAvatar.HoverOf(copy: Model): number
	return BodyPoseController.HoverOf(copy) + rideFx.HoverOf(copy) + dragonFlight.HoverOf(copy)
end

-- How the dressing room looks at `copy` (avatarTurntable's View), nil for as at an avatar on foot.
function classAvatar.ViewOf(copy: Model): dressingRoom.TView?
	local movement = movements[copy]
	return if movement then VIEWS[movement] else nil
end

-- Puts on `copy` (a Dress) everything `dress` draws, each look painted and moved as it says, the avatar's own
-- accessories under them hidden, its moving looks moved (EquipmentWearController.Stage), and moves it as its Movement
-- does (Move). Its paintings go with the copy. With `pictureScale` it is a still picture (an outfit's card): painted at
-- that scale (lookPaint.THUMB_SCALE), nothing moved.
function classAvatar.PutOn(copy: Model, dress: EquipmentCore.TDress, pictureScale: number?)
	local folder = classAvatar.WornFolder(copy)
	local scale = equipmentPieces.BodyScale(copy)
	local covered = {}
	local sitsOn = {}
	local paintings = {}
	local lift: number? = nil
	local looks = EquipmentCore.SeenOf(EquipmentCore.DressLooks(dress))
	for _, look in looks do
		lift = EquipmentCore.LiftOf(look) or lift
		-- The box's animals are hung on the body's joints (animalBox); one that is ridden is Move's.
		local animal = EquipmentCore.AnimalOf(look)
		if animal and look.Place ~= "Movement" then
			local wear = if pictureScale then animalBox.Hang else animalBox.Stage
			wear(copy, animal, folder, scale)
			if look.Place == "Head" and EquipmentCore.Covers(look) then covered.HatAttachment = true end
		end
		if look.ModelName == "" then continue end
		local adjust, size, spread =
			EquipmentCore.AdjustFrame(dress.Adjusts[look.Id] or EquipmentCore.RestAdjust(), scale)
		local handles = {}
		local pieces = {}
		for _, accessory in equipmentPieces.CloneModel(look.ModelName) do
			local piece = equipmentPieces.Attach(copy, accessory, folder, adjust, size, spread)
			if not piece then
				accessory:Destroy()
				continue
			end
			sitsOn[piece.Attachment.Name] = true
			if EquipmentCore.Covers(look) then covered[piece.Attachment.Name] = true end
			table.insert(handles, piece.Handle)
			table.insert(pieces, piece)
		end
		-- Live paints a model with no paint map as nil.
		local paints = dress.Paints[look.Id]
		if not pictureScale then
			EquipmentWearController.Stage(copy, look.Id, pieces, EquipmentCore.GlowOf(look, paints))
		end
		local isPainted = paints ~= nil and not ColorsCore.IsAllOwn(paints) and #handles > 0
		if isPainted and pictureScale then
			lookPaint.Paint(handles, look.ModelName, paints :: any, pictureScale)
			continue
		end
		local painting = if isPainted then lookPaint.Live(handles, look.ModelName, paints :: any) else nil
		if painting then table.insert(paintings, painting) end
	end
	equipmentPieces.CoverAvatar(copy, covered, sitsOn, nil, lift)
	if not pictureScale then classAvatar.Move(copy, EquipmentCore.MovementOf(looks)) end

	if #paintings == 0 then return end
	copy.Destroying:Once(function()
		for _, painting in paintings do
			painting:Destroy()
		end
	end)
end

-- The aura `dress` draws and its paint, nil for none: what a dressing room's copy wears (avatarTurntable's Aura).
function classAvatar.AuraOf(dress: EquipmentCore.TDress?): (TData.TAuraKind?, { ColorsCore.TPaint }?)
	local look = if dress then EquipmentCore.LookById[dress.Slots.Aura or 0] else nil
	local cosmetic = if look then look.Cosmetic else nil
	if not dress or not look or not cosmetic or not cosmetic.Aura then return nil, nil end
	return cosmetic.Aura, dress.Paints[look.Id]
end

-- Whether two dresses draw the same: the same looks in the same slots, painted and moved the same.
function classAvatar.IsSame(a: EquipmentCore.TDress?, b: EquipmentCore.TDress?): boolean
	if a == nil or b == nil then return a == b end
	local packedA, packedB = {}, {}
	EquipmentCore.PackDress(a, packedA)
	EquipmentCore.PackDress(b, packedB)
	if #packedA ~= #packedB then return false end
	for index, byte in packedA do
		if packedB[index] ~= byte then return false end
	end

	return true
end

return classAvatar
