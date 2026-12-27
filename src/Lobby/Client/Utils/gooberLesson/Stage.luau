--!nonstrict
-- What a lesson of GOOBER's is drawn on, both 1920 x 1080 on its screen's own scale: a layer in the screen's gui, over it,
-- and one in a gui of its own, over the spotlight; and what is drawn on them for a moment only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local burstPieces = require(script.Parent.Parent.burstPieces)

local create = vide.create
local CENTRE = Vector2.new(0.5, 0.5)
local UNDER_ZINDEX = 30
local OVER_ORDER = 51
-- A burst's pieces are let go after this.
local BURST_SECONDS = 1.4

export type TBurst = { Center: Vector2, Size: number, Color: Color3, Chips: number, Glow: number, ZIndex: number }

export type TStage = {
	Under: Frame,
	Over: Frame,
	-- A button of the screen by its name, nil while it is not drawn.
	Find: (name: string) -> GuiButton?,
	-- What `build` makes, on `parent` until `untilAt`: gone the moment it is over, or its clocks would run to the end.
	Show: (parent: Frame, untilAt: number, build: () -> { Instance }) -> (),
	-- A burst on `parent` at `t`.
	Burst: (parent: Frame, t: number, spec: TBurst) -> (),
	Step: (t: number) -> (),
	Destroy: () -> (),
}

local Stage = {}

-- The spotlight's gui: over the screen's, under this one's.
Stage.SPOTLIGHT_ORDER = 50

local function layer(zIndex: number, scale: () -> number): Frame
	return create("Frame")({
		Name = "Guide",
		AnchorPoint = CENTRE,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1920, 1080),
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

-- Over the screen of `gui`, drawn at `scale`, its own gui called `name`. `since` is the lesson's clock, a source.
function Stage.New(gui: ScreenGui, name: string, scale: () -> number, since: () -> number): TStage
	local under: Frame, over: Frame, overGui: ScreenGui
	local release = vide.root(function()
		under, over = layer(UNDER_ZINDEX, scale), layer(1, scale)
		overGui = create("ScreenGui")({
			Name = name,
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

	local passing: { { Until: number, Drop: () -> () } } = {}
	local stage = {
		Under = under,
		Over = over,
	}

	function stage.Find(button: string): GuiButton?
		return findButton(gui, button)
	end

	function stage.Show(parent: Frame, untilAt: number, build: () -> { Instance })
		local pieces: { Instance } = {}
		local drop = vide.root(function()
			pieces = build()
		end)
		for _, piece in pieces do
			piece.Parent = parent
		end
		table.insert(passing, {
			Until = untilAt,
			Drop = function()
				drop()
				for _, piece in pieces do
					piece:Destroy()
				end
			end,
		})
	end

	function stage.Burst(parent: Frame, t: number, spec: TBurst)
		stage.Show(parent, t + BURST_SECONDS, function()
			return {
				create("Frame")({
					Name = "Burst",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = spec.ZIndex,
					burstPieces.Burst({
						Since = since,
						At = t,
						Center = spec.Center,
						Size = spec.Size,
						Color = spec.Color,
						Chips = spec.Chips,
						HasRing = false,
						Glow = spec.Glow,
						ZIndex = 1,
						Seed = math.floor(spec.Size) + spec.Chips,
					}),
				}),
			}
		end)
	end

	function stage.Step(t: number)
		for index = #passing, 1, -1 do
			if t < passing[index].Until then continue end
			table.remove(passing, index).Drop()
		end
	end

	function stage.Destroy()
		for _, shown in passing do
			shown.Drop()
		end
		table.clear(passing)
		release()
		under:Destroy()
		overGui:Destroy()
	end

	return stage :: any
end

return Stage
