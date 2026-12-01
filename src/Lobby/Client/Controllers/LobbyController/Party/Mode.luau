--!nonstrict
-- The party screen's mode: a plate over the map with the mode's picture, its name and what it is about, so a player
-- reads what they are making a party for before anything else. With more than one mode (Parts.MODES) arrows on its
-- right turn it as the map's do, and its words come in again. Only Survival exists, so the pick is the screen's own
-- and goes nowhere yet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label
local Columns = Parts.Columns

-- Px at 1080 from the panel's top left.
local Layout = table.freeze({
	PLATE = Vector2.new(Columns.LEFT, Columns.HEADER_Y + Columns.UNDER_HEADER),
	PLATE_SIZE = Vector2.new(Columns.LEFT_WIDTH, 78),
	PICTURE = 72,
	PICTURE_X = 56,
	TEXT_X = 108,
	NAME_Y = 10,
	NAME_TEXT = 30,
	WORDS_Y = 46,
	WORDS_TEXT = 20,
	ARROW = 60,
	ARROW_GAP = 18,
	ARROW_INSET = 18,
	ARROW_GLYPH = 28,
})

local Timing = table.freeze({
	-- A turn: the words drop back in and the picture punches.
	WORDS = 0.32,
	WORDS_DROP = 10,
	PUNCH = 0.18,
	PUNCH_PERIOD = 0.3,
	PUNCH_DAMPING = 0.5,
})

local Mode = {}

-- An arrow on the plate's right that turns it `step` modes on, shrinking away with no mode past it.
local function arrow(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	modes: { Parts.TMode },
	picked: vide.Source<number>,
	pickedAt: vide.Source<number>,
	step: number,
	x: number
): TextButton
	local isLive = derive(function(): boolean
		local next = picked() + step
		return next >= 1 and next <= #modes
	end)
	local hand = Hand.React("Operate", isLive)
	local shown = Hand.Spring(function(): number
		return if isLive() then 1 else 0
	end, 0.18)

	return Components.Button({
		Name = if step < 0 then "Back" else "Next",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, Layout.PLATE_SIZE.Y / 2),
		Size = UDim2.fromOffset(Layout.ARROW, Layout.ARROW),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Activated = function()
			if not isLive() then return end
			hand.Commit()
			picked(picked() + step)
			pickedAt(UiClock.Now())
			actions.Stir(Timing.WORDS)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return shown() * hand.Scale()
			end,
		}),
		Parts.Plaque({
			Size = UDim2.fromScale(1, 1),
			ZIndex = 6,
			Components.Brackets(hand.Rise, nil, 12),
			Hand.WashLayer(hand, 7, 2),
			Components.Picture(EIcons.Arrow, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.ARROW_GLYPH),
				Rotation = if step < 0 then 180 else 0,
				ZIndex = 8,
			}),
		}),
	})
end

-- `modes` is Parts.MODES unless a story shows others.
function Mode.Build(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	elapsed: () -> number,
	modes: { Parts.TMode }?
): { any }
	local list = modes or Parts.MODES
	local hasArrows = #list > 1
	local picked = source(1)
	local pickedAt = source(-math.huge)
	local mode = derive(function(): Parts.TMode
		return list[picked()] or list[1]
	end)
	local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, 1, 1))
	local came = Parts.Since(state, pickedAt, Timing.WORDS)
	local punch, strikePunch = Hand.Kick(Timing.PUNCH_PERIOD, Timing.PUNCH_DAMPING)
	Parts.OnChange(picked, function()
		strikePunch(Timing.PUNCH)
	end)
	local wordsRight = if hasArrows
		then 2 * Layout.ARROW + Layout.ARROW_GAP + Layout.ARROW_INSET + 16
		else Layout.ARROW_INSET
	local size = Layout.PLATE_SIZE
	local center = Layout.PLATE + size / 2
	local drop = function(): number
		return -math.round(Timing.WORDS_DROP * (1 - Motion.Decelerate(came())))
	end
	local faded = function(): number
		return 1 - Motion.Out(came())
	end

	return {
		Parts.Header({
			State = state,
			Elapsed = elapsed,
			Start = ScreenMotion.Deal(0, 1, 1),
			At = Vector2.new(Columns.LEFT, Columns.HEADER_Y),
			Width = Columns.LEFT_WIDTH,
			Picture = EIcons.Dice,
			Word = "MODE",
		}),
		Components.Card({
			Accent = Palette.Violet,
			Tint = 0.3,
			Brackets = true,
			Wide = true,
		}, {
			Name = "Mode",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(center.X, center.Y),
			Size = UDim2.fromOffset(size.X, size.Y),
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return 0.9 + 0.1 * dealt()
				end,
			}),
			Components.Picture(function(): string
				return mode().Picture
			end, {
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.PICTURE_X, size.Y / 2),
				Size = Components.PictureBox(Layout.PICTURE),
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 1 + punch()
					end,
				}),
			}),
			Label({
				Name = "Name",
				Position = function()
					return UDim2.fromOffset(Layout.TEXT_X, Layout.NAME_Y + drop())
				end,
				Size = UDim2.fromOffset(size.X - Layout.TEXT_X - wordsRight, Layout.NAME_TEXT),
				TextSize = Layout.NAME_TEXT,
				TextTransparency = faded,
				ZIndex = 6,
				Text = function()
					return mode().Name
				end,
			}),
			Label({
				Name = "Words",
				Position = function()
					return UDim2.fromOffset(Layout.TEXT_X, Layout.WORDS_Y + drop())
				end,
				Size = UDim2.fromOffset(size.X - Layout.TEXT_X - wordsRight, 2 * Layout.WORDS_TEXT + 2),
				FontFace = Font.DisplayBold,
				TextSize = Layout.WORDS_TEXT,
				TextColor3 = Palette.Lavender,
				TextWrapped = true,
				TextTransparency = faded,
				ZIndex = 6,
				Text = function()
					return mode().Description
				end,
			}),
			if hasArrows
				then {
					arrow(
						state,
						actions,
						list,
						picked,
						pickedAt,
						-1,
						size.X - Layout.ARROW_INSET - Layout.ARROW * 1.5 - Layout.ARROW_GAP
					),
					arrow(state, actions, list, picked, pickedAt, 1, size.X - Layout.ARROW_INSET - Layout.ARROW / 2),
				}
				else nil,
		}),
	}
end

return Mode
