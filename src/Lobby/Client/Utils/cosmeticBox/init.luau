-- The Monster Box in the lobby: its body off ReplicatedStorage.Models.CosmeticBox wearing the Animal Box's white cat
-- ears, and where it stands: the plaza's empty corner between SHOP and SHOOTING RANGE. boxShow moves it, on boxTimes'
-- beats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local boxShow = require(script.boxShow)
local pivots = require(script.pivots)
local toldEars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.animalBox.Told.CatEars_Snow)

local CORNER = Vector3.new(-47.27, 0.9, 7.48)
local PLAZA = Vector3.new(-68, 0.9, -13)
local EARS = "CatEars_Snow"
-- The pickup's Gem, as much smaller as it is thrown at the box.
local GEM_SHARE = 0.8

local cosmeticBox = {}

-- The corner's floor, looking at the plaza.
cosmeticBox.CORNER = CFrame.lookAt(CORNER, PLAZA)

-- Whether the place holds its models (one built before they were put in has none).
function cosmeticBox.IsHere(): boolean
	local models = ReplicatedStorage:FindFirstChild("Models")
	return models ~= nil and models:FindFirstChild("CosmeticBox") ~= nil
end

-- One standing on `at`, `size` times the size it is made at, everything of it in `folder`.
function cosmeticBox.New(at: CFrame, size: number, folder: Instance): boxShow.TBox
	local models = ReplicatedStorage:WaitForChild("Models")
	local gem = models:WaitForChild("Gem")
	local thrown = (if gem:IsA("BasePart") then gem else gem:FindFirstChildWhichIsA("BasePart", true) :: BasePart):Clone()
	thrown.Size *= GEM_SHARE
	thrown.Anchored = true
	thrown.CanCollide, thrown.CanQuery, thrown.CanTouch = false, false, false
	local source = models.CosmeticBox:WaitForChild("MonsterBox")
	local box = boxShow.New(source:Clone(), pivots, at, thrown, folder, size)
	thrown:Destroy()

	local animals = models:FindFirstChild("AnimalBox")
	local ears = if animals then animals:FindFirstChild(EARS) else nil
	if ears then boxShow.Wear(box, ears:Clone(), toldEars.Joints, folder) end

	return box
end

-- The snack's Model, its Meat and its Bone apart (boxShow.Feed).
function cosmeticBox.Snack(): Model
	return ReplicatedStorage.Models.CosmeticBox.Snack
end

return table.freeze(cosmeticBox)
