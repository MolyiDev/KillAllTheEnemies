-- The console's `photo`: the squad's old photo with this player in it, captured by Roblox and shown with SHARE and
-- SAVE, to see what they open on this device. What Roblox answers is written on it. A staff tool, on this client alone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local HeldPictures = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HeldPictures)
local SquadPrint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local photoShare = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.photoShare)
local squadFigure = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.squadFigure)

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source

local Tune = table.freeze({
	-- The lens, over the lobby and out of its sight, and how much of its height the print takes.
	LENS = CFrame.new(0, 1500, 0),
	FOV = 40,
	SHARE = 0.86,
	WALL = Color3.fromRGB(38, 32, 66),
	-- The longest the print's picture and the capture are waited for (seconds).
	PICTURE_SECONDS = 8,
	SHOT_SECONDS = 15,
	-- Frames the print is drawn before it is captured.
	FRAMES = 4,
})

local photoTest = {}

local isOn = false

-- The print, this player in it, before a dark wall.
local function newStage(): (Folder, SquadPrint.TCard)
	local distance = SquadPrint.SIZE.Y / Tune.SHARE / 2 / math.tan(math.rad(Tune.FOV / 2))
	local folder = Instance.new("Folder")
	folder.Name = "PhotoTest"
	local wall = Instance.new("Part")
	wall.Anchored, wall.CanCollide, wall.CanQuery, wall.CanTouch = true, false, false, false
	wall.Material, wall.Color = Enum.Material.SmoothPlastic, Tune.WALL
	wall.Size, wall.CFrame = Vector3.new(20, 20, 0.2), Tune.LENS * CFrame.new(0, 0, -distance - 0.5)
	wall.Parent = folder

	local card = SquadPrint.New()
	card.Part.CFrame = Tune.LENS * CFrame.new(0, 0, -distance) * CFrame.Angles(0, math.pi, 0)
	local character = LocalPlayer.Character
	local figure = if character then squadFigure.Of(character) else nil
	if figure then SquadPrint.Figure(card, figure, squadFigure.LENS, squadFigure.FOV) end
	SquadPrint.Show(card, folder)
	folder.Parent = Workspace

	return folder, card
end

local function waitForPictureAsync(card: SquadPrint.TCard): boolean
	local waitUntil = os.clock() + Tune.PICTURE_SECONDS
	while not HeldPictures.IsReady(card.Ahead) and os.clock() < waitUntil do
		task.wait()
	end
	for _ = 1, Tune.FRAMES do
		task.wait()
	end

	return HeldPictures.IsReady(card.Ahead)
end

-- The shot, or nil, and what Roblox answered.
local function takeAsync(): (photoShare.TShot?, string)
	local startedAt = os.clock()
	local shot, answer = nil, nil
	photoShare.Take(function(taken: photoShare.TShot?, why: string)
		shot, answer = taken, `{why} in {math.round((os.clock() - startedAt) * 1000)} ms`
	end)
	while not answer and os.clock() - startedAt < Tune.SHOT_SECONDS do
		task.wait()
	end

	return shot, answer or `no answer in {Tune.SHOT_SECONDS} s`
end

local function button(text: string, x: number, activated: () -> ()): TextButton
	return create("TextButton")({
		Position = UDim2.fromScale(x, 0.8),
		Size = UDim2.fromScale(0.2, 0.14),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoLocalize = false,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		Text = text,
		Activated = activated,
		create("UITextSizeConstraint")({ MaxTextSize = 36 }),
	}) :: TextButton
end

-- `shot`, the buttons and `first` with every answer after it, until CLOSE.
local function show(shot: photoShare.TShot?, first: { string }, onClose: () -> ())
	local lines = source(first)
	local function say(text: string)
		local added = table.clone(lines())
		table.insert(added, text)
		lines(added)
		print(`[photo] {text}`)
	end
	local function press(name: string, ask: (onAnswer: (hasAccepted: boolean) -> ()) -> (boolean, string?))
		if not shot then
			say(`{name}: there is no picture`)
			return
		end
		local isAsked, err = ask(function(hasAccepted: boolean)
			say(`{name}: {if hasAccepted then "accepted" else "turned down"}`)
		end)
		say(`{name}: {if isAsked then "asked" else err}`)
	end

	local gui: ScreenGui
	local unmount: () -> ()
	unmount = vide.mount(function()
		gui = create("ScreenGui")({
			Name = "PhotoTest",
			ResetOnSpawn = false,
			DisplayOrder = 200,
			ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
			create("Frame")({
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.fromRGB(20, 18, 34),
				Active = true,
				create("TextLabel")({
					Position = UDim2.fromScale(0.02, 0.12),
					Size = UDim2.fromScale(0.34, 0.64),
					BackgroundTransparency = 1,
					AutoLocalize = false,
					Font = Enum.Font.GothamBold,
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextYAlignment = Enum.TextYAlignment.Top,
					Text = function()
						return table.concat(lines(), "\n")
					end,
					create("UITextSizeConstraint")({ MaxTextSize = 24 }),
				}),
				if shot
					then create("ImageLabel")({
						Position = UDim2.fromScale(0.38, 0.12),
						Size = UDim2.fromScale(0.6, 0.64),
						BackgroundTransparency = 1,
						ScaleType = Enum.ScaleType.Fit,
						ImageContent = photoShare.ContentOf(shot),
					})
					else nil,
				button("SHARE", 0.02, function()
					press("SHARE", function(onAnswer: (hasAccepted: boolean) -> ())
						return photoShare.Share(shot, "SquadPhoto", onAnswer)
					end)
				end),
				button("SAVE", 0.24, function()
					press("SAVE", function(onAnswer: (hasAccepted: boolean) -> ())
						return photoShare.Save(shot, onAnswer)
					end)
				end),
				button("CLOSE", 0.78, function()
					-- Not inside the press of a button that goes with it.
					task.defer(function()
						unmount()
						gui:Destroy()
						onClose()
					end)
				end),
			}),
		}) :: ScreenGui

		return gui
	end, LocalPlayer.PlayerGui)
end

-- Yields until the capture is in and shown.
function photoTest.RunAsync()
	if isOn then return end
	isOn = true

	local mayShare = photoShare.MayShareAsync()
	local folder, card = newStage()
	CameraController.Script(function(): (CFrame, number)
		return Tune.LENS, Tune.FOV
	end)
	local isPictureIn = waitForPictureAsync(card)
	local shot, answer = takeAsync()
	CameraController.Script(nil)
	SquadPrint.Destroy(card)
	folder:Destroy()

	local lines = {
		`touch {UserInputService.TouchEnabled}, may share: {mayShare}`,
		`the print's picture is {if isPictureIn then "in" else "missing"}`,
		`capture: {answer}`,
	}
	print(`[photo] {table.concat(lines, "; ")}`)
	show(shot, lines, function()
		isOn = false
	end)
end

return photoTest
