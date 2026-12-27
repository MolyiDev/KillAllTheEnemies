--!nonstrict
-- The left of the screen (UIMatt.md, In-Game HUD): his UPGRADES column and the two Robux money packs under it, on his
-- drawn rects. The HEALTH card sells the next level of max health (Shared/Utils/healthUpgrades), the weapon card
-- (where he drew SHOTGUN) the next step of the player's ladder, and the packs prompt their Gold products. The two cards
-- are one card (upgradeCard) told what to draw and when: each draws its thing's model rendered (TGun.Icon, the kit's).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local HealthUpgrade = require(script.Parent.HealthUpgrade)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local WeaponUpgrade = require(script.Parent.WeaponUpgrade)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

-- The HUD's card (AbilityColumn.Card, the abilities column's too) on his drawn rects from the screen's left. The packs
-- under the cards end clear of Roblox's thumbstick (whose top is about 818 design px down on a phone).
local Card = AbilityColumn.Card
local LEFT = 40
local TITLE_TOP = Card.TITLE_TOP
local TITLE_TEXT = Card.TITLE_TEXT
local TOP = Card.TOP
local CARD = Card.SIZE
local STEP = Card.STEP
local KEY = Card.KEY
local KEY_SIZE = Card.KEY_SIZE
local PRICE = Card.PRICE
local PRICE_TEXT = Card.PRICE_TEXT
local BAND = Card.BAND
local NAME = Card.NAME
local NAME_TEXT = Card.NAME_TEXT
-- The packs: his gold slabs, the gold pack picture and the value on them, the green price tag over the top edge.
local PACK_LEFT = 39
local PACK_TOP = TOP + STEP + CARD + 30
local PACK = Vector2.new(242, 78)
-- The second pack's price tag stands 12 px over its top, clear of the first pack's brackets.
local PACK_STEP = 104
local PACK_COINS = Vector2.new(35, 34)
local PACK_COINS_SIZE = 40
local PACK_VALUE = 61
local PACK_TEXT = 32
-- The price tag: 12 px over the slab's top, its right end inside the slab's top-right bracket (its leg reaches 14 px
-- in, and the tag would lie on it under the hand).
local TAG_TOP = -12
local TAG_RIGHT = 22
local TAG_HEIGHT = 30
local TAG_TEXT = 20

-- The weapon card's gun, about where his shotgun glyph sits, its barrel clear of the key's badge, and leaning as it
-- does. As the next step deals in, the gun rises DEAL_RISE into place and its price and name half that; what was bought
-- fades up LEAVE_RISE as it goes.
local PICTURE_CENTER = Vector2.new(74, 63)
-- With no key to clear (touch) it stands in the card's middle, as the kit does.
local PICTURE_CENTER_TOUCH = Vector2.new(CARD / 2, PICTURE_CENTER.Y)
local PICTURE_SIZE = 126
local PICTURE_TILT = GunPicture.CARD_TILT
-- The HEALTH card's first-aid kit, where his glyph sits: its box, high on the card as the gun is (the row under it is
-- the price's), and the swing a light across the card gives it.
local KIT_CENTER = Vector2.new(84, 58)
local KIT_SIZE = 98
local KIT_SWING = 10
local DEAL_RISE = 22
local TEXT_DEAL_RISE = 11
local LEAVE_RISE = 12
-- The name's room across the band, and how far apart its two rows stand when it takes two (the band has the height).
local NAME_ROOM = CARD - NAME.X * 2
local NAME_ROW_PITCH = 20
-- A change in the name's place (TCardSpec.Change): what changes, small, over the change at the name's own size.
local CHANGE_TOP = -12
local CHANGE_FOOT = 8
-- The card as a buy lands: a tilt that swings out and back and dies, and a refused click's shake this far to each
-- side (Motion.Shake).
local WOBBLE_DEG = 5
local JOLT = 7
-- Under the hand: how much the picture grows with the card's rise.
local PICTURE_RISE = 0.08
-- A story hides a card until it is taught (hudLocks): the weapon card stands in the HEALTH card's place while that one
-- is hidden and moves down to its own as HEALTH comes in, on the hotbar row's spring (Charges' Spread).
local Lift = table.freeze({
	PERIOD = 0.3,
	DAMPING = 0.85,
})
-- Under this much of its size a card coming in is not drawn.
local GONE = 0.02

local PACKS = table.freeze({
	{
		Value = "+$99,999",
		Amount = 99999,
		Robux = RunProductsCore.ROBUX.GoldPackLarge,
		ProductId = EProducts.GoldPackLarge,
	},
	{
		Value = "+$1,000",
		Amount = 1000,
		Robux = RunProductsCore.ROBUX.GoldPackSmall,
		ProductId = EProducts.GoldPackSmall,
	},
})
-- A pack as it is bought (state.GoldPack): its slab swells and goes white, and a light crosses it.
local BOUGHT_SECONDS = 0.5
local BOUGHT_POP = 0.12
local BOUGHT_FLASH = 0.8
-- Under the hand: how much the coins grow with the slab's rise.
local PACK_COINS_RISE = 0.18
-- A buy refused for want of Gold anywhere (state.GoldDeniedAt): the packs beckon, a light invitation beside the
-- refused card's hard knock, which stays the refusal. Each swells by BECKON_POP and wobbles BECKON_DEG each way, dying
-- over BECKON_SECONDS, the second BECKON_STAGGER after the first.
local BECKON_SECONDS = 0.75
local BECKON_DEG = 6
local BECKON_POP = 0.08
local BECKON_STAGGER = 0.08

local Upgrades = {}

-- The HUD's card, for what is laid out by it (Items).
Upgrades.Card = Card

-- A Robux buy's price over the top edge of the slab it is put in, as the packs wear theirs: a green word tag
-- (Components.Tag) with Roblox's glyph. `isCentred`: in the middle of the edge, for a small card.
function Upgrades.PriceTag(robux: number, isCentred: boolean?): Frame
	return Components.Tag({
		Accent = Palette.Green,
		Icon = "Robux",
		Text = Components.Commas(robux),
		Height = TAG_HEIGHT,
		TextSize = TAG_TEXT,
	}, {
		Name = "Price",
		AnchorPoint = Vector2.new(if isCentred then 0.5 else 1, 0),
		Position = if isCentred then UDim2.new(0.5, 0, 0, TAG_TOP) else UDim2.new(1, -TAG_RIGHT, 0, TAG_TOP),
		ZIndex = 4,
	})
end

-- The weapon card picture's side and lean, for the bought gun's flight (WeaponUpgrade; its centre is Build's).
Upgrades.PICTURE_SIZE = PICTURE_SIZE
Upgrades.PICTURE_TILT = PICTURE_TILT
-- The HEALTH card's picture: its centre on the screen and its side, for the bought kit's flight (HealthUpgrade).
Upgrades.HEALTH_PICTURE = UDim2.fromOffset(LEFT + KIT_CENTER.X, TOP + KIT_CENTER.Y)
Upgrades.HEALTH_PICTURE_SIZE = KIT_SIZE

-- What a card's picture is told of the card's motion, each 0 to 1: `Leaving` as what was bought goes (1 at rest,
-- when it is gone), `Deal` as the next offer comes in (1 at rest), `Ready` as the light crosses a card that became
-- affordable (1 at rest), `ReadyPop`, the lift that light gives (0 at rest), and `Rise`, the card's rise under the
-- hand (0 at rest).
type TCardMotion = {
	Leaving: () -> number,
	Deal: () -> number,
	Ready: () -> number,
	ReadyPop: () -> number,
	Rise: () -> number,
}

-- One card of the column. `Top` is where it stands (design px down), `Presence` 0 hidden, 1 in place, past 1 for a
-- moment on the way in. `Stamps` is its part of the HUD's state and `Timing` the show its buy runs on
-- (WeaponUpgrade.Timing's names). `Label` and `Cost` are asked with true for what was just bought, while it leaves
-- the card, and false for what is on offer; a nil cost is a card with nothing left to sell.
type TCardSpec = {
	Name: string,
	Top: () -> number,
	Presence: () -> number,
	Stamps: Types.TWeaponUpgrade | Types.THealthUpgrade,
	Timing: { [string]: number },
	Key: Enum.KeyCode,
	PadKey: Enum.KeyCode,
	Activated: () -> (),
	Label: (isLeaving: boolean) -> string,
	-- What the buy changes, before and after, shown under the label; the function gives nil for an offer with none.
	Change: ((isLeaving: boolean) -> string?)?,
	Cost: (isLeaving: boolean) -> number?,
	Picture: (motion: TCardMotion) -> GuiObject,
}

-- A card selling the next step of something. Green when the Gold covers it and steel when not, as his are; gold and
-- MAX once there is nothing left to buy. A buy punches it gold, sends what was bought off (the show's own module)
-- and deals the next one up with its price counting in.
-- `words` as one row, or cut at the space nearest its middle into two when one row would be drawn under
-- TextFit.LEAST in NAME_ROOM.
local function nameRows(words: string): { string }
	if TextFit.Width(words, TextFit.LEAST) <= NAME_ROOM then return { words } end
	local middle = #words / 2
	local best: number? = nil
	local at = string.find(words, " ", 1, true)
	while at do
		if not best or math.abs(at - middle) < math.abs(best - middle) then best = at end
		at = string.find(words, " ", at + 1, true)
	end
	if not best then return { words } end

	return { string.sub(words, 1, best - 1), string.sub(words, best + 1) }
end

local function upgradeCard(spec: TCardSpec): TextButton
	local stamps = spec.Stamps
	local timing = spec.Timing
	local isMaxed = function()
		return spec.Cost(false) == nil
	end
	local hand = Hand.React("Take", function()
		return stamps.CanAfford() and not isMaxed()
	end)

	-- Seconds since the last buy, held at the show's length once it is over. Derived, so what runs off the buy alone
	-- is not worked out again on the frames the clock runs for a press, a refusal or the light.
	local since = derive(function(): number
		return math.min(stamps.Clock() - stamps.BoughtAt(), timing.TOTAL)
	end)

	local punch = function(): number
		local k = Motion.Fade(since(), 0, timing.PUNCH)
		return k * k
	end

	-- A dip as the ask goes out, before the server's word.
	local press = function(): number
		return Motion.Bump(Motion.Progress(stamps.Clock(), stamps.AskedAt(), timing.PRESS))
	end

	local wobble = function(): number
		local t = Motion.Progress(since(), 0, timing.PUNCH)
		if t >= 1 then return 0 end
		return WOBBLE_DEG * math.sin(t * math.pi * 3) * (1 - t) * (1 - t)
	end

	local jolt = function(): number
		local at = stamps.DeniedAt()
		return JOLT * Motion.Shake(Motion.Progress(stamps.Clock(), at, timing.JOLT), at)
	end

	local denied = function(): number
		return Motion.Fade(stamps.Clock(), stamps.DeniedAt(), timing.DENIED)
	end

	-- 0 to 1 as the next offer deals in after a buy; 1 at rest.
	local deal = function(): number
		return Motion.Progress(since(), 0, timing.DEAL, timing.DEAL_AT)
	end

	-- 0 to 1 as what was bought leaves the card, before the deal; 1 at rest, when it is not drawn.
	local leaving = function(): number
		return math.clamp(since() / timing.DEAL_AT, 0, 1)
	end

	-- The light sweeping the card as it becomes affordable, and the lift it gives the picture.
	local ready = function(): number
		return Motion.Progress(stamps.Clock(), stamps.ReadyAt(), timing.READY)
	end

	local readyPop = function(): number
		return Motion.Bump(ready())
	end

	local base = function(): Color3
		return if isMaxed() then Palette.Gold elseif stamps.CanAfford() then Palette.Green else Palette.Steel
	end
	local accent = function(): Color3
		return base():Lerp(Palette.Gold, punch())
	end

	local label = function(): string
		return spec.Label(leaving() < 1)
	end

	local price = function(): string
		if leaving() < 1 then
			local paid = spec.Cost(true)
			return if paid then `${Components.Commas(paid)}` else ""
		end

		local cost = spec.Cost(false)
		if not cost then return Translate.Mark("MAX") end
		local roll = Motion.Progress(since(), 0, timing.ROLL, timing.ROLL_AT)
		return `${Components.Commas(math.floor(cost * Motion.Out(roll) + 0.5))}`
	end

	-- Text that fades up and out as the buy leaves, and rises into place as the next deals in.
	local textTransparency = function(): number
		if leaving() < 1 then return leaving() end
		return 1 - deal()
	end

	local textRise = function(): number
		if leaving() < 1 then return -LEAVE_RISE * leaving() end
		return TEXT_DEAL_RISE * (1 - Motion.Decelerate(deal()))
	end

	-- In the player's language, cut here, so the lettered rows below draw it as it is.
	local rows = derive(function(): { string }
		return nameRows(Translate.T(label()))
	end)
	local change = derive(function(): string?
		return if spec.Change then spec.Change(leaving() < 1) else nil
	end)
	-- Row `index` of a name on `count` rows, nil while the name stands otherwise.
	local function rowOf(index: number, count: number): () -> string?
		return function()
			local shown = rows()
			return if #shown == count and not change() then shown[index] else nil
		end
	end
	-- A row of the band, drawn while `words` gives any.
	local function bandRow(name: string, offset: number, size: number, words: () -> string?): Frame
		return Lettered.Words({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0, NAME.Y + NAME_TEXT / 2 + offset + math.round(textRise()))
			end,
			IsVerbatim = true,
			Text = function()
				return words() or ""
			end,
			Size = size,
			Color = accent,
			MaxWidth = NAME_ROOM,
			TextTransparency = textTransparency,
			ZIndex = 3,
			Visible = function()
				return words() ~= nil
			end,
		})
	end

	return Components.Button({
		Name = spec.Name,
		Visible = function()
			return spec.Presence() > GONE
		end,
		Position = function()
			return UDim2.fromOffset(LEFT, math.round(spec.Top()))
		end,
		Size = UDim2.fromOffset(CARD, CARD),
		BackgroundTransparency = 1,
		Activated = function()
			hand.Commit()
			spec.Activated()
		end,
		hand.Events,
		Components.Card({
			Accent = base,
			IsStepped = true,
			LitAccent = Palette.Gold,
			Lit = punch,
			Glow = accent,
			Band = BAND,
			GlowTransparency = function()
				return 0.7 - math.max(0.55 * punch(), 0.3 * readyPop(), 0.4 * hand.Light())
			end,
			Brackets = hand.Rise,
			BracketTransparency = function()
				return 0.65 - 0.35 * hand.Light()
			end,
		}, {
			Name = "Card",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Position = function()
				return UDim2.new(0.5, math.round(jolt()), 0.5, 0)
			end,
			Rotation = wobble,
			create("UIScale")({
				Scale = function()
					return spec.Presence() * (hand.Scale() - 0.06 * press() + 0.14 * punch())
				end,
			}),
			spec.Picture({ Leaving = leaving, Deal = deal, Ready = ready, ReadyPop = readyPop, Rise = hand.Rise }),
			-- Lettered as the ability cards' prices are: gold, flushing pink on a refusal.
			Lettered.Words({
				Name = "Price",
				Position = function()
					return UDim2.fromOffset(PRICE.X, PRICE.Y + math.round(textRise()))
				end,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = PRICE_TEXT,
				ZIndex = 3,
				Color = function()
					return Palette.Gold:Lerp(Palette.Pink, denied())
				end,
				TextTransparency = textTransparency,
				Text = price,
			}),
			-- Lettered in the card's accent on its band, shrunk to fit its width; a long translation takes two rows.
			bandRow("Name", 0, NAME_TEXT, rowOf(1, 1)),
			bandRow("Name1", -NAME_ROW_PITCH / 2, TextFit.LEAST, rowOf(1, 2)),
			bandRow("Name2", NAME_ROW_PITCH / 2, TextFit.LEAST, rowOf(2, 2)),
			if spec.Change
				then {
					bandRow("Changed", CHANGE_TOP, TextFit.LEAST, function()
						return if change() then Translate.T(label()) else nil
					end),
					bandRow("Change", CHANGE_FOOT, NAME_TEXT, change),
				}
				else {},
			Components.KeyBadge(spec.Key, KEY_SIZE, {
				Position = UDim2.fromOffset(KEY.X, KEY.Y),
				ZIndex = 3,
			}, spec.PadKey),
			Components.Sheen(Hand.Sheen(hand, ready), 4),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 4,
				BackgroundTransparency = function()
					return 1 - math.max(0.7 * punch(), hand.Wash())
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	}) :: TextButton
end

-- What a card's picture does as its card deals: gone while what was bought flies off it, then risen into place.
local function dealtTransparency(motion: TCardMotion): () -> number
	return function()
		return if motion.Leaving() < 1 then 1 else 1 - motion.Deal()
	end
end

local function dealtPosition(motion: TCardMotion, centerOf: () -> Vector2): () -> UDim2
	return function()
		local center = centerOf()
		local rise = if motion.Leaving() < 1 then 0 else DEAL_RISE * (1 - Motion.Decelerate(motion.Deal()))
		return UDim2.fromOffset(center.X, center.Y + math.round(rise))
	end
end

local function gunCenter(): Vector2
	return if Pad.IsTouch() then PICTURE_CENTER_TOUCH else PICTURE_CENTER
end

local function kitCenter(): Vector2
	return KIT_CENTER
end

-- The step on offer, or the last one in hand once the ladder is climbed.
local function shownStep(state: Types.THudState)
	return state.Weapon.Offer() or state.Weapon.Held()
end

-- HEALTH: the first-aid kit, the next level's price. A buy throws the kit into the health bar (HealthUpgrade).
local function healthCard(state: Types.THudState, actions: Types.TActions): TextButton
	local vital = state.Vital
	return upgradeCard({
		Name = "Health",
		Top = function()
			return TOP
		end,
		Presence = hudLocks.PresenceOf("Health"),
		Stamps = vital,
		Timing = HealthUpgrade.Timing,
		Key = state.Keys.Health,
		PadKey = state.PadKeys.Health,
		Activated = function()
			actions.UpgradeHealth()
		end,
		Label = function()
			return "HEALTH"
		end,
		Cost = function(isLeaving: boolean)
			return if isLeaving then vital.Paid() else vital.Price()
		end,
		Picture = function(motion: TCardMotion)
			return Components.Picture(EIcons.HealthKit, {
				Rotation = function()
					return KIT_SWING * Motion.Swing(motion.Ready())
				end,
				ImageTransparency = dealtTransparency(motion),
				Name = "Kit",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(KIT_SIZE, KIT_SIZE),
				ZIndex = 2,
				Position = dealtPosition(motion, kitCenter),
				create("UIScale")({
					Scale = function()
						return 1 + 0.12 * motion.ReadyPop() + PICTURE_RISE * motion.Rise()
					end,
				}),
			})
		end,
	})
end

-- The weapon: the gun of the next step and its price. A buy sends its gun off to the hands (WeaponUpgrade). `top` is
-- where it stands now.
local function weaponCard(state: Types.THudState, actions: Types.TActions, top: () -> number): TextButton
	local weapon = state.Weapon
	return upgradeCard({
		Name = "Weapon",
		Top = top,
		Presence = hudLocks.PresenceOf("Weapon"),
		Stamps = weapon,
		Timing = WeaponUpgrade.Timing,
		Key = state.Keys.Upgrade,
		PadKey = state.PadKeys.Upgrade,
		Activated = function()
			actions.UpgradeWeapon()
		end,
		Label = function(isLeaving: boolean)
			local step = if isLeaving then weapon.Held() else shownStep(state)
			if not step then return "" end
			return if step.Change then Translate.Mark("DAMAGE") else step.Label
		end,
		Change = function(isLeaving: boolean)
			local step = if isLeaving then weapon.Held() else shownStep(state)
			return if step then step.Change else nil
		end,
		Cost = function(isLeaving: boolean)
			local step = if isLeaving then weapon.Held() else weapon.Offer()
			return if step then step.Price else nil
		end,
		Picture = function(motion: TCardMotion)
			-- Its render (no ViewportFrame), turned in the card's plane.
			return GunPicture.Gun(function()
				local step = shownStep(state)
				return if step then DataCore.Weapons.ById[step.Gun] else nil
			end, {
				Rotation = PICTURE_TILT,
				Transparency = dealtTransparency(motion),
				Even = true,
				Rim = GunPicture.DARK_RIM,
			}, {
				Name = "Gun",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(PICTURE_SIZE, PICTURE_SIZE),
				ZIndex = 2,
				Position = dealtPosition(motion, gunCenter),
				create("UIScale")({
					Scale = function()
						return 1 + 0.12 * motion.ReadyPop() + PICTURE_RISE * motion.Rise()
					end,
				}),
			})
		end,
	})
end

local function pack(state: Types.THudState, index: number, actions: Types.TActions): TextButton
	local product = PACKS[index]
	-- 0 to 1 through the moment this pack is bought; 1 at rest, and for the other pack. Derived, so the frames it
	-- is not moving redraw nothing here.
	local bought = derive(function(): number
		if state.GoldPack.Amount() ~= product.Amount then return 1 end
		return Motion.Progress(state.Now(), state.GoldPack.At(), BOUGHT_SECONDS)
	end)
	local pop = function(): number
		local k = 1 - bought()
		return k * k
	end
	-- 0 to 1 through the beckon after a refused buy; 1 at rest.
	local beckoned = derive(function(): number
		return Motion.Progress(state.Now(), state.GoldDeniedAt() + BECKON_STAGGER * (index - 1), BECKON_SECONDS)
	end)
	local beckon = function(): number
		local t = beckoned()
		if t >= 1 then return 0 end
		return (1 - t) * (1 - t)
	end
	local hand = Hand.React("Take")
	local presence = hudLocks.PresenceOf("GoldPacks")

	-- Anchored at its centre, so it swells from the middle.
	return Components.Button({
		Name = `Pack{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(PACK_LEFT + PACK.X / 2, PACK_TOP + PACK_STEP * (index - 1) + PACK.Y / 2),
		Size = UDim2.fromOffset(PACK.X, PACK.Y),
		BackgroundTransparency = 1,
		Activated = function()
			hand.Commit()
			actions.BuyProduct(product.ProductId)
		end,
		Visible = function()
			return Switched.IsProductOn(product.ProductId) and hudLocks.Shown("GoldPacks")
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local swell = BOUGHT_POP * pop() + BECKON_POP * math.sin(math.pi * math.min(beckoned() * 2, 1))
				return presence() * (hand.Scale() + swell)
			end,
		}),
		Components.Slab({
			Kind = "Gold",
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.35 * hand.Light()
			end,
		}, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Rotation = function()
				return BECKON_DEG * math.sin(beckoned() * math.pi * 4) * beckon()
			end,
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 5,
				BackgroundTransparency = function()
					return 1 - math.max(BOUGHT_FLASH * pop(), hand.Wash(), 0.35 * beckon())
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
			-- The sack and the Gold it brings, lettered in the slab's gold.
			Lettered.Picture({
				Picture = EIcons.GoldSack,
				Longest = PACK_COINS_SIZE,
				LetterSize = PACK_TEXT,
				Color = Components.SlabColor("Gold"),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(PACK_COINS.X, PACK_COINS.Y),
				ZIndex = 3,
				create("UIScale")({
					Scale = function()
						return 1 + PACK_COINS_RISE * hand.Rise()
					end,
				}),
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, PACK_VALUE, 0.5, 0),
				Text = product.Value,
				Size = PACK_TEXT,
				Color = Components.SlabColor("Gold"),
				MaxWidth = PACK.X - PACK_VALUE - 8,
				IsVerbatim = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 3,
			}),
			Upgrades.PriceTag(product.Robux),
		}),
	})
end

-- The column, and where the weapon card's picture's centre is on the screen now, for the bought gun's flight to start
-- from (WeaponUpgrade).
function Upgrades.Build(state: Types.THudState, actions: Types.TActions): (Frame, () -> UDim2)
	-- 1 with the HEALTH card drawn above the weapon card, 0 with the weapon card in its place.
	local lift = Hand.Spring(function(): number
		return if hudLocks.Shown("Health") then 1 else 0
	end, Lift.PERIOD, Lift.DAMPING)
	local weaponTop = function(): number
		return TOP + STEP * lift()
	end
	local children = { healthCard(state, actions), weaponCard(state, actions, weaponTop) }
	for index in PACKS do
		table.insert(children, pack(state, index, actions))
	end

	return create("Frame")({
		Name = "Upgrades",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return state.Phase() ~= "Ended"
		end,
		Lettered.Words({
			Name = "Title",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(LEFT, TITLE_TOP + TITLE_TEXT / 2),
			Size = TITLE_TEXT,
			Color = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "UPGRADES",
			ZIndex = 2,
			Visible = function()
				return hudLocks.Shown("Health") or hudLocks.Shown("Weapon")
			end,
		}),
		children,
	}),
		function(): UDim2
			local center = gunCenter()
			return UDim2.fromOffset(LEFT + center.X, math.round(weaponTop() + center.Y))
		end
end

return Upgrades
