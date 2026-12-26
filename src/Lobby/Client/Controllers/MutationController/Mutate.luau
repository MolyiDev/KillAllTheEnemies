--!nonstrict
-- The BREW page on his panel: the two shards picked (ingredient slots), the potion they make (the result card), the
-- shards held (YOUR SHARDS), how many to brew at once (countPicker) and BREW POTION, which sells that many brews for
-- Robux once the day's are used.
--
-- A brew is beats off its stamps (Brew.Times): BREW pressed pours both shards into the flask as pixels while the
-- card shakes and brightens (the wind-up, never shorter than WINDUP however fast the server answers); then the
-- rarity CLIMBS, the card's colour stepping up through the rarities to the one rolled, each step a tick higher and a
-- beat slower; then it LANDS: a white flash, one ring, the bottle punched in in its colour over rays, the name and
-- the tags. The rarer, the harder it lands. A batch opens its cards in the tray where the shards stood (Tray), and the
-- result card follows the best so far, landing with the last. Its potions then fly to the POTIONS tab (Flight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local Brew = require(script.Parent.Brew)
local Parts = require(script.Parent.Parts)
local Tray = require(script.Parent.Tray)
local countPicker = require(script.Parent.Parent.Parent.Utils.countPicker)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label

-- His drawn rects in px at 1080, from the screen's top left.
local Layout = table.freeze({
	-- 4 px under his: a slot grown by the panel's rise reaches 20 px up under a press, 2 px short of the header's rule.
	INGREDIENTS = { Vector2.new(328, Parts.TOP), Vector2.new(638, Parts.TOP) },
	INGREDIENT_SIZE = 230,
	-- Inside an ingredient: the cost tag, the picture, the name band.
	COST_TAG = Rect.new(12, 12, 72, 44),
	PICTURE_CENTRE = Vector2.new(115, 92),
	SHARD = 116,
	BAND = 45,
	BAND_TEXT = 21,
	-- A shard's words on its band, short of the band's ends.
	INGREDIENT_NAME_WIDTH = 214,
	PLUS = Vector2.new(597, 401),
	PLUS_TEXT = 56,
	ARROW = Vector2.new(909, 401),
	ARROW_SIZE = 44,
	RESULT = Rect.new(952, Parts.TOP, 1592, 516),
	-- Inside the result card.
	FLASK_CENTRE = Vector2.new(119, 115),
	BOTTLE = 124,
	RAYS = 330,
	DIVIDER_X = 236,
	DIVIDER = Vector2.new(32, 200),
	TEXT_X = 262,
	-- The tags over the name (NEW POTION, DOUBLE LUCK).
	TAGS_Y = 34,
	NAME_Y = 70,
	NAME_TEXT = 36,
	-- The effect lines by how many there are (up to two his; a boss's shards make three or four, closer and smaller,
	-- still above the rarity tag): each line's top and the letters.
	EFFECTS = {
		[2] = { Y = { 118, 146 }, Text = 21 },
		[3] = { Y = { 113, 136, 159 }, Text = 19 },
		[4] = { Y = { 111, 128, 145, 162 }, Text = 16 },
	},
	RARITY_TAG_Y = 182,
	-- How far the words rise for EQUIP under them.
	EQUIP_RAISE = 40,
	-- Of the bottle's picture, where the glass it fills starts and ends, from its top.
	GLASS = Vector2.new(0.36, 0.9),
	-- Every tag on the card: its height, its letters, its word this far off its sides, and the gap beside it.
	TAG_HEIGHT = 26,
	TAG_TEXT = 20,
	TAG_PAD = 14,
	TAG_GAP = 12,
	-- YOUR SHARDS and the cards under it: six across his panel's column, 25 apart (the bracket check: a 190 px Take
	-- card reaches 17 px at its press). More kinds share the column down to CARD_MIN wide; past that the row scrolls.
	HEADER_Y = 538,
	CARDS_Y = 602,
	CARD_SIZE = Vector2.new(190, 170),
	CARD_MIN = 150,
	CARD_GAP = 25,
	CARD_SHARD_Y = 58,
	CARD_SHARD = 92,
	CARD_NAME_Y = 107,
	CARD_NAME_TEXT = 21,
	CARD_COUNT_Y = 135,
	CARD_COUNT_TEXT = 21,
	CHECK = 26,
	-- The outline of what drops a type not found yet.
	DROPPER = 108,
	-- BREW POTION, 42 px off the count trigger: past the reach of a 1022 px Operate slab at its press. Every screen's
	-- primary slab is 78 px (a 72 px face in its rim), its bottom his 917.
	BREW = Rect.new(570, 839, 1592, 917),
	COUNT = Rect.new(328, 839, 528, 917),
	-- Round the shards' cards inside the group that fades them out for the tray: their glow, brackets and growth.
	SOULS_MARGIN = 48,
	-- The scrolling row's clip, this far out of the column at either side: inside the panel's border, past a pressed
	-- card's brackets (15 px at 150 wide).
	ROW_MARGIN = 24,
	BREW_TEXT = 30,
	BREW_GLYPH = 30,
	ROBUX = 26,
})

-- Every kind's card at one width: his 190 while six fit, narrower as kinds are added, never under CARD_MIN. The row
-- then runs past the column and scrolls, the next card peeking in at the clip.
local CARD_WIDTH = math.clamp(
	math.floor((Parts.RIGHT - Parts.LEFT - 4 + Layout.CARD_GAP) / #PotionsCore.SHARDS) - Layout.CARD_GAP,
	Layout.CARD_MIN,
	Layout.CARD_SIZE.X
)
local ROW_WIDTH = #PotionsCore.SHARDS * (CARD_WIDTH + Layout.CARD_GAP) - Layout.CARD_GAP
local ROW_WINDOW = Parts.RIGHT - Parts.LEFT + 2 * Layout.ROW_MARGIN
-- The canvas: the cards from the column's left (2 px in), the same margin past the last.
local ROW_CANVAS = ROW_WIDTH + 2 + 2 * Layout.ROW_MARGIN
local IS_ROW_SCROLLED = ROW_CANVAS > ROW_WINDOW

local Timing = table.freeze({
	-- The open's staging is every screen's wave from the top left (ScreenMotion.Deal), in the page's rows: the slots
	-- and the result, the shards' title, the shards, the bottom row. Each card grows onto its place; the title slides
	-- in from the left as every title does; the glyphs between the slots and the result and the bottom row drop in.
	-- A pick landing: the slot flashes, swells and throws a ring.
	PICK = 0.34,
	HIT = 0.5,
	PICK_DROP = 30,
	PICK_FLASH = 0.22,
	-- EQUIP falling onto the result card, and when in it it lands.
	EQUIP = 0.34,
	EQUIP_LANDS = 0.15,
	-- A refusal's shake.
	REFUSE = 0.4,
	REFUSE_SHAKE = 8,
	-- While BREW can go, the light crosses it this long.
	CALL = 0.7,
	-- A shard card dimming as it falls short of a brew, or lighting as it reaches one.
	DIM = 0.25,
	-- A wheel notch scrolls the shards' row a card along in this long.
	SCROLL = 0.28,
})

-- A shard card short of a brew: its colour darkened toward the card's face, keeping its hue so the kinds still tell
-- apart (toward the locked violet, a red read as the pink beside it), its count less, and its shard faded.
local Dimmed = table.freeze({
	DARK = Color3.fromRGB(19, 19, 40),
	ACCENT = 0.5,
	COUNT = 0.35,
	PICTURE = 0.55,
})

local Mutate = {}

local topGrowth = Parts.TopGrowth
local cardsGrowth = Parts.CardsGrowth

-- How far the middle of the top row moves down as it grows.
local function topShift(): number
	return math.round(topGrowth() / 2)
end

-- Where brewed potions leave from: the result card's flask, in the panel's raised layer.
function Mutate.FlaskAt(): Vector2
	return Layout.RESULT.Min + Layout.FLASK_CENTRE + Vector2.new(0, topShift())
end

-- The middle of a type's card, and of ingredient slot `order`'s picture, in the panel's raised layer: a picked shard flies
-- from one into the other (Picks).
function Mutate.CardAt(shardId: number): Vector2
	local index = 1
	for at, shard in PotionsCore.SHARDS do
		if shard.Id == shardId then index = at end
	end
	return Vector2.new(
		Parts.LEFT + 2 + (index - 1) * (CARD_WIDTH + Layout.CARD_GAP) + CARD_WIDTH / 2,
		Layout.CARDS_Y + topGrowth() + Layout.CARD_SHARD_Y + math.round(cardsGrowth() / 2)
	)
end

function Mutate.SlotAt(order: number): Vector2
	return Layout.INGREDIENTS[order] + Layout.PICTURE_CENTRE + Vector2.new(0, topShift())
end

-- The row the slots and the result stand in, in the panel's raised layer.
function Mutate.TopRow(): Rect
	return Rect.new(Parts.LEFT, Layout.RESULT.Min.Y, Parts.RIGHT, Layout.RESULT.Max.Y + topGrowth())
end

-- The result card's look at `now`: the accent it wears, the rarity on its tag (0 for none), and how far into the
-- landing it is (nil before it). Worked out once a frame for every piece of the card.
local function resultLook(state: Types.TLabState)
	return derive(function()
		local shown = state.Shown()
		local times = Brew.Times(state)
		local now = state.Now()
		if times and now < times.LandAt then
			-- Still brewing: no rarity before the climb, then the step it has climbed to.
			local step = Brew.StepAt(times, now)
			return { Accent = if step > 0 then Parts.Rarity(step).Accent else Palette.Lavender, Rarity = step }
		end
		if shown then
			return {
				Accent = Parts.Rarity(shown.Rarity).Accent,
				Rarity = shown.Rarity,
				Since = if times then now - times.LandAt else math.huge,
			}
		end
		return { Accent = Palette.Gold, Rarity = 0 }
	end)
end

-- The recipe the two picks make, or nil.
local function pickedRecipe(state: Types.TLabState)
	return derive(function()
		local picks = state.Picks()
		if #picks < 2 then return nil end
		return PotionsCore.RecipeOf(picks[1], picks[2])
	end)
end

-- How many potions the picks' shards pay for, brews aside: 0 without two picks.
local function affordable(state: Types.TLabState): number
	local picks = state.Picks()
	if #picks < 2 then return 0 end
	local energy = state.Energy()
	local most = PotionsCore.MAX_BATCH
	for _, shardId in picks do
		local kind = Parts.Shard(shardId)
		most = math.min(most, (energy[shardId] or 0) // kind.Cost)
	end
	return most
end

-- How many more potions the bag holds.
local function bagRoom(state: Types.TLabState): number
	return PotionsCore.BagRoom(state.BagSlots(), #state.Potions())
end

-- How many potions a brew of the picks could make now: their shards, the brews left and the bag's room all allow.
-- Reads sources.
function Mutate.Possible(state: Types.TLabState): number
	return math.min(affordable(state), state.BrewsLeft(), bagRoom(state))
end

-- How many BREW makes now: the count picked, held to what is possible, at least 1.
function Mutate.Count(state: Types.TLabState): number
	return math.max(math.min(state.BrewCount(), Mutate.Possible(state)), 1)
end

-- How many brews BREW sells once the day's are used: the count picked, held to what the shards pay for, down to a
-- count sold on its own (PotionsCore.BREW_PRODUCTS). 0 when none is for sale.
function Mutate.BuyCount(state: Types.TLabState): number
	local most = math.min(state.BrewCount(), affordable(state), bagRoom(state))
	local best = 0
	for _, count in PotionsCore.BREW_COUNTS do
		local productId = PotionsCore.BREW_PRODUCTS[count]
		if count <= most and productId ~= 0 and Switched.IsProductOn(productId) then best = count end
	end
	return best
end

local NO_BREWS = Translate.Mark("NO BREWS LEFT TODAY")

-- Why BREW cannot brew now, as its words, or nil when it can. Out of brews with the shards ready, it may sell one
-- instead (Mutate.Mode). In the player's language.
function Mutate.Blocker(state: Types.TLabState): string?
	local picks = state.Picks()
	if Brew.IsBusy(state) then return Translate.T("BREWING...") end
	if #picks < 2 then return if #picks == 0 then Translate.T("PICK 2 SHARDS") else Translate.T("PICK 1 MORE SHARD") end
	local recipe = PotionsCore.RecipeOf(picks[1], picks[2])
	if recipe and not Switched.IsOn("Potions", recipe.Name) then return Translate.T("NOT AVAILABLE RIGHT NOW") end
	local energy = state.Energy()
	for _, shardId in picks do
		local kind = Parts.Shard(shardId)
		if (energy[shardId] or 0) < kind.Cost then
			return Translate.F("NOT ENOUGH {shards}", { shards = Parts.ShardsWord(kind) })
		end
	end
	-- Before the brews: a full bag never sells one.
	if bagRoom(state) <= 0 then return Translate.T("POTION BAG FULL") end
	if state.BrewsLeft() <= 0 then return Translate.T(NO_BREWS) end
	return nil
end

-- What BREW does now: brews, sells a brew for Robux (out of brews, the shards ready), or nothing.
function Mutate.Mode(state: Types.TLabState): "Brew" | "Buy" | "Off"
	local blocker = Mutate.Blocker(state)
	if not blocker then return "Brew" end
	local isOutOfBrews = blocker == Translate.T(NO_BREWS) and affordable(state) > 0 and not Brew.IsBusy(state)
	if isOutOfBrews and state.CanBuyBrew() and Mutate.BuyCount(state) > 0 then return "Buy" end
	return "Off"
end

-- A shake of the head off a refusal stamped for `who`.
local function shakeOf(state: Types.TLabState, who: string): () -> number
	return derive(function(): number
		if state.Refused() ~= who then return 0 end
		local at = state.RefusedAt()
		return Timing.REFUSE_SHAKE * Motion.Shake(Progress(state.Now(), at, Timing.REFUSE), at)
	end)
end

-- What drops each type, for a card not found yet: one of its monsters' outline.
local DROPPERS = table.freeze({
	[EShardsIds.Basic] = EIcons.EnemyBasicSilhouette,
	[EShardsIds.Fast] = EIcons.EnemyFastSilhouette,
	[EShardsIds.Explosive] = EIcons.EnemyExplodingSilhouette,
	[EShardsIds.Heavy] = EIcons.EnemyHeavySilhouette,
	[EShardsIds.Armored] = EIcons.EnemySarcophagusGuardSilhouette,
	[EShardsIds.Magic] = EIcons.EnemyCursedPriestSilhouette,
	[EShardsIds.Boss] = EIcons.EnemyTRexSilhouette,
})

-- ============================== Ingredients ==============================

local function ingredient(state: Types.TLabState, actions: Types.TLabActions, index: number, shown: () -> number)
	local at = Layout.INGREDIENTS[index]
	local size = Layout.INGREDIENT_SIZE
	local hand = Hand.React("Take", function(): boolean
		return state.Picks()[index] ~= nil and not Brew.IsBusy(state)
	end)
	-- The slot is empty until its shard has flown in from its card, and is struck by it.
	local pick = derive(function(): number?
		local shardId = state.Picks()[index]
		if not shardId then return nil end
		return if state.Now() >= (state.PickedAt()[shardId] or 0) then shardId else nil
	end)
	local hit = derive(function(): number
		local shardId = pick()
		local pickedAt = if shardId then state.PickedAt()[shardId] else nil
		return if pickedAt then Progress(state.Now(), pickedAt, Timing.HIT) else 1
	end)
	local accent = derive(function(): Color3
		local shardId = pick()
		if not shardId then return Parts.LOCKED end
		local kind = Parts.Shard(shardId)
		return kind.Color
	end)
	-- 0 to 1 over the picture's drop into the slot, from the pick's stamp.
	local dropped = derive(function(): number
		local shardId = pick()
		local pickedAt = if shardId then state.PickedAt()[shardId] else nil
		if not pickedAt then return 1 end
		return Progress(state.Now(), pickedAt, Timing.PICK)
	end)
	-- The pour: the picture drains into the flask over the wind-up, and is back once the brew has landed.
	local poured = derive(function(): number
		local times = Brew.Times(state)
		if not times then return 0 end
		local now = state.Now()
		if now >= times.LandAt then return 1 - Progress(now, times.LandAt, 0.3) end
		return Motion.Out(Progress(now, times.BrewAt, Brew.WINDUP))
	end)
	local isEnough = derive(function(): boolean
		local shardId = pick()
		if not shardId then return true end
		local kind = Parts.Shard(shardId)
		return (state.Energy()[shardId] or 0) >= kind.Cost
	end)
	local shake = shakeOf(state, `Ingredient{index}`)

	return Components.Button({
		Name = `Ingredient{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(at.X + size / 2 + math.round(shake()), at.Y + (size + topGrowth()) / 2)
		end,
		Size = function()
			return UDim2.fromOffset(size, size + topGrowth())
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Interactable = Parts.Uncovered(state),
		Activated = function()
			if not pick() or Brew.IsBusy(state) then return end
			hand.Commit()
			actions.DropPick(index)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return shown() * hand.Scale() * (1 + 0.1 * (1 - Motion.Decelerate(hit())))
			end,
		}),
		Parts.Burst(hit, 46, accent, { ZIndex = 0 }),
		Components.Card({
			Accent = accent,
			Tint = 0.3,
			Band = Layout.BAND,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.7 - 0.25 * hand.Light() - 0.3 * poured()
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 6, 2),
			-- The flash a pick lands with.
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 7,
				BackgroundTransparency = function()
					local t = Progress(dropped() * Timing.PICK, 0, Timing.PICK_FLASH)
					return if t >= 1 then 1 else 0.55 + 0.45 * t * t
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
			Parts.Tag(
				function()
					local shardId = pick()
					if not shardId then return "" end
					local kind = Parts.Shard(shardId)
					return `x{kind.Cost}`
				end,
				function()
					return if isEnough() then accent() else Palette.Grey
				end,
				true,
				20,
				{
					AutoLocalize = false,
					Position = UDim2.fromOffset(Layout.COST_TAG.Min.X, Layout.COST_TAG.Min.Y),
					Size = UDim2.fromOffset(Layout.COST_TAG.Width, Layout.COST_TAG.Height),
					Visible = function()
						return pick() ~= nil
					end,
				}
			),
			Components.Picture(function(): string?
				local shardId = pick()
				return if shardId then Parts.Shard(shardId).Icon else nil
			end, {
				Name = "Shard",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local fall = 1 - Motion.Decelerate(dropped())
					return UDim2.fromOffset(
						Layout.PICTURE_CENTRE.X,
						Layout.PICTURE_CENTRE.Y
							+ topShift()
							- math.round(Timing.PICK_DROP * fall)
							- math.round(18 * poured())
					)
				end,
				Size = function()
					local px = math.round((Layout.SHARD + topGrowth()) * (1 - 0.45 * poured()))
					return UDim2.fromOffset(px, px)
				end,
				ImageTransparency = function()
					return math.clamp(poured() * 1.2, 0, 1)
				end,
				ZIndex = 4,
			}),
			Label({
				Name = "Empty",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(Layout.PICTURE_CENTRE.X, Layout.PICTURE_CENTRE.Y + topShift())
				end,
				Size = UDim2.fromOffset(Layout.SHARD, 40),
				TextSize = 40,
				TextColor3 = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Text = "+",
				Visible = function()
					return pick() == nil
				end,
			}),
			Lettered.Words({
				Name = "Name",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 1, -Layout.BAND / 2),
				Size = Layout.BAND_TEXT,
				Color = function(): Color3
					return if pick() then accent() else Palette.Lavender
				end,
				MaxWidth = Layout.INGREDIENT_NAME_WIDTH,
				Text = function()
					local shardId = pick()
					if not shardId then return "PICK A SHARD" end
					return Parts.ShardsWord(Parts.Shard(shardId))
				end,
				ZIndex = 5,
			}),
		}),
	}) :: TextButton
end

-- ============================== Result ==============================

-- The shard pixels the pour throws from both slots into the flask over the wind-up: each on a curve bent to one
-- side by a share of the trip, launched in a stagger, accelerating in. Parked off the card while there is no pour.
local function motes(state: Types.TLabState): { Frame }
	local list = {}
	local flask = Layout.RESULT.Min + Layout.FLASK_CENTRE
	for side = 1, 2 do
		local from = Layout.INGREDIENTS[side] + Vector2.new(Layout.PICTURE_CENTRE.X, Layout.PICTURE_CENTRE.Y)
		local trip = flask - from
		local normal = Vector2.new(-trip.Y, trip.X).Unit
		for index = 1, Brew.MOTES do
			-- Fixed per mote, so a pour looks the same every time but no two motes share a path.
			local bend = (if index % 2 == 0 then 1 else -1) * (0.12 + 0.05 * (index % 4)) * trip.Magnitude
			local launch = (index - 1) / Brew.MOTES * Brew.POUR_SPREAD + (side - 1) * 0.06
			local size = 9 + (index % 4) * 4
			local t = derive(function(): number?
				local times = Brew.Times(state)
				if not times then return nil end
				local flown = Progress(state.Now(), times.BrewAt + launch, Brew.MOTE_FLIGHT)
				return if flown > 0 and flown < 1 then flown else nil
			end)
			local color = function(): Color3
				local shardId = state.Picks()[side]
				if not shardId then return Palette.White end
				local kind = Parts.Shard(shardId)
				return kind.Color
			end
			list[#list + 1] = create("Frame")({
				Name = "Mote",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local at = t()
					if not at then return UDim2.fromOffset(-100, -100) end
					local eased = Motion.Accelerate(at) * 0.7 + at * 0.3
					-- The slots' pictures and the flask move down alike as the top row grows: only the point does.
					local point = from + trip * eased + normal * (bend * Motion.Bump(eased))
					return UDim2.fromOffset(math.round(point.X), math.round(point.Y) + topShift())
				end,
				Size = UDim2.fromOffset(size, size),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				ZIndex = 8,
				BackgroundTransparency = function()
					local at = t()
					return if at then 0.1 + 0.6 * Motion.Bump(math.max(at - 0.75, 0) * 4) else 1
				end,
				create("UIShadow")({
					BlurRadius = UDim.new(0, 10),
					Color = color,
					Spread = UDim2.new(),
					Transparency = 0.35,
					ZIndex = -1,
				}),
			})
		end
	end

	return list
end

-- Bubbles rising in the flask while it brews: pixels in the card's colour, swelling in and shrinking away.
local function bubbles(state: Types.TLabState, look: () -> any): { Frame }
	local list = {}
	for index = 1, Brew.BUBBLES do
		local x = ((index * 37) % 90) - 45
		local period = 0.55 + (index % 4) * 0.12
		local offset = index / Brew.BUBBLES
		local t = derive(function(): number?
			local times = Brew.Times(state)
			if not times or state.Now() >= times.LandAt then return nil end
			local since = state.Now() - times.BrewAt
			return ((since / period) + offset) % 1
		end)
		list[index] = create("Frame")({
			Name = "Bubble",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local at = t()
				if not at then return UDim2.fromOffset(-100, -100) end
				return UDim2.fromOffset(
					Layout.FLASK_CENTRE.X + x + math.round(4 * math.sin(at * 9 + index)),
					Layout.FLASK_CENTRE.Y + topShift() + 55 - math.round(110 * at)
				)
			end,
			Size = function()
				local at = t()
				local px = if at then math.round(4 + 6 * Motion.Bump(at)) else 0
				return UDim2.fromOffset(px, px)
			end,
			BackgroundColor3 = function()
				return look().Accent
			end,
			BorderSizePixel = 0,
			ZIndex = 6,
		})
	end
	return list
end

local function resultCard(state: Types.TLabState, actions: Types.TLabActions, shown: () -> number): { any }
	local look = resultLook(state)
	local recipe = pickedRecipe(state)
	local hand = Hand.React("Operate", function(): boolean
		return state.Shown() ~= nil and not Brew.IsBusy(state)
	end)
	local rect = Layout.RESULT
	-- Every line right of the divider, 20 px short of the card's right.
	local textWidth = rect.Width - Layout.TEXT_X - 20
	-- How far into the landing, 0 to 1 over its first LAND seconds; nil while there is none to show.
	local landed = derive(function(): number?
		local since = look().Since
		if not since then return nil end
		return math.clamp(since / Brew.LAND, 0, 1)
	end)
	local power = derive(function(): number
		return Brew.Power(look().Rarity)
	end)
	-- The card's shake through the wind-up and the climb, harder as it builds, and the landing's thump.
	local shake = derive(function(): Vector2
		local times = Brew.Times(state)
		if not times then return Vector2.zero end
		local now = state.Now()
		local strength = 0
		if now < times.LandAt then
			strength = 1 + 3 * Progress(now, times.BrewAt, times.LandAt - times.BrewAt)
		else
			strength = 8 * power() * (1 - Progress(now, times.LandAt, 0.35))
		end
		if strength <= 0.05 then return Vector2.zero end
		return Vector2.new(math.sin(now * 61), math.cos(now * 53)) * strength
	end)
	-- The white the card lands with, squared and short (UI.md: a long linear flash reads as disabled).
	local flash = derive(function(): number
		local at = landed()
		if not at then return 1 end
		local t = Progress(at * Brew.LAND, 0, 0.26)
		return if t >= 1 then 1 else t * t
	end)
	local ring = derive(function(): number
		local at = landed()
		return if at then Progress(at * Brew.LAND, 0, 0.55) else 0
	end)
	local punch = derive(function(): number
		local at = landed()
		if not at then return 1 end
		local t = Progress(at * Brew.LAND, 0, 0.4)
		return 1 + (0.35 + 0.35 * power()) * (1 - Motion.Decelerate(t))
	end)
	local isRevealed = derive(function(): boolean
		return look().Since ~= nil
	end)
	local brewing = derive(function(): boolean
		return Brew.IsBusy(state) and not isRevealed()
	end)
	local climbPunch = derive(function(): number
		local times = Brew.Times(state)
		if not times then return 1 end
		local since = Brew.SinceStep(times, state.Now())
		if not since then return 1 end
		return 1 + 0.18 * (1 - Motion.Decelerate(math.clamp(since / 0.18, 0, 1)))
	end)
	local accent = function(): Color3
		return look().Accent
	end
	-- The recipe the card shows by its own picture: the potion shown, or a found recipe the picks make; none while it
	-- brews (the sealed bottle climbs in the rarity's colour) or before it is found.
	local pictured = derive(function(): number?
		if brewing() then return nil end
		local shownPotion = state.Shown()
		if shownPotion then return shownPotion.Recipe end
		local made = recipe()
		return if made and state.Found()[made.Id] then made.Id else nil
	end)
	-- The words: the potion shown, or the recipe the picks make, or what is missing.
	local nameText = derive(function(): string
		local shownPotion = state.Shown()
		if brewing() then return "BREWING..." end
		if shownPotion then return string.upper(DataCore.Potions.ById[shownPotion.Recipe].Name) end
		local made = recipe()
		if made then return if state.Found()[made.Id] then string.upper(made.Name) else "UNKNOWN POTION" end
		return if #state.Picks() == 0 then "MIX TWO SHARDS" else "PICK ONE MORE"
	end)
	local lines = derive(function(): { string }
		if brewing() then return {} end
		local shownPotion = state.Shown()
		if shownPotion then return Parts.EffectLines(DataCore.Potions.ById[shownPotion.Recipe], shownPotion.Rarity) end
		local made = recipe()
		if made then return Parts.EffectLines(made, 1) end
		local picks = state.Picks()
		if #picks == 1 then
			local kind = Parts.Shard(picks[1])
			local described = table.create(#kind.Upgrades)
			for index, upgradeId in kind.Upgrades do
				described[index] =
					PotionsCore.Describe({ Upgrade = upgradeId, Amount = PotionsCore.Value(upgradeId) }, Translate.T)
			end
			return described
		end
		return { Translate.T("Each shard adds its own power"), Translate.T("Rarer potions add up to 3x") }
	end)
	local isNew = derive(function(): boolean
		if brewing() then return false end
		if state.Shown() then return state.IsShownNew() end
		local made = recipe()
		return made ~= nil and not state.Found()[made.Id]
	end)
	-- A preview's odds count the Luck pass, which is named in a tag: the odds' row has no room for it.
	local isLucky = derive(function(): boolean
		return not brewing() and state.Shown() == nil and recipe() ~= nil and state.Luck() > 1
	end)
	-- The rarity row: the potion's tag and its matches, or a preview's odds.
	local rarityText = derive(function(): string
		local rarity = look().Rarity
		if rarity > 0 then return Parts.Rarity(rarity).Text end
		return "?"
	end)
	local rarityWords = derive(function(): string
		if brewing() then return "" end
		local shownPotion = state.Shown()
		local made = #state.Batch()
		if shownPotion and made > 1 then
			return Translate.F(
				"BEST OF {count}: {matches}",
				{ count = made, matches = Parts.MatchesWord(shownPotion.Matches) }
			)
		end
		if shownPotion then return Parts.MatchesWord(shownPotion.Matches) end
		if not recipe() then return "" end
		local chances = PotionsCore.Chances(state.Luck())
		local mythic = chances[Parts.MAX_RARITY] * 100
		return Translate.F("MYTHIC {chance}%: LASTS 2 MATCHES", { chance = string.format("%.0f", mythic) })
	end)
	local isFaded = derive(function(): boolean
		return state.Shown() == nil and recipe() == nil
	end)
	local flaskCentre = function(): UDim2
		return UDim2.fromOffset(Layout.FLASK_CENTRE.X, Layout.FLASK_CENTRE.Y + topShift())
	end
	-- Rays behind the bottle in its colour, once it lands; cheered on every landing.
	local showcaseShown = derive(function(): number
		local at = landed()
		if not at then return 0 end
		return math.clamp(at * Brew.LAND / 0.5, 0, 1)
	end)
	local back, front = Showcase.Build({
		Look = "Rays",
		Diameter = Layout.RAYS,
		Floor = 0,
		Accent = accent,
		Shown = showcaseShown,
		CheeredAt = function()
			local times = Brew.Times(state)
			return if times then times.LandAt else -math.huge
		end,
		IsActive = function()
			return state.IsOpen() and state.Tab() == 1 and state.Shown() ~= nil
		end,
	}, {
		Position = flaskCentre,
		ZIndex = 3,
	}, {
		Position = flaskCentre,
		ZIndex = 7,
	})
	local textAway = derive(function(): number
		local at = landed()
		if not at then return 0 end
		return 1 - Motion.Decelerate(Progress(at * Brew.LAND, 0.12, 0.3))
	end)

	-- Line `index` of the effects, laid by how many there are.
	local effectsLayout = derive(function()
		return Layout.EFFECTS[#lines()] or Layout.EFFECTS[2]
	end)
	local function effectLine(index: number): TextLabel
		return Label({
			Name = `Effect{index}`,
			Position = function()
				return UDim2.fromOffset(Layout.TEXT_X, effectsLayout().Y[index] or 0)
			end,
			Size = function()
				return UDim2.fromOffset(textWidth, effectsLayout().Text)
			end,
			FontFace = Font.Display,
			-- Fitted to its line in the player's language (the lines are translated where they are built).
			TextSize = function()
				local size = effectsLayout().Text
				return TextFit.Size(lines()[index] or "", size, textWidth, math.min(size, TextFit.LEAST))
			end,
			TextColor3 = function()
				return if isFaded() then Palette.Lavender else Palette.White
			end,
			TextTransparency = textAway,
			AutoLocalize = false,
			Text = function()
				return lines()[index] or ""
			end,
		}) :: TextLabel
	end

	-- How full the bottle is while it brews, 0 to 1, and empty from the climb's first step, which colours the bottle
	-- itself.
	local filled = derive(function(): number
		local times = Brew.Times(state)
		if not times or state.Now() >= math.min(times.RevealAt, times.LandAt) then return 0 end
		return Motion.Out(Progress(state.Now(), times.BrewAt + Brew.POUR_LANDS, Brew.WINDUP - Brew.POUR_LANDS))
	end)
	-- Pick `order`'s colour in the bottle's own shape, the first under the second: the white bottle seen through a window
	-- as tall as its share.
	local function pour(order: number): Frame
		local foot = if order == 1 then Layout.GLASS.Y else (Layout.GLASS.X + Layout.GLASS.Y) / 2
		local tall = derive(function(): number
			return (Layout.GLASS.Y - Layout.GLASS.X) / 2 * math.clamp(filled() * 2 - (order - 1), 0, 1)
		end)
		local side = function(): number
			return Components.PictureBox(Layout.BOTTLE + topGrowth()).X.Offset
		end
		-- Its surface from the picture's top, slopping while it fills.
		local surface = derive(function(): number
			if tall() <= 0 then return 0 end
			return math.round((foot - tall()) * side() + 3 * math.sin(state.Now() * 19 + order))
		end)
		return create("Frame")({
			Name = `Pour{order}`,
			Position = function()
				local at = flaskCentre()
				return UDim2.fromOffset(at.X.Offset - side() / 2, at.Y.Offset - side() / 2 + surface())
			end,
			Size = function()
				return UDim2.fromOffset(side(), math.ceil(tall() * side()) + 4)
			end,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Visible = function()
				return tall() > 0
			end,
			ZIndex = 6,
			Components.Picture(EIcons.PotionBottleWhite, {
				Name = "Colour",
				Position = function()
					return UDim2.fromOffset(0, -surface())
				end,
				Size = function()
					return UDim2.fromOffset(side(), side())
				end,
				ImageColor3 = function()
					local shardId = state.Picks()[order]
					return if shardId then Parts.Shard(shardId).Color else Palette.White
				end,
			}),
		})
	end

	-- EQUIP, slammed onto the potion's own card once it is made: left in the bag it does nothing. Not up with every slot
	-- full; EQUIPPED once it is in one.
	local isEquipped = derive(function(): boolean
		local shownPotion = state.Shown()
		return shownPotion ~= nil and table.find(state.Equipped(), shownPotion.Id) ~= nil
	end)
	local canEquip = derive(function(): boolean
		if state.Shown() == nil or state.EquipAt() == math.huge then return false end
		return isEquipped() or Parts.HasFreeSlot(state)
	end)
	-- Seconds since it came up: before all of it, reading no clock, while it is not.
	local equipAge = derive(function(): number
		return if canEquip() then state.Now() - state.EquipAt() else -math.huge
	end)
	local equipUp = derive(function(): number
		return Progress(equipAge(), 0, Timing.EQUIP)
	end)
	local equipHand = Hand.React("Operate", function(): boolean
		return equipUp() >= 1 and not isEquipped()
	end)
	local equipKind = function(): string
		return if isEquipped() then "Off" else "Go"
	end
	local equip = Components.Button({
		Name = "Equip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, (Layout.TEXT_X - 10 + rect.Width - 16) / 2, 1, -36),
		Size = UDim2.fromOffset(rect.Width - 16 - Layout.TEXT_X + 10, 48),
		BackgroundTransparency = 1,
		ZIndex = 8,
		Visible = function()
			return equipUp() > 0
		end,
		Interactable = Parts.Uncovered(state),
		Activated = function()
			if equipUp() < 1 or isEquipped() then return end
			equipHand.Commit()
			actions.EquipShown()
		end,
		equipHand.Events,
		create("UIScale")({
			Scale = function()
				local t = equipUp()
				-- Falls onto its place from half as big again.
				local fall = if t < 0.45
					then Motion.Lerp(1.55, 0.95, Motion.Accelerate(t / 0.45))
					else Motion.Lerp(0.95, 1, Motion.OutBack((t - 0.45) / 0.55))
				return fall * equipHand.Scale()
			end,
		}),
		Parts.Burst(function(): number
			return Progress(equipAge(), Timing.EQUIP_LANDS, 0.5)
		end, 34, Palette.Green, { ZIndex = 0 }),
		Components.Slab({ Kind = equipKind, GlowTransparency = 0.35 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(equipHand, 3, 3),
			create("Frame")({
				Name = "Hot",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 6,
				BackgroundTransparency = function()
					return 1 - 0.9 * (1 - Motion.Out(Progress(equipAge(), 0.13, 0.4)))
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			Components.Sheen(function(): number
				return Progress(equipAge(), 0.55, 0.6)
			end, 3, 7),
			Lettered.Words({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = 27,
				MaxWidth = 330,
				Color = function(): Color3
					return Components.SlabColor(equipKind())
				end,
				Text = function(): string
					return if isEquipped() then "EQUIPPED" else "EQUIP"
				end,
				ZIndex = 4,
			}),
		}),
	})
	-- The words make room for it as it lands.
	local raised = derive(function(): number
		return math.round(Layout.EQUIP_RAISE * Motion.Decelerate(Progress(equipAge(), 0, 0.2)))
	end)

	local card = Components.Button({
		Name = "Result",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local jolt = shake()
			return UDim2.fromOffset(
				rect.Min.X + rect.Width / 2 + math.round(jolt.X),
				rect.Min.Y + (rect.Height + topGrowth()) / 2 + math.round(jolt.Y)
			)
		end,
		Size = function()
			return UDim2.fromOffset(rect.Width, rect.Height + topGrowth())
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Interactable = Parts.Uncovered(state),
		-- A potion on show is one press from where it went.
		Activated = function()
			if not state.Shown() or Brew.IsBusy(state) then return end
			hand.Commit()
			actions.PickTab(2)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return shown() * hand.Scale()
			end,
		}),
		Components.Card({
			Accent = accent,
			Tint = function()
				return if isFaded() then 0.12 else 0.32
			end,
			Wide = true,
			Brackets = hand.Rise,
			GlowTransparency = function()
				local times = Brew.Times(state)
				local build = if times and brewing()
					then Progress(state.Now(), times.BrewAt, times.LandAt - times.BrewAt)
					else 0
				return math.clamp(0.7 - 0.35 * build - 0.4 * power() * (1 - (landed() or 1)), 0.15, 0.85)
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 9, 2),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 10,
				BackgroundTransparency = flash,
				Visible = function()
					return flash() < 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
			Parts.Burst(ring, 40, accent, { ZIndex = 0 }),
			-- The flask's well: the rays and the bottle, clipped to the card's face.
			create("Frame")({
				Name = "Well",
				Position = UDim2.fromOffset(3, 3),
				Size = UDim2.new(1, -6, 1, -6),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 2,
				create("Frame")({
					Name = "Inside",
					Position = UDim2.fromOffset(-3, -3),
					Size = UDim2.new(1, 6, 1, 6),
					BackgroundTransparency = 1,
					back,
					bubbles(state, look),
					Components.Picture(function()
						return PotionsCore.Picture(pictured())
					end, {
						Name = "Bottle",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = flaskCentre,
						Size = function()
							return Components.PictureBox(Layout.BOTTLE + topGrowth())
						end,
						ImageColor3 = function()
							if isFaded() then return Parts.LOCKED end
							return if pictured() then Palette.White else look().Accent
						end,
						ImageTransparency = function()
							return if isFaded() then 0.35 else 0
						end,
						ZIndex = 5,
						Visible = function()
							return not state.IsOut()
						end,
						create("UIScale")({
							Scale = function()
								if brewing() then
									local times = Brew.Times(state)
									local wobble = if times then math.sin(state.Now() * 22) * 0.045 else 0
									return climbPunch() * (1 + wobble)
								end
								return punch()
							end,
						}),
					}),
					pour(1),
					pour(2),
					front,
				}),
			}),
			equip,
			Components.Hairline(1, accent, 0.6, {
				Name = "Divider",
				Position = UDim2.fromOffset(Layout.DIVIDER_X, Layout.DIVIDER.X),
				Size = function()
					return UDim2.fromOffset(1, Layout.DIVIDER.Y - Layout.DIVIDER.X + topGrowth())
				end,
				ZIndex = 3,
			}, true),
			create("Frame")({
				Name = "Words",
				Position = function()
					return UDim2.fromOffset(math.round(24 * textAway()), topShift() - raised())
				end,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("Frame")({
					Name = "Tags",
					Position = UDim2.fromOffset(Layout.TEXT_X, Layout.TAGS_Y),
					Size = UDim2.fromOffset(textWidth, Layout.TAG_HEIGHT),
					BackgroundTransparency = 1,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, Layout.TAG_GAP),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Parts.Tag("NEW POTION", Palette.Gold, true, Layout.TAG_TEXT, {
						LayoutOrder = 1,
						Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
						Visible = isNew,
					}, Layout.TAG_PAD),
					Parts.Tag("DOUBLE LUCK", Palette.Green, true, Layout.TAG_TEXT, {
						LayoutOrder = 2,
						Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
						Visible = isLucky,
					}, Layout.TAG_PAD),
				}),
				Lettered.Words({
					Name = "Name",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.TEXT_X, Layout.NAME_Y + Layout.NAME_TEXT / 2),
					Text = nameText,
					Size = Layout.NAME_TEXT,
					Color = function(): Color3
						return if isFaded() then Palette.Lavender else accent()
					end,
					MaxWidth = textWidth,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTransparency = textAway,
					ZIndex = 4,
				}),
				effectLine(1),
				effectLine(2),
				effectLine(3),
				effectLine(4),
				create("Frame")({
					Name = "RarityRow",
					Position = UDim2.fromOffset(Layout.TEXT_X, Layout.RARITY_TAG_Y),
					Size = UDim2.fromOffset(textWidth, Layout.TAG_HEIGHT),
					BackgroundTransparency = 1,
					Visible = function()
						return look().Rarity > 0 or recipe() ~= nil or state.Shown() ~= nil
					end,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, Layout.TAG_GAP),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					create("Frame")({
						Name = "TagBox",
						LayoutOrder = 1,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT),
						BackgroundTransparency = 1,
						create("UIScale")({ Scale = climbPunch }),
						Parts.Tag(rarityText, function()
							return if look().Rarity > 0 then look().Accent else Parts.LOCKED
						end, function()
							local rarity = look().Rarity
							return rarity > 0 and Parts.Rarity(rarity).IsInk
						end, Layout.TAG_TEXT, { Size = UDim2.fromOffset(0, Layout.TAG_HEIGHT) }, Layout.TAG_PAD),
					}),
					Label({
						Name = "Matches",
						LayoutOrder = 2,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 15),
						FontFace = Font.DisplayBold,
						-- Fitted beside the rarity's tag, both in the player's language.
						TextSize = function()
							local tag = TextFit.Width(Translate.T(rarityText()), Layout.TAG_TEXT) + 2 * Layout.TAG_PAD
							return TextFit.Size(rarityWords(), 20, textWidth - tag - Layout.TAG_GAP)
						end,
						TextColor3 = Palette.Lavender,
						TextTransparency = textAway,
						AutoLocalize = false,
						Text = rarityWords,
					}),
				}),
			}),
		}),
	}) :: TextButton

	return {
		card,
		Lettered.Words({
			Name = "Plus",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(
					Layout.PLUS.X,
					Layout.PLUS.Y + topShift() - math.round(ScreenMotion.Timing.PIECE_DROP * (1 - shown()))
				)
			end,
			Size = Layout.PLUS_TEXT,
			Color = Palette.Lavender,
			IsVerbatim = true,
			TextTransparency = function()
				return 1 - shown()
			end,
			Text = "+",
			ZIndex = 4,
		}),
		Components.Picture(EIcons.Arrow, {
			Name = "Into",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local times = Brew.Times(state)
				local nudge = if times and brewing() then 6 * math.abs(math.sin(state.Now() * 8)) else 0
				return UDim2.fromOffset(
					Layout.ARROW.X + math.round(nudge),
					Layout.ARROW.Y + topShift() - math.round(ScreenMotion.Timing.PIECE_DROP * (1 - shown()))
				)
			end,
			Size = Components.PictureBox(Layout.ARROW_SIZE),
			ImageColor3 = Palette.Pink,
			ImageTransparency = function()
				return 1 - shown()
			end,
			ZIndex = 3,
		}),
	}
end

-- ============================== Energy ==============================

local function energyCard(
	state: Types.TLabState,
	actions: Types.TLabActions,
	kind: TData.TShard,
	index: number,
	soulsShown: () -> number
): TextButton
	local shardId = kind.Id
	local x = Parts.LEFT + 2 + (index - 1) * (CARD_WIDTH + Layout.CARD_GAP)
	local dealt = Parts.Dealt(state, 1, ScreenMotion.Deal(0, 3, index))
	local isKnown = derive(function(): boolean
		return state.Discovered()[shardId] == true or (state.Energy()[shardId] or 0) > 0
	end)
	-- GOOBER's gift landing on it (Guide): the first shard breaks it open, each after thumps it, the one that makes a brew
	-- strikes it.
	local stock = derive(function(): Types.TStock?
		return state.Stock()[shardId]
	end)
	local function struckAt(field: "At" | "LastAt" | "FullAt", seconds: number): () -> number
		return derive(function(): number
			local now = stock()
			local at = if now then now[field] else nil
			return if at then Progress(state.Now(), at, seconds) else 1
		end)
	end
	local broke = struckAt("At", 0.6)
	local full = struckAt("FullAt", 0.6)
	local thumps = struckAt("LastAt", 0.22)
	local thumped = function(): number
		return 1 - Motion.Out(thumps())
	end
	local isPicked = derive(function(): boolean
		return table.find(state.Picks(), shardId) ~= nil
	end)
	local hand = Hand.React("Take", function(): boolean
		return isKnown() and not Brew.IsBusy(state)
	end)
	local held = derive(function(): number
		return state.Energy()[shardId] or 0
	end)
	-- Fewer than a brew takes: the card dims, eased as a brew spends it.
	local dim = Hand.Spring(function(): number
		return if isKnown() and held() < kind.Cost then 1 else 0
	end, Timing.DIM)
	local accent = function(): Color3
		return if isKnown() then kind.Color:Lerp(Dimmed.DARK, Dimmed.ACCENT * dim()) else Parts.LOCKED
	end
	local shake = shakeOf(state, `Energy{shardId}`)
	local isShort = derive(function(): boolean
		return isKnown() and held() < kind.Cost
	end)
	-- The held count rolls down as a brew spends it; a gift's shards count up one by one as they land.
	local rolled = Hand.Spring(held, 0.35)
	local count = function(): number
		return if stock() and state.BrewAt() == -math.huge then held() else rolled()
	end
	-- The shard grows with the card, its top staying put.
	local shardCentre = function(): UDim2
		return UDim2.fromOffset(CARD_WIDTH / 2, Layout.CARD_SHARD_Y + math.round(cardsGrowth() / 2))
	end

	return Components.Button({
		Name = `Energy{shardId}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				x + CARD_WIDTH / 2 + math.round(shake()),
				Layout.CARDS_Y + topGrowth() + (Layout.CARD_SIZE.Y + cardsGrowth()) / 2
			)
		end,
		Size = function()
			return UDim2.fromOffset(CARD_WIDTH, Layout.CARD_SIZE.Y + cardsGrowth())
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		-- Not while the tray stands in the shards' place.
		Interactable = function()
			return not state.IsMenuOpen() and soulsShown() >= 1
		end,
		Activated = function()
			if isKnown() and not Brew.IsBusy(state) then hand.Commit() end
			actions.PickEnergy(shardId)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local struck = 0.16 * (1 - Motion.Decelerate(broke())) + 0.13 * (1 - Motion.Decelerate(full()))
				return dealt() * hand.Scale() * (1 + struck + 0.035 * thumped())
			end,
		}),
		Parts.Burst(broke, 44, kind.Color, { ZIndex = 0 }),
		Parts.Burst(full, 60, kind.Color, { ZIndex = 0 }),
		Components.Card({
			Accent = accent,
			Tint = 0.3,
			Brackets = hand.Rise,
			BracketsClosed = isPicked,
			GlowTransparency = function()
				local lit = 0.35 * thumped() + 0.5 * (1 - full())
				return math.clamp((if isPicked() then 0.45 else 0.75 - 0.25 * hand.Light()) - lit, 0.05, 1)
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 6, 2),
			create("Frame")({
				Name = "Struck",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 9,
				Visible = function()
					return stock() ~= nil
				end,
				BackgroundTransparency = function()
					local white = math.max(1 - Motion.Out(broke()), 0.7 * (1 - Motion.Out(full())), 0.22 * thumped())
					return 1 - 0.95 * white
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			create("Frame")({
				Name = "Fade",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 3,
				Components.Picture(kind.Icon, {
					Name = "Shard",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = shardCentre,
					Size = function()
						local px = Layout.CARD_SHARD + cardsGrowth()
						return UDim2.fromOffset(px, px)
					end,
					ImageTransparency = function()
						return Dimmed.PICTURE * dim()
					end,
					Visible = isKnown,
					ZIndex = 3,
				}),
				Components.Picture(DROPPERS[shardId], {
					Name = "Dropper",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = shardCentre,
					Size = Components.PictureBox(Layout.DROPPER),
					ImageColor3 = kind.Color:Lerp(Color3.fromRGB(38, 28, 74), 0.72),
					Visible = function()
						return not isKnown()
					end,
					ZIndex = 3,
				}),
				-- Lettered in its shard's colour as its count is, dimmed with it.
				Lettered.Words({
					Name = "Name",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = function()
						return UDim2.fromOffset(CARD_WIDTH / 2, Layout.CARD_NAME_Y + cardsGrowth())
					end,
					Size = Layout.CARD_NAME_TEXT,
					ZIndex = 4,
					Color = function(): Color3
						if not isKnown() then return Palette.Lavender end
						return kind.Color:Lerp(Dimmed.DARK, Dimmed.COUNT * dim())
					end,
					Text = PotionsCore.ShardWord(kind),
				}),
				Lettered.Words({
					Name = "Count",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = function()
						return UDim2.fromOffset(CARD_WIDTH / 2, Layout.CARD_COUNT_Y + cardsGrowth())
					end,
					Size = Layout.CARD_COUNT_TEXT,
					ZIndex = 4,
					Color = function(): Color3
						if not isKnown() then return Palette.Lavender end
						return if isShort() then Palette.White:Lerp(kind.Color, 0.35) else kind.Color
					end,
					IsVerbatim = true,
					Text = function()
						-- EXPLOSIVE / MONSTERS under one's outline: what drops it.
						if not isKnown() then return Translate.T("MONSTERS") end
						local now = math.max(0, math.round(count()))
						return if isShort() then `{now} / {kind.Cost}` else `x{now}`
					end,
				}),
			}),
			-- His check box in the top right of a picked card.
			create("Frame")({
				Name = "Check",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -10, 0, 10),
				Size = UDim2.fromOffset(Layout.CHECK, Layout.CHECK),
				BackgroundColor3 = Palette.Ink,
				BorderSizePixel = 0,
				ZIndex = 6,
				Visible = isPicked,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				create("UIStroke")({ Color = Palette.Green, Thickness = 2 }),
				Components.Picture(EIcons.Check, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = Components.PictureBox(Layout.CHECK - 6),
					ImageColor3 = Palette.Green,
				}),
			}),
		}),
	}) :: TextButton
end

-- ============================== Bottom ==============================

-- BREW POTION: green while it can go, with the light crossing it now and then; violet with the price where a brew is
-- sold for Robux; grey with what is missing otherwise.
local function brewButton(state: Types.TLabState, actions: Types.TLabActions): TextButton
	local rect = Layout.BREW
	local mode = derive(function(): string
		return Mutate.Mode(state)
	end)
	local isLive = derive(function(): boolean
		return mode() ~= "Off"
	end)
	local isBuy = derive(function(): boolean
		return mode() == "Buy"
	end)
	local words = derive(function(): string
		local current = mode()
		if current == "Buy" then
			local count = Mutate.BuyCount(state)
			return if count == 1 then Translate.T("BUY A BREW") else Translate.F("BUY {count} BREWS", { count = count })
		end
		if current == "Off" then return Mutate.Blocker(state) or "" end
		local count = Mutate.Count(state)
		return if count == 1 then Translate.T("BREW POTION") else Translate.F("BREW {count} POTIONS", { count = count })
	end)
	local hand = Hand.React("Operate", isLive)
	local shake = shakeOf(state, "Brew")
	local called = derive(function(): number
		if not isLive() then return 1 end
		return Progress(state.Now(), state.CalledAt(), Timing.CALL)
	end)

	local brewKind = function(): string
		local current = mode()
		if current == "Brew" then return "Go" end
		return if current == "Buy" then "Violet" else "Off"
	end
	local brewColor = function(): Color3
		return Components.SlabColor(brewKind())
	end

	return Components.Button({
		Name = "Brew",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(rect.Min.X + rect.Width / 2 + math.round(shake()), rect.Min.Y + rect.Height / 2)
		end,
		Size = UDim2.fromOffset(rect.Width, rect.Height),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Interactable = Parts.Uncovered(state),
		Activated = function()
			hand.Commit()
			actions.Brew()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Slab({
			Kind = brewKind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return if isLive() then 0.6 - 0.3 * hand.Light() else 0.85
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, called), 3, rect.Width / rect.Height),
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
					Picture = EIcons.Flask,
					Longest = Layout.BREW_GLYPH,
					LetterSize = Layout.BREW_TEXT,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = brewColor,
					LayoutOrder = 1,
					ImageTransparency = function()
						return if isLive() then 0 else 0.4
					end,
					ZIndex = 4,
				}),
				-- Letter-spaced as every primary slab's word is; spaced by letter, so built again as the words change.
				function()
					local text = words()
					return vide.untrack(function()
						return Lettered.Tracked({
							Text = text,
							Size = Layout.BREW_TEXT,
							Tracking = 2,
							Color = brewColor,
							LayoutOrder = 2,
							ZIndex = 4,
						})
					end)
				end,
				Lettered.Picture({
					Name = "Robux",
					Picture = "Robux",
					Longest = Layout.ROBUX,
					LetterSize = Layout.BREW_TEXT,
					Color = brewColor,
					LayoutOrder = 3,
					Visible = isBuy,
					ZIndex = 4,
				}),
				Lettered.Words({
					Name = "Price",
					LayoutOrder = 4,
					Size = Layout.BREW_TEXT,
					Color = brewColor,
					Visible = isBuy,
					IsVerbatim = true,
					Text = function()
						return tostring(PotionsCore.BREW_PRICES[Mutate.BuyCount(state)] or 0)
					end,
					ZIndex = 4,
				}),
			}),
		}),
	}) :: TextButton
end

-- The shards' cards in a window clipped at ROW_MARGIN that scrolls sideways once they run past the column: dragged
-- on touch, and to the pad's selection, by the engine; the wheel, which the engine does not turn sideways, steps it a
-- card a notch here.
local function soulsRow(
	state: Types.TLabState,
	cards: { any },
	groupAt: () -> Vector2,
	soulsShown: () -> number,
	soulsDrop: () -> number
): ScrollingFrame
	local window: ScrollingFrame
	local tween: Tween? = nil
	local target = 0

	local function onWheel(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
		if not state.IsOpen() or state.Tab() ~= 1 or state.IsMenuOpen() or soulsShown() < 1 then return end
		local at, size = window.AbsolutePosition, window.AbsoluteSize
		local point = input.Position
		if point.X < at.X or point.X > at.X + size.X or point.Y < at.Y or point.Y > at.Y + size.Y then return end
		local isGoing = tween ~= nil and tween.PlaybackState == Enum.PlaybackState.Playing
		local from = if isGoing then target else window.CanvasPosition.X
		target = math.clamp(from - point.Z * (CARD_WIDTH + Layout.CARD_GAP), 0, ROW_CANVAS - ROW_WINDOW)
		if tween then tween:Cancel() end
		tween = TweenService:Create(
			window,
			TweenInfo.new(Timing.SCROLL, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ CanvasPosition = Vector2.new(target, 0) }
		)
		tween:Play()
	end

	if IS_ROW_SCROLLED then
		local connection = UserInputService.InputChanged:Connect(onWheel)
		vide.cleanup(function()
			connection:Disconnect()
			if tween then tween:Cancel() end
		end)
	end

	window = create("ScrollingFrame")({
		Name = "Row",
		Position = UDim2.fromOffset(Layout.SOULS_MARGIN - Layout.ROW_MARGIN, 0),
		Size = UDim2.new(0, ROW_WINDOW, 1, 0),
		CanvasSize = UDim2.new(0, math.max(ROW_CANVAS, ROW_WINDOW), 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Scrollbar.EngineBarHidden,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollingEnabled = IS_ROW_SCROLLED,
		Selectable = false,
		create("Frame")({
			Name = "Screen",
			Position = function()
				return UDim2.fromOffset(Layout.ROW_MARGIN - Parts.LEFT, -groupAt().Y + math.round(soulsDrop()))
			end,
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			cards,
		}),
	}) :: ScrollingFrame

	return window
end

function Mutate.Build(state: Types.TLabState, actions: Types.TLabActions): { any }
	local slots =
		{ Parts.Dealt(state, 1, ScreenMotion.Deal(0, 1, 1)), Parts.Dealt(state, 1, ScreenMotion.Deal(0, 1, 2)) }
	local result = Parts.Dealt(state, 1, ScreenMotion.Deal(0, 1, 3))
	local bottom = Parts.Dealt(state, 1, ScreenMotion.Deal(0, 4, 1))
	-- Once for the count menu's rows.
	local souls = derive(function(): number
		return affordable(state)
	end)
	local isLive = derive(function(): boolean
		return Mutate.Mode(state) ~= "Off"
	end)
	local soulsShown = Tray.SoulsShown(state)
	local soulsDrop = Tray.SoulsDrop(soulsShown)
	-- The shards' section's room inside the group that fades it as the tray takes its place: the cards, their glow,
	-- brackets and the hand's growth.
	local groupAt = function(): Vector2
		return Vector2.new(Parts.LEFT - Layout.SOULS_MARGIN, Layout.CARDS_Y + topGrowth() - Layout.SOULS_MARGIN)
	end

	local cards = {}
	for index, shard in PotionsCore.SHARDS do
		cards[index] = vide.show(Kept.InTurn(), function()
			return energyCard(state, actions, shard, index, soulsShown)
		end)
	end

	return {
		ingredient(state, actions, 1, slots[1]),
		ingredient(state, actions, 2, slots[2]),
		resultCard(state, actions, result),
		motes(state),
		-- The shards' title comes in as every title does, on its row of the wave.
		Parts.Header(
			Tray.Title(state, soulsShown),
			Tray.Info(state, soulsShown),
			Layout.HEADER_Y,
			function()
				return if soulsShown() > 0.5 then EIcons.Shard else EIcons.PotionBottle
			end,
			nil,
			{
				Position = function()
					return UDim2.fromOffset(Parts.LEFT, Layout.HEADER_Y + topGrowth())
				end,
			},
			Parts.Titled(state, 1, ScreenMotion.Deal(0, 2, 1))
		),
		Components.FadeGroup("Souls", soulsShown, {
			Position = function()
				local at = groupAt()
				return UDim2.fromOffset(at.X, at.Y)
			end,
			Size = function()
				return UDim2.fromOffset(
					Parts.RIGHT - Parts.LEFT + 2 * Layout.SOULS_MARGIN,
					Layout.CARD_SIZE.Y + cardsGrowth() + 2 * Layout.SOULS_MARGIN
				)
			end,
			ZIndex = 3,
		}, {
			soulsRow(state, cards, groupAt, soulsShown, soulsDrop),
		}),
		Tray.Build(state),
		-- His rects, so the bottom row keeps its place as the panel grows over it, dropping in as one; over the cards,
		-- where the count's menu opens.
		Components.FadeGroup("Bottom", bottom, {
			Position = function()
				return UDim2.fromOffset(0, Parts.Lift() - math.round(ScreenMotion.Timing.PIECE_DROP * (1 - bottom())))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 11,
		}, {
			brewButton(state, actions),
			countPicker.Build({
				Rect = Layout.COUNT,
				Caption = "BREW",
				Options = PotionsCore.BREW_COUNTS,
				Picked = state.BrewCount,
				IsOpen = state.IsMenuOpen,
				MenuAt = state.MenuAt,
				Now = state.Now,
				IsLive = isLive,
				IsReachable = function(count: number): boolean
					return count <= math.max(souls(), 1)
				end,
				Price = function(count: number): number?
					local isSold = state.BrewsLeft() <= 0
						and state.CanBuyBrew()
						and PotionsCore.BREW_PRODUCTS[count] ~= 0
						and Switched.IsProductOn(PotionsCore.BREW_PRODUCTS[count])
					return if isSold then PotionsCore.BREW_PRICES[count] else nil
				end,
				SetOpen = actions.SetMenu,
				Pick = actions.PickCount,
			}),
		}),
	}
end

return Mutate
