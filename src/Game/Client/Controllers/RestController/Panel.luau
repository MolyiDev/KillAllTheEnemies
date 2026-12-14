-- The rest's panel (RestController): one card for each choice, saying what it pays and how many of the squad chose it,
-- and the host's PAUSE. The cards are read, never pressed: a choice is made at the player's own drop pod. REST and its countdown are the HUD's wave plate (HudController's Wave), which the cards hang under. It reads
-- `state` and calls `actions`; it decides nothing. Laid out at 1080 from the screen's top middle, as the HUD is: the
-- caller scales it (`scale`) by the HUD's scale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local EChoices = RestCore.EChoices

-- Px at 1080, from the screen's top middle.
local Layout = table.freeze({
	-- The cards' top: under the wave plate's countdown square (HudController's Wave: its top 16, the countdown plate 56
	-- tall, the square 15 under it and 98 tall), clear of the ring its last seconds send out.
	CARDS_TOP = 16 + 56 + 15 + 98 + 30,
	ROW_GAP = 16,
	-- PAUSE, under the cards in the middle: its mark and word side by side.
	PAUSE = Vector2.new(210, 58),
	PAUSE_TEXT = 26,
	PAUSE_MARK = 30,
	PAUSE_PAD = 10,
	CARD = Vector2.new(340, 168),
	CARD_GAP = 24,
	CARD_PICTURE = 80,
	-- The picture's middle, and where the words start, clear of it at its biggest.
	CARD_PICTURE_X = 60,
	CARD_TEXT_X = 116,
	CARD_TITLE = 34,
	CARD_LINE = 22,
	CHIP = Vector2.new(68, 36),
	CHIP_TEXT = 22,
})

-- Seconds, each gesture timed from what starts it.
local Timing = table.freeze({
	IN = 0.5,
	-- The rest opens as the boss falls: the cards come once its bar has held DEFEATED and tucked up behind the plate
	-- (HudController's BossBar: TUCK_AFTER 1.5, then OUT 0.24; the rest is margin for the HUD stamping the fall a step late).
	AFTER_FALL = 1.8,
	-- Each piece after the one above it.
	STAGGER = 0.07,
	OUT = 0.35,
	DROP = 40,
	PICK = 0.35,
	FLASH = 0.4,
	RING = 0.45,
	POP = 0.3,
})

local RING_LINE = 3
local RING_REACH = 16

-- A choice's card: its choice, its look, its picture and words. `Line` gets the bosses the run has beaten.
type TOption = {
	Choice: number,
	Kind: string,
	Picture: string,
	Title: string,
	Line: (bosses: number) -> string,
}

local function percent(share: number): string
	return `{math.floor(share * 100 + 0.5)}%`
end

local OPTIONS: { TOption } = {
	{
		Choice = EChoices.Continue,
		Kind = "Pink",
		Picture = EIcons.WaveFlag,
		Title = "KEEP GOING",
		Line = function(bosses: number): string
			return `Leave your pod. Next boss: +{percent(RestCore.ExtractBonus(bosses + 1))} Gems`
		end,
	},
	{
		Choice = EChoices.Extract,
		Kind = "Go",
		Picture = EIcons.GemChest,
		Title = "EXTRACT",
		Line = function(bosses: number): string
			local bonus = RestCore.ExtractBonus(bosses)
			if bonus <= 0 then return "Sit in your pod: home with no bonus Gems" end
			return `Sit in your pod: home with +{percent(bonus)} Gems`
		end,
	},
}

export type TState = {
	Now: () -> number,
	IsUp: () -> boolean,
	UpAt: () -> number,
	DownAt: () -> number,
	IsPaused: () -> boolean,
	-- This player hosts the party: only they pause.
	CanPause: () -> boolean,
	Bosses: () -> number,
	MyChoice: () -> number,
	PickedAt: () -> number,
	Counts: () -> { [number]: number },
	CountedAt: () -> { [number]: number },
	Squad: () -> number,
}

export type TActions = {
	Pause: (shouldPause: boolean) -> (),
}

local Panel = {}

Panel.Timing = Timing

-- The panel's root, full screen at 1080 under `scale` (a UIScale the caller sizes).
function Panel.Build(state: TState, actions: TActions, scale: UIScale): Frame
	local function label(props: { [any]: any }): TextLabel
		return create("TextLabel")({
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextColor3 = Palette.White,
			props,
		})
	end

	-- How far in a piece is (0 to 1), the `order`th from the top: dropping in one after another, lifting out together.
	local function presence(order: number): () -> number
		return function(): number
			local t = state.Now()
			if state.IsUp() then return Motion.OutBack(Progress(t, state.UpAt(), Timing.IN, order * Timing.STAGGER)) end
			return 1 - Motion.Out(Progress(t, state.DownAt(), Timing.OUT))
		end
	end

	local function ring(at: () -> number, color: () -> Color3, reach: number): Frame
		local life = function(): number
			return Progress(state.Now(), at(), Timing.RING)
		end
		return create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Size = function()
				local grow = math.round(reach * Motion.Out(life()))
				return UDim2.new(1, 2 * grow, 1, 2 * grow)
			end,
			ZIndex = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = color,
				Thickness = RING_LINE,
				Transparency = function()
					local t = life()
					return if t <= 0 or t >= 1 then 1 else Motion.Lerp(0.15, 1, t)
				end,
			}),
		})
	end

	-- PAUSE under the cards, in the middle; RESUME while it holds, lit in the go colour. Only the host has it.
	local function pauseButton(): TextButton
		local shown = presence(2 + #OPTIONS + 1)
		local hand = Hand.React("Operate")
		local centerY = Layout.CARDS_TOP + Layout.CARD.Y + Layout.ROW_GAP + 4 + Layout.PAUSE.Y / 2

		return create("TextButton")({
			Name = "Pause",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0, centerY - math.round(Timing.DROP * (1 - shown())))
			end,
			Size = UDim2.fromOffset(Layout.PAUSE.X, Layout.PAUSE.Y),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 2,
			Visible = state.CanPause,
			Activated = function()
				hand.Commit()
				actions.Pause(not state.IsPaused())
			end,
			hand.Events,
			Components.ButtonSounds,
			create("UIScale")({
				Scale = function()
					return shown() * hand.Scale()
				end,
			}),
			Components.Slab({
				Kind = function()
					return if state.IsPaused() then "Go" else "Steel"
				end,
				Brackets = hand.Rise,
			}, {
				Name = "Slab",
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 3, 3),
				create("Frame")({
					Name = "Row",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.PAUSE_MARK),
					BackgroundTransparency = 1,
					ZIndex = 5,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, Layout.PAUSE_PAD),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Components.Picture(EIcons.Pause, {
						Name = "Bars",
						LayoutOrder = 1,
						Size = Components.PictureBox(Layout.PAUSE_MARK),
						Visible = function()
							return not state.IsPaused()
						end,
						ZIndex = 5,
					}),
					Components.Picture(EIcons.Arrow, {
						Name = "Play",
						LayoutOrder = 1,
						Size = Components.PictureBox(Layout.PAUSE_MARK),
						Visible = state.IsPaused,
						ZIndex = 5,
					}),
					label({
						Name = "Word",
						LayoutOrder = 2,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.PAUSE_TEXT + 4),
						TextSize = Layout.PAUSE_TEXT,
						Text = function()
							return if state.IsPaused() then "RESUME" else "PAUSE"
						end,
						ZIndex = 5,
					}),
				}),
			}),
		})
	end

	-- One choice's card: picked, a slab in its colour with its brackets closed into an outline; not, a dark plate.
	local function card(option: TOption, index: number, total: number): Frame
		-- After the plate's square has popped out above them.
		local shown = presence(2 + index)
		local hand = Hand.React("Operate")
		local isPicked = derive(function(): boolean
			return state.MyChoice() == option.Choice
		end)
		local justPicked = function(): number
			return if isPicked() then Progress(state.Now(), state.PickedAt(), Timing.PICK) else 1
		end
		local count = function(): number
			return state.Counts()[option.Choice] or 0
		end
		local width = Layout.CARD.X * total + Layout.CARD_GAP * (total - 1)
		local centerX = -width / 2 + Layout.CARD.X / 2 + (index - 1) * (Layout.CARD.X + Layout.CARD_GAP)
		local centerY = Layout.CARDS_TOP + Layout.CARD.Y / 2

		-- Over both plates, so a pick only swaps the plate under it.
		local face = create("Frame")({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3, Layout.CARD.X / Layout.CARD.Y),
			Components.Picture(option.Picture, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, Layout.CARD_PICTURE_X, 0.5, 0),
				Size = Components.PictureBox(Layout.CARD_PICTURE),
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + 0.05 * hand.Rise() + 0.12 * Motion.Bump(justPicked())
					end,
				}),
			}),
			label({
				Name = "Title",
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.fromOffset(Layout.CARD_TEXT_X, 28),
				Size = UDim2.new(1, -(Layout.CARD_TEXT_X + 12), 0, Layout.CARD_TITLE + 4),
				TextSize = Layout.CARD_TITLE,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = option.Title,
				ZIndex = 5,
			}),
			label({
				Name = "Line",
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.fromOffset(Layout.CARD_TEXT_X, 28 + Layout.CARD_TITLE + 10),
				Size = UDim2.new(1, -(Layout.CARD_TEXT_X + 12), 0, Layout.CARD_LINE * 2 + 6),
				FontFace = Font.Bold,
				TextSize = Layout.CARD_LINE,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = function()
					return if isPicked() then Palette.White else Palette.Lavender
				end,
				Text = function()
					return option.Line(state.Bosses())
				end,
				ZIndex = 5,
			}),
			-- How many of the squad picked it.
			Components.Slab({
				Kind = function()
					return if count() > 0 then option.Kind else "Off"
				end,
			}, {
				Name = "Count",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -10 - Layout.CHIP.X / 2, 1, -10 - Layout.CHIP.Y / 2),
				Size = UDim2.fromOffset(Layout.CHIP.X, Layout.CHIP.Y),
				ZIndex = 5,
				Visible = function()
					return state.Squad() > 1 or count() > 0
				end,
				create("UIScale")({
					Scale = function()
						local at = state.CountedAt()[option.Choice] or -math.huge
						return 1 + 0.3 * Motion.Bump(Progress(state.Now(), at, Timing.POP))
					end,
				}),
				label({
					Size = UDim2.fromScale(1, 1),
					TextSize = Layout.CHIP_TEXT,
					Text = function()
						return `{count()}/{state.Squad()}`
					end,
					ZIndex = 6,
				}),
			}),
			Components.Picture(EIcons.Check, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -14, 0, 14),
				Size = Components.PictureBox(36),
				ZIndex = 6,
				Visible = isPicked,
				create("UIScale")({
					Scale = function()
						return Motion.OutBack(justPicked())
					end,
				}),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 7,
				BackgroundTransparency = function()
					local left = if isPicked() then 1 - Progress(state.Now(), state.PickedAt(), Timing.FLASH) else 0
					return 1 - 0.7 * left * left
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			}),
		})

		return create("Frame")({
			Name = option.Title,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, centerX, 0, centerY - math.round(Timing.DROP * (1 - shown())))
			end,
			Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return shown() * (hand.Scale() + 0.06 * Motion.Bump(justPicked()))
				end,
			}),
			Components.DarkPlate({ Brackets = hand.Rise }, {
				Name = "Unpicked",
				Size = UDim2.fromScale(1, 1),
				Visible = function()
					return not isPicked()
				end,
			}),
			Components.Slab({
				Kind = option.Kind,
				Brackets = true,
				BracketsClosed = isPicked,
			}, {
				Name = "Picked",
				Size = UDim2.fromScale(1, 1),
				Visible = isPicked,
			}),
			face,
			ring(function()
				return if isPicked() then state.PickedAt() else -math.huge
			end, function()
				return if option.Kind == "Go" then Palette.Green else Palette.Pink
			end, RING_REACH),
		})
	end

	local cards = {}
	for index, option in OPTIONS do
		cards[index] = card(option, index, #OPTIONS)
	end
	return create("Frame")({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		scale,
		cards,
		pauseButton(),
	})
end

return Panel
