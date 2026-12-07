-- The equipment page (UIMatt.md, Equipment), the classes screen's EQUIPMENT and COSMETICS tabs on one set of panels:
-- a grid filtered by slot, the player's avatar on a stage drawn as each slot is with one column beside it, and the
-- picked thing's picture and words on the right. EQUIPMENT lists the pieces, its column WEARING (what each slot holds,
-- which counts); COSMETICS lists the looks (every piece's own and every cosmetic, Data/Cosmetics), its column
-- COSMETICS (what each slot is drawn as, whatever it holds). Both columns work as the grid does: a press picks, a
-- double press takes off; on COSMETICS "worn" is what the avatar draws. Putting a piece in or out, and what a slot is
-- drawn as, is EquipmentService's to decide: this asks and shows. The classes screen (LobbyController) holds the page
-- and says when it is on show and on which tab (SetShown, SetMode); the page builds itself into that screen
-- (BuildPage).
-- COLORS on a cosmetic with colour slots paints it (the COLORS pass, ColorsCore): the same panels show its slots and the
-- swatches, and a pick paints the avatar at once and is sent (with the pass) or only tried on (without it).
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
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ShopController = require(script.Parent.ShopController)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local classAvatar = require(script.Parent.Parent.Utils.classAvatar)
local Types = require(script.Types)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local LocalPlayer = Players.LocalPlayer
local source = vide.source

-- What Equipment.Sync carries, read into the page's shapes.
type TSync = {
	Owned: { [number]: boolean },
	OwnedLooks: { [number]: boolean },
	Equipped: { [string]: number },
	Hidden: { [string]: boolean },
	Looks: { [string]: number },
	Overlaid: { [string]: boolean },
	Paints: { [number]: { number } },
}

local PIECES = DataCore.Equipment.ById
local LOOKS = EquipmentCore.LookById
-- The sound a piece put on makes, by its rarity: the upgrade pick's, as the screen's own cue on the UI bus.
local EquipmentController = {}

-- How long the classes page stays drawn under this one as it comes up: its stage takes that long to go.
EquipmentController.FADE_SECONDS = Parts.Timing.COVER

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
	SelectedLook = source(EquipmentCore.Looks[1].Id),
	SelectedAt = source(-math.huge),
	Owned = source({} :: { [number]: boolean }),
	OwnedLooks = source({} :: { [number]: boolean }),
	Equipped = source({} :: { [string]: number }),
	Hidden = source({} :: { [string]: boolean }),
	Looks = source({} :: { [string]: number }),
	Overlaid = source({} :: { [string]: boolean }),
	Pending = source(nil :: Types.TRequest?),
	ChangedItem = source(0),
	ChangedSlot = source(""),
	Change = source("Equip" :: Types.TRequest),
	ChangedAt = source(-math.huge),
	RefusedAt = source(-math.huge),
	IsHelpOpen = source(false),
	HelpAt = source(-math.huge),
	IsPainting = source(false),
	PaintingAt = source(-math.huge),
	PaintSlot = source(1),
	PaintSlotAt = source(-math.huge),
	Paints = source({} :: { [number]: { number } }),
	Picks = source({} :: { number }),
	Brushed = source({} :: { number }),
	BrushedAt = source(-math.huge),
	Stroke = source(nil :: Types.TStroke?),
	Roll = source(nil :: Types.TRoll?),
	HasPass = source(false),
	UnlockedAt = source(-math.huge),
	Avatar = source(nil :: Model?),
	BodyClass = source(0),
	AreMarksHidden = source(false),
}

local stir = UiClock.Motion(state.Now)
-- The requests waiting on the server, oldest first: each Sync answers the oldest. A paint is answered with no gesture
-- of its own (the screen showed it on the press); anything else is the pending press's answer.
local asks: { "Paint" | "Other" } = {}
-- The swatches last sent for each look whose paint is not answered yet: drawn as saved meanwhile, and held against the
-- last answer.
local sentPaints: { [number]: { number } } = {}
-- How many of RANDOM's roll steps have played, and the frame step playing them while it turns.
local rollPlayed = 0
local rollStep: RBXScriptConnection? = nil
local random = Random.new()
-- The piece and the slot the pending press was made on: the hand may pick another before the answer comes.
local pendingItem = 0
local pendingSlot = ""

-- Stamps a gesture's start and keeps Now ticking for it.
local function stamp(at: Types.Source<number>)
	local now = UiClock.Now()
	at(now)
	stir(now + Parts.Timing.SETTLED)
end

-- A fresh copy of the avatar for the stage, bare: the stage dresses it as the class worn (SetBody) and puts on what
-- the page says it wears, so a change shows on it the moment it is answered.
local function takeAvatar()
	local character = LocalPlayer.Character
	local copy = if character then copyCharacter(character) else nil
	if not copy then return end
	classAvatar.Bare(copy)

	local old = state.Avatar()
	state.Avatar(copy)
	if old then old:Destroy() end
end

local function stopRoll()
	if not rollStep then return end
	rollStep:Disconnect()
	rollStep = nil
end

-- Turns painting on (the picked look's saved swatches in hand, its first colour slot) or off (its saved swatches
-- drawn again, any try-on and roll dropped).
local function setPainting(isOn: boolean)
	if state.IsPainting() == isOn then return end
	local look = Parts.PaintedLook(state)
	local saved = if look then table.clone(Parts.SavedPaint(state, look.Id)) else {}
	stopRoll()
	vide.batch(function()
		state.IsPainting(isOn)
		state.IsHelpOpen(false)
		state.Roll(nil)
		state.Stroke(nil)
		state.PaintSlot(1)
		state.Picks(saved)
		state.Brushed(saved)
		if state.IsShown() then stamp(state.PaintingAt) end
	end)
end

-- The class the avatar is drawn as on the stage (the one worn) and whether its marks are drawn off: LobbyController's,
-- as the class or its SHOW / HIDE is answered.
function EquipmentController.SetBody(classId: number, areMarksHidden: boolean)
	vide.batch(function()
		state.BodyClass(classId)
		state.AreMarksHidden(areMarksHidden)
	end)
end

-- The looks the avatar is drawn in, as saved, each with its swatches: what the classes stage dresses its avatar in.
-- Reads vide sources.
function EquipmentController.WornLooks(): { classAvatar.TWornLook }
	local looks = {}
	local function add(lookId: number)
		local look = LOOKS[lookId]
		if not look then return end
		local picks = if Parts.CanPaint(look) then Parts.SavedPaint(state, lookId) else {}
		table.insert(looks, { Look = look, Picks = picks })
	end
	for _, slot in EquipmentCore.SLOTS do
		add(Parts.DrawnOf(state, slot))
		add(Parts.DrawnUnder(state, slot))
	end

	return looks
end

-- Shows or leaves the page. `isByScreen` is the classes screen opening or shutting; false, a tab was picked.
function EquipmentController.SetShown(isShown: boolean, isByScreen: boolean)
	if state.IsShown() == isShown then return end
	if isShown then takeAvatar() end
	vide.batch(function()
		if not isShown then setPainting(false) end
		state.IsShown(isShown)
		state.IsByScreen(isByScreen)
		stamp(state.ShownAt)
	end)
end

-- Puts the page on EQUIPMENT or COSMETICS. While it is on show the contents deal in again on the same panels and the
-- stage stays; the ? shuts.
function EquipmentController.SetMode(mode: Types.TMode)
	if state.Mode() == mode then return end
	vide.batch(function()
		setPainting(false)
		state.Mode(mode)
		-- The Aura is COSMETICS' tab alone.
		if not table.find(Parts.FILTERS_OF[mode], state.Filter()) then state.Filter("All") end
		state.IsHelpOpen(false)
		if state.IsShown() then stamp(state.ModeAt) end
	end)
end

-- The page for the classes screen's tab `page` ("Classes", or one of the page's own: TMode), shown on that tab while
-- `isUp` (the screen up), or left. `isByScreen` is the screen opening or shutting rather than a tab.
function EquipmentController.ShowFor(page: string, isUp: boolean, isByScreen: boolean)
	local isOurs = page == "Equipment" or page == "Cosmetics"
	if isOurs then EquipmentController.SetMode(page :: Types.TMode) end
	EquipmentController.SetShown(isUp and isOurs, isByScreen)
end

-- Whether piece or look `id` (by the page's tab) is in filter `filter`.
local function inFilter(filter: Types.TFilter, id: number): boolean
	local subject = if state.Mode() == "Cosmetics" then LOOKS[id] else PIECES[id]
	return subject ~= nil and (filter == "All" or subject.Slot == filter)
end

local function selectItem(id: number)
	local selected = if state.Mode() == "Cosmetics" then state.SelectedLook else state.Selected
	if selected() == id then return end
	vide.batch(function()
		setPainting(false)
		selected(id)
		stamp(state.SelectedAt)
	end)
end

local function refuse()
	stamp(state.RefusedAt)
	SoundsCore.PlayUINamed("UI.UpgradePick", "Denied")
end

local function setHelpOpen(isOpen: boolean)
	if state.IsHelpOpen() == isOpen then return end
	vide.batch(function()
		state.IsHelpOpen(isOpen)
		stamp(state.HelpAt)
	end)
end

local function ask(request: Types.TRequest, itemId: number, slot: string)
	table.insert(asks, "Other")
	state.Pending(request)
	pendingItem = itemId
	pendingSlot = slot
end

local function unequip(itemId: number, slot: string)
	ask("Unequip", itemId, slot)
	ClientNetworkEquipment.Unequip.Fire(itemId)
end

-- Draws `look` on its slot. A slot drawn bare that would draw it again is only shown, so the piece the slot holds
-- comes back as itself rather than set as the slot's look.
local function putOnLook(look: EquipmentCore.TLook)
	local slot = look.Slot
	local slotNumber = table.find(EquipmentCore.LOOK_SLOTS, slot) or 0
	if state.Hidden()[slot] and Parts.UnhiddenOf(state, slot) == look.Id then
		ask("Show", look.Id, slot)
		ClientNetworkEquipment.Show.Fire(slotNumber, true)
		return
	end
	ask("Cosmetic", look.Id, slot)
	ClientNetworkEquipment.Cosmetic.Fire(slotNumber, look.Id)
end

-- Takes `look` off its slot, where it is drawn: a look set on the slot leaves it (the slot draws the piece it holds
-- again), and the piece's own look is drawn bare instead (HIDDEN), since taking it off the avatar must not take it out
-- of the slot, which counts.
local function takeOffLook(look: EquipmentCore.TLook)
	local slot = look.Slot
	local slotNumber = table.find(EquipmentCore.LOOK_SLOTS, slot) or 0
	if Parts.LookOf(state, slot) == look.Id and state.Equipped()[slot] ~= look.Id then
		ask("Uncosmetic", look.Id, slot)
		ClientNetworkEquipment.Cosmetic.Fire(slotNumber, 0)
		return
	end
	ask("Hide", look.Id, slot)
	ClientNetworkEquipment.Show.Fire(slotNumber, false)
end

-- The slab of a thing not owned: the bundle that gives it shows its card (ShopController's offer card); else the
-- press is refused and the ? says where it comes from.
local function pressLocked(subject: any)
	local offer = Parts.BundleOf(subject)
	if offer then
		ShopController.ShowOffer(offer.Name)
		return
	end
	refuse()
	setHelpOpen(true)
end

-- The look being painted, or nil when not painting.
local function painting(): EquipmentCore.TLook?
	if not state.IsPainting() then return nil end
	return Parts.PaintedLook(state)
end

-- Sends `picks` for `look` when the server would take them: with the pass, or all its own colours (free). Without the
-- pass a pick is a try-on, shown and never sent. Until it is answered the page draws it as saved, so painting left
-- before the answer never shows the old colours again.
local function sendPaint(look: EquipmentCore.TLook, picks: { number })
	if not state.HasPass() and not ColorsCore.IsPlain(picks) then return end
	local sent = table.clone(picks)
	sentPaints[look.Id] = sent
	local paints = table.clone(state.Paints())
	paints[look.Id] = sent
	state.Paints(paints)

	table.insert(asks, "Paint")
	ClientNetworkEquipment.Paint.Fire(look.Id, sent)
end

-- Paints `picks` on the avatar's look at once (Brushed: the stage's paint wave rises through it), the look's own pick
-- cue sounding; `kind` (and a Pick's `swatch`) is the press's own gesture on the card or button it came from. Nothing
-- flies to the avatar (the user's, 2026-12-07).
local function brush(look: EquipmentCore.TLook, picks: { number }, kind: "Pick" | "Random" | "Reset", swatch: number)
	state.Stroke({ Kind = kind, Swatch = swatch, At = UiClock.Now() })
	state.Brushed(table.clone(picks))
	stamp(state.BrushedAt)
	SoundsCore.PlayUINamed("UI.UpgradePick", Parts.RARITIES[look.Rarity].Pick)
end

local function pickSwatch(swatch: number)
	local look = painting()
	if not look or not ColorsCore.IsValid(swatch) then return end
	local picks = table.clone(state.Picks())
	picks[state.PaintSlot()] = swatch

	vide.batch(function()
		state.Roll(nil)
		state.Picks(picks)
		brush(look, picks, "Pick", swatch)
	end)
	sendPaint(look, picks)
end

-- Plays RANDOM's roll on the frame: a Tick as each step comes, and the look painted as the last stops. Any other
-- paint press, or painting left, drops the roll and so stops it.
local function playRoll()
	local roll = state.Roll()
	local look = painting()
	if not roll or not look then
		stopRoll()
		return
	end
	local steps = roll.Steps
	local now = UiClock.Now()

	while rollPlayed < #steps and steps[rollPlayed + 1].At <= now do
		rollPlayed += 1
		if rollPlayed < #steps then
			SoundsCore.PlayUINamed("UI.UpgradePick", "Tick")
			continue
		end
		stopRoll()
		local final = steps[rollPlayed].Picks
		vide.batch(function()
			state.Roll(nil)
			brush(look, final, "Random", ColorsCore.ORIGINAL)
		end)
	end
end

-- RANDOM: every colour slot rolls through swatches like a reel slowing down (Parts.Roll), stopping one after another
-- on a set that goes together (ColorsCore.Harmony), and the look is painted as the last stops.
local function randomize()
	local look = painting()
	if not look then return end
	local final = ColorsCore.Harmony(#state.Picks(), random)
	local roll = Parts.Roll(state.Picks(), final, random, UiClock.Now())

	rollPlayed = 0
	vide.batch(function()
		state.Picks(final)
		state.Roll(roll)
	end)
	if not rollStep then rollStep = RunService.PreRender:Connect(playRoll) end
	stir(roll.Steps[#roll.Steps].At + Parts.Timing.SETTLED)
	SoundsCore.PlayUINamed("UI.UpgradePick", "Reroll")
	sendPaint(look, final)
end

-- RESET: every colour slot back to its own colour, painted like a pick.
local function resetPaint()
	local look = painting()
	if not look then return end
	local picks = table.create(#state.Picks(), ColorsCore.ORIGINAL)
	if Parts.IsSamePaint(picks, state.Picks()) then
		refuse()
		return
	end

	vide.batch(function()
		state.Roll(nil)
		state.Picks(picks)
		brush(look, picks, "Reset", ColorsCore.ORIGINAL)
	end)
	sendPaint(look, picks)
end

-- COLORS on the picked look: painting on or off; on a cosmetic not got, its bundle's card.
local function togglePaint()
	local look = Parts.PaintedLook(state)
	if not look or state.Mode() ~= "Cosmetics" or not Parts.CanPaint(look) then return end
	if state.IsPainting() then
		setPainting(false)
		return
	end
	if not Parts.IsOwned(state, look.Id, true) then
		pressLocked(look)
		return
	end
	setPainting(true)
end

-- The pass held or not. Arriving while a look is being tried on, the try-on is sent and the locks come off.
local function setPass(hasPass: boolean)
	if state.HasPass() == hasPass then return end
	local look = painting()
	vide.batch(function()
		state.HasPass(hasPass)
		if hasPass and look and state.IsShown() then stamp(state.UnlockedAt) end
	end)
	if not hasPass or not look or not state.IsShown() then return end
	SoundsCore.PlayUINamed("UI.Index", "Unlock")
	if not Parts.IsSamePaint(state.Picks(), Parts.SavedPaint(state, look.Id)) then sendPaint(look, state.Picks()) end
end

local function setFilter(filter: Types.TFilter)
	if state.Filter() == filter then return end
	vide.batch(function()
		state.Filter(filter)
		stamp(state.FilterAt)
		local isLooks = state.Mode() == "Cosmetics"
		local selected = if isLooks then state.SelectedLook() else state.Selected()
		if inFilter(filter, selected) then return end
		-- What the slot shows (the piece it holds, or on COSMETICS what it is drawn as), or its first.
		local shown = if isLooks then Parts.DrawnOf(state, filter) else state.Equipped()[filter] or 0
		local first = if isLooks
			then (EquipmentCore.LooksBySlot[filter] or EquipmentCore.Looks)[1]
			else (EquipmentCore.BySlot[filter] or EquipmentCore.All)[1]
		if shown ~= 0 then
			selectItem(shown)
		elseif first then
			selectItem(first.Id)
		end
	end)
end

local actions: Types.TEquipmentActions = {
	Filter = setFilter,
	Select = selectItem,
	-- Each press is checked here first only to answer at once: the server checks it again.
	Press = function()
		-- Painting without the pass, the slab sells it.
		if Parts.IsSellingPass(state) then
			ShopController.ShowOffer(ColorsCore.PASS)
			return
		end
		if state.Pending() then return end
		if state.Mode() == "Cosmetics" then
			local look = LOOKS[state.SelectedLook()]
			if not look then return end
			if not Parts.IsOwned(state, look.Id, true) then
				pressLocked(look)
				return
			end
			if Parts.IsWorn(state, look.Id, look.Slot, true) then
				takeOffLook(look)
			else
				putOnLook(look)
			end
			return
		end

		local item = PIECES[state.Selected()]
		if not item then return end
		if not state.Owned()[item.Id] then
			pressLocked(item)
			return
		end
		if state.Equipped()[item.Slot] == item.Id then
			unequip(item.Id, item.Slot)
		else
			ask("Equip", item.Id, item.Slot)
			ClientNetworkEquipment.Equip.Fire(item.Id)
		end
	end,
	Overlap = function()
		if state.Pending() or state.Mode() ~= "Cosmetics" then return end
		local look = LOOKS[state.SelectedLook()]
		if not look or not EquipmentCore.CanOverlap(look.Slot) then return end
		if not Parts.IsOwned(state, look.Id, true) then
			pressLocked(look)
			return
		end
		local isOn = Parts.IsOverlaid(state, look.Id, look.Slot)
		ask(if isOn then "Replace" else "Overlap", look.Id, look.Slot)
		ClientNetworkEquipment.Overlap.Fire(look.Id, not isOn)
	end,
	PickSlot = function(slot: string)
		-- A slot drawn bare picks what it would draw, so WEAR puts it back.
		local id = if state.Mode() == "Cosmetics" then Parts.UnhiddenOf(state, slot) else state.Equipped()[slot] or 0
		local filter = state.Filter()
		vide.batch(function()
			-- Its card is on the grid: a slot with nothing shows its slot's cards to pick from.
			if id == 0 or (filter ~= "All" and filter ~= slot) then setFilter(slot :: Types.TFilter) end
			if id ~= 0 then selectItem(id) end
		end)
	end,
	TakeOffSlot = function(slot: string)
		if state.Pending() then return end
		if state.Mode() ~= "Cosmetics" then
			local itemId = state.Equipped()[slot]
			if itemId then unequip(itemId, slot) end
			return
		end
		local look = LOOKS[Parts.DrawnOf(state, slot)]
		if look then takeOffLook(look) end
	end,
	ToggleHelp = function()
		setHelpOpen(not state.IsHelpOpen())
	end,
	TogglePaint = togglePaint,
	PickPaintSlot = function(slot: number)
		if not state.IsPainting() or state.PaintSlot() == slot then return end
		vide.batch(function()
			state.PaintSlot(slot)
			stamp(state.PaintSlotAt)
		end)
	end,
	PickSwatch = pickSwatch,
	Randomize = randomize,
	ResetPaint = resetPaint,
	BuyPass = function()
		ShopController.ShowOffer(ColorsCore.PASS)
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- The last paint asked answered: what the server saved is what was sent, or on the look being painted the picks go
-- back to it with the refusal's gesture. Earlier answers are passed over: the picks after them are on their way.
local function settlePaint()
	local look = painting()
	local sent = if look then sentPaints[look.Id] else nil
	table.clear(sentPaints)
	if not look or not sent then return end
	local saved = Parts.SavedPaint(state, look.Id)
	if Parts.IsSamePaint(saved, sent) then return end

	local back = table.clone(saved)
	state.Roll(nil)
	state.Picks(back)
	state.Brushed(back)
	stamp(state.BrushedAt)
	refuse()
end

local function store(sync: TSync)
	state.Owned(sync.Owned)
	state.OwnedLooks(sync.OwnedLooks)
	state.Equipped(sync.Equipped)
	state.Hidden(sync.Hidden)
	state.Looks(sync.Looks)
	state.Overlaid(sync.Overlaid)
	state.Paints(sync.Paints)
end

-- The answer to whatever was pending, as a gesture on the piece or look and the slot it was about.
local function answer(sync: TSync)
	local pending = state.Pending()
	state.Pending(nil)
	local slot = pendingSlot
	local wasEquipped = state.Equipped()[slot]
	local wasHidden = state.Hidden()[slot] == true
	local wasLook = state.Looks()[slot]
	local wasOverlaid = state.Overlaid()[slot] == true
	store(sync)
	if not pending then return end

	local equipped, hidden, looks, overlaid = sync.Equipped, sync.Hidden, sync.Looks, sync.Overlaid
	local look = looks[slot]
	-- The look is the slot's now, and the slot looks different for it: a new look, or drawn again.
	local isLookPut = look == pendingItem and (wasHidden or wasLook ~= look)
	local isDone = (pending == "Equip" and equipped[slot] == pendingItem and wasEquipped ~= pendingItem)
		or (pending == "Unequip" and wasEquipped == pendingItem and equipped[slot] ~= pendingItem)
		or (pending == "Show" and wasHidden and not hidden[slot])
		or (pending == "Hide" and not wasHidden and hidden[slot] == true)
		or (pending == "Cosmetic" and isLookPut)
		or (pending == "Uncosmetic" and wasLook ~= nil and look == nil)
		or (pending == "Overlap" and look == pendingItem and overlaid[slot] == true and (isLookPut or not wasOverlaid))
		or (pending == "Replace" and look == pendingItem and wasOverlaid and not overlaid[slot])
	if not isDone then
		refuse()
		return
	end

	-- A slot shown again draws its look again: a look put on.
	local change: Types.TRequest = if pending == "Show" then "Cosmetic" else pending
	state.ChangedItem(pendingItem)
	state.ChangedSlot(slot)
	state.Change(change)
	stamp(state.ChangedAt)
	local subject = if change == "Cosmetic" or change == "Overlap"
		then LOOKS[pendingItem]
		elseif pending == "Equip" then PIECES[pendingItem]
		else nil
	if subject then
		SoundsCore.PlayUINamed("UI.UpgradePick", Parts.RARITIES[subject.Rarity].Pick)
	else
		SoundsCore.PlayClick()
	end
end

-- Builds the page into the classes screen (its root is his 1920 x 1080, scaled), drawn only while on show or leaving.
function EquipmentController.BuildPage(): { Instance }
	return Screen.Build(state, actions)
end

-- The picked thing's slab (EQUIP / UNEQUIP, WEAR / TAKE OFF), pressed from anywhere on the page (the pad's A).
function EquipmentController.Press()
	if not state.IsShown() then return end
	SoundsCore.PlayClick()
	actions.Press()
end

-- OVERLAP or REPLACE on the picked look, from anywhere on the page (the pad's Select).
function EquipmentController.Overlap()
	if not EquipmentController.CanOverlap() then return end
	SoundsCore.PlayClick()
	actions.Overlap()
end

-- Whether the page is up on COSMETICS with a look picked that can be worn over its slot's piece, which OVERLAP is for.
function EquipmentController.CanOverlap(): boolean
	local look = LOOKS[state.SelectedLook()]
	return state.IsShown() and state.Mode() == "Cosmetics" and look ~= nil and EquipmentCore.CanOverlap(look.Slot)
end

-- The picked thing's ? (where it comes from), from anywhere on the page (the pad's Y).
function EquipmentController.ToggleHelp()
	if not state.IsShown() then return end
	SoundsCore.PlayClick()
	actions.ToggleHelp()
end

-- Whether the page is up painting a look (COLORS), which B leaves first.
function EquipmentController.IsPainting(): boolean
	return state.IsShown() and state.IsPainting()
end

-- Whether COLORS can be pressed: the page up on COSMETICS on a look with colour slots.
function EquipmentController.CanPaint(): boolean
	return state.IsShown() and state.Mode() == "Cosmetics" and Parts.CanPaint(Parts.PaintedLook(state))
end

-- COLORS or DONE, from anywhere on the page (the pad's X).
function EquipmentController.TogglePaint()
	if not EquipmentController.CanPaint() then return end
	SoundsCore.PlayClick()
	actions.TogglePaint()
end

-- The picked thing's name, its card's in the grid: where the pad's selection lands as the page comes up. Painting,
-- the swatch card of the colour slot's pick.
function EquipmentController.SelectedName(): string?
	if EquipmentController.IsPainting() then return `Swatch{state.Picks()[state.PaintSlot()] or 0}` end
	local subject = if state.Mode() == "Cosmetics" then LOOKS[state.SelectedLook()] else PIECES[state.Selected()]
	return if subject then subject.Name else nil
end

ServerNetworkEquipment.Sync.On(
	function(
		ownedIds: { number },
		ownedLookIds: { number },
		equippedIds: { number },
		lookIds: { number },
		hiddenBits: number,
		overlaidBits: number,
		paintIds: { number }
	)
		local owned, ownedLooks = {}, {}
		for _, itemId in ownedIds do
			owned[itemId] = true
		end
		for _, lookId in ownedLookIds do
			ownedLooks[lookId] = true
		end
		local equipped, looks, hidden, overlaid = {}, {}, {}, {}
		for index, slot in EquipmentCore.LOOK_SLOTS do
			local itemId = equippedIds[index]
			if itemId and itemId ~= 0 then equipped[slot] = itemId end
			local lookId = lookIds[index]
			if lookId and lookId ~= 0 then looks[slot] = lookId end
			if bit32.btest(hiddenBits, bit32.lshift(1, index - 1)) then hidden[slot] = true end
			if bit32.btest(overlaidBits, bit32.lshift(1, index - 1)) then overlaid[slot] = true end
		end

		local paints = {}
		local at = 0
		for _, look in EquipmentCore.Looks do
			local count = #EquipmentCore.ColorSlotsOf(look)
			if count == 0 then continue end
			paints[look.Id] = table.move(paintIds, at + 1, at + count, 1, table.create(count))
			at += count
		end

		local kind = table.remove(asks, 1)
		-- A paint still on its way stays drawn as sent until its own answer.
		local isPaintAsked = table.find(asks, "Paint") ~= nil
		if isPaintAsked then
			for lookId, sent in sentPaints do
				paints[lookId] = sent
			end
		end
		local sync: TSync = {
			Owned = owned,
			OwnedLooks = ownedLooks,
			Equipped = equipped,
			Hidden = hidden,
			Looks = looks,
			Overlaid = overlaid,
			Paints = paints,
		}

		vide.batch(function()
			if kind == "Paint" then
				store(sync)
			else
				answer(sync)
			end
			if not isPaintAsked then settlePaint() end
		end)
	end
)

-- The pass's owner is the shop: followed here for as long as the client runs.
vide.root(function()
	vide.effect(function()
		local hasPass = ShopController.Owns(ColorsCore.PASS)
		vide.untrack(function()
			setPass(hasPass)
		end)
	end)
end)

return Ignis.Register(EquipmentController)
