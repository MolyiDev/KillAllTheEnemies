--!nonstrict
-- What the equipment page's pieces share: the clock every piece's way in and out reads, the rarity colours (Theme's,
-- the classes'), the weapon list's badges and dim for what is not owned, and a piece's picture.
--
-- The page comes by a tab, so it never slides in. Its panels are the classes page's panels to the px, so they are up at
-- once over those, and only what is in them changes: its contents deal in, staged, as the classes page's dealt in. Its
-- stage fades in as the classes stage goes. It leaves by a tab the other way round (the panels gone at once, onto the
-- classes page dealing in again), or by the screen shutting, when it holds still and the classes screen takes it out
-- with everything else, one lift and one fade (ScreenMotion).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WeaponsParts = require(script.Parent.Parent.WeaponsController.Parts)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local PIECES = DataCore.Equipment.ById

local Parts = {}

Parts.Timing = table.freeze({
	-- A tab: the stage fades in over this long, the contents start dealing DEAL_DELAY in; the stage fades out over
	-- FADE_OUT. The classes page stays drawn under this page for COVER (its stage takes that long to go).
	FADE = 0.24,
	COVER = 0.24,
	FADE_OUT = 0.18,
	DEAL_DELAY = 0.08,
	-- The screen shutting: the page is drawn this long while the classes screen takes it out.
	CLOSE = ScreenMotion.LEAVE_SECONDS,
	-- The light crossing a piece as it lands.
	SHEEN = 0.6,
	-- Every gesture is over by now; past it the clock's ticks redraw none of them.
	SETTLED = 1.6,
})

-- A rarity's colour, word and whether its tag is lettered in ink: the classes'.
Parts.RARITIES = Theme.Rarities
-- Each slot's mark: its tab's, the info panel's header's, a receipt's line for a piece.
Parts.SLOT_GLYPHS = table.freeze({
	Head = EIcons.OpenHelmet,
	Torso = EIcons.Chestplate,
	Legs = EIcons.Greaves,
	Accessory = EIcons.Amulet,
})
-- The slot tabs, in the order they stand.
Parts.FILTERS = table.freeze({ "All", "Head", "Torso", "Legs", "Accessory" } :: { Types.TFilter })
-- A piece not owned yet, drawn dim as a gun not owned is.
Parts.LOCKED_TINT = WeaponsParts.LOCKED_TINT
Parts.LOCKED_TRANSPARENCY = WeaponsParts.LOCKED_TRANSPARENCY
Parts.EdgeOf = WeaponsParts.EdgeOf
Parts.Badge = WeaponsParts.Badge
Parts.Ring = WeaponsParts.Ring
-- One swatch a look, as many as the piece with the most has.
Parts.MAX_LOOKS = EquipmentCore.MOST_LOOKS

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

-- Whether the page is drawn at all: on show, or still leaving.
function Parts.IsDrawn(state: Types.TEquipmentState): () -> boolean
	return derive(function(): boolean
		if state.IsShown() then return true end
		return state.Now() - state.ShownAt() < math.max(Parts.Timing.FADE_OUT, Parts.Timing.CLOSE)
	end)
end

-- Whether the panels are up: at once on a tab, and while the screen sends them off sliding.
function Parts.ArePanelsUp(state: Types.TEquipmentState): () -> boolean
	return derive(function(): boolean
		return state.IsShown() or state.IsByScreen()
	end)
end

-- 0 gone to 1 solid: the stage's fade, `delay` after the page is shown by a tab; solid while the screen sends it off.
function Parts.Shown(state: Types.TEquipmentState, delay: number?): () -> number
	return derive(function(): number
		local now, at = state.Now(), state.ShownAt()
		if state.IsShown() then return Motion.Out(Progress(now, at, Parts.Timing.FADE, delay)) end
		if state.IsByScreen() then return 1 end
		return 1 - Progress(now, at, Parts.Timing.FADE_OUT)
	end)
end

-- 0 to 1: a piece of a panel's contents coming in `delay` after the page comes up, over `seconds`, and again from the
-- moment `again` stamps if it is given. 1 while the page goes: it leaves with its panel.
function Parts.Dealt(state: Types.TEquipmentState, delay: number, seconds: number, again: (() -> number)?): () -> number
	return derive(function(): number
		if not state.IsShown() then return 1 end
		local now = state.Now()
		local opened = Progress(now, state.ShownAt(), seconds, Parts.Timing.DEAL_DELAY + delay)
		local redealt = if again then Progress(now, again(), seconds, delay) else 1
		return math.min(opened, redealt)
	end)
end

-- The light crossing a piece as it lands, `delay` after the page comes up: 0 to 1, and 1 at rest.
function Parts.Landing(state: Types.TEquipmentState, delay: number): () -> number
	return derive(function(): number
		if not state.IsShown() then return 1 end
		return Progress(state.Now(), state.ShownAt(), Parts.Timing.SHEEN, Parts.Timing.DEAL_DELAY + delay)
	end)
end

-- A piece of equipment's own model, seen as worn (GunPicture.FromEquipment). `spec` is GunPicture.Build's; `look` is
-- the look it is drawn in (EquipmentCore.Look), its own without one.
function Parts.Picture(itemId: () -> number, spec: { [any]: any }, props: { [any]: any }, look: (() -> number)?): Frame
	return GunPicture.Build(function()
		return GunPicture.FromEquipment(itemId(), if look then look() else 0)
	end, spec, props)
end

-- Whether the player owns piece `itemId`'s look number `look` (0, its own, with the piece). Reads a vide source.
function Parts.OwnsLook(state: Types.TEquipmentState, itemId: number, look: number): boolean
	if look == 0 then return true end
	return bit32.btest(state.OwnedLooks()[itemId] or 0, bit32.lshift(1, look - 1))
end

-- Whether piece `itemId` in look `look` can go on its slot as a cosmetic: both owned, and a piece in the slot (a
-- cosmetic only dresses a piece worn). Reads vide sources.
function Parts.CanUseAsCosmetic(state: Types.TEquipmentState, itemId: number, look: number): boolean
	local item = PIECES[itemId]
	if not item or state.Equipped()[item.Slot] == nil then return false end
	return state.Owned()[itemId] == true and Parts.OwnsLook(state, itemId, look)
end

-- Slot `slot`'s cosmetic as a piece Id and its look, (0, 0) for none. Reads a vide source.
function Parts.CosmeticOf(state: Types.TEquipmentState, slot: string): (number, number)
	local cosmetic = state.Cosmetics()[slot]
	if not cosmetic then return 0, 0 end
	return cosmetic.Item, cosmetic.Look
end

-- What slot `slot` is drawn as on the avatar, a piece Id and its look: (0, 0) bare, its cosmetic, else the piece it
-- holds in its own look (EquipmentCore.DrawnOf). Reads vide sources.
function Parts.DrawnOf(state: Types.TEquipmentState, slot: string): (number, number)
	if state.Hidden()[slot] then return 0, 0 end
	local itemId, look = Parts.CosmeticOf(state, slot)
	if itemId ~= 0 then return itemId, look end
	return state.Equipped()[slot] or 0, 0
end

-- The look piece `itemId` is shown in where it stands alone (its card, the info panel as it is picked): the look its
-- slot wears it in as a cosmetic, else its own. Reads a vide source.
function Parts.CosmeticLookOf(state: Types.TEquipmentState, itemId: number): number
	local item = PIECES[itemId]
	if not item then return 0 end
	local cosmetic, look = Parts.CosmeticOf(state, item.Slot)
	return if cosmetic == itemId then look else 0
end

-- Whether piece `itemId` in look `look` is its slot's cosmetic. Reads a vide source.
function Parts.IsCosmetic(state: Types.TEquipmentState, itemId: number, look: number): boolean
	local item = PIECES[itemId]
	if not item then return false end
	local cosmetic, cosmeticLook = Parts.CosmeticOf(state, item.Slot)
	return cosmetic == itemId and cosmeticLook == look
end

-- A colour toward black: `share` of it kept.
function Parts.Shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

return Parts
