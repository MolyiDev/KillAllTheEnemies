--!nonstrict
-- What the player can use now and may not have seen, told where they look: the next gun once the Gold covers it, the
-- ultimate once its meter is full (HudTop). Its picture lands on a small plate under the crosshair with its name and its
-- key, then flies into its own card at the screen's side, so the eye learns where it is.
--
-- One of the toast's kinds (Toast): init's queue decides when it comes, so it waits its turn with the relics and the
-- upgrades and they wait for it. This draws it off state.Toast's own stamps: it holds until IN + Hold, then takes Out to
-- reach its card; an Out shorter than OUT is one cut short (bought, cast, the body down): it folds up where it is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local hudLine = require(script.Parent.Parent.Parent.Utils.hudLine)
local storyRun = require(script.Parent.Parent.Parent.Utils.storyRun)
local Types = require(script.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

-- In px at 1080.
local Layout = table.freeze({
	-- Its middle under the screen's, clear of the crosshair, and how far over a line GOOBER says over the HUD it keeps.
	UNDER = 124,
	OVER_LINE = 16,
	PLATE = 60,
	-- The gun's box, GunPicture.FIT's shape, and the ultimate's picture: taller than the plate, breaking out of it; and
	-- the room each takes at the plate's left end.
	GUN = Vector2.new(168, 88),
	GUN_ROOM = 146,
	ICON = 104,
	ICON_ROOM = 112,
	NAME = 32,
	NAME_MOST = 380,
	NAME_GAP = 16,
	KEY = 38,
	PAD = 12,
	GLOW = 260,
	-- A card's side, its middle off its picture's, and how far the outline thrown off it as the picture lands goes.
	CARD = 170,
	CARD_OFF = UDim2.fromOffset(-1, 25),
	ECHO = 46,
	-- The flight's two control points, for a card at the left (mirrored for the right): up and away from it first, then
	-- in over the fight.
	THROWN = Vector2.new(60, -70),
	COMING = Vector2.new(260, -90),
})

-- Seconds, from its coming.
local Timing = table.freeze({
	FALL = 0.13,
	FALL_FROM = 2,
	-- It lands squashed to this of its size and pops out of it to PEAK.
	SQUASH = 0.82,
	PEAK = 1.1,
	UNROLL = 0.2,
	KEY = 0.1,
	KEY_POP = 0.22,
	SHEEN = 0.34,
	SHEEN_SECONDS = 0.5,
	FOLD = 0.13,
	-- With the toast's own way in, it leaves 1.75 s after it came.
	HOLD = 1.49,
	OUT = 0.38,
	ECHO = 0.5,
})

local landingPop = BurstCard.Pop(Timing.SQUASH, Timing.PEAK)

local ReadyTag = {}

ReadyTag.HOLD = Timing.HOLD
ReadyTag.OUT = Timing.OUT
-- After the picture lands, the card's outline is thrown for this long: the next announcement waits for it.
ReadyTag.ECHO = Timing.ECHO

local KINDS = table.freeze({ GunReady = true, UltReady = true })

-- Whether an announcement of `kind` is drawn here and not on the toast's card.
function ReadyTag.IsKind(kind: string): boolean
	return KINDS[kind] == true
end

-- Whether a story teaches these cards itself (the tutorial).
function ReadyTag.IsTaught(): boolean
	return storyRun.IsOn()
end

-- Whether the card `kind` flies into is on the screen: a first run brings each in as it is taught.
function ReadyTag.HasCard(kind: string): boolean
	return hudLocks.Shown(if kind == "UltReady" then "Ultimate" else "Weapon")
end

local function read(value: any): any
	return if type(value) == "function" then value() else value
end

-- `toastIn` is the toast's way in (Toast.IN), `gunCard` and `ultCard` the middles of those cards' pictures now, and
-- `gunSize` and `ultSize` the sides they are drawn at there.
function ReadyTag.Build(
	state: Types.THudState,
	toastIn: number,
	gunCard: () -> UDim2,
	gunSize: number,
	ultCard: UDim2,
	ultSize: number
): Frame
	local toast = state.Toast
	local ult = state.Ultimate
	local isUlt = derive(function(): boolean
		return toast.Kind() == "UltReady"
	end)
	local isGun = derive(function(): boolean
		return toast.Kind() == "GunReady"
	end)
	-- Seconds since it came; -1 while something else, or nothing, is told.
	local t = derive(function(): number
		if not isUlt() and not isGun() then return -1 end
		local since = toast.Clock() - toast.At()
		return if since >= toastIn + toast.Hold() + toast.Out() + Timing.ECHO then -1 else since
	end)
	local leaveAt = derive(function(): number
		return toastIn + toast.Hold()
	end)
	local isCut = derive(function(): boolean
		return toast.Out() < Timing.OUT
	end)
	local landAt = derive(function(): number
		return leaveAt() + toast.Out()
	end)
	local isUp = derive(function(): boolean
		return t() >= 0 and t() < landAt()
	end)
	local gun = derive(function(): TData.TGun?
		return if isGun() then DataCore.Weapons.ById[toast.Gun()] else nil
	end)
	local accent = derive(function(): Color3
		return if isUlt() then Palette.Gold else Palette.Green
	end)
	local name = derive(function(): string
		if isUlt() then
			-- The class's words are rewritten before its id is (Types).
			state.ClassId()
			return string.upper(Translate.T(ult.Name))
		end
		local offer = state.Weapon.Offer()
		return if isGun() and offer then string.upper(Translate.T(offer.Label)) else ""
	end)

	-- No key on a touch screen: its card is what is pressed.
	local room = derive(function(): number
		return if isUlt() then Layout.ICON_ROOM else Layout.GUN_ROOM
	end)
	local width = derive(function(): number
		local words = math.min(math.ceil(TextFit.Width(name(), Layout.NAME)), Layout.NAME_MOST)
		local keyRoom = if Pad.IsTouch() then 0 else Layout.KEY + Layout.PAD
		-- Even, so its middle is on a whole px.
		return 2 * math.ceil((room() + words + Layout.NAME_GAP + keyRoom) / 2)
	end)

	-- 1 as it lands, falling to 0 over `seconds`.
	local function strike(seconds: number): number
		local since = t() - Timing.FALL
		return if since < 0 then 0 else 1 - math.min(since / seconds, 1)
	end
	-- 0 to 1: folding up as it goes, whole when it is cut short.
	local folded = derive(function(): number
		return Progress(t(), leaveAt(), if isCut() then toast.Out() else Timing.FOLD)
	end)
	-- The plate, out from behind the picture and back into it.
	local open = derive(function(): number
		if t() < 0 then return 0 end
		return Motion.Decelerate(Progress(t(), Timing.FALL, Timing.UNROLL)) * (1 - Motion.Accelerate(folded()))
	end)
	local flown = derive(function(): number
		if isCut() then return 0 end
		return Progress(t(), leaveAt() + Timing.FOLD / 2, Timing.OUT - Timing.FOLD / 2)
	end)
	-- Px it stands under the screen's middle, less what GOOBER's line needs of it.
	local under = derive(function(): number
		if t() < 0 then return Layout.UNDER end
		local height = Workspace.CurrentCamera.ViewportSize.Y / state.Scale()
		local bottom = height / 2 - Layout.UNDER - Layout.GUN.Y / 2
		return Layout.UNDER - math.round(hudLine.RoomAt(toast.Clock(), bottom, Layout.OVER_LINE))
	end)

	local function cardAt(): UDim2
		return if isUlt() then ultCard else gunCard()
	end
	local pictureAt = derive(function(): UDim2
		local home = UDim2.new(0.5, room() / 2 - width() / 2, 0.5, under())
		local k = flown()
		if k <= 0 then return home end

		-- A cubic between places on the screen's middle and its sides (UDim2s), setting off slowly.
		k *= k
		local side = if isUlt() then -1 else 1
		local finish = cardAt()
		local thrown = home + UDim2.fromOffset(side * Layout.THROWN.X, Layout.THROWN.Y)
		local coming = finish + UDim2.fromOffset(side * Layout.COMING.X, Layout.COMING.Y)
		local middle = thrown:Lerp(coming, k)
		return home:Lerp(thrown, k):Lerp(middle, k):Lerp(middle:Lerp(coming:Lerp(finish, k), k), k)
	end)
	local pictureScale = derive(function(): number
		if t() < 0 then return 0 end
		local fallen = Progress(t(), 0, Timing.FALL)
		if fallen < 1 then return Motion.Lerp(Timing.FALL_FROM, Timing.SQUASH, Motion.Accelerate(fallen)) end
		local pop = landingPop(t() - Timing.FALL)
		if isCut() then return pop * (1 - folded()) end
		local there = if isUlt() then ultSize / Layout.ICON else gunSize / Layout.GUN.X
		return pop * Motion.Lerp(1, there, flown())
	end)

	-- Heard as it lands.
	local isStruck = derive(function(): boolean
		return isUp() and t() >= Timing.FALL
	end)
	vide.effect(function()
		if not isStruck() then return end
		vide.untrack(function()
			uiSounds.Play(if isUlt() then "UltReady" else "GunReady")
		end)
	end)

	local glow = Icons.ShowcaseCells.Glow
	return create("Frame")({
		Name = "ReadyTag",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return t() >= 0
		end,
		create("Frame")({
			Name = "Plate",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return UDim2.new(0.5, -width() / 2, 0.5, under())
			end,
			Size = function()
				return UDim2.fromOffset(math.max(1, math.round(width() * open())), Layout.PLATE)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return isUp() and open() > 0.02
			end,
			ZIndex = 2,
			Components.DarkPlate({
				Glow = accent,
				GlowTransparency = function()
					return 0.55 - 0.4 * strike(0.5)
				end,
			}, { Size = UDim2.fromScale(1, 1) }),
			create("Frame")({
				Name = "Words",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 3,
				Lettered.Words({
					Name = "Name",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						return UDim2.new(0, room(), 0.5, 0)
					end,
					Size = Layout.NAME,
					MaxWidth = Layout.NAME_MOST,
					Color = function()
						return accent():Lerp(Palette.White, strike(0.45))
					end,
					Text = name,
					IsVerbatim = true,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 5,
					BackgroundTransparency = function()
						return 1 - 0.8 * strike(0.3)
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
				}),
				Components.Sheen(function(): number
					return Progress(t(), Timing.SHEEN, Timing.SHEEN_SECONDS)
				end, 4, 7),
			}),
		}),
		-- Over the plate's dark face, so a dark gun stands off it.
		create("ImageLabel")({
			Name = "Light",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = pictureAt,
			Size = UDim2.fromOffset(Layout.GLOW, Layout.GLOW),
			BackgroundTransparency = 1,
			Image = Icons.SHOWCASE,
			ImageRectOffset = glow.Offset,
			ImageRectSize = glow.Size,
			ImageColor3 = accent,
			ImageTransparency = function()
				if not isStruck() then return 1 end
				return 1 - math.max(0.8 * strike(0.5), if isCut() then 0.45 * (1 - folded()) else 0.45)
			end,
			ZIndex = 4,
		}),
		create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = pictureAt,
			Size = UDim2.fromOffset(Layout.GUN.X, Layout.GUN.Y),
			BackgroundTransparency = 1,
			Visible = isUp,
			ZIndex = 5,
			create("UIScale")({ Scale = pictureScale }),
			GunPicture.Gun(gun, {
				Rim = Palette.Green,
				Fit = GunPicture.FIT,
				Lean = GunPicture.FIT_LEAN,
				Even = true,
			}, { Name = "Gun", Size = UDim2.fromScale(1, 1) }),
			Components.Picture(function(): string?
				if not isUlt() then return nil end
				state.ClassId()
				return ult.Icon
			end, {
				Name = "Ultimate",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(Layout.ICON, Layout.ICON),
			}),
		}),
		create("Frame")({
			Name = "KeySlot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, width() / 2 - Layout.PAD - Layout.KEY / 2, 0.5, under())
			end,
			Size = UDim2.fromOffset(Layout.KEY, Layout.KEY),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = function()
				return isUp() and t() > Timing.FALL + Timing.KEY and folded() < 1
			end,
			create("UIScale")({
				Scale = function()
					return Motion.OutBack(Progress(t(), Timing.FALL + Timing.KEY, Timing.KEY_POP)) * (1 - folded())
				end,
			}),
			Components.KeyBadge(
				function(): Enum.KeyCode?
					return if isUlt() then read(ult.Key) else read(state.Keys.Upgrade)
				end,
				Layout.KEY,
				{
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
				},
				function(): Enum.KeyCode?
					return if isUlt() then read(ult.PadKey) else read(state.PadKeys.Upgrade)
				end
			),
		}),
		-- Off the card it lands in, the same px on every side.
		create("Frame")({
			Name = "Echo",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return cardAt() + Layout.CARD_OFF
			end,
			Size = function()
				local side = Layout.CARD
					+ 2 * math.round(Layout.ECHO * Motion.Decelerate(Progress(t(), landAt(), Timing.ECHO)))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return t() >= landAt() and not isCut()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			create("UIStroke")({
				Color = function()
					return accent():Lerp(Palette.White, 0.4)
				end,
				Thickness = 5,
				Transparency = function()
					return Progress(t(), landAt(), Timing.ECHO)
				end,
			}),
		}),
	})
end

-- The same, built once the loading screen has lifted or as the first one comes.
function ReadyTag.Later(state: Types.THudState, ...: any): () -> any
	local places = table.pack(...)
	return Kept.Later(function()
		return ReadyTag.Build(state, table.unpack(places, 1, places.n))
	end, function(): boolean
		return ReadyTag.IsKind(state.Toast.Kind()) and state.Toast.At() > -math.huge
	end)
end

return ReadyTag
