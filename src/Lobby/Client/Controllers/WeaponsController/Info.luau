--!nonstrict
-- The info panel (his right panel): the picked gun's rarity, name, level as stars and three numbers, and what its next
-- level costs. Its big slab raises the gun; the bottom one gets it (its price in Gems, its bundle, Roblox Plus, the day
-- that gives it) and then equips it. TRY takes the gun to the shooting range; SHOW wears it on the back, and reads HIDE
-- on the gun worn.
--
-- One set of pieces for every state: the upgrade's header, cost and slab are hidden until the gun is owned, and the
-- slabs change colour and word rather than being swapped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DetailParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DetailParts)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Presence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Presence)
local PriceStrike = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PriceStrike)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local ShardParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ShardParts)
local StatParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.StatParts)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local Colors = require(script.Parent.Parent.EquipmentController.Locker.Colors)
local Paint = require(script.Parent.Paint)
local Parts = require(script.Parent.Parts)
local Specials = require(script.Parent.Specials)
local lobbyGuide = require(script.Parent.Parent.Parent.Utils.lobbyGuide)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local GUNS = DataCore.Weapons.ById
-- What each gun that does more than shoot does, by gun Id: the ? is only on these.
local SPECIALS = Specials.ByGunId
local STARS = LevelStars.Count(LoadoutCore.MAX_LEVEL)
-- How many types of shards a weapon's last levels ask for (ShardsCore.GUN_KINDS).
local SHARD_TYPES = 2
-- The next level in the upgrade's header, as rich text.
local NEXT_LEVEL = Palette.Green:ToHex()

-- His drawn rects in px at 1080, from the panel's top left.
local Layout = table.freeze({
	PANEL_RIGHT = 40,
	PANEL_Y = 190,
	-- 80 px wider than his 440, as every side panel (the list across holds three cards a row).
	SIZE = Vector2.new(520, 850),
	MARGIN = 48,
	TAG = Vector2.new(24, 24),
	TAG_HEIGHT = 31,
	TAG_PAD = 22,
	TAG_GAP = 17,
	TAG_TEXT = 21,
	NAME = Vector2.new(24, 66),
	NAME_SIZE = Vector2.new(472, 56),
	-- The ? at the name row's right end (its top here), on a gun that does more than shoot, the name HELP_GAP clear of
	-- it; what it opens hangs from EXPLAIN_Y, just under the name, over the stars and stats.
	HELP_Y = 74,
	HELP_SIZE = DetailParts.Look.HELP_SIZE,
	HELP_GAP = 16,
	EXPLAIN_Y = 130,
	STAR_X = 35,
	STAR_STEP = 32,
	STAR_Y = 144,
	STAR = 23,
	-- The three stat rows (StatParts.Meter): the first's top, a row's step down, their width.
	STAT_X = 24,
	STAT_Y = 170,
	STAT_STEP = 62,
	STAT_WIDTH = 472,
	-- The upgrade's header (Heading's panel title): its row's left and middle, the level's right, the rule.
	HEADER_ROW = Vector2.new(24, 383),
	HEADER_RIGHT = 496,
	HEADER_RULE = Vector2.new(24, 408),
	RULE_WIDTH = 472,
	-- The cost block (every details panel's: DetailParts.Cost), its width.
	COST = Vector2.new(24, 426),
	COST_WIDTH = 472,
	ACTION = Vector2.new(23, 543),
	SLAB_SIZE = Vector2.new(474, 78),
	-- The line that strikes a price out on it: about its gem and three figures.
	STRIKE_WIDTH = 150,
	TRY = Vector2.new(24, 666),
	-- 22 apart (his 16): under a press one's brackets reach 14 px out, and his crossed.
	SHOW = Vector2.new(271, 666),
	SMALL_SIZE = Vector2.new(225, 64),
	-- With COLORS between them on a gun that can be painted: three across, 22 apart.
	THIRD_SIZE = Vector2.new(142, 64),
	THIRD_STEP = 165,
	EQUIP = Vector2.new(23, 749),
	-- The trait tags: their side padding (narrower than the rarity's, so three fit a row) and gap, both ways.
	TRAIT_PAD = 14,
	TRAIT_GAP = 10,
})

local Timing = table.freeze({
	-- The third panel in: the list, the stage, then this.
	PANEL_DELAY = ScreenMotion.PanelDelay(3),
	-- What is on the panel is one wave of rows down it (ScreenMotion's details panel), each row's place in it here:
	-- each drops in and fades, a button grows. A pick replays the rows that change.
	ROWS = table.freeze({
		TAGS = 1,
		NAME = 2,
		STARS = 3,
		STATS = 4,
		HEADER = 5,
		COST = 6,
		ACTION = 7,
		TRAITS = 8,
		SMALL = 9,
		EQUIP = 10,
	}),
	-- A star lighting.
	STAR = 0.22,
	-- A press refused: the cost block shakes (Motion.Shake) and its numbers flash pink.
	JOLT = 7,
	JOLT_SECONDS = 0.16,
	REFUSED = 0.5,
	-- A press on the bottom slab refused (an EQUIP, a purchase): it shakes (the equipment page's slab, in px and
	-- seconds).
	LOCKED_JOLT = 8,
	LOCKED_JOLT_SECONDS = 0.3,
	-- The equip slab turning green: its tick grows in.
	TICK_POP = 0.5,
	-- The ? opening or shutting (the equipment page's).
	HELP = 0.14,
	-- COLORS and the stats changing places: what goes fades over SWAP_OUT, what comes starts dealing in at SWAP_LEAD.
	SWAP_OUT = 0.12,
	SWAP_LEAD = 0.07,
	-- TRY and SHOW making room for COLORS, or closing up as it goes.
	THIRDS = 0.2,
})

-- His colours that are not in the Palette: an unlit star. TRY's edge is every small button's (DetailParts).
local STAR_OFF = Color3.fromRGB(61, 57, 76)
-- The panel is raised to just under the top bar, its bottom staying put: what is written on it rides up with the top,
-- and so does the button under the cost; TRY, SHOW and EQUIP keep their place.
local lift = panelTop.Lift(Layout.PANEL_Y)

-- COLORS' rows between the name and the small buttons, from the panel's top left as his layout has it: what the panel is raised by
-- goes to the picker's square. Two slots a line, the picker the panel's width, nine colours a line, and one line each for the gradient's
-- switch with its two stops and for its fade.
local PAINT_PLACES: Colors.TPlaces = table.freeze({
	Slots = Vector2.new(24, 138),
	SlotSize = Vector2.new(225, 42),
	SlotGap = Vector2.new(22, 18),
	Square = Vector2.new(24, 258),
	SquareSize = Vector2.new(472, 112),
	Grow = lift,
	SlotLine = 60,
	HueY = 388,
	QuickY = 434,
	Quick = 36,
	QuickStep = Vector2.new(54.5, 54),
	QuickAcross = 9,
	Gradient = Vector2.new(24, 564),
	SwitchRight = 249,
	Stops = Vector2.new(271, 542),
	StopSize = Vector2.new(102, 44),
	StopGap = 21,
	Middle = Vector2.new(24, 618),
	Blend = Vector2.new(271, 618),
	FadeWidth = 225,
	IsBare = true,
})

-- What a gun's bullets do that its three numbers do not show, each an outlined tag as the index's attack tags are:
-- its word in the player's language, and whether this gun has it.
local TRAITS = table.freeze({
	{
		Word = function(gun: TData.TGun): string
			return Translate.F("{count} PELLETS", { count = gun.Pellets })
		end,
		Has = function(gun: TData.TGun): boolean
			return gun.Pellets > 1
		end,
	},
	{
		Word = function(): string
			return Translate.T("FANS OUT")
		end,
		Has = function(gun: TData.TGun): boolean
			return (gun.FanDeg or 0) > 0
		end,
	},
	{
		Word = function(gun: TData.TGun): string
			return Translate.F("PIERCES {count}", { count = gun.Pierce })
		end,
		-- A beam's pierce is the whole line: it says so in its own words.
		Has = function(gun: TData.TGun): boolean
			return (gun.Pierce or 0) > 0 and not gun.IsBeam
		end,
	},
	{
		Word = function(): string
			return Translate.T("HITS ALL IN LINE")
		end,
		Has = function(gun: TData.TGun): boolean
			return gun.IsBeam == true
		end,
	},
	{
		Word = function(): string
			return Translate.T("KNOCKBACK")
		end,
		Has = function(gun: TData.TGun): boolean
			return (gun.Knockback or 0) > 0
		end,
	},
	{
		Word = function(): string
			return Translate.T("EXPLODES")
		end,
		Has = function(gun: TData.TGun): boolean
			-- A giant hand's is only how wide its aim looks for a crowd.
			return (gun.SplashRadius or 0) > 0 and gun.Spell ~= "Hands"
		end,
	},
	{
		-- Asked of every gun, whatever its Has says: the word is built before the trait is picked.
		Word = function(gun: TData.TGun): string
			local chain = gun.Chain
			return if chain then Translate.F("CHAINS {count}", { count = chain.Jumps }) else Translate.T("CHAINS")
		end,
		Has = function(gun: TData.TGun): boolean
			return gun.Chain ~= nil
		end,
	},
})

local Info = {}

type TSide = "Stats" | "Paint"

-- The panel's middle across the page's 1920.
Info.CENTER_X = 1920 - Layout.PANEL_RIGHT - Layout.SIZE.X / 2

-- The middle of star `star`, in his 1920 x 1080: Flight pours a level's Gems into it. The panel stands out past it by
-- the page's spread on a screen wider than 16:9, and so does the star.
function Info.StarAt(star: number): Vector2
	return Vector2.new(
		1920 + pageSpread.Spread() - Layout.PANEL_RIGHT - Layout.SIZE.X + Layout.STAR_X + Layout.STAR_STEP * (star - 1),
		Layout.PANEL_Y - lift() + Layout.STAR_Y
	)
end

-- The middle of shard type `index`'s picture in the cost block, in his 1920 x 1080: a last level's shards fly out of it.
function Info.ShardAt(index: number): Vector2
	return Vector2.new(
		1920 + pageSpread.Spread() - Layout.PANEL_RIGHT - Layout.SIZE.X + Layout.COST.X,
		Layout.PANEL_Y - lift() + Layout.COST.Y
	) + ShardParts.ShardAt(Layout.COST_WIDTH, SHARD_TYPES, index)
end

-- A number as he prints a stat: whole past 100, else to one place, with no trailing ".0".
local function stat(value: number): string
	if value >= 100 then return tostring(math.round(value)) end
	local tenths = math.round(value * 10) / 10
	return if tenths == math.floor(tenths) then tostring(math.floor(tenths)) else string.format("%.1f", tenths)
end

-- A stat's level bar: a cell a level bought.
local STAT_CELLS = LoadoutCore.MAX_LEVEL - 1

-- One of the gun's three stat rows (StatParts.LevelRow, every screen's): its picture and caption, its number rolling to
-- each value it takes, what the next level adds in green, and for a stat that levels (`Level`) the bar filling to the
-- levels bought with the next one's reach a green ghost. Its numbers run up from nothing as the screen opens.
local function statRow(
	state: Types.TWeaponsState,
	actions: Types.TWeaponsActions,
	index: number,
	spec: {
		Caption: string,
		Icon: string,
		Accent: Color3,
		Value: () -> number,
		Bonus: (() -> number?)?,
		Level: (() -> number?)?,
		Gun: () -> TData.TGun,
	}
): Frame
	local delay = ScreenMotion.Deal(Timing.PANEL_DELAY, Timing.ROWS.STATS, index)
	local levelOf = spec.Level
	return StatParts.LevelRow({
		Icon = spec.Icon,
		Caption = spec.Caption,
		Accent = spec.Accent,
		Value = spec.Value,
		Format = stat,
		Next = spec.Bonus,
		NextFormat = function(amount: number): string
			return `+{stat(amount)}`
		end,
		Level = if levelOf
			then function(): number?
				local level = levelOf()
				return if level then level - 1 else nil
			end
			else nil,
		Cells = STAT_CELLS,
		Identity = function()
			return spec.Gun().Id
		end,
		Start = function(): number?
			return if state.IsOpen() then state.ToggledAt() + delay else nil
		end,
		Now = state.Now,
		Stir = actions.Stir,
	}, {
		Name = spec.Caption,
		Position = UDim2.fromOffset(Layout.STAT_X, Layout.STAT_Y + (index - 1) * Layout.STAT_STEP),
		Size = UDim2.fromOffset(Layout.STAT_WIDTH, StatParts.Look.ROW_HEIGHT),
	})
end

-- His slab with a picture and a spaced-out word (every slab's: DetailParts.SlabWords), both changing with `look`
-- ({ Kind, Picture, Word }). `pop` swells the picture. `strike`, for a slab whose price can be struck out and given
-- away.
local function slab(
	look: () -> { Kind: string, Picture: string?, Word: string },
	hand: Hand.TReaction,
	pop: (() -> number)?,
	props: { [any]: any },
	strike: PriceStrike.TStrike?
): TextButton
	return Components.Button({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SLAB_SIZE.X, Layout.SLAB_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		hand.Events,
		Components.Slab({
			Kind = function()
				return look().Kind
			end,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({ Scale = hand.Scale }),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3),
			DetailParts.SlabWords(
				{
					Glyph = function(): string?
						return look().Picture
					end,
					Word = function(): string
						return look().Word
					end,
					Kind = function(): string
						return look().Kind
					end,
					Pop = pop,
				},
				if strike
					then {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						create("UIScale")({
							Scale = function()
								return PriceStrike.Scale(strike.Since())
							end,
						}),
					}
					else nil
			),
			if strike then PriceStrike.Build(strike, Layout.STRIKE_WIDTH, Palette.Green) else nil,
		}),
		props,
	}) :: TextButton
end

-- One trait's tag, quiet in the gun's rarity colour (Components.Tag) and shown only on a gun that has it.
local function trait(order: number, gun: () -> TData.TGun, accent: () -> Color3): Frame
	local spec = TRAITS[order]
	return Components.Tag({
		Accent = accent,
		Text = function()
			return spec.Word(gun())
		end,
		IsQuiet = true,
		Height = Layout.TAG_HEIGHT,
		TextSize = Layout.TAG_TEXT,
		Pad = Layout.TRAIT_PAD,
		AutoLocalize = false,
	}, {
		Name = "Trait",
		LayoutOrder = order,
		Visible = function()
			return spec.Has(gun())
		end,
	})
end

-- `paint`: COLORS, whose rows change places with the gun's stats.
function Info.Build(
	state: Types.TWeaponsState,
	actions: Types.TWeaponsActions,
	elapsed: () -> number,
	paint: Paint.TPaint
): Frame
	local drop = Parts.Drop(state, elapsed, Timing.PANEL_DELAY)
	local faded = Parts.Faded(state, elapsed, Timing.PANEL_DELAY)
	local panelLanded = Parts.Landed(state, elapsed, Timing.PANEL_DELAY)
	local gun = derive(function()
		return GUNS[state.Selected()]
	end)
	local rarity = derive(function()
		return Parts.RARITIES[gun().Rarity]
	end)
	-- The server's level, nil for a gun not owned. The screen shows a level once its Gems have landed, and prices the
	-- one a press buys now: past the levels still asked.
	local level = derive(function(): number?
		return state.Levels()[gun().Id]
	end)
	local paidAt = derive(function(): { [number]: number }?
		return state.UpgradeFlights()[gun().Id]
	end)
	local landed = derive(function(): number?
		local current = level()
		return if current then LevelStars.Landed(current, paidAt(), state.Now()) else nil
	end)
	local asked = derive(function(): number?
		local current = level()
		if not current then return nil end
		local id = gun().Id
		for _, ask in state.UpgradeAsks() do
			if ask.Gun == id then
				current += 1
			end
		end
		return current
	end)
	-- The Gems the levels still asked owe, which the profile has not taken yet.
	local owed = derive(function(): number
		local sum = 0
		for _, ask in state.UpgradeAsks() do
			sum += ask.Cost
		end
		return sum
	end)
	-- The upgrade's header, cost and slab are drawn for a gun owned only.
	local isOwned = derive(function(): boolean
		return level() ~= nil
	end)
	-- A gun not owned prices its first level: what raising it will cost once it is got.
	local cost = derive(function(): number?
		return LoadoutCore.UpgradeCost(gun(), asked() or 1)
	end)
	-- The shards that level asks for besides (the last two's), and what is left of a type past the levels asked.
	local shards = derive(function(): { ShardsCore.TCost }?
		return LoadoutCore.UpgradeShards(gun(), asked() or 1)
	end)
	local heldShards = function(shardId: number): number
		return ShardsCore.Left(state.Energy(), shardId, state.UpgradeAsks())
	end
	-- A level waits for a purchase's answer.
	local canPay = derive(function(): boolean
		local price = cost()
		if not level() or not price or state.Gems() - owed() < price then return false end
		if not ShardsCore.Covers(state.Energy(), shards(), state.UpgradeAsks()) then return false end
		return state.Pending() ~= "Buy" and state.Pending() ~= "Claim"
	end)
	local way = derive(function(): Parts.TWay
		return Parts.WayOf(gun())
	end)
	-- A purchase waits for every answer (its Sync is held while its Gems fly). BoughtAt is where a purchase's Gems
	-- land, in the future while they fly.
	local isGift = derive(function(): boolean
		return lobbyGuide.IsGift("Gun")
	end)
	local struck = PriceStrike.Since(state.Now, lobbyGuide.StruckAt)
	local isStruck = derive(function(): boolean
		return isGift() and PriceStrike.IsFree(struck())
	end)
	local canBuy = derive(function(): boolean
		if isGift() then return level() == nil and state.Pending() == nil and state.Now() >= state.BoughtAt() end
		if level() or way() ~= "Gems" or state.Gems() - owed() < gun().Price then return false end
		return state.Pending() == nil and owed() == 0 and state.Now() >= state.BoughtAt()
	end)
	-- Loadout.Sync names every tier's gun, a starter too. A gun is equipped as it is shown only in the look it is
	-- held in: with another look of it on show, EQUIP is the way to hold it in that one.
	local isEquipped = derive(function(): boolean
		local current = gun()
		return state.Equipped()[current.Tier] == current.Id and Parts.HeldLook(state, current.Id) == state.Look()
	end)
	local ownsLook = derive(function(): boolean
		return Parts.OwnsLook(state, gun().Id, state.Look())
	end)
	-- Row `order`'s way in, 0 to 1: its drop (decelerating) and its fade (on the clock, UI.md 5o), from its place in the
	-- open's wave, and again from a pick for a row that shows the gun (`isPicked`), without the open's lead.
	-- `side`: a row of COLORS or of the stats that give them their place; the ones on their way in are dealt in the same wave,
	-- the others fade where they stand. nil: a row that is there for both.
	local function rowMotion(
		order: number,
		isPicked: boolean,
		column: number?,
		side: TSide?
	): (() -> number, () -> number)
		local at = ScreenMotion.Deal(Timing.PANEL_DELAY, order, column)
		local step = ScreenMotion.Timing.DEAL_STAGGER * (order - 1 + (column or 1) - 1)
		local arrived = derive(function(): number
			local opened = ScreenMotion.Piece(state.IsOpen(), elapsed(), at)
			if not isPicked then return opened end
			return math.min(opened, ScreenMotion.Piece(true, state.Now() - state.SelectedAt(), step))
		end)
		local shown = derive(function(): number
			if not state.IsOpen() then return 1 end
			local opened = Motion.Out(Progress(elapsed(), at, ScreenMotion.Timing.FADE))
			if not isPicked then return opened end
			return math.min(
				opened,
				Motion.Out(Progress(state.Now() - state.SelectedAt(), step, ScreenMotion.Timing.FADE))
			)
		end)
		if not side then return arrived, shown end

		local swapStep = Timing.SWAP_LEAD
			+ ScreenMotion.Timing.DEAL_STAGGER * (order - Timing.ROWS.STARS + (column or 1) - 1)
		local isIn = function(): boolean
			return state.IsPainting() == (side == "Paint")
		end
		local swapArrived = derive(function(): number
			if not isIn() then return arrived() end
			return math.min(arrived(), ScreenMotion.Piece(true, state.Now() - state.PaintingAt(), swapStep))
		end)
		local swapShown = derive(function(): number
			local since = state.Now() - state.PaintingAt()
			if not isIn() then return math.min(shown(), 1 - Progress(since, 0, Timing.SWAP_OUT)) end
			return math.min(shown(), Motion.Out(Progress(since, swapStep, ScreenMotion.Timing.FADE)))
		end)
		return swapArrived, swapShown
	end

	-- Row `order`'s pieces (or the one at `column` across it), laid on the panel as they stand, in a layer that drops
	-- in and fades as it arrives.
	local function row(
		name: string,
		order: number,
		isPicked: boolean,
		content: { any },
		column: number?,
		side: TSide?
	): { Instance }
		local arrived, shown = rowMotion(order, isPicked, column, side)
		-- What has faded out takes no press.
		if side then
			content = {
				create("Frame")({
					Name = "Side",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					Visible = function()
						return shown() > 0
					end,
					content,
				}),
			}
		end
		return Components.FadeGroup(name, shown, {
			Position = function()
				return UDim2.fromOffset(0, -math.round(ScreenMotion.Timing.PIECE_DROP * (1 - arrived())))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}, content)
	end

	local function statsRow(
		name: string,
		order: number,
		isPicked: boolean,
		content: { any },
		column: number?
	): { Instance }
		return row(name, order, isPicked, content, column, "Stats")
	end
	local function paintRow(name: string, order: number, content: { any }): { Instance }
		return row(name, order, false, content, nil, "Paint")
	end

	-- A title's row (the gun's tag and name, the UPGRADE header): every title slides in from the left and fades on its
	-- row's start (ScreenMotion.Title), never drops. `content` is handed how much of the row's rule is drawn.
	local function titleRow(
		name: string,
		order: number,
		isPicked: boolean,
		content: (ruled: () -> number) -> { any },
		side: TSide?
	): { Instance }
		local _, shown = rowMotion(order, isPicked, nil, side)
		local at = ScreenMotion.Deal(Timing.PANEL_DELAY, order)
		local step = ScreenMotion.Timing.DEAL_STAGGER * (order - 1)
		local slide = derive(function(): number
			local opened = ScreenMotion.Title(state.IsOpen(), elapsed(), at)
			if not isPicked or not state.IsOpen() then return opened end
			return math.min(opened, ScreenMotion.Title(true, state.Now() - state.SelectedAt(), step))
		end)
		local ruled = derive(function(): number
			return ScreenMotion.Rule(state.IsOpen(), elapsed(), at)
		end)
		return Components.FadeGroup(name, shown, {
			Position = function()
				return UDim2.fromOffset(math.round(slide()), 0)
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
		}, content(ruled))
	end
	local refused = derive(function(): number
		return Motion.Fade(state.Now(), state.RefusedAt(), Timing.REFUSED)
	end)
	-- The last level's landing, which strikes the cost block's crown.
	local lastPaidAt = LevelStars.PaidAt(paidAt, STARS)
	local crownedAt = function(): number
		return lastPaidAt() + LevelStars.FLIGHT_SECONDS
	end
	local jolt = function(): number
		local at = state.RefusedAt()
		return Timing.JOLT * Motion.Shake(Progress(state.Now(), at, Timing.JOLT_SECONDS), at)
	end

	-- The stars: one a level bought, each lighting in turn from their row's start; the one a level's Gems land in is
	-- struck in. The first not lit is outlined.
	local starsAt = ScreenMotion.Deal(Timing.PANEL_DELAY, Timing.ROWS.STARS)
	local stars = table.create(STARS)
	for index = 1, STARS do
		local lit = derive(function(): number
			if index >= (landed() or 0) then return 0 end
			if not state.IsOpen() then return 1 end
			return Progress(elapsed(), starsAt + ScreenMotion.Timing.STAR_STEP * (index - 1), Timing.STAR)
		end)
		stars[index] = LevelStars.Star({
			Glyph = Layout.STAR,
			ZIndex = 4,
			Off = STAR_OFF,
			Now = state.Now,
			Lit = lit,
			IsOutlined = function(): boolean
				local shown = landed()
				return shown ~= nil and LevelStars.IsOutlined(index, shown, LoadoutCore.MAX_LEVEL)
			end,
			PaidAt = LevelStars.PaidAt(paidAt, index),
			IsGrand = function(): boolean
				return LoadoutCore.UpgradeShards(gun(), index) ~= nil
			end,
		}, {
			Name = `Star{index}`,
			Position = UDim2.fromOffset(Layout.STAR_X + Layout.STAR_STEP * (index - 1), Layout.STAR_Y),
			create("UIScale")({
				Scale = function()
					return 1 + 0.25 * Motion.Bump(lit())
				end,
			}),
		})
	end

	-- What the next level adds, nil when there is none to show.
	local function nextBonus(of: (gun: any, level: number) -> number): () -> number?
		return function(): number?
			local current = landed()
			if not current or current >= LoadoutCore.MAX_LEVEL then return nil end
			return of(gun(), current + 1) - of(gun(), current)
		end
	end

	local actionHand = Hand.React("Operate", canPay)
	local actionLook = derive(function()
		local current = level()
		-- Hidden while the gun is not owned (isOwned): only its look while it leaves.
		if not current then return { Kind = "Off", Picture = EIcons.Lock, Word = "UPGRADE" } end
		-- In the batch that makes a gun owned, `asked` can still be nil from before it was: this reruns as it updates.
		if (asked() or current) >= LoadoutCore.MAX_LEVEL then return { Kind = "Off", Word = "MAXED" } end
		if Parts.IsOff(gun()) then return { Kind = "Off", Picture = EIcons.Lock, Word = "UPGRADE" } end
		return { Kind = if canPay() then "Gold" else "Off", Picture = EIcons.Rank, Word = "UPGRADE" }
	end)
	local equipHand = Hand.React("Operate", function()
		if state.IsSellingPass() then return true end
		if state.Pending() ~= nil or Parts.IsOff(gun()) then return false end
		if level() then
			if not ownsLook() then return Parts.IsGold(gun(), state.Look()) end
			return not isEquipped()
		end
		local kind = way()
		return if kind == "Gems" then canBuy() else true
	end)
	-- A gun not owned: how it is got (Parts.WayOf). A bundle's slab is its offer's name, Plus's what a press does.
	local equipLook = derive(function()
		local current = gun()
		-- A paint tried on without the pass, as the locker's foot sells it.
		if state.IsSellingPass() then return { Kind = "Gold", Picture = EIcons.StyleHat, Word = "UNLOCK STYLE" } end
		if Parts.IsOff(current) then return { Kind = "Off", Picture = EIcons.Lock, Word = "UNAVAILABLE" } end
		if not level() then
			local kind = way()
			if kind == "Daily" then
				-- In the daily rewards' pink (the card's DAY chip), live: a press shows that day's card.
				return {
					Kind = "Pink",
					Picture = EIcons.GiftBox,
					Word = Translate.F("DAY {day}", { day = DailyRewardsCore.DayOf(current.Name) }),
				}
			elseif kind == "Bundle" then
				local offer = ShopCore.BundleOf(current.Name)
				-- The shop's bag, never the gift box: a bundle is bought, and the box reads as free.
				return {
					Kind = "Go",
					Picture = EIcons.ShoppingBag,
					Word = if offer then ShopCore.FullTitle(offer) else "BUNDLE",
				}
			elseif kind == "Free" then
				-- A press opens the free rewards, whose last step gives it.
				return { Kind = "Go", Picture = EIcons.GiftBox, Word = "FREE REWARD" }
			elseif kind == "Market" then
				-- Its cocoon hangs in the Spider Queen's lair when it is in stock: a press shuts the screens.
				return { Kind = "Violet", Picture = EIcons.WebOfFortune, Word = "WEB OF FORTUNE" }
			elseif kind == "Achievement" then
				-- A press shows it on the ACHIEVEMENTS tab, with how far it has got.
				return { Kind = "Violet", Picture = EIcons.Trophy, Word = "ACHIEVEMENT" }
			elseif kind == "Plus" then
				if state.IsPlusMember() then return { Kind = "Go", Picture = EIcons.GiftBox, Word = "CLAIM FREE" } end
				return { Kind = "Violet", Picture = "Plus", Word = "GET ROBLOX PLUS" }
			end
			-- The tutorial's gift, once its price is struck out.
			if isStruck() then return { Kind = "Go", Picture = EIcons.GiftBox, Word = "FREE" } end
			return {
				Kind = if canBuy() then "Gold" else "Off",
				Picture = EIcons.Gem,
				Word = Components.Commas(current.Price),
			}
		end
		if not ownsLook() then
			-- The gold is given to donors: a press shows the donations.
			if Parts.IsGold(current, state.Look()) then
				return { Kind = "Pink", Picture = EIcons.DonateBill, Word = "DONATE" }
			end
			return { Kind = "Off", Picture = EIcons.Lock, Word = "LOCKED" }
		end
		if isEquipped() then return { Kind = "Go", Picture = EIcons.Check, Word = "EQUIPPED" } end
		return { Kind = "Violet", Word = "EQUIP" }
	end)
	-- In whole px, so it is written only while it shakes.
	local lockedJolt = derive(function(): number
		local at = state.LockedAt()
		return math.round(Timing.LOCKED_JOLT * Motion.Shake(Progress(state.Now(), at, Timing.LOCKED_JOLT_SECONDS), at))
	end)
	local tickPop, strikeTick = Hand.Kick(0.26, 0.58)
	vide.effect(function()
		state.EquippedAt()
		vide.untrack(function()
			if math.abs(UiClock.Now() - state.EquippedAt()) < 0.1 then strikeTick(Timing.TICK_POP) end
		end)
	end)

	-- 1 with COLORS between TRY and SHOW, 0 with the two alone: they slide and narrow to make its room.
	local thirds = Hand.Spring(function()
		return if state.CanPaint() then 1 else 0
	end, Timing.THIRDS)
	local function smallAt(at: Vector2?, third: number): () -> UDim2
		return function(): UDim2
			local x = Layout.TRY.X + (third - 1) * Layout.THIRD_STEP + Layout.THIRD_SIZE.X / 2
			if at then x = Motion.Lerp(at.X + Layout.SMALL_SIZE.X / 2, x, thirds()) end
			return UDim2.fromOffset(math.round(x), Layout.TRY.Y + Layout.SMALL_SIZE.Y / 2)
		end
	end
	local function smallSize(): UDim2
		local width = Motion.Lerp(Layout.SMALL_SIZE.X, Layout.THIRD_SIZE.X, thirds())
		return UDim2.fromOffset(2 * math.round(width / 2), Layout.SMALL_SIZE.Y)
	end

	-- `third`: its place of the three (1 to 3) while the gun can be painted; `at` its place otherwise.
	local function small(word: string, at: Vector2, third: number, grow: UIScale?, activate: (() -> ())?): TextButton
		local hand = Hand.React("Operate")
		return Components.Button({
			Name = word,
			grow,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = smallAt(at, third),
			Size = smallSize,
			BackgroundTransparency = 1,
			ZIndex = 5,
			Activated = function()
				hand.Commit()
				if activate then activate() end
			end,
			hand.Events,
			Components.DarkPlate({
				Stroke = DetailParts.SMALL_EDGE,
				Brackets = hand.Rise,
				HasRimLight = false,
			}, {
				Name = "Face",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				create("UIScale")({ Scale = hand.Scale }),
				Hand.WashLayer(hand, 3, 2),
				Lettered.Tracked({
					Text = word,
					Size = DetailParts.Look.SMALL_TEXT,
					Tracking = DetailParts.Look.SLAB_TRACKING,
					Color = Palette.Lavender,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 4,
				}),
			}),
		}) :: TextButton
	end

	-- SHOW, or HIDE on the gun worn (every details panel's: DetailParts.Show). Only the gun the answer was for rolls:
	-- picking another gun just reads its word.
	local function showButton(at: Vector2, third: number, grow: UIScale): TextButton
		return DetailParts.Show({
			Size = Layout.SMALL_SIZE,
			IsWorn = function(): boolean
				return state.Shown() == gun().Id
			end,
			IsAnswered = function(): boolean
				return state.ShownFor() == state.Selected()
			end,
			AnsweredAt = state.ShownAt,
			Now = state.Now,
			IsLive = function(): boolean
				return level() ~= nil and state.Pending() == nil
			end,
			OnPress = actions.Show,
		}, {
			grow,
			Position = smallAt(at, third),
			Size = smallSize,
		})
	end

	-- COLORS, reading DONE while they are up.
	local function colorsButton(grow: UIScale): TextButton
		return DetailParts.Show({
			Name = "Colors",
			Words = { Off = "COLORS", On = "DONE" },
			Size = Layout.SMALL_SIZE,
			IsWorn = state.IsPainting,
			IsAnswered = function(): boolean
				return true
			end,
			AnsweredAt = state.PaintingAt,
			Now = state.Now,
			OnPress = actions.Paint,
		}, {
			grow,
			Position = smallAt(nil, 2),
			Size = smallSize,
			Visible = function()
				return thirds() > 0.02
			end,
		})
	end

	-- A button growing onto its size on its row of the wave (`column` across a row of two).
	local function grown(order: number, column: number?, share: (() -> number)?): UIScale
		local at = ScreenMotion.Deal(Timing.PANEL_DELAY, order, column)
		return create("UIScale")({
			Scale = function()
				local arrived = ScreenMotion.Piece(state.IsOpen(), elapsed(), at)
				return if share then arrived * math.max(share(), 0) else arrived
			end,
		})
	end

	local hasSpecial = derive(function(): boolean
		return SPECIALS[gun().Id] ~= nil
	end)
	-- What each gun does in the player's hands, by what they wear: worked out again as the screen opens, since nothing
	-- worn changes while it is up (one screen at a time).
	local wornSpecials = derive(function(): { [number]: string }
		state.IsOpen()
		return Specials.Worn()
	end)
	-- 0 to 1 as what the gun does opens over the stars and stats.
	local helpOpened = Hand.Spring(function()
		return if state.IsHelpOpen() then 1 else 0
	end, Timing.HELP)
	-- The ? arrives with the name as the screen opens. On a pick it stays where it is from one gun that has one to
	-- another, and grows in or shrinks away when only one of the two does.
	local helpOpening = rowMotion(Timing.ROWS.NAME, false)
	local helpPresence = Presence.Of(hasSpecial, state.Now, actions.Stir)
	local helpArrived = derive(function(): number
		return math.min(helpOpening(), helpPresence())
	end)

	local accent = function(): Color3
		return rarity().Accent
	end
	local traitTags = table.create(#TRAITS)

	for order in TRAITS do
		traitTags[order] = trait(order, gun, accent)
	end

	-- COLORS' rows, raised with the panel's top.
	local isPaintDrawn = derive(function(): boolean
		return state.IsPainting() or state.Now() - state.PaintingAt() < Timing.SWAP_OUT
	end)
	local paintRows = create("Frame")({
		Name = "PaintRows",
		Position = function()
			return UDim2.fromOffset(0, -lift())
		end,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		paint.Build(PAINT_PLACES, isPaintDrawn, function(order: number, content: { any }): any
			return paintRow(`Paint{order}`, Timing.ROWS.STARS + order - 1, content)
		end),
	})

	local margin = Layout.MARGIN
	local size = function(): UDim2
		return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
	end

	-- The panel and what is written on it fade as one picture in a group with room for its shadow. The buttons are not
	-- in it: they move under the hand, and a group redraws its whole canvas for every frame of that. They grow in on
	-- their own instead, and go through a group only while the screen shuts.
	return create("Frame")({
		Name = "Info",
		AnchorPoint = Vector2.new(1, 0),
		Position = function()
			return UDim2.new(
				1,
				-Layout.PANEL_RIGHT + pageSpread.Spread(),
				0,
				Layout.PANEL_Y - lift() + math.round(drop())
			)
		end,
		Size = size,
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("CanvasGroup")({
			Name = "Chrome",
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
			BackgroundTransparency = 1,
			GroupTransparency = faded,
			Components.Panel({ Brackets = true, Tall = true }, {
				Name = "Panel",
				Position = UDim2.fromOffset(margin, margin),
				Size = size,
				Components.Sheen(panelLanded, 3, Layout.SIZE.X / Layout.SIZE.Y),
				titleRow("TagsRow", Timing.ROWS.TAGS, true, function()
					return {
						create("Frame")({
							Name = "Tags",
							Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
							Size = UDim2.fromOffset(Layout.NAME_SIZE.X, Layout.TAG_HEIGHT),
							BackgroundTransparency = 1,
							ZIndex = 4,
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, Layout.TAG_GAP),
							}),
							Components.Tag({
								Accent = function()
									return rarity().Accent
								end,
								Text = function()
									return rarity().Text
								end,
								IsInk = function()
									return rarity().IsInk
								end,
								Height = Layout.TAG_HEIGHT,
								TextSize = Layout.TAG_TEXT,
								Pad = Layout.TAG_PAD,
							}, { Name = "Rarity", LayoutOrder = 1 }),
						}),
					}
				end),
				statsRow("TraitsRow", Timing.ROWS.TRAITS, true, {
					create("Frame")({
						Name = "Traits",
						-- In the middle of the band between the big slab's bottom and TRY / SHOW, which drops away from it
						-- as the panel is raised: two rows stay clear of either's brackets under a press.
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							local top = Layout.ACTION.Y + Layout.SLAB_SIZE.Y
							return UDim2.fromOffset(Layout.TAG.X, math.round((top + Layout.TRY.Y + lift()) / 2))
						end,
						Size = UDim2.fromOffset(Layout.NAME_SIZE.X, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						ZIndex = 4,
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							Wraps = true,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, Layout.TRAIT_GAP),
						}),
						traitTags,
					}),
				}),
				titleRow("NameRow", Timing.ROWS.NAME, true, function()
					return {
						-- Lettered in its rarity's colour, fitted beside the ? a special gun has.
						Lettered.Words({
							Name = "Name",
							AnchorPoint = Vector2.new(0, 0.5),
							Position = UDim2.fromOffset(Layout.NAME.X, Layout.NAME.Y + Layout.NAME_SIZE.Y / 2),
							Text = function()
								return string.upper(gun().Name)
							end,
							Size = Layout.NAME_SIZE.Y,
							Color = accent,
							MaxWidth = Layout.NAME_SIZE.X - Layout.HELP_SIZE - Layout.HELP_GAP,
							TextXAlignment = Enum.TextXAlignment.Left,
							ZIndex = 4,
						}),
					}
				end),
				statsRow("StarsRow", Timing.ROWS.STARS, true, { stars }),
				statsRow("Stat1", Timing.ROWS.STATS, true, {
					statRow(state, actions, 1, {
						Caption = "DMG / SEC",
						Icon = EIcons.Chart,
						Accent = Palette.Violet,
						Value = function()
							return LoadoutCore.DamagePerSecond(gun(), landed() or 1)
						end,
						Bonus = nextBonus(LoadoutCore.DamagePerSecond),
						Level = landed,
						Gun = gun,
					}),
				}, 1),
				statsRow("Stat2", Timing.ROWS.STATS, true, {
					statRow(state, actions, 2, {
						Caption = "DAMAGE",
						Icon = EIcons.UpgradeDamage,
						Accent = Palette.Pink,
						Value = function()
							return LoadoutCore.Damage(gun(), landed() or 1)
						end,
						Bonus = nextBonus(LoadoutCore.Damage),
						Level = landed,
						Gun = gun,
					}),
				}, 2),
				statsRow("Stat3", Timing.ROWS.STATS, true, {
					statRow(state, actions, 3, {
						Caption = "FIRE RATE",
						Icon = EIcons.UpgradeFireRate,
						Accent = Palette.Gold,
						Value = function()
							return LoadoutCore.FireRate(gun())
						end,
						Gun = gun,
					}),
				}, 3),
				-- Only for a gun owned: one not got yet has nothing to raise, and its bottom slab is how it is got.
				create("Frame")({
					Name = "UpgradeSection",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					Visible = isOwned,
					titleRow("HeaderRow", Timing.ROWS.HEADER, false, function(ruled)
						return {
							Heading.Title("Panel", {
								Glyph = EIcons.Rank,
								Text = "UPGRADE",
							}, {
								Name = "Header",
								Position = UDim2.fromOffset(Layout.HEADER_ROW.X, Layout.HEADER_ROW.Y),
							}),
							Heading.Info({
								-- The level the upgrade reaches in green, the colour of what it adds above.
								RichText = true,
								Text = function()
									local current = asked()
									if not current then return Translate.T("LOCKED") end
									if current >= LoadoutCore.MAX_LEVEL then
										return Translate.F("LV {level} MAX", { level = current })
									end
									return Translate.F(
										"LV {level} <font color='#{color}'>→ {next}</font>",
										{ level = current, color = NEXT_LEVEL, next = current + 1 }
									)
								end,
							}, {
								Name = "Level",
								AutoLocalize = false,
								Position = UDim2.fromOffset(Layout.HEADER_RIGHT, Layout.HEADER_ROW.Y),
							}),
							Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = ruled }, {
								Position = UDim2.fromOffset(Layout.HEADER_RULE.X, Layout.HEADER_RULE.Y),
								ZIndex = 4,
							}),
						}
					end, "Stats"),
					statsRow("CostRow", Timing.ROWS.COST, false, {
						DetailParts.Cost({
							Width = Layout.COST_WIDTH,
							Cost = cost,
							Gems = state.Gems,
							Maxed = function(): string
								return Translate.F("LEVEL {level} OF {most}", {
									level = LoadoutCore.MAX_LEVEL,
									most = LoadoutCore.MAX_LEVEL,
								})
							end,
							Refused = refused,
							Shards = { Types = SHARD_TYPES, Costs = shards, Held = heldShards },
							Now = state.Now,
							CrownedAt = crownedAt,
						}, {
							Position = function()
								return UDim2.fromOffset(Layout.COST.X + math.round(jolt()), Layout.COST.Y)
							end,
						}),
					}),
				}),
			}),
		}),
		-- His rect, so the bottom buttons keep their place as the panel grows over them. On a turn of their own while the
		-- screen is shut.
		Kept.Later(function(): Instance
			return Components.FadeGroup("Buttons", Parts.Leaving(state, elapsed), {
				Position = function()
					return UDim2.fromOffset(-margin, lift() - margin)
				end,
				Size = UDim2.fromOffset(Layout.SIZE.X + 2 * margin, Layout.SIZE.Y + 2 * margin),
				ZIndex = 2,
			}, {
				create("Frame")({
					Name = "Buttons",
					Position = UDim2.fromOffset(margin, margin),
					Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
					BackgroundTransparency = 1,
					-- A turn each (Kept.Part): whole, they were a frame of 90 ms on a phone.
					Kept.Part(function(): any
						return statsRow("ActionRow", Timing.ROWS.ACTION, false, {
							slab(actionLook, actionHand, nil, {
								Name = "Action",
								Visible = isOwned,
								grown(Timing.ROWS.ACTION),
								-- Under the cost it pays, so it rides up with what is written on the panel.
								Position = function()
									return UDim2.fromOffset(
										Layout.ACTION.X + Layout.SLAB_SIZE.X / 2,
										Layout.ACTION.Y + Layout.SLAB_SIZE.Y / 2 - lift()
									)
								end,
								Activated = function()
									actionHand.Commit()
									actions.Upgrade()
								end,
							}),
						})
					end),
					paintRows,
					-- The ? and what it opens ride up with the name, as the button under the cost does.
					Kept.Part(function(): any
						return DetailParts.Help(actions.ToggleHelp, helpArrived, {
							Position = function()
								return UDim2.fromOffset(
									Layout.NAME.X + Layout.NAME_SIZE.X - Layout.HELP_SIZE / 2,
									Layout.HELP_Y + Layout.HELP_SIZE / 2 - lift()
								)
							end,
							Visible = function()
								return helpArrived() > 0
							end,
							-- On its way out it opens nothing: the gun on show has no words for it.
							Interactable = hasSpecial,
						})
					end),
					Kept.Part(function(): any
						return DetailParts.Explain({
							Width = Layout.NAME_SIZE.X,
							Texts = wornSpecials,
							Key = function()
								return gun().Id
							end,
							Opened = helpOpened,
						}, {
							Position = function()
								return UDim2.fromOffset(
									Layout.NAME.X + Layout.NAME_SIZE.X / 2,
									Layout.EXPLAIN_Y - lift()
								)
							end,
						})
					end),
					Kept.Part(function(): any
						return statsRow("SmallRow", Timing.ROWS.STARS, false, {
							small("TRY", Layout.TRY, 1, grown(Timing.ROWS.SMALL, 1), actions.Try),
							showButton(Layout.SHOW, 3, grown(Timing.ROWS.SMALL, 2)),
						})
					end),
					Kept.Part(function(): any
						return paintRow("PaintSmallRow", Timing.ROWS.STARS, {
							small("RANDOM", Layout.TRY, 1, nil, actions.RandomColors),
							small("RESET", Layout.SHOW, 3, nil, actions.ResetColors),
						})
					end),
					Kept.Part(function(): any
						return colorsButton(grown(Timing.ROWS.SMALL, 2, thirds))
					end),
					Kept.Part(function(): any
						return slab(equipLook, equipHand, tickPop, {
							Name = "Equip",
							grown(Timing.ROWS.EQUIP),
							Position = function()
								return UDim2.fromOffset(
									Layout.EQUIP.X + Layout.SLAB_SIZE.X / 2 + lockedJolt(),
									Layout.EQUIP.Y + Layout.SLAB_SIZE.Y / 2
								)
							end,
							Activated = function()
								equipHand.Commit()
								if state.IsSellingPass() then
									actions.BuyPass()
								elseif level() then
									actions.Equip()
								else
									actions.Get()
								end
							end,
						}, { IsOn = isGift, Since = struck })
					end),
				}),
			})
		end, state.IsOpen),
	})
end

return Info
