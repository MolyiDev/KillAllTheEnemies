-- An arrow over a button, pointing down at it, or at its left, pointing across: it drops in, nudges toward the button and
-- follows it as it moves. Drawing only, and never in a press's way: nothing is lit or held under it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create

local Tune = table.freeze({
	-- Px at 1080: the arrow's length, its tip's least room over the button, and how far a nudge lifts it.
	LONG = 84,
	GAP = 12,
	-- At its left: clear of its brackets, open under the hand.
	SIDE_GAP = 26,
	LIFT = 16,
	NUDGE_SECONDS = 0.8,
	-- Lettered as the spotlight's words are; its ink is one of the weights build.py bakes the picture at.
	LETTER = 46,
	WEIGHT = 80,
	-- It falls onto its place from this far up, and is gone the same way.
	DROP = 60,
	IN = 0.22,
	OUT = 0.16,
})

local Arrow = {}

local function point(order: number, target: GuiObject, color: Color3, isBeside: boolean): () -> ()
	local screen = Instance.new("ScreenGui")
	screen.Name = "TutorialArrow"
	screen.DisplayOrder = order
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.None
	-- Its px start where every GuiObject's AbsolutePosition does.
	local origin = Instance.new("Frame")
	origin.Name = "Origin"
	origin.BackgroundTransparency = 1
	origin.Size = UDim2.fromOffset(0, 0)
	origin.Parent = screen

	-- Held by its tip.
	local scale = Instance.new("UIScale")
	local clear = vide.source(1)
	local unmount, holder = vide.root(function()
		return create("Frame")({
			Name = "Arrow",
			AnchorPoint = if isBeside then Vector2.new(1, 0.5) else Vector2.new(0.5, 1),
			Size = UDim2.fromOffset(Tune.LONG, Tune.LONG),
			BackgroundTransparency = 1,
			scale :: any,
			Lettered.Picture({
				Picture = EIcons.Arrow,
				Longest = Tune.LONG,
				LetterSize = Tune.LETTER,
				Weight = Tune.WEIGHT,
				Color = color,
				IsLetter = true,
				Rotation = if isBeside then 0 else 90,
				ImageTransparency = clear,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			}),
		}) :: Frame
	end)
	holder.Parent = screen
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local shownAt = UiClock.Now()
	local goneAt = math.huge
	local drawnX, drawnY, drawnUnit = math.huge, math.huge, math.huge

	local function step(now: number): boolean
		local gone = math.clamp((now - goneAt) / Tune.OUT, 0, 1)
		if gone >= 1 or not target.Parent then
			unmount()
			screen:Destroy()
			return false
		end

		local unit = screen.AbsoluteSize.Y / 1080
		local away = math.max(1 - Motion.Decelerate(math.clamp((now - shownAt) / Tune.IN, 0, 1)), gone)
		-- Once it has landed: from the button and back to it, never across its edge.
		local nudging = math.max(now - shownAt - Tune.IN, 0)
		local lift = 0.5 - 0.5 * math.cos(nudging / Tune.NUDGE_SECONDS * 2 * math.pi)
		local corner = target.AbsolutePosition - origin.AbsolutePosition
		local off = ((if isBeside then Tune.SIDE_GAP else Tune.GAP) + Tune.LIFT * lift + Tune.DROP * away) * unit
		local x = math.round(if isBeside then corner.X - off else corner.X + target.AbsoluteSize.X / 2)
		local y = math.round(if isBeside then corner.Y + target.AbsoluteSize.Y / 2 else corner.Y - off)

		if x ~= drawnX or y ~= drawnY then
			drawnX, drawnY = x, y
			holder.Position = UDim2.fromOffset(x, y)
		end
		if unit ~= drawnUnit then
			drawnUnit = unit
			scale.Scale = unit
		end
		-- In tenths, so the fade writes the picture ten times, not every step.
		clear(math.round(away * 10) / 10)
		return true
	end
	step(shownAt)
	UiClock.Wake(step)

	return function()
		goneAt = math.min(goneAt, UiClock.Now())
	end
end

-- Points down at `target` in `color`, in a ScreenGui at `order`. The returned function takes it away.
function Arrow.Over(order: number, target: GuiObject, color: Color3): () -> ()
	return point(order, target, color, false)
end

-- The same, from its left.
function Arrow.Beside(order: number, target: GuiObject, color: Color3): () -> ()
	return point(order, target, color, true)
end

return Arrow
