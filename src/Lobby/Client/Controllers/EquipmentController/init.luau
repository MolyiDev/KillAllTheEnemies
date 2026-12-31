-- The classes screen's EQUIPMENT and COSMETICS tabs over one stage (the player's avatar in the dressing room).
-- EQUIPMENT (UIMatt.md, Equipment) puts pieces in their slots, which count: a grid filtered by slot, WEARING beside
-- the avatar, the picked piece on the right. COSMETICS is the locker (PlanCosmetics.md section 4, Locker/): a rail of
-- body places, one panel with the place's slots, ITEMS | COLORS | ADJUST and a foot slab, EMOTES, OUTFITS, and UNDO |
-- REDO | RANDOM | RESET under the avatar. Every change in the locker is worn on the avatar at once and sent as the whole look
-- (Equipment.Dress), so UNDO and REDO are only looks sent again; a paint other than a look's own colours or an ADJUST
-- off its rest without the STYLE pass is tried on (shown, never sent) and the foot sells the pass. What may be worn is EquipmentService's to
-- decide: a look it refused goes back to what it saved. The classes screen (LobbyController) holds the page and says
-- when it is on show and on which tab (ShowFor); the page builds itself into that screen (BuildPage). Whoever has just won
-- their first piece from a boss is taught what each of the two pages is for as they open the screen (Guide), led there from
-- the lobby (GearLeadController).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local HowTo = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HowTo)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local LessonSkipController = require(script.Parent.LessonSkipController)
local ShopController = require(script.Parent.ShopController)
local Guide = require(script.Guide)
local HowToGear = require(script.HowToGear)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Bits = require(script.Locker.Bits)
local Emotes = require(script.Locker.Emotes)
local ForSale = require(script.Locker.ForSale)
local Outfits = require(script.Locker.Outfits)
local Sections = require(script.Locker.Sections)
local classAvatar = require(script.Parent.Parent.Utils.classAvatar)
local dressingRoom = require(script.Parent.Parent.Utils.dressingRoom)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Types = require(script.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local EGuide = EquipmentCore.EGuide

type TDress = EquipmentCore.TDress
type TLook = EquipmentCore.TLook
type TKind = "On" | "Off" | "Paint" | "Adjust" | "Whole"

local PIECES = DataCore.Equipment.ById
local LOOKS = EquipmentCore.LookById

local Tune = table.freeze({
	-- Where across his 1920 page the avatar stands: between the locker's rail and its panel on COSMETICS (his mock's
	-- stage middle), the page's middle elsewhere (dressingRoom eases the camera over).
	CENTER = 960,
	LOCKER_CENTER = Bits.Layout.STAGE_X,
	-- How many looks UNDO goes back through.
	HISTORY = 40,
	-- How many colours COLORS' RECENT keeps (a row of its chips after its mark).
	RECENT_COLORS = 5,
	-- RANDOM's roll: the slots flicker this long before the look lands.
	ROLL_SECONDS = 0.55,
	-- A slot for sale (an outfit's, the emote wheel's) calls this often while its section is on show; a slot bought that
	-- has not come in this long after the purchase dialog closed lets the card stop waiting.
	SLOT_CALL_EVERY = 3.5,
	SLOT_WAIT_SECONDS = 15,
	-- The wheel asked for is drawn until the server's is the same, or this long: then the server's is.
	EMOTES_WAIT_SECONDS = 2,
	-- RANDOM: the chance each slot of a place wears something, by its place's slot (the first, the second, the third).
	ODDS = table.freeze({
		Head = table.freeze({ 0.8, 0.45, 0.2 }),
		Torso = table.freeze({ 0.8 }),
		Legs = table.freeze({ 0.8 }),
		Extra = table.freeze({ 0.65, 0.35, 0.15 }),
		Aura = table.freeze({ 0.6 }),
		Movement = table.freeze({ 0.7 }),
	}),
})

local EquipmentController = {}

-- How long the classes page stays drawn under this one as it comes up: its stage takes that long to go.
EquipmentController.FADE_SECONDS = Parts.Timing.COVER
-- Set by the classes screen: shows class `classId` on CLASSES (a locked class's own look pressed in the locker).
EquipmentController.ShowClass = function(_classId: number) end
-- Shows day `day` of the daily rewards, which gives the piece or the look asked for: LobbyController's, as the classes.
EquipmentController.ShowDay = function(_day: number) end

local state: Types.TEquipmentState = {
	Now = source(UiClock.Now()),
	IsShown = source(false),
	ShownAt = source(-math.huge),
	IsByScreen = source(true),
	Mode = source("Equipment" :: Types.TMode),
	ModeAt = source(-math.huge),
	Filter = source("All" :: Types.TFilter),
	FilterAt = source(-math.huge),
	Selected = source(EquipmentCore.All[1].Id),
	SelectedAt = source(-math.huge),
	Owned = source({} :: { [number]: boolean }),
	Equipped = source({} :: { [string]: number }),
	SureIn = source({} :: { [number]: number }),
	Pending = source(nil :: Types.TRequest?),
	ChangedItem = source(0),
	ChangedSlot = source(""),
	Change = source("Equip" :: Types.TRequest),
	ChangedAt = source(-math.huge),
	RefusedAt = source(-math.huge),
	IsHelpOpen = source(false),
	HelpAt = source(-math.huge),
	GuideStage = source(EGuide.None),
	ExitAway = source(0),
	IsHowToOpen = source(false),
	HowToAt = source(-math.huge),
	HowToShownAt = source(-math.huge),
	OwnedLooks = source({} :: { [number]: boolean }),
	Unseen = source({} :: { [number]: boolean }),
	SeenNow = source({} :: { [number]: boolean }),
	Saved = source(EquipmentCore.EmptyDress()),
	SavedPaints = source({} :: { [number]: { ColorsCore.TPaint } }),
	SavedAdjusts = source({} :: { [number]: { number } }),
	Outfits = source({} :: { [number]: TDress }),
	OutfitsOpen = source({ [1] = true } :: { [number]: boolean }),
	OpenedAt = source({} :: { [number]: number }),
	IsBuyingSlot = source(false),
	SlotCallAt = source(-math.huge),
	DeleteArmedAt = source(-math.huge),
	Deleted = source({} :: { [number]: { Dress: TDress, At: number } }),
	EmoteLayout = source({} :: { number }),
	EmoteSlot = source(0),
	Emote = source(0),
	IsEmoteHeld = source(false),
	EmotePlay = source({ Emote = 0, At = -math.huge }),
	IsEmoteSlotSold = function(): boolean
		return EmotesCore.IsSelling() and EProducts.EmoteSlot ~= 0 and Switched.IsProductOn(EProducts.EmoteSlot)
	end,
	EmoteOpenedAt = source({} :: { [number]: number }),
	IsBuyingEmoteSlot = source(false),
	EmoteCallAt = source(-math.huge),
	EmoteSlotAsked = source(0),
	Dress = source(EquipmentCore.EmptyDress()),
	Changed = source(nil :: Types.TChange?),
	Section = source("Head" :: Types.TSection),
	SectionAt = source(-math.huge),
	Tab = source("Items" :: Types.TTab),
	TabAt = source(-math.huge),
	Slot = source("Head1"),
	PlaceAt = source(-math.huge),
	Picked = source(0),
	PickedAt = source(-math.huge),
	ColorSlot = source(1),
	IsBottom = source(false),
	ColorSlotAt = source(-math.huge),
	Outfit = source(1),
	OutfitAt = source(-math.huge),
	CanUndo = source(false),
	CanRedo = source(false),
	RollUntil = source(-math.huge),
	IsTurned = source(false),
	FrontAt = source(-math.huge),
	HasPass = source(false),
	UnlockedAt = source(-math.huge),
	RecentColors = source({} :: { Color3 }),
	Avatar = source(nil :: Model?),
	BodyClass = source(0),
	IsScreenUp = source(false),
	ScreenAt = source(-math.huge),
	StageCopy = source(nil :: Model?),
}

local stir = UiClock.Motion(state.Now)
-- The locker's requests waiting on the server: each Looks answer takes one off. While any is out the avatar keeps the
-- look being made; once none is, it wears what the server saved.
local looksAsked = 0
-- The looks UNDO and REDO go back and forward through (the oldest first), and the look a drag started from (a slider,
-- the picker), which goes on the history as the drag ends.
local undos: { TDress } = {}
local redos: { TDress } = {}
local dragFrom: TDress? = nil
local random = Random.new()
-- The piece and the slot the pending EQUIPMENT press was made on: the hand may pick another before the answer comes.
local pendingItem = 0
local pendingSlot = ""
-- What the server last sent, as it came (its bytes joined): an answer writes a source only when its part changed. A new
-- table for the owned looks built the locker's six grids again on every answer (118 ms, LibMP, 2026-12-08).
local heard: { [string]: string } = {}
-- The wheel asked for and not yet the server's, nil for none, and a count of the asks, so an older one's wait does
-- nothing.
local emotesAsked: { number }? = nil
local emotesAsk = 0
-- GOOBER teaching the first piece from a boss, nil while he does not, and what steps him; the classes screen's scale.
local guide: Guide.TGuide? = nil
local guideStep: RBXScriptConnection? = nil
-- The lesson was given up on (Guide's LetGo): not begun again this visit.
local hasLetGo = false
local pageScale: () -> number = source(1)

-- A kind of slot sold one at a time (Locker/ForSale): its product, its section, whether one is left to buy (never one a
-- level's reward opens).
type TSale = {
	Product: number,
	Section: Types.TSection,
	HasOne: () -> boolean,
	OpenedAt: Types.Source<{ [number]: number }>,
	IsBuying: Types.Source<boolean>,
	CallAt: Types.Source<number>,
	-- Bumped by each purchase asked for, so a timeout set for an older one does nothing.
	Ask: number,
	-- The slots the last answer had open, nil before the first: one more in a later one was bought.
	Known: { number }?,
}
local outfitSale: TSale = {
	Product = EProducts.OutfitSlot,
	Section = "Outfits",
	HasOne = function(): boolean
		return EquipmentCore.NextOutfitForSale(state.OutfitsOpen()) ~= nil
	end,
	OpenedAt = state.OpenedAt,
	IsBuying = state.IsBuyingSlot,
	CallAt = state.SlotCallAt,
	Ask = 0,
	Known = nil,
}
local emoteSale: TSale = {
	Product = EProducts.EmoteSlot,
	Section = "Emotes",
	HasOne = function(): boolean
		for slot, id in state.EmoteLayout() do
			if id == EmotesCore.CLOSED and not EmotesCore.LevelOf(slot) then return true end
		end
		return false
	end,
	OpenedAt = state.EmoteOpenedAt,
	IsBuying = state.IsBuyingEmoteSlot,
	CallAt = state.EmoteCallAt,
	Ask = 0,
	Known = nil,
}
local SALES = table.freeze({ outfitSale, emoteSale })

-- Stamps a gesture's start and keeps Now ticking for it.
local function stamp(at: Types.Source<number>)
	local now = UiClock.Now()
	at(now)
	stir(now + Parts.Timing.SETTLED)
end

-- Takes `index` out of `map` (OpenedAt, Deleted) once its gesture is over at `endsAt` (UiClock), unless another has
-- taken its place: a card with nothing under way reads no clock. Real time runs ahead of UiClock after a hitch, so a
-- wait that ends early waits again.
local function forgetAt(map: Types.Source<{ [number]: any }>, index: number, entry: any, endsAt: number)
	task.delay(math.max(endsAt - UiClock.Now(), 0), function()
		if UiClock.Now() < endsAt then
			forgetAt(map, index, entry, endsAt)
			return
		end
		local current = map()
		if current[index] ~= entry then return end
		local kept = table.clone(current)
		kept[index] = nil
		map(kept)
	end)
end

local function refuse()
	stamp(state.RefusedAt)
	uiSounds.Play("Back")
end

-- A fresh copy of the avatar for the stage, bare: the stage dresses it as the class worn (SetBody) and in what the page
-- says it wears, so a change shows on it the moment it is made.
local function takeAvatar()
	local character = LocalPlayer.Character
	local copy = if character then copyCharacter(character) else nil
	if not copy then return end
	classAvatar.Bare(copy)

	local old = state.Avatar()
	state.Avatar(copy)
	if old then old:Destroy() end
end

-- ============================== Wearing ==============================

-- Whether the player owns `look` (a piece's with the piece). Reads vide sources.
local function owns(look: TLook): boolean
	return Parts.IsOwned(state, look.Id, true)
end

-- How `look` is painted now: as the look being made wears it, else as saved, else its own colours.
local function paintsOf(look: TLook): { ColorsCore.TPaint }
	local worn = state.Dress().Paints[look.Id] or state.SavedPaints()[look.Id]
	if worn then return worn end
	return table.create(#EquipmentCore.ColorSlotsOf(look), ColorsCore.OWN)
end

-- How `look` is moved now (ADJUST's values), as paintsOf.
local function adjustOf(look: TLook): { number }
	return state.Dress().Adjusts[look.Id] or state.SavedAdjusts()[look.Id] or EquipmentCore.RestAdjust()
end

-- `dress` with what each look it draws (a brought one too: EquipmentCore.DressLooks) is painted and moved filled in
-- from the save, so a look put on comes in its own saved colours and place. A look left unfilled is sent in its own
-- colours (PackDress), which the server saves over its paint.
local function filled(dress: TDress): TDress
	for _, look in EquipmentCore.DressLooks(dress) do
		if not dress.Paints[look.Id] and #EquipmentCore.ColorSlotsOf(look) > 0 then
			dress.Paints[look.Id] = table.clone(paintsOf(look))
		end
		if not dress.Adjusts[look.Id] and EquipmentCore.CanAdjust(look) then
			dress.Adjusts[look.Id] = table.clone(adjustOf(look))
		end
	end

	return dress
end

-- Whether `dress` is a try-on: painted past the looks' own colours or moved off their rest, past what is saved, without
-- the STYLE pass or its trial. Reads vide sources.
local function isTryOnOf(dress: TDress): boolean
	if state.HasPass() then return false end
	local outfits = state.Outfits()
	return Parts.AddsPaint(dress, state.SavedPaints(), outfits)
		or Parts.AddsAdjust(dress, state.SavedAdjusts(), outfits)
end

-- Whether the look being made is a try-on (isTryOnOf). Reads vide sources.
local function isTryOn(): boolean
	return isTryOnOf(state.Dress())
end

-- Sends `dress` to be worn, unless it is a try-on (shown only).
local function send(dress: TDress)
	if isTryOnOf(dress) then return end
	local bytes = {}
	EquipmentCore.PackDress(dress, bytes)
	looksAsked += 1
	ClientNetworkEquipment.Dress.Fire(bytes)
end

local function syncHistory()
	state.CanUndo(#undos > 0)
	state.CanRedo(#redos > 0)
end

-- Shows `dress` on the avatar as change `kind` on `slot` and `lookId` (Types.TChange), a drag's step while not `isDone`.
local function show(dress: TDress, kind: TKind, slot: string, lookId: number, isDone: boolean)
	vide.batch(function()
		state.Dress(dress)
		state.Changed({ Kind = kind, Slot = slot, Look = lookId, At = UiClock.Now(), IsDone = isDone })
		syncHistory()
	end)
	stir(UiClock.Now() + Parts.Timing.SETTLED)
end

-- Wears `dress` as change `kind` (show), the look it replaces kept for UNDO. `isDone` false is a drag's step: shown,
-- not sent, the history taking the look the drag started from once it ends. A look it no longer draws forgets its
-- paint, as the server's save does (EquipmentCore.Wear): put on again, it comes in its own colours.
local function wear(dress: TDress, kind: TKind, slot: string, lookId: number, isDone: boolean?)
	local drawn: { [number]: true } = {}
	for _, look in EquipmentCore.DressLooks(dress) do
		drawn[look.Id] = true
	end
	for paintedId in dress.Paints do
		if not drawn[paintedId] then dress.Paints[paintedId] = nil end
	end

	if not dragFrom then dragFrom = state.Dress() end
	local isFinal = isDone ~= false
	if isFinal then
		table.insert(undos, dragFrom :: TDress)
		if #undos > Tune.HISTORY then table.remove(undos, 1) end
		table.clear(redos)
		dragFrom = nil
	end

	show(dress, kind, slot, lookId, isFinal)
	if isFinal then send(dress) end
end

-- The look in the picked slot of the look being made, nil for none. Reads vide sources.
local function slotLook(): TLook?
	return LOOKS[state.Dress().Slots[state.Slot()] or 0]
end

-- A slot of the place already shown keeps its grid as it stands (HEAD's three share one): only a new place deals.
local function pickSlot(slot: string)
	local isNewPlace = EquipmentCore.PlaceOf[slot] ~= EquipmentCore.PlaceOf[state.Slot()]
	vide.batch(function()
		state.Slot(slot)
		state.Picked(state.Dress().Slots[slot] or 0)
		state.ColorSlot(1)
		state.IsBottom(false)
		if isNewPlace then stamp(state.PlaceAt) end
	end)
end

local function pickSection(section: Types.TSection)
	if state.Section() == section then return end
	local spec = Sections.Of(section)
	vide.batch(function()
		state.Section(section)
		if not table.find(spec.Tabs, state.Tab()) then state.Tab("Items") end
		stamp(state.SectionAt)
		if spec.Slots[1] then pickSlot(spec.Slots[1]) end
	end)
end

-- The way to `look` the player does not own: a class's own (the class shown, where it is bought), a bundle's (its
-- card), else refused, its foot saying where it comes from.
local function getLook(look: TLook)
	local cosmetic = look.Cosmetic
	local class = if cosmetic and cosmetic.Class then Sections.ClassNamed(cosmetic.Class) else nil
	if class then
		EquipmentController.ShowClass(class.Id)
		return
	end
	local day = DailyRewardsCore.DayOf(look.Name)
	if day then
		EquipmentController.ShowDay(day)
		return
	end
	local offer = Parts.BundleOf(look)
	if offer then
		ShopController.ShowOffer(offer.Name)
		return
	end
	refuse()
end

-- A grid card pressed: worn at once in the picked slot (taken out of any other it was in), or taken off when it is the
-- one there; NONE empties the slot. A look not owned is picked only.
local function pressLook(lookId: number)
	local slot = state.Slot()
	vide.batch(function()
		state.Picked(lookId)
		stamp(state.PickedAt)
	end)
	local look = LOOKS[lookId]
	local dress = EquipmentCore.CloneDress(state.Dress())
	local was = dress.Slots[slot] or 0
	-- One switched off live may be taken off, never put on.
	if look and (not owns(look) or (Parts.IsOff(look) and was ~= lookId)) then
		refuse()
		return
	end

	if not look or was == lookId then
		if was == 0 then return end
		EquipmentCore.TakeOff(dress, slot)
		wear(dress, "Off", slot, was)
		uiSounds.Unequip()
		return
	end
	EquipmentCore.PutOn(dress, look, slot, owns)
	wear(filled(dress), "On", slot, lookId)
	uiSounds.Equip(look.Material)
end

-- `color` among RECENT's, first unless it is there already: a chip stays where it is as it is picked again.
local function remember(color: Color3)
	local recent = state.RecentColors()
	for _, kept in recent do
		if ColorsCore.SameColor(kept, color) then return end
	end
	local updated = table.clone(recent)
	table.insert(updated, 1, ColorsCore.Flat(color).Top :: Color3)
	if #updated > Tune.RECENT_COLORS then table.remove(updated) end
	state.RecentColors(updated)
end

-- RECENT's first colours, before any is picked: those the looks owned are saved in, Top then Bottom, look by look.
local function seedRecent(paints: { [number]: { ColorsCore.TPaint } }, owned: { TLook })
	if #state.RecentColors() > 0 then return end
	local seeds: { Color3 } = {}
	local function add(color: Color3?)
		if not color or #seeds >= Tune.RECENT_COLORS then return end
		for _, kept in seeds do
			if ColorsCore.SameColor(kept, color) then return end
		end
		table.insert(seeds, color)
	end
	for _, look in owned do
		for _, paint in paints[look.Id] or {} do
			add(paint.Top)
			add(paint.Bottom)
		end
	end
	if #seeds > 0 then state.RecentColors(seeds) end
end

-- The worked look with its picked colour slot's paint changed by `change`, worn as a Paint.
local function paint(change: (old: ColorsCore.TPaint) -> ColorsCore.TPaint, isDone: boolean?)
	local look = slotLook()
	if not look then return end
	local slot = state.ColorSlot()
	local paints = table.clone(paintsOf(look))
	paints[slot] = change(paints[slot] or ColorsCore.OWN)
	local dress = EquipmentCore.CloneDress(state.Dress())
	dress.Paints[look.Id] = paints
	wear(dress, "Paint", state.Slot(), look.Id, isDone)
end

-- RANDOM: a look made of what the player owns, each place's slots worn by the odds (Tune.ODDS), painted in sets that
-- go together when the pass is held.
local function randomDress(): TDress
	local dress = EquipmentCore.CloneDress(state.Dress())
	local used: { [number]: true } = {}
	for place, odds in Tune.ODDS :: { [string]: { number } } do
		local owned = {}
		for _, look in EquipmentCore.LooksByPlace[place] do
			if owns(look) then table.insert(owned, look) end
		end
		for index, slot in EquipmentCore.SlotsOf[place] do
			dress.Slots[slot] = 0
			if #owned == 0 or random:NextNumber() > odds[index] then continue end
			local look = owned[random:NextInteger(1, #owned)]
			if used[look.Id] then continue end
			used[look.Id] = true
			dress.Slots[slot] = look.Id
		end
	end

	filled(dress)
	if not state.HasPass() then return dress end
	for lookId, paints in dress.Paints do
		local painted = table.create(#paints)
		for index, swatch in ColorsCore.Harmony(#paints, random) do
			painted[index] = ColorsCore.FromSwatch(swatch)
		end
		dress.Paints[lookId] = painted
	end
	return dress
end

-- RESET: what a player of the class worn wears before dressing: each piece's own look where it follows its piece
-- (EquipmentCore.FOLLOWS) and what the class comes with, in their own colours and places.
local function defaultDress(): TDress
	local dress = EquipmentCore.EmptyDress()
	local equipped = state.Equipped()
	for slot, pieceSlot in EquipmentCore.FOLLOWS :: { [string]: string } do
		local itemId = equipped[pieceSlot]
		local look = if itemId then EquipmentCore.LookOfPiece[itemId] else nil
		if look then dress.Slots[slot] = look.Id end
	end
	local class = DataCore.Classes.ById[state.BodyClass()]
	if class then EquipmentCore.ChangeClass(dress, nil, class, owns) end
	for _, look in EquipmentCore.DressLooks(dress) do
		local count = #EquipmentCore.ColorSlotsOf(look)
		if count > 0 then dress.Paints[look.Id] = table.create(count, ColorsCore.OWN) end
		if EquipmentCore.CanAdjust(look) then dress.Adjusts[look.Id] = EquipmentCore.RestAdjust() end
	end

	return dress
end

-- Whether any look owned is saved in colours other than its own. Reads vide sources.
local function isAnyPainted(): boolean
	for _, paints in state.SavedPaints() do
		if not ColorsCore.IsAllOwn(paints) then return true end
	end

	return false
end

-- Puts the look being made back to what the server saved: a try-on dropped as the locker is left.
local function wearSaved()
	dragFrom = nil
	state.Dress(EquipmentCore.CloneDress(state.Saved()))
end

-- ============================== Slots and emotes ==============================

-- Roblox's dialog for a slot; the one for sale waits on it, and the slot opens once the server has it.
local function buySlot(sale: TSale)
	if not sale.HasOne() or sale.IsBuying() then return end
	if sale.Product == 0 or not SwitchesCore.IsProductOn(sale.Product) then
		refuse()
		return
	end
	sale.Ask += 1
	sale.IsBuying(true)
	uiSounds.Play("Open")
	MarketplaceService:PromptProductPurchase(LocalPlayer, sale.Product)
end

-- `sale`'s slots open now are `slots`: those the last answer had not were just bought, and each breaks open in turn
-- (ForSale.Open) while the page is up, its sounds on its padlock's click and its pop. The first of
-- them, nil for none.
local function openSlots(sale: TSale, slots: { number }): number?
	local was = sale.Known
	sale.Known = slots
	if not was then return nil end
	local bought = {}
	for _, index in slots do
		if not table.find(was, index) then table.insert(bought, index) end
	end
	if #bought == 0 then return nil end
	sale.IsBuying(false)
	sale.Ask += 1
	if not state.IsShown() then return nil end

	local now = UiClock.Now()
	local opened = table.clone(sale.OpenedAt())
	local open = ForSale.Open
	for turn, index in bought do
		local at = now + open.LEAD + open.STAGGER * (turn - 1)
		opened[index] = at
		forgetAt(sale.OpenedAt, index, at, at + open.SECONDS)
		task.delay(at - now + open.CLICK, function()
			uiSounds.Play("Stamp")
		end)
		task.delay(at - now + open.POP, uiSounds.Unlock, turn - 1)
	end
	sale.OpenedAt(opened)
	stir(now + open.LEAD + open.STAGGER * (#bought - 1) + open.SECONDS)

	return bought[1]
end

local function isSameWheel(one: { number }, other: { number }): boolean
	if #one ~= #other then return false end
	for slot, id in one do
		if other[slot] ~= id then return false end
	end

	return true
end

-- Draws the server's wheel (a new slot of it breaks open).
local function drawWheel(layout: { number })
	emotesAsked = nil
	if #layout == 0 then return end
	local open = {}
	for slot, id in layout do
		if id ~= EmotesCore.CLOSED then table.insert(open, slot) end
	end
	vide.batch(function()
		if not isSameWheel(state.EmoteLayout(), layout) then state.EmoteLayout(layout) end
		openSlots(emoteSale, open)
		if layout[state.EmoteSlot()] == EmotesCore.CLOSED then state.EmoteSlot(0) end
	end)
end

local function playEmote(id: number)
	state.EmotePlay({ Emote = id, At = UiClock.Now() })
end

-- Emote `id` (0: nothing) into `slot` of the wheel, drawn at once and asked for; one in another slot changes places with
-- what was here, as EmotesCore.Place does. What lands is heard as it lands (Emotes).
local function placeEmote(slot: number, id: number)
	local layout = table.clone(state.EmoteLayout())
	local was = if id ~= 0 then table.find(layout, id) else nil
	if was then layout[was] = layout[slot] end
	layout[slot] = id
	vide.batch(function()
		state.EmoteLayout(layout)
		state.EmoteSlot(0)
		state.IsEmoteHeld(false)
	end)
	stir(UiClock.Now() + Parts.Timing.SETTLED)
	if id == 0 then uiSounds.Unequip() end

	emotesAsked = layout
	emotesAsk += 1
	local asked = emotesAsk
	EmotesController.Place(slot, id)
	task.delay(Tune.EMOTES_WAIT_SECONDS, function()
		if asked ~= emotesAsk or not emotesAsked then return end
		drawWheel(EmotesController.Layout())
		refuse()
	end)
end

local function pressEmote(id: number)
	local wasHeld = state.IsEmoteHeld() and state.Emote() == id
	vide.batch(function()
		state.Emote(id)
		state.IsEmoteHeld(false)
	end)
	stir(UiClock.Now() + Parts.Timing.SETTLED)
	if not EmotesController.Owned()[id] then
		playEmote(id)
		refuse()
		return
	end

	local layout = state.EmoteLayout()
	local slot = state.EmoteSlot()
	local at = table.find(layout, id)
	if at and (slot == 0 or slot == at) then
		placeEmote(at, 0)
		return
	end
	playEmote(id)
	if slot == 0 then slot = table.find(layout, 0) or 0 end
	if slot ~= 0 then
		placeEmote(slot, id)
	elseif not wasHeld then
		state.IsEmoteHeld(true)
		uiSounds.Play("Open")
	end
end

local function pressEmoteSlot(slot: number, isDouble: boolean)
	local id = state.EmoteLayout()[slot]
	if not id then return end
	if id == EmotesCore.CLOSED then
		if EmotesCore.LevelOf(slot) then
			refuse()
			return
		end
		if emoteSale.IsBuying() then return end
		state.EmoteSlotAsked(slot)
		EmotesController.WantSlot(slot)
		buySlot(emoteSale)
		return
	end
	if state.IsEmoteHeld() then
		placeEmote(slot, state.Emote())
		return
	end
	stir(UiClock.Now() + Parts.Timing.SETTLED)
	if state.EmoteSlot() == slot then
		if isDouble and id ~= 0 then
			placeEmote(slot, 0)
		else
			state.EmoteSlot(0)
		end
		return
	end
	vide.batch(function()
		state.EmoteSlot(slot)
		if id ~= 0 then state.Emote(id) end
	end)
	if id ~= 0 then playEmote(id) end
end

-- ============================== The page ==============================

-- The class the avatar is drawn as on the stage (the one worn): LobbyController's, as the class is answered.
function EquipmentController.SetBody(classId: number)
	state.BodyClass(classId)
end

-- The stage's avatar as the class worn draws it, and that class: the avatar the CLASSES page stands on the class worn,
-- so a tab change never changes it. Nil while the screen is not drawn. Reads vide sources.
function EquipmentController.StageCopy(): (Model?, number)
	return state.StageCopy(), state.BodyClass()
end

-- What the avatar wears as saved: what the classes stage dresses another class's avatar in. Reads a vide source.
function EquipmentController.WornDress(): TDress
	return state.Saved()
end

-- Whether the player owns `look` (a piece's with the piece). Reads a vide source.
function EquipmentController.Owns(look: TLook): boolean
	return owns(look)
end

-- Whether tab `mode` has something new not shown yet (a piece won; a cosmetic or an emote): it and the button that leads
-- to it wear "!". Reads vide sources.
function EquipmentController.HasNew(mode: Types.TMode): boolean
	if mode == "Cosmetics" and next(EmotesController.New()) ~= nil then return true end
	return Parts.HasUnseen(state, function(look: TLook): boolean
		return (look.Piece ~= nil) == (mode == "Equipment")
	end)
end

-- Puts the locker on EMOTES with emote `id` under the hand, played as the page comes up (a new one's TRY IT).
function EquipmentController.ShowEmote(id: number)
	pickSection("Emotes")
	vide.batch(function()
		state.Emote(id)
		playEmote(id)
	end)
end

-- Whether the player owns the piece of equipment of data Id `pieceId`. Reads a vide source.
function EquipmentController.OwnsPiece(pieceId: number): boolean
	local look = EquipmentCore.LookById[pieceId]
	return look ~= nil and owns(look)
end

-- Fills in `dress`, in place, with the saved paint and ADJUST of each look it draws and holds none for (one a class
-- change put on). Reads vide sources.
function EquipmentController.FillSaved(dress: TDress)
	local savedPaints = state.SavedPaints()
	local savedAdjusts = state.SavedAdjusts()
	for _, look in EquipmentCore.DressLooks(dress) do
		local paints = savedPaints[look.Id]
		if paints and not dress.Paints[look.Id] then dress.Paints[look.Id] = table.clone(paints) end
		local values = savedAdjusts[look.Id]
		if values and not dress.Adjusts[look.Id] then dress.Adjusts[look.Id] = table.clone(values) end
	end
end

local function selectItem(id: number)
	if state.Selected() == id then return end
	vide.batch(function()
		state.Selected(id)
		stamp(state.SelectedAt)
	end)
end

local function setFilter(filter: Types.TFilter)
	if state.Filter() == filter then return end
	vide.batch(function()
		state.Filter(filter)
		stamp(state.FilterAt)
		local selected = PIECES[state.Selected()]
		if selected and (filter == "All" or selected.Slot == filter) then return end
		-- The piece the slot holds, or its first.
		local shown = state.Equipped()[filter] or 0
		local first = (EquipmentCore.BySlot[filter] or EquipmentCore.All)[1]
		if shown ~= 0 then
			selectItem(shown)
		elseif first then
			selectItem(first.Id)
		end
	end)
end

-- As a tab with something new comes on show: EQUIPMENT on the new piece's slot with it picked, its card in sight and its
-- EQUIP under the hand; COSMETICS on ITEMS, where the cards wear NEW (the rail's "!" says which section).
local function leadToNew()
	if state.Mode() == "Cosmetics" then
		if EquipmentController.HasNew("Cosmetics") then state.Tab("Items") end
		return
	end
	local unseen = state.Unseen()
	for _, item in EquipmentCore.All do
		if not unseen[item.Id] then continue end
		setFilter(item.Slot)
		selectItem(item.Id)
		return
	end
end

-- Shows or leaves the page. `isByScreen` is the classes screen opening or shutting; false, a tab was picked.
function EquipmentController.SetShown(isShown: boolean, isByScreen: boolean)
	if state.IsShown() == isShown then return end
	vide.batch(function()
		state.IsShown(isShown)
		state.IsByScreen(isByScreen)
		state.IsHelpOpen(false)
		if isShown then leadToNew() end
		stamp(state.ShownAt)
	end)
	-- A STYLE PASS trial started in Roblox's Shop is told by nothing else for now.
	if isShown and not state.HasPass() then ShopController.CheckTrials() end
end

-- Puts the page on EQUIPMENT or COSMETICS. While it is on show the contents deal in again and the stage stays; a
-- try-on left behind goes back to what is saved.
function EquipmentController.SetMode(mode: Types.TMode)
	if state.Mode() == mode then return end
	vide.batch(function()
		if mode ~= "Cosmetics" and isTryOn() then wearSaved() end
		state.Mode(mode)
		state.IsHelpOpen(false)
		if state.IsShown() then
			leadToNew()
			stamp(state.ModeAt)
		end
	end)
end

local function setHowTo(isOpen: boolean)
	if state.IsHowToOpen() == isOpen then return end
	vide.batch(function()
		state.IsHowToOpen(isOpen)
		state.HowToAt(UiClock.Now())
	end)
	stir(UiClock.Now() + (if isOpen then HowTo.OPEN_SECONDS else HowTo.CLOSE_SECONDS + 0.1))
	if isOpen then uiSounds.Play("Open") end
end

local function dropGuide()
	local current = guide
	guide = nil
	if guideStep then
		guideStep:Disconnect()
		guideStep = nil
	end
	if not current then return end
	LessonSkipController.Close()
	current.Destroy()
end

-- The boss's piece the lesson is on at `stage`: owned, on or not as it asks (past its look, either), the one picked first.
local function lessonPiece(stage: number): any?
	local owned, equipped = state.Owned(), state.Equipped()
	local function fits(item: any): boolean
		if not item or not item.Drop or not owned[item.Id] or Parts.IsOff(item) then return false end
		if stage == EGuide.Prize then return true end
		return (equipped[item.Slot] == item.Id) == (stage == EGuide.Look)
	end
	local picked = PIECES[state.Selected()]
	if fits(picked) then return picked end
	for _, item in EquipmentCore.All do
		if fits(item) then return item end
	end

	return nil
end

-- The locker on the slot that draws look `lookId`, else the first of its place with none, its card picked under ITEMS.
local function showLook(lookId: number)
	local slots = state.Dress().Slots
	local slot = EquipmentCore.SlotWith(slots, lookId)
	if not slot then
		local places = EquipmentCore.SlotsOf[LOOKS[lookId].Place]
		slot = places[1]
		for _, place in places do
			if (slots[place] or 0) ~= 0 then continue end
			slot = place
			break
		end
	end
	pickSection(Sections.OfSlot(slot).Key)
	pickSlot(slot)
	state.Tab("Items")
end

-- The card that takes look `lookId` off: its own while the grid's window shows it whole, else NONE, the grid's first.
local function cardOf(gui: ScreenGui, lookId: number): (string, number)
	local name = `Look{lookId}`
	for _, card in gui:GetDescendants() do
		if card.Name ~= name or not card:IsA("GuiButton") or card.AbsoluteSize.Y <= 0 then continue end
		local window = card:FindFirstAncestor("LockerCards")
		if not window or not window:IsA("GuiObject") then continue end
		local top, windowTop = card.AbsolutePosition.Y, window.AbsolutePosition.Y
		if top < windowTop or top + card.AbsoluteSize.Y > windowTop + window.AbsoluteSize.Y then continue end
		return name, lookId
	end

	return "Look0", 0
end

-- What skipping the lesson means, asked on the classes screen (with his gift given, or not yet) and in the lobby.
local SKIP_WORDS = table.freeze({
	Gift = Translate.Mark(
		"You will never see it again,\nand you miss GOOBER's gift.\nA short version stays in the ? on this screen."
	),
	Given = Translate.Mark("You will never see it again.\nA short version stays in the ? on this screen."),
	Lobby = Translate.Mark(
		"You will never see it again,\nand you miss GOOBER's gift.\nA short version stays in the ? in CHARACTER."
	),
})

local function tellGuide(told: number)
	if told ~= EquipmentCore.EGuideTold.Taught then state.GuideStage(EGuide.None) end
	ClientNetworkEquipment.Guide.Fire(told)
end

-- GOOBER comes to teach `item` over the classes screen just opened on tab `page`. `isBench`: the server is told nothing.
local function startGuide(item: any, stage: number, page: string, isBench: boolean?)
	local gui = LocalPlayer.PlayerGui:FindFirstChild("Classes")
	if not gui then return end
	local function showPiece()
		setFilter(item.Slot)
		selectItem(item.Id)
	end
	showPiece()
	local current = Guide.New({
		State = state,
		Gui = gui,
		Scale = pageScale,
		Select = GamepadController.SetFocus,
		Stir = function(seconds: number)
			stir(UiClock.Now() + seconds)
		end,
		Tell = function(told: number)
			if not isBench then tellGuide(told) end
		end,
		LetGo = function()
			hasLetGo = true
		end,
		AskSkip = function(isGiven: boolean, run: () -> ())
			LessonSkipController.Ask(EIcons.LookGooberHead, if isGiven then SKIP_WORDS.Given else SKIP_WORDS.Gift, run)
		end,
		IsAsking = LessonSkipController.IsOpen,
		PushKey = GamepadController.PushButton,
		ShowPiece = showPiece,
		ShowLook = showLook,
		CardOf = function(lookId: number): (string, number)
			return cardOf(gui, lookId)
		end,
	}, item, stage, page)
	guide = current
	guideStep = RunService.PreRender:Connect(frameLabel("EquipmentController.Guide", function()
		if not current.Step() then dropGuide() end
	end))
end

-- Starts the lesson for whoever is owed it, as the classes screen comes up or turns to tab `page`. Never over the
-- lobby's tutorial, on this screen too for the Decoy's level: each let only its own press through, so none worked
-- (whoever killed a boss with a friend before it). GearLeadController leads them back to this one after it.
local function teach(page: string)
	if guide or vide.untrack(lobbyGuide.IsOn) or not EquipmentController.IsLessonOwed() then return end
	local stage = state.GuideStage()
	startGuide(lessonPiece(stage), stage, page)
end

-- Whether the lesson waits for the player to open the classes screen (GearLeadController). Reads vide sources.
function EquipmentController.IsLessonOwed(): boolean
	local stage = state.GuideStage()
	return stage ~= EGuide.None and not hasLetGo and lessonPiece(stage) ~= nil
end

-- No lesson begins any more this visit: what it lights is nowhere, or the benchmark runs its cases.
function EquipmentController.LetGoLesson()
	hasLetGo = true
end

-- Whether the lesson starts at putting the piece on. With it on already, his gift is what is left to come for.
function EquipmentController.IsPieceOff(): boolean
	return state.GuideStage() == EGuide.Owed
end

-- Whether GOOBER is teaching: nothing on the classes screen answers but what he asks for.
function EquipmentController.IsTeaching(): boolean
	return guide ~= nil
end

-- Asks from the lobby whether to skip the lesson for good, `run` once it is.
function EquipmentController.AskSkipLesson(run: () -> ())
	LessonSkipController.Ask(EIcons.LookGooberHead, SKIP_WORDS.Lobby, function()
		tellGuide(EquipmentCore.EGuideTold.Skipped)
		run()
	end)
end

-- For the benchmark: GOOBER coming in and lighting EQUIP, over the page on EQUIPMENT. Nothing is asked of the server.
function EquipmentController.BenchGuide()
	if not state.IsShown() or guide then return end
	startGuide(EquipmentCore.ByName["Spider Legs"], EGuide.Owed, "Equipment", true)
end

EquipmentController.BenchHowTo = setHowTo

-- Whether the classes screen may turn to tab `page` now: not under HOW TO GEAR UP, nor while GOOBER asks for something else.
function EquipmentController.CanTurn(page: string): boolean
	if state.IsHowToOpen() then return false end
	return guide == nil or guide.Allows("Page", page)
end

-- The way back pressed (EXIT, the pad's B): shuts HOW TO GEAR UP, or presses SKIP TUTORIAL. Whether it was taken.
function EquipmentController.Back(): boolean
	if state.IsHowToOpen() then
		setHowTo(false)
		return true
	end
	if not guide then return false end
	guide.Leave()
	return true
end

-- How far EXIT is out of GOOBER's way, 0 to 1. Reads a vide source.
EquipmentController.ExitAway = state.ExitAway

-- The page for the classes screen's tab `page` ("Classes", or one of the page's own: TMode), shown on that tab while
-- `isUp` (the screen up), or left. `isByScreen` is the screen opening or shutting rather than a tab. On COSMETICS the
-- avatar eases over to stand between the rail and the panel.
function EquipmentController.ShowFor(page: string, isUp: boolean, isByScreen: boolean)
	-- The avatar is taken as the screen comes up, never as a tab is picked: every tab stands the same one.
	if isByScreen and isUp ~= state.IsScreenUp() then
		if isUp then takeAvatar() end
		vide.batch(function()
			state.EmoteSlot(0)
			state.IsEmoteHeld(false)
			if not isUp and isTryOn() then wearSaved() end
			state.IsScreenUp(isUp)
			stamp(state.ScreenAt)
		end)
	end
	local isOurs = page == "Equipment" or page == "Cosmetics"
	if isOurs then EquipmentController.SetMode(page :: Types.TMode) end
	EquipmentController.SetShown(isUp and isOurs, isByScreen)
	if not isUp then
		-- Left half way, he starts again from where they were the next time they come.
		dropGuide()
		setHowTo(false)
	elseif guide then
		guide.Pressed("Page", page)
	else
		teach(page)
	end
	dressingRoom.SetCenter(if isUp and page == "Cosmetics" then Tune.LOCKER_CENTER else Tune.CENTER)
end

-- ============================== EQUIPMENT ==============================

local function setHelpOpen(isOpen: boolean)
	if state.IsHelpOpen() == isOpen then return end
	vide.batch(function()
		state.IsHelpOpen(isOpen)
		stamp(state.HelpAt)
	end)
end

local function ask(request: Types.TRequest, itemId: number, slot: string)
	state.Pending(request)
	pendingItem = itemId
	pendingSlot = slot
end

local function unequip(itemId: number, slot: string)
	ask("Unequip", itemId, slot)
	ClientNetworkEquipment.Unequip.Fire(itemId)
end

Parts.IsOfferOver = function(name: string): boolean
	return name == ShopCore.STARTER and ShopController.IsStarterOver()
end

-- The slab of a piece not owned: the day of the daily rewards that gives it is shown, the bundle that does shows its card (ShopController's offer card); else the
-- press is refused and the ? says where it comes from.
local function pressLocked(item: any)
	local day = DailyRewardsCore.DayOf(item.Name)
	if day then
		EquipmentController.ShowDay(day)
		return
	end
	local offer = Parts.BundleOf(item)
	if offer then
		ShopController.ShowOffer(offer.Name)
		return
	end
	refuse()
	setHelpOpen(true)
end

-- ============================== Actions ==============================

-- Goes back (UNDO) or forward (REDO): the look on top of `from` worn as a whole, the one worn now on top of `to`.
local function step(from: { TDress }, to: { TDress })
	local dress = table.remove(from)
	if not dress then
		refuse()
		return
	end
	table.insert(to, state.Dress())
	show(dress, "Whole", "", 0, true)
	send(dress)
end

local actions: Types.TEquipmentActions = {
	Filter = setFilter,
	Select = selectItem,
	-- Each press is checked here first only to answer at once: the server checks it again.
	Press = function()
		if state.Pending() then return end
		local item = PIECES[state.Selected()]
		if not item then return end
		if not state.Owned()[item.Id] then
			pressLocked(item)
			return
		end
		if state.Equipped()[item.Slot] == item.Id then
			unequip(item.Id, item.Slot)
		elseif Parts.IsOff(item) then
			refuse()
		else
			ask("Equip", item.Id, item.Slot)
			ClientNetworkEquipment.Equip.Fire(item.Id)
		end
	end,
	PickSlot = function(slot: string)
		local id = state.Equipped()[slot] or 0
		local filter = state.Filter()
		vide.batch(function()
			-- Its card is on the grid: a slot with nothing shows its slot's cards to pick from.
			if id == 0 or (filter ~= "All" and filter ~= slot) then setFilter(slot :: Types.TFilter) end
			if id ~= 0 then selectItem(id) end
		end)
	end,
	TakeOffSlot = function(slot: string)
		if state.Pending() then return end
		local itemId = state.Equipped()[slot]
		if itemId then unequip(itemId, slot) end
	end,
	ToggleHelp = function()
		setHelpOpen(not state.IsHelpOpen())
	end,
	SetHowTo = setHowTo,

	Section = pickSection,
	Tab = function(tab: Types.TTab)
		if state.Tab() == tab then return end
		vide.batch(function()
			state.Tab(tab)
			stamp(state.TabAt)
		end)
	end,
	PickLookSlot = function(slot: string)
		if state.Slot() ~= slot then pickSlot(slot) end
	end,
	PressLook = pressLook,
	PressFoot = function()
		if state.Section() == "Emotes" then
			pressEmote(Emotes.Focus(state))
			return
		end
		local look = LOOKS[state.Picked()]
		if look and not owns(look) then
			getLook(look)
			return
		end
		pressLook(state.Picked())
	end,
	PickColorSlot = function(slot: number)
		if state.ColorSlot() == slot then return end
		vide.batch(function()
			state.ColorSlot(slot)
			state.IsBottom(false)
			stamp(state.ColorSlotAt)
		end)
	end,
	-- A gradient fades from a top colour: the slot's own colour stands in for one it has not got, and the bottom
	-- starts as the top, so turning it on changes nothing until a stop is picked.
	SetGradient = function(isOn: boolean)
		local look = slotLook()
		if not look then return end
		local own = Parts.OwnColor(look, state.ColorSlot())
		paint(function(old)
			if not isOn then return { Top = old.Top, Bottom = nil, Middle = old.Middle, Blend = old.Blend } end
			local top = old.Top or own
			return { Top = top, Bottom = old.Bottom or top, Middle = old.Middle, Blend = old.Blend }
		end)
		state.IsBottom(isOn)
		stamp(state.ColorSlotAt)
	end,
	PickStop = function(isBottom: boolean)
		if state.IsBottom() == isBottom then return end
		state.IsBottom(isBottom)
		stamp(state.ColorSlotAt)
	end,
	-- Nil is the slot's own colour; a gradient's bottom is set only while it is a gradient. A colour let go on is
	-- RECENT's.
	SetColor = function(color: Color3?, isDone: boolean)
		if color and isDone then remember(color) end
		local isBottom = state.IsBottom()
		paint(function(old)
			if not color then return ColorsCore.OWN end
			local flat = ColorsCore.Flat(color).Top
			if isBottom and old.Bottom then
				return { Top = old.Top, Bottom = flat, Middle = old.Middle, Blend = old.Blend }
			end
			return { Top = flat, Bottom = old.Bottom, Middle = old.Middle, Blend = old.Blend }
		end, isDone)
	end,
	SetFade = function(key: "Middle" | "Blend", value: number, isDone: boolean)
		local whole = math.clamp(math.round(value), 0, 100)
		paint(function(old)
			local new = table.clone(old) :: any
			new[key] = whole
			return new
		end, isDone)
	end,
	RandomColors = function()
		local look = slotLook()
		if not look then return end
		local count = #EquipmentCore.ColorSlotsOf(look)
		local paints = table.create(count)
		for index, swatch in ColorsCore.Harmony(count, random) do
			paints[index] = ColorsCore.FromSwatch(swatch)
		end
		local dress = EquipmentCore.CloneDress(state.Dress())
		dress.Paints[look.Id] = paints
		wear(dress, "Paint", state.Slot(), look.Id)
		uiSounds.Play("ReelStart")
	end,
	ResetColors = function()
		local look = slotLook()
		if not look or ColorsCore.IsAllOwn(paintsOf(look)) then
			refuse()
			return
		end
		local dress = EquipmentCore.CloneDress(state.Dress())
		dress.Paints[look.Id] = table.create(#EquipmentCore.ColorSlotsOf(look), ColorsCore.OWN)
		wear(dress, "Paint", state.Slot(), look.Id)
	end,
	BuyPass = function()
		ShopController.ShowOffer(ColorsCore.PASS)
	end,
	ShowOffer = function(name: string)
		ShopController.ShowOffer(name)
	end,
	SetAdjust = function(index: number, value: number, isDone: boolean)
		local look = slotLook()
		if not look or not EquipmentCore.CanAdjust(look) then return end
		local values = table.clone(adjustOf(look))
		values[index] = math.clamp(math.round(value), 0, 100)
		local dress = EquipmentCore.CloneDress(state.Dress())
		dress.Adjusts[look.Id] = values
		wear(dress, "Adjust", state.Slot(), look.Id, isDone)
	end,
	ResetAdjust = function()
		local look = slotLook()
		if not look or EquipmentCore.IsAtRest(adjustOf(look)) then
			refuse()
			return
		end
		local dress = EquipmentCore.CloneDress(state.Dress())
		dress.Adjusts[look.Id] = EquipmentCore.RestAdjust()
		wear(dress, "Adjust", state.Slot(), look.Id)
	end,
	PickOutfit = function(index: number)
		if state.Outfit() == index then return end
		vide.batch(function()
			state.Outfit(index)
			state.DeleteArmedAt(-math.huge)
			stamp(state.OutfitAt)
		end)
	end,
	WearOutfit = function()
		local outfit = state.Outfits()[state.Outfit()]
		if not outfit then
			refuse()
			return
		end
		wear(filled(EquipmentCore.CloneDress(outfit)), "Whole", "", 0)
		dressingRoom.Swap()
		uiSounds.Play("ReelStart")
	end,
	SaveOutfit = function()
		if not state.OutfitsOpen()[state.Outfit()] then
			refuse()
			return
		end
		state.DeleteArmedAt(-math.huge)
		looksAsked += 1
		ClientNetworkEquipment.SaveOutfit.Fire(state.Outfit())
		uiSounds.Play("Stamp")
	end,
	-- The first press arms it for Outfits.ARM_SECONDS; the second empties the slot at once (the server's answer
	-- confirms it), its picture blowing away.
	DeleteOutfit = function()
		local index = state.Outfit()
		local outfit = state.Outfits()[index]
		if not outfit then
			refuse()
			return
		end
		local now = UiClock.Now()
		if now - state.DeleteArmedAt() >= Outfits.ARM_SECONDS then
			stamp(state.DeleteArmedAt)
			stir(now + Outfits.ARM_SECONDS)
			uiSounds.Count(0)
			return
		end

		local outfits = table.clone(state.Outfits())
		outfits[index] = nil
		local deleted = table.clone(state.Deleted())
		local gone = { Dress = outfit, At = now }
		deleted[index] = gone
		vide.batch(function()
			state.DeleteArmedAt(-math.huge)
			state.Outfits(outfits)
			state.Deleted(deleted)
		end)
		forgetAt(state.Deleted, index, gone, now + Outfits.DELETE_SECONDS)
		stir(now + Outfits.DELETE_SECONDS + Parts.Timing.SETTLED)
		-- The answer is read whatever it holds, so a refusal puts the outfit back.
		heard.Outfits = ""
		looksAsked += 1
		ClientNetworkEquipment.DeleteOutfit.Fire(index)
		uiSounds.Play("ReelStart")
	end,
	Refuse = refuse,
	BuyOutfitSlot = function()
		buySlot(outfitSale)
	end,
	PressEmote = pressEmote,
	PressEmoteSlot = pressEmoteSlot,
	PlayEmote = function()
		playEmote(Emotes.Focus(state))
	end,
	Undo = function()
		step(undos, redos)
	end,
	Redo = function()
		step(redos, undos)
	end,
	-- The slots flicker through what is owned for ROLL_SECONDS (the slot row), then the look lands in a puff.
	RandomLook = function()
		local now = UiClock.Now()
		if state.RollUntil() > now then return end
		state.RollUntil(now + Tune.ROLL_SECONDS)
		stir(now + Tune.ROLL_SECONDS + Parts.Timing.SETTLED)
		uiSounds.Play("ReelStart")
		task.delay(Tune.ROLL_SECONDS, function()
			if not state.IsShown() then return end
			wear(randomDress(), "Whole", "", 0)
			dressingRoom.Swap()
			uiSounds.Count(0)
		end)
	end,
	-- The dress sends only the looks it wears, so every other look's colours are cleared by a request of their own.
	ResetLook = function()
		wear(defaultDress(), "Whole", "", 0)
		dressingRoom.Swap()
		if not isAnyPainted() then return end
		state.SavedPaints({})
		looksAsked += 1
		ClientNetworkEquipment.ClearColors.Fire()
	end,
	FaceFront = function()
		state.FrontAt(UiClock.Now())
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- ============================== Answers ==============================

-- The answer to the pending EQUIPMENT press, as a gesture on the piece and the slot it was about.
local function answer(owned: { [number]: boolean }?, equipped: { [string]: number }?)
	local pending = state.Pending()
	state.Pending(nil)
	local slot = pendingSlot
	local wasEquipped = state.Equipped()[slot]
	if owned then state.Owned(owned) end
	if equipped then state.Equipped(equipped) end
	equipped = state.Equipped()
	if not pending then return end

	local isDone = (pending == "Equip" and equipped[slot] == pendingItem and wasEquipped ~= pendingItem)
		or (pending == "Unequip" and wasEquipped == pendingItem and equipped[slot] ~= pendingItem)
	if guide then guide.Answered(isDone) end
	if not isDone then
		refuse()
		return
	end

	state.ChangedItem(pendingItem)
	state.ChangedSlot(slot)
	state.Change(pending)
	stamp(state.ChangedAt)
	local item = PIECES[pendingItem]
	if pending == "Equip" and item then
		uiSounds.Equip(item.Material)
	else
		uiSounds.Unequip()
	end
end

-- The pass held or not. Arriving while a look is being tried on, the try-on is sent and the locks come off.
local function setPass(hasPass: boolean)
	if state.HasPass() == hasPass then return end
	local wasTryOn = isTryOn()
	vide.batch(function()
		state.HasPass(hasPass)
		if hasPass and state.IsShown() then stamp(state.UnlockedAt) end
	end)
	if not hasPass or not wasTryOn then return end
	uiSounds.Play("Stamp")
	send(state.Dress())
end

-- The looks owned in EquipmentCore.HeldLooks' order, as the server packs them (a piece's with the piece).
local function ownedLooksOf(ownedLooks: { [number]: boolean }): { TLook }
	local owned = {}
	local ownedPieces = state.Owned()
	for _, look in EquipmentCore.HeldLooks do
		local isOwned = if look.Piece then ownedPieces[look.Piece.Id] == true else ownedLooks[look.Id] == true
		if isOwned then table.insert(owned, look) end
	end

	return owned
end

-- The actions the page's pieces and keys call: while GOOBER teaches only the press he asks for goes through, and he is told
-- of it; under HOW TO GEAR UP none does.
local pressed: Types.TEquipmentActions = table.clone(actions)
for name, act in actions :: { [string]: (any, any, any) -> () } do
	if name == "Stir" or name == "SetHowTo" then continue end
	(pressed :: any)[name] = function(first: any, second: any, third: any)
		if state.IsHowToOpen() then return end
		local current = guide
		if not current then
			act(first, second, third)
			return
		end
		if not current.Allows(name, first) then return end
		act(first, second, third)
		current.Pressed(name, first)
	end
end

-- Builds the page into the classes screen (its root is his 1920 x 1080, at `scale`), drawn only while on show or leaving.
function EquipmentController.BuildPage(scale: () -> number): { Instance }
	pageScale = scale
	return Screen.Build(state, pressed)
end

-- HOW TO GEAR UP, over the whole classes screen.
function EquipmentController.BuildOver(): any
	return Kept.Show(
		vide.derive(function(): boolean
			return state.IsHowToOpen() or state.Now() - state.HowToAt() < HowTo.CLOSE_SECONDS
		end),
		function(): { any }
			return {
				HowToGear.Build(state, function()
					setHowTo(false)
				end),
			}
		end
	)
end

-- The picked thing's slab (EQUIP / UNEQUIP; the locker's foot), pressed from anywhere on the page (the pad's A).
function EquipmentController.Press()
	if not state.IsShown() then return end
	SoundsCore.PlayClick()
	if state.Mode() == "Cosmetics" then
		pressed.PressFoot()
	else
		pressed.Press()
	end
end

-- The pad's Y on COSMETICS: the number field it is on (ADJUST's, a fade's) sent to its default. Whether it was on one.
function EquipmentController.ResetPicked(): boolean
	if not state.IsShown() or state.Mode() ~= "Cosmetics" then return false end
	if not Bits.ResetPicked() then return false end
	SoundsCore.PlayClick()
	return true
end

-- The picked piece's ? (where it comes from), from anywhere on the page (the pad's Y).
function EquipmentController.ToggleHelp()
	if not state.IsShown() or state.Mode() ~= "Equipment" then return end
	SoundsCore.PlayClick()
	pressed.ToggleHelp()
end

-- The slot tab `offset` along from the picked one, round the row, on EQUIPMENT (the pad's L2 / R2). The tab now picked.
function EquipmentController.TurnFilter(offset: number): Types.TFilter?
	if not state.IsShown() or state.Mode() ~= "Equipment" then return nil end
	local filters = Parts.FILTERS
	local at = table.find(filters, state.Filter()) or 1
	local filter = filters[(at - 1 + offset) % #filters + 1]
	SoundsCore.PlayClick()
	pressed.Filter(filter)
	return filter
end

-- The locker's tab (ITEMS | COLORS | ADJUST) `offset` along from the picked one, round the section's row, on
-- COSMETICS (the pad's L2 / R2). The tab now picked; nil on a section with no tabs.
function EquipmentController.TurnTab(offset: number): Types.TTab?
	if not state.IsShown() or state.Mode() ~= "Cosmetics" then return nil end
	local tabs = Sections.Of(state.Section()).Tabs
	if #tabs == 0 then return nil end
	local at = table.find(tabs, state.Tab()) or 1
	-- The analyzer reads the frozen Tabs as plain strings.
	local tab: Types.TTab = tabs[(at - 1 + offset) % #tabs + 1] :: any
	SoundsCore.PlayClick()
	pressed.Tab(tab)
	return tab
end

-- What the benchmark (GamepadController's TScreenBench) presses on the two pages: each slot tab of EQUIPMENT (tab
-- `equipmentPage` of the screen), and each section of the locker's rail with each of its tabs (COSMETICS,
-- `cosmeticsPage`).
function EquipmentController.BenchPresses(
	equipmentPage: number,
	cosmeticsPage: number
): { { Name: string, Page: number?, Seconds: number?, Press: () -> () } }
	local presses: { { Name: string, Page: number?, Seconds: number?, Press: () -> () } } = {}
	for _, filter in Parts.FILTERS do
		table.insert(presses, {
			Name = `pieces {filter}`,
			Page = equipmentPage,
			Press = function()
				actions.Filter(filter)
			end,
		})
	end
	for _, section in Sections.RAIL do
		table.insert(presses, {
			Name = `locker {section}`,
			Page = cosmeticsPage,
			Press = function()
				pickSection(section)
			end,
		})
		for index, tab in Sections.Of(section).Tabs do
			if index == 1 then continue end
			table.insert(presses, {
				Name = `locker {section} {tab}`,
				Page = cosmeticsPage,
				Press = function()
					pickSection(section)
					actions.Tab(tab)
				end,
			})
		end
	end

	return presses
end

-- What lands the pad's selection again as it changes: the tab. Never the locker's section (picked on the rail, where
-- the selection stays) nor its tab (L2 / R2 move the selection only off what the turn hid). Reads vide sources.
function EquipmentController.RefocusKey(): string
	return state.Mode()
end

-- The picked piece's card on EQUIPMENT's shown slot tab, where the pad's selection lands as the page comes up; nil until it
-- is dealt in. In that tab alone: the same piece's card on ALL is still drawn as a tab turns, then hidden.
function EquipmentController.PickedCard(): GuiObject?
	local item = PIECES[state.Selected()]
	local gui = LocalPlayer.PlayerGui:FindFirstChild("Classes")
	local cards = if gui then gui:FindFirstChild("Cards", true) else nil
	if not item or not cards then return nil end
	return GamepadController.Find(cards:FindFirstChild(state.Filter(), true), { item.Name })
end

-- The picked thing's card name, where the pad's selection lands as the page comes up: the piece's on EQUIPMENT, the
-- picked look's on COSMETICS.
function EquipmentController.SelectedName(): string?
	if state.Mode() == "Cosmetics" then
		if state.Section() == "Emotes" then return `Emote{Emotes.Focus(state)}` end
		return `Look{state.Picked()}`
	end
	local item = PIECES[state.Selected()]
	return if item then item.Name else nil
end

-- Whether `bytes` differ from what was last heard under `key`, which they then are.
local function isNew(key: string, bytes: { number }): boolean
	local joined = table.concat(bytes, ",")
	if heard[key] == joined then return false end
	heard[key] = joined
	return true
end

-- What GOOBER's lesson sounds and is drawn with, fetched only for whoever it waits for.
local hasWarmed = false
local function warmGuide()
	if hasWarmed then return end
	hasWarmed = true
	TypedLine.Warm(Theme.Font.Display)
	local sounds = ReplicatedStorage.Sounds
	local lines = sounds.Voices.Goober
	warmAssets.Set("EquipmentGuide", {}, {}, {}, nil, {
		sounds.UI.Welcome,
		lines.ThatWeapon,
		lines.OnMeAgain,
		lines.HereThey,
		lines.TryIt,
		lines.SkipForYou,
		lines.Ready,
		lines.OnMe,
		lines.BiggerPop,
		lines.Resist,
		lines.DoorsOpen,
		lines.SavedGift,
		lines.NextPrize,
	})
	Guide.Warm()
end

ServerNetworkEquipment.Sync.On(
	function(ownedIds: { number }, equippedIds: { number }, sureIn: { number }, stage: number)
		if stage ~= EGuide.None then warmGuide() end
		state.GuideStage(stage)
		if isNew("SureIn", sureIn) then
			local byBoss = {}
			for index, enemyId in EquipmentCore.DROPPERS do
				byBoss[enemyId] = sureIn[index] or 0
			end
			state.SureIn(byBoss)
		end
		local owned: { [number]: boolean }? = nil
		if isNew("Owned", ownedIds) then
			owned = {}
			for _, itemId in ownedIds do
				(owned :: any)[itemId] = true
			end
		end
		local equipped: { [string]: number }? = nil
		if isNew("Equipped", equippedIds) then
			equipped = {}
			for index, slot in EquipmentCore.SLOTS do
				local itemId = equippedIds[index]
				if itemId and itemId ~= 0 then (equipped :: any)[slot] = itemId end
			end
		end

		vide.batch(function()
			answer(owned, equipped)
		end)
	end
)

-- Heard before the Sync and Looks that hold them (EquipmentService), so the grids built again deal the new ones first.
ServerNetworkEquipment.Unseen.On(function(lookIds: { number })
	local unseen = {}
	for _, lookId in lookIds do
		unseen[lookId] = true
	end
	state.Unseen(unseen)
end)

-- A look sent and not saved was refused: the avatar goes back to what was saved. While another is still out, a drag
-- runs or a try-on is shown, the look being made stays.
ServerNetworkEquipment.Looks.On(
	function(ownedIds: { number }, dressBytes: { number }, lookBytes: { number }, outfitBytes: { number })
		debug.profilebegin("LockerLooks")
		local isOwnedNew = isNew("OwnedLooks", ownedIds)
		local ownedLooks = state.OwnedLooks()
		if isOwnedNew then
			ownedLooks = {}
			for _, lookId in ownedIds do
				ownedLooks[lookId] = true
			end
		end
		local isSavedNew = isNew("Saved", dressBytes)
		local saved = if isSavedNew then EquipmentCore.UnpackDress(dressBytes, 1) else state.Saved()
		-- Read against the looks owned (the pieces' too): both are heard every time.
		local owned = ownedLooksOf(ownedLooks)
		local ownedLookIds = table.create(#owned)
		for index, look in owned do
			ownedLookIds[index] = look.Id
		end
		local isOwnedLooksNew = isNew("OwnedLookIds", ownedLookIds)
		local isLooksNew = isNew("Looks", lookBytes) or isOwnedLooksNew
		local isOutfitsNew = isNew("Outfits", outfitBytes)

		-- An answer nobody here asked for (a receipt's EQUIP, a gift) refuses nothing.
		local isAnswer = looksAsked > 0
		looksAsked = math.max(looksAsked - 1, 0)
		vide.batch(function()
			if isOwnedNew then state.OwnedLooks(ownedLooks) end
			if isLooksNew then
				local paints, adjusts = EquipmentCore.UnpackLooks(owned, lookBytes, 1)
				state.SavedPaints(paints)
				state.SavedAdjusts(adjusts)
				seedRecent(paints, owned)
			end
			if isOutfitsNew then
				-- The slots open, as a set and in order.
				local outfits, isOpen, open = {}, {}, {}
				local at = 1
				for index = 1, EquipmentCore.OUTFITS do
					local stands = outfitBytes[at] or 0
					at += 1
					if stands == 0 then continue end
					isOpen[index] = true
					table.insert(open, index)
					if stands == 2 then
						outfits[index], at = EquipmentCore.UnpackDress(outfitBytes, at)
					end
				end
				state.Outfits(outfits)
				state.OutfitsOpen(isOpen)
				local bought = openSlots(outfitSale, open)
				if bought then
					state.Outfit(bought)
					state.DeleteArmedAt(-math.huge)
					stamp(state.OutfitAt)
				end
			end
			if isSavedNew then state.Saved(saved) end
			if looksAsked > 0 or dragFrom or isTryOn() then return end
			if classAvatar.IsSame(state.Dress(), saved) then return end
			local isRefused = isAnswer and state.IsShown() and state.Mode() == "Cosmetics"
			state.Dress(EquipmentCore.CloneDress(saved))
			if isRefused then refuse() end
		end)
		debug.profileend()
	end
)

-- A slot's dialog closed: turned down, the card stops waiting; bought, it waits for the slot to come in (the server
-- grants it once the dialog has closed), for a while.
MarketplaceService.PromptProductPurchaseFinished:Connect(
	function(userId: number, productId: number, isPurchased: boolean)
		if userId ~= LocalPlayer.UserId then return end
		for _, sale in SALES do
			if sale.Product ~= productId or not sale.IsBuying() then continue end
			if not isPurchased then
				sale.IsBuying(false)
				continue
			end
			local asked = sale.Ask
			task.delay(Tune.SLOT_WAIT_SECONDS, function()
				if sale.Ask == asked then sale.IsBuying(false) end
			end)
		end
	end
)

-- A slot for sale calls now and then while its section is on show (ForSale: its padlock rattles, a light crosses it): a
-- wait between calls, never a frame's work.
EquipmentController.OnStart = function()
	task.spawn(function()
		while true do
			task.wait(Tune.SLOT_CALL_EVERY)
			if not state.IsShown() or state.Mode() ~= "Cosmetics" then continue end
			for _, sale in SALES do
				if state.Section() ~= sale.Section or not sale.HasOne() or sale.IsBuying() then continue end
				if sale == emoteSale and not state.IsEmoteSlotSold() then continue end
				stamp(sale.CallAt)
				stir(UiClock.Now() + ForSale.CALL_SECONDS)
			end
		end
	end)
end

-- What is new is seen as its grid comes on show: a piece's under its filter, a cosmetic's on its slot's ITEMS.
vide.root(function()
	vide.effect(function()
		if not state.IsShown() then return end
		local unseen = state.Unseen()
		if not next(unseen) then return end
		local isPieces = state.Mode() == "Equipment"
		local filter, slot = state.Filter(), state.Slot()
		local isGrid = state.Tab() == "Items" and Sections.OfSlot(slot).Key == state.Section()
		vide.untrack(function()
			local seenNow = state.SeenNow()
			local seen, marked = {}, table.clone(seenNow)
			for lookId in unseen do
				local look = LOOKS[lookId]
				if not look or seenNow[lookId] then continue end
				local piece = look.Piece
				local isSeen = if piece
					then isPieces and (filter == "All" or filter == piece.Slot)
					else not isPieces and isGrid and EquipmentCore.PlaceOf[slot] == look.Place
				if not isSeen then continue end
				table.insert(seen, lookId)
				marked[lookId] = true
			end
			if #seen == 0 then return end
			state.SeenNow(marked)
			ClientNetworkEquipment.Seen.Fire(seen)
		end)
	end)
	-- On a pad the selection goes to GOT IT with HOW TO GEAR UP, and back with it.
	vide.effect(function()
		if not state.IsHowToOpen() then return end
		vide.cleanup(vide.untrack(function()
			return GamepadController.PushFocus(GamepadController.FirstIn("Classes", { "GotIt" }))
		end))
	end)
	vide.effect(function()
		if state.IsScreenUp() then return end
		vide.untrack(function()
			if next(state.SeenNow()) then state.SeenNow({}) end
		end)
	end)
end)

-- The pass's owner is the shop: followed here for as long as the client runs. Its free trial unlocks the same.
-- The wheel as the server has it is drawn too, unless one asked for is still on its way there.
vide.root(function()
	vide.effect(function()
		local layout = EmotesController.Layout()
		vide.untrack(function()
			local asked = emotesAsked
			if asked and #asked == #layout and not isSameWheel(asked, layout) then return end
			drawWheel(layout)
		end)
	end)
	vide.effect(function()
		local hasPass = ShopController.Owns(ColorsCore.PASS) or ShopController.IsTrying(ColorsCore.PASS)
		vide.untrack(function()
			setPass(hasPass)
		end)
	end)
end)

return Ignis.Register(EquipmentController)
