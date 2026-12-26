--!nonstrict
-- What GOOBER's first brew is drawn on, both 1920 x 1080 on the lab's own scale: a layer in the lab's gui, over its screen,
-- and one in a gui of its own, over the spotlight.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Screen = require(script.Parent.Parent.Screen)

local create = vide.create
local CENTRE = Vector2.new(0.5, 0.5)
local UNDER_ZINDEX = 30
local OVER_ORDER = 51

export type TStage = {
	Under: Frame,
	Over: Frame,
	-- A button of the lab by its name, nil while it is not drawn.
	Find: (name: string) -> GuiButton?,
	Destroy: () -> (),
}

local Stage = {}

-- The spotlight's gui: over the lab's, under this one's.
Stage.SPOTLIGHT_ORDER = 50

local function layer(zIndex: number, scale: () -> number): Frame
	return create("Frame")({
		Name = "Guide",
		AnchorPoint = CENTRE,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Screen.DESIGN.X, Screen.DESIGN.Y),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		create("UIScale")({ Scale = scale }),
	}) :: Frame
end

local function findButton(gui: ScreenGui, name: string): GuiButton?
	for _, found in gui:GetDescendants() do
		if found.Name ~= name or not found:IsA("GuiButton") or found.AbsoluteSize.X <= 0 then continue end
		local node: Instance? = found
		while node and node:IsA("GuiObject") and node.Visible do
			node = node.Parent
		end
		if node == gui then return found end
	end

	return nil
end

function Stage.New(gui: ScreenGui, scale: () -> number): TStage
	local under: Frame, over: Frame, overGui: ScreenGui
	local release = vide.root(function()
		under, over = layer(UNDER_ZINDEX, scale), layer(1, scale)
		overGui = create("ScreenGui")({
			Name = "MutationGuide",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = OVER_ORDER,
			over,
		}) :: ScreenGui
	end)
	under.Parent = gui
	overGui.Parent = Players.LocalPlayer.PlayerGui

	return {
		Under = under,
		Over = over,
		Find = function(name: string): GuiButton?
			return findButton(gui, name)
		end,
		Destroy = function()
			release()
			under:Destroy()
			overGui:Destroy()
		end,
	}
end

return Stage
