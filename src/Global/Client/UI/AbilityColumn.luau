--!nonstrict
-- The ABILITIES column on the right (UIMatt.md, Abilities), his cards on his drawn rects: the class's two abilities,
-- then his ULT card with its charge bar beside it, for the class's ultimate. One part wherever a class's abilities are
-- cast: the match's HUD (HudController/Shop, which adds CHARGE NOW under it) and the lobby's shooting range
-- (RangeController). Its card is the HUD's card (Card), which the match's upgrades column draws as well.
-- Each card draws its ability's card picture rendered (AbilityPicture.Icon), as the classes screen draws it live.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityPicture = require(script.Parent.AbilityPicture)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local source = vide.source
local untrack = vide.untrack
local Palette = Theme.Palette
local Font = Theme.Font

-- The HUD's card at 1080 (the abilities' and the match's upgrades column's, Upgrades): his drawn rects grown for a
-- phone. At his 150 px a card's name drew 5 pt on a phone, so the cards are 172 (Survive a Million Monkeys' are 173 on
-- the same phone) and stand higher.
-- 4 px over his: under a press the cards' brackets reach 16 px up, to the foot of his title's words.
local TITLE_TOP = 176
local TITLE_TEXT = 22
local TOP = 214
local CARD = 172
-- 24 px between cards: under a press a card's brackets reach 16 px out.
local STEP = 196
-- The key in the top right corner, as far in from the top as from the side: nearer, it touches the card's edge (the
-- lobby rail's cards keep theirs as far, CARD_PAD_INSET).
local KEY_SIZE = 34
local KEY_INSET = 12
local KEY = Vector2.new(CARD - KEY_SIZE - KEY_INSET, KEY_INSET)
local PRICE = Vector2.new(14, 82)
local PRICE_TEXT = 32
-- The band is the lobby cards' (ItemCard's), one line of name: the name never wraps, a long one shrinks to fit. It
-- stands on the card's 3 px edge (Components.Card's), not on its foot: PLATE_TOP is where it starts, NAME the top left
-- of the name's one-line box, in the band's middle.
local BAND = 44
local PLATE_TOP = CARD - 3 - BAND
local NAME_TEXT = 22
local NAME = Vector2.new(14, PLATE_TOP + (BAND - NAME_TEXT) / 2)
-- A name too long for one line at TextFit.LEAST (a longer language's) takes two of these, LINE_GAP apart, in the band.
local NAME_LINES_TEXT = 18
local NAME_LINE_GAP = 2
-- His drawn rects at 1080: the cards' left edge from the screen's right, the title's right edge, and the glyph inside a
-- card; the charge bar beside the ULT card. The column ends above Roblox's jump button on a phone.
local RIGHT = 40 + CARD
local TITLE_RIGHT = 32
local GLYPH = Vector2.new(86, 60)
-- An ability's picture on its card: the box it was fitted to (its centre is the glyph's). Its drop in the box (the card's
-- lit top edge leaves less room over the glyph than the band under it) is in the render (Assets/ui/rendered/live).
local PICTURE = 114
-- What the model does on its card: grown with the card's rise under the pointer, punched and swung as the ability is
-- used and as it comes ready (shares of its size, deg), and on the ULT card breathing while it waits to be fired.
local Gesture = table.freeze({
	HOVER = 0.08,
	USED_POP = 0.26,
	USED_SPIN = -16,
	READY_POP = 0.3,
	READY_SPIN = 14,
	BREATH = 0.06,
	BREATH_SPIN = 4,
})
-- The charge bar's tag stands 18 px off the ULT card, 2 past its brackets at a press (his 16).
local CHARGE_RIGHT = RIGHT + 62
local CHARGE_BAR = Vector2.new(7, 36)
local CHARGE_BAR_SIZE = Vector2.new(30, 136)
local CHARGE_TAG = Vector2.new(44, 30)
local CHARGE_TEXT = 20
local CHARGE_EDGE = Color3.fromRGB(144, 109, 44)
-- A finger on the ULT card casts it as it lifts, and is let off when it lifts this far (a share of the card) outside
-- it: the card goes red and reads CANCEL from there. The hold and the slide off are springs.
local CANCEL_MARGIN = 0.15
local HOLD_PERIOD = 0.12
local HOLD_DAMPING = 0.8
local CANCEL_RED = Color3.fromRGB(230, 60, 72)
-- A bolt landing whitens the bar's fill this much (its tag by the tag's own flash), falling off over LANDED_SECONDS:
-- landings 30 to 70 ms apart keep it hot for the whole stream, a colour and never a kick.
local LANDED_SECONDS = 0.22
local LANDED_FILL = 0.75
-- A refused click shakes the card this far to each side (Motion.Shake).
local JOLT = 7
local JOLT_SECONDS = 0.16
local PLACED_SECONDS = 0.4
local PLACING_HZ = 1.6
-- The ULT card as its meter fills: the pop, the light across it.
local CHARGED_SECONDS = 0.5
-- An ability's card as it is used and as it comes ready, and how dark its cooldown's shade is.
local USED_SECONDS = 0.3
local USED_DIP = 0.1
local READY_POP = 0.14
local SHADE = 0.3
-- A cooldown's shade and the ultimate's bar move in this many steps, about one a pixel: a card is laid out again once
-- its step changes, not every frame.
local COOLDOWN_STEPS = 96
local CHARGE_STEPS = 114

export type Source<T> = vide.Source<T>
export type TKey = () -> Enum.KeyCode?

-- One of the class's abilities on its card. Stamps are UiClock time.
export type TAbilitySlot = {
	Slot: number,
	-- What the slot casts, as the class the server last named has it (TState.ClassId says when these four change):
	-- its name, its card picture rendered (TAbility.Icon) and its colour below.
	Name: string,
	Kind: string,
	Icon: string,
	Key: TKey,
	-- The same on a pad.
	PadKey: TKey,
	Accent: Color3,
	-- Gold a use costs, after Discount (0: free, as in the shooting range).
	Cost: Source<number>,
	-- How much of its cooldown is left, 1 to 0 in the slot's own pixels, and in whole seconds (0 while its last cast is
	-- still out, until it is known).
	Cooling: Source<number>,
	Seconds: Source<number>,
	-- The last use, the last press refused, and the moment its cooldown last ran out.
	UsedAt: Source<number>,
	DeniedAt: Source<number>,
	ReadyAt: Source<number>,
}

-- The class's ultimate, on its card and the charge bar beside it.
export type TUltimate = {
	Slot: number,
	-- The class's ultimate, as TAbilitySlot's.
	Name: string,
	Kind: string,
	Icon: string,
	Key: TKey,
	PadKey: TKey,
	-- The meter, 0 to 1 in the bar's own pixels, and whether it is full.
	Charge: Source<number>,
	IsReady: Source<boolean>,
	-- How much of the ultimate's time is left while it is out, 1 to 0; 0 when it is not.
	Burning: Source<number>,
	-- The moment the meter last filled, the last use and the last press refused.
	ChargedAt: Source<number>,
	UsedAt: Source<number>,
	DeniedAt: Source<number>,
	-- CHARGE NOW under it in a match (HudController/Shop): whether the product exists, the moment a bought fill arrived
	-- (its bolts thrown) and the last bolt landing in the bar.
	CanBuy: boolean,
	BoughtAt: Source<number>,
	LandedAt: Source<number>,
}

-- What the column reads: the UI clock while a gesture runs and the breathing one, the class the cards are drawn for,
-- the Gold the casts are paid from, and the cards.
export type TState = {
	Now: Source<number>,
	Breath: Source<number>,
	ClassId: Source<number>,
	Gold: Source<number>,
	Abilities: { TAbilitySlot },
	Ultimate: TUltimate,
}

export type TActions = {
	CastAbility: (slot: number) -> (),
}

local AbilityColumn = {}

-- The HUD's card, which the match's upgrades column draws as well.
AbilityColumn.Card = table.freeze({
	TITLE_TOP = TITLE_TOP,
	TITLE_TEXT = TITLE_TEXT,
	TOP = TOP,
	SIZE = CARD,
	STEP = STEP,
	KEY = KEY,
	KEY_SIZE = KEY_SIZE,
	PRICE = PRICE,
	PRICE_TEXT = PRICE_TEXT,
	BAND = BAND,
	PLATE_TOP = PLATE_TOP,
	NAME = NAME,
	NAME_TEXT = NAME_TEXT,
})
-- The column's right edge and the charge bar's, from the screen's right, for what stands under it (CHARGE NOW).
AbilityColumn.RIGHT = RIGHT
AbilityColumn.CHARGE_RIGHT = CHARGE_RIGHT
-- A card's picture: its middle in the card and its side, for what flies into it (HudController/ReadyTag).
AbilityColumn.PICTURE_AT = GLYPH
AbilityColumn.PICTURE_SIZE = PICTURE
-- The charge bar's far edge, its brackets past it, for what stands beside the ULT card (UI/Spotlight's call).
AbilityColumn.CHARGE_LEFT = CHARGE_RIGHT + 16
-- Each ability's card colour, by kind (AccentOf).
local ACCENTS: { [string]: Color3 } = table.freeze({
	Decoy = Palette.Pink,
	FoamCannon = Palette.Steel,
	BullRush = Palette.Gold,
	GhostAxe = Palette.Pink,
	-- As on the classes screen.
	SlimeBall = Palette.Steel,
	BouncePad = Palette.Violet,
	FireBreath = Palette.Pink,
	FireTornado = Palette.Steel,
})

-- The card colour of an ability of `kind` (steel for a kind with none of its own).
function AbilityColumn.AccentOf(kind: string): Color3
	return ACCENTS[kind] or Palette.Steel
end

-- How much of a cooldown `length` seconds long is left with `left` to go (TAbilitySlot.Cooling), in the shade's steps.
function AbilityColumn.Cooling(left: number, length: number): number
	return math.ceil(math.min(left / length, 1) * COOLDOWN_STEPS) / COOLDOWN_STEPS
end

-- The ultimate's meter at `share` of full (TUltimate.Charge), in the bar's steps: rounded down, never full before it is.
function AbilityColumn.Charge(share: number): number
	return math.floor(share * CHARGE_STEPS) / CHARGE_STEPS
end

-- How much of the ultimate's time is left with `left` of its `seconds` to go (TUltimate.Burning), in the bar's steps:
-- 0 once it is over.
function AbilityColumn.Burning(left: number, seconds: number): number
	if left <= 0 then return 0 end
	-- More left than its span (an ultimate whose bar holds full through a lead-in) is a full bar.
	return math.min(math.ceil(left / math.max(seconds, 1e-3) * CHARGE_STEPS) / CHARGE_STEPS, 1)
end

-- The cards take `class`'s abilities once it is another than they are drawn for (the server names the class after
-- they are built); what draws them hears of it through ClassId.
function AbilityColumn.FollowClass(state: TState, class: TData.TClass)
	if class.Id == state.ClassId() then return end
	for slot, card in state.Abilities do
		local ability = class.Abilities[slot]
		if not ability then continue end
		card.Name, card.Kind, card.Icon = ability.Name, ability.Kind, ability.Icon
		card.Accent = AbilityColumn.AccentOf(ability.Kind)
	end
	local ultimate = state.Ultimate
	ultimate.Name, ultimate.Kind, ultimate.Icon = class.Ultimate.Name, class.Ultimate.Kind, class.Ultimate.Icon
	state.ClassId(class.Id)
end

-- Ability `kind`'s card picture rendered (AbilityPicture.Icon: no ViewportFrame) where a card's glyph sits. `spec`
-- holds Icon and the sources Rotation (a turn in the card's plane, deg), Transparency and Scale. The Decoy's is a
-- plain body (the doll thrown is the player's own).
local function modelPicture(kind: string, spec: { [string]: any }): ImageLabel
	return AbilityPicture.Icon(kind, spec, {
		Position = UDim2.fromOffset(GLYPH.X, GLYPH.Y),
		Size = UDim2.fromOffset(PICTURE, PICTURE),
		ZIndex = 3,
	})
end

-- `words` in two lines, broken at the space that leaves the wider of them narrowest; one line when it holds no space.
local function inTwo(words: string): { string }
	local best: { string } = { words }
	local bestWidth = math.huge
	local at = string.find(words, " ", 1, true)
	while at do
		local first, second = string.sub(words, 1, at - 1), string.sub(words, at + 1)
		local width = math.max(TextFit.Width(first, NAME_LINES_TEXT), TextFit.Width(second, NAME_LINES_TEXT))
		if width < bestWidth then
			best, bestWidth = { first, second }, width
		end
		at = string.find(words, " ", at + 1, true)
	end

	return best
end

-- A card's name on its band, in the card's accent: one line shrunk to the band's width, or two where the player's
-- language makes it too long for one at TextFit.LEAST (the band holds two). Translated here, so drawn verbatim.
local function cardName(words: () -> string, color: () -> Color3): () -> { Instance }
	local room = CARD - NAME.X * 2
	return function()
		local shown = Translate.T(words())
		return untrack(function()
			local lines = if TextFit.Width(shown, TextFit.LEAST) > room then inTwo(shown) else { shown }
			local count = #lines
			local size = if count == 1 then NAME_TEXT else NAME_LINES_TEXT
			local pieces = table.create(count)
			for index, line in lines do
				local offset = (index - (count + 1) / 2) * (size + NAME_LINE_GAP)
				pieces[index] = Lettered.Words({
					Name = if count == 1 then "Name" else `Name{index}`,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0, math.round(PLATE_TOP + BAND / 2 + offset)),
					Text = line,
					IsVerbatim = true,
					Size = size,
					Color = color,
					MaxWidth = room,
					ZIndex = 4,
				})
			end

			return pieces
		end)
	end
end

-- An ability's card: in its own colour with its price in Gold while it can be used (FREE when it costs nothing); steel
-- when the Gold is short, and under a shade that drains off the top with the seconds left while it cools. A use punches
-- it down and flashes it, the moment it is ready again it pops with a light across its face, and a press it refuses
-- knocks it sideways.
local function abilityCard(state: TState, actions: TActions, index: number): TextButton
	local ability = state.Abilities[index]
	local isCooling = function(): boolean
		return ability.Cooling() > 0
	end

	local canUse = function(): boolean
		return not isCooling() and state.Gold() >= ability.Cost()
	end
	local abilityAccent = function(): Color3
		state.ClassId()
		return if canUse() then ability.Accent else Palette.Steel
	end
	local hand = Hand.React("Take", canUse)

	local used = function(): number
		local k = Motion.Fade(state.Now(), ability.UsedAt(), USED_SECONDS)
		return k * k
	end

	-- 0 to 1 through the moment it comes ready; 1 at rest.
	local ready = function(): number
		return Motion.Progress(state.Now(), ability.ReadyAt(), CHARGED_SECONDS)
	end

	local jolt = function(): number
		local at = ability.DeniedAt()
		return JOLT * Motion.Shake(Motion.Progress(state.Now(), at, JOLT_SECONDS), at)
	end

	local lock: hudLocks.TName = if index == 1 then "Ability1" else "Ability2"
	local presence = hudLocks.PresenceOf(lock)
	return Components.Button({
		Name = `Ability{index}`,
		Visible = function()
			return hudLocks.Shown(lock)
		end,
		Position = UDim2.new(1, -RIGHT, 0, TOP + STEP * (index - 1)),
		Size = UDim2.fromOffset(CARD, CARD),
		BackgroundTransparency = 1,
		Activated = function()
			hand.Commit()
			actions.CastAbility(ability.Slot)
		end,
		hand.Events,
		Components.Card({
			Accent = abilityAccent,
			IsStepped = true,
			Band = BAND,
			Brackets = hand.Rise,
			BracketTransparency = function()
				return 0.65 - 0.35 * hand.Light()
			end,
			GlowTransparency = function()
				if not canUse() then return 0.9 end
				local pop = 1 - ready()
				return 0.7 - math.max(0.5 * pop * pop, 0.4 * hand.Light())
			end,
		}, {
			Name = "Card",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Position = function()
				return UDim2.new(0.5, math.round(jolt()), 0.5, 0)
			end,
			create("UIScale")({
				Scale = function()
					local pop = 1 - ready()
					return presence() * (hand.Scale() - USED_DIP * used() + READY_POP * pop * pop)
				end,
			}),
			-- Built again when the server names another class: the card is the slot's, its picture the class's.
			function()
				state.ClassId()
				return untrack(function()
					return modelPicture(ability.Kind, {
						Icon = ability.Icon,
						Transparency = function()
							return if isCooling() then 0.3 elseif canUse() then 0 else 0.25
						end,
						Rotation = function()
							return Gesture.USED_SPIN
									* Motion.Swing(Motion.Progress(state.Now(), ability.UsedAt(), CHARGED_SECONDS))
								+ Gesture.READY_SPIN * Motion.Swing(ready())
						end,
						Scale = function()
							local pop = 1 - ready()
							return 1
								+ Gesture.HOVER * hand.Rise()
								+ Gesture.USED_POP * used()
								+ Gesture.READY_POP * pop * pop
						end,
					})
				end)
			end,
			-- Lettered: a price in gold (flushing pink on a refusal), a cooldown in the lavender of what is not ready.
			Lettered.Words({
				Name = "State",
				Position = UDim2.fromOffset(PRICE.X, PRICE.Y),
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = PRICE_TEXT,
				ZIndex = 4,
				Color = function()
					if isCooling() then return Palette.Lavender end
					return Palette.Gold:Lerp(Palette.Pink, Motion.Fade(state.Now(), ability.DeniedAt(), 0.5))
				end,
				TextTransparency = function()
					return if isCooling() or canUse() then 0 else 0.35
				end,
				Text = function()
					if isCooling() then
						local seconds = ability.Seconds()
						return if seconds > 0 then `{seconds}s` else ""
					end
					local cost = ability.Cost()
					return if cost > 0 then `${Components.Commas(cost)}` else "FREE"
				end,
			}),
			cardName(function()
				state.ClassId()
				return string.upper(ability.Name)
			end, abilityAccent),
			-- The cooldown, behind the model and over the rest of the picture's ground, not the name band: full as the
			-- ability is used, draining off the top.
			create("Frame")({
				Name = "Shade",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromOffset(0, PLATE_TOP),
				BackgroundColor3 = Palette.Ink,
				BackgroundTransparency = SHADE,
				BorderSizePixel = 0,
				ZIndex = 2,
				Visible = isCooling,
				Size = function()
					return UDim2.new(1, 0, 0, math.round(PLATE_TOP * ability.Cooling()))
				end,
			}),
			Components.KeyBadge(ability.Key, KEY_SIZE, {
				Position = UDim2.fromOffset(KEY.X, KEY.Y),
				ZIndex = 5,
			}, ability.PadKey),
			Components.Sheen(Hand.Sheen(hand, ready), 4),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 5,
				BackgroundTransparency = function()
					local pop = 1 - ready()
					return 1 - math.max(0.6 * used(), 0.45 * pop * pop, hand.Wash())
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	}) :: TextButton
end

-- His ULT card and the charge bar beside it, for the class's ultimate, and the bar's well. Steel while the meter fills
-- (the bar climbing with every kill, the tag counting the percent); gold, breathing and reading READY once it is full; a
-- flash as it is used, and the bar then drains with what is left of it. A press it refuses knocks the card sideways.
local function ultimate(state: TState, actions: TActions, top: number): ({ Frame }, Frame)
	local ult = state.Ultimate
	local hand = Hand.React("Take", ult.IsReady)
	local presence = hudLocks.PresenceOf("Ultimate")

	local isLit = function(): boolean
		return ult.IsReady() or ult.Burning() > 0
	end
	local ultAccent = function(): Color3
		return if isLit() then Palette.Gold else Palette.Steel
	end

	local breath = function(): number
		if not ult.IsReady() then return 0 end
		return 0.5 + 0.5 * math.sin(state.Breath() * math.pi * 2 * PLACING_HZ)
	end

	local used = function(): number
		local k = Motion.Fade(state.Now(), ult.UsedAt(), PLACED_SECONDS)
		return k * k
	end

	-- The moment the meter fills: 0 to 1 over the gesture, 1 at rest.
	local charged = function(): number
		return Motion.Progress(state.Now(), ult.ChargedAt(), CHARGED_SECONDS)
	end

	local jolt = function(): number
		local at = ult.DeniedAt()
		return JOLT * Motion.Shake(Motion.Progress(state.Now(), at, JOLT_SECONDS), at)
	end

	local fill = function(): number
		local burning = ult.Burning()
		return if burning > 0 then burning else ult.Charge()
	end

	-- 1 as a bought bolt lands in the bar, falling off.
	local landed = function(): number
		local k = Motion.Fade(state.Now(), ult.LandedAt(), LANDED_SECONDS)
		return k * k
	end

	-- A finger on the card: lifted on it, the ultimate goes; slid off it first, it is called off, so a thumb brushing the
	-- card in a fight costs nothing. A click and the keys cast it at once.
	local cardButton: GuiObject? = nil
	local touch: InputObject? = nil
	local isHeld = source(false)
	local isOff = source(false)
	local held = Hand.Spring(function(): number
		return if isHeld() and not isOff() then 1 else 0
	end, HOLD_PERIOD, HOLD_DAMPING)
	local off = Hand.Spring(function(): number
		return if isOff() then 1 else 0
	end, HOLD_PERIOD, HOLD_DAMPING)

	local function isOnCard(input: InputObject): boolean
		local button = cardButton
		if not button then return false end
		local size = button.AbsoluteSize
		local margin = size.X * CANCEL_MARGIN
		local at = Vector2.new(input.Position.X, input.Position.Y) - button.AbsolutePosition
		return at.X >= -margin and at.Y >= -margin and at.X <= size.X + margin and at.Y <= size.Y + margin
	end

	vide.cleanup(UserInputService.InputChanged:Connect(function(input: InputObject)
		if input ~= touch then return end
		local isNowOff = not isOnCard(input)
		if isNowOff == isOff() then return end
		isOff(isNowOff)
		SoundsCore.PlayHover()
	end))
	vide.cleanup(UserInputService.InputEnded:Connect(function(input: InputObject)
		if input ~= touch then return end
		touch = nil
		local isCast = isOnCard(input)
		isHeld(false)
		isOff(false)
		if not isCast then
			SoundsCore.PlayClick()
			return
		end
		hand.Commit()
		actions.CastAbility(ult.Slot)
	end))

	local card = Components.Button({
		Name = "Ultimate",
		Position = UDim2.new(1, -RIGHT, 0, top),
		Size = UDim2.fromOffset(CARD, CARD),
		BackgroundTransparency = 1,
		Activated = function(input: InputObject?)
			-- A finger's lift is heard above, where sliding off calls it off.
			if input and input.UserInputType == Enum.UserInputType.Touch then return end
			hand.Commit()
			actions.CastAbility(ult.Slot)
		end,
		vide.action(function(instance: Instance)
			local button = instance :: GuiObject
			cardButton = button
			button.InputBegan:Connect(function(input: InputObject)
				if touch or input.UserInputType ~= Enum.UserInputType.Touch then return end
				if input.UserInputState ~= Enum.UserInputState.Begin then return end
				touch = input
				isHeld(true)
				isOff(false)
			end)
		end),
		hand.Events,
		Components.Card({
			Accent = ultAccent,
			IsStepped = true,
			Band = BAND,
			Brackets = hand.Rise,
			BracketTransparency = function()
				return 0.65 - 0.35 * hand.Light()
			end,
			GlowTransparency = function()
				if not isLit() then return 0.9 end
				return 0.7 - math.max(0.35 * breath(), 0.5 * used(), 0.5 * (1 - charged()), 0.4 * hand.Light())
			end,
		}, {
			Name = "Card",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Position = function()
				return UDim2.new(0.5, math.round(jolt()), 0.5, 0)
			end,
			create("UIScale")({
				Scale = function()
					local pop = 1 - charged()
					return presence() * (hand.Scale() + 0.1 * used() + 0.14 * pop * pop + 0.06 * held() - 0.08 * off())
				end,
			}),
			function()
				state.ClassId()
				return untrack(function()
					return modelPicture(ult.Kind, {
						Icon = ult.Icon,
						Transparency = function()
							return if isLit() then 0 else 0.2
						end,
						Rotation = function()
							return Gesture.BREATH_SPIN * (2 * breath() - 1) * (if ult.IsReady() then 1 else 0)
								+ Gesture.READY_SPIN * Motion.Swing(charged())
								+ Gesture.USED_SPIN
									* Motion.Swing(Motion.Progress(state.Now(), ult.UsedAt(), CHARGED_SECONDS))
						end,
						Scale = function()
							local pop = 1 - charged()
							return 1
								+ Gesture.HOVER * hand.Rise()
								+ Gesture.BREATH * breath()
								+ Gesture.USED_POP * used()
								+ Gesture.READY_POP * pop * pop
						end,
					})
				end)
			end,
			Lettered.Words({
				Name = "State",
				Position = UDim2.fromOffset(PRICE.X, PRICE.Y),
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = PRICE_TEXT,
				ZIndex = 4,
				IsLeaning = true,
				Color = function()
					if isOff() then return CANCEL_RED end
					return if isLit() then Palette.Gold else Palette.Lavender
				end,
				Text = function()
					if isOff() then return "CANCEL" end
					return if ult.IsReady() then "READY" else "ULT"
				end,
			}),
			cardName(function()
				state.ClassId()
				return string.upper(ult.Name)
			end, ultAccent),
			Components.KeyBadge(ult.Key, KEY_SIZE, {
				Position = UDim2.fromOffset(KEY.X, KEY.Y),
				ZIndex = 5,
			}, ult.PadKey),
			Components.Sheen(Hand.Sheen(hand, charged), 4),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 5,
				BackgroundTransparency = function()
					local pop = 1 - charged()
					return 1 - math.max(0.6 * used(), 0.5 * pop * pop, hand.Wash(), 0.25 * held())
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			-- Slid off: the card goes red under a cross, the way it will not go.
			create("Frame")({
				Name = "Cancel",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = CANCEL_RED,
				BorderSizePixel = 0,
				ZIndex = 5,
				Visible = function()
					return off() > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - 0.45 * off()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				create("TextLabel")({
					Name = "Cross",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.4),
					Size = UDim2.fromScale(1, 0.6),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					Text = "X",
					-- A mark, not a letter.
					AutoLocalize = false,
					TextSize = function()
						return math.round(CARD * 0.42 * (0.6 + 0.4 * off()))
					end,
					TextColor3 = Palette.White,
					TextTransparency = function()
						return 1 - off()
					end,
					ZIndex = 6,
				}),
			}),
		}),
	})

	-- Inside the bar's edge, where the fill climbs (and a bought fill's bolts land).
	local well = create("Frame")({
		Name = "Well",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundColor3 = Palette.Ink,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		create("Frame")({
			Name = "Fill",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			BorderSizePixel = 0,
			Size = function()
				return UDim2.fromScale(1, fill())
			end,
			BackgroundColor3 = function()
				return Palette.Gold:Lerp(Palette.White, math.max(0.5 * breath(), 1 - charged(), LANDED_FILL * landed()))
			end,
		}),
	})

	local charge = create("Frame")({
		Name = "Charge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -CHARGE_RIGHT + CHARGE_TAG.X / 2, 0, top + (CHARGE_BAR.Y + CHARGE_BAR_SIZE.Y) / 2),
		Size = UDim2.fromOffset(CHARGE_TAG.X, CHARGE_BAR.Y + CHARGE_BAR_SIZE.Y),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = presence }),
		create("Frame")({
			Name = "Bar",
			Position = UDim2.fromOffset(CHARGE_BAR.X, CHARGE_BAR.Y),
			Size = UDim2.fromOffset(CHARGE_BAR_SIZE.X, CHARGE_BAR_SIZE.Y),
			BackgroundColor3 = CHARGE_EDGE,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			well,
		}),
		Components.Tag({
			Accent = Palette.Gold,
			IsInk = true,
			Width = CHARGE_TAG.X,
			Height = CHARGE_TAG.Y,
			TextSize = CHARGE_TEXT,
			Pad = 0,
			AutoLocalize = false,
			Flash = vide.derive(landed),
			Text = function(): string
				return tostring(math.floor(ult.Charge() * 100))
			end,
		}, { ZIndex = 2 }),
	})

	return { card, charge }, well
end

-- The column's pieces, placed on a full-screen frame at 1080, in two lists: the title and the abilities' cards, then
-- the ULT card and its charge bar, which animate every frame the ultimate is ready or burning (a screen may give them
-- a ScreenGui of their own, so the cards are not laid out again with them). Also the bar's well (where a bought fill's
-- bolts land) and the ULT card's top, for what goes under it.
function AbilityColumn.Build(state: TState, actions: TActions): ({ Instance }, { Frame }, Frame, number)
	local cards: { Instance } = {
		Lettered.Words({
			Name = "Title",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -TITLE_RIGHT, 0, TITLE_TOP + TITLE_TEXT / 2),
			Size = TITLE_TEXT,
			Color = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = "ABILITIES",
			ZIndex = 2,
			Visible = function()
				return hudLocks.Shown("Ability1")
			end,
		}),
	}
	for index in state.Abilities do
		table.insert(cards, abilityCard(state, actions, index))
	end

	local ultTop = TOP + STEP * #state.Abilities
	local ultimatePieces, well = ultimate(state, actions, ultTop)

	return cards, ultimatePieces, well, ultTop
end

return AbilityColumn
