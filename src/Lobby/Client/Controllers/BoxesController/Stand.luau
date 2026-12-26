-- The big Monster Box on its stand in the plaza's corner, on this client alone: it breathes, looks about and answers a
-- prompt. Moved only while it is on the screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local cosmeticBox = require(script.Parent.Parent.Parent.Utils.cosmeticBox)
local boxShow = require(script.Parent.Parent.Parent.Utils.cosmeticBox.boxShow)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local Stand = {}

Stand.PROMPT = "CosmeticBoxPrompt"
Stand.PICTURE = EIcons.BoxSnack

local Tune = table.freeze({
	SIZE = 1.25,
	-- Its feet over the plaza's floor, on the stand.
	HIGH = 1.12,
	-- FREE REWARDS' own stand, taken in violet: where it is, and its parts' names.
	STAND = Vector3.new(-88.73, 1.6, 7.48),
	STAND_REACH = 2,
	STAND_LIT = "Cyil",
	STAND_PART = "Cylinder",
	VIOLET = Color3.fromRGB(150, 70, 255),
	SEEN = 130,
	CLOSE = 45,
	NEAR_STEP = 1 / 45,
	FAR_STEP = 1 / 12,
	LONGEST = 0.1,
	-- Its sizes swell with its breath: written this coarsely (studs).
	SLACK = 0.03,
	LOOK_EVERY = 0.5,
	PROMPT_DISTANCE = 13,
})
local box: boxShow.TBox? = nil
local prompt: ProximityPrompt? = nil
local isDimmed = false
local standFolder: Folder? = nil
local hasStand = false
local nextStandLook = 0
-- Seconds since it was last moved.
local owed = 0
local MIDDLE = (cosmeticBox.CORNER * CFrame.new(0, 4, 0)).Position

-- Whether it was there to copy: the plaza may still be on its way as the player comes in.
local function copyStand(folder: Instance): boolean
	local copied = 0
	for _, part in Workspace:GetPartBoundsInRadius(Tune.STAND, Tune.STAND_REACH) do
		if part.Name ~= Tune.STAND_PART and part.Name ~= Tune.STAND_LIT then continue end
		if (part.Position - Tune.STAND).Magnitude > Tune.STAND_REACH then continue end
		local copy = part:Clone()
		-- Its looks alone: FREE REWARDS' own prompt stands in it.
		for _, child in copy:GetChildren() do
			if not child:IsA("SurfaceAppearance") and not child:IsA("FaceInstance") then child:Destroy() end
		end
		local corner = cosmeticBox.CORNER.Position
		copy.CFrame = part.CFrame.Rotation + Vector3.new(corner.X, part.Position.Y, corner.Z)
		if part.Name == Tune.STAND_LIT then copy.Color = Tune.VIOLET end
		copy.Parent = folder
		copied += 1
	end

	return copied > 0
end

-- Stands it there, `name` on its prompt; `ask` as that is pressed.
function Stand.Build(name: string, ask: () -> ())
	if box then return end
	local folder = Instance.new("Folder")
	folder.Name = "CosmeticBoxStand"
	standFolder = folder
	local made = cosmeticBox.New(cosmeticBox.CORNER * CFrame.new(0, Tune.HIGH, 0), Tune.SIZE, folder)
	-- It is never fed: its Gems are not kept.
	for _, one in made.Gems do
		one.Part:Destroy()
	end
	made.Gems = {}
	made.Slack = Tune.SLACK
	box = made

	local holder = Instance.new("Part")
	holder.Name = "Prompt"
	holder.Anchored = true
	holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = cosmeticBox.CORNER * CFrame.new(0, 4.6, -3.2)
	holder.Parent = folder
	local asker = Instance.new("ProximityPrompt")
	asker.Name = Stand.PROMPT
	asker.Style = Enum.ProximityPromptStyle.Custom
	asker.ActionText = "Open"
	asker.ObjectText = name
	asker.HoldDuration = 0
	asker.RequiresLineOfSight = false
	asker.MaxActivationDistance = Tune.PROMPT_DISTANCE
	asker.KeyboardKeyCode = Enum.KeyCode.F
	asker.Triggered:Connect(ask)
	asker.Parent = holder
	prompt = asker
	folder.Parent = Workspace
end

-- While the box's own screen is up, dimmed behind the player's: no prompt over it, and it moves as if far off.
function Stand.SetBehind(isBehind: boolean)
	isDimmed = isBehind
	if prompt then prompt.Enabled = not isBehind end
end

function Stand.Step(clock: number, dt: number)
	if not box then return end
	if not hasStand and standFolder and clock >= nextStandLook then
		nextStandLook = clock + Tune.LOOK_EVERY
		hasStand = copyStand(standFolder)
	end

	-- It breathes for whoever can see it: every frame up close, a few times a second far off, never behind the camera.
	owed += dt
	local at, isOnScreen = Workspace.CurrentCamera:WorldToViewportPoint(MIDDLE)
	local far = at.Z
	if far < 0 or far > Tune.SEEN * GraphicsQualityController.Scale() then return end
	local isClose = far <= Tune.CLOSE
	-- (Up close it reaches into the screen with its middle outside.)
	if not isOnScreen and not isClose then return end
	if owed < (if isClose and not isDimmed then Tune.NEAR_STEP else Tune.FAR_STEP) then return end
	boxShow.Step(box, -1, clock, math.min(owed, Tune.LONGEST), boxShow.REST)
	owed = 0
end

return table.freeze(Stand)
