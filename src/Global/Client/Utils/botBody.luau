-- The body of a party's bot (BotsCore) on this client, the same in the lobby's pod and in the match: a friend's own avatar,
-- fetched, or one of ours (a recruit, or one of the four) in Bravo's kit with a face of their own (bravoFace), in the marks of its class. Unposed and empty
-- handed: whoever shows it moves it (a pod's clip, Play; BotsController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local equipmentPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.equipmentPieces)
local wornFolder = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornFolder)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local fitBody = require(ReplicatedStorage.GlobalShared.Utils.Functions.fitBody)

-- What a recruit wears of Bravo's; the helmet only while their class has nothing for the head.
local KIT = table.freeze({ "BravoVest", "BravoBoots", "BravoPack" })
local HELMET = "BravoHelmet"

-- What a body plays (Play): its tracks by their clip, and the one it is on. Whoever shows it keeps it.
export type TClips = { Tracks: { [string]: AnimationTrack }, Clip: string? }

local botBody = {}

-- A friend's avatar as last fetched, by user id: the same bot is shown again and again (added, sent away, played again).
local descriptions: { [number]: HumanoidDescription } = {}

local function descriptionOf(userId: number): HumanoidDescription
	local known = descriptions[userId]
	if known then return known end
	local isRead, read = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId)
	if not isRead then
		warn(`[botBody] no avatar for {userId}: {read}`)
		return Instance.new("HumanoidDescription")
	end
	fitBody(read)
	descriptions[userId] = read
	return read
end

local function build(description: HumanoidDescription): (boolean, any)
	return pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, description, Enum.HumanoidRigType.R6)
end

-- The body of a friend (`userId`) or of recruit `recruit`, bare of its class's marks and out of the world. Yields; nil when
-- no body can be made now.
function botBody.LoadAsync(userId: number, recruit: number): Model?
	local own = BotsCore.OURS[recruit]
	local isMade, model = build(if own then Instance.new("HumanoidDescription") else descriptionOf(userId))
	-- A bot with no body still walks and shoots: a bare one is better than none.
	if not isMade or not model then
		warn(`[botBody] {if own then own.Name else userId} gets a bare body: {model}`)
		isMade, model = build(Instance.new("HumanoidDescription"))
	end
	if not isMade or not model then
		warn(`[botBody] no body for {if own then own.Name else userId}: {model}`)
		return nil
	end
	model.Name = "Bot"
	local colors = model:FindFirstChildOfClass("BodyColors")
	if own and colors then
		colors.HeadColor3 = own.Skin
		colors.TorsoColor3, colors.LeftArmColor3, colors.RightArmColor3 = own.Suit, own.Suit, own.Suit
		colors.LeftLegColor3, colors.RightLegColor3 = own.Suit, own.Suit
	end
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then item:Destroy() end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model.PrimaryPart = root
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = part == root end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	return model
end

-- Plays the clip `name` (podClips) on `model` over `fade`, from `from` seconds into it; the one it is on is left be.
function botBody.Play(clips: TClips, model: Model, name: string, fade: number, from: number?)
	if clips.Clip == name then return end
	local clip = podClips.CLIPS[name]
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if not animator then return end
	local track = clips.Tracks[name]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = clip.Id
		track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = clip.IsLooped
		clips.Tracks[name] = track
	end
	local was = if clips.Clip then clips.Tracks[clips.Clip] else nil
	track:Play(if was then fade else 0)
	if from and from > 0 then track.TimePosition = math.min(from, clip.Seconds - 0.05) end
	if was then was:Stop(fade) end
	clips.Clip = name
end

-- Nothing of `model` is run into, shot at or looked for: again after anything is put on it, and once it is in the world (the
-- Humanoid turns its Torso's collision on as it enters).
function botBody.Quiet(model: Model | Folder)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Massless = true
	end
end

-- Puts on `model`, in the world, what class `classId` marks its players with and, for recruit `recruit`, Bravo's kit and
-- their face.
function botBody.Dress(model: Model, recruit: number, classId: number)
	local folder = wornFolder(model)
	local class = DataCore.Classes.ById[classId]
	local covered: { [string]: boolean }, sitsOn: { [string]: boolean } = {}, {}
	local hasHat = false

	local function wear(modelName: string, isCovering: boolean): { equipmentPieces.TPiece }
		local pieces = {}
		for _, accessory in equipmentPieces.CloneModel(modelName) do
			local piece = equipmentPieces.Attach(model, accessory, folder)
			if not piece then
				accessory:Destroy()
				continue
			end
			sitsOn[piece.Attachment.Name] = true
			if isCovering then covered[piece.Attachment.Name] = true end
			table.insert(pieces, piece)
		end
		return pieces
	end

	for _, look in if class then EquipmentCore.ClassLooks(class) else {} do
		if look.ModelName == "" or look.Place == "Movement" or look.Place == "Aura" then continue end
		if look.Place == "Head" then hasHat = true end
		EquipmentWearController.Stage(model, look.Id, wear(look.ModelName, EquipmentCore.Covers(look)))
	end
	if recruit > 0 then
		for _, name in KIT do
			wear(name, true)
		end
		if not hasHat then wear(HELMET, true) end
	end
	equipmentPieces.CoverAvatar(model, covered, sitsOn)
	botBody.Quiet(model)
	botBody.Quiet(folder)
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = false end
	end

	local own = BotsCore.OURS[recruit]
	local head = model:FindFirstChild("Head")
	if own and head and head:IsA("BasePart") then
		bravoFace.Wear(own.Face, head)
		bravoFace.SetStill(own.Face, false)
	end
end

return botBody
