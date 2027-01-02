--!nonstrict
-- What the equipment pages' pieces share (EQUIPMENT's and the locker's): the clock every piece's way in and out reads,
-- the rarity colours (Theme's, the classes'), the weapon list's badges and dim for what is not owned, a piece's or a
-- look's picture as it is painted, and what is owned and worn.
--
-- The page comes by a tab, so it never slides in. Its panels are the classes page's panels to the px, so they are up at
-- once over those, and only what is in them changes: its contents deal in, staged, as the classes page's dealt in. Its
-- stage fades in as the classes stage goes. It leaves by a tab the other way round (the panels gone at once, onto the
-- classes page dealing in again), or by the screen shutting, when it holds still and the classes screen takes it out
-- with everything else, one lift and one fade (ScreenMotion).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local auraPaint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.auraPaint)
local lookPaint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.lookPaint)
local WeaponsParts = require(script.Parent.Parent.WeaponsController.Parts)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local PIECES = DataCore.Equipment.ById

-- The NEW ribbon's reach from its corner, its thickness and its word (UI/Ribbon).
local NEW = table.freeze({ ALONG = 62, THICKNESS = 22, TEXT = 20 })

local Parts = {}

-- What a hidden panel's clock reads (WhileOn): far past any stamp, so every gesture worked out from it is over.
local HIDDEN_NOW = 1e9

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
	-- A page tab's own panels between EQUIPMENT and COSMETICS (and COSMETICS' to CLASSES): the old ones lift off and
	-- fade over MODE_OUT, the new ones drop in MODE_DROP px and fade in over MODE_IN, MODE_DELAY after the swap.
	MODE_OUT = ScreenMotion.Timing.OUT,
	MODE_IN = ScreenMotion.Timing.IN,
	MODE_DELAY = 0.08,
	MODE_DROP = ScreenMotion.Timing.DROP,
	MODE_LIFT = ScreenMotion.Timing.LIFT,
})

-- A rarity's colour, word and whether its tag is lettered in ink: the classes'.
Parts.RARITIES = Theme.Rarities
-- Each equipment slot's and look place's mark: a tab's, the info panel's header's, a receipt's line.
Parts.SLOT_GLYPHS = table.freeze({
	Head = EIcons.OpenHelmet,
	Torso = EIcons.Chestplate,
	Legs = EIcons.Greaves,
	Accessory = EIcons.Amulet,
	Extra = EIcons.Amulet,
	Aura = EIcons.Soul,
	Movement = EIcons.Footprints,
})
-- EQUIPMENT's filter tabs, in the order they stand.
Parts.FILTERS = table.freeze({ "All", "Head", "Torso", "Legs", "Accessory" } :: { Types.TFilter })
-- A piece not owned yet, drawn dim as a gun not owned is.
Parts.LOCKED_TINT = WeaponsParts.LOCKED_TINT
Parts.LOCKED_TRANSPARENCY = WeaponsParts.LOCKED_TRANSPARENCY
Parts.EdgeOf = WeaponsParts.EdgeOf
Parts.Badge = WeaponsParts.Badge
Parts.Ring = WeaponsParts.Ring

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

-- `state` for what is drawn only while `isOn` (a page tab's panels, one of the locker's sections or grids): the same
-- sources, but its clock (Now) reads HIDDEN_NOW while `isOn` is false. Every gesture is worked out from the clock
-- against the screen's stamps, which every tab change stamps: on the shared clock each hidden grid dealt itself in
-- again where nobody saw it, every UIScale it wrote re-capping every label and re-snapping every stroke under it
-- (performance/18). At HIDDEN_NOW every gesture is over, so a hidden panel writes nothing and its fade is 0.
function Parts.WhileOn(state: Types.TEquipmentState, isOn: () -> boolean): Types.TEquipmentState
	local own = table.clone(state)
	own.Now = derive(function(): number
		return if isOn() then state.Now() else HIDDEN_NOW
	end) :: any

	return own
end

-- `state` for page tab `mode`'s own panels (WhileOn), and whether they are drawn: by ModeShown's rule, or with their
-- tab up before they fade in.
function Parts.ForMode(state: Types.TEquipmentState, mode: Types.TMode): (Types.TEquipmentState, () -> boolean)
	local arePanelsUp = Parts.ArePanelsUp(state)
	local fade = Parts.ModeShown(state, mode)
	local isDrawn = derive(function(): boolean
		if not arePanelsUp() then return false end
		return fade() > 0 or (state.IsShown() and state.Mode() == mode)
	end)

	return Parts.WhileOn(state, isDrawn), isDrawn
end

-- Whether a look `isAmong` accepts is owned and not shown yet: what a tab, a rail card or a filter wears "!" for. Reads a
-- vide source.
function Parts.HasUnseen(state: Types.TEquipmentState, isAmong: (EquipmentCore.TLook) -> boolean): boolean
	for lookId in state.Unseen() do
		local look = EquipmentCore.LookById[lookId]
		if look and isAmong(look) then return true end
	end

	return false
end

-- Whether look `lookId`'s card wears NEW: not shown yet, or shown since the screen came up. Reads vide sources.
function Parts.IsNew(state: Types.TEquipmentState, lookId: number): boolean
	return state.Unseen()[lookId] == true or state.SeenNow()[lookId] == true
end

-- Whether look `lookId`'s card is dealt before the rest: new, or GOOBER's gift while he waits for it to be put on (left half way,
-- it is NEW no more, and far down the grid). Reads vide sources.
function Parts.IsDealtFirst(state: Types.TEquipmentState, lookId: number): boolean
	if Parts.IsNew(state, lookId) then return true end
	return state.GuideStage() == EquipmentCore.EGuide.Prize
		and EquipmentCore.LookById[lookId].Name == EquipmentCore.LESSON_PRIZE
end

-- NEW across a card's top left corner, on every grid alike, for a card's children. Built the first time it is shown: it is
-- some fifteen objects, and hardly a card ever wears it.
function Parts.NewRibbon(isShown: () -> boolean): () -> any
	return vide.show(Kept.Opened(isShown), function(): Frame
		return Ribbon.Build({
			Corner = "TopLeft",
			Text = "NEW",
			Color = Palette.Pink,
			IsShown = isShown,
			Along = NEW.ALONG,
			Thickness = NEW.THICKNESS,
			TextSize = NEW.TEXT,
			CallOrder = 1,
			ZIndex = 7,
		})
	end)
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

-- 0 to 1: how much of page tab `mode`'s own panels shows (EQUIPMENT's grid, info and WEARING; the locker's), and px to
-- add to their Y. Up by its tab or the screen, they drop in and fade; gone to the other tab, or COSMETICS' to CLASSES,
-- they lift off and fade. EQUIPMENT from or to CLASSES is at once: those panels are the classes page's to the px, and
-- the screen shutting takes them with everything else. Reads vide sources.
function Parts.ModeShown(state: Types.TEquipmentState, mode: Types.TMode): (() -> number, () -> number)
	local timing = Parts.Timing
	local isUp = function(): boolean
		return state.IsShown() and state.Mode() == mode
	end
	local shown = derive(function(): number
		local now, modeAt, shownAt = state.Now(), state.ModeAt(), state.ShownAt()
		if isUp() then
			if mode == "Equipment" and shownAt >= modeAt then return 1 end
			return Motion.Out(Progress(now, math.max(modeAt, shownAt), timing.MODE_IN, timing.MODE_DELAY))
		end
		if state.IsShown() then return 1 - Progress(now, modeAt, timing.MODE_OUT) end
		if state.Mode() ~= mode then return 0 end
		if state.IsByScreen() then return 1 end
		if mode == "Equipment" then return 0 end
		return 1 - Progress(now, shownAt, timing.MODE_OUT)
	end)
	local drop = derive(function(): number
		local now, modeAt, shownAt = state.Now(), state.ModeAt(), state.ShownAt()
		if isUp() then
			if mode == "Equipment" and shownAt >= modeAt then return 0 end
			local into = Progress(now, math.max(modeAt, shownAt), timing.MODE_IN, timing.MODE_DELAY)
			return -math.round(timing.MODE_DROP * (1 - Motion.Decelerate(into)))
		end
		if state.IsByScreen() and not state.IsShown() then return 0 end
		local from = if state.IsShown() then modeAt else shownAt
		return -math.round(timing.MODE_LIFT * Motion.Accelerate(Progress(now, from, timing.MODE_OUT)))
	end)

	return shown, drop
end

-- `children` in a CanvasGroup faded by `shown` (Parts.ModeShown's), drawn `margin` px past its parent on every side
-- (a glow, a bracket at a press), filling the parent: a page tab's panel fades whole, as the weapons screen's do.
function Parts.FadeGroup(shown: () -> number, margin: number, children: { any }): CanvasGroup
	return create("CanvasGroup")({
		Name = "Fade",
		Position = UDim2.fromOffset(-margin, -margin),
		Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return 1 - shown()
		end,
		create("Frame")({
			Name = "Inside",
			Position = UDim2.fromOffset(margin, margin),
			Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
			BackgroundTransparency = 1,
			children,
		}),
	}) :: CanvasGroup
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

-- When the contents last came in: the page coming up, or its other tab picked.
function Parts.DealtAt(state: Types.TEquipmentState): number
	return math.max(state.ShownAt(), state.ModeAt())
end

-- 0 to 1: a piece of a panel's contents coming in `delay` after the page comes up (or its other tab is picked), over
-- `seconds`, and again from the moment `again` stamps if it is given. 1 while the page goes: it leaves with its panel.
-- `isComing` false (one out of its window as it comes in): 1 at once, reading no clock.
function Parts.Dealt(
	state: Types.TEquipmentState,
	delay: number,
	seconds: number,
	again: (() -> number)?,
	isComing: (() -> boolean)?
): () -> number
	return derive(function(): number
		if not state.IsShown() then return 1 end
		if isComing and not isComing() then return 1 end
		local now = state.Now()
		local opened = Progress(now, Parts.DealtAt(state), seconds, Parts.Timing.DEAL_DELAY + delay)
		local redealt = if again then Progress(now, again(), seconds, delay) else 1
		return math.min(opened, redealt)
	end)
end

-- The light crossing a piece as it lands, `delay` after the page comes up: 0 to 1, and 1 at rest.
function Parts.Landing(state: Types.TEquipmentState, delay: number): () -> number
	return derive(function(): number
		if not state.IsShown() then return 1 end
		return Progress(state.Now(), Parts.DealtAt(state), Parts.Timing.SHEEN, Parts.Timing.DEAL_DELAY + delay)
	end)
end

-- The aura `look` draws (TCosmetic.Aura), nil for a look with a model.
local function auraOf(look: EquipmentCore.TLook): TData.TAuraKind?
	return if look.Cosmetic then look.Cosmetic.Aura else nil
end

-- The picture a look has in its model's place (an aura's, TCosmetic.Picture), nil for one drawn as its model.
function Parts.IconOf(lookId: number): string?
	local look = EquipmentCore.LookById[lookId]
	local cosmetic = if look then look.Cosmetic else nil
	return if cosmetic then cosmetic.Picture else nil
end

-- A piece's or a look's picture in a square box: its render (GunPicture.Look), an aura's or a movement's picture
-- (TCosmetic.Picture) over the same box, or, while `spec.Paint` (Parts.PaintOf) paints a model look, the model itself,
-- live and painted (GunPicture.Build, framed as the render was). Only a worn look keeps a paint (EquipmentCore.Wear),
-- so a screen draws at most a live picture a worn slot. `spec`: Tint and Transparency (sources or values) for every
-- kind, the rest Build's for the live one (Yaw turns only it). An aura whose first colour slot is painted shows its
-- white picture (TCosmetic.PaintPicture) in that paint's top colour.
function Parts.Picture(id: () -> number, spec: { [any]: any }, props: { [any]: any }): Frame
	local tint, transparency = spec.Tint, spec.Transparency
	-- Worked out once for the picture and the model both.
	local painted = if spec.Paint then derive(spec.Paint) else nil
	-- A painted aura's white picture and the colour it is drawn in; nil for its own picture.
	local function whitePicture(): (string?, Color3?)
		local wanted = if painted then painted() else nil
		if not wanted or not wanted.Aura then return nil, nil end
		local picture = wanted.Look.Cosmetic.PaintPicture
		local first = wanted.Paints[1]
		local color = if first then first.Top else nil
		if not picture or not color then return nil, nil end
		return picture, color
	end
	-- A model look's paint, for its live picture: nil draws its render.
	local modelPaint = derive(function()
		local wanted = if painted then painted() else nil
		return if wanted and not wanted.Aura then wanted else nil
	end)
	local isLive = derive(function()
		return modelPaint() ~= nil
	end)
	local icon = Components.Picture(function()
		return whitePicture() or Parts.IconOf(id())
	end, {
		Name = "Aura",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ImageColor3 = function()
			local color = if type(tint) == "function" then tint() else tint or Palette.White
			local _, own = whitePicture()
			if not own then return color end
			return Color3.new(color.R * own.R, color.G * own.G, color.B * own.B)
		end,
		ImageTransparency = function()
			if type(transparency) == "function" then return transparency() end
			return transparency or 0
		end,
		Visible = function()
			return Parts.IconOf(id()) ~= nil
		end,
		ZIndex = 5,
	})
	local modelSpec = table.clone(spec)
	modelSpec.Paint = modelPaint

	return create("Frame")({
		BackgroundTransparency = 1,
		props,
		icon,
		GunPicture.Look(id, { Tint = tint, Transparency = transparency }, {
			Name = "Still",
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return not isLive()
			end,
		}),
		vide.show(isLive, function()
			return GunPicture.Build(function()
				return GunPicture.FromEquipment(id())
			end, modelSpec, { Name = "Live", Size = UDim2.fromScale(1, 1) })
		end),
	}) :: Frame
end

-- Whether the player owns piece `id`, or look `id` with `isLook`: a piece's look with the piece, a cosmetic once given.
-- Reads vide sources.
function Parts.IsOwned(state: Types.TEquipmentState, id: number, isLook: boolean): boolean
	if not isLook then return state.Owned()[id] == true end
	local look = EquipmentCore.LookById[id]
	if not look then return false end
	if look.Piece then return state.Owned()[look.Piece.Id] == true end
	return state.OwnedLooks()[id] == true
end

-- Whether piece `id` is in equipment slot `slot`. Reads a vide source.
function Parts.IsWorn(state: Types.TEquipmentState, id: number, slot: string): boolean
	return state.Equipped()[slot] == id
end

-- The colour the stage's art and floor are lit in: on EQUIPMENT the picked piece's rarity, on COSMETICS the look the
-- hand is on, else the one in the picked slot; grey for nothing. Reads vide sources.
function Parts.Accent(state: Types.TEquipmentState): Color3
	local subject: any = nil
	if state.Mode() == "Cosmetics" then
		subject = EquipmentCore.LookById[state.Picked()]
			or EquipmentCore.LookById[state.Dress().Slots[state.Slot()] or 0]
	else
		subject = PIECES[state.Selected()]
	end

	return if subject then Parts.RARITIES[subject.Rarity].Accent else Palette.Grey
end

-- Whether `subject` (a piece, or a look: EquipmentCore.TLook) is switched off live: not dropped, sold, put on, counted nor
-- drawn. What a player owns of it they keep. Reads a vide source.
function Parts.IsOff(subject: any): boolean
	if subject.Cosmetic then return not Switched.IsOn("Cosmetics", subject.Cosmetic.Name) end
	local piece = subject.Piece or subject
	return not Switched.IsOn("Equipment", piece.Name)
end

-- Whether offer `name` is over for the player (ShopController.IsStarterOver): written by EquipmentController, as
-- ShopController, which knows it, requires this module.
Parts.IsOfferOver = function(_name: string): boolean
	return false
end

-- The offer only a bundle is the way to `subject` by, or nil: a piece (or a piece's look, EquipmentCore.TLook) no boss
-- drops, or a cosmetic (or a cosmetic's look). Nil too once the offer is over: nothing here sells it any more.
function Parts.BundleOf(subject: any): ShopCore.TOffer?
	local cosmetic = subject.Cosmetic
	if cosmetic then return ShopCore.CosmeticBundleOf(cosmetic.Name) end
	local piece = subject.Piece or subject
	local offer = ShopCore.PieceBundleOf(piece.Name)
	return if offer and not Parts.IsOfferOver(offer.Name) then offer else nil
end

-- Whether `subject` comes only with a bundle not made on Roblox yet (ShopCore.IsHeldBack): listed for who has it alone.
function Parts.IsHeldBack(subject: any): boolean
	return ShopCore.IsHeldBack(Parts.BundleOf(subject))
end

-- Whether `look` (EquipmentCore.TLook) can be repainted here: it has colour slots and a paint map, or is an aura
-- auraPaint knows.
function Parts.CanPaint(look: EquipmentCore.TLook?): boolean
	if not look or #EquipmentCore.ColorSlotsOf(look) == 0 then return false end
	local aura = auraOf(look)
	if aura then return auraPaint.CanPaint(aura) end
	return lookPaint.CanPaint(look.ModelName)
end

-- Colour slot `slot` of `look` under `paints`: its top colour and its bottom (nil for a flat one); the slot's own colour
-- where it is unpainted.
function Parts.SlotColors(look: EquipmentCore.TLook, slot: number, paints: { ColorsCore.TPaint }): (Color3, Color3?)
	local aura = auraOf(look)
	if aura then return auraPaint.SlotColors(aura, slot, paints) end
	return lookPaint.SlotColors(look.ModelName, slot, paints)
end

-- The colour colour slot `slot` of `look` reads as unpainted.
function Parts.OwnColor(look: EquipmentCore.TLook, slot: number): Color3
	return (Parts.SlotColors(look, slot, table.create(slot, ColorsCore.OWN)))
end

-- Whether `dress` paints a look it wears past its own colours, which needs the STYLE pass (without it, a try-on).
function Parts.NeedsPass(dress: EquipmentCore.TDress): boolean
	for lookId, paints in dress.Paints do
		if EquipmentCore.SlotWith(dress.Slots, lookId) and not ColorsCore.IsAllOwn(paints) then return true end
	end

	return false
end

-- Whether `dress` moves a look it wears off its rest (ADJUST), which needs the STYLE pass (without it, a try-on).
function Parts.NeedsPassToMove(dress: EquipmentCore.TDress): boolean
	for lookId, values in dress.Adjusts do
		if EquipmentCore.SlotWith(dress.Slots, lookId) and not EquipmentCore.IsAtRest(values) then return true end
	end

	return false
end

-- Whether `paints` on look `lookId` are kept already: as worn (`saved`) or in an outfit (`outfits`).
local function isKeptPaint(
	lookId: number,
	paints: { ColorsCore.TPaint },
	saved: { [number]: { ColorsCore.TPaint } },
	outfits: { [number]: EquipmentCore.TDress }
): boolean
	local worn = saved[lookId]
	if worn and ColorsCore.SamePaints(paints, worn) then return true end
	for _, outfit in outfits do
		local inOutfit = outfit.Paints[lookId]
		if inOutfit and ColorsCore.SamePaints(paints, inOutfit) then return true end
	end

	return false
end

-- Whether `dress` paints a look it wears past its own colours and past the paint kept for it (`saved`: each look's
-- paints as worn; `outfits`: the saved outfits'): what only the STYLE pass or its trial may send (without either, a
-- try-on). Paint kept from a trial that is over goes back as it is, so it never stops the rest of the locker or an
-- outfit from being worn (EquipmentCore.IsKeptPaint).
function Parts.AddsPaint(
	dress: EquipmentCore.TDress,
	saved: { [number]: { ColorsCore.TPaint } },
	outfits: { [number]: EquipmentCore.TDress }
): boolean
	for lookId, paints in dress.Paints do
		if not EquipmentCore.SlotWith(dress.Slots, lookId) or ColorsCore.IsAllOwn(paints) then continue end
		if not isKeptPaint(lookId, paints, saved, outfits) then return true end
	end

	return false
end

-- Whether ADJUST's `values` on look `lookId` are kept already: as worn (`saved`) or in an outfit (`outfits`).
local function isKeptAdjust(
	lookId: number,
	values: { number },
	saved: { [number]: { number } },
	outfits: { [number]: EquipmentCore.TDress }
): boolean
	if EquipmentCore.SameAdjust(values, saved[lookId]) then return true end
	for _, outfit in outfits do
		local inOutfit = outfit.Adjusts[lookId]
		if inOutfit and EquipmentCore.SameAdjust(values, inOutfit) then return true end
	end

	return false
end

-- Whether `dress` moves a look it wears off its rest and off what is kept for it (`saved`, `outfits`): as AddsPaint, what
-- only the STYLE pass or its trial may send (EquipmentCore.IsKeptAdjust).
function Parts.AddsAdjust(
	dress: EquipmentCore.TDress,
	saved: { [number]: { number } },
	outfits: { [number]: EquipmentCore.TDress }
): boolean
	for lookId, values in dress.Adjusts do
		if not EquipmentCore.SlotWith(dress.Slots, lookId) or EquipmentCore.IsAtRest(values) then continue end
		if not isKeptAdjust(lookId, values, saved, outfits) then return true end
	end

	return false
end

-- A Parts.Picture spec's Paint for look `lookId` painted as `paints` says (sources; `paints` may answer nil for its own
-- colours): GunPicture's { Model, Paints } for a model, { Aura, Look, Paints } for an aura (Parts.Picture's own), nil
-- for one drawn in its own colours.
function Parts.PaintOf(lookId: () -> number, paints: (number) -> { ColorsCore.TPaint }?): () -> any
	return function()
		local look = EquipmentCore.LookById[lookId()]
		if not look or not Parts.CanPaint(look) then return nil end
		local wanted = paints(look.Id)
		if not wanted or ColorsCore.IsAllOwn(wanted) then return nil end
		local aura = auraOf(look)
		if aura then return { Aura = aura, Look = look, Paints = wanted } end
		return { Model = look.ModelName, Paints = wanted }
	end
end

-- A chip of `color` (a source): a gloss sample with no inset line (FlatSlab's), made again only when the colour
-- changes.
function Parts.Chip(color: () -> Color3, props: { [any]: any }): () -> Instance
	return derive(function()
		local face = color()
		return vide.untrack(function()
			return Components.FlatSlab({ Face = face }, props)
		end)
	end)
end

-- A colour toward black: `share` of it kept.
function Parts.Shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

return Parts
