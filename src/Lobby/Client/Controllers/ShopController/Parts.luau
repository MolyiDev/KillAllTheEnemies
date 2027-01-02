--!nonstrict
-- What the shop's pieces share: the clock every entrance reads, his section headers, tags and "+ ITEM" chips, the Robux
-- price slab and the gift button beside it, a bundle's title as the head tags draw it, and a card's cheer when what it
-- sells becomes the player's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local formatCountdown = require(ReplicatedStorage.GlobalShared.Utils.Functions.formatCountdown)
local Types = require(script.Parent.Types)
local BogMonsterShow = require(script.Parent.Stage.Show.BogMonster)
local WitchShow = require(script.Parent.Stage.Show.Witch)
local GargoyleShow = require(script.Parent.Stage.Show.Gargoyle)
local LichShow = require(script.Parent.Stage.Show.Lich)
local MinotaurShow = require(script.Parent.Stage.Show.Minotaur)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Parts = {}

-- The open and shut are every screen's (ScreenMotion); these are the shop's own moments.
Parts.Timing = table.freeze({
	-- Every gesture of an open is over by now; past it the clock's ticks redraw none of them.
	SETTLED = 1.8,
	-- A card's cheer as its offer becomes the player's: the white over its face, its one ring, its punch.
	CHEER_FLASH = 0.32,
	CHEER_RING = 0.55,
	CHEER_PUNCH = 0.4,
	-- A refused press shakes this long.
	SHAKE = 0.4,
	-- The price's word turning into OWNED, after the flash has peaked.
	OWNED_DELAY = 0.12,
	OWNED_IN = 0.3,
})
-- Every gesture keyed off a stamp is over by then.
Parts.STAMP_SECONDS = 1.2

-- The bench's switches, one an element still being picked (the user picks off the shop story, which writes them
-- before it builds the screen); the game draws GAME_LOOKS. Art: what a card's face is painted with (Backdrop). Hero:
-- what a class bundle's page shows (Show: its scene played live, without its effects; Film: its film where it has
-- one, else its Picture). Unmade: offers not created on Roblox yet are shown (the bench, Studio and the test copies).
Parts.GAME_LOOKS = table.freeze({
	Art = "Themes",
	Hero = "Show",
	Unmade = ShopCore.SHOWS_UNMADE,
	-- The Shark Launcher's card, the popup's and the receipt's (Parts.SHARK): on the bench until the user picks.
	Shark = "Deep",
})
Parts.Looks = table.clone(Parts.GAME_LOOKS)

-- The Shark Launcher's sea, the card's accent on the Deep and Surface looks (the launcher's own teal, brighter).
Parts.SEA = Color3.fromRGB(32, 196, 220)

-- The Shark Launcher's looks (the bench's Shark), each a whole of its own: the card's accent and its backdrop's theme
-- (Backdrop's THEMES), the offer card's particles (Motes' THEMES), whether its jaws frame the card (Cards.Shark), and
-- the stage's light. Deep: under the sea, caustics and shafts of light, a shark's shadow passing. Surface: over the
-- sea, the shark diving into its waves. Jaws: inside a shark's mouth, its teeth snapping on every shot.
export type TSharkLook = {
	Accent: Color3,
	Theme: string,
	Motes: string,
	HasTeeth: boolean,
	Ambient: Color3,
	Light: Color3,
}
Parts.SHARK = table.freeze({
	Deep = table.freeze({
		Accent = Parts.SEA,
		Theme = "SharkDeep",
		Motes = "SharkDeep",
		HasTeeth = false,
		Ambient = Color3.fromRGB(170, 205, 215),
		Light = Color3.fromRGB(200, 236, 240),
	}),
	Surface = table.freeze({
		Accent = Color3.fromRGB(40, 170, 240),
		Theme = "SharkSurface",
		Motes = "SharkSurface",
		HasTeeth = false,
		Ambient = Color3.fromRGB(205, 205, 200),
		Light = Color3.fromRGB(255, 240, 210),
	}),
	Jaws = table.freeze({
		Accent = Color3.fromRGB(230, 60, 72),
		Theme = "SharkJaws",
		Motes = "SharkJaws",
		HasTeeth = true,
		Ambient = Color3.fromRGB(215, 180, 180),
		Light = Color3.fromRGB(255, 214, 200),
	}),
}) :: { [string]: TSharkLook }

-- The Shark Launcher's look on show.
function Parts.SharkLook(): TSharkLook
	return Parts.SHARK[Parts.Looks.Shark] or Parts.SHARK.Deep
end

-- Whether `offer` is drawn: one not created on Roblox yet (EGamePasses / EProducts at 0) has nothing to sell it with,
-- but the bench shows it (Looks.Unmade). Nor one switched off live, or holding something that is (ShopCore.IsOnSale).
function Parts.IsShown(offer: ShopCore.TOffer?): boolean
	if not offer or not ShopCore.IsOnSale(offer) then return false end
	return offer.GamePassId ~= 0 or offer.ProductId ~= 0 or Parts.Looks.Unmade
end

-- Whether `offer` is drawn for this player now: shown at all (IsShown), nothing random where it is restricted, and the
-- Starter Pack only until its time is over. Reads vide sources.
function Parts.IsOffered(state: Types.TShopState, offer: ShopCore.TOffer): boolean
	-- Read again once Roblox has answered: ShopCore.OffSale comes with the prices and is no source.
	if state.Prices then state.Prices() end
	if not Parts.IsShown(offer) or (offer.IsRandomItem and state.IsRestricted()) then return false end
	return offer.Name ~= ShopCore.STARTER or not state.IsStarterOver()
end

-- The pass laid across the row under VIP so the small ones, two to a row, never leave a hole: the dearest, while the
-- small ones on show are an odd number. nil while they are even. Reads vide sources.
function Parts.WidePass(state: Types.TShopState): ShopCore.TOffer?
	local small = 0
	for _, offer in ShopCore.OFFERS do
		if offer.Section == "Passes" and offer.Name ~= "Vip" and Parts.IsOffered(state, offer) then
			small += 1
		end
	end
	local widest = ShopCore.ByName[LevelRewardsCore.PASS]
	return if small % 2 == 1 and Parts.IsOffered(state, widest) then widest else nil
end

-- The offers on show now, as one word: what the screen was built for.
function Parts.OnShow(state: Types.TShopState): string
	local names = {}
	for _, offer in ShopCore.OFFERS do
		if Parts.IsOffered(state, offer) then table.insert(names, offer.Name) end
	end

	return table.concat(names, ",")
end

-- The class bundles the hero card turns through, and how long each is on show before it turns on by itself (paused while
-- the hand is on the card). A bundle not created on Roblox yet (EGamePasses at 0) has nothing to sell it with, so it is
-- left out (but on the bench, Looks.Unmade), and so is one not on sale now (IsShown): read again each time the shop opens.
Parts.HERO = {} :: { string }
function Parts.FillHero()
	table.clear(Parts.HERO)
	for _, key in
		{
			"DragonBundle",
			"LichBundle",
			"MinotaurBundle",
			"GargoyleBundle",
			"BogMonsterBundle",
			"WitchBundle",
			"SlimeBundle",
		}
	do
		if not Parts.IsShown(ShopCore.ByName[key]) then continue end
		table.insert(Parts.HERO, key)
	end
end
Parts.FillHero()
Parts.PAGE_SECONDS = 7

-- A class bundle's film on its page (Film), made offline (Assets/ui/shop/show: render.sh <bundle>, its out/video.json):
-- the video's id, and the seconds of its closing loop, which plays on from its end back to its start until the page
-- turns. A page with a film is on show until the film has come to its loop and FILM_IDLE seconds more. An empty id:
-- the page shows its Picture.
export type TFilm = { Video: string, LoopFrom: number, LoopTo: number }
Parts.FILMS = table.freeze({
	MinotaurBundle = table.freeze({ Video = "", LoopFrom = 14.8167, LoopTo = 20.5287 }),
}) :: { [string]: TFilm }
Parts.FILM_IDLE = 4

-- The class bundles with a live show (the Show look, Stage/Show): each its scene. Its closing pose starts at its
-- Loop.From on the scene's clock, which its blows' hit-stops hold about SHOW_HELD seconds behind real time.
Parts.SHOWS = table.freeze({
	MinotaurBundle = MinotaurShow,
	LichBundle = LichShow,
	GargoyleBundle = GargoyleShow,
	BogMonsterBundle = BogMonsterShow,
	WitchBundle = WitchShow,
}) :: { [string]: any }
Parts.SHOW_HELD = 1

-- The film `offer`'s page plays on the hero card, or nil.
function Parts.FilmOf(offer: string): TFilm?
	if Parts.Looks.Hero ~= "Film" then return nil end
	local film = Parts.FILMS[offer]
	return if film and film.Video ~= "" then film else nil
end

-- Seconds the hero card stays on `offer`'s page before it turns on by itself: a show or a film is let come to its
-- closing pose and play it FILM_IDLE seconds.
function Parts.PageSeconds(offer: string?): number
	if not offer then return Parts.PAGE_SECONDS end
	local scene = if Parts.Looks.Hero == "Show" then Parts.SHOWS[offer] else nil
	if scene then return scene.Loop.From + Parts.SHOW_HELD + Parts.FILM_IDLE end
	local film = Parts.FilmOf(offer)
	return if film then film.LoopFrom + Parts.FILM_IDLE else Parts.PAGE_SECONDS
end

-- The Plus card's key where an offer's Name would be (its cheer's stamp, its Backdrop theme): a gun Roblox Plus members
-- get free is no offer of the shop's.
Parts.PLUS = "PlusGun"

-- A tab's glide through the scroll to its section. The section picked stays lit through it (Screen).
Parts.GLIDE_SECONDS = 0.45

Parts.RARITIES = Theme.Rarities

-- What a thing is, said after its rarity beside its name (the convention: "T4 MYTHIC WEAPON", "MYTHIC ACCESSORY",
-- "MYTHIC CLASS"): a piece by its slot, a cosmetic by its place where the place says what it is (wings and hats stay
-- COSMETIC).
local SLOT_WORDS = table.freeze({
	Head = "HEAD GEAR",
	Torso = "ARMOR",
	Legs = "LEG GEAR",
	Accessory = "ACCESSORY",
}) :: { [string]: string }
local PLACE_WORDS = table.freeze({
	Aura = "AURA",
	Movement = "MOVEMENT",
}) :: { [string]: string }

function Parts.GunKind(gun: { Rarity: string, Tier: number }): string
	return `T{gun.Tier} {Parts.RARITIES[gun.Rarity].Text} WEAPON`
end

function Parts.PieceKind(piece: { Rarity: string, Slot: string }): string
	return `{Parts.RARITIES[piece.Rarity].Text} {SLOT_WORDS[piece.Slot]}`
end

function Parts.LookKind(look: { Rarity: string, Place: string }): string
	return `{Parts.RARITIES[look.Rarity].Text} {PLACE_WORDS[look.Place] or "COSMETIC"}`
end

function Parts.ClassKind(class: { Rarity: string }): string
	return `{Parts.RARITIES[class.Rarity].Text} CLASS`
end

-- Each section: its tab's word and glyph, its header's accent.
Parts.SECTIONS = table.freeze({
	table.freeze({ Key = "Featured", Word = "FEATURED", Glyph = EIcons.Star, Accent = Palette.Pink }),
	table.freeze({ Key = "Bundles", Word = "BUNDLES", Glyph = EIcons.GiftBox, Accent = Palette.Gold }),
	table.freeze({ Key = "Gems", Word = "GEMS", Glyph = EIcons.Gem, Accent = Palette.Violet }),
	table.freeze({ Key = "Snacks", Word = "SNACKS", Glyph = EIcons.BoxSnack, Accent = Palette.Gold }),
	table.freeze({ Key = "Passes", Word = "GAMEPASSES", Glyph = EIcons.Ticket, Accent = Palette.Green }),
} :: { { Key: ShopCore.TSection, Word: string, Glyph: string, Accent: Color3 } })

-- The sections with something in them for this player: SNACKS only while there is a box to feed and they may buy them.
-- Reads vide sources.
function Parts.SectionsOn(state: Types.TShopState): typeof(Parts.SECTIONS)
	local list = {}
	for _, section in Parts.SECTIONS do
		if section.Key == "Snacks" and not Parts.IsOffered(state, ShopCore.ByName.Snacks3) then continue end
		table.insert(list, section)
	end
	return list :: any
end

-- Each offer's accent, its picture and the Showcase look it stands in, by offer Name. A picture is the offer's own:
-- none is drawn for two offers.
Parts.LOOKS = table.freeze({
	-- Its card draws the launcher itself (Stage/Shark), its receipt the gun's model: the Picture is never drawn.
	SharkLauncher = { Accent = Parts.SEA, Picture = EIcons.Star, Art = "Rays" },
	MinotaurBundle = { Accent = Palette.Pink, Picture = EIcons.ClassMinotaur, Art = "Spotlight" },
	-- Its fire's orange.
	DragonBundle = { Accent = Color3.fromRGB(255, 112, 40), Picture = EIcons.ClassDragon, Art = "Spotlight" },
	LichBundle = { Accent = Palette.Green, Picture = EIcons.ClassLich, Art = "Spotlight" },
	GargoyleBundle = { Accent = Palette.Gold, Picture = EIcons.ClassGargoyle, Art = "Spotlight" },
	-- The bullfrog's plum.
	BogMonsterBundle = { Accent = Palette.Violet, Picture = EIcons.ClassMandrake, Art = "Spotlight" },
	-- The Healing Potion's rose.
	WitchBundle = { Accent = Palette.Pink, Picture = EIcons.ClassWitch, Art = "Spotlight" },
	-- Its slime's blue.
	SlimeBundle = { Accent = Color3.fromRGB(64, 176, 255), Picture = EIcons.ClassSlime, Art = "Spotlight" },
	StarterPack = { Accent = Palette.Green, Picture = EIcons.StarterCrate, Art = "Rays" },
	ArsenalBundle = { Accent = Palette.Violet, Picture = EIcons.ArsenalCase, Art = "Dots" },
	GemsSmall = { Accent = Palette.Steel, Picture = EIcons.GemTrio, Art = "Dots" },
	GemsMedium = { Accent = Palette.Green, Picture = EIcons.GemPouch, Art = "Dots" },
	GemsLarge = { Accent = Palette.Violet, Picture = EIcons.GemHeap, Art = "Rays" },
	GemsHuge = { Accent = Palette.Gold, Picture = EIcons.GemChest, Art = "Rays" },
	GemsMega = { Accent = Palette.Pink, Picture = EIcons.GemVault, Art = "Rays" },
	Snacks3 = { Accent = Palette.Steel, Picture = EIcons.BoxSnacks3, Art = "Dots" },
	Snacks8 = { Accent = Palette.Green, Picture = EIcons.BoxSnacks8, Art = "Dots" },
	Snacks17 = { Accent = Palette.Violet, Picture = EIcons.BoxSnacks17, Art = "Rays" },
	Snacks38 = { Accent = Palette.Gold, Picture = EIcons.BoxSnacks38, Art = "Rays" },
	Vip = { Accent = Palette.Gold, Picture = EIcons.Crown, Art = "Rays" },
	DoubleGems = { Accent = Palette.Pink, Picture = EIcons.GemDouble, Art = "Dots" },
	DoubleXp = { Accent = Palette.Violet, Picture = EIcons.XpWings, Art = "Dots" },
	DoubleShards = { Accent = Palette.Gold, Picture = EIcons.ShardDouble, Art = "Dots" },
	ExtraSpin = { Accent = Palette.Green, Picture = EIcons.SpinPlus, Art = "Orbit" },
	BoxSkip = { Accent = Palette.Pink, Picture = EIcons.Skip, Art = "Orbit" },
	Luck = { Accent = Palette.Green, Picture = EIcons.Clover, Art = "Dots" },
	PotionSlot = { Accent = Palette.Pink, Picture = EIcons.PotionRack, Art = "Orbit" },
	ExtraBrew = { Accent = Palette.Violet, Picture = EIcons.Cauldron, Art = "Orbit" },
	-- The level rewards' premium row, in the level plate's pink.
	LevelPass = { Accent = Palette.Pink, Picture = EIcons.Rank, Art = "Rays" },
	-- STYLE PASS: repainting and moving cosmetics, beside the pink premium row in violet.
	Colors = { Accent = Palette.Violet, Picture = EIcons.StyleHat, Art = "Dots" },
	OutfitSlot = { Accent = Palette.Green, Picture = EIcons.Hanger, Art = "Dots" },
	EmoteSlot = { Accent = Palette.Gold, Picture = EIcons.Emotes, Art = "Dots" },
})

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- Seconds since the screen opened or shut, held once every gesture is over, so the clock ticking for a later
-- gesture works none of the open out again.
function Parts.Elapsed(state: Types.TShopState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Parts.Timing.SETTLED)
	end)
end

-- How far from its place a piece on the panel is, as a share of its travel, decelerating in after `delay`; 0 while the
-- screen shuts, when it leaves with the panel.
function Parts.Away(state: Types.TShopState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Arrived(state.IsOpen(), elapsed(), delay)
	end)
end

-- How transparent a piece is: its fade in after `delay` (away at once, gentle onto the mark), an even fade out.
function Parts.Faded(state: Types.TShopState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
end

-- Seconds since `stamps[name]` (the latest of several names), held at STAMP_SECONDS once over (and for a name never
-- stamped), so a tick of the clock for something else works nothing out here.
function Parts.Since(
	state: Types.TShopState,
	stamps: () -> { [string]: number },
	name: string | { string }
): () -> number
	local names = if type(name) == "table" then name else { name }
	return derive(function(): number
		local stamped = stamps()
		local at = -math.huge
		for _, each in names do
			at = math.max(at, stamped[each] or -math.huge)
		end
		if at == -math.huge then return Parts.STAMP_SECONDS end
		return math.clamp(state.Now() - at, 0, Parts.STAMP_SECONDS)
	end)
end

-- Whether the player has nothing more to get from `offer`, as the server says (ShopCore.IsOwned): a pass held, every slot
-- open.
function Parts.IsOwned(state: Types.TShopState, offer: ShopCore.TOffer): boolean
	return state.Owned()[offer.Name] == true
end

-- A section's header, his FEATURED / GEMS rows: its glyph, its word, `info` on the right in gold, and his rule under.
-- It comes in as every title does (ScreenMotion.Title) from `at` (seconds into the open, nil for one already in): it
-- slides in from the left and fades, and its rule draws out.
function Parts.Header(
	state: Types.TShopState,
	elapsed: () -> number,
	enters: () -> number?,
	section,
	width: number,
	info: (() -> string)?,
	props: { [any]: any }
): Frame
	local slide = derive(function(): number
		local at = enters()
		if not at then return 0 end
		return ScreenMotion.Title(state.IsOpen(), elapsed(), at)
	end)
	-- Held while the screen shuts: the panel's fade takes it out with everything else.
	local faded = derive(function(): number
		local at = enters()
		if not at or not state.IsOpen() then return 0 end
		return 1 - ScreenMotion.Shown(true, elapsed(), at)
	end)
	local drawn = derive(function(): number
		local at = enters()
		if not at then return 1 end
		return ScreenMotion.Rule(state.IsOpen(), elapsed(), at)
	end)
	-- Its tab picked, the light runs down its rule as down a header's (TabBar).
	local sweep = TabBar.Swept({ PickedAt = state.SectionAt, OpenedAt = state.ToggledAt, Now = state.Now })
	local swept = derive(function(): number
		if state.Section() ~= section.Key then return 1 end
		return sweep()
	end)

	local shown = derive(function(): number
		return 1 - faded()
	end)

	-- Every screen's section title, gold words and rule (Heading), the title's middle on his 19 and the rule his 44
	-- down.
	return create("Frame")({
		Name = `{section.Key}Header`,
		Size = UDim2.fromOffset(width, 48),
		BackgroundTransparency = 1,
		Heading.Title("Section", {
			Text = section.Word,
			Glyph = section.Glyph,
			Slide = slide,
			Shown = shown,
		}, {
			Position = UDim2.fromOffset(0, 19),
		}),
		if info
			then Heading.Info({
				Text = info,
				Slide = slide,
				Shown = shown,
			}, {
				Position = UDim2.new(1, 0, 0, 19),
			})
			else nil,
		Heading.Rule({ Width = width, Drawn = drawn, Swept = swept }, {
			Position = UDim2.fromOffset(0, 44),
		}),
		props,
	})
end

-- A chip's room each side of its words, by its height.
local function chipPad(height: number): number
	return math.round(height * 0.47)
end

-- A word tag (Components.Tag): NEW WEAPON, LEGENDARY in `color` (lettered in ink or white); `isOutlined` is the quiet
-- one, an ink face edged and lettered in the colour (MELEE WEAPON, 3 ITEMS). Sized to its word; `height` is his 30 where
-- nil, its words 0.6 of it (his half drew a 22 px tag's word at 4 pt on a phone).
function Parts.Tag(
	text: string,
	color: Color3,
	isInk: boolean,
	isOutlined: boolean?,
	props: { [any]: any }?,
	height: number?
): Frame
	local tall = height or 30
	return Components.Tag({
		Accent = color,
		Text = text,
		IsInk = isInk,
		IsQuiet = isOutlined == true,
		Height = tall,
		TextSize = math.round(tall * 0.6),
		Pad = chipPad(tall),
	}, props)
end

-- His "+ 250,000 GEMS" chip: a quiet tag in the accent. `pop` (0 to 1 and back) punches it and whitens its words as the
-- offer is granted. `height` as a Tag's.
function Parts.Chip(text: string, color: Color3, pop: () -> number, props: { [any]: any }?, height: number?): Frame
	local tall = height or 30
	return Components.Tag({
		Accent = color,
		Text = text,
		IsQuiet = true,
		Height = tall,
		TextSize = math.round(tall / 2),
		Pad = chipPad(tall),
		Flash = pop,
	}, {
		create("UIScale")({
			Scale = function()
				return 1 + 0.12 * pop()
			end,
		}),
		props or {},
	})
end

-- How wide a Chip of `text` is drawn, in the player's language. Reads vide sources.
function Parts.ChipWidth(text: string, height: number): number
	return TextFit.Width(Translate.T(text), math.round(height / 2)) + 2 * chipPad(height)
end

-- What an offer gives as one tag of two words (Components.TagPair): "+ SANDAN GUN" strong in `color` (in ink on a bright
-- one), then what it is ("LEGENDARY") quiet, under one edge. `light` (0 to 1 and back) whitens the first word's face.
-- It is never scaled: a word under a UIScale is drawn at whole text sizes and its tag is as wide as its word, so a 10%
-- punch grew the chip in jumps of 5 to 7 px (the user, 2026-12-05: "reads as little snaps"). `height` as a Tag's.
function Parts.Pair(
	text: string,
	kind: string,
	color: Color3,
	isInk: boolean,
	light: () -> number,
	props: { [any]: any }?,
	height: number?
): Frame
	local tall = height or 30
	return Components.TagPair({
		Accent = color,
		Text = text,
		Kind = kind,
		IsInk = isInk,
		Height = tall,
		TextSize = math.round(tall / 2),
		Pad = math.round(tall * 0.42),
		Flash = light,
	}, props)
end

-- A bundle's title as a chip: the title on an ink plate, drawn as a head tag draws it (UI/TitleText, moving on `clock`
-- while `isAnimated`), then TITLE quiet in the rarity, one tag under one edge (Components.TagPair, so the halves meet
-- on a straight line). `light` whitens the title; `height` as Pair's. The title's particles stay inside the plate's
-- room (TitleText.REACH).
function Parts.TitlePair(
	entry: TitlesCore.TTitle,
	light: () -> number,
	clock: () -> number,
	isAnimated: () -> boolean,
	props: { [any]: any }?,
	height: number?
): Frame
	local tall = height or 30
	local rarity = Parts.RARITIES[entry.Rarity]
	local textSize = math.round(tall * 0.7)
	local pad = math.round(tall * 0.42)
	local width = TitleText.Width(entry, textSize)
	local plate = create("Frame")({
		Name = "Plate",
		Size = function()
			return UDim2.fromOffset(width() + 2 * pad, tall)
		end,
		BackgroundColor3 = Palette.Ink,
		BorderSizePixel = 0,
		ZIndex = 4,
		TitleText.Build({
			Title = entry,
			TextSize = textSize,
			Clock = clock,
			IsAnimated = isAnimated,
			Flash = light,
		}, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 5,
		}),
	})
	return Components.TagPair({
		Accent = rarity.Accent,
		Plate = plate,
		Kind = "TITLE",
		Height = tall,
		TextSize = math.round(tall / 2),
		Pad = pad,
	}, props)
end

-- A card's cheer, 0 to 1 as each part of it runs off the offer's granted stamp (the latest of several offers'): Flash
-- (white over the face, squared and short), Ring (one outline growing out), Punch (a lift and back with no wobble).
function Parts.Cheer(state: Types.TShopState, name: string | { string })
	local since = Parts.Since(state, state.GrantedAt, name)
	local timing = Parts.Timing
	return {
		Since = since,
		Flash = derive(function(): number
			local left = 1 - since() / timing.CHEER_FLASH
			return if left > 0 then left * left else 0
		end),
		Ring = derive(function(): number
			return math.clamp(since() / timing.CHEER_RING, 0, 1)
		end),
		Punch = derive(function(): number
			return Motion.Bump(since() / timing.CHEER_PUNCH)
		end),
		-- A refusal's shake, -1 to 1. Only a price shakes, and a price is one offer's.
		Shake = derive(function(): number
			local at = if type(name) == "string" then state.RefusedAt()[name] else nil
			if not at then return 0 end
			return Motion.Shake(math.clamp((state.Now() - at) / timing.SHAKE, 0, 1), at)
		end),
	}
end

-- The white flash and the one ring of a cheer over a frame of `corner` px: children of the card.
function Parts.CheerLayers(cheer, corner: number, zIndex: number): { Instance }
	return {
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = zIndex,
			Visible = function()
				return cheer.Flash() > 0
			end,
			BackgroundTransparency = function()
				return 1 - 0.55 * cheer.Flash()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		}),
		create("Frame")({
			Name = "CheerRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = math.round(36 * Motion.Out(cheer.Ring()))
				return UDim2.new(1, 2 * grow, 1, 2 * grow)
			end,
			BackgroundTransparency = 1,
			ZIndex = zIndex,
			Visible = function()
				local t = cheer.Ring()
				return t > 0 and t < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, corner + 4) }),
			create("UIStroke")({
				Color = Palette.White,
				Thickness = 2,
				Transparency = function()
					return cheer.Ring()
				end,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
		}),
	}
end

-- Robux and an amount, as his R$ prices: Roblox's own glyph (the one flat glyph left) beside the number.
local function robuxWord(robux: () -> number, size: number, transparency: () -> number): Frame
	return create("Frame")({
		Name = "Robux",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, math.round(size * 0.3)),
		}),
		-- Lettered in the price slab's green.
		Lettered.Picture({
			Picture = "Robux",
			Longest = math.round(size * 0.95),
			LetterSize = size,
			Color = Components.SlabColor("Go"),
			ImageTransparency = transparency,
			LayoutOrder = 1,
			ZIndex = 5,
		}),
		Lettered.Words({
			LayoutOrder = 2,
			Size = size,
			Color = Components.SlabColor("Go"),
			TextTransparency = transparency,
			IsVerbatim = true,
			Text = function()
				return Components.Commas(robux())
			end,
			ZIndex = 5,
		}),
	})
end

-- His green price slab: Robux and the amount, OWNED in grey once the offer is the player's. It grows under the hand as
-- a thing you take (the offer is), goes in while Roblox's prompt is up, shakes when the buy is refused, and the cheer turns its
-- word. `size` is his drawn rect; `textSize` the amount's.
function Parts.Price(
	state: Types.TShopState,
	actions: Types.TShopActions,
	offer: ShopCore.TOffer,
	size: Vector2,
	textSize: number,
	props: { [any]: any },
	call: (() -> number)?
): TextButton
	local isOwned = derive(function(): boolean
		return Parts.IsOwned(state, offer)
	end)
	local hand = Hand.React("Take", function(): boolean
		return not isOwned()
	end)
	local cheer = Parts.Cheer(state, offer.Name)
	local pressed = Parts.Since(state, state.PressedAt, offer.Name)
	local isWaiting = derive(function(): boolean
		return state.PressedAt()[offer.Name] ~= nil
	end)
	-- A pack of snacks is never owned: there is no room for so many more (ShopCore.IsOwned).
	local ownedWord = if offer.Section == "Snacks" then "FULL" else "OWNED"
	-- 0 showing the price, 1 showing OWNED; the turn waits for the flash to peak.
	local owned = derive(function(): number
		if not isOwned() then return 0 end
		local since = cheer.Since()
		if since >= Parts.STAMP_SECONDS then return 1 end
		return Motion.Out(Progress(since, Parts.Timing.OWNED_DELAY, Parts.Timing.OWNED_IN))
	end)

	return Components.Button({
		Name = "Price",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Activated = function()
			if isOwned() then return end
			hand.Commit()
			actions.Buy(offer.Name)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				-- In while the prompt is up, a little more the first instant it went.
				local wait = if isWaiting() then 0.04 + 0.03 * Motion.Bump(math.min(pressed() / 0.2, 1)) else 0
				return hand.Scale() * (1 - wait) * (1 + 0.1 * cheer.Punch())
			end,
		}),
		Components.Slab({
			Kind = function()
				return if owned() > 0.5 then "Off" else "Go"
			end,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light() - 0.3 * cheer.Flash()
			end,
		}, {
			Name = "Slab",
			Position = function()
				return UDim2.fromOffset(math.round(8 * cheer.Shake()), 0)
			end,
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			-- The hand's glint, and the screen's call crossing it while it waits to be bought.
			Components.Sheen(
				if call
					then Hand.Sheen(hand, function(): number
						return if isOwned() then 1 else call()
					end)
					else hand.Glint,
				3
			),
			create("Frame")({
				Name = "Word",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				robuxWord(
					function(): number
						-- What this player pays (regional pricing), the listed price until Roblox has said.
						local prices = if state.Prices then state.Prices() else nil
						return if prices and prices[offer.Name] then prices[offer.Name] else offer.Robux
					end,
					textSize,
					function()
						return owned()
					end
				),
				create("Frame")({
					Name = "Owned",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, textSize),
					BackgroundTransparency = 1,
					ZIndex = 4,
					Visible = function()
						return owned() > 0
					end,
					create("UIScale")({
						Scale = function()
							return 0.6 + 0.4 * owned()
						end,
					}),
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					}),
					Lettered.Picture({
						Picture = EIcons.Check,
						Longest = math.round(textSize * 0.9),
						LetterSize = math.round(textSize * 0.8),
						Color = Palette.Green,
						IsLetter = true,
						LayoutOrder = 1,
						ImageTransparency = function()
							return 1 - owned()
						end,
						ZIndex = 5,
					}),
					Lettered.Words({
						LayoutOrder = 2,
						Size = math.round(textSize * 0.8),
						Color = Palette.Lavender,
						TextTransparency = function()
							return 1 - owned()
						end,
						Text = ownedWord,
						ZIndex = 5,
					}),
				}),
			}),
		}),
		props,
	}) :: TextButton
end

-- Where an offer's free trial stands for TRY (TrialsCore): "Free" to take, "On" being tried, "None" for one taken and
-- over, held, never offered, or with nothing of the player's to paint yet (the server's TrialsCore.CanStart). Reads
-- vide sources.
function Parts.TrialMode(state: Types.TShopState, offer: ShopCore.TOffer): string
	if not TrialsCore.SECONDS[offer.Name] or Parts.IsOwned(state, offer) then return "None" end
	local own = state.Trials()[offer.Name]
	if own then return if own.State == 0 then "On" else "None" end
	return if state.TrialsOpen()[offer.Name] then "Free" else "None"
end

-- The refusal stamp of an offer's TRY (its own shake, apart from the price's).
function Parts.TryKey(name: string): string
	return `Try:{name}`
end

-- TRY between the gift and the price: a gold slab with the stopwatch, TRY FREE and how long it lasts under it. Being
-- tried it turns steel and counts its time down. `size` is his drawn rect.
function Parts.Try(
	state: Types.TShopState,
	actions: Types.TShopActions,
	offer: ShopCore.TOffer,
	size: Vector2,
	props: { [any]: any },
	call: (() -> number)?
): TextButton
	local mode = derive(function(): string
		return Parts.TrialMode(state, offer)
	end)
	local hand = Hand.React("Take", function(): boolean
		return mode() == "Free"
	end)
	local cheer = Parts.Cheer(state, Parts.TryKey(offer.Name))
	local isFree = function(): boolean
		return mode() == "Free"
	end
	local kind = derive(function(): string
		local current = mode()
		return if current == "Free" then "Gold" elseif current == "On" then "Steel" else "Off"
	end)
	-- Lettered in the slab's colour, as every slab's words.
	local color = function(): Color3
		return Components.SlabColor(kind())
	end
	local lower = derive(function(): string
		local trial = if mode() == "On" then state.Trials()[offer.Name] else nil
		if not trial then
			return Translate.F(
				"FOR {hours} HOURS",
				{ hours = math.round((TrialsCore.SECONDS[offer.Name] or 0) / 3600) }
			)
		end
		state.PopupClock()
		return Translate.F("{time} LEFT", { time = formatCountdown(trial.EndsAt - Workspace:GetServerTimeNow()) })
	end)
	local upper = 0.42 * size.Y
	local upperText = math.round(upper * 0.86)
	local small = math.round(0.2 * size.Y)

	return Components.Button({
		Name = "Try",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Activated = function()
			if mode() == "Free" then hand.Commit() end
			actions.Try(offer.Name)
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Slab({
			Kind = kind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Position = function()
				return UDim2.fromOffset(math.round(8 * cheer.Shake()), 0)
			end,
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(
				if call
					then Hand.Sheen(hand, function(): number
						return if isFree() then call() else 1
					end)
					else hand.Glint,
				3
			),
			create("Frame")({
				Name = "Upper",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.38),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, upper),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, math.round(upper * 0.22)),
				}),
				Lettered.Picture({
					Picture = EIcons.Stopwatch,
					Longest = math.round(upper * 0.95),
					LetterSize = upperText,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = color,
					LayoutOrder = 1,
					ZIndex = 5,
				}),
				Lettered.Words({
					LayoutOrder = 2,
					Size = upperText,
					Color = color,
					Text = function()
						return if mode() == "On" then "TRYING" else "TRY FREE"
					end,
					ZIndex = 5,
				}),
			}),
			-- Through F: a count in a sentence.
			Lettered.Words({
				Name = "Lower",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.76),
				Size = small,
				MaxWidth = size.X - 16,
				Color = color,
				IsVerbatim = true,
				Text = lower,
				ZIndex = 5,
			}),
		}),
		props,
	}) :: TextButton
end

-- The gift button beside a price (the reference's violet square): `open` opens the list of players to give the offer to.
-- It grows whole under the hand, as the price beside it does, the box riding it with only a little more of its own.
-- `isPlain`: without the corner brackets, beside a price that has none (the black market's small cards).
function Parts.Gift(open: () -> (), size: number, props: { [any]: any }, isPlain: boolean?): TextButton
	local hand = Hand.React("Take")

	return Components.Button({
		Name = "Gift",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Activated = function()
			hand.Commit()
			open()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Slab({
			Kind = "Violet",
			Brackets = if isPlain then nil else hand.Rise,
			GlowTransparency = function()
				return 0.65 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3),
			-- Lettered in the slab's colour. At 0.62 the box's corners met the slab's inner stroke (the user, 2026-11-30); the
			-- stroke is gone (the user, 2026-12-05) and the size was kept.
			Lettered.Picture({
				Picture = EIcons.GiftBox,
				Longest = math.round(size * 0.5),
				LetterSize = math.round(size * 0.5),
				Weight = Lettered.GLYPH_WEIGHT,
				Color = Components.SlabColor("Violet"),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 5,
				create("UIScale")({
					Scale = function()
						return 1 + 0.06 * hand.Rise()
					end,
				}),
			}),
		}),
		props,
	}) :: TextButton
end

return Parts
