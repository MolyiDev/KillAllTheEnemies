--!nonstrict
-- The box's screen (PlanCosmeticBoxes.md 7) on 1920 x 1080: the best piece not owned yet with the promise and the odds
-- at the left, everything in the box at the right, FEED IT under the box itself (Stage draws it in the world behind),
-- the counters over it. The panels step aside while a box opens and come back when it is over; what comes out is
-- Opening's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local countPicker = require(script.Parent.Parent.Parent.Utils.countPicker)
local Layout = require(script.Parent.Layout)
local Opening = require(script.Parent.Opening)
local Parts = require(script.Parent.Parts)
local Path = require(script.Parent.Path)
local Snacks = require(script.Parent.Snacks)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local TIERS = { "Mythic", "Legendary", "Epic", "Rare", "Common" }
-- The path's opening while there is none.
local REST = table.freeze({})
-- The page's pieces come in, and leave with the screen.
local ENTER, LEAVE = 0.35, 0.18

local Screen = {}
Screen.LEAVE_SECONDS = LEAVE

-- A card's middle and size: `isTopped` where the first is the Mythic's.
local function cardAt(index: number, isTopped: boolean): (Vector2, Vector2)
	local top = Layout.CARD_TOP
	if isTopped and index == 1 then return Vector2.new(Layout.CARDS_X + top.X / 2, Layout.CARDS_Y + top.Y / 2), top end
	local card = if isTopped then Layout.CARD else Layout.CARD_TALL
	local gapY = if isTopped then Layout.CARD_GAP_Y else Layout.CARD_GAP
	local place = if isTopped then index - 2 else index - 1
	local column, row = place % 3, place // 3
	local startsAt = Layout.CARDS_Y + (if isTopped then top.Y + gapY else 0)
	return Vector2.new(
		Layout.CARDS_X + column * (card.X + Layout.CARD_GAP) + card.X / 2,
		startsAt + row * (card.Y + gapY) + card.Y / 2
	),
		card
end

function Screen.Build(state: Types.TBoxesState, actions: Types.TBoxesActions, view: Types.TBoxView): Frame
	local items = view.Items
	local isTopped = items[1].Rarity == "Mythic"
	local tiers = {}
	for _, tier in TIERS do
		for _, item in items do
			if item.Rarity ~= tier then continue end
			table.insert(tiers, tier)
			break
		end
	end
	local none = function(): number
		return 0
	end
	-- Seconds since the press of the opening on show, under 0 with none.
	local t = derive(function(): number
		local one = state.Opening()
		return if one then state.Now() - one.PressedAt else -1
	end)
	-- How far in the page is, 0 to 1: it waits for the camera to be on the box.
	local into = derive(function(): number
		if not state.IsOpen() then return 1 - Motion.Accelerate(Progress(state.Now(), state.ToggledAt(), LEAVE)) end
		return Motion.Out(Progress(state.Now(), state.InAt(), ENTER))
	end)
	-- Whether a box is being opened: until the panels come back.
	local isBusy = derive(function(): boolean
		local one = state.Opening()
		return one ~= nil and t() < one.BackAt
	end)
	-- The panels stay away while several lie on the table.
	local away = derive(function(): number
		local one = state.Opening()
		if not one then return 0 end
		if one.IsDealt then return Motion.Out(Progress(t(), 0.05, 0.4)) end
		return Parts.Away(t(), 0.05, one.BackAt, 0.4)
	end)
	-- WEAR IT under the box's pieces, for one just won by itself.
	local wearing = derive(function(): number
		local one = state.Opening()
		if not one or one.IsDealt or not one.Best.IsNew then return 0 end
		if state.WornAt() > one.PressedAt then
			return 1 - Motion.Accelerate(Progress(state.Now(), state.WornAt(), 0.14))
		end
		return Motion.Decelerate(Progress(t(), one.DoneAt + 0.3, 0.3))
	end)

	-- ---- The left panels
	local star = derive(function(): any
		for index, piece in items do
			if not state.Owned()[index] then return piece end
		end
		return items[1]
	end)
	local starColor = function(): Color3
		return Theme.Rarities[star().Rarity].Accent
	end
	local left = Components.Panel({ Tall = true, Brackets = true }, {
		Name = "Left",
		Size = UDim2.new(1, 0, 0, Layout.STAR_HEIGHT),
		Heading.Title("Section", { Text = "BEST ONE LEFT" }, { Position = UDim2.fromOffset(22, 34) }),
		Parts.Picture(star, {
			Name = "StarPicture",
			AnchorPoint = CENTRE,
			Position = function()
				return UDim2.fromOffset(Layout.WIDTH / 2, 156 + math.round(4 * math.sin(state.Now() * 1.7)))
			end,
			Size = UDim2.fromOffset(214, 214),
			ZIndex = 5,
		}),
		Lettered.Words({
			Name = "StarName",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(Layout.WIDTH / 2, 286),
			Text = function()
				return Translate.T(star().Name)
			end,
			Size = 44,
			Color = starColor,
			MaxWidth = Layout.WIDTH - 50,
			ZIndex = 5,
		}),
		create("TextLabel")({
			Name = "StarLine",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.WIDTH / 2, 310),
			Size = UDim2.fromOffset(Layout.WIDTH - 50, 26),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.DisplayBold,
			TextSize = 20,
			TextColor3 = Palette.White,
			TextWrapped = true,
			AutoLocalize = false,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = function()
				return Translate.T(star().Line)
			end,
			ZIndex = 5,
		}),
		Heading.Rule({ Width = Layout.WIDTH - 60 }, { Position = UDim2.fromOffset(30, 346) }),
		-- The promise, made again for each opening: it plays that one's own fill.
		vide.values(function(): { Types.TOpening | { any } }
			return { state.Opening() or REST }
		end, function(one: any): Frame
			local isResting = one == REST
			local rarity = if isResting then "" else one.Best.Item.Rarity
			local isWon = not isResting and (rarity == "Legendary" or one.After.Stars < one.Before.Stars)
			return Path.Build({
				Width = Layout.WIDTH - 60,
				Since = function(): number
					return if isResting then -1 else state.Now() - one.PressedAt
				end,
				Had = if not isTopped then 0 elseif isResting then state.Save().Stars else one.Before.Stars,
				Before = if isResting then 0 else one.Before.Fill,
				Filled = function(): number
					return state.Save().Fill
				end,
				Of = BoxesCore.BAR,
				-- Once the panel is back and still.
				WonAt = if isWon then one.BackAt + 0.55 else nil,
				Prize = if isTopped then items[1] else nil,
			}, { Position = UDim2.fromOffset(30, 356) })
		end),
	})
	local odds = Kept.Part(function()
		return Parts.Odds(function()
			local shares: { [string]: number } = {}
			for index, chance in state.Chances() do
				local rarity = items[index].Rarity
				shares[rarity] = (shares[rarity] or 0) + chance * 100
			end
			for _, tier in tiers do
				shares[tier] = shares[tier] or 0
			end
			return shares
		end, Layout.WIDTH, { Position = UDim2.fromOffset(0, Layout.STAR_HEIGHT + Layout.ODDS_GAP) }, tiers)
	end)

	-- ---- What is in it
	-- One won by itself comes home to its card.
	local landed = derive(function(): number
		local one = state.Opening()
		if not one or one.IsDealt or one.IsBroken then return 0 end
		return Parts.Struck(t(), one.DoneAt, 0.45)
	end)
	local function prizeCard(index: number, piece: any): Frame
		local accent = Theme.Rarities[piece.Rarity].Accent
		local has = derive(function(): boolean
			return state.Owned()[index] == true
		end)
		local flash = function(): number
			local one = state.Opening()
			return if one and one.Best.Place == index then landed() else 0
		end
		local at, size = cardAt(index, isTopped)
		local isTop = isTopped and index == 1
		local middleY = (size.Y - Layout.BAND) / 2 + 2
		local side = (if isTop then 106 else 84) * Parts.WIDE
		-- The Mythic's: the set, and the three pieces it is.
		local three = {}
		if isTop then
			for place, part in view.Pieces do
				three[place] = Parts.Picture(part, {
					Name = part.Name,
					AnchorPoint = CENTRE,
					Position = UDim2.fromOffset(188 + (place - 1) * 76, middleY + 2),
					Size = UDim2.fromOffset(68, 68),
					ZIndex = 4,
				})
			end
		end
		return Components.Card({
			Accent = accent,
			Tint = 0.35,
			Band = Layout.BAND,
			GlowTransparency = function()
				return 0.8 - 0.7 * flash()
			end,
		}, {
			Name = piece.Name,
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(at.X, at.Y),
			Size = UDim2.fromOffset(size.X, size.Y),
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return 1 + 0.26 * flash()
				end,
			}),
			Parts.Picture(piece, {
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(if isTop then 76 else size.X / 2, middleY),
				Size = UDim2.fromOffset(side, side),
				ZIndex = 4,
			}),
			three,
			Lettered.Words({
				Name = "Chance",
				AnchorPoint = CENTRE,
				Position = UDim2.new(0.5, 0, 1, -Layout.BAND / 2 - 1),
				Text = function()
					return Parts.Chance((state.Chances()[index] or 0) * 100)
				end,
				IsVerbatim = true,
				Size = 22,
				Color = accent,
				ZIndex = 5,
			}),
			Lettered.Picture({
				Name = "Tick",
				Picture = EIcons.Check,
				Longest = 28,
				LetterSize = 24,
				Weight = Lettered.GLYPH_WEIGHT,
				Color = Palette.Green,
				AnchorPoint = CENTRE,
				Position = UDim2.new(1, -20, 0, 20),
				Visible = has,
				ZIndex = 6,
			}),
		})
	end
	-- A turn each (Kept.Part), as the odds and the row's pieces: whole, the page was 170 ms of a phone's frame.
	local cards = table.create(#items)
	for index, piece in items do
		cards[index] = Kept.Part(function(): Frame
			return prizeCard(index, piece)
		end)
	end
	local right = Components.Panel({ Tall = true, Brackets = true }, {
		Name = "Right",
		Size = UDim2.fromScale(1, 1),
		Heading.Title("Section", { Text = string.upper(view.Box.Name) }, { Position = UDim2.fromOffset(22, 34) }),
		Heading.Info({
			Text = function()
				local yours = 0
				for _ in state.Owned() do
					yours += 1
				end
				return Translate.F("{owned} / {total} YOURS", { owned = yours, total = #items })
			end,
		}, { Position = UDim2.fromOffset(Layout.WIDTH - 22, 34) }),
		cards,
		create("TextLabel")({
			Name = "Again",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(Layout.WIDTH / 2, 716),
			Size = UDim2.fromOffset(Layout.WIDTH - 30, 28),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.DisplayBold,
			TextSize = 20,
			TextColor3 = Palette.White,
			Text = "ONE YOU HAVE PAYS GEMS BACK",
			Visible = function()
				return wearing() <= 0
			end,
			ZIndex = 5,
		}),
		Parts.Button({
			Name = "Wear",
			Word = "WEAR IT",
			Kind = "Gold",
			Center = Vector2.new(Layout.WIDTH / 2, 711),
			Size = Layout.WEAR_PANEL,
			TextSize = 28,
			Grown = wearing,
			Pop = none,
			ZIndex = 6,
			Activated = actions.Wear,
		}),
	})
	-- Where a prize's picture is on its card, on the page.
	local function homeOf(place: number): Vector2
		local home = Vector2.new(Layout.RIGHT, Layout.PANEL_Y)
			+ cardAt(place, isTopped)
			- Vector2.new(0, Layout.BAND / 2)
		return if isTopped and place == 1 then home - Vector2.new(Layout.CARD_TOP.X / 2 - 76, 0) else home
	end
	local function side(name: string, x: number, travel: number, panels: { any }): Frame
		return create("Frame")({
			Name = name,
			Position = function()
				return UDim2.fromOffset(x + math.round(travel * math.max(away(), 1 - into())), Layout.PANEL_Y)
			end,
			Size = UDim2.fromOffset(Layout.WIDTH, Layout.PANEL_HEIGHT),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Components.FadeGroup(name, function(): number
				return (1 - away()) * into()
			end, { Size = UDim2.fromScale(1, 1) }, panels),
		})
	end

	-- ---- The buttons
	-- FEED IT and what stands beside it go with the press and come back to the very same places.
	local rowGrown = derive(function(): number
		local one = state.Opening()
		if not one then return into() end
		if t() < one.BackAt then return 1 - Motion.Accelerate(Progress(t(), 0.02, 0.16)) end
		return Motion.Decelerate(Progress(t(), one.BackAt + 0.1, 0.3)) * into()
	end)
	local isRowOut = derive(function(): boolean
		return rowGrown() > 0.06
	end)
	local fed = function(): number
		local one = state.Opening()
		return if one then Parts.Struck(t(), 0, 0.3) else 0
	end

	-- How many at once: the daily spins' own dropdown, each count with its price in Gems.
	local function counts(): Frame
		local rect = Layout.COUNT
		local middleAt = Vector2.new(rect.Min.X + rect.Width / 2, rect.Min.Y + rect.Height / 2)
		local canPay = function(many: number): boolean
			return state.Snacks() > 0 or (not state.IsRestricted() and state.Gems() >= view.Box.Price * many)
		end
		local pieces = countPicker.Build({
			Rect = rect,
			Caption = "FEED",
			Options = BoxesCore.COUNTS,
			Picked = state.Count,
			IsOpen = state.IsMenuOpen,
			MenuAt = state.MenuAt,
			Now = state.Now,
			IsLive = function(): boolean
				return canPay(state.Count())
			end,
			IsReachable = canPay,
			Price = function(many: number): any
				return if state.IsRestricted() or state.Snacks() > 0 then nil else view.Box.Price * many
			end,
			Currency = "Gems",
			SetOpen = actions.SetMenu,
			Pick = actions.Pick,
		})
		return create("Frame")({
			Name = "Counts",
			AnchorPoint = middleAt / Vector2.new(1920, 1080),
			Position = UDim2.fromOffset(middleAt.X, middleAt.Y),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			Visible = isRowOut,
			-- Its menu opens over the ten.
			ZIndex = 40,
			create("UIScale")({
				Scale = function()
					return math.max(0.01, rowGrown())
				end,
			}),
			pieces,
		}) :: Frame
	end

	-- The skip pass: the wave's own skip arrows on a plate as tall as the dropdown. Under them what it is now: its
	-- price while it is not owned, then ON (green, ringed) or OFF. Not there for whoever may not buy it.
	local function skipPass(): TextButton
		local hand = Hand.React("Operate")
		local function content(isLit: boolean): { Instance }
			local color = if isLit
				then Components.SlabColor("Go")
				elseif state.HasSkip() then Palette.Lavender
				else Palette.White
			return {
				Hand.WashLayer(hand, 3, 4),
				Lettered.Picture({
					Name = "Arrows",
					Picture = EIcons.Skip,
					Longest = Layout.SKIP_ICON,
					LetterSize = 34,
					Color = color,
					IsLetter = true,
					AnchorPoint = CENTRE,
					Position = UDim2.new(0.5, 0, 0, 34),
					ZIndex = 5,
				}),
				if state.HasSkip()
					then Lettered.Words({
						Name = "State",
						AnchorPoint = CENTRE,
						Position = UDim2.new(0.5, 0, 0, 69),
						Text = if isLit then "ON" else "OFF",
						Size = Layout.SKIP_TEXT,
						Color = color,
						MaxWidth = Layout.SKIP_SIZE - 12,
						ZIndex = 5,
					})
					else create("Frame")({
						Name = "Robux",
						AnchorPoint = CENTRE,
						Position = UDim2.new(0.5, 0, 0, 69),
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.SKIP_TEXT),
						BackgroundTransparency = 1,
						ZIndex = 5,
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							VerticalAlignment = Enum.VerticalAlignment.Center,
							Padding = UDim.new(0, 5),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Components.Icon("Robux", {
							LayoutOrder = 1,
							Size = Components.GlyphBox(20),
							ImageColor3 = Palette.Gold,
							ZIndex = 5,
						}),
						Lettered.Words({
							LayoutOrder = 2,
							Text = function(): string
								return tostring(state.SkipPrice())
							end,
							IsVerbatim = true,
							Size = Layout.SKIP_TEXT,
							Color = Palette.Gold,
							ZIndex = 5,
						}),
					}),
			}
		end
		local function plain(): Frame
			return Components.DarkPlate(
				{ Brackets = hand.Rise },
				{ Name = "Plate", Size = UDim2.fromScale(1, 1), content(false) }
			)
		end
		return Components.Button({
			Name = "AutoSkip",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(Layout.SKIP.X, Layout.SKIP.Y),
			Size = UDim2.fromOffset(Layout.SKIP_SIZE, Layout.SKIP_SIZE),
			BackgroundTransparency = 1,
			ZIndex = 9,
			Visible = function(): boolean
				return isRowOut() and (state.HasSkip() or state.IsSkipSold())
			end,
			Activated = function()
				hand.Commit()
				actions.TurnSkip()
			end,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return math.max(0.01, rowGrown() * hand.Scale())
				end,
			}),
			vide.switch(derive(function(): string
				if not state.HasSkip() then return "Sold" end
				return if state.IsSkipOn() then "On" else "Off"
			end))({
				On = function()
					return Components.Slab({
						Kind = "Go",
						Brackets = true,
						BracketsClosed = function()
							return true
						end,
					}, { Name = "Plate", Size = UDim2.fromScale(1, 1), content(true) })
				end,
				Off = function()
					return plain()
				end,
				-- (Reading `hand` keeps it its own closure: one shared by two cases is one component to vide.switch.)
				Sold = function()
					return if hand then plain() else nil
				end,
			}),
			-- Its name, under the hand.
			Components.Tag({ Accent = Palette.Pink, Text = "AUTO SKIP", Height = 36, TextSize = 24 }, {
				Name = "Tip",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, -16),
				ZIndex = 9,
				Visible = function()
					return hand.Rise() > 0.05
				end,
				create("UIScale")({
					Scale = function()
						return math.max(0.01, hand.Rise())
					end,
				}),
			}),
		}) :: TextButton
	end

	return create("Frame")({
		Name = "Page",
		AnchorPoint = CENTRE,
		Position = function()
			local one = state.Opening()
			return UDim2.new(0.5, 0, 0.5, if one then math.round(Opening.Jolt(one, t())) else 0)
		end,
		Size = UDim2.fromOffset(1920, 1080),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = state.Scale }),
		side("Left", Layout.LEFT, -80, { left, odds }),
		side("Right", Layout.RIGHT, 80, { right }),
		Parts.Button({
			Name = "Feed",
			Word = function(): string
				if state.IsComplete() then return Translate.T("ALL YOURS") end
				if state.IsRestricted() and state.Snacks() <= 0 then return Translate.T("NO SNACKS LEFT") end
				return Translate.T("FEED IT")
			end,
			Kind = "Go",
			After = Snacks.Price({
				Count = state.Count,
				Held = state.Snacks,
				Price = view.Box.Price,
				Size = 40,
				IsShown = function(): boolean
					return not state.IsComplete() and not (state.IsRestricted() and state.Snacks() <= 0)
				end,
			}),
			Center = Layout.OPEN,
			Size = Layout.OPEN_SIZE,
			TextSize = 40,
			Grown = rowGrown,
			Pop = function(): number
				-- Pressed, and shaken when it is refused.
				return 0.12 * Parts.Struck(t(), 0, 0.2) - 0.06 * Parts.Struck(state.Now(), state.RefusedAt(), 0.25)
			end,
			ZIndex = 9,
			Activated = actions.Feed,
		}),
		-- Free snacks alone work for them, so with none left they are told where those are.
		vide.show(function(): boolean
			return state.IsRestricted() and state.Snacks() <= 0 and not state.IsComplete()
		end, function()
			return create("TextLabel")({
				Name = "Earned",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(Layout.OPEN.X, Layout.EARNED_Y),
				Size = UDim2.fromOffset(660, 64),
				BackgroundTransparency = 1,
				FontFace = Sentence.Font,
				TextSize = Sentence.SIZE,
				TextColor3 = Sentence.Color,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Bottom,
				TextTransparency = function()
					return 1 - math.clamp(rowGrown(), 0, 1)
				end,
				Text = "Levels, daily rewards, spins and missions give you snacks.",
				ZIndex = 9,
				create("UIStroke")({
					Color = Palette.Ink,
					Thickness = 2,
					Transparency = function()
						return 1 - math.clamp(rowGrown(), 0, 1)
					end,
				}),
			})
		end),
		Components.FadeGroup("Counters", into, { Size = UDim2.fromScale(1, 1), ZIndex = 20 }, {
			Snacks.Gems(state.Gems, function(): number
				local one = state.Opening()
				return if one and one.Gems > 0 then fed() else 0
			end),
			Snacks.Pill(state.Snacks, function(): number
				local one = state.Opening()
				return if one and one.Snacks > 0 then fed() else 0
			end),
			Snacks.Plus(false, function()
				actions.Shop(false)
			end),
			vide.show(state.IsSnackSold, function()
				return Snacks.Plus(true, function()
					actions.Shop(true)
				end)
			end),
		}),
		Kept.Part(skipPass),
		Kept.Part(counts),
		vide.values(function(): { Types.TOpening }
			local one = state.Opening()
			return if one then { one } else {}
		end, function(one: Types.TOpening): Frame
			return Opening.Build(state, actions, view, one, homeOf)
		end),
		-- Several stay on the table with the way out under them.
		ExitButton.Build(function(): number
			local one = state.Opening()
			local gone = if one then Parts.Away(t(), 0.05, one.BackAt, 0.4) else 0
			return math.max(gone, 1 - into())
		end, function()
			if not isBusy() then actions.Close() end
		end),
	}) :: Frame
end

return table.freeze(Screen)
