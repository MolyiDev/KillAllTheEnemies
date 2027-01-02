--!nonstrict
-- The level rewards screen on his 1920 x 1080, in the orders' and the daily screen's window: the lobby dimmed, the
-- panel with its LEVEL REWARDS header (the player's level and XP in gold), the FREE and PREMIUM columns' heads (UNLOCK
-- with the pass's price while the premium row is shut), the road (Road), the prize at its end
-- held at its foot (Goal), CLAIM ALL with how many wait, and EXIT. The HUD's Gems pill stays up over it as the screen's balance. The panel
-- arrives first, its title slides in, the rows are dealt in a diagonal wave as the road fills to the player's place,
-- then CLAIM ALL; EXIT comes in with the panel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local Card = require(script.Parent.Card)
local Goal = require(script.Parent.Goal)
local Parts = require(script.Parent.Parts)
local Road = require(script.Parent.Road)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Layout = Parts.Layout

local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	-- The columns' heads drop in after the title, the road's rows under them, CLAIM ALL last (ScreenMotion).
	HEADS_DELAY = ScreenMotion.Deal(0, 1) - Shared.DEAL_DELAY,
	BOTTOM_DELAY = ScreenMotion.Deal(0, 7),
	BOTTOM_DROP = Shared.PIECE_DROP,
	-- A press on CLAIM ALL moves it by its width, so it takes this share of a button's reach, and goes in this much
	-- while the server is asked.
	CLAIM_ALL_REACH = 1 / 3,
	CLAIM_ALL_WIND = 0.02,
	-- CLAIM ALL's idle light: one crossing a period, half a period off the cards' own.
	IDLE_PERIOD = 2.6,
	IDLE_OFFSET = 1.3,
	IDLE_CROSS = 0.7,
	-- A count changing punches its number.
	COUNT_PERIOD = 0.3,
	COUNT_DAMPING = 0.5,
	COUNT_PUNCH = 0.35,
	-- UNLOCK refused (the pass not made yet): it shakes this many px.
	SHAKE = 0.42,
	SHAKE_REACH = 9,
	-- The premium row opening: PREMIUM's head flashes and rings, and OWNED comes in where UNLOCK stood.
	OPEN_FLASH = 0.5,
	OPEN_RING = 0.55,
	OPEN_RING_REACH = 30,
})

local lift = Parts.Lift

local Screen = {}

-- How long the open's deal, the road's fill and the claims coming up take, for the controller's clock.
Screen.DEAL_SECONDS = Timing.BOTTOM_DELAY + Shared.DEAL + Road.FILL_SECONDS + 0.4

-- The panel: it fades as one picture in a group with room for its shadow.
local function panel(state: Types.TLevelsState, elapsed: () -> number): Frame
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local faded = Parts.Faded(state, elapsed, 0)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	local margin = 40
	local origin = Layout.PANEL

	return create("CanvasGroup")({
		Name = "Chrome",
		Position = function()
			return UDim2.fromOffset(origin.X - margin, origin.Y - lift() - margin + math.round(drop()))
		end,
		Size = function()
			return UDim2.fromOffset(Layout.PANEL_SIZE.X + 2 * margin, Layout.PANEL_SIZE.Y + lift() + 2 * margin)
		end,
		BackgroundTransparency = 1,
		GroupTransparency = faded,
		ZIndex = 2,
		Components.Panel({ Brackets = true, Tall = true }, {
			Name = "Panel",
			Position = UDim2.fromOffset(margin, margin),
			Size = function()
				return UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y + lift())
			end,
			Components.Sheen(landed, 3, Layout.PANEL_SIZE.X / Layout.PANEL_SIZE.Y),
		}),
	})
end

-- The header, as every window's: LEVEL REWARDS sliding in, its rule drawing out behind it, and the level and XP in
-- gold at the rule's right end.
local function header(state: Types.TLevelsState, elapsed: () -> number): { Instance }
	local at = Shared.TITLE_DELAY
	local function inPanel(offset: Vector2): () -> UDim2
		return function(): UDim2
			return UDim2.fromOffset(Layout.PANEL.X + offset.X, Layout.PANEL.Y - lift() + offset.Y)
		end
	end
	local slide = derive(function(): number
		return ScreenMotion.Title(state.IsOpen(), elapsed(), at)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed(), at)
	end)

	return {
		Heading.Title("Window", {
			Text = "LEVEL REWARDS",
			Glyph = EIcons.Rank,
			Slide = slide,
			Shown = shown,
		}, {
			Position = inPanel(Layout.TITLE_ROW),
			ZIndex = 4,
		}),
		Heading.Rule({
			Width = Layout.RULE_WIDTH,
			Drawn = derive(function(): number
				return ScreenMotion.Rule(state.IsOpen(), elapsed(), at)
			end),
		}, {
			Position = inPanel(Layout.RULE),
		}),
		create("Frame")({
			Name = "Waiting",
			BackgroundTransparency = 1,
			Position = inPanel(Layout.WAITING),
			Visible = function(): boolean
				return state.WaitingXp() > 0
			end,
			ZIndex = 4,
			Heading.Info({
				Glyph = EIcons.Scroll,
				Text = function(): string
					return Translate.F("OPEN ORDERS FOR {xp} XP", { xp = Components.Commas(state.WaitingXp()) })
				end,
				Color = Palette.Green,
				Slide = slide,
				Shown = shown,
			}, {}),
		}),
		Heading.Info({
			Text = function(): string
				return Translate.F(
					"LEVEL {level}  ·  {xp} / {most} XP",
					{ level = state.Level(), xp = math.floor(state.Xp()), most = PrizesCore.XpOf(state.Level()) }
				)
			end,
			Slide = slide,
			Shown = shown,
		}, {
			Position = inPanel(Layout.INFO),
		}),
	}
end

-- UNLOCK: the premium row's pass, its price in Robux beside the word, in the premium row's gold. It shakes when the
-- pass cannot be bought yet, and shrinks away as the row opens.
local function unlockButton(state: Types.TLevelsState, actions: Types.TLevelsActions, at: () -> UDim2): TextButton
	local hand = Hand.React("Operate")
	local offer = ShopCore.ByName[LevelRewardsCore.PASS]
	local shake = derive(function(): number
		if state.RefusedRow() ~= 3 then return 0 end
		local refusedAt = state.RefusedAt()
		return Motion.Shake(Progress(state.Now(), refusedAt, Timing.SHAKE), refusedAt)
	end)
	local gone = derive(function(): number
		if not state.HasPremium() then return 0 end
		return Motion.Accelerate(Progress(state.Now(), state.UnlockedAt(), 0.2))
	end)
	local size = Layout.UNLOCK_SIZE

	return Components.Button({
		Name = "Unlock",
		-- Placed by its middle, so the hand's grow and press are from its middle.
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return at() + UDim2.fromOffset(math.round(Timing.SHAKE_REACH * shake() - size.X / 2), 0)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return gone() < 1
		end,
		ZIndex = 5,
		Activated = function()
			hand.Commit()
			actions.Unlock()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return hand.Scale() * (1 - gone())
			end,
		}),
		Components.Slab({
			Kind = "Gold",
			GlowTransparency = function()
				return 0.5 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(function(): number
				local glint = hand.Glint()
				if glint < 1 then return glint end
				-- The light crosses it with CLAIM ALL's idle, while premium rewards wait behind it.
				if Parts.LockedCount(state) == 0 then return 1 end
				local phase = state.Pulse() % Timing.IDLE_PERIOD
				return math.min(phase / Timing.IDLE_CROSS, 1)
			end, 3),
			create("Frame")({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.UNLOCK_TEXT),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 10),
				}),
				Lettered.Tracked({
					Text = "UNLOCK",
					Size = Layout.UNLOCK_TEXT,
					Tracking = 2,
					Color = Components.SlabColor("Gold"),
					LayoutOrder = 1,
					ZIndex = 4,
				}),
				Lettered.Picture({
					Picture = "Robux",
					Longest = Layout.UNLOCK_GLYPH,
					LetterSize = Layout.UNLOCK_TEXT,
					Color = Components.SlabColor("Gold"),
					LayoutOrder = 2,
					ZIndex = 4,
				}),
				Lettered.Words({
					LayoutOrder = 3,
					Size = Layout.UNLOCK_TEXT,
					Color = Components.SlabColor("Gold"),
					IsVerbatim = true,
					Text = if offer then Components.Commas(offer.Robux) else "",
					ZIndex = 4,
				}),
			}),
		}),
	}) :: TextButton
end

-- The columns' heads over the road: FREE, and PREMIUM in gold with UNLOCK at its right end while it is shut (how many
-- of its rewards wait is on CLAIM ALL PREMIUM: beside PREMIUM and UNLOCK it had no room), OWNED once it is open. The
-- row opening flashes PREMIUM's head and rings it.
local function heads(state: Types.TLevelsState, actions: Types.TLevelsActions, elapsed: () -> number): { any }
	local at = Timing.HEADS_DELAY
	local slide = derive(function(): number
		return ScreenMotion.Title(state.IsOpen(), elapsed(), at)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed(), at)
	end)
	local function inPanel(x: number): () -> UDim2
		return function(): UDim2
			return UDim2.fromOffset(Layout.PANEL.X + x, Layout.PANEL.Y - lift() + Layout.HEADS_Y)
		end
	end
	local rightEnd = Layout.PREMIUM_X + Layout.CARD.X
	local opening = derive(function(): number
		if not state.HasPremium() then return 1 end
		return Progress(state.Now(), state.UnlockedAt(), Timing.OPEN_RING)
	end)
	local premiumPop = derive(function(): number
		return Motion.Bump(opening())
	end)

	return {
		Heading.Title("Section", {
			Text = "FREE",
			Glyph = EIcons.GiftBox,
			Slide = slide,
			Shown = shown,
		}, {
			Position = inPanel(Layout.FREE_X),
			ZIndex = 4,
		}),
		Heading.Title("Section", {
			Text = "PREMIUM",
			Glyph = EIcons.Crown,
			Color = Palette.Gold,
			Slide = slide,
			Shown = shown,
		}, {
			Position = inPanel(Layout.PREMIUM_X),
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return 1 + 0.18 * premiumPop()
				end,
			}),
		}),
		-- One ring off PREMIUM's head as the row opens.
		create("Frame")({
			Name = "PremiumRing",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				local grow = math.round(Timing.OPEN_RING_REACH * Motion.Decelerate(opening()))
				return inPanel(Layout.PREMIUM_X)() - UDim2.fromOffset(grow, 0)
			end,
			Size = function()
				local grow = 2 * math.round(Timing.OPEN_RING_REACH * Motion.Decelerate(opening()))
				return UDim2.fromOffset(Layout.CARD.X + grow, 48 + grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				local t = opening()
				return t > 0 and t < 1
			end,
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = Palette.Gold,
				Thickness = 3,
				Transparency = function()
					local left = 1 - opening()
					return 1 - left * left
				end,
			}),
		}),
		vide.show(function(): boolean
			return not state.HasPremium() or opening() < 1
		end, function()
			return unlockButton(state, actions, inPanel(rightEnd))
		end),
		Heading.Info({
			Text = "OWNED",
			Glyph = EIcons.Check,
			Color = Palette.Green,
			Shown = function(): number
				if not state.HasPremium() then return 0 end
				return shown() * Motion.Decelerate(Progress(state.Now(), state.UnlockedAt(), 0.3, 0.15))
			end,
		}, {
			Position = inPanel(rightEnd),
		}),
	}
end

local function claimAll(state: Types.TLevelsState, actions: Types.TLevelsActions, elapsed: () -> number): TextButton
	local away = Parts.Away(state, elapsed, Timing.BOTTOM_DELAY)
	-- What waits, the cards a claim has still to strike counted with it, so the number goes down a card at a time
	-- rather than to 0 on the answer.
	local count = derive(function(): number
		local waiting = Parts.ReadyCount(state)
		local now = state.Now()
		local strikes = state.Strikes()
		for _, at in strikes.Free do
			if at > now then
				waiting += 1
			end
		end
		for _, at in strikes.Premium do
			if at > now then
				waiting += 1
			end
		end
		return waiting
	end)
	local isLive = derive(function(): boolean
		return count() > 0
	end)
	-- Nothing left to claim but premium rewards behind the pass: it turns gold and offers the pass, the premium
	-- rewards waiting counted on it (the user's call: the moment after a claim is when they tempt most).
	local isOffer = derive(function(): boolean
		return not isLive() and Parts.LockedCount(state) > 0 and state.PendingRow() < 0
	end)
	local shownCount = derive(function(): number
		return if isOffer() then Parts.LockedCount(state) else count()
	end)
	local hand = Hand.React("Operate", function(): boolean
		return isLive() or isOffer()
	end)
	local punch, strikePunch = Hand.Kick(Timing.COUNT_PERIOD, Timing.COUNT_DAMPING)
	local last = nil
	vide.effect(function()
		local current = shownCount()
		vide.untrack(function()
			if last and current ~= last then strikePunch(Timing.COUNT_PUNCH) end
			last = current
		end)
	end)
	-- Turning gold, the light crosses it at once.
	local offeredAt = source(-math.huge)
	vide.effect(function()
		local offer = isOffer()
		vide.untrack(function()
			if offer and state.IsOpen() then offeredAt(state.Now()) end
		end)
	end)
	local wind = derive(function(): number
		if state.PendingRow() ~= 0 then return 0 end
		return Motion.Out(Progress(state.Now(), state.PressedAt(), Card.WIND_UP))
	end)
	local idle = derive(function(): number
		if not (isLive() or isOffer()) or state.PendingRow() >= 0 then return 1 end
		local turned = Progress(state.Now(), offeredAt(), Timing.IDLE_CROSS)
		if turned < 1 then return turned end
		local phase = (state.Pulse() + Timing.IDLE_OFFSET) % Timing.IDLE_PERIOD
		return math.min(phase / Timing.IDLE_CROSS, 1)
	end)
	local offer = ShopCore.ByName[LevelRewardsCore.PASS]
	local size = Layout.CLAIM_ALL_SIZE

	local claimKind = function(): string
		if isOffer() then return "Gold" end
		return if isLive() then "Go" else "Off"
	end
	local claimColor = function(): Color3
		return Components.SlabColor(claimKind())
	end

	return Components.Button({
		Name = "ClaimAll",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				Layout.PANEL.X + Layout.CLAIM_ALL.X + size.X / 2,
				Layout.PANEL.Y + Layout.CLAIM_ALL.Y + size.Y / 2 - math.round(Timing.BOTTOM_DROP * away())
			)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			if isLive() or isOffer() then hand.Commit() end
			actions.ClaimAll()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local handScale = 1 + (hand.Scale() - 1) * Timing.CLAIM_ALL_REACH
				return (1 - away()) * handScale * (1 - Timing.CLAIM_ALL_WIND * wind())
			end,
		}),
		Components.Slab({
			Kind = claimKind,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(function(): number
				local glint = hand.Glint()
				return if glint < 1 then glint else idle()
			end, 3),
			create("Frame")({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.CLAIM_ALL_TEXT),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 14),
				}),
				-- The white-plastic tick lettered as a letter is; the crown is a picture of its own.
				Lettered.Picture({
					Picture = EIcons.Check,
					Longest = Layout.CLAIM_ALL_CHECK,
					LetterSize = Layout.CLAIM_ALL_TEXT,
					Color = claimColor,
					IsLetter = true,
					LayoutOrder = 1,
					Visible = function()
						return not isOffer()
					end,
					ZIndex = 4,
				}),
				Lettered.Picture({
					Picture = EIcons.Crown,
					Longest = Layout.CLAIM_ALL_CHECK,
					LetterSize = Layout.CLAIM_ALL_TEXT,
					Color = claimColor,
					LayoutOrder = 1,
					Visible = isOffer,
					ZIndex = 4,
				}),
				Lettered.Tracked({
					Text = "CLAIM ALL",
					Size = Layout.CLAIM_ALL_TEXT,
					Tracking = 2,
					Color = claimColor,
					LayoutOrder = 2,
					Visible = function()
						return not isOffer()
					end,
					ZIndex = 4,
				}),
				Lettered.Tracked({
					Text = "CLAIM ALL PREMIUM",
					Size = Layout.CLAIM_ALL_TEXT,
					Tracking = 2,
					Color = Components.SlabColor("Gold"),
					LayoutOrder = 2,
					Visible = isOffer,
					ZIndex = 4,
				}),
				create("Frame")({
					LayoutOrder = 3,
					Size = UDim2.fromOffset(72, Layout.CLAIM_ALL_TEXT),
					BackgroundTransparency = 1,
					Lettered.Words({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Layout.CLAIM_ALL_TEXT,
						Color = claimColor,
						IsVerbatim = true,
						ZIndex = 4,
						Text = function()
							return `({shownCount()})`
						end,
						create("UIScale")({
							Scale = function()
								return 1 + punch()
							end,
						}),
					}),
				}),
				-- The pass's price, as UNLOCK shows it.
				create("Frame")({
					LayoutOrder = 4,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.CLAIM_ALL_TEXT),
					BackgroundTransparency = 1,
					Visible = isOffer,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					}),
					Lettered.Picture({
						Picture = "Robux",
						Longest = Layout.CLAIM_ALL_TEXT,
						LetterSize = Layout.CLAIM_ALL_TEXT,
						Color = Components.SlabColor("Gold"),
						LayoutOrder = 1,
						ZIndex = 4,
					}),
					Lettered.Words({
						LayoutOrder = 2,
						Size = Layout.CLAIM_ALL_TEXT,
						Color = Components.SlabColor("Gold"),
						IsVerbatim = true,
						Text = if offer then Components.Commas(offer.Robux) else "",
						ZIndex = 4,
					}),
				}),
			}),
		}),
	}) :: TextButton
end

function Screen.Build(state: Types.TLevelsState, actions: Types.TLevelsActions): { any }
	local elapsed = Parts.Elapsed(state)
	local dimFaded = Parts.Faded(state, elapsed, 0)
	-- What stands on the panel (its header, the heads, the road, CLAIM ALL) comes and goes with it, as on the orders
	-- screen: its drop and its fade both ways.
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)

	return {
		-- Past the screen's edges whatever its shape, and it takes the clicks the pieces do not: this is a page, so a
		-- click on nothing shuts nothing.
		create("TextButton")({
			Name = "Dim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * (1 - dimFaded())
			end,
		}),
		panel(state, elapsed),
		Components.FadeGroup("Content", shown, {
			Position = function()
				return UDim2.fromOffset(0, math.round(drop()))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
		}, {
			header(state, elapsed),
			heads(state, actions, elapsed),
			-- On a turn of its own while the screen is shut.
			Kept.Later(function(): Instance
				return Road.Build(state, actions, shown)
			end, state.IsOpen),
			create("Frame")({
				Name = "GoalPanel",
				Position = function()
					return UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y - lift())
				end,
				Size = UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Goal.Build(state, elapsed),
			}),
			claimAll(state, actions, elapsed),
		}),
		ExitButton.Build(
			derive(function(): number
				return ScreenMotion.Gone(state.IsOpen(), elapsed())
			end),
			actions.Close
		),
	}
end

return Screen
