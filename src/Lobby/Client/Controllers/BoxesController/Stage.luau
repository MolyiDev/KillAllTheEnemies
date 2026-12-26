-- The player's own box while the screen is up: a small one before the big one, the plaza dimmed behind it for this
-- client alone, and the camera on it behind a cut to black. It opens as the screen's opening says (Types.TOpening).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Types = require(script.Parent.Types)
local cosmeticBox = require(script.Parent.Parent.Parent.Utils.cosmeticBox)
local boxShow = require(script.Parent.Parent.Parent.Utils.cosmeticBox.boxShow)
-- Through PlayerScripts, the copy that runs: who is hidden is one table.
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer

local Stage = {}

local Tune = table.freeze({
	-- Before the big one, in the corner's own space.
	PLACE = cosmeticBox.CORNER * CFrame.new(4.2, 0.22, -11.2),
	SIZE = 0.6,
	EYE = Vector3.new(-3.4, 5.4, -17),
	LOOK = Vector3.new(0, 2.15, 0),
	FOV = 37,
	-- The cut to the box and back (seconds).
	CUT_IN = 0.13,
	CUT_OUT = 0.4,
	-- Where what it is fed comes from: the counters, over its head (in the camera's space).
	FED_FROM = Vector3.new(-0.3, 4.2, -13),
	WHITE = "rbxassetid://98272963912401",
	HALO = "rbxassetid://83618042475596",
	RAYS = "rbxassetid://120044558423325",
	SHADE = Color3.fromRGB(12, 7, 26),
	CALM = Color3.fromRGB(120, 78, 235),
	-- Bodies between the camera and the dimmed plaza are not drawn (the place's own space).
	CLEAR_X = 9,
	CLEAR_NEAR = -16,
	CLEAR_FAR = 3.4,
	-- Its opening over, it is itself again after this long.
	AFTER = 3,
})
local VIEW = Tune.PLACE * CFrame.lookAt(Tune.EYE * Tune.SIZE, Tune.LOOK * Tune.SIZE)
local RENDER_STEP = "CosmeticBoxStage"

type TStage = {
	Folder: Folder,
	Box: boxShow.TBox,
	Halo: Decal,
	Rays: Decal,
	Fan: BasePart,
	Shade: Decal,
}

local stage: TStage? = nil
local cutGui: ScreenGui? = nil
local cutFrame: Frame? = nil
local saved: { Type: Enum.CameraType, Fov: number }? = nil
local isWanted, isTaken, isStepping = false, false, false
local black, spun, clock, steppedAt = 0, 0, 0, 0
local onTaken: (() -> ())? = nil
-- The opening on show and what the box plays of it, made once each; and its press, as SKIP makes another of the same
-- press.
local shown: Types.TOpening? = nil
local playing: boxShow.TOpening = boxShow.REST
local pressedAt = 0
local hidden: { [Model]: true } = {}
-- What is on show, asked each frame.
local current: () -> Types.TOpening? = function()
	return nil
end

local function sheet(folder: Instance, side: number, back: number, texture: string): (BasePart, Decal)
	local part = Instance.new("Part")
	part.Name = "Sheet"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(side, side, 0.05)
	part.CFrame = Tune.PLACE * CFrame.new(0, 2, back)
	part.Parent = folder
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Front
	decal.Texture = texture
	decal.Parent = part
	return part, decal
end

local function build(): TStage
	local folder = Instance.new("Folder")
	folder.Name = "CosmeticBoxStage"
	local _, shade = sheet(folder, 60, 3.2, Tune.WHITE)
	shade.Color3 = Tune.SHADE
	local _, halo = sheet(folder, 21, 3.1, Tune.HALO)
	local fan, rays = sheet(folder, 24, 3, Tune.RAYS)
	local ground, dark = sheet(folder, 60, 0, Tune.WHITE)
	ground.Size = Vector3.new(60, 0.02, 60)
	ground.CFrame = Tune.PLACE * CFrame.new(0, 0.05, 0)
	dark.Face = Enum.NormalId.Top
	dark.Color3 = Tune.SHADE
	dark.Transparency = 0.36
	local box = cosmeticBox.New(Tune.PLACE, Tune.SIZE, folder)
	-- The plaza's floor shines: at its whole strength the lamp is a second glow on it.
	box.LampShare = 0.35
	box.From = VIEW * (Tune.FED_FROM * Tune.SIZE)
	return {
		Folder = folder,
		Box = box,
		Halo = halo,
		Rays = rays,
		Fan = fan,
		Shade = shade,
	}
end

local function makeCut()
	if cutGui then return end
	local gui = Instance.new("ScreenGui")
	gui.Name = "CosmeticBoxCut"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	-- Under the screen (5): it comes in over the black.
	gui.DisplayOrder = 4
	gui.Enabled = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new()
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	cutGui, cutFrame = gui, frame
end

-- Whoever stands between the camera and the box is not drawn while they do, nor what they wear or ride. (Asked again
-- each frame, as hiddenBodies wants.)
local function clearBodies()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character.PrimaryPart else nil
		if not character or not root then continue end
		local at = Tune.PLACE:PointToObjectSpace(root.Position)
		if math.abs(at.X) < Tune.CLEAR_X and at.Z > Tune.CLEAR_NEAR and at.Z < Tune.CLEAR_FAR then
			hidden[character] = true
			hiddenBodies.Hide(character)
		elseif hidden[character] then
			hidden[character] = nil
			hiddenBodies.Show(character)
		end
	end
end

local function take()
	local camera = Workspace.CurrentCamera
	saved = { Type = camera.CameraType, Fov = camera.FieldOfView }
	camera.CameraType = Enum.CameraType.Scriptable
	isTaken = true
	local made = stage or build()
	stage = made
	made.Folder.Parent = Workspace
	if onTaken then onTaken() end
end

local function giveBack()
	isTaken = false
	for character in hidden do
		hiddenBodies.Show(character)
	end
	table.clear(hidden)
	if stage then stage.Folder.Parent = nil end
	local camera = Workspace.CurrentCamera
	if saved then
		camera.CameraType = if saved.Type == Enum.CameraType.Scriptable then Enum.CameraType.Custom else saved.Type
		camera.FieldOfView = saved.Fov
		saved = nil
	end
end

-- Has the box play `opening`: from its start if it is another press, on from where it is if SKIP only cut it short.
local function begin(made: TStage, opening: Types.TOpening)
	shown = opening
	local rarities = table.create(#opening.Draws)
	for index, draw in opening.Draws do
		rarities[index] = draw.Item.Rarity
	end
	playing = {
		Rarity = opening.Best.Item.Rarity,
		Rarities = rarities,
		Beats = opening.Beats,
		IsOwned = opening.IsBroken,
		DoneAt = opening.DoneAt,
	}
	if opening.PressedAt == pressedAt then return end

	pressedAt = opening.PressedAt
	made.Box.Done = {}
	local isFedSnacks = opening.Snacks > 0
	boxShow.Feed(
		made.Box,
		if isFedSnacks then cosmeticBox.Snack() else nil,
		if isFedSnacks then #opening.Draws else 0,
		made.Folder
	)
end

local function draw(made: TStage, dt: number)
	local box = made.Box
	local opening = current()
	if opening and opening ~= shown then begin(made, opening) end
	local t = if opening then UiClock.Now() - opening.PressedAt else -1
	local isPlaying = opening ~= nil and t >= 0 and t <= opening.DoneAt + Tune.AFTER
	local punch, shake, tone, glow =
		boxShow.Step(box, if isPlaying then t else -1, clock, dt, if isPlaying then playing else boxShow.REST)

	local lit = math.clamp(glow, 0, 1)
	local hue = Tune.CALM:Lerp(tone, math.min(1, lit * 2.5))
	local dark = box.Dark
	made.Halo.Color3, made.Rays.Color3 = hue, hue
	made.Halo.Transparency = 0.5 - 0.38 * lit + 0.45 * dark * (1 - lit)
	made.Rays.Transparency = 0.72 - 0.42 * lit + 0.28 * dark * (1 - lit)
	made.Shade.Transparency = 0.22 * (1 - dark)
	spun += dt * (0.16 + 0.9 * dark * lit)
	made.Fan.CFrame = Tune.PLACE * CFrame.new(0, 2, 3) * CFrame.Angles(0, 0, spun)

	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Tune.FOV - punch
	camera.CFrame = VIEW
		* CFrame.new(math.sin(clock * 61) * shake * Tune.SIZE, math.sin(clock * 47 + 2) * shake * Tune.SIZE, 0)
	camera.Focus = Tune.PLACE
end

local function step()
	local now = UiClock.Now()
	local dt = math.clamp(now - steppedAt, 0, UiClock.MAX_STEP)
	steppedAt = now
	clock += dt

	if isWanted ~= isTaken then
		black = math.min(black + dt / Tune.CUT_IN, 1)
		if black >= 1 then
			if isWanted then
				take()
			else
				giveBack()
			end
		end
	else
		black = math.max(black - dt / Tune.CUT_OUT, 0)
	end
	if cutFrame then cutFrame.BackgroundTransparency = 1 - Motion.Out(black) end
	if cutGui then cutGui.Enabled = black > 0 end

	if isTaken and stage then
		clearBodies()
		draw(stage, dt)
	elseif not isWanted and black <= 0 then
		isStepping = false
		RunService:UnbindFromRenderStep(RENDER_STEP)
	end
end

-- Takes the camera to the box behind a cut; `whenIn` as it is there. `opening` answers what is on show.
function Stage.Enter(opening: () -> Types.TOpening?, whenIn: () -> ())
	current = opening
	onTaken = whenIn
	isWanted = true
	makeCut()
	if isTaken then whenIn() end
	if isStepping then return end
	isStepping = true
	steppedAt = UiClock.Now()
	RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 2, frameLabel("CosmeticBox", step))
end

function Stage.Leave()
	isWanted = false
end

return table.freeze(Stage)
