--!nonstrict
-- FINAL BOSS's card, in place of its bar: a row a mission, a cell a difficulty, each lit with its difficulty's skull once
-- wave 100's boss was beaten there, so a player sees which are left. A mission added later is a row more.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DifficultyLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DifficultyLook)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local OrderParts = require(script.Parent.Parent.OrdersController.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local Palette = Theme.Palette
local Layout = OrderParts.Card
local DIFFICULTIES = MapsCore.DIFFICULTIES

-- From the card's top left, in px at 1080: the rows stand from TOP, as tall as HEIGHT leaves them and never over ROW.
local Look = table.freeze({
	TOP = 305,
	HEIGHT = 106,
	ROW = 26.5,
	GAP = 3,
	CELL = 34,
	CELL_GAP = 4,
	PICTURE = 0.96,
	-- One still to be won: its skull a shadow.
	LEFT = Color3.fromRGB(96, 84, 128),
	LEFT_TRANSPARENCY = 0.55,
	WON_FACE = 0.35,
})

local Finals = {}

function Finals.Build(state: Types.TAchievementsState): Frame
	local missions = MissionsCore.FINALS
	local pitch = math.min(Look.ROW, Look.HEIGHT / math.max(#missions, 1))
	local tall = pitch - Look.GAP
	local width = Layout.SIZE.X - 2 * Layout.BAR_INSET

	local pieces = {}
	for row, mission in missions do
		local middle = (row - 0.5) * pitch
		local isWhole = function(): boolean
			for column = 1, #DIFFICULTIES do
				if state.Finals()[(row - 1) * #DIFFICULTIES + column] ~= 1 then return false end
			end
			return true
		end
		table.insert(
			pieces,
			OrderParts.Label({
				Name = mission.Name,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(0, middle),
				Size = UDim2.fromOffset(width - #DIFFICULTIES * (Look.CELL + Look.CELL_GAP), tall),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextSize = 20,
				TextColor3 = function(): Color3
					return if isWhole() then Palette.Gold else Palette.Lavender
				end,
				Text = mission.Short,
				ZIndex = 5,
			})
		)
		for column, difficulty in DIFFICULTIES do
			local isWon = function(): boolean
				return state.Finals()[(row - 1) * #DIFFICULTIES + column] == 1
			end
			local fromRight = #DIFFICULTIES - column
			table.insert(
				pieces,
				create("Frame")({
					Name = `{mission.Name}{difficulty}`,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(
						width - Look.CELL / 2 - fromRight * (Look.CELL + Look.CELL_GAP),
						middle
					),
					Size = UDim2.fromOffset(Look.CELL, tall),
					BackgroundColor3 = function(): Color3
						return if isWon()
							then Palette.Ink:Lerp(DifficultyLook.COLORS[difficulty], Look.WON_FACE)
							else Palette.Ink
					end,
					BorderSizePixel = 0,
					ZIndex = 5,
					create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
					Components.Picture(DifficultyLook.PICTURES[difficulty], {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(tall * Look.PICTURE, tall * Look.PICTURE),
						ImageColor3 = function(): Color3
							return if isWon() then Color3.new(1, 1, 1) else Look.LEFT
						end,
						ImageTransparency = function(): number
							return if isWon() then 0 else Look.LEFT_TRANSPARENCY
						end,
						ZIndex = 6,
					}),
				})
			)
		end
	end

	return create("Frame")({
		Name = "Finals",
		Position = UDim2.fromOffset(Layout.BAR_INSET, Look.TOP),
		Size = UDim2.fromOffset(width, Look.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 5,
		pieces,
	})
end

return Finals
