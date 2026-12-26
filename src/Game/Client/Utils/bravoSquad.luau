-- Squad Bravo's four troopers (PlanTutorial.md: REYES, KANE, MIRA, DOC), as the tutorial draws them on this client: a
-- blocky R6 body each in the squad's kit (Models.Equipment's Bravo Helmet, Vest, Boots and Pack, worn as any piece is)
-- with a gun of their own built as a character's is (buildGunTool: the SCAR, the Machine Gun, the Sniper, the Pump
-- Shotgun) and held by BodyPoseController's own hold, aimed ahead of where the body faces. The intro's dig stands them
-- on guard and has them fire into the dead (Fire); the crystal field stands them inside their crystals. Each wears
-- their own face under the helmet (bravoFace: the one their radio portrait shows), alive while its scene steps it.
-- Warm builds the bodies ahead (an avatar is fetched for them), New hands out a copy; nothing of them collides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local bravoFace = require(script.Parent.bravoFace)
local equipmentPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.equipmentPieces)
local gunFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gunFx)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)

local bravoSquad = {}

-- Who they are, in the field's order (TutorialCore.BRAVO), each gun and skin; the suit under the kit.
local SQUAD = table.freeze({
	{ Name = "REYES", Gun = EWeaponsIds.Scar, Skin = Color3.fromRGB(204, 142, 105) },
	{ Name = "KANE", Gun = EWeaponsIds.M249, Skin = Color3.fromRGB(141, 92, 66) },
	{ Name = "MIRA", Gun = EWeaponsIds.Dragunov, Skin = Color3.fromRGB(245, 208, 176) },
	{ Name = "DOC", Gun = EWeaponsIds.Spas12, Skin = Color3.fromRGB(234, 184, 146) },
})
-- Each one's face as the crystal took them (bravoFace's moods): their own fear (Bravo.md), held still for as long as
-- they are shut in it.
bravoSquad.SHUT_MOODS = table.freeze({ "Shout", "Determined", "Scared", "Worried" })
local SUIT = Color3.fromRGB(44, 52, 86)
local KIT = table.freeze({ "BravoHelmet", "BravoVest", "BravoBoots", "BravoPack" })
-- A shot's voices kept a gun (a stream of world cues plays on kept voices).
local VOICES = 3
-- The kit and guns, their images here, count as painted this long after they were put by the camera.
local PAINT_SECONDS = 0.6

export type TTrooper = {
	Index: number,
	Model: Model,
	Root: BasePart,
	Gun: Tool?,
	Muzzle: Attachment?,
	Data: any,
	Kit: string,
	-- The game clock or scene clock its next shot may go at (Fire's caller keeps it).
	NextShot: number,
}

local templates: { Model } = {}
local isWarming = false
-- When the kit and the guns were put by the camera to be painted; long ago when no body could be made.
local drawnAt = math.huge
local pools: { [string]: { SoundsCore.TSoundPool } } = {}

local function quiet(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Massless = true
			part.CastShadow = true
		end
	end
end

-- Trooper `index` dressed from the blank body `blank`: their skin and suit, the kit, the gun in the right hand.
local function dress(blank: Model, index: number): Model?
	local spec = SQUAD[index]
	local model = blank:Clone()
	model.Name = `Bravo{spec.Name}`
	local colors = model:FindFirstChildOfClass("BodyColors")
	if colors then
		colors.HeadColor3 = spec.Skin
		colors.TorsoColor3, colors.LeftArmColor3, colors.RightArmColor3 = SUIT, SUIT, SUIT
		colors.LeftLegColor3, colors.RightLegColor3 = SUIT, SUIT
	end
	for _, name in KIT do
		for _, accessory in equipmentPieces.CloneModel(name) do
			equipmentPieces.Attach(model, accessory, model)
		end
	end
	local buildGunTool = require(ReplicatedStorage:WaitForChild("buildGunTool")) :: any
	local data = DataCore.Weapons.ById[spec.Gun]
	local tool = if data then buildGunTool(data) else nil
	local hand = model:FindFirstChild("Right Arm")
	local handle = if tool then tool:FindFirstChild("Handle") else nil
	if tool and hand and hand:IsA("BasePart") and handle and handle:IsA("BasePart") then
		for _, child in tool:GetDescendants() do
			if child:IsA("LuaSourceContainer") or child:IsA("Sound") then child:Destroy() end
		end
		-- The hold moves the gun by this weld's C0 (Aim.Hold), named as the Humanoid's own so it is found.
		local grip = Instance.new("Weld")
		grip.Name = "RightGrip"
		grip.Part0 = hand
		grip.Part1 = handle
		grip.C0 = CFrame.new(0, -hand.Size.Y / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
		grip.C1 = tool.Grip
		grip.Parent = hand
		tool.Parent = model
	end
	quiet(model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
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

-- The four bodies built ahead, once (the avatar fetch yields): New hands out nothing until they are.
function bravoSquad.Warm()
	if isWarming then return end
	isWarming = true
	task.spawn(function()
		local isMade, blank = pcall(
			Players.CreateHumanoidModelFromDescriptionAsync,
			Players,
			Instance.new("HumanoidDescription"),
			Enum.HumanoidRigType.R6
		)
		if not isMade or not blank then
			warn(`[bravoSquad] no body for squad Bravo: {blank}`)
			drawnAt = -math.huge
			return
		end
		for index in SQUAD do
			templates[index] = dress(blank, index) :: Model
		end
		blank:Destroy()

		-- Their paint is SurfaceAppearances, which come in only as they are first drawn, and nothing says when they have:
		-- the dig opened on bare bodies (a player's report, 2026-12-25). So their images are fetched as pictures, which
		-- can be waited for, then all of it is drawn once. The four wear one kit.
		local drawn: { Instance } = {}
		local pictures: { string } = {}
		for index, template in templates do
			for _, item in template:GetChildren() do
				if not item:IsA("Tool") and (index > 1 or not item:IsA("Accessory")) then continue end
				table.insert(drawn, item)
				for _, paint in item:GetDescendants() do
					-- Not ColorMap: a game's script may not read that one.
					local picture = if paint:IsA("SurfaceAppearance") then paint.ColorMapContent.Uri else nil
					if picture and not table.find(pictures, picture) then table.insert(pictures, picture) end
				end
			end
		end
		warmAssets.Set("BravoSquad", drawn, {}, pictures, function()
			drawnAt = os.clock()
		end)
	end)
end

function bravoSquad.IsReady(): boolean
	return #templates == #SQUAD
end

-- Whether New's bodies come out painted from their first frame (or never will: no body could be made).
function bravoSquad.IsDrawn(): boolean
	return os.clock() - drawnAt >= PAINT_SECONDS
end

-- Trooper `index` (1 Reyes to 4 Doc) stood at `frame` under `parent`, posed by the game's own hold (aiming ahead of
-- where it faces) unless `isStill`; nil until Warm is done.
function bravoSquad.New(index: number, parent: Instance, frame: CFrame, isStill: boolean?): TTrooper?
	local template = templates[index]
	if not template then return nil end
	local model = template:Clone()
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.CFrame = frame
	-- Their own face, never the blank body's smile (it read as a joke on them).
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then bravoFace.Wear(index, head) end
	model.Parent = parent
	-- Only once parented: the Humanoid turns its Torso's collision on as it enters the Workspace.
	quiet(model)
	local gun = model:FindFirstChildOfClass("Tool")
	local handle = if gun then gun:FindFirstChild("Handle") else nil
	local muzzle = if handle then handle:FindFirstChild("Muzzle") else nil
	local data = DataCore.Weapons.ById[SQUAD[index].Gun]
	if not isStill then
		BodyPoseController.Adopt(model)
		BodyPoseController.Ahead(model, true)
	end
	return {
		Index = index,
		Model = model,
		Root = root,
		Gun = gun,
		Muzzle = if muzzle and muzzle:IsA("Attachment") then muzzle else nil,
		Data = data,
		Kit = gunFx.KitFor(data),
		NextShot = 0,
	}
end

-- Stands `trooper` at `frame`.
function bravoSquad.Place(trooper: TTrooper, frame: CFrame)
	trooper.Root.CFrame = frame
end

-- `trooper`'s gun out of their hand: its handle held at `handle` in the root's space (caught in the crystal beside
-- them, moving with the body as it is placed), or taken away with nil.
function bravoSquad.Loose(trooper: TTrooper, handle: CFrame?)
	local gun = trooper.Gun
	if not gun then return end
	local part = gun:FindFirstChild("Handle")
	local hand = trooper.Model:FindFirstChild("Right Arm")
	local grip = if hand then hand:FindFirstChild("RightGrip") else nil
	if not handle or not part or not part:IsA("BasePart") then
		gun:Destroy()
		trooper.Gun, trooper.Muzzle = nil, nil
		return
	end
	if grip then grip:Destroy() end
	local weld = Instance.new("Weld")
	weld.Name = "Caught"
	weld.Part0 = trooper.Root
	weld.Part1 = part
	weld.C0 = handle
	weld.Parent = trooper.Root
end

-- How long between two of `trooper`'s shots (its gun's own rate).
function bravoSquad.Every(trooper: TTrooper): number
	local data = trooper.Data
	return if data then math.max(data.FireInterval, 0.09) else 0.15
end

-- One shot of `trooper`'s gun at `at`: its bullet (every pellet), its flash and kick, its sound. `isBody`: it lands on
-- a body (a burst, not a wall's sparks).
function bravoSquad.Fire(trooper: TTrooper, at: Vector3, isBody: boolean, random: Random)
	local muzzle = trooper.Muzzle
	local data = trooper.Data
	if not muzzle or not data then return end
	local from = muzzle.WorldPosition
	local pellets = data.Pellets or 1
	for pellet = 1, pellets do
		local spread = if pellets > 1
			then Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.6, 0.6), random:NextNumber(-1, 1)) * 1.4
			else Vector3.zero
		gunFx.Shot(trooper.Kit, from, at + spread, nil, isBody and pellet == 1, false)
	end
	gunFx.Muzzle(trooper.Kit, muzzle, false, data.HasCasing)
	BodyPoseController.Kick(trooper.Model, 1)
	local node = data.Sound
	if not node then return end
	local voices = pools[node]
	if not voices then
		voices = SoundsCore.CreateVariantPools("Guns", node, VOICES, ESoundGroups.Crowd)
		pools[node] = voices
	end
	SoundsCore.PlayPooledRandom(voices, from)
end

return bravoSquad
