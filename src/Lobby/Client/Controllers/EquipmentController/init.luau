-- The equipment page (UIMatt.md, Equipment), the classes screen's EQUIPMENT tab: every piece in a grid filtered by
-- slot, the player's avatar on a stage drawn as each slot is, WEARING (what each slot holds, which counts) and
-- COSMETICS (what each slot is drawn as) either side of it, and the picked piece's picture, numbers and where it comes
-- from beside them. Putting a piece in or out, and what a slot is drawn as, is EquipmentService's to decide: this asks
-- and shows. The classes screen (LobbyController) holds the page and says when it is on show (SetShown); the page
-- builds itself into that screen (BuildPage).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Parts = require(script.Parts)
local Screen = require(script.Screen)
local Types = require(script.Types)

local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local LocalPlayer = Players.LocalPlayer
local source = vide.source

local PIECES = DataCore.Equipment.ById
-- The folder EquipmentWearController keeps a character's pieces in: the stage's copy is dressed by the stage instead.
local WORN_FOLDER = "Equipment"
-- The sound a piece put on makes, by its rarity: the upgrade pick's, as the screen's own cue on the UI bus.
local PICK_SOUNDS = table.freeze({
	Common = "PickCommon",
	Uncommon = "PickUncommon",
	Rare = "PickRare",
	Epic = "PickEpic",
	Legendary = "PickLegendary",
	Mythic = "PickMythic",
})

local EquipmentController = {}

-- How long the classes page stays drawn under this one as it comes up: its stage takes that long to go.
EquipmentController.FADE_SECONDS = Parts.Timing.COVER

local state: Types.TEquipmentState = {
	Now = source(UiClock.Now()),
	IsShown = source(false),
	ShownAt = source(-math.huge),
	IsByScreen = source(true),
	Filter = source("All" :: Types.TFilter),
	FilterAt = source(-math.huge),
	Selected = source(EquipmentCore.All[1].Id),
	SelectedAt = source(-math.huge),
	Look = source(0),
	LookAt = source(-math.huge),
	Owned = source({} :: { [number]: boolean }),
	Equipped = source({} :: { [string]: number }),
	Hidden = source({} :: { [string]: boolean }),
	Cosmetics = source({} :: { [string]: Types.TCosmetic }),
	OwnedLooks = source({} :: { [number]: number }),
	Pending = source(nil :: Types.TRequest?),
	ChangedItem = source(0),
	ChangedSlot = source(""),
	Change = source("Equip" :: Types.TRequest),
	IsCosmeticFilled = source(false),
	ChangedAt = source(-math.huge),
	RefusedAt = source(-math.huge),
	IsHelpOpen = source(false),
	HelpAt = source(-math.huge),
	Avatar = source(nil :: Model?),
}

local stir = UiClock.Motion(state.Now)
-- The piece and the slot the pending press was made on: the hand may pick another before the answer comes.
local pendingItem = 0
local pendingSlot = ""

-- Stamps a gesture's start and keeps Now ticking for it.
local function stamp(at: Types.Source<number>)
	local now = UiClock.Now()
	at(now)
	stir(now + Parts.Timing.SETTLED)
end

-- A fresh copy of the avatar for the stage, as it looks now, without the pieces it wears: the stage puts on what the
-- page says it wears, so a change shows on it the moment it is answered.
local function takeAvatar()
	local character = LocalPlayer.Character
	local copy = if character then copyCharacter(character) else nil
	if not copy then return end
	local worn = copy:FindFirstChild(WORN_FOLDER)
	if worn then worn:Destroy() end

	local old = state.Avatar()
	state.Avatar(copy)
	if old then old:Destroy() end
end

-- Shows or leaves the page. `isByScreen` is the classes screen opening or shutting; false, a tab was picked.
function EquipmentController.SetShown(isShown: boolean, isByScreen: boolean)
	if state.IsShown() == isShown then return end
	if isShown then takeAvatar() end
	vide.batch(function()
		-- It comes up on the picked piece in the look it is worn in.
		if isShown then state.Look(Parts.CosmeticLookOf(state, state.Selected())) end
		state.IsShown(isShown)
		state.IsByScreen(isByScreen)
		stamp(state.ShownAt)
	end)
end

local function inFilter(filter: Types.TFilter, itemId: number): boolean
	local item = PIECES[itemId]
	return item ~= nil and (filter == "All" or item.Slot == filter)
end

local function selectItem(itemId: number)
	if state.Selected() == itemId then return end
	vide.batch(function()
		state.Selected(itemId)
		state.Look(Parts.CosmeticLookOf(state, itemId))
		stamp(state.SelectedAt)
	end)
end

-- Puts look number `look` of the picked piece on show; it is worn by the slab. False when it has no such look or it
-- is the one on show.
local function pickLook(look: number): boolean
	local item = PIECES[state.Selected()]
	if not item or state.Look() == look or look < 0 or look > #(item.Skins or {}) then return false end
	vide.batch(function()
		state.Look(look)
		stamp(state.LookAt)
	end)

	return true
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
	state.Pending(request)
	pendingItem = itemId
	pendingSlot = slot
end

local function unequip(itemId: number, slot: string)
	ask("Unequip", itemId, slot)
	ClientNetworkEquipment.Unequip.Fire(itemId)
end

local actions: Types.TEquipmentActions = {
	Filter = function(filter: Types.TFilter)
		if state.Filter() == filter then return end
		vide.batch(function()
			state.Filter(filter)
			stamp(state.FilterAt)
			if inFilter(filter, state.Selected()) then return end
			-- The slot's piece worn, or its first.
			local first = (EquipmentCore.BySlot[filter] or EquipmentCore.All)[1]
			local worn = state.Equipped()[filter]
			if worn or first then selectItem(worn or first.Id) end
		end)
	end,
	Select = selectItem,
	PickLook = function(look: number)
		pickLook(look)
	end,
	-- Each press is checked here first only to answer at once: the server checks it again.
	Press = function()
		local item = PIECES[state.Selected()]
		if state.Pending() or not item then return end
		if not state.Owned()[item.Id] then
			refuse()
			setHelpOpen(true)
			return
		end

		if state.Equipped()[item.Slot] == item.Id then
			unequip(item.Id, item.Slot)
		else
			ask("Equip", item.Id, item.Slot)
			ClientNetworkEquipment.Equip.Fire(item.Id)
		end
	end,
	ToggleCosmetic = function()
		local item = PIECES[state.Selected()]
		if state.Pending() or not item then return end
		local look = state.Look()
		local isCosmetic = Parts.IsCosmetic(state, item.Id, look)
		if not isCosmetic and not Parts.CanUseAsCosmetic(state, item.Id, look) then
			refuse()
			return
		end

		local slotNumber = table.find(EquipmentCore.SLOTS, item.Slot) or 0
		if isCosmetic then
			ask("Uncosmetic", item.Id, item.Slot)
			ClientNetworkEquipment.Cosmetic.Fire(slotNumber, 0, 0)
		else
			ask("Cosmetic", item.Id, item.Slot)
			ClientNetworkEquipment.Cosmetic.Fire(slotNumber, item.Id, look)
		end
	end,
	UnequipSlot = function(slot: string)
		local itemId = state.Equipped()[slot]
		if state.Pending() or not itemId then return end
		unequip(itemId, slot)
	end,
	ToggleSlot = function(slot: string)
		local slotNumber = table.find(EquipmentCore.SLOTS, slot :: any)
		if state.Pending() or not slotNumber then return end
		local isHidden = state.Hidden()[slot] == true
		ask(if isHidden then "Show" else "Hide", 0, slot)
		ClientNetworkEquipment.Show.Fire(slotNumber, isHidden)
	end,
	ToggleHelp = function()
		setHelpOpen(not state.IsHelpOpen())
	end,
	Stir = function(seconds: number)
		stir(UiClock.Now() + seconds)
	end,
}

-- The answer to whatever was pending, as a gesture on the piece and the slot it was about.
local function answer(
	owned: { [number]: boolean },
	equipped: { [string]: number },
	hidden: { [string]: boolean },
	cosmetics: { [string]: Types.TCosmetic },
	ownedLooks: { [number]: number }
)
	local pending = state.Pending()
	state.Pending(nil)
	local slot = pendingSlot
	local wasEquipped = state.Equipped()[slot]
	local wasHidden = state.Hidden()[slot] == true
	local wasCosmetic = state.Cosmetics()[slot]
	state.Owned(owned)
	state.Equipped(equipped)
	state.Hidden(hidden)
	state.Cosmetics(cosmetics)
	state.OwnedLooks(ownedLooks)
	if not pending then return end

	local cosmetic = cosmetics[slot]
	-- The piece is the slot's cosmetic now, and the slot looks different for it: a new look, or drawn again.
	local isLookPut = cosmetic ~= nil
		and cosmetic.Item == pendingItem
		and (wasHidden or not wasCosmetic or wasCosmetic.Item ~= cosmetic.Item or wasCosmetic.Look ~= cosmetic.Look)
	local isDone = (pending == "Equip" and equipped[slot] == pendingItem and wasEquipped ~= pendingItem)
		or (pending == "Unequip" and wasEquipped == pendingItem and equipped[slot] ~= pendingItem)
		or (pending == "Show" and wasHidden and not hidden[slot])
		or (pending == "Hide" and not wasHidden and hidden[slot] == true)
		or (pending == "Cosmetic" and isLookPut)
		or (pending == "Uncosmetic" and wasCosmetic ~= nil and cosmetic == nil)
	if not isDone then
		refuse()
		return
	end

	state.ChangedItem(pendingItem)
	state.ChangedSlot(slot)
	state.Change(pending)
	state.IsCosmeticFilled(pending == "Equip" and wasCosmetic == nil and cosmetic ~= nil)
	stamp(state.ChangedAt)
	local item = PIECES[pendingItem]
	if (pending == "Equip" or pending == "Cosmetic") and item then
		SoundsCore.PlayUINamed("UI.UpgradePick", PICK_SOUNDS[item.Rarity])
	else
		SoundsCore.PlayClick()
	end
end

-- Builds the page into the classes screen (its root is his 1920 x 1080, scaled), drawn only while on show or leaving.
function EquipmentController.BuildPage(): { Instance }
	return Screen.Build(state, actions)
end

-- The picked piece's slab (EQUIP / UNEQUIP), pressed from anywhere on the page (the pad's A).
function EquipmentController.Press()
	if not state.IsShown() then return end
	SoundsCore.PlayClick()
	actions.Press()
end

-- USE AS COSMETIC for the picked piece in the look on show, pressed from anywhere on the page (the pad's X).
function EquipmentController.ToggleCosmetic()
	if not state.IsShown() then return end
	SoundsCore.PlayClick()
	actions.ToggleCosmetic()
end

-- Whether the picked piece has a look besides its own.
function EquipmentController.HasLooks(): boolean
	local item = PIECES[state.Selected()]
	return item ~= nil and item.Skins ~= nil and #item.Skins > 0
end

-- The picked piece's look `by` on from the one on show, with a swatch's own click (the pad's L2 / R2, as on the
-- weapons screen).
function EquipmentController.StepLook(by: number)
	if not state.IsShown() then return end
	if pickLook(state.Look() + by) then SoundsCore.PlayClick() end
end

-- The picked piece's ? (where it comes from), from anywhere on the page (the pad's Y).
function EquipmentController.ToggleHelp()
	if not state.IsShown() then return end
	SoundsCore.PlayClick()
	actions.ToggleHelp()
end

-- The picked piece's name, its card's in the grid: where the pad's selection lands as the page comes up.
function EquipmentController.SelectedName(): string?
	local item = PIECES[state.Selected()]
	return if item then item.Name else nil
end

ServerNetworkEquipment.Sync.On(
	function(
		ownedIds: { number },
		ownedLookBits: { number },
		equippedIds: { number },
		cosmeticIds: { number },
		cosmeticLooks: { number },
		hiddenBits: number
	)
		local owned, ownedLooks = {}, {}
		for index, itemId in ownedIds do
			owned[itemId] = true
			ownedLooks[itemId] = ownedLookBits[index] or 0
		end
		local equipped, cosmetics, hidden = {}, {}, {}
		for index, slot in EquipmentCore.SLOTS do
			local itemId = equippedIds[index]
			if itemId and itemId ~= 0 then equipped[slot] = itemId end
			local cosmetic = cosmeticIds[index]
			if cosmetic and cosmetic ~= 0 then
				cosmetics[slot] = { Item = cosmetic, Look = cosmeticLooks[index] or 0 }
			end
			if bit32.btest(hiddenBits, bit32.lshift(1, index - 1)) then hidden[slot] = true end
		end

		vide.batch(function()
			answer(owned, equipped, hidden, cosmetics, ownedLooks)
		end)
	end
)

return Ignis.Register(EquipmentController)
