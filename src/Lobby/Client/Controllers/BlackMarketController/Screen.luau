--!nonstrict
-- The WEB OF FORTUNE screen (PlanBlackMarket.md section 6). STOCK: the six cocoons as a row of cards along the bottom,
-- each with its weapon breaking out over its top, its name, its rarity and tier, its price in shards against what the
-- player holds and BUY or OWNED (dark once owned: OwnedPlate.Face); short, so she and the player she holds show over
-- them. ALL: every weapon sold only here in the same band (All), for Robux whether it hangs in a cocoon or not. Over
-- them the sign with the time to the next six (Sign) at the left, the tabs, and RESTOCK with its odds at the right; the
-- middle is left to the lair, where the card under the hand is the cocoon pulled out. No dim: the world behind it is
-- the show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local OddsPanel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OddsPanel)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local ShardParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ShardParts)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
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
local Progress = Motion.Progress
local Timing = ScreenMotion.Timing

local Screen = {}

Screen.DESIGN = Vector2.new(1920, 1080)
Screen.SCROLL_ROOM = All.SCROLL_ROOM

local Layout = table.freeze({
	-- The header's row, moved to just under the top bar (panelTop), up on a PC and down on a phone. Its ends are the cards' own: the sign and the
	-- first card share one left edge, RESTOCK, its odds and the last card one right edge.
	HEADER_Y = 150,
	LEFT = 66,
	RIGHT = 1854,
	-- The cards: six along the bottom, ending where every screen's panel does (940). A card only picks, so it is
	-- Operate (peak 1.05): its brackets reach 139 x 0.05 + 8 x 1.05 = 15 toward a neighbour standing 6 off at rest,
	-- so the gap is 24 (UI.md, "Brackets, picked and side by side"), the row as wide as it was. The BUY slab stands as
	-- far off the card's bottom as off its sides (19), so its brackets clear the card's lip.
	CARD = Vector2.new(278, 310),
	CARD_GAP = 24,
	CARDS_BOTTOM = 940,
	-- Its weapon in the standard box (GunPicture.FIT), centred on its top edge so it breaks out over it, and how far
	-- the card's fade reaches over the top for it; its name right under it, its rarity and tier as one tag under that
	-- (the user's pick of four, 2026-12-15).
	PICTURE_Y = 0,
	PICTURE_ROOM = 72,
	TAG_HEIGHT = 30,
	TAG_TEXT = 20,
	NAME_Y = 50,
	NAME_TEXT = 28,
	TAGS_Y = 88,
	COST_Y = 124,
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
	SLAB_Y = 263,
	SLAB_TEXT = 28,
	OWNED_TEXT = 24,
	RESTOCK = Vector2.new(388, 66),
	RESTOCK_TEXT = 28,
	-- Between RESTOCK and its odds: its brackets at a press and the panel's own both fit in it.
	ODDS_GAP = 32,
	ROBUX = 26,
	-- The tabs stand in the header's row, in its middle: a tab's middle from the bar's own top.
	TAB_MIDDLE = TabBar.Layout.TAB_Y + TabBar.Layout.TAB_SIZE.Y / 2,
	-- While a sale plays every card is gone, the one sold too (the user, 2026-12-16: the lair's show is the screen
	-- then), stepping this far down as it goes.
	HUSH_DROP = 36,
	-- A restock's old cards shrink and fade away over this, each as its cocoon goes up (Timing.REEL_GAP apart).
	LEAVE = 0.32,
})
local TABS = table.freeze({
	table.freeze({ Word = "STOCK", Glyph = EIcons.Shard }),
	table.freeze({ Word = "ALL", Glyph = EIcons.ShoppingBag }),
})
-- What is left of an owned card's price: it asks for nothing now.
local OWNED_FADE = 0.55
-- The rim round a card's weapon at rest (GunPicture.Gun's Rim): nearly solid.
local RIM_TRANSPARENCY = 0.05
-- The tabs leave over the top while a sale's show plays, as the header fades.
local HUSH_LIFT = 260
-- How long after a sale its show has the cards and the tabs stood aside.
local HUSH_SECONDS = ShowTiming.SOLD + 0.4
-- The header's rise to just under the top bar; negative, its drop out from under Roblox's buttons.
local rise = panelTop.Lift(Layout.HEADER_Y - 40)
local sink = panelTop.Drop(Layout.HEADER_Y - Layout.RESTOCK.Y / 2)
local function lift(): number
	return rise() - sink()
end

-- Whether a sale's show has the cards and the tabs stood aside at `now` (UiClock): nothing on the screen is pressed.
function Screen.IsHushed(state: Types.TState, now: number): boolean
	local since = now - state.SoldAt()
	return since >= 0 and since <= HUSH_SECONDS
end

-- 0 to 1: how far a sale's show has the cards stood aside (in over 0.25 s, back once the weapon has been held up).
local function hushOf(state: Types.TState): () -> number
	return derive(function(): number
		local since = state.Now() - state.SoldAt()
		if since < 0 or since > HUSH_SECONDS then return 0 end
		return Motion.Out(Progress(since, 0, 0.25)) * (1 - Motion.Out(Progress(since, ShowTiming.SOLD - 0.15, 0.4)))
	end)
end

-- One type of shards a price asks for: its shard in the type's colour, the type's word, held / asked.
local function costRow(
	state: Types.TState,
	cost: BlackMarketCore.TCost,
	y: number,
	isOwned: () -> boolean,
	dim: () -> number
): Frame
	local held = derive(function(): number
		return state.Energy()[cost.Shard.Id] or 0
	end)
	-- The count rolls down as a buy spends it.
	local count = Hand.Spring(held, 0.35)
	local isEnough = function(): boolean
		return held() >= cost.Amount
	end
	local faded = function(): number
		return OWNED_FADE * dim()
	end

	return create("Frame")({
		Name = `Cost{cost.Shard.Id}`,
		Position = UDim2.fromOffset(Layout.COST_INSET, y),
		Size = UDim2.fromOffset(Layout.CARD.X - 2 * Layout.COST_INSET, Layout.COST_ROW),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Lettered.Picture({
			Name = "Shard",
			Picture = cost.Shard.Icon,
			Longest = Layout.SHARD,
			LetterSize = Layout.COST_TEXT,
			Color = cost.Shard.Color,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			ImageTransparency = faded,
			ZIndex = 4,
		}),
		Lettered.Words({
			Name = "Kind",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Layout.SHARD + 6, 0.5, 0),
			Size = Layout.KIND_TEXT,
			MaxWidth = Layout.CARD.X - 2 * Layout.COST_INSET - Layout.SHARD - 6 - Layout.COUNT_WIDTH,
			Color = cost.Shard.Color,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = faded,
			Text = PotionsCore.ShardWord(cost.Shard),
			ZIndex = 4,
		}),
		-- Held, then what is asked in lavender.
		create("Frame")({
			Name = "Count",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, Layout.COUNT_WIDTH, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Lettered.Words({
				LayoutOrder = 1,
				Size = Layout.COST_TEXT,
				Color = function(): Color3
					if isOwned() then return Palette.Lavender end
					return if isEnough() then Palette.Green else Palette.Gold
				end,
				TextTransparency = faded,
				IsVerbatim = true,
				Text = function()
					return ShardParts.Count(math.round(count()))
				end,
				ZIndex = 4,
			}),
			Lettered.Words({
				LayoutOrder = 2,
				Size = Layout.COST_TEXT,
				Color = Palette.Lavender,
				TextTransparency = faded,
				IsVerbatim = true,
				Text = `/{ShardParts.Count(cost.Amount)}`,
				ZIndex = 4,
			}),
		}),
	})
end

-- What crowns a card: its weapon breaking out over its top, in the standard box with its even shadow and its rim in
-- the rarity's colour (UI.md, "Guns in the standard box"), and its rarity and tier as one tag under its name.
local function cardTop(rarity: any, gun: TData.TGun, dim: () -> number, wash: () -> number): { Instance }
	return {
		Components.TagPair({
			Accent = rarity.Accent,
			Text = rarity.Text,
			Kind = `TIER {gun.Tier}`,
			IsInk = rarity.IsInk,
			Height = Layout.TAG_HEIGHT,
			TextSize = Layout.TAG_TEXT,
		}, {
			Name = "Tags",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.TAGS_Y),
			ZIndex = 5,
		}),
		GunPicture.Gun(function()
			return gun
		end, {
			Lean = GunPicture.FIT_LEAN,
			Fit = GunPicture.FIT,
			Even = true,
			Rim = rarity.Accent,
			-- Pressed, it flashes white with the card it breaks out of.
			Wash = wash,
			-- Owned, it goes over with the card: the gun dimmed, its rim gone.
			RimTransparency = function()
				return RIM_TRANSPARENCY + (1 - RIM_TRANSPARENCY) * dim()
			end,
			Transparency = function()
				return 0.45 * dim()
			end,
		}, {
			Name = "Gun",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.PICTURE_Y),
			Size = UDim2.fromOffset(GunPicture.FIT.X, GunPicture.FIT.Y),
			ZIndex = 3,
		}),
	}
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
		return ShardsCore.Covers(state.Energy(), costs)
	end)
	local isPicked = function(): boolean
		return state.Picked() == index
	end
	local isSelling = function(): boolean
		return state.SoldGun() == gun.Id and hush() > 0
	end
	-- 0 to 1: how far it has gone for a restock's new six (its cocoon goes up with the others, one after another).
	local leaving = derive(function(): number
		local leftAt = state.LeftAt()
		if leftAt <= state.DealtAt() then return 0 end
		return Motion.Accelerate(Progress(state.Now() - leftAt, (index - 1) * ShowTiming.REEL_GAP, Layout.LEAVE))
	end)
	-- The BUY slab's look, which its word takes its colour from.
	local buyKind = derive(function(): string
		return if not isOwned() and canPay() then "Go" else "Off"
	end)
	local isLive = function(): boolean
		return not isOwned() and canPay() and state.Pending() == 0 and hush() == 0 and leaving() == 0
	end
	local hand = Hand.React("Operate", function(): boolean
		return hush() == 0 and leaving() == 0
	end)
	local buyHand = Hand.React("Operate", isLive)
	local function buy()
		if isLive() then buyHand.Commit() end
		actions.Buy(index)
	end
	-- Dealt as the screen opens, as a new six come, and as its tab is picked again (as the ALL page's are). Settled
	-- while the ALL page is up: hidden, it was dealt again as that page was picked.
	local elapsed = derive(function(): number
		if state.Tab() ~= 1 then return Timing.SETTLED end
		local since = state.Now() - math.max(state.ToggledAt(), state.DealtAt(), state.TabAt())
		return math.min(since, Timing.SETTLED)
	end)
	local dealt = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), ScreenMotion.Deal(0, 1, index)) * (1 - leaving())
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
		if state.SoldGun() == gun.Id then return state.SoldAt() + ShowTiming.SOLD - 0.1 end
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
		rows[at] = costRow(state, cost, costTop + (at - 1) * Layout.COST_ROW, isOwned, dim)
	end

	return Components.Button({
		Name = `Card{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			-- The cards step down out of the lair's way while she cuts the cocoon.
			local aside = hush()
			return UDim2.fromOffset(
				Layout.CARD.X / 2 + math.round(shake()),
				Layout.CARD.Y / 2 + math.round(Layout.HUSH_DROP * aside)
			)
		end,
		Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return dealt() >= ScreenMotion.SHOWN_FROM and hush() < 1
		end,
		-- On a pad the card is the one stop and buys, as the ALL page's cards do: with BUY a stop inside it, the d-pad
		-- went past every cocoon that could be bought.
		Activated = function()
			if Pad.IsActive() and not isOwned() then
				buy()
			else
				actions.Pick(index)
			end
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
		-- Taller than the card by the picture's reach over its top: a CanvasGroup cuts what lies outside it, and the gun
		-- was cut off its top while the cards faded.
		Components.FadeGroup("Fade", function(): number
			return (1 - hush()) * (1 - leaving())
		end, {
			Position = UDim2.fromOffset(0, -Layout.PICTURE_ROOM),
			Size = UDim2.new(1, 0, 1, Layout.PICTURE_ROOM),
		}, {
			create("Frame")({
				Name = "Body",
				Position = UDim2.fromOffset(0, Layout.PICTURE_ROOM),
				Size = UDim2.new(1, 0, 1, -Layout.PICTURE_ROOM),
				BackgroundTransparency = 1,
				Components.Card({
					Accent = rarity.Accent,
					Tint = 0.3,
					Brackets = hand.Rise,
					BracketsClosed = isPicked,
					GlowTransparency = function()
						if isPicked() then return 0.4 end
						-- Owned, it throws no light past its edge: that light asks to be pressed.
						local rest = 0.78 - 0.25 * hand.Light()
						return rest + (1 - rest) * dim()
					end,
				}, {
					Name = "Card",
					Size = UDim2.fromScale(1, 1),
					Visible = function()
						return dim() < 1
					end,
				}),
				OwnedPlate.Face(dim, hand.Rise, isPicked),
				-- The words over whichever face it wears.
				create("Frame")({
					Name = "Content",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 3,
					Hand.WashLayer(hand, 6, 2),
					cardTop(rarity, gun, dim, hand.Wash),
					Lettered.Words({
						Name = "Name",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.NAME_Y + (Layout.NAME_TEXT + 6) / 2),
						Size = Layout.NAME_TEXT,
						MaxWidth = Layout.CARD.X - 24,
						Color = function(): Color3
							return rarity.Accent:Lerp(Palette.Lavender, dim())
						end,
						Text = string.upper(gun.Name),
						ZIndex = 4,
					}),
					rows,
					Components.Button({
						Name = "Buy",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.SLAB_Y),
						Size = UDim2.fromOffset(Layout.SLAB.X, Layout.SLAB.Y),
						BackgroundTransparency = 1,
						ZIndex = 5,
						Selectable = false,
						Visible = function()
							return not isOwned() or fall() < 1
						end,
						Activated = buy,
						buyHand.Events,
						create("UIScale")({ Scale = buyHand.Scale }),
						Components.Slab({
							Kind = buyKind,
							Brackets = buyHand.Rise,
							GlowTransparency = function()
								return if isLive() then 0.6 - 0.3 * buyHand.Light() else 0.85
							end,
						}, {
							Name = "Slab",
							Size = UDim2.fromScale(1, 1),
							Hand.WashLayer(buyHand, 3, 3),
							Lettered.Words({
								Name = "Word",
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromScale(0.5, 0.5),
								Size = Layout.SLAB_TEXT,
								MaxWidth = Layout.SLAB.X - 16,
								Color = function(): Color3
									return Components.SlabColor(buyKind())
								end,
								Text = function()
									if state.Pending() == gun.Id or isSelling() then return "SOLD" end
									return if canPay() then "BUY" else "NOT ENOUGH"
								end,
								ZIndex = 4,
							}),
						}),
					}),
					OwnedPlate.Build(Layout.SLAB, Layout.OWNED_TEXT, fall, struck, {
						Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.SLAB_Y),
					}),
				}),
			}),
		}),
	})
end

-- The header's right end: the RESTOCK slab with its price and, under it, a panel of every rarity's odds in each cocoon
-- it rolls. Only for a player it is offered to (the server's word: paid random items allowed, the pool not all owned),
-- and only on the STOCK page (`isOn`; its group fades it on the way). `shown`: the header's own, as a sale hushes it.
local function restock(state: Types.TState, actions: Types.TActions, shown: () -> number, isOn: () -> boolean): Instance
	local hand = Hand.React("Operate", function(): boolean
		return state.CanRestock()
	end)
	local restockKind = "Violet"
	local restockColor = Components.SlabColor(restockKind)
	-- The owned weapons by Name, as the Core's odds want them.
	local each = derive(function(): { [number]: number }
		local owned = {}
		local levels = state.Levels()
		for _, gun in BlackMarketCore.Pool do
			-- Read here so the odds shown are worked out again as a weapon is switched off live: a restock never rolls it.
			if levels[gun.Id] or not Switched.IsOn("Weapons", gun.Name) then owned[gun.Name] = 1 end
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
			return state.CanRestock() and shown() > 0.01 and isOn()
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
				Kind = restockKind,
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
					Lettered.Words({
						Name = "Word",
						LayoutOrder = 1,
						Size = Layout.RESTOCK_TEXT,
						Color = restockColor,
						Text = "RESTOCK",
						ZIndex = 4,
					}),
					Lettered.Picture({
						Name = "Robux",
						Picture = "Robux",
						Longest = Layout.ROBUX,
						LetterSize = Layout.RESTOCK_TEXT,
						Color = restockColor,
						LayoutOrder = 2,
						ZIndex = 4,
					}),
					Lettered.Words({
						Name = "Price",
						LayoutOrder = 3,
						Size = Layout.RESTOCK_TEXT,
						Color = restockColor,
						IsVerbatim = true,
						Text = tostring(BlackMarketCore.RESTOCK_PRICE),
						ZIndex = 4,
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
	-- RESTOCK and its odds are the cocoons': they leave and come back with them as the tabs change, faded and dropped
	-- exactly as the whole screen goes at EXIT (from a tab pick; opened on a page, they are simply there or not).
	local sinceTab = derive(function(): number
		return math.min(state.Now() - state.TabAt(), Timing.SETTLED)
	end)
	local stockShown = derive(function(): number
		return ScreenMotion.Shown(isStock(), sinceTab())
	end)
	local stockDrop = derive(function(): number
		return ScreenMotion.Drop(isStock(), sinceTab())
	end)

	-- The row's left edge: a stock of fewer than six stands in the middle, under the cocoons it hangs in.
	local rowLeft = derive(function(): number
		local count = #state.Stock()
		return (Layout.LEFT + Layout.RIGHT - count * Layout.CARD.X - (count - 1) * Layout.CARD_GAP) / 2
	end)

	-- The stock as it was while the screen was last up: a new six on the half hour builds no cards behind a shut one.
	local stock = vide.source({} :: { TData.TGun })
	vide.effect(function()
		if state.IsOpen() then stock(state.Stock()) end
	end)
	local slots = {}
	for index = 1, BlackMarketCore.COCOONS do
		slots[index] = create("Frame")({
			Name = `Slot{index}`,
			Position = function()
				return UDim2.fromOffset(
					rowLeft() + (index - 1) * (Layout.CARD.X + Layout.CARD_GAP),
					Layout.CARDS_BOTTOM - Layout.CARD.Y
				)
			end,
			Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
			BackgroundTransparency = 1,
			ZIndex = 3,
			-- Built again when the cocoon holds another weapon (a restock), never for a number on it changing.
			function()
				local gun = stock()[index]
				if not gun then return nil end
				return vide.untrack(function()
					return vide.show(Kept.InTurn(isStock), function()
						return card(state, actions, index, gun, hush)
					end)
				end)
			end,
		})
	end

	local exit = ExitButton.Build(
		derive(function(): number
			return math.max(ScreenMotion.Gone(state.IsOpen(), elapsed()), hush())
		end),
		actions.Close,
		{
			Interactable = function()
				return hush() == 0
			end,
		}
	)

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
				return 1 - 0.85 * shown() * (1 - hush())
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
			Components.FadeGroup("StockHeader", stockShown, {
				Position = function()
					return UDim2.fromOffset(0, math.round(stockDrop()))
				end,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 4,
			}, {
				restock(state, actions, headerShown, function(): boolean
					return stockShown() > 0.01
				end),
			}),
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
			vide.show(
				Kept.Opened(function(): boolean
					return not isStock()
				end),
				function()
					return All.Build(state, actions, Layout.CARDS_BOTTOM, exit)
				end
			),
		}),
		exit,
	}
end

return Screen
