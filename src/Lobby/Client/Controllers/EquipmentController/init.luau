-- The classes screen's EQUIPMENT and COSMETICS tabs over one stage (the player's avatar in the dressing room).
-- EQUIPMENT (UIMatt.md, Equipment) puts pieces in their slots, which count: a grid filtered by slot, WEARING beside
-- the avatar, the picked piece on the right. COSMETICS is the locker (PlanCosmetics.md section 4, Locker/): a rail of
-- body places, one panel with the place's slots, ITEMS | COLORS | ADJUST and a foot slab, OUTFITS, and UNDO | REDO |
-- RANDOM | RESET under the avatar. Every change in the locker is worn on the avatar at once and sent as the whole look
-- (Equipment.Dress), so UNDO and REDO are only looks sent again; a paint other than a look's own colours or an ADJUST
-- off its rest without the STYLE pass is tried on (shown, never sent) and the foot sells the pass. What may be worn is EquipmentService's to
-- decide: a look it refused goes back to what it saved. The classes screen (LobbyController) holds the page and says
-- when it is on show and on which tab (ShowFor); the page builds itself into that screen (BuildPage).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ShopController = require(script.Parent.ShopController)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Bits = require(script.Locker.Bits)
local Outfits = require(script.Locker.Outfits)
local Sections = require(script.Locker.Sections)
local classAvatar = require(script.Parent.Parent.Utils.classAvatar)
local dressingRoom = require(script.Parent.Parent.Utils.dressingRoom)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Types = require(script.Types)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local LocalPlayer = Players.LocalPlayer
local source = vide.source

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
	-- The outfit slot for sale calls this often while OUTFITS is on show; a slot bought that has not come in this long
	-- after the purchase dialog closed lets the card stop waiting.
	SLOT_CALL_EVERY = 3.5,
	SLOT_WAIT_SECONDS = 15,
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
	OwnedLooks = source({} :: { [number]: boolean }),
	Saved = source(EquipmentCore.EmptyDress()),
	SavedPaints = source({} :: { [number]: { ColorsCore.TPaint } }),
	SavedAdjusts = source({} :: { [number]: { number } }),
	Outfits = source({} :: { [number]: TDress }),
	OutfitSlots = source(EquipmentCore.FREE_OUTFITS),
	OpenedAt = source({} :: { [number]: number }),
	IsBuyingSlot = source(false),
	SlotCallAt = source(-math.huge),
	DeleteArmedAt = source(-math.huge),
	Deleted = source({} :: { [number]: { Dress: TDress, At: number } }),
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
-- The outfit slots the last answer had open, nil before the first: more in a later one were bought.
local knownSlots: number? = nil
-- Bumped by each slot purchase asked for, so a timeout set for an older one does nothing.
local slotAsk = 0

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

-- Shows or leaves the page. `isByScreen` is the classes screen opening or shutting; false, a tab was picked.
function EquipmentController.SetShown(isShown: boolean, isByScreen: boolean)
	if state.IsShown() == isShown then return end
	vide.batch(function()
		state.IsShown(isShown)
		state.IsByScreen(isByScreen)
		state.IsHelpOpen(false)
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
		if state.IsShown() then stamp(state.ModeAt) end
	end)
end

-- The page for the classes screen's tab `page` ("Classes", or one of the page's own: TMode), shown on that tab while
-- `isUp` (the screen up), or left. `isByScreen` is the screen opening or shutting rather than a tab. On COSMETICS the
-- avatar eases over to stand between the rail and the panel.
function EquipmentController.ShowFor(page: string, isUp: boolean, isByScreen: boolean)
	-- The avatar is taken as the screen comes up, never as a tab is picked: every tab stands the same one.
	if isByScreen and isUp ~= state.IsScreenUp() then
		if isUp then takeAvatar() end
		vide.batch(function()
			if not isUp and isTryOn() then wearSaved() end
			state.IsScreenUp(isUp)
			stamp(state.ScreenAt)
		end)
	end
	local isOurs = page == "Equipment" or page == "Cosmetics"
	if isOurs then EquipmentController.SetMode(page :: Types.TMode) end
	EquipmentController.SetShown(isUp and isOurs, isByScreen)
	dressingRoom.SetCenter(if isUp and page == "Cosmetics" then Tune.LOCKER_CENTER else Tune.CENTER)
end

-- ============================== EQUIPMENT ==============================

local function selectItem(id: number)
	if state.Selected() == id then return end
	vide.batch(function()
		state.Selected(id)
		stamp(state.SelectedAt)
	end)
end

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
	return ShopCore.IsOver(name, ShopController.StarterEndsAt(), Workspace:GetServerTimeNow())
end

-- The slab of a piece not owned: the bundle that gives it shows its card (ShopController's offer card); else the
-- press is refused and the ? says where it comes from.
local function pressLocked(item: any)
	local offer = Parts.BundleOf(item)
	if offer then
		ShopController.ShowOffer(offer.Name)
		return
	end
	refuse()
	setHelpOpen(true)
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
		if state.Outfit() > state.OutfitSlots() then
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
	-- Roblox's dialog for the next slot; the card for sale waits on it, and the slot opens once the server has it.
	BuyOutfitSlot = function()
		if state.OutfitSlots() >= EquipmentCore.OUTFITS or state.IsBuyingSlot() then return end
		if EProducts.OutfitSlot == 0 or not SwitchesCore.IsProductOn(EProducts.OutfitSlot) then
			refuse()
			return
		end
		slotAsk += 1
		state.IsBuyingSlot(true)
		uiSounds.Play("Open")
		MarketplaceService:PromptProductPurchase(LocalPlayer, EProducts.OutfitSlot)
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

-- The looks owned in EquipmentCore.Looks' order, as the server packs them (a piece's with the piece).
local function ownedLooksOf(ownedLooks: { [number]: boolean }): { TLook }
	local owned = {}
	local ownedPieces = state.Owned()
	for _, look in EquipmentCore.Looks do
		local isOwned = if look.Piece then ownedPieces[look.Piece.Id] == true else ownedLooks[look.Id] == true
		if isOwned then table.insert(owned, look) end
	end

	return owned
end

-- Builds the page into the classes screen (its root is his 1920 x 1080, scaled), drawn only while on show or leaving.
function EquipmentController.BuildPage(): { Instance }
	return Screen.Build(state, actions)
end

-- The picked thing's slab (EQUIP / UNEQUIP; the locker's foot), pressed from anywhere on the page (the pad's A).
function EquipmentController.Press()
	if not state.IsShown() then return end
	SoundsCore.PlayClick()
	if state.Mode() == "Cosmetics" then
		actions.PressFoot()
	else
		actions.Press()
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
	actions.ToggleHelp()
end

-- The slot tab `offset` along from the picked one, round the row, on EQUIPMENT (the pad's L2 / R2). The tab now picked.
function EquipmentController.TurnFilter(offset: number): Types.TFilter?
	if not state.IsShown() or state.Mode() ~= "Equipment" then return nil end
	local filters = Parts.FILTERS
	local at = table.find(filters, state.Filter()) or 1
	local filter = filters[(at - 1 + offset) % #filters + 1]
	SoundsCore.PlayClick()
	actions.Filter(filter)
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
	actions.Tab(tab)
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

-- The picked thing's card name, where the pad's selection lands as the page comes up: the piece's on EQUIPMENT, the
-- picked look's on COSMETICS.
function EquipmentController.SelectedName(): string?
	if state.Mode() == "Cosmetics" then return `Look{state.Picked()}` end
	local item = PIECES[state.Selected()]
	return if item then item.Name else nil
end

-- The outfit slots open now `slots`: those more than the last answer's were just bought, and each breaks open in turn
-- (Outfits.Open) while the page is up, the first of them picked, its sounds on its padlock's click and its pop.
-- Called inside a batch.
local function openSlots(slots: number)
	local was = knownSlots
	knownSlots = slots
	state.OutfitSlots(slots)
	if not was or slots <= was then return end
	state.IsBuyingSlot(false)
	slotAsk += 1
	if not state.IsShown() then return end

	local now = UiClock.Now()
	local opened = table.clone(state.OpenedAt())
	local open = Outfits.Open
	for index = was + 1, slots do
		local at = now + open.LEAD + open.STAGGER * (index - was - 1)
		opened[index] = at
		forgetAt(state.OpenedAt, index, at, at + open.SECONDS)
		task.delay(at - now + open.CLICK, function()
			uiSounds.Play("Stamp")
		end)
		task.delay(at - now + open.POP, uiSounds.Unlock, index - was - 1)
	end
	state.OpenedAt(opened)
	state.Outfit(was + 1)
	state.DeleteArmedAt(-math.huge)
	stamp(state.OutfitAt)
	stir(now + open.LEAD + open.STAGGER * (slots - was - 1) + open.SECONDS)
end

-- Whether `bytes` differ from what was last heard under `key`, which they then are.
local function isNew(key: string, bytes: { number }): boolean
	local joined = table.concat(bytes, ",")
	if heard[key] == joined then return false end
	heard[key] = joined
	return true
end

ServerNetworkEquipment.Sync.On(function(ownedIds: { number }, equippedIds: { number }, sureIn: { number })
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
				local slots = outfitBytes[1] or EquipmentCore.FREE_OUTFITS
				local outfits = {}
				local at = 2
				for index = 1, slots do
					local isSaved = outfitBytes[at] == 1
					at += 1
					if isSaved then
						outfits[index], at = EquipmentCore.UnpackDress(outfitBytes, at)
					end
				end
				state.Outfits(outfits)
				openSlots(slots)
			end
			if isSavedNew then state.Saved(saved) end
			if looksAsked > 0 or dragFrom or isTryOn() then return end
			if classAvatar.IsSame(state.Dress(), saved) then return end
			local isRefused = state.IsShown() and state.Mode() == "Cosmetics"
			state.Dress(EquipmentCore.CloneDress(saved))
			if isRefused then refuse() end
		end)
		debug.profileend()
	end
)

-- The outfit slot's dialog closed: turned down, the card stops waiting; bought, it waits for the slot to come in (the
-- server grants it once the dialog has closed), for a while.
MarketplaceService.PromptProductPurchaseFinished:Connect(
	function(userId: number, productId: number, isPurchased: boolean)
		if userId ~= LocalPlayer.UserId or productId ~= EProducts.OutfitSlot or not state.IsBuyingSlot() then return end
		if not isPurchased then
			state.IsBuyingSlot(false)
			return
		end
		local asked = slotAsk
		task.delay(Tune.SLOT_WAIT_SECONDS, function()
			if slotAsk == asked then state.IsBuyingSlot(false) end
		end)
	end
)

-- The outfit slot for sale calls now and then while OUTFITS is on show (Outfits: its padlock rattles, a light crosses
-- it): a wait between calls, never a frame's work.
EquipmentController.OnStart = function()
	task.spawn(function()
		while true do
			task.wait(Tune.SLOT_CALL_EVERY)
			local isOnShow = state.IsShown() and state.Mode() == "Cosmetics" and state.Section() == "Outfits"
			if not isOnShow or state.OutfitSlots() >= EquipmentCore.OUTFITS or state.IsBuyingSlot() then continue end
			stamp(state.SlotCallAt)
			stir(UiClock.Now() + Outfits.CALL_SECONDS)
		end
	end)
end

-- The pass's owner is the shop: followed here for as long as the client runs. Its free trial unlocks the same.
vide.root(function()
	vide.effect(function()
		local hasPass = ShopController.Owns(ColorsCore.PASS) or ShopController.IsTrying(ColorsCore.PASS)
		vide.untrack(function()
			setPass(hasPass)
		end)
	end)
end)

return Ignis.Register(EquipmentController)
