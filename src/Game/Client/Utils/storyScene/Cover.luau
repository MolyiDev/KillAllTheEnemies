-- What covers a story scene's picture: its letterbox, its black and its white, and the name card over them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local NameCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.NameCard)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local create = vide.create

local Cover = {}

local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
-- A change smaller than this is not seen, and not written.
local LEAST = 0.002

export type TCover = {
	Gui: ScreenGui,
	Card: NameCard.TCard?,
	Title: any,
	Black: Track.TTrack,
	White: Track.TTrack,
	Bars: Track.TTrack,
	Frames: { [string]: Frame },
	Written: { [string]: number },
	Bar: number,
}

local function sheet(name: string, color: Color3, zIndex: number, anchor: number): Frame
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0, anchor),
		Position = UDim2.fromScale(0, anchor),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = zIndex,
	}) :: Frame
end

function Cover.New(data: Types.TScene): TCover
	local top, bottom = sheet("Top", BLACK, 8, 0), sheet("Bottom", BLACK, 8, 1)
	top.Size, bottom.Size = UDim2.fromScale(1, 0), UDim2.fromScale(1, 0)
	top.BackgroundTransparency, bottom.BackgroundTransparency = 0, 0
	-- A flash is the picture's: under the bars and the name.
	local white, black = sheet("White", WHITE, 6, 0), sheet("Black", BLACK, 10, 0)
	local gui = create("ScreenGui")({
		Name = "StoryScene",
		-- The name card's layers are ordered among their own.
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ResetOnSpawn = false,
		-- The bars cross the whole screen, a phone's notch side included.
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 50,
		Enabled = false,
		top,
		bottom,
		white,
		black,
	}) :: ScreenGui
	local title = data.Title
	local card = nil
	if title then
		card = NameCard.new("Impact", 7)
		card.Set(title.Name, title.Role, title.Color)
		card.Root.Parent = gui
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return {
		Gui = gui,
		Card = card,
		Title = title,
		Black = Track.Read(data.Black),
		White = Track.Read(data.White),
		Bars = Track.Read(data.Bars),
		Frames = { Top = top, Bottom = bottom, White = white, Black = black },
		Written = { White = 0, Black = 0, Bars = 0 },
		Bar = 0,
	}
end

function Cover.Begin(cover: TCover)
	cover.Gui.Enabled = true
end

local function clear(cover: TCover, name: string, value: number)
	local was = cover.Written[name]
	if value == was or (math.abs(value - was) < LEAST and value ~= 0 and value ~= 1) then return end
	cover.Written[name] = value
	cover.Frames[name].BackgroundTransparency = 1 - value
end

function Cover.Step(cover: TCover, t: number)
	clear(cover, "Black", math.clamp(Track.At(cover.Black, t), 0, 1))
	clear(cover, "White", math.clamp(Track.At(cover.White, t), 0, 1))
	local bar = Track.At(cover.Bars, t)
	cover.Bar = bar
	if bar ~= cover.Written.Bars then
		cover.Written.Bars = bar
		local size = UDim2.fromScale(1, bar)
		cover.Frames.Top.Size, cover.Frames.Bottom.Size = size, size
	end
	local card, title = cover.Card, cover.Title
	if card then card.Step(t - title.At, if title.Out and t >= title.Out then t - title.Out else nil) end
end

function Cover.Destroy(cover: TCover)
	if cover.Card then cover.Card.Destroy() end
	cover.Gui:Destroy()
end

return Cover
