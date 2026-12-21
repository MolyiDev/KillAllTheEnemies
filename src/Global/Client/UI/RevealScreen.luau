--!nonstrict
-- A reveal (UI/Reveal) over the whole screen, on a ScreenGui and a clock of its own: a boss's equipment over a match
-- (EquipmentDropController), a weapon won over a lobby screen (weaponReveal). It is told where the card is that the prize
-- comes out of and where it goes, as they stand on the screen, and is heard as every one is: thrown, struck by its
-- rarity, landed by what it is made of.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Reveal = require(script.Parent.Reveal)
local Theme = require(script.Parent.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive

-- Px at 1080: the prize's middle under the screen's top, its size, and its words from its middle.
export type TLayout = {
	MIDDLE_Y: number,
	SIZE: number,
	CAPTION_Y: number,
	CAPTION_SIZE: number,
	NAME_Y: number,
	NAME_SIZE: number,
	LINE_Y: number,
	LINE_SIZE: number,
	MAX_WIDTH: number,
	-- Where it comes from with no card up.
	NO_CARD_Y: number,
}

export type TSpec = {
	Layout: TLayout,
	-- Seconds before it leaves its card.
	Lead: number,
	Rarity: string,
	Material: TData.TWornMaterial,
	Picture: string,
	White: string?,
	-- How far the picture is turned the whole way (degrees).
	Lean: number?,
	Caption: string,
	Name: string,
	Lines: { Reveal.TLine },
	-- Its card's middle and where it goes, as an AbsolutePosition (nil: none up now), and how big it is drawn at each (px
	-- at 1080).
	CardAt: () -> Vector2?,
	HomeAt: () -> Vector2?,
	CardSize: number,
	HomeSize: number,
	Dark: "Room" | "Shade",
	DarkAlpha: number,
}

-- The clock and the screen it is drawn by: the game's own from Play, a story's from its story.
export type TView = {
	Clock: () -> number,
	OpenedAt: number,
	ViewportSize: () -> Vector2,
	Scale: () -> number,
}

export type TShown = {
	Root: Frame,
	EndAt: number,
	AddSounds: (score: uiSounds.TScore) -> (),
}

local RevealScreen = {}

-- Where Play draws instead of a ScreenGui of its own: a story's stage.
RevealScreen.Host = nil :: Instance?

-- Seconds from its start to the prize being home.
function RevealScreen.Seconds(lead: number, rarity: string): number
	return Reveal.Times(lead, rarity).EndAt
end

function RevealScreen.Build(spec: TSpec, view: TView): TShown
	local layout = spec.Layout
	local times = Reveal.Times(spec.Lead, spec.Rarity)
	local scale = view.Scale

	-- Its scale and the screen's middle (px at 1080), worked out once a frame and written only when they change: the
	-- window can be sized while it is up.
	local fitted = derive(function(): number
		view.Clock()
		return scale()
	end)
	local centreX = derive(function(): number
		view.Clock()
		return math.round(view.ViewportSize().X / fitted() / 2)
	end)
	local root: Frame? = nil
	-- A place read off the screen, and the last there was: the boss bar shrinks away, a lobby screen shuts, with the
	-- prize still out.
	local function follow(read: () -> Vector2?, fallback: () -> Vector2): () -> Vector2
		local last: Vector2? = nil
		return function(): Vector2
			local at = read()
			if at and root then last = (at - root.AbsolutePosition) / fitted() end
			return last or fallback()
		end
	end
	local from = follow(spec.CardAt, function(): Vector2
		return Vector2.new(centreX(), layout.NO_CARD_Y)
	end)

	local made = create("Frame")({
		Name = "Root",
		BackgroundTransparency = 1,
		Size = function()
			return UDim2.fromScale(1 / fitted(), 1 / fitted())
		end,
		create("UIScale")({ Scale = fitted }),
		-- The white twin drawn from the start, too small and faint to be seen: a picture fetched but never drawn is a few
		-- frames late on its first, and the prize flew out of its card in its own colours.
		if spec.White
			then Components.Picture(spec.White, {
				Name = "Primer",
				Size = UDim2.fromOffset(4, 4),
				ImageTransparency = 0.98,
			})
			else nil,
		Reveal.Build({
			Clock = view.Clock,
			OpenedAt = view.OpenedAt,
			LeaveAt = spec.Lead,
			Rarity = spec.Rarity,
			Picture = spec.Picture,
			White = spec.White,
			Lean = spec.Lean,
			Caption = spec.Caption,
			Name = spec.Name,
			Lines = spec.Lines,
			From = from,
			To = follow(spec.HomeAt, from),
			FromScale = spec.CardSize / layout.SIZE,
			ToScale = spec.HomeSize / layout.SIZE,
			Middle = function()
				return Vector2.new(centreX(), layout.MIDDLE_Y)
			end,
			Size = layout.SIZE,
			CaptionY = layout.CAPTION_Y,
			CaptionSize = layout.CAPTION_SIZE,
			NameY = layout.NAME_Y,
			NameSize = layout.NAME_SIZE,
			LineY = layout.LINE_Y,
			LineSize = layout.LINE_SIZE,
			LineGap = 0,
			MaxWidth = layout.MAX_WIDTH,
			Dark = spec.Dark,
			DarkAlpha = spec.DarkAlpha,
		}),
	}) :: Frame
	root = made

	return {
		Root = made,
		EndAt = times.EndAt,
		AddSounds = function(score: uiSounds.TScore)
			score.Add(spec.Lead, function()
				uiSounds.Play("Throw")
			end)
			score.Add(times.ArriveAt, function()
				uiSounds.Reward(spec.Rarity)
			end)
			score.Add(times.EndAt, function()
				uiSounds.Landed(spec.Material)
			end)
		end,
	}
end

-- Plays `spec` now on a ScreenGui at `displayOrder`, taken away after; then `onEnd`, as the prize lands.
function RevealScreen.Play(spec: TSpec, displayOrder: number, onEnd: () -> ())
	local openedAt = UiClock.Now()
	local score = uiSounds.NewScore()
	local drawn: Instance
	local shown: TShown
	local elapsed: (seconds: number?) -> number
	local unmount = vide.root(function()
		elapsed = vide.source(0)
		shown = RevealScreen.Build(spec, {
			Clock = elapsed,
			OpenedAt = openedAt,
			ViewportSize = function()
				return Workspace.CurrentCamera.ViewportSize
			end,
			Scale = function()
				return Theme.FitScale(Workspace.CurrentCamera.ViewportSize.Y)
			end,
		})
		shown.AddSounds(score)
		local host = RevealScreen.Host
		drawn = if host
			then shown.Root
			else create("ScreenGui")({
				Name = "Reveal",
				ResetOnSpawn = false,
				ScreenInsets = Enum.ScreenInsets.None,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = displayOrder,
				shown.Root,
			})
		if host then shown.Root.ZIndex = 100 end
		drawn.Parent = host or Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end)

	UiClock.Wake(function(now: number): boolean
		local at = now - openedAt
		score.Step(at)
		if at < shown.EndAt then
			elapsed(at)
			return true
		end
		drawn:Destroy()
		unmount()
		onEnd()
		return false
	end)
end

return RevealScreen
