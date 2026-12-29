--!nonstrict
-- A Robux purchase's receipt, over every lobby screen and under the Gems pill: the dim falls and the light gathers
-- where the card will land; the card drops onto it from above the screen and lands hard (one flash, one ring, a dip,
-- the light bursting out behind it and its own art cheering); its tab of thanks stamps onto its top edge and its
-- name stamps down into its band. Then what it gave prints out from under it a line at a time, each count rolling up
-- and stamping (the Gems line's Gems burst on into the pill), a pass bought for good slaps on its FOREVER ribbon, the
-- finale cheers the light and sweeps the card, and AWESOME! comes in. A press during the reveal lands it all at once.
-- Its card's face is painted as its shop card is (Backdrop's theme) and its particles are the offer card's (Motes):
-- a field over the screen behind the card that rushes on as the card lands and on the finale, and bursts off the card
-- as it lands and on the finale and off each line as it stamps.
--
-- Every beat is a curve of the receipt's own clock against its plan (Receipts.Plan), which a press replaces; the
-- controller plays the sounds and throws the Gems on the same plan. Built once per receipt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local Hud = require(script.Parent.Parent.LobbyController.Hud)
local Backdrop = require(script.Parent.Backdrop)
local Motes = require(script.Parent.Motes)
local Parts = require(script.Parent.Parts)
local Receipts = require(script.Parent.Receipts)
local Types = require(script.Parent.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label
local Progress = Motion.Progress
local bump = Motion.Bump
local decelerate = Motion.Decelerate
local accelerate = Motion.Accelerate
local lerp = Motion.Lerp

-- Design px on his 1920 x 1080 screen.
local Layout = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- The receipt is centred in the screen below this: the HUD's Gems counter and its brackets, at a phone's
	-- scale (the page's own; a PC's is smaller). The Gems land in it, so it stays in sight.
	TOP_CLEAR = Hud.TOP_ROW_BOTTOM + Components.BRACKET.OUTSET,
	-- A receipt taller than the room under the counter (a bundle's card and five lines) is shrunk whole to fit, this
	-- far from both ends.
	FIT_MARGIN = 16,
	CARD = Vector2.new(500, 440),
	BAND = 72,
	NAME_TEXT = 38,
	-- The picture's middle from the card's top, and its longest side.
	PICTURE_Y = 192,
	PICTURE = 270,
	ART = 480,
	ART_FLOOR = 120,
	CARD_EDGE = 3,
	TAB = 48,
	RIBBON_ALONG = 110,
	RIBBON_THICKNESS = 38,
	RIBBON_TEXT = 20,
	-- The light behind the card, and the shadow it falls onto.
	RAYS = 1300,
	SHADOW = Vector2.new(460, 34),
	SHADOW_DROP = 18,
	-- The lines under the card: their size, the gap between them and from the card; the icon's middle from a line's
	-- left and its longest side (a gun's box, or a look's model's, instead); where the words start; the tag's height
	-- and inset.
	ROW = Vector2.new(720, 76),
	ROW_GAP = 14,
	ROWS_GAP = 32,
	ICON_X = 54,
	ICON = 52,
	ROW_GUN = Vector2.new(100, 58),
	ROW_LOOK = 64,
	TEXT_LEFT = 106,
	COUNT_TEXT = 40,
	WORD_TEXT = 24,
	WORDS_TEXT = 28,
	TEXT_GAP = 12,
	TAG = 30,
	TAG_INSET = 18,
	-- What a line of words leaves for its tag: the widest, LEGENDARY.
	TAG_ROOM = 150,
	BUTTON = Vector2.new(340, 84),
	BUTTON_TEXT = 34,
	BUTTON_TRACKING = 3,
	BUTTON_GAP = 34,
	-- EQUIP and AWESOME! side by side, as wide as the lines over them; the line under them that says where what was got
	-- is changed.
	BUTTON_SPREAD = 380,
	NOTE = 32,
	NOTE_GAP = 20,
	NOTE_TEXT = 26,
	NOTE_WIDTH = 1100,
	-- Room round a piece in its fading group: its glow, its ring and the tab over its edge (a group clips).
	MARGIN = 48,
	-- A row's and CONTINUE's glow reach about 34 and 40 px: at 28 they were cut off while they faded.
	ROW_MARGIN = 44,
})

-- Seconds unless named otherwise.
local Look = table.freeze({
	DIM = 0.62,
	DIM_IN = 0.25,
	DIM_OUT = 0.3,
	-- The light behind gathers to this share of itself while the card falls, and is all out this long after the
	-- landing; on the way out it fades over RAYS_OUT.
	RAYS_CHARGE = 0.3,
	RAYS_IN = 0.35,
	RAYS_OUT = 0.45,
	SHADOW_ALPHA = 0.5,
	SHADOW_OUT = 0.35,
	-- The landing: the card sinks this share and comes back, and the stage dips this many px.
	SLAM_SQUASH = 0.06,
	SLAM_SQUASH_SECONDS = 0.2,
	SLAM_DIP = 14,
	SLAM_DIP_SECONDS = 0.32,
	SLAM_FLASH = 0.95,
	SLAM_FLASH_SECONDS = 0.32,
	RING = 0.55,
	RING_GROW = 40,
	-- A flash's white at its peak.
	FLASH_ALPHA = 0.6,
	-- The card's glow at rest, and how much a flash and the light's call lift it.
	GLOW = 0.5,
	GLOW_FLASH = 0.35,
	GLOW_CALL = 0.15,
	-- The picture punches on the landing and again, less, on the finale.
	PICTURE_PUNCH = 0.12,
	PICTURE_FINALE = 0.08,
	PICTURE_PUNCH_SECONDS = 0.4,
	-- The name stamps down from STAMP_FROM in STAMP; the card thumps as it lands.
	STAMP = 0.1,
	STAMP_FROM = 1.6,
	STAMP_THUMP = 0.025,
	STAMP_THUMP_SECONDS = 0.22,
	STAMP_FLASH = 0.45,
	STAMP_FLASH_SECONDS = 0.2,
	-- The name is all in this share of the way through its stamp.
	STAMP_FADE = 0.4,
	-- A line grows from this share as it slides out; it thumps as it stamps; its count punches.
	ROW_FROM = 0.6,
	ROW_LAND_FLASH = 0.6,
	ROW_LAND_FLASH_SECONDS = 0.25,
	ROW_STAMP_FLASH_SECONDS = 0.3,
	ROW_THUMP = 0.035,
	ROW_THUMP_SECONDS = 0.25,
	ROW_RING_GROW = 22,
	ROW_GLOW = 0.82,
	ROW_GLOW_FLASH = 0.5,
	-- As a line stamps its count punches, its icon more and a line of words less.
	COUNT_POP = 0.16,
	ICON_POP = 0.2,
	WORDS_POP = 0.06,
	COUNT_POP_SECONDS = 0.28,
	FINALE_THUMP = 0.03,
	FINALE_THUMP_SECONDS = 0.3,
	FINALE_FLASH = 0.5,
	FINALE_FLASH_SECONDS = 0.3,
	SHEEN = 0.6,
	-- CONTINUE grows in from BUTTON_FROM; its glow lifts under the hand, as the lobby's slabs' do.
	BUTTON_IN = 0.25,
	BUTTON_FROM = 0.6,
	BUTTON_GLOW = 0.6,
	BUTTON_GLOW_LIGHT = 0.3,
	-- The way out: everything shrinks this share as it fades, the lines a beat apart from the bottom up.
	LEAVE = 0.24,
	LEAVE_SHRINK = 0.1,
	LEAVE_STAGGER = 0.03,
	-- The card's face is this much painted as it falls, all of it as it lands.
	FACE_FALLING = 0.45,
	-- The field of motes rushes on as the card lands, then on the finale: it travels this many seconds' worth more,
	-- most of it in the first 1 / WHOOSH_RATE s.
	WHOOSH = 1.4,
	FINALE_WHOOSH = 0.9,
	WHOOSH_RATE = 4.5,
	-- The bursts: the card's on the finale bigger and thrown further than on the landing; a line's small and short.
	FINALE_BURST = 64,
	FINALE_THROW = 1.3,
	ROW_BURST = 18,
	ROW_THROW = 0.5,
})

-- Where a line waits until it prints: off the screen, never hidden with Visible.
local PARKED = UDim2.fromOffset(-10000, -10000)
-- The card's fall: it lands on the plan's slam.
local DROP = Receipts.Timing.DROP

local Receipt = {}

Receipt.Layout = Layout
-- Every gesture of the way out is over by then: the light's fade is the longest.
Receipt.LEAVE_SECONDS = Look.RAYS_OUT + 0.05

-- In the stage's px, which are design px until the stage is shrunk by `Scale` about `Pivot` (a design point) to fit.
export type TPlace = {
	CardCenter: Vector2,
	-- Each line's middle.
	Rows: { Vector2 },
	Button: Vector2,
	-- EQUIP's middle and that of the line under both; nil when nothing it gave is worn (Button is then the middle one).
	Equip: { Button: Vector2, Note: Vector2 }?,
	Pivot: Vector2,
	Scale: number,
}

-- What every piece of one receipt reads: its clock and plan, where it all stands, its way out (0 to 1) and when the
-- light last cheered.
type TView = {
	State: Types.TShopState,
	Receipt: Types.TReceipt,
	Place: TPlace,
	Now: () -> number,
	Plan: () -> Types.TReceiptPlan,
	Leave: () -> number,
	CheeredAt: () -> number,
}

-- Where the card, the lines and the buttons of `receipt` stand, the whole centred below the Gems counter and shrunk if it
-- is taller than the room there.
function Receipt.Place(receipt: Types.TReceipt): TPlace
	local rowCount = #receipt.Rows
	local canEquip = receipt.Wears ~= nil
	local rowsHeight = if rowCount > 0 then rowCount * Layout.ROW.Y + (rowCount - 1) * Layout.ROW_GAP else 0
	local total = Layout.TAB / 2
		+ Layout.CARD.Y
		+ (if rowCount > 0 then Layout.ROWS_GAP + rowsHeight else 0)
		+ Layout.BUTTON_GAP
		+ Layout.BUTTON.Y
		+ (if canEquip then Layout.NOTE_GAP + Layout.NOTE else 0)
	local room = Layout.DESIGN.Y - Layout.TOP_CLEAR
	local middle = Layout.DESIGN.X / 2
	local pivot = Vector2.new(middle, Layout.TOP_CLEAR + room / 2)
	local cardTop = math.round(pivot.Y - total / 2 + Layout.TAB / 2)
	local rows = table.create(rowCount)
	local rowsTop = cardTop + Layout.CARD.Y + Layout.ROWS_GAP
	for index = 1, rowCount do
		rows[index] = Vector2.new(middle, rowsTop + (index - 1) * (Layout.ROW.Y + Layout.ROW_GAP) + Layout.ROW.Y / 2)
	end

	local above = if rowCount > 0 then rowsTop + rowsHeight else cardTop + Layout.CARD.Y
	local buttonY = above + Layout.BUTTON_GAP + Layout.BUTTON.Y / 2
	local aside = if canEquip then Layout.BUTTON_SPREAD / 2 else 0
	return {
		CardCenter = Vector2.new(middle, cardTop + Layout.CARD.Y / 2),
		Rows = rows,
		Button = Vector2.new(middle + aside, buttonY),
		Equip = if canEquip
			then {
				Button = Vector2.new(middle - aside, buttonY),
				Note = Vector2.new(middle, buttonY + Layout.BUTTON.Y / 2 + Layout.NOTE_GAP + Layout.NOTE / 2),
			}
			else nil,
		Pivot = pivot,
		Scale = math.min((room - 2 * Layout.FIT_MARGIN) / total, 1),
	}
end

-- Where a line's icon stands, in design px: where its Gems burst from.
function Receipt.IconAt(place: TPlace, index: number): Vector2
	local row = place.Rows[index]
	local icon = Vector2.new(row.X - Layout.ROW.X / 2 + Layout.ICON_X, row.Y)
	return place.Pivot + (icon - place.Pivot) * place.Scale
end

-- 1 at `at`, falling to 0 over `seconds` as a square: a white flash, short and bright.
local function flashOf(t: number, at: number, seconds: number): number
	if t < at then return 0 end
	local left = 1 - (t - at) / seconds
	return if left > 0 then left * left else 0
end

-- The light behind and the card's own art turn for as long as the receipt is built.
local function always(): boolean
	return true
end

-- `count` with its prefix and suffix, as the line reads it.
local function countText(row: Types.TReceiptRow, shown: number): string
	return `{row.Prefix or "+"}{Components.Commas(shown)}{row.Suffix or ""}`
end

-- One ring growing `grow` px out of a frame of `corner` px as `share` runs 0 to 1.
local function ring(share: () -> number, grow: number, corner: number, zIndex: number): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local px = math.round(grow * Motion.Out(share()))
			return UDim2.new(1, 2 * px, 1, 2 * px)
		end,
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		Visible = function()
			local t = share()
			return t > 0 and t < 1
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, corner + 4) }),
		create("UIStroke")({
			Color = Palette.White,
			Thickness = 2,
			Transparency = share,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})
end

-- White over a face, `amount` of it.
local function flashLayer(amount: () -> number, zIndex: number): Frame
	return create("Frame")({
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = zIndex,
		Visible = function()
			return amount() > 0.01
		end,
		BackgroundTransparency = function()
			return 1 - Look.FLASH_ALPHA * amount()
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
	})
end

-- Gun `name`'s render (no ViewportFrame), its barrel climbing as on its shop card and rocked `rock()` degrees more in
-- its plane.
local function gunOf(name: string, rock: () -> number, size: Vector2, props: { [any]: any }): Frame
	return GunPicture.Gun(function()
		return LoadoutCore.ByName[name]
	end, {
		Rotation = function(): number
			return GunPicture.CARD_TILT + rock()
		end,
	}, {
		Name = "Gun",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		props,
	})
end

-- The tab of thanks over the card's top edge: the header stamp in the card's accent, at the card's size.
local function tab(receipt: Types.TReceipt, now: () -> number, plan: () -> Types.TReceiptPlan, zIndex: number): Frame
	local isInk = receipt.Accent == Palette.Gold
		or receipt.Accent == Palette.Green
		or receipt.Accent == Palette.Steel
		or receipt.Accent == LeaderboardsCore.ACCENTS.Wave
	local fall, struck = Stamp.FromMoment(now, function(): number?
		return plan().TabAt
	end)

	return Stamp.Build({
		IsHeader = true,
		Accent = receipt.Accent,
		IsInk = isInk,
		Text = receipt.Tab,
		-- A name in it is the player's own.
		AutoLocalize = false,
		Fall = fall,
		Struck = struck,
		Scale = Layout.TAB / Stamp.HeaderLook.HEIGHT,
		ZIndex = zIndex,
	}, {
		Name = "Tab",
		Position = UDim2.fromOffset(Layout.CARD.X / 2, 0),
	})
end

-- ============================== The card ==============================

local function card(view: TView): Frame
	local state, receipt, place = view.State, view.Receipt, view.Place
	local now, plan, leave = view.Now, view.Plan, view.Leave
	local size = Layout.CARD
	local margin = Layout.MARGIN
	local edge = Layout.CARD_EDGE

	-- Off the screen above until it falls, faster and faster, onto its place; then the landing's dip. The screen's
	-- top, in the stage's px, is above the stage's when it is shrunk.
	local screenTop = place.Pivot.Y * (1 - 1 / place.Scale)
	local offset = derive(function(): number
		local current, t = plan(), now()
		if t >= current.SlamAt then
			return math.round(Look.SLAM_DIP * bump((t - current.SlamAt) / Look.SLAM_DIP_SECONDS))
		end
		local fall = Progress(t, current.SlamAt - DROP, DROP)
		return -math.round((place.CardCenter.Y - screenTop + size.Y / 2 + margin) * (1 - fall * fall))
	end)
	local scale = derive(function(): number
		local current, t = plan(), now()
		local nameLand = current.NameAt + Look.STAMP
		return (
			1
			- Look.SLAM_SQUASH * bump((t - current.SlamAt) / Look.SLAM_SQUASH_SECONDS)
			+ Look.STAMP_THUMP * bump((t - nameLand) / Look.STAMP_THUMP_SECONDS)
			+ Look.FINALE_THUMP * bump((t - current.FinaleAt) / Look.FINALE_THUMP_SECONDS)
		) * (1 - Look.LEAVE_SHRINK * accelerate(leave()))
	end)
	local flash = derive(function(): number
		local current, t = plan(), now()
		return math.max(
			Look.SLAM_FLASH * flashOf(t, current.SlamAt, Look.SLAM_FLASH_SECONDS),
			Look.STAMP_FLASH * flashOf(t, current.NameAt + Look.STAMP, Look.STAMP_FLASH_SECONDS),
			Look.FINALE_FLASH * flashOf(t, current.FinaleAt, Look.FINALE_FLASH_SECONDS)
		)
	end)
	-- One ring on the landing, one on the finale.
	local ringShare = derive(function(): number
		local current, t = plan(), now()
		local at = if t >= current.FinaleAt then current.FinaleAt else current.SlamAt
		return Progress(t, at, Look.RING)
	end)
	local artShown = derive(function(): number
		return decelerate(Progress(now(), plan().SlamAt, Look.RAYS_IN))
	end)
	local stamp = derive(function(): number
		local current, t = plan(), now()
		if t < current.NameAt then return -1 end
		return Progress(t, current.NameAt, Look.STAMP)
	end)
	-- The light across the card on the finale, then every time the controller calls.
	local sheen = derive(function(): number
		local current, t = plan(), now()
		if t < current.FinaleAt + Look.SHEEN then return Progress(t, current.FinaleAt, Look.SHEEN) end
		return Progress(t, state.ReceiptCalledAt(), Look.SHEEN)
	end)
	local glow = derive(function(): number
		local called = bump(Progress(now(), state.ReceiptCalledAt(), Look.SHEEN))
		return math.max(Look.GLOW - Look.GLOW_FLASH * flash() - Look.GLOW_CALL * called, 0)
	end)
	local punch = derive(function(): number
		local current, t = plan(), now()
		return 1
			+ Look.PICTURE_PUNCH * bump((t - current.SlamAt) / Look.PICTURE_PUNCH_SECONDS)
			+ Look.PICTURE_FINALE * bump((t - current.FinaleAt) / Look.PICTURE_PUNCH_SECONDS)
	end)
	local isRibboned = derive(function(): boolean
		return now() >= plan().RibbonAt
	end)

	local center = Vector2.new(size.X / 2, Layout.PICTURE_Y)
	local function clipped(name: string, child: Frame?, zIndex: number): Frame?
		if not child then return nil end
		return create("Frame")({
			Name = name,
			Position = UDim2.fromOffset(edge, edge),
			Size = UDim2.fromOffset(size.X - 2 * edge, size.Y - 2 * edge - Layout.BAND),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = zIndex,
			child,
		})
	end

	-- Behind the picture and over it: the face its shop card is painted with, or (the bench's Showcase look) the
	-- Showcase look it stood in.
	local behind, over
	if Parts.Looks.Art == "Showcase" then
		local back, front = Showcase.Build({
			Look = receipt.Art,
			Diameter = Layout.ART,
			Floor = Layout.ART_FLOOR,
			Accent = function(): Color3
				return receipt.ArtAccent
			end,
			Shown = artShown,
			CheeredAt = view.CheeredAt,
			IsActive = always,
		}, { Position = UDim2.fromOffset(center.X - edge, center.Y - edge) }, {
			Position = UDim2.fromOffset(center.X - edge, center.Y - edge),
		})
		behind, over = { clipped("Art", back, 2) }, { clipped("ArtFront", front, 4) }
	else
		local layers = Backdrop.Build({
			Look = Parts.Looks.Art,
			Offer = receipt.Theme,
			Section = receipt.Section,
			Accent = function(): Color3
				return receipt.Accent
			end,
			Size = Vector2.new(size.X - 2 * edge, size.Y - 2 * edge - Layout.BAND),
			Edge = 0,
			Shown = function(): number
				return lerp(Look.FACE_FALLING, 1, artShown())
			end,
			IsActive = always,
			Center = center - Vector2.one * edge,
			IsCentered = true,
			CheeredAt = view.CheeredAt,
		})
		behind = { clipped("Art", layers[1], 2) }
		over = { clipped("ArtFront", layers[2], 4), clipped("ArtOver", layers[3], 4) }
	end

	local lookId = receipt.Look
	local gunName = receipt.Gun
	-- A gun swings in on the landing and rocks on the receipt's clock (in its plane: a render cannot turn in depth).
	local gunRock = derive(function(): number
		local t = now()
		return 4 * math.sin(t * 0.9) + 12 * (1 - artShown())
	end)
	local shown = if gunName
		then gunOf(gunName, gunRock, Vector2.new(Layout.PICTURE * 2.1, Layout.PICTURE * 1.3), {
			Name = "Picture",
			Position = UDim2.fromOffset(center.X, center.Y),
			ZIndex = 3,
			create("UIScale")({ Scale = punch }),
		})
		elseif lookId then GunPicture.Look(function()
			return lookId
		end, {}, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(center.X, center.Y),
			Size = UDim2.fromOffset(Layout.PICTURE, Layout.PICTURE),
			ZIndex = 3,
			create("UIScale")({ Scale = punch }),
		})
		else Components.Picture(receipt.Picture, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(center.X, center.Y),
			Size = Components.PictureBox(Layout.PICTURE),
			ZIndex = 3,
			create("UIScale")({ Scale = punch }),
		})

	local face = Components.Card({
		Accent = receipt.Accent,
		Tint = 0.45,
		Band = Layout.BAND,
		Tall = true,
		GlowTransparency = glow,
	}, {
		Name = "Face",
		Position = UDim2.fromOffset(margin, margin),
		Size = UDim2.fromOffset(size.X, size.Y),
		behind,
		shown,
		over,
		-- Lettered in the card's accent, stamped down with the card; the frame holds the stamp's scale, the words their fit.
		create("Frame")({
			Name = "Name",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(size.X / 2, size.Y - edge - Layout.BAND / 2),
			Size = UDim2.fromOffset(size.X - 40, Layout.NAME_TEXT),
			BackgroundTransparency = 1,
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					local t = stamp()
					if t < 0 then return Look.STAMP_FROM end
					return Look.STAMP_FROM - (Look.STAMP_FROM - 1) * t * t
				end,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Layout.NAME_TEXT,
				MaxWidth = size.X - 40,
				Color = receipt.Accent,
				IsVerbatim = true,
				Text = receipt.Name,
				ZIndex = 5,
				TextTransparency = function()
					local t = stamp()
					return if t < 0 then 1 else 1 - math.min(t / Look.STAMP_FADE, 1)
				end,
			}),
		}),
		Components.Sheen(sheen, 7, size.X / size.Y),
		flashLayer(flash, 8),
		if receipt.Ribbon
			then Ribbon.Build({
				Corner = "TopRight",
				Text = receipt.Ribbon,
				Color = receipt.RibbonColor or Palette.Pink,
				IsInk = receipt.RibbonIsInk == true,
				IsShown = isRibboned,
				Along = Layout.RIBBON_ALONG,
				Thickness = Layout.RIBBON_THICKNESS,
				TextSize = Layout.RIBBON_TEXT,
				ZIndex = 9,
			})
			else nil,
		tab(receipt, now, plan, 11),
	})

	return create("Frame")({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(place.CardCenter.X, place.CardCenter.Y + offset())
		end,
		Size = UDim2.fromOffset(size.X + 2 * margin, size.Y + 2 * margin),
		BackgroundTransparency = 1,
		ZIndex = 20,
		create("UIScale")({ Scale = scale }),
		Components.FadeGroup("Card", function(): number
			return 1 - leave()
		end, { Size = UDim2.fromScale(1, 1) }, { face }),
		create("Frame")({
			Name = "RingFrame",
			Position = UDim2.fromOffset(margin, margin),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			ring(ringShare, Look.RING_GROW, 3, 1),
		}),
	})
end

-- ============================== The lines ==============================

-- A gun on a line stands still.
local function noTurn(): number
	return 0
end

local function row(view: TView, data: Types.TReceiptRow, index: number): Frame
	local state, place, now, plan = view.State, view.Place, view.Now, view.Plan
	local size = Layout.ROW
	local margin = Layout.ROW_MARGIN
	local home = place.Rows[index]
	-- Its way out starts a beat after the line under it.
	local leaveDelay = (#place.Rows - index) * Look.LEAVE_STAGGER
	local beats = function(): Types.TReceiptRowPlan
		return plan().Rows[index]
	end

	local slide = derive(function(): number
		local current, t = beats(), now()
		if t < current.PrintAt then return -1 end
		if current.LandAt <= current.PrintAt then return 1 end
		return decelerate(Progress(t, current.PrintAt, current.LandAt - current.PrintAt))
	end)
	local gone = derive(function(): number
		return Progress(now(), state.ReceiptLeftAt() + leaveDelay, Look.LEAVE)
	end)
	local flash = derive(function(): number
		local current, t = beats(), now()
		return math.max(
			Look.ROW_LAND_FLASH * flashOf(t, current.LandAt, Look.ROW_LAND_FLASH_SECONDS),
			flashOf(t, current.StampAt, Look.ROW_STAMP_FLASH_SECONDS)
		)
	end)
	local shownCount = derive(function(): number
		local count = data.Count or 0
		local current, t = beats(), now()
		if t >= current.StampAt then return count end
		if t < current.LandAt then return 0 end
		return math.floor(count * decelerate(Progress(t, current.LandAt, current.StampAt - current.LandAt)))
	end)
	-- The stamp's punch on the count and the icon, the line's thump, and its one ring.
	local pop = derive(function(): number
		return bump((now() - beats().StampAt) / Look.COUNT_POP_SECONDS)
	end)
	local thump = derive(function(): number
		return bump((now() - beats().StampAt) / Look.ROW_THUMP_SECONDS)
	end)
	local ringShare = derive(function(): number
		return Progress(now(), beats().StampAt, Look.RING)
	end)
	local countWidth = source(0)

	local function iconScale(): number
		return 1 + Look.ICON_POP * pop()
	end
	local lookId = data.Look
	local icon = if data.Gun
		then gunOf(data.Gun, noTurn, Layout.ROW_GUN, {
			Position = UDim2.fromOffset(Layout.ICON_X, size.Y / 2),
			ZIndex = 4,
		})
		elseif lookId then GunPicture.Look(function()
			return lookId
		end, {}, {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.ICON_X, size.Y / 2),
			Size = UDim2.fromOffset(Layout.ROW_LOOK, Layout.ROW_LOOK),
			ZIndex = 4,
			create("UIScale")({ Scale = iconScale }),
		})
		else Components.Picture(data.Picture, {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.ICON_X, size.Y / 2),
			Size = Components.PictureBox(Layout.ICON),
			ImageColor3 = if data.IsTinted then data.Accent else Palette.White,
			ZIndex = 4,
			create("UIScale")({ Scale = iconScale }),
		})

	local words
	if data.Count then
		words = {
			-- The count at its full width, so the roll does not push the word about.
			Label({
				Name = "Measure",
				Size = UDim2.fromOffset(400, Layout.COUNT_TEXT),
				TextSize = Layout.COUNT_TEXT,
				TextTransparency = 1,
				Text = countText(data, data.Count),
				-- TextBounds is in screen px, under the root's UIScale and the stage's; the width is in the stage's px.
				vide.changed("TextBounds", function(bounds: Vector2)
					countWidth(math.ceil(bounds.X / math.max(vide.untrack(state.Scale) * place.Scale, 0.01)))
				end),
			}),
			create("Frame")({
				Name = "Words",
				Position = UDim2.fromOffset(Layout.TEXT_LEFT, 0),
				Size = UDim2.fromOffset(size.X - Layout.TEXT_LEFT - Layout.TAG_INSET, size.Y),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					SortOrder = Enum.SortOrder.LayoutOrder,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, Layout.TEXT_GAP),
				}),
				-- The list places the slot; the punch is on the count inside it, so it never shoves the word.
				create("Frame")({
					Name = "CountSlot",
					LayoutOrder = 1,
					Size = function()
						return UDim2.fromOffset(countWidth(), Layout.COUNT_TEXT)
					end,
					BackgroundTransparency = 1,
					ZIndex = 5,
					Label({
						Name = "Count",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromScale(0, 0.5),
						Size = UDim2.fromScale(1, 1),
						TextSize = Layout.COUNT_TEXT,
						TextYAlignment = Enum.TextYAlignment.Center,
						-- A rolling number, never translated.
						AutoLocalize = false,
						Text = function()
							return countText(data, shownCount())
						end,
						ZIndex = 5,
						create("UIScale")({
							Scale = function()
								return 1 + Look.COUNT_POP * pop()
							end,
						}),
					}),
				}),
				Label({
					Name = "Word",
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.WORD_TEXT),
					TextSize = Layout.WORD_TEXT,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextColor3 = function()
						return data.Accent:Lerp(Palette.White, flash())
					end,
					Text = data.Text,
					ZIndex = 5,
					-- Its letters sit on the count's line, a little under the count's middle.
					create("UIPadding")({ PaddingTop = UDim.new(0, 5) }),
				}),
			}),
		}
	else
		words = Label({
			Name = "Words",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.TEXT_LEFT, size.Y / 2),
			Size = UDim2.fromOffset(
				size.X - Layout.TEXT_LEFT - Layout.TAG_INSET - (if data.Tag then Layout.TAG_ROOM else 0),
				Layout.WORDS_TEXT
			),
			TextSize = Layout.WORDS_TEXT,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = data.Text,
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return 1 + Look.WORDS_POP * pop()
				end,
			}),
		})
	end

	local face = Components.Card({
		Accent = data.Accent,
		Tint = 0.3,
		Edge = 2,
		Wide = true,
		GlowTransparency = function()
			return math.max(Look.ROW_GLOW - Look.ROW_GLOW_FLASH * flash(), 0)
		end,
	}, {
		Name = "Face",
		Position = UDim2.fromOffset(margin, margin),
		Size = UDim2.fromOffset(size.X, size.Y),
		icon,
		words,
		if data.Tag
			then Parts.Tag(data.Tag.Text, data.Tag.Color, data.Tag.IsInk, false, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -Layout.TAG_INSET, 0.5, 0),
				ZIndex = 5,
			}, Layout.TAG)
			else nil,
		flashLayer(flash, 7),
		create("Frame")({
			Name = "RingFrame",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ring(ringShare, Look.ROW_RING_GROW, 3, 1),
		}),
	})

	return create("Frame")({
		Name = `Row{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local t = slide()
			if t < 0 then return PARKED end
			return UDim2.fromOffset(home.X, math.round(lerp(place.CardCenter.Y, home.Y, t)))
		end,
		Size = UDim2.fromOffset(size.X + 2 * margin, size.Y + 2 * margin),
		BackgroundTransparency = 1,
		-- Each under the one above it, all under the card: a line comes out from under them as it prints.
		ZIndex = 5 + #place.Rows - index,
		create("UIScale")({
			Scale = function()
				local t = math.max(slide(), 0)
				return math.max(
					lerp(Look.ROW_FROM, 1, t)
						* (1 + Look.ROW_THUMP * thump())
						* (1 - Look.LEAVE_SHRINK * accelerate(gone())),
					0.01
				)
			end,
		}),
		Components.FadeGroup(`Row{index}`, function(): number
			return 1 - gone()
		end, { Size = UDim2.fromScale(1, 1) }, { face }),
	})
end

-- ============================== The buttons ==============================

-- One of the receipt's buttons, in once its reveal is over: `name` its Instance's, `word` its slab's, of gloss `kind`.
local function button(view: TView, name: string, word: string, kind: string, at: Vector2, press: () -> ()): TextButton
	local state, now, plan, leave = view.State, view.Now, view.Plan, view.Leave
	local hand = Hand.React("Operate")
	local size = Layout.BUTTON
	local margin = Layout.ROW_MARGIN
	local appear = derive(function(): number
		return decelerate(Progress(now(), plan().ButtonAt, Look.BUTTON_IN))
	end)
	local shown = derive(function(): number
		return appear() * (1 - leave())
	end)
	local isDone = derive(function(): boolean
		return now() >= plan().ButtonAt and state.ReceiptLeftAt() == math.huge
	end)

	return Components.Button({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(size.X + 2 * margin, size.Y + 2 * margin),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Visible = function()
			return shown() > 0
		end,
		Interactable = isDone,
		Activated = function()
			hand.Commit()
			press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local grown = Look.BUTTON_FROM + (1 - Look.BUTTON_FROM) * appear()
				return math.max(grown * hand.Scale() * (1 - Look.LEAVE_SHRINK * accelerate(leave())), 0.01)
			end,
		}),
		Components.FadeGroup(name, shown, { Size = UDim2.fromScale(1, 1) }, {
			Components.Slab({
				Kind = kind,
				Brackets = hand.Rise,
				GlowTransparency = function()
					return Look.BUTTON_GLOW - Look.BUTTON_GLOW_LIGHT * hand.Light()
				end,
			}, {
				Name = "Slab",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(size.X, size.Y),
				Hand.WashLayer(hand, 3, 3),
				Components.Sheen(hand.Glint, 3),
				Lettered.Tracked({
					Text = word,
					Size = Layout.BUTTON_TEXT,
					Tracking = Layout.BUTTON_TRACKING,
					Color = Components.SlabColor(kind),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 4,
				}),
			}),
		}),
	}) :: TextButton
end

-- AWESOME!, and with something to wear EQUIP on its left, the green one, over the line that says where it is changed.
local function buttons(view: TView, actions: Types.TReceiptActions): { Instance }
	local receipt, place = view.Receipt, view.Place
	local wears, equip = receipt.Wears, place.Equip
	local word = receipt.Button or "AWESOME!"
	if not wears or not equip then return { button(view, "Continue", word, "Go", place.Button, actions.Continue) } end

	return {
		button(view, "Equip", "EQUIP", "Go", equip.Button, actions.Equip),
		button(view, "Continue", word, "Violet", place.Button, actions.Continue),
		-- Lettered, as it stands on the dimmed lobby with nothing behind it.
		Lettered.Words({
			Name = "Where",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(equip.Note.X, equip.Note.Y),
			Size = Layout.NOTE_TEXT,
			MaxWidth = Layout.NOTE_WIDTH,
			Color = Palette.Gold,
			Text = Receipts.WhereOf(wears),
			TextTransparency = function(): number
				local shown = decelerate(Progress(view.Now(), view.Plan().ButtonAt, Look.BUTTON_IN))
				return 1 - shown * (1 - view.Leave())
			end,
			ZIndex = 21,
		}),
	}
end

-- ============================== The receipt ==============================

-- Everything a receipt draws, on the 1920 x 1080 design root.
function Receipt.Build(state: Types.TShopState, receipt: Types.TReceipt, actions: Types.TReceiptActions): { Instance }
	local now = state.ReceiptNow
	local place = Receipt.Place(receipt)
	local plan = function(): Types.TReceiptPlan
		return state.ReceiptPlan() :: Types.TReceiptPlan
	end
	-- The light behind and the card's art cheer on the landing, then on the finale.
	local cheeredAt = derive(function(): number
		local current, t = plan(), now()
		if t >= current.FinaleAt then return current.FinaleAt end
		if t >= current.SlamAt then return current.SlamAt end
		return -math.huge
	end)
	local view: TView = {
		State = state,
		Receipt = receipt,
		Place = place,
		Now = now,
		Plan = plan,
		Leave = derive(function(): number
			return Progress(now(), state.ReceiptLeftAt(), Look.LEAVE)
		end),
		CheeredAt = cheeredAt,
	}
	local dim = derive(function(): number
		local t = now()
		return decelerate(Progress(t, plan().At, Look.DIM_IN)) * (1 - Progress(t, state.ReceiptLeftAt(), Look.DIM_OUT))
	end)
	local rays = derive(function(): number
		local current, t = plan(), now()
		local out = 1 - Progress(t, state.ReceiptLeftAt(), Look.RAYS_OUT)
		if t < current.SlamAt then
			return Look.RAYS_CHARGE * decelerate(Progress(t, current.At, current.SlamAt - current.At)) * out
		end
		return (Look.RAYS_CHARGE + (1 - Look.RAYS_CHARGE) * decelerate(Progress(t, current.SlamAt, Look.RAYS_IN))) * out
	end)
	-- The shadow the card falls onto: it widens and darkens as the card comes, then goes once it has landed.
	local shadow = derive(function(): Vector2
		local current, t = plan(), now()
		if t < current.SlamAt then
			local charge = Progress(t, current.At, current.SlamAt - current.At)
			return Vector2.new(0.3 + 0.6 * charge, Look.SHADOW_ALPHA * charge)
		end
		return Vector2.new(0.9, Look.SHADOW_ALPHA * (1 - Progress(t, current.SlamAt, Look.SHADOW_OUT)))
	end)

	-- The particles' clock: UiClock time every frame while the receipt is built, as the light behind turns. The
	-- field's runs on ahead in a rush as the card lands and on the finale.
	local clock = source(UiClock.Now())
	local connection = RunService.Heartbeat:Connect(frameLabel("ShopController.Receipt", function()
		clock(UiClock.Now())
	end))
	vide.cleanup(function()
		connection:Disconnect()
	end)
	local fieldClock = derive(function(): number
		local current, t = plan(), clock()
		local landed = math.max(t - current.SlamAt, 0)
		local cheered = math.max(t - current.FinaleAt, 0)
		return t
			+ Look.WHOOSH * (1 - math.exp(-Look.WHOOSH_RATE * landed))
			+ Look.FINALE_WHOOSH * (1 - math.exp(-Look.WHOOSH_RATE * cheered))
	end)
	local moteTheme = Motes.ThemeOf(receipt.Theme, receipt.Section)

	local cardRect = place.CardCenter - Layout.CARD / 2
	local bursts: { Motes.TBurst } = {
		{
			At = function(): number
				return plan().SlamAt
			end,
			Position = cardRect,
			Size = Layout.CARD,
		},
		{
			At = function(): number
				return plan().FinaleAt
			end,
			Position = cardRect,
			Size = Layout.CARD,
			Count = Look.FINALE_BURST,
			Throw = Look.FINALE_THROW,
		},
	}
	for index, home in place.Rows do
		table.insert(bursts, {
			At = function(): number
				return plan().Rows[index].StampAt
			end,
			Position = home - Layout.ROW / 2,
			Size = Layout.ROW,
			Count = Look.ROW_BURST,
			Throw = Look.ROW_THROW,
		})
	end

	local center = place.CardCenter
	local back, front = Showcase.Build({
		Look = "Rays",
		Diameter = Layout.RAYS,
		Floor = 0,
		Accent = function(): Color3
			return receipt.Accent
		end,
		Shown = rays,
		CheeredAt = cheeredAt,
		IsActive = always,
	}, { Position = UDim2.fromOffset(center.X, center.Y), ZIndex = 2 }, {
		Position = UDim2.fromOffset(center.X, center.Y),
		ZIndex = 3,
	})

	-- What comes after the landing is built on its turns under the falling card (Kept.Part), a second before the first
	-- line prints: with it, the frame a receipt opened in was 300 ms on a phone.
	local rows = table.create(#receipt.Rows)
	for index, data in receipt.Rows do
		rows[index] = Kept.Part(function(): Frame
			return row(view, data, index)
		end)
	end

	return {
		-- Over the whole screen and pressable, so nothing under it hears a press: during the reveal a press lands it
		-- all, after it continues.
		create("TextButton")({
			Name = "Dim",
			-- The design root is fitted inside the screen, so on a wider or taller one the dim reaches well past it.
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Palette.Ink,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			ZIndex = 1,
			Interactable = function()
				return state.ReceiptLeftAt() == math.huge
			end,
			BackgroundTransparency = function()
				return 1 - Look.DIM * dim()
			end,
			Activated = actions.Press,
		}),
		-- Over the dim, behind the light and the card; never shrunk with them, so it fills the screen.
		create("Frame")({
			Name = "Field",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Kept.Part(function()
				return Motes.Field(moteTheme, fieldClock, dim)
			end),
		}),
		-- Everything else, shrunk about the place's pivot when it is taller than the room.
		create("Frame")({
			Name = "Stage",
			AnchorPoint = place.Pivot / Layout.DESIGN,
			Position = UDim2.fromOffset(place.Pivot.X, place.Pivot.Y),
			Size = UDim2.fromOffset(Layout.DESIGN.X, Layout.DESIGN.Y),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UIScale")({ Scale = place.Scale }),
			back,
			front,
			create("ImageLabel")({
				Name = "Shadow",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(center.X, center.Y + Layout.CARD.Y / 2 + Layout.SHADOW_DROP),
				Size = function()
					return UDim2.fromOffset(math.round(Layout.SHADOW.X * shadow().X), Layout.SHADOW.Y)
				end,
				BackgroundTransparency = 1,
				Image = "rbxasset://textures/whiteCircle.png",
				ImageColor3 = Palette.Ink,
				ImageTransparency = function()
					return 1 - shadow().Y
				end,
				Visible = function()
					return shadow().Y > 0.01
				end,
				ZIndex = 4,
			}),
			rows,
			card(view),
			Kept.Part(function(): { Instance }
				return buttons(view, actions)
			end),
			-- Over everything they are thrown off.
			create("Frame")({
				Name = "Bursts",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 22,
				Kept.Part(function()
					return Motes.Bursts(moteTheme, clock, bursts)
				end),
			}),
		}),
	}
end

return table.freeze(Receipt)
