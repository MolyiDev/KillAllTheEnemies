--!nonstrict
-- A reveal (UI/Reveal) over the whole screen, on a ScreenGui and a clock of its own: a boss's equipment over a match
-- (EquipmentDropController), a weapon won over a lobby screen (weaponReveal). It is told where the card is that the prize
-- comes out of and where it goes, as they stand on the screen, and is heard as every one is: thrown, struck by its
-- rarity, landed by what it is made of. With a Choice it waits in the middle, over EQUIP and AWESOME!, for an answer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local PrizeButtons = require(script.Parent.PrizeButtons)
local Reveal = require(script.Parent.Reveal)
local Theme = require(script.Parent.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive

-- From the strike to the buttons coming in: the name has landed and been read.
local ASK = 0.7
-- How long the buttons take to go, once answered.
local ANSWERED = 0.2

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

-- EQUIP and AWESOME! under it (UI/PrizeButtons): it goes home once one is pressed. Any press but EQUIP's is AWESOME!.
export type TChoice = {
	-- Where it is changed later, marked by its owner.
	Note: string,
	-- The buttons' middle and the note's, px at 1080 under the screen's top.
	ButtonsY: number,
	NoteY: number,
	Equip: () -> (),
	-- The buttons can be pressed from now, or have been (a pad's selection).
	OnAsking: (isAsking: boolean) -> (),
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
	Choice: TChoice?,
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
	-- When it is home: math.huge until its Choice is answered.
	EndAt: () -> number,
	-- Whether its buttons can be pressed now.
	IsAsking: () -> boolean,
	-- Sends one with a Choice home, unanswered: at once, or without its buttons if they have not come.
	Leave: () -> (),
	AddSounds: (score: uiSounds.TScore) -> (),
}

local RevealScreen = {}

-- Where Play draws instead of a ScreenGui of its own: a story's stage.
RevealScreen.Host = nil :: Instance?

function RevealScreen.Build(spec: TSpec, view: TView): TShown
	local layout = spec.Layout
	local times = Reveal.Times(spec.Lead, spec.Rarity)
	local scale = view.Scale
	local choice = spec.Choice
	local askAt = times.ArriveAt + ASK
	local homeAt = vide.source(if choice then math.huge else times.HomeAt)
	local isAsking = derive(function(): boolean
		return choice ~= nil and view.Clock() >= askAt and homeAt() == math.huge
	end)
	local function leave()
		if vide.untrack(homeAt) == math.huge then homeAt(math.max(vide.untrack(view.Clock), askAt)) end
	end
	local function endAt(): number
		return homeAt() + Reveal.HOME_SECONDS
	end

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

	local buttons: { Instance }? = nil
	if choice then
		local function at(x: number, y: number): () -> UDim2
			return function(): UDim2
				return UDim2.fromOffset(centreX() + x, y)
			end
		end
		buttons = PrizeButtons.Choice({
			-- Never in for one sent home before they came.
			Appear = derive(function(): number
				return if homeAt() <= askAt then 0 else PrizeButtons.AppearAt(view.Clock(), askAt)
			end),
			Leave = derive(function(): number
				return Motion.Progress(view.Clock(), homeAt(), ANSWERED)
			end),
			IsLive = isAsking,
			ZIndex = 3,
		}, {
			EquipAt = at(-PrizeButtons.SPREAD / 2, choice.ButtonsY),
			ContinueAt = at(PrizeButtons.SPREAD / 2, choice.ButtonsY),
			NoteAt = at(0, choice.NoteY),
			Word = "AWESOME!",
			Note = choice.Note,
			Equip = function()
				if not isAsking() then return end
				choice.Equip()
				leave()
			end,
			Continue = leave,
		})
	end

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
		-- Under everything, so nothing behind hears a press while it waits; one beside the buttons is AWESOME!.
		if choice
			then create("TextButton")({
				Name = "Catcher",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Selectable = false,
				Text = "",
				ZIndex = 0,
				Activated = function()
					if isAsking() then leave() end
				end,
			})
			else nil,
		buttons,
		Reveal.Build({
			Clock = view.Clock,
			OpenedAt = view.OpenedAt,
			LeaveAt = spec.Lead,
			HomeAt = homeAt,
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
		EndAt = endAt,
		IsAsking = isAsking,
		Leave = leave,
		AddSounds = function(score: uiSounds.TScore)
			score.Add(spec.Lead, function()
				uiSounds.Play("Throw")
			end)
			score.Add(times.ArriveAt, function()
				uiSounds.Reward(spec.Rarity)
			end)
			score.Add(endAt, function()
				uiSounds.Landed(spec.Material)
			end)
		end,
	}
end

-- Plays `spec` now on a ScreenGui at `displayOrder`, taken away after; then `onEnd`, as the prize lands. Returns what
-- sends one with a Choice home unanswered: whatever it was won on has gone.
function RevealScreen.Play(spec: TSpec, displayOrder: number, onEnd: () -> ()): () -> ()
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

	local choice = spec.Choice
	local wasAsking = false
	-- A keyboard's Enter is AWESOME!, as on a receipt; a pad's A presses the button it is on.
	local keys = if choice
		then UserInputService.InputBegan:Connect(function(input: InputObject, isTaken: boolean)
			if isTaken or not shown.IsAsking() then return end
			if input.KeyCode ~= Enum.KeyCode.Return and input.KeyCode ~= Enum.KeyCode.KeypadEnter then return end
			shown.Leave()
		end)
		else nil

	UiClock.Wake(function(now: number): boolean
		local at = now - openedAt
		score.Step(at)
		if at < shown.EndAt() then
			elapsed(at)
			if choice and shown.IsAsking() ~= wasAsking then
				wasAsking = not wasAsking
				choice.OnAsking(wasAsking)
			end
			return true
		end
		if keys then keys:Disconnect() end
		drawn:Destroy()
		unmount()
		onEnd()
		return false
	end)

	return shown.Leave
end

return RevealScreen
