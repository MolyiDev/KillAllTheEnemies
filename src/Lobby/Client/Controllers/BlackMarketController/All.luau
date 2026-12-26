--!nonstrict
-- The ALL page: every weapon sold only here (BlackMarketCore.Exclusive) as two rows of small cards in the band the
-- cocoons' cards take, each bought for Robux at any time, in stock or not. One that hangs in a cocoon now says IN
-- STOCK, so shards can be spent on it instead. The gift beside each price buys it for somebody else, and stays once the
-- weapon is owned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local TData = require(ReplicatedStorage.Types.TData)
local OwnedPlate = require(script.Parent.OwnedPlate)
local ShopParts = require(script.Parent.Parent.ShopController.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local All = {}

local Layout = table.freeze({
	DESIGN_WIDTH = 1920,
	-- Two rows of six in the cocoon cards' 404: the same width and gap as theirs, so the columns stand where theirs do.
	COLUMNS = 6,
	CARD = Vector2.new(278, 190),
	GAP = 24,
	-- The tags stand one under the other on the left, IN STOCK in the top right corner.
	TAG_X = 12,
	TAG_Y = 12,
	TAG_STEP = 34,
	TAG_HEIGHT = 30,
	TAG_TEXT = 20,
	-- The weapon across the card in the standard box (GunPicture.FIT), as tall as the square it had: a compact one as
	-- big as before, a long one twice as long (the user, 2026-12-15: shrinking the compact ones to match was "not
	-- really good"), as far right as the longest leaves room (the Harpoon Gun ~10 px in), clear of the tags.
	PICTURE = Vector2.new(198, 104),
	PICTURE_AT = Vector2.new(188, 60),
	NAME_Y = 112,
	NAME_TEXT = 22,
	-- The price and the gift beside it, together as wide as the card is inside its edge.
	SLAB = Vector2.new(190, 42),
	SLAB_X = 111,
	SLAB_Y = 160,
	GIFT = 42,
	GIFT_X = 241,
	SLAB_TEXT = 24,
	OWNED_TEXT = 22,
	ROBUX = 22,
})
-- A third row would run under EXIT: past this many the page needs to scroll.
local MOST = 2 * Layout.COLUMNS

local function card(
	state: Types.TState,
	actions: Types.TActions,
	index: number,
	gun: TData.TGun,
	elapsed: () -> number,
	top: number
): Instance
	local rarity = Theme.Rarities[gun.Rarity]
	local robux = BlackMarketCore.ROBUX[gun.Name]
	local row = (index - 1) // Layout.COLUMNS
	local column = (index - 1) % Layout.COLUMNS
	local isOwned = derive(function(): boolean
		return state.Levels()[gun.Id] ~= nil
	end)
	local cocoon = derive(function(): number
		return table.find(state.Stock(), gun) or 0
	end)
	local isInStock = function(): boolean
		return cocoon() ~= 0
	end
	local isLive = function(): boolean
		return not isOwned() and robux.Product ~= 0
	end
	local hand = Hand.React("Operate", isLive)
	local dealt = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), ScreenMotion.Deal(0, row + 1, column + 1))
	end)
	local stampedAt = derive(function(): number?
		if not isOwned() then return nil end
		return if state.RobuxGun() == gun.Id then state.RobuxAt() else -math.huge
	end)
	local fall, struck = Stamp.FromMoment(state.Now, stampedAt)
	local dim = Hand.Spring(function(): number
		return if isOwned() and fall() >= 1 then 1 else 0
	end, 0.3)
	local width = Layout.COLUMNS * Layout.CARD.X + (Layout.COLUMNS - 1) * Layout.GAP
	local left = (Layout.DESIGN_WIDTH - width) / 2

	return Components.Button({
		Name = `All{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			left + column * (Layout.CARD.X + Layout.GAP) + Layout.CARD.X / 2,
			top + row * (Layout.CARD.Y + Layout.GAP) + Layout.CARD.Y / 2
		),
		Size = UDim2.fromOffset(Layout.CARD.X, Layout.CARD.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return dealt() >= ScreenMotion.SHOWN_FROM
		end,
		-- The whole card buys: one thing to do on it, and a finger finds a card more surely than its slab.
		Activated = function()
			if not isLive() then return end
			hand.Commit()
			actions.BuyRobux(gun.Id)
		end,
		-- One hanging now is shown in its cocoon as the hand comes to its card.
		MouseEnter = function()
			actions.Pick(cocoon())
		end,
		SelectionGained = function()
			actions.Pick(cocoon())
		end,
		MouseLeave = function()
			actions.Leave(cocoon())
		end,
		SelectionLost = function()
			actions.Leave(cocoon())
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(dealt(), 0.001) * hand.Scale()
			end,
		}),
		Components.Card({
			Accent = rarity.Accent,
			Tint = 0.3,
			Brackets = hand.Rise,
			BracketsClosed = function(): boolean
				return state.Focus() == gun.Id
			end,
			GlowTransparency = function()
				if state.Focus() == gun.Id then return 0.4 end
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
		OwnedPlate.Face(dim, hand.Rise, function(): boolean
			return state.Focus() == gun.Id
		end),
		-- The words over whichever face it wears.
		create("Frame")({
			Name = "Content",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Hand.WashLayer(hand, 6, 2),
			GunPicture.Gun(function()
				return gun
			end, {
				Lean = GunPicture.FIT_LEAN,
				Fit = GunPicture.FIT,
				Even = true,
				Rim = rarity.Accent,
				-- Pressed, it flashes white with the card.
				Wash = hand.Wash,
				RimTransparency = function()
					return 0.05 + 0.95 * dim()
				end,
				Transparency = function()
					return 0.45 * dim()
				end,
			}, {
				Name = "Gun",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.PICTURE_AT.X, Layout.PICTURE_AT.Y),
				Size = UDim2.fromOffset(Layout.PICTURE.X, Layout.PICTURE.Y),
				ZIndex = 3,
			}),
			Components.Tag({
				Accent = rarity.Accent,
				Text = rarity.Text,
				IsInk = rarity.IsInk,
				Height = Layout.TAG_HEIGHT,
				TextSize = Layout.TAG_TEXT,
			}, {
				Name = "Rarity",
				Position = UDim2.fromOffset(Layout.TAG_X, Layout.TAG_Y),
				ZIndex = 5,
			}),
			Components.Tag({
				Accent = Palette.Steel,
				Text = `TIER {gun.Tier}`,
				IsInk = true,
				IsQuiet = true,
				Height = Layout.TAG_HEIGHT,
				TextSize = Layout.TAG_TEXT,
			}, {
				Name = "Tier",
				Position = UDim2.fromOffset(Layout.TAG_X, Layout.TAG_Y + Layout.TAG_STEP),
				ZIndex = 5,
			}),
			Components.Tag({
				Accent = Palette.Green,
				Text = "IN STOCK",
				IsQuiet = true,
				Height = Layout.TAG_HEIGHT,
				TextSize = Layout.TAG_TEXT,
			}, {
				Name = "InStock",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Layout.TAG_X, 0, Layout.TAG_Y),
				Visible = function()
					return isInStock() and not isOwned()
				end,
				ZIndex = 5,
			}),
			create("TextLabel")({
				Name = "Name",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(Layout.CARD.X / 2, Layout.NAME_Y),
				Size = UDim2.fromOffset(Layout.CARD.X - 24, Layout.NAME_TEXT + 4),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = TextFit.Fit(string.upper(gun.Name), Layout.NAME_TEXT, Layout.CARD.X - 24),
				TextColor3 = function()
					return Palette.White:Lerp(Palette.Lavender, dim())
				end,
				Text = string.upper(gun.Name),
				ZIndex = 4,
			}),
			Components.Slab({
				Kind = function()
					return if isLive() then "Violet" else "Off"
				end,
				GlowTransparency = function()
					return if isLive() then 0.6 - 0.3 * hand.Light() else 0.85
				end,
			}, {
				Name = "Slab",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.SLAB_X, Layout.SLAB_Y),
				Size = UDim2.fromOffset(Layout.SLAB.X, Layout.SLAB.Y),
				ZIndex = 4,
				Visible = function()
					return not isOwned() or fall() < 1
				end,
				create("Frame")({
					Name = "Row",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 8),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Components.Icon("Robux", {
						Name = "Robux",
						LayoutOrder = 1,
						Size = Components.GlyphBox(Layout.ROBUX),
						ImageColor3 = Palette.White,
					}),
					create("TextLabel")({
						Name = "Price",
						LayoutOrder = 2,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.SLAB_TEXT + 4),
						BackgroundTransparency = 1,
						FontFace = Font.Display,
						TextSize = Layout.SLAB_TEXT,
						TextColor3 = Palette.White,
						AutoLocalize = false,
						Text = Components.Commas(robux.Price),
						ZIndex = 4,
					}),
				}),
			}),
			OwnedPlate.Build(Layout.SLAB, Layout.OWNED_TEXT, fall, struck, {
				Position = UDim2.fromOffset(Layout.SLAB_X, Layout.SLAB_Y),
			}),
			if robux.Gift ~= 0
				then ShopParts.Gift(function()
					actions.GiftRobux(gun.Id)
				end, Layout.GIFT, { Position = UDim2.fromOffset(Layout.GIFT_X, Layout.SLAB_Y) }, true)
				else nil,
		}),
	})
end

-- The page, its last row ending `bottom` px down the screen's 1080.
function All.Build(state: Types.TState, actions: Types.TActions, bottom: number): Frame
	-- None switched off (its weapon, its product or the market itself): read as the page is built.
	local guns = {}
	for _, gun in BlackMarketCore.Exclusive do
		if BlackMarketCore.IsForRobux(gun) then table.insert(guns, gun) end
	end
	if #guns > MOST then warn(`[BlackMarket] {#guns} weapons on an ALL page made for {MOST}`) end
	-- Dealt as the page comes: with the screen, or at its tab's pick.
	local elapsed = derive(function(): number
		local since = state.Now() - math.max(state.ToggledAt(), state.TabAt())
		return math.min(since, ScreenMotion.Timing.SETTLED)
	end)
	local top = bottom - 2 * Layout.CARD.Y - Layout.GAP

	local cards = table.create(#guns)
	for index, gun in guns do
		cards[index] = vide.show(Kept.InTurn(), function(): Instance
			return card(state, actions, index, gun, elapsed, top)
		end)
	end

	local page = create("Frame")({
		Name = "All",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function(): boolean
			return state.Tab() ~= 1
		end,
		ZIndex = 3,
		cards,
	}) :: Frame
	-- vide unparents what a branch returned after its cleanup: destroyed later, never in it.
	vide.cleanup(function()
		task.defer(page.Destroy, page)
	end)
	return page
end

return All
