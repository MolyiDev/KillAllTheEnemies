-- What the benchmark's cases press and move: the console's commands, the trigger, the body, the camera, a screen's
-- lists.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Conch = require(ReplicatedStorage.Packages.conch)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)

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

local function wear(kind: "Class" | "Looks" | "Done", names: string)
	NetworkMeta.Client.Console.BenchStep.Fire({ Kind = kind, Names = names })
	task.wait(0.8)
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
