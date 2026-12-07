--!nonstrict
-- The player's avatar on a screen's stage as a class draws it and in the looks it wears: the classes screen's stage (the
-- class on show) and the equipment page's (the class worn). Each dresses a copy taken bare (no worn pieces, no marks),
-- so a look, a piece or a class changed on one page shows on the other.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local equipmentPieces = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.equipmentPieces)
local lookPaint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.lookPaint)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local rideFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.rideFx)
local avatarTurntable = require(script.Parent.avatarTurntable)
local TData = require(ReplicatedStorage.Types.TData)

-- A look the avatar is drawn in, and the swatches it is painted (a colour slot each; empty for one that cannot be).
export type TWornLook = {
	Look: EquipmentCore.TLook,
	Picks: { number },
}

local classAvatar = {}

-- The folder `copy`'s worn pieces hang in, which a stage leaves out when it measures the body (avatarTurntable).
function classAvatar.WornFolder(copy: Model): Instance
	local folder = copy:FindFirstChild(avatarTurntable.WORN_FOLDER)
	if folder then return folder end
	local made = Instance.new("Folder")
	made.Name = avatarTurntable.WORN_FOLDER
	made.Parent = copy
	return made
end

-- `copy` (copyCharacter's of the body) bare for a stage: without the pieces and marks the body wears, which the stage
-- puts on itself.
function classAvatar.Bare(copy: Model): Model
	local worn = copy:FindFirstChild(avatarTurntable.WORN_FOLDER)
	if worn then worn:Destroy() end
	return copy
end

-- Whether `class`'s players carry themselves on a mount its SHOW / HIDE takes away (the Witch's broom, the Gargoyle's
-- wings): drawing it off takes a fresh copy, not only its marks off.
function classAvatar.IsMounted(class: TData.TClass): boolean
	return class.Ultimate.Kind == "MidnightRide" or (class.Passive ~= nil and class.Passive.Kind == "StoneHeart")
end

-- A copy of `base` (a bare avatar) as `class` draws it: grown to its BodySize, wearing its marks (in a folder of their
-- own, returned, which SHOW / HIDE takes off the copy and puts back), and gliding, flying or seated on a broom as its
-- players' bodies are. Those follow what the match keys them on (the Doom passive's client glides a Lich, the Stone
-- Heart's flies a Gargoyle on its wings, the Midnight Ride kind's seats a Witch, unless `isMountHidden`: drawn off, she
-- walks on foot and the Gargoyle walks without wings, and a class with no mount wears no marks), so a class gets them by
-- its abilities.
function classAvatar.Dress(base: Model, class: TData.TClass, isMountHidden: boolean): (Model, Folder?)
	local copy = base:Clone()
	local size = class.BodySize or 1
	if math.abs(copy:GetScale() - size) > 1e-3 then copy:ScaleTo(size) end

	local marks: Folder? = nil
	local pieces = {}
	if class.Marks and not isMountHidden then
		local folder = Instance.new("Folder")
		folder.Name = "Marks"
		folder.Parent = classAvatar.WornFolder(copy)
		for _, modelName in class.Marks do
			for _, accessory in equipmentPieces.CloneModel(modelName) do
				local piece = equipmentPieces.Attach(copy, accessory, folder)
				if piece then
					table.insert(pieces, piece)
				else
					accessory:Destroy()
				end
			end
		end
		marks = folder
	end

	local isGliding = class.Passive ~= nil and class.Passive.Kind == "Doom"
	local isFlying = class.Passive ~= nil and class.Passive.Kind == "StoneHeart" and not isMountHidden
	local isRiding = class.Ultimate.Kind == "MidnightRide" and not isMountHidden
	if not isGliding and not isFlying and not isRiding then return copy, marks end
	BodyPoseController.Adopt(copy)
	if isGliding then BodyPoseController.Glide(copy, true) end
	if isFlying then
		BodyPoseController.Glide(copy, true, true)
		EquipmentWearController.Stage(copy, pieces)
	end
	if isRiding then rideFx.Stage(copy, classAvatar.WornFolder(copy)) end

	return copy, marks
end

-- Puts `looks` on `copy` (a stage's dressed avatar) where they are worn, each painted in its swatches, the avatar's own
-- accessories under them hidden. Their paintings go with the copy.
function classAvatar.PutOn(copy: Model, looks: { TWornLook })
	local folder = classAvatar.WornFolder(copy)
	local covered = {}
	local paintings = {}
	for _, worn in looks do
		local look = worn.Look
		local handles = {}
		for _, accessory in equipmentPieces.CloneModel(look.ModelName) do
			local piece = equipmentPieces.Attach(copy, accessory, folder)
			if not piece then
				accessory:Destroy()
				continue
			end
			covered[piece.Attachment.Name] = true
			table.insert(handles, piece.Handle)
		end
		-- Live paints a model with no paint map as nil.
		local isPainted = #worn.Picks > 0 and #handles > 0
		local painting = if isPainted then lookPaint.Live(handles, look.ModelName, worn.Picks) else nil
		if painting then table.insert(paintings, painting) end
	end
	equipmentPieces.CoverAvatar(copy, covered)

	if #paintings == 0 then return end
	copy.Destroying:Once(function()
		for _, painting in paintings do
			painting:Destroy()
		end
	end)
end

-- Whether two lists of worn looks draw the same: the same looks in the same swatches.
function classAvatar.IsSame(a: { TWornLook }, b: { TWornLook }): boolean
	if #a ~= #b then return false end
	for index, worn in a do
		local other = b[index]
		if other.Look ~= worn.Look or #other.Picks ~= #worn.Picks then return false end
		for at, swatch in worn.Picks do
			if other.Picks[at] ~= swatch then return false end
		end
	end

	return true
end

return classAvatar
