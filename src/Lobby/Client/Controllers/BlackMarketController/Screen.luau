--!nonstrict
-- The WEB OF FORTUNE screen (PlanBlackMarket.md section 6). STOCK: the six cocoons as a row of cards along the bottom,
-- each with its weapon, its price in shards against what the player holds and BUY or OWNED. ALL: every weapon sold
-- only here in the same band (All), for Robux whether it hangs in a cocoon or not. Over them the sign with the time to
-- the next six (Sign) at the left, the tabs, and RESTOCK with its odds at the right; the middle is left to the lair,
-- where the card under the hand is the cocoon pulled out. No dim: the world behind it is the show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local OddsPanel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OddsPanel)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local All = require(script.Parent.All)
local OwnedPlate = require(script.Parent.OwnedPlate)
local ShowTiming = require(script.Parent.Timing)
local Sign = require(script.Parent.Sign)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Timing = ScreenMotion.Timing

local Screen = {}

Screen.DESIGN = Vector2.new(1920, 1080)

local Layout = table.freeze({
	-- The header's row, raised to just under the top bar (panelTop). Its ends are the cards' own: the sign and the
	-- first card share one left edge, RESTOCK, its odds and the last card one right edge.
	HEADER_Y = 150,
	LEFT = 66,
	RIGHT = 1854,
	-- The cards: six along the bottom, ending where every screen's panel does (940). A card only picks, so it is
	-- Operate (peak 1.05): its brackets reach 139 x 0.05 + 8 x 1.05 = 15 toward a neighbour standing 6 off at rest,
	-- so the gap is 24 (UI.md, "Brackets, picked and side by side"), the row as wide as it was. The BUY slab stands as
	-- far off the card's bottom as off its sides (19), so its brackets clear the card's lip.
	CARD = Vector2.new(278, 404),
	CARD_GAP = 24,
	CARDS_BOTTOM = 940,
	PICTURE = Vector2.new(204, 204),
	PICTURE_Y = 110,
	TAG_HEIGHT = 30,
	TAG_TEXT = 20,
	NAME_Y = 178,
	NAME_TEXT = 28,
	COST_Y = 222,
	COST_ROW = 34,
	-- A price row's inset from the card's sides: its shard's picture has air of its own, so it lines up with the tags
	-- at 14, and the type's word keeps the 126 px the longest (EXPLOSIVE) fits in.
	COST_INSET = 10,
	COST_TEXT = 22,
	KIND_TEXT = 20,
	-- The room a price's held / asked takes at the row's right end: its longest is 9.9K/9.9K.
	COUNT_WIDTH = 98,
	SHARD = 28,
	SLAB = Vector2.new(240, 54),
	SLAB_Y = 358,
	SLAB_TEXT = 28,
	OWNED_TEXT = 24,
	RESTOCK = Vector2.new(388, 66),
	RESTOCK_TEXT = 28,
	-- Between RESTOCK and its odds: its brackets at a press and the panel's own both fit in it.
	ODDS_GAP = 32,
	ROBUX = 26,
	-- The tabs stand in the header's row, in its middle: a tab's middle from the bar's own top.
	TAB_MIDDLE = TabBar.Layout.TAB_Y + TabBar.Layout.TAB_SIZE.Y / 2,
	-- A card not picked while a sale plays: this much gone, and this far down.
	HUSH = 0.82,
	HUSH_DROP = 36,
})
local TABS = table.freeze({
	table.freeze({ Word = "STOCK", Glyph = EIcons.Shard }),
	table.freeze({ Word = "ALL", Glyph = EIcons.ShoppingBag }),
})
-- The tabs leave over the top while a sale's show plays, as the header fades.
local HUSH_LIFT = 260
-- The header's rise to just under the top bar.
local lift = panelTop.Lift(Layout.HEADER_Y - 40)

local function Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		props,
	})
end

-- A count of shards in the room a card's row has: whole to 999, then 1.2K.
local function short(amount: number): string
	if amount < 1000 then return tostring(amount) end
	return string.format("%.1fK", math.floor(amount / 100) / 10)
end

-- 0 to 1: how far a sale's show has the cards stood aside (in over 0.25 s, back as the weapon flies to its buyer).
local function hushOf(state: Types.TState): () -> number
	return derive(function(): number
		local since = state.Now() - state.SoldAt()
		if since < 0 or since > ShowTiming.SALE + 0.4 then return 0 end
		return Motion.Out(Progress(since, 0, 0.25)) * (1 - Motion.Out(Progress(since, ShowTiming.SALE - 0.15, 0.4)))
	end)
end

-- One type of shards a price asks for: its shard in the type's colour, the type's word, held / asked.
local function costRow(state: Types.TState, cost: BlackMarketCore.TCost, y: number, isOwned: () -> boolean): Frame
	local held = derive(function(): number
		return state.Energy()[cost.Shard.Id] or 0
	end)
	-- The count rolls down as a buy spends it.
	local count = Hand.Spring(held, 0.35)
	local isEnough = function(): boolean
		return held() >= cost.Amount
	end

	return create("Frame")({
		Name = `Cost{cost.Shard.Id}`,
		Position = UDim2.fromOffset(Layout.COST_INSET, y),
		Size = UDim2.fromOffset(Layout.CARD.X - 2 * Layout.COST_INSET, Layout.COST_ROW),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Components.Picture(EIcons.Shard, {
			Name = "Shard",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = Components.PictureBox(Layout.SHARD),
			ImageColor3 = cost.Shard.Color,
			ZIndex = 4,
		}),
		Label({
			Name = "Kind",
			Position = UDim2.fromOffset(Layout.SHARD + 6, 0),
			Size = UDim2.new(1, -(Layout.SHARD + 6 + Layout.COUNT_WIDTH), 1, 0),
			TextSize = Layout.KIND_TEXT,
			TextColor3 = Palette.Lavender,
			Text = PotionsCore.ShardWord(cost.Shard),
		}),
		Label({
			Name = "Count",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, Layout.COUNT_WIDTH, 1, 0),
			TextSize = Layout.COST_TEXT,
			TextXAlignment = Enum.TextXAlignment.Right,
			AutoLocalize = false,
			RichText = true,
			TextColor3 = function()
				if isOwned() then return Palette.Lavender end
				return if isEnough() then Palette.Green else Palette.White
			end,
			Text = function()
				return `{short(math.round(count()))}<font transparency="0.45">/{short(cost.Amount)}</font>`
			end,
		}),
	})
end

-- The card of the cocoon `index` holding `gun`.
local function card(
	state: Types.TState,
	actions: Types.TActions,
	index: number,
	gun: TData.TGun,
	hush: () -> number
): Instance
	local rarity = Theme.Rarities[gun.Rarity]
	local costs = BlackMarketCore.PriceOf(gun) or {}
	local isOwned = derive(function(): boolean
		return state.Levels()[gun.Id] ~= nil
	end)
	local canPay = derive(function(): boolean
		local energy = state.Energy()
		for _, cost in costs do
			if (energy[cost.Shard.Id] or 0) < cost.Amount then return false end
		end
		return true
	end)
	local isPicked = function(): boolean
		return state.Picked() == index
	end
	local isSelling = function(): boolean
		return state.SoldGun() == gun.Id and hush() > 0
	end
	local isLive = function(): boolean
		return not isOwned() and canPay() and state.Pending() == 0 and hush() == 0
	end
	local hand = Hand.React("Operate", function(): boolean
		return hush() == 0
	end)
	local buyHand = Hand.React("Operate", isLive)
	local elapsed = derive(function(): number
		return math.min(state.Now() - math.max(state.ToggledAt(), state.DealtAt()), Timing.SETTLED)
	end)
	local dealt = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), ScreenMotion.Deal(0, 1, index))
	end)
	local shake = derive(function(): number
		if state.Refused() ~= index then return 0 end
		local since = state.Now() - state.RefusedAt()
		if since < 0 or since > 0.4 then return 0 end
		return math.sin(since * 48) * 9 * (1 - since / 0.4)
	end)
	-- OWNED lands once a sale's show has handed the weapon over; a weapon owned before the screen saw it wears it
	-- from the start.
	local stampedAt = derive(function(): number?
		if not isOwned() then return nil end
		if state.SoldGun() == gun.Id then return state.SoldAt() + ShowTiming.SALE - 0.1 end
		return -math.huge
	end)
	local fall, struck = Stamp.FromMoment(state.Now, stampedAt)
	local dim = Hand.Spring(function(): number
		return if isOwned() and fall() >= 1 then 1 else 0
	end, 0.3)
	local total = #costs * Layout.COST_ROW
	local costTop = Layout.COST_Y + (3 * Layout.COST_ROW - total) / 2

	local rows = {}
	for at, cost in costs do
		rows[at] = costRow(state, cost, costTop + (at - 1) * Layout.COST_ROW, isOwned)
	end

	return Components.Button({
		Name = `Card{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			-- The cards not being sold step down out of the lair's way while she cuts the cocoon.
			local aside = if isSelling() then 0 else hush()
			return UDim2.fromOffset(
				Layout.CARD.X / 2 + math.round(shake()),
				Layout.CARD.Y / 2 + math.round(Layout.HUSH_DROP * aside)
			)
		end,
		Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Activated = function()
			actions.Pick(index)
		end,
		MouseEnter = function()
			actions.Pick(index)
		end,
		SelectionGained = function()
			actions.Pick(index)
		end,
		MouseLeave = function()
			actions.Leave(index)
		end,
		SelectionLost = function()
			actions.Leave(index)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				-- The card picked says so by its closed brackets and its light, never by growing over its neighbours.
				return math.max(dealt(), 0.001) * hand.Scale()
			end,
		}),
		Components.FadeGroup("Fade", function(): number
			return 1 - Layout.HUSH * (if isSelling() then 0.35 else 1) * hush()
		end, { Size = UDim2.fromScale(1, 1) }, {
			Components.Card({
				Accent = rarity.Accent,
				Tint = 0.3,
				Brackets = hand.Rise,
				BracketsClosed = isPicked,
				GlowTransparency = function()
					return if isPicked() then 0.4 else 0.78 - 0.25 * hand.Light()
				end,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 6, 2),
				Components.Tag({
					Accent = rarity.Accent,
					Text = rarity.Text,
					IsInk = rarity.IsInk,
					Height = Layout.TAG_HEIGHT,
					TextSize = Layout.TAG_TEXT,
				}, { Name = "Rarity", Position = UDim2.fromOffset(14, 14), ZIndex = 5 }),
				Components.Tag({
					Accent = Palette.Steel,
					Text = `TIER {gun.Tier}`,
					IsInk = true,
					IsQuiet = true,
					Height = Layout.TAG_HEIGHT,
					TextSize = Layout.TAG_TEXT,
				}, {
					Name = "Tier",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -14, 0, 14),
					ZIndex = 5,
				}),
				GunPicture.Gun(function()
					return gun
				end, {
					Rotation = GunPicture.CARD_TILT,
					Transparency = function()
						return 0.45 * dim()
					end,
				}, {
					Name = "Gun",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.PICTURE_Y),
					Size = UDim2.fromOffset(Layout.PICTURE.X, Layout.PICTURE.Y),
					ZIndex = 3,
				}),
				Label({
					Name = "Name",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.NAME_Y),
					Size = UDim2.fromOffset(Layout.CARD.X - 24, Layout.NAME_TEXT + 6),
					TextSize = Layout.NAME_TEXT,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextScaled = #gun.Name > 14,
					TextColor3 = function()
						return Palette.White:Lerp(Palette.Lavender, dim())
					end,
					Text = string.upper(gun.Name),
				}),
				rows,
				Components.Button({
					Name = "Buy",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.SLAB_Y),
					Size = UDim2.fromOffset(Layout.SLAB.X, Layout.SLAB.Y),
					BackgroundTransparency = 1,
					ZIndex = 5,
					Visible = function()
						return not isOwned() or fall() < 1
					end,
					Activated = function()
						if isLive() then buyHand.Commit() end
						actions.Buy(index)
					end,
					buyHand.Events,
					create("UIScale")({ Scale = buyHand.Scale }),
					Components.Slab({
						Kind = function()
							return if not isOwned() and canPay() then "Go" else "Off"
						end,
						Brackets = buyHand.Rise,
						GlowTransparency = function()
							return if isLive() then 0.6 - 0.3 * buyHand.Light() else 0.85
						end,
					}, {
						Name = "Slab",
						Size = UDim2.fromScale(1, 1),
						Hand.WashLayer(buyHand, 3, 3),
						Label({
							Name = "Word",
							Size = UDim2.fromScale(1, 1),
							TextSize = Layout.SLAB_TEXT,
							TextXAlignment = Enum.TextXAlignment.Center,
							TextColor3 = function()
								return if not isOwned() and canPay() then Palette.White else Palette.Lavender
							end,
							Text = function()
								if state.Pending() == gun.Id or isSelling() then return "SOLD" end
								return if canPay() then "BUY" else "NOT ENOUGH"
							end,
						}),
					}),
				}),
				OwnedPlate.Build(Layout.SLAB, Layout.OWNED_TEXT, fall, struck, {
					Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.SLAB_Y),
				}),
			}),
		}),
	})
end

-- The header's right end: the RESTOCK slab with its price and, under it, a panel of every rarity's odds in each cocoon
-- it rolls. Only for a player it is offered to (the server's word: paid random items allowed, the pool not all owned).
local function restock(state: Types.TState, actions: Types.TActions, shown: () -> number): Instance
	local hand = Hand.React("Operate", function(): boolean
		return state.CanRestock()
	end)
	-- The owned weapons by Name, as the Core's odds want them.
	local each = derive(function(): { [number]: number }
		local owned = {}
		local levels = state.Levels()
		for _, gun in BlackMarketCore.Pool do
			if levels[gun.Id] then owned[gun.Name] = 1 end
		end
		return BlackMarketCore.Odds(owned).Each
	end)
	local outcomes: { OddsPanel.TOutcome } = {}
	for rarity = ERarities.Mythic, ERarities.Uncommon, -1 do
		local look = Theme.RaritiesByNumber[rarity]
		table.insert(outcomes, {
			Text = look.Text,
			Accent = look.Accent,
			IsInk = look.IsInk,
			Share = function(): number
				return each()[rarity] or 0
			end,
			-- A restock never rolls a weapon already held.
			Gone = "ALL OWNED",
		})
	end

	return create("Frame")({
		Name = "Restock",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.RIGHT, Layout.HEADER_Y - lift())
		end,
		Size = UDim2.fromOffset(Layout.RESTOCK.X, Layout.RESTOCK.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Visible = function()
			return state.CanRestock() and shown() > 0.01
		end,
		Components.Button({
			Name = "Button",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Activated = function()
				hand.Commit()
				actions.Restock()
			end,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return hand.Scale() * math.max(shown(), 0.001)
				end,
			}),
			Components.Slab({
				Kind = "Violet",
				Brackets = hand.Rise,
				GlowTransparency = function()
					return 0.6 - 0.3 * hand.Light()
				end,
			}, {
				Name = "Slab",
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 3, 3),
				create("Frame")({
					Name = "Row",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 12),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Label({
						Name = "Word",
						LayoutOrder = 1,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.RESTOCK_TEXT + 4),
						TextSize = Layout.RESTOCK_TEXT,
						Text = "RESTOCK",
					}),
					Components.Icon("Robux", {
						Name = "Robux",
						LayoutOrder = 2,
						Size = Components.GlyphBox(Layout.ROBUX),
						ImageColor3 = Palette.White,
					}),
					Label({
						Name = "Price",
						LayoutOrder = 3,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.RESTOCK_TEXT + 4),
						TextSize = Layout.RESTOCK_TEXT,
						AutoLocalize = false,
						Text = tostring(BlackMarketCore.RESTOCK_PRICE),
					}),
				}),
			}),
		}),
		OddsPanel.Build({
			Title = "EACH COCOON HOLDS",
			Outcomes = outcomes,
			Width = Layout.RESTOCK.X,
			Shown = shown,
		}, {
			Position = UDim2.new(0, 0, 1, Layout.ODDS_GAP),
			ZIndex = 4,
		}),
	})
end

function Screen.Build(state: Types.TState, actions: Types.TActions): { any }
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local hush = hushOf(state)
	-- The header stands aside with the cards while a sale plays; the screen's own fade is the group's round it all.
	local headerShown = derive(function(): number
		return 1 - hush()
	end)
	local isStock = derive(function(): boolean
		return state.Tab() == 1
	end)
	local stockShown = derive(function(): number
		return if isStock() then headerShown() else 0
	end)

	local slots = {}
	for index = 1, BlackMarketCore.COCOONS do
		slots[index] = create("Frame")({
			Name = `Slot{index}`,
			Position = UDim2.fromOffset(
				Layout.LEFT + (index - 1) * (Layout.CARD.X + Layout.CARD_GAP),
				Layout.CARDS_BOTTOM - Layout.CARD.Y
			),
			Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
			BackgroundTransparency = 1,
			ZIndex = 3,
			-- Built again when the cocoon holds another weapon (a restock), never for a number on it changing.
			function()
				local gun = state.Stock()[index]
				if not gun then return nil end
				return vide.untrack(function()
					return card(state, actions, index, gun, hush)
				end)
			end,
		})
	end

	return {
		-- A shade behind the cards and the header, so words read over the lair: no dim over her.
		create("Frame")({
			Name = "Shade",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 200),
			Size = UDim2.new(4, 0, 0, 900),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				return 1 - 0.85 * shown() * (1 - 0.6 * hush())
			end,
			create("UIGradient")({
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.45, 0.25),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		}),
		-- One fade and one lift for everything on the screen, as every other goes: the cards and the tabs only grow in,
		-- so with no group round them they stood there until the screen was gone.
		Components.FadeGroup("Market", shown, {
			Position = function()
				return UDim2.fromOffset(0, math.round(drop()))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		}, {
			Sign.Build(state, Layout.RESTOCK.X, elapsed, headerShown, {
				Position = function()
					return UDim2.fromOffset(Layout.LEFT, Layout.HEADER_Y - Layout.RESTOCK.Y / 2 - lift())
				end,
				ZIndex = 4,
			}),
			restock(state, actions, stockShown),
			-- Standing before her; anywhere else the ALL page is all there is.
			vide.show(function()
				return not state.IsAway()
			end, function()
				return TabBar.Build({
					Tabs = TABS,
					Picked = state.Tab,
					PickedAt = state.TabAt,
					Pick = actions.PickTab,
					IsOpen = state.IsOpen,
					OpenedAt = state.ToggledAt,
					Now = state.Now,
					Elapsed = elapsed,
					Origin = function(): Vector2
						return Vector2.new(0, Layout.HEADER_Y - lift() - Layout.TAB_MIDDLE - HUSH_LIFT * hush())
					end,
					Width = Screen.DESIGN.X,
					Centered = true,
					IsLive = function(): boolean
						return hush() == 0
					end,
				})
			end),
			create("Frame")({
				Name = "Stock",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = isStock,
				ZIndex = 3,
				slots,
			}),
			vide.show(function()
				return not isStock()
			end, function()
				return All.Build(state, actions, Layout.CARDS_BOTTOM)
			end),
		}),
		Components.Exit(
			derive(function(): number
				return math.max(ScreenMotion.Gone(state.IsOpen(), elapsed()), hush())
			end),
			actions.Close,
			{
				Interactable = function()
					return hush() == 0
				end,
			}
		),
	}
end

return Screen
