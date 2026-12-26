--!nonstrict
-- The ABILITIES column on the right (the shared AbilityColumn: the class's two abilities, then its ULT card and charge
-- bar), and CHARGE NOW under them, the match's own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local Upgrades = require(script.Parent.Upgrades)
local Items = require(script.Parent.Items)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local Types = require(script.Parent.Types)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font

-- The column's (AbilityColumn): its cards' size and right edge, and the charge bar's right edge.
local CARD = AbilityColumn.Card.SIZE
local RIGHT = AbilityColumn.RIGHT
local CHARGE_RIGHT = AbilityColumn.CHARGE_RIGHT
-- CHARGE NOW, a gold slab under the ULT card and its bar, from the bar's left edge to the card's right. Its top stands
-- 30 under the card: the card's brackets reach 16 px at a press, the price tag rises 12 over the slab, and 2 px of air
-- (UI.md, "Brackets, picked and side by side").
local BUY_RIGHT = RIGHT - CARD
local BUY_GAP = 30
local BUY = Vector2.new(CHARGE_RIGHT - BUY_RIGHT, 56)
local BUY_BOLT = Vector2.new(25, 28)
local BUY_BOLT_SIZE = 38
local BUY_TEXT_LEFT = 46
local BUY_TEXT = 20
-- Offered from this round on.
local BUY_FROM_ROUND = 11
-- Room round the slab for its glow (about 40 px), brackets and tag while it fades in a group that clips, and its drop.
local BUY_MARGIN = 52
-- In and out of the way (before its round, once the meter is full or the beam is out): faded, grown from this and
-- risen this far on a calm spring, never past the mark.
local BUY_AWAY_SCALE = 0.75
local BUY_AWAY_DROP = 10
local BUY_PERIOD = 0.45
-- The slab as a bought fill arrives: it swells, goes white, and the light crosses it as its bolt flares and throws.
local BOUGHT_SECONDS = 0.5
local BOUGHT_POP = 0.12
local BOUGHT_FLASH = 0.8
local BOUGHT_BOLT_POP = 0.45
-- Under the hand: how much the bolt grows with the slab's rise.
local BOLT_RISE = 0.18
-- A bought fill's flight is counted in thousandths of the meter: its pieces are 4 + the root of the amount
-- (GemPayout), so a fill from 60% up flies the most (24) and even the last tenth flies 14.
local FLIGHT_UNITS = 1000

local Shop = {}

-- How far from the screen's right edge the column and the items' strip beside it reach, for what shares the corner
-- (the debug readout) to stand clear of.
Shop.CORNER = Items.STRIP_RIGHT + Items.STRIP_WIDTH

-- CHARGE NOW: a gold slab like the Gold packs, its bolt and its price, prompting the product. It comes in from
-- BUY_FROM_ROUND while the meter fills and goes once it is full or the beam is out. A bought fill punches it white with
-- a light across it, its bolt flares, and the bolts thrown from it (chargeFlight) fill the bar. Returns its fading
-- pair (Components.FadeGroup) and the bolt, where the flight sets off.
local function chargeNow(state: Types.THudState, actions: Types.TActions, top: number): ({ Instance }, GuiObject)
	local ult = state.Ultimate
	-- Derived: Burning moves every step of a beam, and what hangs off this should wake only when the answer flips.
	local isOffered = vide.derive(function(): boolean
		local phase = state.Phase()
		if phase ~= "Preparing" and phase ~= "Fighting" then return false end
		if state.Round() < BUY_FROM_ROUND or not Switched.IsProductOn(EProducts.ChargeUltimate) then return false end
		return not ult.IsReady() and ult.Burning() == 0
	end)
	local shown = Hand.Spring(function()
		return if isOffered() then 1 else 0
	end, BUY_PERIOD, 1)
	local hand = Hand.React("Take", isOffered)

	-- 0 to 1 through the moment a bought fill arrives; 1 at rest. Derived, so the frames it is not moving redraw nothing.
	local bought = vide.derive(function(): number
		return Motion.Progress(state.Now(), ult.BoughtAt(), BOUGHT_SECONDS)
	end)
	local pop = function(): number
		local k = 1 - bought()
		return k * k
	end

	local bolt = Components.Picture(EIcons.EnergyBolt, {
		Name = "Bolt",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(BUY_BOLT.X, BUY_BOLT.Y),
		Size = Components.PictureBox(BUY_BOLT_SIZE),
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return 1 + BOLT_RISE * hand.Rise() + BOUGHT_BOLT_POP * pop()
			end,
		}),
	})

	local slab = Components.Button({
		Name = "ChargeNow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local drop = math.round(BUY_AWAY_DROP * (1 - shown()))
			return UDim2.fromOffset(BUY_MARGIN + BUY.X / 2, BUY_MARGIN + BUY.Y / 2 + drop)
		end,
		Size = UDim2.fromOffset(BUY.X, BUY.Y),
		BackgroundTransparency = 1,
		Activated = function()
			if not isOffered() then return end
			hand.Commit()
			actions.BuyProduct(EProducts.ChargeUltimate)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Lerp(BUY_AWAY_SCALE, 1, shown()) * hand.Scale() + BOUGHT_POP * pop()
			end,
		}),
		Components.Slab({
			Kind = "Gold",
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - math.max(0.35 * hand.Light(), 0.4 * pop())
			end,
		}, {
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 5,
				BackgroundTransparency = function()
					return 1 - math.max(BOUGHT_FLASH * pop(), hand.Wash())
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			}),
			create("Frame")({
				Name = "SheenWindow",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 5,
				Components.Sheen(Hand.Sheen(hand, bought), 5),
			}),
			bolt,
			create("TextLabel")({
				Name = "Label",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, BUY_TEXT_LEFT, 0.5, 0),
				Size = UDim2.new(1, -BUY_TEXT_LEFT, 0, BUY_TEXT),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = BUY_TEXT,
				TextColor3 = Palette.White,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 3,
				Text = "CHARGE NOW",
			}),
			Upgrades.PriceTag(RunProductsCore.ROBUX.ChargeUltimate),
		}),
	})

	local group = Components.FadeGroup("ChargeNow", shown, {
		Position = UDim2.new(1, -BUY_RIGHT - BUY.X - BUY_MARGIN, 0, top - BUY_MARGIN),
		Size = UDim2.fromOffset(BUY.X + 2 * BUY_MARGIN, BUY.Y + 2 * BUY_MARGIN),
		Visible = function()
			return shown() > 0.01
		end,
	}, { slab })

	return group, bolt
end

-- What carries a bought fill into the bar: `Layer` goes in a full-screen frame with no scale of its own (GemPayout),
-- `Step` moves it each frame, `Throw` sets it off from CHARGE NOW's bolt with the meter's share before the buy,
-- calling `onLand` with the share of the meter still in the air at each landing (0 on the last).
export type TChargeFlight = {
	Layer: Frame,
	Step: (now: number) -> boolean,
	Throw: (fromShare: number, now: number, onLand: (owed: number) -> ()) -> (),
}

-- The bolts land up the bar's well from where the fill stood to its top, one after another, so the bar climbs to full
-- as they arrive. No reward, so they fly with REWARD FLIGHTS off too.
local function chargeFlight(state: Types.THudState, bolt: GuiObject, well: GuiObject): TChargeFlight
	local fromShare = 0
	local payout = GemPayout.Build(state.Scale, function(share: number): Vector2?
		if not well.Parent then return nil end
		local head = fromShare + (1 - fromShare) * share
		local at, size = well.AbsolutePosition, well.AbsoluteSize
		return at + Vector2.new(size.X / 2, size.Y * (1 - head))
	end, EIcons.EnergyBolt, "Reel", true)

	return {
		Layer = payout.Layer,
		Step = payout.Step,
		Throw = function(share: number, now: number, onLand: (owed: number) -> ())
			fromShare = share
			local units = math.max(math.round((1 - share) * FLIGHT_UNITS), 1)
			payout.Burst(bolt.AbsolutePosition + bolt.AbsoluteSize / 2, units, now, function(owed: number)
				onLand(owed / FLIGHT_UNITS)
			end)
		end,
	}
end

-- The column in two frames, the ability cards and the ultimate's card, charge bar and CHARGE NOW (HudController gives
-- each a ScreenGui of its own: the ultimate animates every frame it is ready, and the cards would be laid out again
-- with it), the flight a bought fill takes into the ULT card's bar (nil with no CHARGE NOW product), and where the
-- middle of that card's picture is on the screen.
function Shop.Abilities(state: Types.THudState, actions: Types.TActions): (Frame, Frame, TChargeFlight?, UDim2)
	local cards, ultimatePieces, well, ultTop = AbilityColumn.Build(state, actions)
	local buy, flight = nil, nil
	if state.Ultimate.CanBuy then
		local bolt
		buy, bolt = chargeNow(state, actions, ultTop + CARD + BUY_GAP)
		flight = chargeFlight(state, bolt, well)
	end

	local function isShown(): boolean
		return state.Phase() ~= "Ended"
	end
	local column = create("Frame")({
		Name = "Abilities",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = isShown,
		cards,
	})
	local ultimateColumn = create("Frame")({
		Name = "Ultimate",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return isShown() and hudLocks.Shown("Ultimate")
		end,
		ultimatePieces,
		-- In the column's own space, so its pieces keep their places.
		create("Frame")({
			Name = "ChargeNowLock",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return hudLocks.Shown("ChargeNow")
			end,
			buy,
		}),
	})

	local pictureAt = AbilityColumn.PICTURE_AT
	return column, ultimateColumn, flight, UDim2.new(1, pictureAt.X - RIGHT, 0, ultTop + pictureAt.Y)
end

return Shop
