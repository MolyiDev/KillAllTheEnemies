-- The squad's photo captured to be shared (Utils/photoShare), as large as the screen, in either of its looks
-- (SquadPrint.Spread): drawn on a sheet that fills the lens, far over the place, where only the camera goes. A flash
-- hides the trip and uncovers the same picture drawn on the screen, which stands until the capture is in: a phone takes
-- near two seconds (the A13, 2026-12-28). Whoever has the camera takes it there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local HeldPictures = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HeldPictures)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local SquadPrint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local photoShare = require(script.Parent.photoShare)

local create = vide.create
local source = vide.source

local Tune = table.freeze({
	LENS = CFrame.new(0, 1500, 0),
	FOV = 40,
	-- How far the sheet hangs from the lens (studs), and how much larger than its view it is, so no edge shows.
	AWAY = 4,
	OVER = 1.004,
	-- The most px the sheet is drawn at along its longer side (a 4K screen's is drawn at two thirds).
	MOST_PIXELS = 2560,
	-- The flash: a warm white, whole this soon and gone from the picture this long after; and how long the picture takes
	-- to go once the capture is in.
	FLASH = Color3.fromRGB(255, 250, 240),
	STRIKE = 0.08,
	FADE = 0.35,
	LIFT = 0.3,
	-- Over every screen.
	ORDER = 200,
	-- The sheet stands before the lens this long at least before it is captured (its pieces come in blurred where they
	-- were only drawn small), and its pieces are waited for this long at most. The longest the capture is waited for.
	STAND = 0.5,
	PIECES = 6,
	SECONDS = 4,
})

type TCover = {
	-- The whole screen, the notch's side with it, as the capture has it: the camera's ViewportSize leaves that out.
	View: Vector2,
	IsWhole: () -> boolean,
	-- Whether every piece of its picture is in.
	IsReady: () -> boolean,
	Lift: () -> (),
}

local printShot = {}

-- The flash and, from when it is whole, the picture over the whole screen.
local function newCover(kind: SquadPrint.TKind, figure: Model): TCover
	local struckAt = UiClock.Now()
	local now = source(struckAt)
	local liftAt = source(math.huge)
	local function isWhole(): boolean
		return now() >= struckAt + Tune.STRIKE
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "PrintShotSize"
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local view = screen.AbsoluteSize
	screen:Destroy()

	local gui: ScreenGui
	local pieces: { ImageLabel } = {}
	local unmount = vide.mount(function()
		local sheet = create("Frame")({
			Name = "Sheet",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}) :: Frame
		SquadPrint.Figure(SquadPrint.Spread(sheet, view.X / view.Y, kind), figure)
		for _, piece in sheet:GetDescendants() do
			if piece:IsA("ImageLabel") then table.insert(pieces, piece) end
		end

		gui = create("ScreenGui")({
			Name = "PrintShotCover",
			ResetOnSpawn = false,
			DisplayOrder = Tune.ORDER,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Components.FadeGroup("Cover", function(): number
				if not isWhole() then return 0 end
				return 1 - Motion.Progress(now(), liftAt(), Tune.LIFT)
			end, { Size = UDim2.fromScale(1, 1) }, { sheet }),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Tune.FLASH,
				BorderSizePixel = 0,
				-- Takes the presses meant for what it covers.
				Active = true,
				ZIndex = 2,
				BackgroundTransparency = function()
					if not isWhole() then return 1 - Motion.Progress(now(), struckAt, Tune.STRIKE) end
					return Motion.Out(Motion.Progress(now(), struckAt + Tune.STRIKE, Tune.FADE))
				end,
			}),
		}) :: ScreenGui
		return gui
	end, Players.LocalPlayer:WaitForChild("PlayerGui"))

	UiClock.Wake(function(at: number): boolean
		now(at)
		if at < liftAt() + Tune.LIFT then return true end
		unmount()
		gui:Destroy()
		return false
	end)

	return {
		View = view,
		IsWhole = isWhole,
		IsReady = function()
			return HeldPictures.IsReady(pieces)
		end,
		Lift = function()
			liftAt(UiClock.Now())
		end,
	}
end

-- The picture on a sheet that fills the lens. Its SurfaceGui is in the PlayerGui, as the print's front is, or the
-- commander is not drawn; never AlwaysOnTop, which Roblox leaves out of a capture (a bare grey part, 2026-12-28).
local function newStage(kind: SquadPrint.TKind, figure: Model, view: Vector2): (Part, SurfaceGui)
	local ratio = view.X / view.Y
	local tall = 2 * Tune.AWAY * math.tan(math.rad(Tune.FOV / 2)) * Tune.OVER
	local part = Instance.new("Part")
	part.Name = "PrintShot"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Size = Vector3.new(tall * ratio, tall, 0.05)
	-- Its front to the lens.
	part.CFrame = Tune.LENS * CFrame.new(0, 0, -Tune.AWAY) * CFrame.Angles(0, math.pi, 0)
	part.Parent = Workspace

	local gui = Instance.new("SurfaceGui")
	gui.Name = "PrintShot"
	gui.ResetOnSpawn = false
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = view * math.min(Tune.MOST_PIXELS / math.max(view.X, view.Y), 1)
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Adornee = part
	local sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.BackgroundTransparency = 1
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.Parent = gui
	SquadPrint.Figure(SquadPrint.Spread(sheet, ratio, kind), figure)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return part, gui
end

-- Until the picture is in, or PIECES is up, and STAND at least. Asked of the cover, which draws the same pieces as
-- large: on the sheet's SurfaceGui they never say they are loaded (Studio, 2026-12-28).
local function standAsync(cover: TCover)
	local startedAt = os.clock()
	while true do
		local age = os.clock() - startedAt
		if age >= Tune.PIECES or (age >= Tune.STAND and cover.IsReady()) then return end
		task.wait()
	end
end

local function captureAsync(): photoShare.TShot?
	local shot, answer = nil, nil
	photoShare.Take(function(taken: photoShare.TShot?, why: string)
		shot, answer = taken, why
	end)
	local waitUntil = os.clock() + Tune.SECONDS
	while not answer and os.clock() < waitUntil do
		task.wait()
	end
	if not shot then warn(`[printShot] no capture: {answer or "no answer"}`) end

	return shot
end

-- The photo as `kind` with `figure` in it (Utils/squadFigure; copied), captured, or nil when Roblox gave none.
-- `look` holds the camera at a lens and its field of view, and with nil has it back. Yields.
function printShot.TakeAsync(
	kind: SquadPrint.TKind,
	figure: Model,
	look: (lens: CFrame?, fov: number?) -> ()
): photoShare.TShot?
	local cover = newCover(kind, figure:Clone())
	while not cover.IsWhole() do
		task.wait()
	end
	-- Drawn whole before the camera leaves.
	task.wait()

	local part, gui = newStage(kind, figure:Clone(), cover.View)
	look(Tune.LENS, Tune.FOV)
	standAsync(cover)
	local shot = captureAsync()

	look(nil)
	gui:Destroy()
	part:Destroy()
	-- The camera is back before the cover goes.
	task.wait()
	cover.Lift()

	return shot
end

return printShot
