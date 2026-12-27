--!nonstrict
-- One opening over the box's screen: the prizes dealt out of the mouth to the box's sides, or the one shown by itself
-- (UI/Reveal; the Mythic's three pieces, Mythic; one owned already broken into Gems), SKIP under them. Built as the
-- answer comes and again when SKIP cuts it short (Plan): all of it reads the seconds since the press and nothing else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GemFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemFlight)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Layout = require(script.Parent.Layout)
local Mythic = require(script.Parent.Mythic)
local Parts = require(script.Parent.Parts)
local Plan = require(script.Parent.Plan)
local Soon = require(script.Parent.Soon)
local Types = require(script.Parent.Types)
local boxTimes = require(script.Parent.Parent.Parent.Utils.cosmeticBox.boxTimes)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)

local Opening = {}

-- Its cards stand over the page, each over the one dealt before it.
local CARD = Vector2.new(184, 206)
local function slotAt(index: number): Vector2
	local way = if index % 2 == 1 then -1 else 1
	local step = (index - 1) // 2
	local column = if step < 3 then 1 else 0
	local row = if step < 3 then step else step - 3
	local x = 960 + way * (480 + 206 * column)
	return Vector2.new(x, if column == 1 then 306 + 226 * row else 419 + 226 * row)
end

-- When its `index`th prize is out of the box.
local function outOf(opening: Types.TOpening, index: number): number
	return if index == #opening.Draws then opening.Beats.OutAt else opening.Beats.Spits[index]
end

-- One of several, thrown out of the mouth to its place: its card, what its landing throws, and its Gems if it is owned.
local function card(state: Types.TBoxesState, opening: Types.TOpening, t: () -> number, index: number): { any }
	local draw = opening.Draws[index]
	local piece = draw.Item
	local doneAt = opening.DoneAt
	-- The best is shown first: its card is there once that is put away.
	local isRevealed = index == #opening.Draws and not opening.IsSkipped
	local outAt = outOf(opening, index)
	local landAt = if isRevealed then doneAt else outAt + Plan.DEALT
	local taggedAt = doneAt + (if opening.IsSkipped then 0.012 else 0.05) * index
	local paysAt = opening.PressedAt + Plan.PaysAt(opening, index)
	local accent = Theme.Rarities[piece.Rarity].Accent
	local slot = slotAt(index)
	local since = Parts.Within(t, outAt, landAt + 0.5)
	local flown = function(): number
		if isRevealed then return if since() >= doneAt then 1 else 0 end
		return Motion.Decelerate(Progress(since(), outAt, Plan.DEALT))
	end
	local tagged = derive(function(): number
		return Motion.Decelerate(Progress(t(), taggedAt, 0.2))
	end)
	local pieces: { any } = {}
	table.insert(
		pieces,
		Components.Card({
			Accent = accent,
			Tint = 0.35,
			Band = 40,
			GlowTransparency = function()
				return 0.75 - 0.7 * Parts.Struck(since(), landAt, 0.5)
			end,
		}, {
			Name = `Card{index}`,
			AnchorPoint = CENTRE,
			Position = function()
				local k = flown()
				local at = Layout.MOUTH:Lerp(slot, k)
				return UDim2.fromOffset(at.X, at.Y - 150 * math.sin(math.pi * k))
			end,
			Size = UDim2.fromOffset(CARD.X, CARD.Y),
			Visible = function()
				return flown() > 0
			end,
			ZIndex = 10 + index,
			create("UIScale")({
				Scale = function()
					return (0.15 + 0.85 * flown()) * (1 + 0.2 * Parts.Struck(since(), landAt, 0.3))
				end,
			}),
			Parts.Picture(piece, {
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 0, 86),
				Size = UDim2.fromOffset(132, 132),
				ZIndex = 4,
			}),
			Lettered.Words({
				Name = "Name",
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 1, -21),
				Text = Translate.T(piece.Name),
				Size = 24,
				Color = accent,
				MaxWidth = CARD.X - 16,
				ZIndex = 5,
			}),
			Components.Tag({
				Accent = if draw.IsNew then Palette.Green else Theme.Color.Gem,
				Text = if draw.IsNew then "NEW" else `+{Components.Commas(draw.Back)}`,
				IsInk = true,
				Height = 34,
				TextSize = 24,
			}, {
				Name = "Tag",
				AnchorPoint = CENTRE,
				Position = UDim2.fromScale(0.5, 0),
				ZIndex = 8,
				create("UIScale")({
					Scale = function()
						return math.max(0.01, tagged())
					end,
				}),
			}),
		})
	)
	table.insert(
		pieces,
		Parts.Burst({
			Since = t,
			At = landAt,
			Center = slot,
			Size = 190,
			Color = accent,
			Chips = 5 + 3 * (table.find(boxTimes.CLIMB, piece.Rarity) :: number),
			Rings = 0,
			Glow = 0.35,
			ZIndex = 9,
			Seed = index,
		})
	)
	if not draw.IsNew then
		table.insert(
			pieces,
			GemFlight.Build({
				Now = Parts.Within(state.Now, paysAt, paysAt + 1.2),
				PaidAt = function()
					return opening.PressedAt + Plan.PaysAt(opening, index)
				end,
				From = function(): Vector2
					return slot - Vector2.new(0, 60)
				end,
				To = function()
					return Layout.GEMS
				end,
				Size = 46,
			})
		)
	end

	return pieces
end

-- SKIP, in EXIT's own place from the press until everything is put away: with the pass what is left comes out at once,
-- and a press more puts the prize away; without it the press opens the pass, whose price it carries, and the show goes
-- on.
local function skipButton(
	state: Types.TBoxesState,
	actions: Types.TBoxesActions,
	opening: Types.TOpening,
	t: () -> number
): TextButton
	local hand = Hand.React("Take")
	local color = Components.SlabColor("Gold")
	local isPassOwned = state.HasSkip()
	local goneAt = opening.DoneAt - 0.05
	local grown = function(): number
		if opening.IsSkipped then return 0 end
		return Motion.Decelerate(Progress(t(), 0.3, 0.25)) * (1 - Motion.Accelerate(Progress(t(), goneAt, 0.14)))
	end
	local pressed = function(): number
		return 0.14
			* (
				Parts.Struck(t(), opening.CutAt or math.huge, 0.22)
				+ Parts.Struck(t(), opening.ReadAt or math.huge, 0.22)
			)
	end
	return Components.Button({
		Name = "SkipNow",
		Activated = function()
			hand.Commit()
			actions.Skip()
		end,
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(Layout.SKIP_NOW.X, Layout.SKIP_NOW.Y),
		Size = UDim2.fromOffset(Layout.SKIP_NOW_SIZE.X, Layout.SKIP_NOW_SIZE.Y),
		BackgroundTransparency = 1,
		-- Over the reveal's dark.
		ZIndex = 90,
		Visible = function()
			return grown() > 0.06 and (isPassOwned or state.IsSkipSold())
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(0.01, grown() * hand.Scale() * (1 + pressed()))
			end,
		}),
		Components.Slab({ Kind = "Gold", Brackets = hand.Rise, GlowTransparency = 0.55 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 4),
			create("Frame")({
				Name = "Row",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 14),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Lettered.Picture({
					Name = "Arrows",
					LayoutOrder = 1,
					Picture = EIcons.Skip,
					Longest = 46,
					LetterSize = Layout.SKIP_NOW_TEXT,
					Color = color,
					IsLetter = true,
					ZIndex = 4,
				}),
				Lettered.Words({
					Name = "Word",
					LayoutOrder = 2,
					Text = "SKIP",
					Size = Layout.SKIP_NOW_TEXT,
					Color = color,
					ZIndex = 4,
				}),
				if isPassOwned
					then nil
					else {
						Components.Icon("Robux", {
							LayoutOrder = 3,
							Size = Components.GlyphBox(30),
							ImageColor3 = Palette.White,
							ZIndex = 4,
						}),
						Lettered.Words({
							Name = "Price",
							LayoutOrder = 4,
							Text = function(): string
								return tostring(state.SkipPrice())
							end,
							IsVerbatim = true,
							Size = Layout.SKIP_NOW_TEXT,
							Color = Palette.White,
							ZIndex = 4,
						}),
					},
			}),
		}),
	}) :: TextButton
end

-- Px the whole page is knocked down at `t`.
function Opening.Jolt(opening: Types.TOpening, t: number): number
	return if opening.IsSet then Mythic.Jolt(t, opening.Beats.OutAt) else 0
end

-- `view`: the box's (its Mythic's pieces); `homeOf` where a prize's card is on the page.
function Opening.Build(
	state: Types.TBoxesState,
	actions: Types.TBoxesActions,
	view: Types.TBoxView,
	opening: Types.TOpening,
	homeOf: (place: number) -> Vector2
): Frame
	local t = function(): number
		return state.Now() - opening.PressedAt
	end
	local shown = function(): number
		local at = t()
		return if at > opening.SkipFrom then at + opening.Skip else at
	end
	local best = opening.Best
	local isDealt, isBroken = opening.IsDealt, opening.IsBroken
	local home = if isDealt then slotAt(#opening.Draws) else homeOf(best.Place)
	local pieces: { any } = {}
	local soon = Soon.New(state.Now)
	-- SKIP on the prize itself: it is on the screen, and stays there as this is built again.
	local isOut = opening.ReadAt ~= nil
	-- (Before the cards: SKIP can call for it the next moment.)
	if opening.IsSet then
		table.insert(
			pieces,
			soon(function(): any
				return Mythic.Build({
					Since = shown,
					PressedAt = opening.PressedAt,
					LeaveAt = opening.Beats.OutAt,
					Hold = Plan.SET_HOLD,
					Item = best.Item,
					Pieces = view.Pieces,
					Soon = if isOut then nil else soon,
					From = Layout.MOUTH,
					To = home,
					ToSize = if isDealt then 132 else 106,
				})
			end, isOut)
		)
	elseif not opening.IsSkipped then
		table.insert(
			pieces,
			soon(function(): any
				return Parts.Reveal({
					Item = best.Item,
					Since = shown,
					PressedAt = opening.PressedAt,
					LeaveAt = opening.Beats.OutAt,
					From = Layout.MOUTH,
					FromSize = 120,
					To = if isBroken then Layout.MIDDLE else home,
					ToSize = if isBroken then 20 elseif isDealt then 132 else 84,
					Dark = 0.8,
					Caption = if best.IsNew then nil else Translate.T("ALREADY YOURS"),
					Lines = if best.IsNew
						then nil
						else {
							{
								Text = `+{Components.Commas(best.Back)}`,
								Lead = EIcons.Gem,
								Color = Theme.Color.Gem,
							},
						},
				})
			end, isOut)
		)
	end
	if isDealt then
		for index in opening.Draws do
			-- Cut short by SKIP, what was out by then stays on the screen as this is built again.
			local isThere = isOut or outOf(opening, index) <= (opening.CutAt or -1)
			table.insert(
				pieces,
				soon(function(): any
					return card(state, opening, t, index)
				end, isThere)
			)
		end
		if best.IsNew and #best.Looks > 0 then
			table.insert(
				pieces,
				soon(function(): any
					return Parts.Button({
						Name = "Wear",
						Word = "WEAR IT",
						Kind = "Gold",
						Center = home + Vector2.new(0, CARD.Y / 2 + 10 + Layout.WEAR_CARD.Y / 2),
						Size = Layout.WEAR_CARD,
						TextSize = 28,
						Grown = function(): number
							if state.WornAt() > opening.PressedAt then
								return 1 - Motion.Accelerate(Progress(state.Now(), state.WornAt(), 0.14))
							end
							return Motion.Decelerate(Progress(t(), opening.BackAt + 0.1, 0.3))
						end,
						Pop = function(): number
							return 0
						end,
						ZIndex = 30,
						Activated = actions.Wear,
					})
				end, isOut)
			)
		end
	end
	-- An owned one goes to pieces where it hangs, and the pieces are Gems.
	if isBroken then
		table.insert(
			pieces,
			soon(function(): any
				return create("Frame")
			end, isOut)({
				Name = "Broken",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 60,
				Parts.Burst({
					Since = t,
					At = opening.HomeAt + 0.05,
					Center = Layout.MIDDLE,
					Size = 420,
					Color = Theme.Color.Gem,
					Chips = 22,
					Rings = 1,
					Glow = 0.6,
					ZIndex = 2,
				}),
				GemFlight.Build({
					Now = state.Now,
					PaidAt = function()
						return opening.PressedAt + Plan.PaysAt(opening, 1)
					end,
					From = function(index: number)
						local angle = index * 2.4
						return Layout.MIDDLE + Vector2.new(math.cos(angle), math.sin(angle)) * 90
					end,
					To = function()
						return Layout.GEMS
					end,
					Size = 74,
				}),
			})
		)
	end
	table.insert(pieces, skipButton(state, actions, opening, t))

	return create("Frame")({
		Name = "Opening",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 30,
		pieces,
	})
end

return table.freeze(Opening)
