--!nonstrict
-- The skins of what a lobby stage shows (a gun, a piece of equipment): the SKIN plate under the stage with the look
-- on show and how many there are, and a swatch a look in a row under it, the one on show ringed, the one worn ticked,
-- one not owned locked but still shown and tried. Every screen with skins draws this one strip on the same rects of
-- his 1920 x 1080, and its pad's L2 / R2 step the looks, their pictures off the row's ends (PadSlotLookPrev / Next).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WeaponsParts = require(script.Parent.Parent.Controllers.WeaponsController.Parts)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Label = WeaponsParts.Label

-- His drawn rects in px at 1080, from the screen's top left.
local Layout = table.freeze({
	PLATE = Vector2.new(740, 800),
	PLATE_SIZE = Vector2.new(440, 64),
	SKIN_WORD = Vector2.new(24, 24),
	SKIN_WORD_TEXT = 21,
	SKIN_NAME = Vector2.new(80, 17),
	SKIN_NAME_TEXT = 29,
	SKIN_COUNT_RIGHT = 419,
	SKIN_COUNT_Y = 21,
	SKIN_COUNT_TEXT = 22,
	-- The swatch of a thing with one look; several stand in a row centred on its place, this far apart.
	SWATCH = Vector2.new(926, 880),
	SWATCH_GAP = 16,
	SWATCH_SIZE = 69,
	SWATCH_PICTURE = 58,
	SWATCH_BADGE = Vector2.new(41, 9),
	SWATCH_BADGE_SIZE = 19,
})

local SWATCH_ACCENT = Palette.Pink

local function never(): number
	return 0
end

local function always(): number
	return 1
end

local skinStrip = {}

-- The plate and the swatches come in a beat apart, the stage's bottom: seconds after the screen's or page's open.
skinStrip.DELAYS = table.freeze({ PLATE = 0.2, SWATCHES = 0.24 })

export type TSpec = {
	-- How many swatches to build: the most looks anything on the screen has, its own counted.
	MaxLooks: number,
	-- The skins of the thing on show (its data's Skins, nil for none) and the look on show (0 its own, or a skin's
	-- number).
	Skins: () -> { { Name: string } }?,
	Look: () -> number,
	-- Whether the player owns look `look` of the thing on show, and whether it is worn in it. Read in a derive.
	IsOwned: (look: number) -> boolean,
	IsWorn: (look: number) -> boolean,
	-- The thing on show in look `look`, drawn while `isShown` (a swatch past its looks draws nothing): GunPicture's
	-- `spec` and `props`.
	Picture: (isShown: () -> boolean, spec: { [any]: any }, props: { [any]: any }, look: () -> number) -> Instance,
	-- A swatch pressed: the look put on show; pressed twice, worn as the screen's EQUIP does.
	Pick: (look: number) -> (),
	Wear: () -> (),
	-- The way in and out: px the plate stands over its place, its transparency and its light's travel (0 to 1); the
	-- swatches' share of their drop; the swatches' fade while the screen shuts and px they are lifted (none for a page
	-- that leaves whole).
	PlateDrop: () -> number,
	PlateFade: () -> number,
	PlateLanded: () -> number,
	SwatchAway: () -> number,
	Leaving: (() -> number)?,
	Lift: (() -> number)?,
	Visible: (() -> boolean)?,
}

-- The plate (in a group, to fade as one picture) and the swatches with the pad's slots off the row's ends.
function skinStrip.Build(spec: TSpec): { Instance }
	local looks = derive(function(): number
		return 1 + #(spec.Skins() or {})
	end)
	local hasMany = derive(function(): boolean
		return looks() > 1
	end)

	-- A Panel is many layers, so the plate fades as one picture under a group with room for its shadow.
	local plateGroup = create("CanvasGroup")({
		Name = "Skin",
		Position = function()
			return UDim2.fromOffset(Layout.PLATE.X - 48, Layout.PLATE.Y - 48 + math.round(spec.PlateDrop()))
		end,
		Size = UDim2.fromOffset(Layout.PLATE_SIZE.X + 96, Layout.PLATE_SIZE.Y + 96),
		BackgroundTransparency = 1,
		GroupTransparency = spec.PlateFade,
		Visible = spec.Visible,
		ZIndex = 3,
		Components.Panel({ Brackets = true, HasInsetLine = false }, {
			Name = "Plate",
			Position = UDim2.fromOffset(48, 48),
			Size = UDim2.fromOffset(Layout.PLATE_SIZE.X, Layout.PLATE_SIZE.Y),
			Components.Sheen(spec.PlateLanded, 3, Layout.PLATE_SIZE.X / Layout.PLATE_SIZE.Y),
			Label({
				Position = UDim2.fromOffset(Layout.SKIN_WORD.X, Layout.SKIN_WORD.Y),
				Size = UDim2.fromOffset(60, Layout.SKIN_WORD_TEXT),
				TextSize = Layout.SKIN_WORD_TEXT,
				TextColor3 = Palette.Lavender,
				Text = "SKIN",
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.SKIN_NAME.X, Layout.SKIN_NAME.Y + Layout.SKIN_NAME_TEXT / 2),
				Size = Layout.SKIN_NAME_TEXT,
				MaxWidth = 240,
				Color = Palette.Gold,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
				Text = function(): string
					local skins = spec.Skins()
					local skin = if skins then skins[spec.Look()] else nil
					return if skin then string.upper(skin.Name) else "DEFAULT"
				end,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromOffset(Layout.SKIN_COUNT_RIGHT, Layout.SKIN_COUNT_Y + Layout.SKIN_COUNT_TEXT / 2),
				Size = Layout.SKIN_COUNT_TEXT,
				Color = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Right,
				IsVerbatim = true,
				ZIndex = 4,
				Text = function(): string
					return `{spec.Look() + 1} / {looks()}`
				end,
			}),
		}),
	})

	-- One swatch a look, as many as the thing with the most has; one with fewer shows only its own. The swatch grows in
	-- rather than fading under a group: it holds a model's picture, and a group redraws its whole canvas for every
	-- frame of that. It goes through one only while the screen shuts.
	local swatchAway = spec.SwatchAway
	local lift = spec.Lift or never
	local step = Layout.SWATCH_SIZE + Layout.SWATCH_GAP
	local middleX = Layout.SWATCH.X + Layout.SWATCH_SIZE / 2
	local middleY = Layout.SWATCH.Y + Layout.SWATCH_SIZE / 2
	local swatches = table.create(spec.MaxLooks + 2)
	for index = 1, spec.MaxLooks do
		local shownLook = index - 1
		local hand = Hand.React("Take")
		local isDoubled = Hand.Doubled()
		local isShown = derive(function(): boolean
			return index <= looks()
		end)
		local isOwned = derive(function(): boolean
			return spec.IsOwned(shownLook)
		end)
		swatches[index] = Components.Button({
			Name = `Look{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local across = (shownLook - (looks() - 1) / 2) * step
				return UDim2.fromOffset(middleX + math.round(across), middleY)
			end,
			Size = UDim2.fromOffset(Layout.SWATCH_SIZE, Layout.SWATCH_SIZE),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Visible = isShown,
			Activated = function()
				hand.Commit()
				spec.Pick(shownLook)
				if isDoubled() then spec.Wear() end
			end,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return (1 - swatchAway()) * hand.Scale()
				end,
			}),
			WeaponsParts.Ring(5, {
				Size = UDim2.fromScale(1, 1),
				Visible = function()
					return spec.Look() == shownLook
				end,
			}),
			Components.Card({
				Accent = WeaponsParts.EdgeOf(SWATCH_ACCENT),
				Glow = SWATCH_ACCENT,
				Tint = 0.4,
				Edge = 3,
			}, {
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				Hand.WashLayer(hand, 3, 2),
				spec.Picture(isShown, {
					Tint = function(): Color3
						return if isOwned() then Palette.White else WeaponsParts.LOCKED_TINT
					end,
					Transparency = function(): number
						return if isOwned() then 0 else WeaponsParts.LOCKED_TRANSPARENCY
					end,
				}, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.55),
					Size = UDim2.fromOffset(Layout.SWATCH_PICTURE, Layout.SWATCH_PICTURE),
					ZIndex = 4,
				}, function(): number
					return shownLook
				end),
				-- The tick is on the look it is worn in; a look not owned wears his lock in its place.
				WeaponsParts.Badge("Check", Layout.SWATCH_BADGE_SIZE, {
					Name = "Worn",
					Position = UDim2.fromOffset(Layout.SWATCH_BADGE.X, Layout.SWATCH_BADGE.Y),
					ZIndex = 5,
					Visible = function()
						return spec.IsWorn(shownLook)
					end,
				}),
				WeaponsParts.Badge("Lock", Layout.SWATCH_BADGE_SIZE, {
					Name = "Locked",
					Position = UDim2.fromOffset(Layout.SWATCH_BADGE.X, Layout.SWATCH_BADGE.Y),
					ZIndex = 5,
					Visible = function()
						return not isOwned()
					end,
				}),
			}),
		})
	end

	-- L2 / R2's pictures off the row's ends, following it as its length changes: a picture stays on what it was put
	-- on, so a swatch would keep it after the row grew past it. Only while there is another look to step to.
	for side = -1, 1, 2 do
		table.insert(
			swatches,
			create("Frame")({
				Name = if side < 0 then "LookPrevEnd" else "LookNextEnd",
				Position = function()
					local half = (looks() * step - Layout.SWATCH_GAP) / 2
					return UDim2.fromOffset(middleX + side * math.round(half), middleY)
				end,
				BackgroundTransparency = 1,
				Visible = hasMany,
				Components.PadSlot({
					Name = if side < 0 then "LookPrev" else "LookNext",
					Middle = 0,
					Half = 0,
					Y = 0,
					Side = side,
					Squeeze = never,
				}),
			})
		)
	end

	-- The row drops in as one, a write a frame rather than one a swatch.
	local group = Components.FadeGroup("Swatches", spec.Leaving or always, {
		Position = function()
			return UDim2.fromOffset(0, math.round(lift() - ScreenMotion.Timing.PIECE_DROP * swatchAway()))
		end,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
	}, {
		create("Frame")({
			Name = "Row",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = spec.Visible,
			swatches,
		}),
	})

	return { plateGroup, group[1], group[2] }
end

return skinStrip
