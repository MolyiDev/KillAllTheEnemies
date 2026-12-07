--!nonstrict
-- What the equipment page's pieces share: the clock every piece's way in and out reads, the rarity colours (Theme's,
-- the classes'), the weapon list's badges and dim for what is not owned, a piece's or a look's picture, and what is
-- picked, owned and worn on either tab (EQUIPMENT's pieces, COSMETICS' looks) and painted (COLORS).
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
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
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
	-- RANDOM's roll: its steps' gaps grow from ROLL_FIRST to ROLL_LAST over ROLL_STEPS, each colour slot stopping a
	-- step after the one before it, the last on the last step.
	ROLL_STEPS = 10,
	ROLL_FIRST = 0.05,
	ROLL_LAST = 0.2,
})

-- A rarity's colour, word and whether its tag is lettered in ink: the classes'.
Parts.RARITIES = Theme.Rarities
-- Each slot's mark: its tab's, the info panel's header's, a receipt's line for a piece.
Parts.SLOT_GLYPHS = table.freeze({
	Head = EIcons.OpenHelmet,
	Torso = EIcons.Chestplate,
	Legs = EIcons.Greaves,
	Accessory = EIcons.Amulet,
	-- A stand-in until slot_aura is rendered (Assets/ui/rendered/STYLE.md).
	Aura = EIcons.Soul,
})
-- Every slot tab, in the order they stand; each tab's own (EQUIPMENT has no Aura: no piece fills it).
Parts.FILTERS = table.freeze({ "All", "Head", "Torso", "Legs", "Accessory", "Aura" } :: { Types.TFilter })
Parts.FILTERS_OF = table.freeze({
	Equipment = table.freeze({ "All", "Head", "Torso", "Legs", "Accessory" } :: { Types.TFilter }),
	Cosmetics = Parts.FILTERS,
} :: { [Types.TMode]: { Types.TFilter } })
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

-- When the contents last came in: the page coming up, or its other tab picked.
function Parts.DealtAt(state: Types.TEquipmentState): number
	return math.max(state.ShownAt(), state.ModeAt())
end

-- 0 to 1: a piece of a panel's contents coming in `delay` after the page comes up (or its other tab is picked), over
-- `seconds`, and again from the moment `again` stamps if it is given. 1 while the page goes: it leaves with its panel.
function Parts.Dealt(state: Types.TEquipmentState, delay: number, seconds: number, again: (() -> number)?): () -> number
	return derive(function(): number
		if not state.IsShown() then return 1 end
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

-- A piece's or a look's model, seen as worn (GunPicture.FromEquipment: a piece's Id is its own look's), or an aura's
-- picture over the same box. `spec` is GunPicture.Build's; an aura's picture takes its Tint and Transparency, and its
-- Paint (Parts.PaintOf): an aura painted a swatch in its first colour slot shows its white picture
-- (TCosmetic.PaintPicture) in that swatch.
function Parts.Picture(id: () -> number, spec: { [any]: any }, props: { [any]: any }): Frame
	local tint, transparency = spec.Tint, spec.Transparency
	-- Worked out once for the picture and the model both.
	local painted = if spec.Paint then derive(spec.Paint) else nil
	-- A painted aura's white picture and the colour it is drawn in; nil for its own picture.
	local function whitePicture(): (string?, Color3?)
		local wanted = if painted then painted() else nil
		if not wanted or not wanted.Aura then return nil, nil end
		local picture = wanted.Look.Cosmetic.PaintPicture
		local swatch = ColorsCore.SWATCHES[wanted.Picks[1] or ColorsCore.ORIGINAL]
		if not picture or not swatch then return nil, nil end
		return picture, swatch.Color
	end
	local icon = Components.Picture(function()
		return whitePicture() or Parts.IconOf(id()) or EIcons.Soul
	end, {
		Name = "Aura",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.86),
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

	-- An aura's paint is the picture's alone: GunPicture paints models.
	local modelSpec = table.clone(spec)
	if painted then
		modelSpec.Paint = function()
			local wanted = painted()
			return if wanted and not wanted.Aura then wanted else nil
		end
	end

	return GunPicture.Build(function()
		return GunPicture.FromEquipment(id())
	end, modelSpec, { props, icon })
end

-- Whether the page is on COSMETICS. Reads a vide source.
function Parts.IsLooks(state: Types.TEquipmentState): boolean
	return state.Mode() == "Cosmetics"
end

-- What the info panel is on: a piece's record (EQUIPMENT) or a look's (COSMETICS, EquipmentCore.TLook). Both have
-- Id, Name, Slot and Rarity; only a piece has Stats. Reads vide sources.
function Parts.Subject(state: Types.TEquipmentState): any
	if Parts.IsLooks(state) then return EquipmentCore.LookById[state.SelectedLook()] end
	return PIECES[state.Selected()]
end

-- Whether the player owns piece `id`, or look `id` with `isLook` (a piece's with the piece). Reads vide sources.
function Parts.IsOwned(state: Types.TEquipmentState, id: number, isLook: boolean): boolean
	if not isLook then return state.Owned()[id] == true end
	local look = EquipmentCore.LookById[id]
	if not look then return false end
	if look.Piece then return state.Owned()[look.Piece.Id] == true end
	return state.OwnedLooks()[id] == true
end

-- The look Id slot `slot` is set to, 0 for none. Reads a vide source.
function Parts.LookOf(state: Types.TEquipmentState, slot: string): number
	return state.Looks()[slot] or 0
end

-- What slot `slot` is drawn as on the avatar, a look Id: 0 bare, its look, else the piece it holds (a piece's Id is
-- its own look's; EquipmentCore.DrawnOf). Reads vide sources.
function Parts.DrawnOf(state: Types.TEquipmentState, slot: string): number
	if state.Hidden()[slot] then return 0 end
	return Parts.UnhiddenOf(state, slot)
end

-- What slot `slot` would be drawn as if it were not drawn bare: its look, else the piece it holds, 0 for none. Reads
-- vide sources.
function Parts.UnhiddenOf(state: Types.TEquipmentState, slot: string): number
	local lookId = Parts.LookOf(state, slot)
	if lookId ~= 0 then return lookId end
	return state.Equipped()[slot] or 0
end

-- Whether piece `id` is in slot `slot`, or with `isLook` look `id` is what the slot is drawn as on the avatar: a look
-- set on a slot drawn bare is not worn, and the piece a slot holds is, drawn as itself with no look set. Reads vide
-- sources.
function Parts.IsWorn(state: Types.TEquipmentState, id: number, slot: string, isLook: boolean): boolean
	if isLook then return Parts.DrawnOf(state, slot) == id end
	return state.Equipped()[slot] == id
end

-- Whether look `id` is slot `slot`'s look worn over what the slot holds (EquipmentCore.IsOverlaid), and drawn: a slot
-- drawn bare shows neither. Reads vide sources.
function Parts.IsOverlaid(state: Types.TEquipmentState, id: number, slot: string): boolean
	return state.Looks()[slot] == id and state.Overlaid()[slot] == true and not state.Hidden()[slot]
end

-- The look Id drawn under slot `slot`'s overlaid look: the piece it holds (EquipmentCore.DrawnUnder), 0 for none or
-- when the look is that piece's own. A piece's look Id is its Id. Reads vide sources.
function Parts.DrawnUnder(state: Types.TEquipmentState, slot: string): number
	if state.Hidden()[slot] or not state.Overlaid()[slot] then return 0 end
	local held = state.Equipped()[slot] or 0
	return if held == Parts.LookOf(state, slot) then 0 else held
end

-- The offer only a bundle is the way to `subject` (Parts.Subject) by, or nil: a piece no boss drops, or a cosmetic.
function Parts.BundleOf(subject: any): ShopCore.TOffer?
	local cosmetic = subject.Cosmetic
	if cosmetic then return ShopCore.CosmeticBundleOf(cosmetic.Name) end
	local piece = subject.Piece or subject
	return ShopCore.PieceBundleOf(piece.Name)
end

-- What a swatch is called on the screen: its name, or OWN COLOR for a slot's own.
function Parts.SwatchName(swatch: number): string
	local found = ColorsCore.SWATCHES[swatch]
	return if found then string.upper(found.Name) else "OWN COLOR"
end

-- Whether `look` (EquipmentCore.TLook) can be repainted here: it has colour slots and a paint map, or is an aura
-- auraPaint knows.
function Parts.CanPaint(look: EquipmentCore.TLook?): boolean
	if not look or #EquipmentCore.ColorSlotsOf(look) == 0 then return false end
	local aura = auraOf(look)
	if aura then return auraPaint.CanPaint(aura) end
	return lookPaint.CanPaint(look.ModelName)
end

-- The look the COSMETICS tab is on, which COLORS paints. Reads vide sources.
function Parts.PaintedLook(state: Types.TEquipmentState): EquipmentCore.TLook?
	return EquipmentCore.LookById[state.SelectedLook()]
end

-- The swatches look `lookId` is saved in, a swatch a colour slot (ColorsCore.ORIGINAL for its own). Reads a vide
-- source.
function Parts.SavedPaint(state: Types.TEquipmentState, lookId: number): { number }
	local saved = state.Paints()[lookId]
	if saved then return saved end
	local look = EquipmentCore.LookById[lookId]
	return table.create(if look then #EquipmentCore.ColorSlotsOf(look) else 0, ColorsCore.ORIGINAL)
end

-- The swatches the avatar and the pictures draw look `lookId` in: Brushed while it is being painted, else what it is
-- saved in. Reads vide sources.
function Parts.DrawnPaint(state: Types.TEquipmentState, lookId: number): { number }
	if state.IsPainting() and state.SelectedLook() == lookId then return state.Brushed() end
	return Parts.SavedPaint(state, lookId)
end

-- The painted look's swatches as the rows and the swatch cards show them: RANDOM's roll while it turns, else the picks.
-- Reads vide sources, the clock among them while a roll turns.
function Parts.ShownPicks(state: Types.TEquipmentState): { number }
	local roll = state.Roll()
	if not roll then return state.Picks() end
	local now = state.Now()
	local steps = roll.Steps
	if now >= steps[#steps].At then return state.Picks() end

	local shown = steps[1].Picks
	for _, step in steps do
		if step.At > now then break end
		shown = step.Picks
	end

	return shown
end

-- RANDOM's roll from `shown` to `final` (a swatch a colour slot), starting at UiClock time `at`: its steps' gaps grow
-- like a reel slowing down, every slot flickering through other swatches until it stops on its final one, a step after
-- the slot before it, the last on the last step.
function Parts.Roll(shown: { number }, final: { number }, random: Random, at: number): Types.TRoll
	local timing = Parts.Timing
	local count = #final
	local swatchCount = #ColorsCore.SWATCHES
	local steps = table.create(timing.ROLL_STEPS)
	local stepAt = at

	for index = 1, timing.ROLL_STEPS do
		local share = (index - 1) / math.max(timing.ROLL_STEPS - 1, 1)
		stepAt += timing.ROLL_FIRST + (timing.ROLL_LAST - timing.ROLL_FIRST) * share * share
		local picks = table.clone(shown)
		for slot = 1, count do
			if index >= timing.ROLL_STEPS - (count - slot) then
				picks[slot] = final[slot]
				continue
			end
			-- Never the swatch it showed, so every step reads as a turn.
			local swatch = random:NextInteger(1, swatchCount)
			picks[slot] = if swatch == shown[slot] then swatch % swatchCount + 1 else swatch
		end
		shown = picks
		steps[index] = { At = stepAt, Picks = picks }
	end

	return { At = at, Steps = steps }
end

-- Whether two paintings (a swatch a colour slot) are the same.
function Parts.IsSamePaint(one: { number }, other: { number }): boolean
	if #one ~= #other then return false end
	for index, swatch in one do
		if other[index] ~= swatch then return false end
	end

	return true
end

-- Whether the page is painting without the pass: a pick is a try-on and the slab sells the pass. Reads vide sources.
function Parts.IsSellingPass(state: Types.TEquipmentState): boolean
	return state.IsPainting() and not state.HasPass()
end

-- The colour slot `slot` of `look` reads as in swatch `swatch`: the swatch's own colour, or the slot's own key tone.
function Parts.SwatchColor(look: EquipmentCore.TLook, slot: number, swatch: number): Color3
	local picks = table.create(slot, ColorsCore.ORIGINAL)
	picks[slot] = swatch
	local aura = auraOf(look)
	if aura then return auraPaint.SlotColor(aura, slot, picks) end
	return lookPaint.SlotColor(look.ModelName, slot, picks)
end

-- A Parts.Picture spec's Paint for look `lookId` drawn as `picks` says (a source): GunPicture's { Model, Picks } for a
-- model, { Aura, Look, Picks } for an aura (Parts.Picture's own), nil for one that cannot be repainted.
function Parts.PaintOf(lookId: () -> number, picks: (number) -> { number }): () -> any
	return function()
		local look = EquipmentCore.LookById[lookId()]
		if not look or not Parts.CanPaint(look) then return nil end
		local aura = auraOf(look)
		if aura then return { Aura = aura, Look = look, Picks = picks(look.Id) } end
		return { Model = look.ModelName, Picks = picks(look.Id) }
	end
end

-- A chip of `color` (a source): a gloss sample with no inset line (FlatSlab's), made again only when the colour
-- changes.
function Parts.Chip(color: () -> Color3, props: { [any]: any }): () -> Instance
	return derive(function()
		local face = color()
		return vide.untrack(function()
			return Components.FlatSlab({ Face = face, Marks = false }, props)
		end)
	end)
end

-- A colour toward black: `share` of it kept.
function Parts.Shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

return Parts
