--!nonstrict
-- The touch fire button, drawing only (TouchFireController feeds the sources): a dark disc in a neon ring with the
-- crosshair's own corners on it, sinking and flashing while held. Held still, an open padlock rises above it with a
-- chevron pointing up at it; the finger on it swings the shackle shut, and let go there the lock drops onto the button's
-- corner: auto-fire, the ring gold and breathing, AUTO under it.
--
-- Everything is a share of the button's diameter, which follows Roblox's jump button, so it is sized for the device
-- the way the default controls are. Every stroke is white on an ink copy a pixel bigger, as the crosshair's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local round = math.round

type Source<T> = vide.Source<T>

export type TState = {
	-- Ticks while anything moves; Breath only while auto-fire is on (its ring's slow glow), so the rest stays asleep.
	Now: Source<number>,
	Breath: Source<number>,
	-- The button's middle (px from its gui's corner) and diameter (px).
	Center: Source<Vector2>,
	Size: Source<number>,
	IsShown: Source<boolean>,
	ShownAt: Source<number>,
	IsHeld: Source<boolean>,
	HeldAt: Source<number>,
	-- The lock above, up while held; the finger on it.
	IsOffered: Source<boolean>,
	OfferedAt: Source<number>,
	IsOverLock: Source<boolean>,
	OverAt: Source<number>,
	-- Auto-fire.
	IsLocked: Source<boolean>,
	LockedAt: Source<number>,
}

local FireButton = {}

-- Shares of the button's diameter.
local Look = table.freeze({
	RING = 0.05,
	-- The disc's see-through, as Roblox's own buttons are, at rest and held.
	FACE = 0.4,
	FACE_HELD = 0.15,
	-- The crosshair's corners: from the middle to a corner, each leg's length and thickness, the dot; held, they
	-- close in by SQUEEZE.
	GLYPH_REACH = 0.22,
	GLYPH_LEG = 0.13,
	GLYPH_THICK = 0.045,
	GLYPH_DOT = 0.05,
	SQUEEZE = 0.035,
	SINK = 0.07,
	-- The lock: its disc, its middle above the button's, the chevron's middle and size, the padlock's picture in its
	-- disc, how far the shackle stands swung open (degrees, anticlockwise), how much bigger the finger on it makes it,
	-- and how far round it counts as on it.
	LOCK = 0.6,
	LOCK_RISE = 1.22,
	CHEVRON_RISE = 0.74,
	CHEVRON = 0.24,
	CHEVRON_BOB = 0.05,
	PADLOCK = 0.78,
	SHACKLE_SWING = -26,
	LOCK_OVER = 1.2,
	CAPTURE = 1.4,
	-- Auto-fire's badge on the button's top right corner, and the word under it.
	BADGE = 0.36,
	BADGE_AT = Vector2.new(0.36, -0.36),
	WORD = 0.2,
	WORD_DROP = 0.66,
})

local Timing = table.freeze({
	SHOW = 0.22,
	HIDE = 0.14,
	PRESS_PERIOD = 0.12,
	FLASH = 0.18,
	OFFER = 0.24,
	WITHDRAW = 0.14,
	OVER = 0.16,
	SNAP = 0.12,
	LOCK = 0.34,
	UNLOCK = 0.2,
	BOB = 0.9,
	BREATH = 1.8,
})
-- How long after a stamp the clock must run for its gesture to land.
FireButton.LONGEST = math.max(Timing.LOCK, Timing.OFFER)
FireButton.HIDE = Timing.HIDE

local INK_OPACITY = 0.85
-- The shackle's long leg's foot, from the picture's middle as a share of its side (split_lock.py's lock.png pixels
-- 305, 453 of 1024). It swings open on that foot, the leg staying in its socket: lifted straight up, both feet left
-- their sockets and the shackle floated off the body.
local SHACKLE_PIVOT = Vector2.new(305 / 1024 - 0.5, 453 / 1024 - 0.5)

-- Where the lock's middle stands for a button at `center` `size` across, and how far from it a finger counts as on
-- it: the controller tests the touch against the same numbers the lock is drawn at.
function FireButton.LockAt(center: Vector2, size: number): (Vector2, number)
	return center - Vector2.new(0, size * Look.LOCK_RISE), size * Look.LOCK * 0.5 * Look.CAPTURE
end

-- A fresh set of sources, hidden and at rest.
function FireButton.State(): TState
	return {
		Now = source(0),
		Breath = source(0),
		Center = source(Vector2.zero),
		Size = source(0),
		IsShown = source(false),
		ShownAt = source(-math.huge),
		IsHeld = source(false),
		HeldAt = source(-math.huge),
		IsOffered = source(false),
		OfferedAt = source(-math.huge),
		IsOverLock = source(false),
		OverAt = source(-math.huge),
		IsLocked = source(false),
		LockedAt = source(-math.huge),
	}
end

-- A gesture's 0 to 1 toward `isOn`, stamped `at`: in over `inSeconds`, back out over `outSeconds`.
local function toward(state: TState, isOn: () -> boolean, at: () -> number, inSeconds: number, outSeconds: number)
	return derive(function(): number
		if isOn() then return Progress(state.Now(), at(), inSeconds) end
		return 1 - Progress(state.Now(), at(), outSeconds)
	end)
end

-- A round frame `size` px across about `center`.
local function disc(props: { [any]: any }): Frame
	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		props,
	})
end

-- One upright stroke from `rect` (left, top, right, bottom in px from the middle) as an ink copy under a face, each on
-- whole pixels. `colour` is a source or a value.
local function stroke(parent: Frame, rect: () -> Rect, colour: any)
	local function layer(isInk: boolean)
		create("Frame")({
			Parent = parent,
			BorderSizePixel = 0,
			ZIndex = if isInk then 3 else 4,
			BackgroundColor3 = if isInk then Palette.Ink else colour,
			BackgroundTransparency = if isInk then 1 - INK_OPACITY else 0,
			Position = function()
				local edges = rect()
				local ink = if isInk then 1 else 0
				return UDim2.new(0.5, round(edges.Min.X) - ink, 0.5, round(edges.Min.Y) - ink)
			end,
			Size = function()
				local edges = rect()
				local ink = if isInk then 2 else 0
				return UDim2.fromOffset(
					round(edges.Max.X) - round(edges.Min.X) + ink,
					round(edges.Max.Y) - round(edges.Min.Y) + ink
				)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		})
	end

	layer(true)
	layer(false)
end

local CORNERS = table.freeze({ Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) })

-- Four corners `reach()` px from the middle of `parent`, legs `leg()` long and `thick()` thick.
local function corners(parent: Frame, reach: () -> number, leg: () -> number, thick: () -> number, colour: any)
	for _, corner in CORNERS do
		for _, isAcross in { true, false } do
			stroke(parent, function(): Rect
				local out, length, width = reach(), leg(), thick()
				local alongX = if isAcross then length else width
				local alongY = if isAcross then width else length
				local x1, x2 = corner.X * out, corner.X * (out - alongX)
				local y1, y2 = corner.Y * out, corner.Y * (out - alongY)
				return Rect.new(math.min(x1, x2), math.min(y1, y2), math.max(x1, x2), math.max(y1, y2))
			end, colour)
		end
	end
end

function FireButton.Build(state: TState, hitArea: { [any]: any }): Frame
	local size = state.Size
	local shownT = toward(state, state.IsShown, state.ShownAt, Timing.SHOW, Timing.HIDE)
	local press = Hand.Spring(function(): number
		return if state.IsHeld() then 1 else 0
	end, Timing.PRESS_PERIOD, 0.7)
	local flash = derive(function(): number
		return Motion.Fade(state.Now(), state.HeldAt(), Timing.FLASH)
	end)
	local offerT = toward(state, state.IsOffered, state.OfferedAt, Timing.OFFER, Timing.WITHDRAW)
	local overT = toward(state, state.IsOverLock, state.OverAt, Timing.OVER, Timing.OVER)
	local lockT = toward(state, state.IsLocked, state.LockedAt, Timing.LOCK, Timing.UNLOCK)
	-- Auto-fire's slow glow: 0 to 1 and back on its own clock.
	local breath = derive(function(): number
		if not state.IsLocked() then return 0 end
		return 0.5 - 0.5 * math.cos(state.Breath() / Timing.BREATH * 2 * math.pi)
	end)
	local accent = derive(function(): Color3
		return Palette.Pink:Lerp(Palette.Gold, Motion.Out(lockT()))
	end)

	local glyph = create("Frame")({
		Name = "Glyph",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
	})
	corners(glyph, function(): number
		return size() * (Look.GLYPH_REACH - Look.SQUEEZE * press())
	end, function(): number
		return size() * Look.GLYPH_LEG
	end, function(): number
		return math.max(2, size() * Look.GLYPH_THICK)
	end, function(): Color3
		return Palette.White:Lerp(Palette.Gold, Motion.Out(lockT()))
	end)
	stroke(glyph, function(): Rect
		local half = math.max(1, size() * Look.GLYPH_DOT * 0.5)
		return Rect.new(-half, -half, half, half)
	end, Palette.White)

	-- The lock above: an open padlock in a dark disc, the shackle swinging shut under the finger.
	local lockSide = function(): number
		return size() * Look.LOCK
	end
	-- Shut on the finger with a little overshoot, so it reads as a snap.
	local shackleSwing = function(): number
		if not state.IsOverLock() then return Look.SHACKLE_SWING end
		return Look.SHACKLE_SWING * (1 - Motion.OutBack(Progress(state.Now(), state.OverAt(), Timing.SNAP)))
	end
	local lock = disc({
		Name = "Lock",
		Position = function()
			local rise = size() * Look.LOCK_RISE * (0.7 + 0.3 * Motion.Out(offerT()))
			return UDim2.new(0.5, 0, 0.5, -round(rise))
		end,
		Size = function()
			local grow = Motion.OutBack(offerT()) * Lerp(1, Look.LOCK_OVER, Motion.OutBack(overT()))
			local side = round(lockSide() * grow)
			return UDim2.fromOffset(side, side)
		end,
		-- Let go on it, it is the badge that drops onto the button: this one is gone at once, or two locks show.
		Visible = function()
			return offerT() > 0 and not (state.IsLocked() and state.LockedAt() >= state.OfferedAt())
		end,
		BackgroundColor3 = Palette.Ink,
		BackgroundTransparency = function()
			return Lerp(1, Lerp(Look.FACE, Look.FACE_HELD, overT()), Motion.Out(offerT()))
		end,
		ZIndex = 5,
		create("UIStroke")({
			Thickness = function()
				return math.max(2, round(size() * Look.RING * Lerp(0.8, 1.3, overT())))
			end,
			Color = Palette.Gold,
			Transparency = function()
				return 1 - Motion.Out(offerT()) * Lerp(0.6, 1, overT())
			end,
		}),
		Components.Picture(EIcons.LockBody, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Look.PADLOCK, Look.PADLOCK),
			ImageTransparency = function()
				return 1 - Motion.Out(offerT())
			end,
			ZIndex = 6,
		}),
		-- A GuiObject turns about its own middle, so swinging on the foot moves the middle round the foot.
		Components.Picture(EIcons.LockShackle, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local radians = math.rad(shackleSwing())
				local cos, sin = math.cos(radians), math.sin(radians)
				local out = -SHACKLE_PIVOT
				local turned = Vector2.new(out.X * cos - out.Y * sin, out.X * sin + out.Y * cos)
				local offset = (SHACKLE_PIVOT + turned) * Look.PADLOCK
				return UDim2.fromScale(0.5 + offset.X, 0.5 + offset.Y)
			end,
			Rotation = shackleSwing,
			Size = UDim2.fromScale(Look.PADLOCK, Look.PADLOCK),
			ImageTransparency = function()
				return 1 - Motion.Out(offerT())
			end,
			ZIndex = 6,
		}),
	})

	-- The chevron between: it points the way, bobbing up toward the lock, and gives way once the finger is there.
	local chevron = Components.Picture(EIcons.ArrowUp, {
		Name = "Chevron",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local bob = 0.5 - 0.5 * math.cos((state.Now() - state.OfferedAt()) / Timing.BOB * 2 * math.pi)
			return UDim2.new(0.5, 0, 0.5, -round(size() * (Look.CHEVRON_RISE + Look.CHEVRON_BOB * bob)))
		end,
		Size = function()
			local side = round(size() * Look.CHEVRON * Motion.Out(offerT()))
			return UDim2.fromOffset(side, side)
		end,
		Visible = function()
			return offerT() > 0
		end,
		ImageColor3 = Palette.Gold,
		ImageTransparency = function()
			return 1 - Motion.Out(offerT()) * (1 - overT())
		end,
		ZIndex = 5,
	})

	-- Auto-fire's padlock: it drops from where the lock stood onto the button's top right corner, shut.
	local badge = Components.Picture(EIcons.Lock, {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local t = Motion.Decelerate(lockT())
			local from = Vector2.new(0, -Look.LOCK_RISE)
			local to = Look.BADGE_AT
			local at = if state.IsLocked() then from:Lerp(to, t) else to
			return UDim2.new(0.5, round(size() * at.X), 0.5, round(size() * at.Y))
		end,
		Size = function()
			local t = lockT()
			local share = if state.IsLocked()
				then Lerp(Look.LOCK * Look.LOCK_OVER, Look.BADGE, Motion.Decelerate(t))
				else Look.BADGE * Motion.Accelerate(t)
			local side = round(size() * share)
			return UDim2.fromOffset(side, side)
		end,
		Visible = function()
			return lockT() > 0
		end,
		ZIndex = 7,
	})

	local word = create("TextLabel")({
		Name = "Auto",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.new(0.5, 0, 0.5, round(size() * Look.WORD_DROP))
		end,
		Size = function()
			return UDim2.fromOffset(round(size()), round(size() * Look.WORD))
		end,
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		Text = "AUTO",
		AutoLocalize = false,
		TextSize = function()
			return round(size() * Look.WORD)
		end,
		TextColor3 = Palette.Gold,
		TextTransparency = function()
			return 1 - Motion.Out(lockT())
		end,
		Visible = function()
			return lockT() > 0
		end,
		ZIndex = 7,
		create("UIStroke")({
			Color = Palette.Ink,
			Thickness = function()
				return math.max(1, round(size() * Look.WORD * Theme.INK_SHARE))
			end,
			Transparency = function()
				return 1 - Motion.Out(lockT())
			end,
		}),
	})

	return create("Frame")({
		Name = "FireButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local center = state.Center()
			return UDim2.fromOffset(round(center.X), round(center.Y))
		end,
		Size = function()
			local side = round(size())
			return UDim2.fromOffset(side, side)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return shownT() > 0
		end,
		create("UIScale")({
			Scale = function()
				local shown = shownT()
				local grow = if state.IsShown() then Motion.OutBack(shown) else Motion.Accelerate(shown)
				return grow * (1 - Look.SINK * press())
			end,
		}),
		disc({
			Name = "Face",
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = function()
				return Palette.Ink:Lerp(accent(), 0.55 * flash())
			end,
			BackgroundTransparency = function()
				return Lerp(Look.FACE, Look.FACE_HELD, press())
			end,
			ZIndex = 2,
			create("UIStroke")({
				Thickness = function()
					return math.max(2, round(size() * Look.RING * (1 + 0.35 * breath())))
				end,
				Color = function()
					return accent():Lerp(Palette.White, 0.5 * flash())
				end,
				Transparency = function()
					return Lerp(0.3, 0, math.max(press(), breath(), Motion.Out(lockT()) * 0.6))
				end,
			}),
			glyph,
		}),
		chevron,
		lock,
		badge,
		word,
		create("TextButton")({
			Name = "HitArea",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1.15, 1.15),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			-- The finger on it is the button's own (TouchPassController lets touches through the other buttons): a drag
			-- here is the fire button's aim, not Roblox's camera pan.
			InputSink = Enum.InputSink.All,
			ZIndex = 8,
			hitArea,
		}),
	})
end

return FireButton
