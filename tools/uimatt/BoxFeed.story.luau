-- The cosmetic boxes' screen as it is planned since 2026-12-24 (PlanCosmeticBoxes.md): duplicates in it, two promises, the box in a room
-- of its own behind the page (Assets/effects/cosmeticbox films it; this is drawn with nothing behind it and laid over).
-- Nothing here is in the game (BoxMock). Drawn and filmed by Assets/ui/cosmetic_boxes/feed.py.
-- How many at once is the daily spins' and the Mutation Lab's own dropdown (countPicker), the skip pass one icon.
-- Since 2026-12-25 it holds the Animal Box's own 13 pieces with their pictures (Assets/ui/cosmetic_boxes/pictures.py), the five marks that
-- end in its Mythic (BoxPath) and the Mythic's own prize (BoxMythic).
-- Moment: Rest, Menu (the dropdown open), Won, Film (pressed 0.6 s in). Pass: the skip pass as it is while not owned (Shop), Off,
-- On, or Tip (under the hand); Auto is Shop, and On for the prize Skip. Prize: Mythic, Legendary, Epic, Rare or Common, new; Owned, a Rare already had;
-- Five, five at once; Ten, ten; TenMythic, ten whose best is the Mythic; Skip, ten with the skip pass; Cut, ten with SKIP pressed half way. Box: Only,
-- the one box; Animal or Toy, that one of two. Marks: Stars or Bar, the two ideas of the five.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local vide = require(ReplicatedStorage.Packages.vide)
local Stories = ReplicatedStorage:WaitForChild("UiStories")
local BoxAnimals = require(Stories.BoxAnimals)
local BoxPath = require(Stories.BoxPath)
local BoxSnacks = require(Stories.BoxSnacks)
local BoxMythic = require(Stories.BoxMythic)
local Mock = require(Stories.BoxMock)
local boxTimes = require(ReplicatedStorage:WaitForChild("BoxTimes"))
local Components = require(UI.Components)
local countPicker = require(StarterPlayer.StarterPlayerScripts.Client.Utils.countPicker)
local ExitButton = require(UI.ExitButton)
local GemFlight = require(UI.GemFlight)
local Hand = require(UI.Hand)
local Heading = require(UI.Heading)
local Lettered = require(UI.Lettered)
local Motion = require(UI.Motion)
local Reveal = require(UI.Reveal)
local Theme = require(UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)

local Rules = table.freeze({
	PRICE = 1000,
	-- The bar that ends in a Legendary: an opening fills 1 of it, one already owned FILL.
	BAR = 100,
	FILL = 2,
	WEIGHTS = {
		Animal = { Mythic = 0.1, Legendary = 1, Epic = 8.9, Rare = 28, Common = 62 },
		Toy = { Legendary = 1, Epic = 9, Rare = 28, Common = 62 },
	},
	BACK = { Legendary = 2500, Epic = 750, Rare = 250, Common = 100 },
	SKIP_ROBUX = 199,
	COUNTS = { 1, 5, 10 },
})
-- What an owned one's reveal is shorter by than a new one's.
local OWNED_SKIP = 0.85
-- The prize Cut: SKIP pressed this long after FEED IT, and again this long after the best one is out.
local CUT_AT = 3.5
-- GemFlight's: how many a prize pays back in, how long each flies and how long after the one before it.
local GEM_COUNT, GEM_FLIGHT, GEM_STAGGER = 8, 0.45, 0.03
-- boxSnack's DROP: a snack leaves the counter this long before it is in.
local SNACK_DROP = 0.44
local CUT_READ = 1.5
-- How much longer than Reveal's own hold the Mythic's three pieces stay (lengths.luau reads it here).
local SET_HOLD = 1.6
-- Where the made-up player's bar stands, and how many of the five marks are filled.
local FILLED_BEFORE = 62
local MARKED_BEFORE = 2
local TIERS = { "Mythic", "Legendary", "Epic", "Rare", "Common" }

local function item(name: string, kind: string, rarity: string, picture: string, line: string): any
	return { Name = name, Kind = kind, Rarity = rarity, Picture = EIcons[picture], Line = line }
end
local ANIMALS, PIECES = BoxAnimals.Items, BoxAnimals.Pieces
-- A second box, to show the switch between two: the first 12 of the plan's Toy Box in stand-in pictures, none owned yet.
local TOYS = {
	item("POD JETPACK", "BACK", "Legendary", "DropPod", "ITS ENGINES LIGHT AS YOU JUMP"),
	item("METEOR HAT", "HAT", "Epic", "Meteor", "IT NEVER LANDS"),
	item("WALKING BOMB", "BUDDY", "Epic", "Bomb", "RUNS AFTER YOU ON TWO LEGS"),
	item("SPACE HELMET", "HAT", "Rare", "SpaceHelmet", "A ROUND GLASS HELMET"),
	item("DISCO HAT", "HAT", "Rare", "DiscoBall", "A MIRROR BALL THAT SPINS"),
	item("ROCKET BACKPACK", "BACK", "Rare", "Rocket", "ONE BIG TOY ROCKET"),
	item("POCKET DRILL", "BUDDY", "Rare", "GemDrill", "DIGS WHEREVER YOU STOP"),
	item("MUSHROOM HAT", "HAT", "Common", "TinyMushroom", "A SPOTTED CAP"),
	item("PLANE HAT", "HAT", "Common", "PaperPlane", "STUCK IN YOUR HAIR"),
	item("CLOVER HAT", "HAT", "Common", "Clover", "FOUR LEAVES"),
	item("BIG DICE", "BACK", "Common", "Dice", "TWO SOFT DICE ON A STRING"),
	item("SQUAD CAMERA", "BACK", "Common", "Camera", "ROUND YOUR NECK"),
}
-- What each box's made-up player owns, which piece each Prize is, and many at once, the best last
-- (Assets/effects/cosmeticbox/lobby.luau throws the same rarities).
local BOXES = {
	Animal = {
		Items = ANIMALS,
		Word = "ANIMAL BOX",
		Owned = { [2] = true, [3] = true, [8] = true, [10] = true, [13] = true },
		Prizes = {
			Mythic = 1,
			Legendary = 2,
			Epic = 5,
			Rare = 7,
			Common = 12,
			Owned = 8,
			Ten = 2,
			Five = 5,
			TenMythic = 1,
			Skip = 5,
			Cut = 2,
		},
		Draws = {
			Ten = { 12, 11, 13, 10, 12, 8, 9, 7, 5, 2 },
			Five = { 12, 11, 8, 7, 5 },
			TenMythic = { 12, 11, 13, 10, 12, 8, 9, 7, 5, 1 },
			Cut = { 12, 11, 13, 10, 12, 8, 9, 7, 5, 2 },
			Skip = { 11, 12, 13, 10, 12, 11, 8, 9, 7, 5 },
		},
	},
	Toy = {
		Items = TOYS,
		Word = "TOY BOX",
		Owned = {},
		Prizes = {
			Mythic = 1,
			Legendary = 1,
			Epic = 2,
			Rare = 6,
			Common = 11,
			Owned = 5,
			Ten = 1,
			TenMythic = 1,
			Skip = 2,
			Cut = 1,
		},
		Draws = {
			Ten = { 11, 12, 10, 8, 11, 5, 4, 7, 2, 1 },
			TenMythic = { 11, 12, 10, 8, 11, 5, 4, 7, 2, 1 },
			Cut = { 11, 12, 10, 8, 11, 5, 4, 7, 2, 1 },
			Skip = { 9, 11, 12, 10, 8, 11, 5, 4, 7, 2 },
		},
	},
}

local Layout = table.freeze({
	PANEL_Y = 196,
	PANEL_HEIGHT = 744,
	-- The odds under it take a line more for a Mythic, and so does the promise in it.
	STAR_HEIGHT = 474,
	ODDS_GAP = 30,
	LEFT = 48,
	RIGHT = 1432,
	WIDTH = 440,
	-- The Mythic's card is as wide as the row; the rest stand under it, three a row.
	CARD = Vector2.new(126, 114),
	CARD_TOP = Vector2.new(404, 130),
	-- A box with no Mythic: four taller rows.
	CARD_TALL = Vector2.new(126, 144),
	CARD_GAP = 13,
	CARD_GAP_Y = 9,
	CARDS_X = 18,
	CARDS_Y = 58,
	BAND = 28,
	OPEN = Vector2.new(960, 890),
	OPEN_SIZE = Vector2.new(420, 98),
	-- How many at once at its right as SPIN's is, the skip pass at its left, both one gap off it.
	COUNT = Rect.new(1190, 844, 1404, 936),
	SKIP = Vector2.new(684, 890),
	SKIP_SIZE = 92,
	SKIP_ICON = 50,
	SKIP_TEXT = 24,
	-- SKIP while it opens: EXIT's own middle, height and width.
	SKIP_NOW = Vector2.new(960, 1005),
	SKIP_NOW_SIZE = Vector2.new(380, 84),
	SKIP_NOW_TEXT = 40,
	-- WEAR IT hangs under the best of the ten's card, or stands at the foot of the box's panel.
	WEAR_CARD = Vector2.new(184, 60),
	WEAR_PANEL = Vector2.new(300, 44),
	-- The box's mouth as its film's camera draws it (preview.sh's SCREEN line).
	MOUTH = Vector2.new(937, 420),
	PILL = Vector2.new(911, 50),
	-- More than one box: which it is between two arrows, over its head, and a dot a box.
	NAME = Vector2.new(911, 126),
	NAME_SIZE = 36,
	NAME_WIDTH = 262,
	ARROW = 56,
	ARROW_GLYPH = 26,
	ARROW_X = 174,
	DOT = 8,
	DOT_LIT = 30,
	DOT_GAP = 10,
})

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

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Menu", "Won", "Film" },
		Pass = { "Auto", "Shop", "Off", "On", "Tip" },
		Prize = { "Legendary", "Mythic", "Epic", "Rare", "Common", "Owned", "Five", "Ten", "TenMythic", "Skip", "Cut" },
		Box = { "Only", "Animal", "Toy" },
		-- How many BOX SNACKS are held (Off: the screen as it was before them), five asked for in the last two.
		Snacks = { "Off", "0", "3", "12", "3 of 5", "0 of 5" },
	},
	story = function(props)
		-- Only: the one box there is at first, with no switch. Animal, Toy: two boxes, and which is up.
		local shown = props.controls.Box()
		local box = BOXES[if shown == "Toy" then "Toy" else "Animal"]
		local ITEMS = box.Items
		local isTopped = ITEMS[1].Rarity == "Mythic"
		local weights = Rules.WEIGHTS[if shown == "Toy" then "Toy" else "Animal"]
		local FILLED = if shown == "Toy" then 0 else FILLED_BEFORE
		local moment, picked = props.controls.Moment(), props.controls.Prize()
		local prize = box.Prizes[picked]
		local isMythic = ITEMS[prize].Rarity == "Mythic"
		-- A new Legendary is one still missing, and a Mythic shown is the fifth: the marks before it say so.
		local OWNED, MARKED = table.clone(box.Owned), MARKED_BEFORE
		if moment ~= "Rest" and moment ~= "Menu" then
			if isMythic then MARKED = BoxPath.PARTS - 1 end
			if ITEMS[prize].Rarity == "Legendary" and OWNED[prize] then
				OWNED[prize] = nil
				MARKED -= 1
			end
		end
		local isOwned = OWNED[prize] == true
		local draws = box.Draws[picked]
		local isSkipped = picked == "Skip"
		local pass = props.controls.Pass()
		if pass == "Auto" then pass = if isSkipped then "On" elseif picked == "Cut" then "Off" else "Shop" end
		local snacks = props.controls.Snacks()
		local hasSnacks = snacks ~= "Off"
		-- Where the Gems fly: their own counter, wherever it stands.
		local pillAt = Layout.PILL + Vector2.new(if hasSnacks then BoxSnacks.GEMS_SHIFT else 0, 0)
		local heldSnacks = vide.source(tonumber(string.match(snacks, "^%d+")) or 0)
		local count = vide.source(if draws then #draws elseif string.sub(snacks, -4) == "of 5" then 5 else 1)
		local price = Rules.PRICE * (if draws then #draws else 1)
		local one = ITEMS[prize]
		local rarity = one.Rarity
		local back = 0
		local now = os.clock()
		local pressedAt = if moment == "Film" then now + 0.6 elseif moment == "Won" then now - 30 else math.huge
		local state = Mock.State(pressedAt)
		local isMenuOpen, menuAt =
			vide.source(moment == "Menu"), vide.source(if moment == "Menu" then now else -math.huge)
		local setMenu = function(isOpen: boolean)
			isMenuOpen(isOpen)
			menuAt(state.Now())
		end
		local t = derive(function(): number
			return if pressedAt == math.huge then -1 else state.Now() - pressedAt
		end)
		-- Which of the ten were new as they came.
		local fresh, drawn, got, fills = {}, {}, table.clone(OWNED), 0
		for index, which in draws or { prize } do
			drawn[index] = ITEMS[which].Rarity
			fresh[index] = not got[which]
			got[which] = true
			fills += if fresh[index] then 1 else Rules.FILL
		end
		local beats = if draws then boxTimes.OfMany(drawn, isSkipped) else boxTimes.Of(rarity)
		-- Fed snacks, a box each.
		local fed = math.min(tonumber(string.match(snacks, "^%d+")) or 0, if draws then #draws else 1)
		beats = boxTimes.Fed(beats, fed, isSkipped)
		if picked == "Cut" then beats = boxTimes.Cut(beats, CUT_AT) end
		for index, isNew in fresh do
			if not isNew then
				back += Rules.BACK[drawn[index]]
			end
		end
		local times = Reveal.Times(beats.OutAt, rarity)
		if isMythic then
			times.HomeAt += SET_HOLD
			times.EndAt += SET_HOLD
		end
		-- An owned one is not news: its reveal skips OWNED_SKIP of its hold, once it has been read.
		local skip = if isOwned then OWNED_SKIP else 0
		local readAt = times.ArriveAt + 0.9
		if picked == "Cut" then
			readAt = beats.OutAt + CUT_READ
			skip = times.HomeAt - readAt
		end
		times.HomeAt -= skip
		times.EndAt -= skip
		-- A new one is home on its card at EndAt; an owned one goes to pieces as it would set off, and its Gems land after.
		local doneAt = if isSkipped then beats.OutAt + 0.32 elseif isOwned then times.HomeAt + 0.05 else times.EndAt
		local backAt = doneAt + (if isOwned then 0.5 else 0.05)
		local struck = function(at: number, seconds: number): number
			return Mock.Struck(t(), at, seconds)
		end
		local isDone = derive(function(): boolean
			return t() >= doneAt
		end)
		local owned = derive(function(): { [number]: boolean }
			local has = table.clone(OWNED)
			if isDone() then return got end
			return has
		end)
		local filled = derive(function(): number
			if not isDone() then return FILLED end
			return if rarity == "Legendary" or isMythic then 0 else FILLED + fills
		end)
		-- The panels stay away while the ten lie on the table.
		local away = derive(function(): number
			if draws then return Motion.Out(Progress(t(), 0.05, 0.4)) end
			return Mock.Away(t(), 0.05, backAt, 0.4)
		end)

		-- ---- The left panels
		local star = derive(function(): any
			for index, piece in ITEMS do
				if not owned()[index] then return piece end
			end
			return ITEMS[1]
		end)
		local starColor = function(): Color3
			return Theme.Rarities[star().Rarity].Accent
		end
		local isMarked = isMythic or rarity == "Legendary"
		local left = Components.Panel({ Tall = true, Brackets = true }, {
			Name = "Left",
			Size = UDim2.new(1, 0, 0, Layout.STAR_HEIGHT),
			Heading.Title("Section", { Text = "BEST ONE LEFT" }, { Position = UDim2.fromOffset(22, 34) }),
			Mock.Picture(star, {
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
					return star().Name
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
				TextYAlignment = Enum.TextYAlignment.Top,
				Text = function()
					return star().Line
				end,
				ZIndex = 5,
			}),
			Heading.Rule({ Width = Layout.WIDTH - 60 }, { Position = UDim2.fromOffset(30, 346) }),
			BoxPath.Build({
				Width = Layout.WIDTH - 60,
				Since = t,
				Had = if isTopped then MARKED else 0,
				Before = FILLED,
				Filled = filled,
				Of = Rules.BAR,
				-- Once the panel is back and still.
				WonAt = if isMarked then backAt + 0.55 else nil,
				Prize = if isTopped then ITEMS[1] else nil,
			}, { Position = UDim2.fromOffset(30, 356) }),
		})
		local tiers = table.clone(TIERS)
		if not isTopped then table.remove(tiers, 1) end
		local odds = Mock.Odds(function()
			return weights
		end, Layout.WIDTH, { Position = UDim2.fromOffset(0, Layout.STAR_HEIGHT + Layout.ODDS_GAP) }, tiers)

		-- ---- What is in it
		local alike = {}
		for _, piece in ITEMS do
			alike[piece.Rarity] = (alike[piece.Rarity] or 0) + 1
		end
		local cards = table.create(#ITEMS)
		for index, piece in ITEMS do
			local accent = Theme.Rarities[piece.Rarity].Accent
			local has = derive(function(): boolean
				return owned()[index] == true
			end)
			local flash = function(): number
				return if index == prize and not isOwned then struck(doneAt, 0.45) else 0
			end
			local at, size = cardAt(index, isTopped)
			local isTop = isTopped and index == 1
			local middleY = (size.Y - Layout.BAND) / 2 + 2
			-- The Mythic's: the set, and the three pieces it is.
			local three = {}
			if isTop then
				for place, part in PIECES do
					three[place] = Mock.Picture(part, {
						Name = part.Name,
						AnchorPoint = CENTRE,
						Position = UDim2.fromOffset(188 + (place - 1) * 76, middleY + 2),
						Size = UDim2.fromOffset(68, 68),
						ZIndex = 4,
					})
				end
			end
			cards[index] = Components.Card({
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
				ZIndex = if index == prize then 6 else 4,
				create("UIScale")({
					Scale = function()
						return 1 + 0.26 * flash()
					end,
				}),
				Mock.Picture(piece, {
					AnchorPoint = CENTRE,
					Position = UDim2.fromOffset(if isTop then 76 else size.X / 2, middleY),
					Size = if piece.File
						then UDim2.fromOffset(
							(if isTop then 106 else 84) * piece.Wide,
							(if isTop then 106 else 84) * piece.Wide
						)
						else Components.PictureBox(84),
					ZIndex = 4,
				}),
				three,
				Lettered.Words({
					Name = "Chance",
					AnchorPoint = CENTRE,
					Position = UDim2.new(0.5, 0, 1, -Layout.BAND / 2 - 1),
					Text = Mock.Chance(weights[piece.Rarity] / alike[piece.Rarity]),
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
		local right = Components.Panel({ Tall = true, Brackets = true }, {
			Name = "Right",
			Size = UDim2.fromScale(1, 1),
			Heading.Title("Section", { Text = box.Word }, { Position = UDim2.fromOffset(22, 34) }),
			Heading.Info({
				Text = function()
					local yours = 0
					for _ in owned() :: { [number]: boolean } do
						yours += 1
					end
					return `{yours} / {#ITEMS} YOURS`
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
					return draws ~= nil or isOwned or not isDone()
				end,
				ZIndex = 5,
			}),
			if not draws and not isOwned
				then Mock.Button({
					Word = "WEAR IT",
					Kind = "Gold",
					Center = Vector2.new(Layout.WIDTH / 2, 711),
					Size = Layout.WEAR_PANEL,
					TextSize = 28,
					Grown = function(): number
						return Motion.Decelerate(Progress(t(), doneAt + 0.3, 0.3))
					end,
					Pop = function(): number
						return 0
					end,
					ZIndex = 6,
				})
				else nil,
		})
		local function side(name: string, x: number, travel: number, panels: { Frame }): Frame
			return create("Frame")({
				Name = name,
				Position = function()
					return UDim2.fromOffset(x + math.round(travel * away()), Layout.PANEL_Y)
				end,
				Size = UDim2.fromOffset(Layout.WIDTH, Layout.PANEL_HEIGHT),
				BackgroundTransparency = 1,
				ZIndex = 3,
				Components.FadeGroup(name, function(): number
					return 1 - away()
				end, { Size = UDim2.fromScale(1, 1) }, panels),
			})
		end

		-- ---- The buttons
		local grownBack = derive(function(): number
			return if t() < backAt then 0 else Motion.Decelerate(Progress(t(), backAt + 0.1, 0.3))
		end)
		local openGrown = function(): number
			return if t() < 0 then 1 else 1 - Motion.Accelerate(Progress(t(), 0.1, 0.16))
		end
		-- FEED IT and what stands beside it go with the press and come back to the very same places.
		local rowGrown = function(): number
			return if t() < backAt then openGrown() else grownBack()
		end
		local isRowOut = derive(function(): boolean
			return rowGrown() > 0.06
		end)
		local none = function(): number
			return 0
		end
		local pressPop = function(): number
			return 0.12 * struck(0, 0.2)
		end
		local home = Vector2.new(Layout.RIGHT, Layout.PANEL_Y)
			+ cardAt(prize, isTopped)
			- Vector2.new(0, Layout.BAND / 2)
		if isMythic then
			home -= Vector2.new(Layout.CARD_TOP.X / 2 - 76, 0)
		end
		local middle = Vector2.new(960, 470)

		-- Which box: its name between the shop's own arrows, and a dot for each. Not there while there is only one.
		local function arrow(step: number): TextButton
			local hand = Hand.React("Operate")
			return Components.Button({
				Name = if step < 0 then "Back" else "On",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(Layout.NAME.X + step * Layout.ARROW_X, Layout.NAME.Y),
				Size = UDim2.fromOffset(Layout.ARROW, Layout.ARROW),
				BackgroundTransparency = 1,
				ZIndex = 9,
				hand.Events,
				create("UIScale")({ Scale = hand.Scale }),
				Components.Plaque({
					Name = "Plaque",
					Size = UDim2.fromScale(1, 1),
					ZIndex = 9,
					Components.Brackets(hand.Rise, function()
						return 0.6 - 0.3 * hand.Light()
					end, 12),
					Components.Picture(EIcons.Arrow, {
						AnchorPoint = CENTRE,
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Components.PictureBox(Layout.ARROW_GLYPH),
						Rotation = if step < 0 then 180 else 0,
						ImageColor3 = Palette.White,
						ZIndex = 11,
					}),
				}),
			}) :: TextButton
		end
		local function boxes(): Frame?
			if shown == "Only" then return nil end
			local dots = {}
			for index, name in { "Animal", "Toy" } do
				local isLit = shown == name
				local offset = (index - 1.5) * ((Layout.DOT + Layout.DOT_LIT) / 2 + Layout.DOT_GAP)
				dots[index] = create("Frame")({
					Name = `Dot{index}`,
					AnchorPoint = CENTRE,
					Position = UDim2.fromOffset(Layout.NAME.X + math.round(offset), Layout.NAME.Y + 34),
					Size = UDim2.fromOffset(if isLit then Layout.DOT_LIT else Layout.DOT, Layout.DOT),
					BackgroundColor3 = Palette.White,
					BackgroundTransparency = if isLit then 0 else 0.5,
					BorderSizePixel = 0,
					ZIndex = 9,
					create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
				})
			end
			return Components.FadeGroup("Boxes", function(): number
				return 1 - away()
			end, { Size = UDim2.fromScale(1, 1), ZIndex = 9 }, {
				Lettered.Words({
					Name = "Which",
					AnchorPoint = CENTRE,
					Position = UDim2.fromOffset(Layout.NAME.X, Layout.NAME.Y),
					Text = box.Word,
					Size = Layout.NAME_SIZE,
					Color = Palette.White,
					MaxWidth = Layout.NAME_WIDTH,
					ZIndex = 9,
				}),
				dots,
				arrow(-1),
				arrow(1),
			})
		end

		-- How many at once: the daily spins' own dropdown, each count with its price in Gems (countPicker draws the Robux
		-- mark: in the game it wants a currency of its own).
		local function counts(): Frame
			local rect = Layout.COUNT
			local middleAt = Vector2.new(rect.Min.X + rect.Width / 2, rect.Min.Y + rect.Height / 2)
			local canPay = function(many: number): boolean
				return state.Gems() >= Rules.PRICE * many
			end
			local pieces = countPicker.Build({
				Rect = rect,
				Caption = "FEED",
				Options = Rules.COUNTS,
				Picked = count,
				IsOpen = isMenuOpen,
				MenuAt = menuAt,
				Now = state.Now,
				IsLive = function(): boolean
					return canPay(count())
				end,
				IsReachable = canPay,
				Price = function(many: number): any
					return Components.Commas(Rules.PRICE * many)
				end,
				SetOpen = setMenu,
				Pick = function(many: number)
					count(many)
					setMenu(false)
				end,
			})
			for _, piece in pieces[2] do
				for _, row in piece:GetDescendants() do
					if row.Name ~= "Price" then continue end
					row:FindFirstChildWhichIsA("ImageLabel"):Destroy()
					row:FindFirstChildWhichIsA("TextLabel").TextColor3 = Theme.Color.Gem
					local gem = Components.Picture(EIcons.Gem, { Size = Components.PictureBox(24), ZIndex = 5 })
					gem.LayoutOrder = 1
					gem.Parent = row
				end
			end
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

		-- The skip pass: the wave's own skip arrows on a plate as tall as the dropdown. Under them what it is now: its price
		-- while it is not owned, then ON (green, ringed) or OFF.
		local function skipPass(): TextButton
			local hand = Hand.React("Operate")
			local isTip = pass == "Tip"
			local isPassOwned = pass == "On" or pass == "Off"
			local isOn = vide.source(pass == "On")
			local function content(isLit: boolean): { Instance }
				local color = if isLit
					then Components.SlabColor("Go")
					elseif isPassOwned then Palette.Lavender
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
					if isPassOwned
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
								Text = tostring(Rules.SKIP_ROBUX),
								IsVerbatim = true,
								Size = Layout.SKIP_TEXT,
								Color = Palette.Gold,
								ZIndex = 5,
							}),
						}),
				}
			end
			return Components.Button({
				Name = "AutoSkip",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(Layout.SKIP.X, Layout.SKIP.Y),
				Size = UDim2.fromOffset(Layout.SKIP_SIZE, Layout.SKIP_SIZE),
				BackgroundTransparency = 1,
				ZIndex = 9,
				Visible = isRowOut,
				Activated = function()
					hand.Commit()
					if isPassOwned then isOn(not isOn()) end
				end,
				hand.Events,
				create("UIScale")({
					Scale = function()
						return math.max(0.01, rowGrown() * hand.Scale())
					end,
				}),
				vide.switch(isOn)({
					[true] = function()
						return Components.Slab({
							Kind = "Go",
							Brackets = true,
							BracketsClosed = function()
								return true
							end,
						}, { Name = "Plate", Size = UDim2.fromScale(1, 1), content(true) })
					end,
					[false] = function()
						return Components.DarkPlate(
							{ Brackets = hand.Rise },
							{ Name = "Plate", Size = UDim2.fromScale(1, 1), content(false) }
						)
					end,
				}),
				-- Its name, under the hand.
				Components.Tag({ Accent = Palette.Pink, Text = "AUTO SKIP", Height = 36, TextSize = 24 }, {
					Name = "Tip",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 0, -16),
					ZIndex = 9,
					Visible = function()
						return isTip or hand.Rise() > 0.05
					end,
					create("UIScale")({
						Scale = function()
							return if isTip then 1 else math.max(0.01, hand.Rise())
						end,
					}),
				}),
			}) :: TextButton
		end

		-- SKIP, in EXIT's own place from the press until everything is put away: with the pass what is left comes out at once (and a
		-- press more puts the prize away); without it the press opens the pass, whose price it carries, and the show goes on.
		-- In the game EXIT takes no press for half a second after it is back, so the last of a run of them never leaves the box.
		local function skipNow(): TextButton
			local hand = Hand.React("Take")
			local color = Components.SlabColor("Gold")
			local isPassOwned = pass == "On" or pass == "Off"
			local goneAt = if isSkipped then 0 else doneAt - 0.05
			local grown = function(): number
				if isSkipped or t() < 0 then return 0 end
				return Motion.Decelerate(Progress(t(), 0.3, 0.25))
					* (1 - Motion.Accelerate(Progress(t(), goneAt, 0.14)))
			end
			local pressed = function(): number
				if picked ~= "Cut" then return 0 end
				return 0.14 * (struck(CUT_AT, 0.22) + struck(readAt, 0.22))
			end
			return Components.Button({
				Name = "SkipNow",
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(Layout.SKIP_NOW.X, Layout.SKIP_NOW.Y),
				Size = UDim2.fromOffset(Layout.SKIP_NOW_SIZE.X, Layout.SKIP_NOW_SIZE.Y),
				BackgroundTransparency = 1,
				-- Over the reveal's dark.
				ZIndex = 90,
				Visible = function()
					return grown() > 0.06
				end,
				hand.Events,
				create("UIScale")({
					Scale = function()
						return math.max(0.01, grown() * hand.Scale() * (1 + pressed()))
					end,
				}),
				Components.Slab({ Kind = "Gold", Brackets = hand.Rise, GlowTransparency = 0.55 }, {
					Name = "Slab",
					Size = UDim2.fromScale(1, 1),
					Hand.WashLayer(hand, 3, 4),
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
							Name = "Arrows",
							LayoutOrder = 1,
							Picture = EIcons.Skip,
							Longest = 46,
							LetterSize = Layout.SKIP_NOW_TEXT,
							Color = color,
							IsLetter = true,
							ZIndex = 4,
						}),
						Lettered.Words({
							Name = "Word",
							LayoutOrder = 2,
							Text = "SKIP",
							Size = Layout.SKIP_NOW_TEXT,
							Color = color,
							ZIndex = 4,
						}),
						if isPassOwned
							then nil
							else {
								Components.Icon("Robux", {
									LayoutOrder = 3,
									Size = Components.GlyphBox(30),
									ImageColor3 = Palette.White,
									ZIndex = 4,
								}),
								Lettered.Words({
									Name = "Price",
									LayoutOrder = 4,
									Text = tostring(Rules.SKIP_ROBUX),
									IsVerbatim = true,
									Size = Layout.SKIP_NOW_TEXT,
									Color = Palette.White,
									ZIndex = 4,
								}),
							},
					}),
				}),
			}) :: TextButton
		end

		-- The ten, each dealt out of the mouth onto its place at the box's sides as it is spat, the best after its reveal.
		local CARD = Vector2.new(184, 206)
		local function slotAt(index: number): Vector2
			local way = if index % 2 == 1 then -1 else 1
			local step = (index - 1) // 2
			local column = if step < 3 then 1 else 0
			local row = if step < 3 then step else step - 3
			local x = 960 + way * (480 + 206 * column)
			return Vector2.new(x, if column == 1 then 306 + 226 * row else 419 + 226 * row)
		end
		local function cardsOut(): { Instance }
			local pieces = {}
			if not draws then return pieces end
			for index, which in draws do
				local piece = ITEMS[which]
				local isRevealed = index == #draws and not isSkipped
				local outAt = if index == #draws then beats.OutAt else beats.Spits[index]
				local landAt = if isRevealed then doneAt else outAt + 0.36
				local accent = Theme.Rarities[piece.Rarity].Accent
				local slot = slotAt(index)
				local flown = function(): number
					if isRevealed then return if t() >= doneAt then 1 else 0 end
					return Motion.Decelerate(Progress(t(), outAt, 0.36))
				end
				local tagged = function(): number
					return Motion.Decelerate(Progress(t(), doneAt + (if isSkipped then 0.012 else 0.05) * index, 0.2))
				end
				table.insert(
					pieces,
					Components.Card({
						Accent = accent,
						Tint = 0.35,
						Band = 40,
						GlowTransparency = function()
							return 0.75 - 0.7 * struck(landAt, 0.5)
						end,
					}, {
						Name = `Card{index}`,
						AnchorPoint = CENTRE,
						Position = function()
							local k = flown()
							local at = Layout.MOUTH:Lerp(slot, k)
							return UDim2.fromOffset(at.X, at.Y - 150 * math.sin(math.pi * k))
						end,
						Size = UDim2.fromOffset(CARD.X, CARD.Y),
						Visible = function()
							return flown() > 0
						end,
						ZIndex = 10 + index,
						create("UIScale")({
							Scale = function()
								return (0.15 + 0.85 * flown()) * (1 + 0.2 * struck(landAt, 0.3))
							end,
						}),
						Mock.Picture(piece, {
							AnchorPoint = CENTRE,
							Position = UDim2.new(0.5, 0, 0, 86),
							Size = if piece.File then UDim2.fromOffset(132, 132) else Components.PictureBox(136),
							ZIndex = 4,
						}),
						Lettered.Words({
							Name = "Name",
							AnchorPoint = CENTRE,
							Position = UDim2.new(0.5, 0, 1, -21),
							Text = piece.Name,
							Size = 24,
							Color = accent,
							MaxWidth = CARD.X - 16,
							ZIndex = 5,
						}),
						Components.Tag({
							Accent = if fresh[index] then Palette.Green else Theme.Color.Gem,
							Text = if fresh[index] then "NEW" else `+{Components.Commas(Rules.BACK[piece.Rarity])}`,
							IsInk = true,
							Height = 34,
							TextSize = 24,
						}, {
							Name = "Tag",
							AnchorPoint = CENTRE,
							Position = UDim2.fromScale(0.5, 0),
							ZIndex = 8,
							create("UIScale")({
								Scale = function()
									return math.max(0.01, tagged())
								end,
							}),
						}),
					})
				)
				table.insert(
					pieces,
					Mock.Burst({
						Since = t,
						At = landAt,
						Center = slot,
						Size = 190,
						Color = accent,
						Chips = 5 + 3 * (table.find(boxTimes.CLIMB, piece.Rarity) :: number),
						Rings = 0,
						Glow = 0.35,
						ZIndex = 9,
						Seed = index,
					})
				)
				if not fresh[index] then
					table.insert(
						pieces,
						GemFlight.Build({
							Now = state.Now,
							PaidAt = function()
								return pressedAt + doneAt + (if isSkipped then 0.12 else 0.3) + 0.03 * index
							end,
							From = function(): Vector2
								return slot - Vector2.new(0, 60)
							end,
							To = function()
								return pillAt
							end,
							Size = 46,
						})
					)
				end
			end
			return pieces
		end
		if draws and not isSkipped then home = slotAt(#draws) end

		-- What the Gems paid back have brought in by `at`: each one its share, on the frame it lands (in the game GemFlight's OnLanded,
		-- with its sound), never before.
		local function paidBack(at: number): number
			local sum = 0
			for index, isNew in fresh do
				if isNew then continue end
				local setsOff = if draws
					then doneAt + (if isSkipped then 0.12 else 0.3) + 0.03 * index
					else times.HomeAt + 0.08
				local landed =
					math.clamp(math.floor((at - setsOff - GEM_FLIGHT) / GEM_STAGGER + 1e-3) + 1, 0, GEM_COUNT)
				sum += Rules.BACK[drawn[index]] * landed / GEM_COUNT
			end
			return sum
		end

		return Mock.Mount(state, {
			IsBare = true,
			PillShift = if hasSnacks then BoxSnacks.GEMS_SHIFT else 0,
			Step = function()
				local at = state.Now() - pressedAt
				local gone = if at < 0 then 0 else Motion.Out(Progress(at, 0.02, 0.7))
				local held = tonumber(string.match(snacks, "^%d+")) or 0
				if held > 0 then
					-- Snacks are eaten in place of the Gems, one after another out of the counter.
					local thrown = if at >= 0 then fed else 0
					if beats.Feast then
						thrown = 0
						for _, inAt in beats.Feast.Ins do
							if at >= inAt - SNACK_DROP then
								thrown += 1
							end
						end
					end
					heldSnacks(held - thrown)
					gone = 0
				end
				state.Gems(Mock.GEMS - math.round(price * gone) + math.round(paidBack(at)))
			end,
			Jolt = if isMythic
					and moment == "Film"
					and not isSkipped
				then function(): number
					return BoxMythic.Jolt(t(), beats.OutAt)
				end
				else none,
			Content = {
				side("Left", Layout.LEFT, -80, { left, odds }),
				side("Right", Layout.RIGHT, 80, { right }),
				boxes(),
				Mock.Button({
					Word = "FEED IT",
					Kind = "Go",
					Price = if hasSnacks
						then nil
						else function(): number
							return Rules.PRICE * count()
						end,
					After = if hasSnacks
						then BoxSnacks.Price(count, function(): number
							-- As it was pressed, until it is back.
							return if t() >= 0 and t() < backAt
								then tonumber(string.match(snacks, "^%d+")) or 0
								else heldSnacks()
						end, Rules.PRICE, 40)
						else nil,
					Center = Layout.OPEN,
					Size = Layout.OPEN_SIZE,
					TextSize = 40,
					Grown = rowGrown,
					Pop = pressPop,
					ZIndex = 9,
				}),
				if hasSnacks
					then BoxSnacks.Pill(heldSnacks, function(): number
						return struck(0, 0.3)
					end)
					else nil,
				if hasSnacks then { BoxSnacks.Plus(false), BoxSnacks.Plus(true) } else nil,
				skipPass(),
				counts(),
				if draws
					then Mock.Button({
						Word = "WEAR IT",
						Kind = "Gold",
						Center = slotAt(#draws) + Vector2.new(0, CARD.Y / 2 + 10 + Layout.WEAR_CARD.Y / 2),
						Size = Layout.WEAR_CARD,
						TextSize = 28,
						Grown = grownBack,
						Pop = none,
						ZIndex = 30,
					})
					else nil,
				cardsOut(),
				Mock.Caption("MOCK-UP"),
				-- The ten stay on the table with the way out under them.
				ExitButton.Build(function(): number
					return Mock.Away(t(), 0.05, backAt, 0.4)
				end, function() end),
				skipNow(),
				if moment == "Film" and isMythic
					then BoxMythic.Build({
						Since = t,
						PressedAt = pressedAt,
						LeaveAt = beats.OutAt,
						Hold = SET_HOLD,
						Item = one,
						Pieces = PIECES,
						From = Layout.MOUTH,
						To = home,
						ToSize = if draws then 132 else 106,
					})
					else nil,
				if moment == "Film"
						and not isSkipped
						and not isMythic
					then {
						Mock.Reveal({
							Item = one,
							Since = function(): number
								local at = t()
								return if at > readAt then at + skip else at
							end,
							PressedAt = pressedAt,
							LeaveAt = beats.OutAt,
							From = Layout.MOUTH,
							FromSize = 120,
							To = if isOwned then middle else home,
							ToSize = if isOwned then 20 elseif draws then 132 else 84,
							Dark = 0.8,
							Caption = if isOwned then "ALREADY YOURS" else nil,
							Lines = if isOwned
								then { { Text = `+{Components.Commas(back)} GEMS`, Color = Theme.Color.Gem } }
								else nil,
						}),
						-- An owned one goes to pieces where it hangs, and the pieces are Gems.
						if isOwned
							then create("Frame")({
								Name = "Broken",
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
								ZIndex = 60,
								Mock.Burst({
									Since = t,
									At = times.HomeAt + 0.05,
									Center = middle,
									Size = 420,
									Color = Theme.Color.Gem,
									Chips = 22,
									Rings = 1,
									Glow = 0.6,
									ZIndex = 2,
								}),
								GemFlight.Build({
									Now = state.Now,
									PaidAt = function()
										return pressedAt + times.HomeAt + 0.08
									end,
									From = function(index: number)
										local angle = index * 2.4
										return middle + Vector2.new(math.cos(angle), math.sin(angle)) * 90
									end,
									To = function()
										return pillAt
									end,
									Size = 74,
								}),
							})
							else nil,
					}
					else nil,
			},
		})
	end,
}
