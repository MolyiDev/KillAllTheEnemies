-- What the benchmark's cases press and move: the console's commands, the trigger, the body, the camera, a screen's
-- lists.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Conch = require(ReplicatedStorage.Packages.conch)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local Types = require(script.Parent.Types)

local LocalPlayer = Players.LocalPlayer

local Kit = {}

local WALK = "BenchWalk"
-- Seconds a screen's list takes from its top to its end and back.
local SCROLL_SECONDS = 2

-- Runs a console command as typed, and waits for the server to have done it.
function Kit.Command(text: string)
	Conch.execute(text)
end

function Kit.Root(): BasePart?
	local character = LocalPlayer.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- Stands the body at `at`, still, the camera looking the way it faces.
function Kit.Stand(at: CFrame)
	local root = Kit.Root()
	if not root then return end
	root.CFrame = at
	root.AssemblyLinearVelocity = Vector3.zero
	task.wait()
	CameraController.LookAt(at.Position + at.LookVector * 40)
end

-- Turns the view by `turns` of a whole circle a second.
function Kit.Spin(turns: number): (elapsed: number) -> ()
	return function(elapsed: number)
		local root = Kit.Root()
		if not root then return end
		local angle = elapsed * turns * math.pi * 2
		CameraController.LookAt(root.Position + Vector3.new(math.cos(angle) * 40, -4, math.sin(angle) * 40))
	end
end

function Kit.Trigger(isDown: boolean)
	WeaponController.IsTouchTriggerDown = isDown
end

-- Runs the body round in a circle until let go, over what the controls say.
function Kit.Walk(isOn: boolean)
	RunService:UnbindFromRenderStep(WALK)
	if not isOn then return end
	local from = os.clock()
	RunService:BindToRenderStep(WALK, Enum.RenderPriority.Input.Value + 5, function()
		local angle = (os.clock() - from) * 1.2
		LocalPlayer:Move(Vector3.new(math.cos(angle), 0, math.sin(angle)), false)
	end)
end

function Kit.Jump()
	local character = LocalPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then humanoid.Jump = true end
end

local function ask(kind: "Class" | "Looks" | "Done" | "Tutorial" | "Undo" | "Show", names: string)
	NetworkMeta.Client.Console.BenchStep.Fire({ Kind = kind, Names = names })
end

local function wear(kind: "Class" | "Looks" | "Done", names: string)
	ask(kind, names)
	task.wait(0.8)
end

-- A step that has the server send this player the show `name` (BenchService's SHOWS).
function Kit.Show(name: string): () -> ()
	return function()
		ask("Show", name)
	end
end

-- Tells the server the lobby's part of the tutorial takes its gifts back now; then has them put back as they were.
function Kit.TakeGifts()
	ask("Tutorial", "")
end

function Kit.PutGiftsBack()
	ask("Undo", "")
end

-- The screen drawn in the ScreenGui `gui`, nil while it is not up.
local function screenUp(gui: string): GamepadController.TScreen?
	for _, spec in GamepadController.Screens do
		if spec.Gui == gui and spec.IsOpen() then return spec end
	end

	return nil
end

-- Presses screen `gui`'s own pad button for `key` (GamepadController.Screen's Keys), as a pad would.
function Kit.PressKey(gui: string, key: Enum.KeyCode)
	local spec = screenUp(gui)
	for _, entry in if spec and spec.Keys then spec.Keys else {} do
		if entry.Key ~= key or (entry.When and not entry.When()) then continue end
		entry.Press()
		return
	end
end

-- Shuts screen `gui` as B does.
function Kit.PressExit(gui: string)
	local spec = screenUp(gui)
	if spec and spec.Close then spec.Close() end
end

-- Whether the screen the benchmark calls `name` (its Bench's Name) is up.
function Kit.IsUp(name: string): () -> boolean
	return function()
		for _, spec in GamepadController.Screens do
			if spec.Bench and spec.Bench.Name == name and spec.IsOpen() then return true end
		end
		return false
	end
end

-- What shuts `spec` for the benchmark, nil for one that only goes by itself.
function Kit.CloseOf(spec: GamepadController.TScreen): (() -> ())?
	local bench = spec.Bench
	return if bench and bench.Shut then bench.Shut else spec.Close
end

-- Shuts every screen that is up (the lobby's daily one opens by itself), and waits for them to have left.
function Kit.ShutScreens()
	local hasShut = false
	for _, spec in GamepadController.Screens do
		local close = Kit.CloseOf(spec)
		if not close or not spec.IsOpen() then continue end
		close()
		hasShut = true
	end
	if hasShut then task.wait(1) end
end

-- `stages` as the phases of something that goes through them by itself: each lasts until `reached` (the stage it has got
-- to, from 1; asked every frame) is past it, `Seconds` at most, and one gone by meanwhile is left out.
function Kit.Through(stages: { Types.TPhase }, reached: () -> number): { Types.TPhase }
	for index, stage in stages do
		stage.Until = function()
			return reached() > index
		end
	end

	return stages
end

function Kit.PlayClass(name: string)
	wear("Class", name)
end

-- Wears these looks (by data Name) and nothing else.
function Kit.Wear(...: string)
	wear("Looks", table.concat({ ... }, ","))
end

function Kit.TakeOffAll()
	wear("Done", "")
end

-- The words the console suggests for an argument (CommandTypes), in order.
function Kit.Words(makeArgument: any): { string }
	local words = {}
	for _, suggestion in makeArgument("word", "").suggestions() do
		table.insert(words, suggestion.text)
	end
	return words
end

-- A step that runs the longest list on show in the player's ScreenGui `screen` down to its end and back.
function Kit.Scroll(screen: string): (elapsed: number) -> ()
	local list: ScrollingFrame? = nil
	local reach = 0
	local hasLooked = false
	return function(elapsed: number)
		if not hasLooked then
			hasLooked = true
			local gui = LocalPlayer.PlayerGui:FindFirstChild(screen)
			for _, item in if gui then gui:GetDescendants() else {} do
				if not item:IsA("ScrollingFrame") or item.AbsoluteSize.Y < 40 then continue end
				local isDrawn = true
				local above: Instance? = item
				while above and above ~= gui do
					if above:IsA("GuiObject") and not above.Visible then
						isDrawn = false
						break
					end
					above = above.Parent
				end
				local room = item.AbsoluteCanvasSize.Y - item.AbsoluteWindowSize.Y
				if isDrawn and room > reach then
					list, reach = item, room
				end
			end
		end
		if not list then return end
		list.CanvasPosition = Vector2.new(0, reach * (0.5 - 0.5 * math.cos(elapsed / SCROLL_SECONDS * math.pi)))
	end
end

return Kit
