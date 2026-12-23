--!nonstrict
-- The party's choices on the map's panel: the mission's difficulties as four cards (each its picture, name and how much
-- of the prizes it pays; the next to unlock, its padlock and the boss that opens it; the ones past it a dim padlock and
-- their name alone, until the one before them is open), then party size and access side by side. A difficulty unlocked
-- since the page last showed the mission has its padlock give there and then, and the next one tells what it asks. Each
-- row is his dark plaques with one glossy slab gliding under the picked one; the picked face punches as the slab
-- arrives. A difficulty picked throws one ring off its card and heats the screen (Parts.Heat). A friend choosing
-- with the host sees the host's picks here and presses none of them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Parts)
local padlock = require(script.Parent.Parent.Parent.Parent.Utils.padlock)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local spring = vide.spring
local Palette = Theme.Palette

-- Px at 1080 from the panel's top left.
local Layout = table.freeze({
	LEFT = 30,
	WIDTH = 728,
	CARD_Y = 384,
	CARD_HEIGHT = 144,
	CARD_GAP = 22,
	EMBLEM = 84,
	EMBLEM_Y = 45,
	CARD_NAME_Y = 99,
	CARD_NAME_TEXT = 26,
	STATUS_Y = 125,
	STATUS_TEXT = 20,
	PADLOCK = 52,
	-- One whose requirement is not told yet: its emblem and its name alone, in the card's middle.
	SEALED_EMBLEM_Y = 50,
	SEALED_NAME_Y = 108,
	-- The next to unlock makes room for its two lines: everything up.
	LOCKED_EMBLEM = 66,
	LOCKED_EMBLEM_Y = 36,
	LOCKED_NAME_Y = 82,
	LOCKED_STATUS_Y = 106,
	LOCKED_WHERE_Y = 127,
	-- A word keeps this far off its face's edge, shrinking to fit.
	WORD_PAD = 8,
	-- The second row: party size on the left, access on the right, ROW_GAP between them.
	ROW_Y = 550,
	ROW_HEIGHT = 100,
	SIZE_WIDTH = 440,
	SIZE_GAP = 18,
	SIZE_TEXT = 52,
	SIZE_TEXT_Y = 38,
	SIZE_NAME_Y = 81,
	SIZE_NAME_TEXT = 20,
	ROW_GAP = 28,
	ACCESS_GAP = 18,
	ACCESS_GLYPH = 54,
	ACCESS_GLYPH_Y = 36,
	ACCESS_TEXT = 20,
	ACCESS_TEXT_Y = 81,
})

local Gesture = table.freeze({
	-- The slab gliding under the picked tile.
	GLIDE_PERIOD = 0.28,
	GLIDE_DAMPING = 0.85,
	-- The tiles are dealt as one wave from the column's top left (ScreenMotion.Deal): each choice is a row of it.
	DIFFICULTY_ROW = 3,
	SIZE_ROW = 4,
	PUNCH_PERIOD = 0.3,
	PUNCH_DAMPING = 0.5,
	PUNCH = 0.16,
	-- A difficulty picked: one ring off its card, and a flash over its face.
	RING = 0.5,
	RING_GROW = 34,
	FLASH = 0.3,
	FLASH_PEAK = 0.45,
	-- A locked difficulty pressed: the card shakes and its padlock strains.
	REFUSED = 0.4,
	REFUSED_SHAKE = 7,
	STRAIN_DEGREES = 12,
	-- One pressed before its turn: the next to unlock answers for it.
	NUDGE = 0.4,
	NUDGE_GROW = 0.07,
	-- A card that is locked on one mission and not on the other lands again as the mission turns.
	TURN = 0.28,
	TURN_FROM = 0.86,
})

-- A difficulty unlocking, seconds from its padlock going unless said otherwise (Parts.DifficultyLock).
local Opened = table.freeze({
	-- The card draws in from the padlock's click until it goes.
	WIND = 0.05,
	-- Its skull swells out of the dark, and its name and status take an open card's places.
	BURST = 0.42,
	SETTLE = 0.36,
	SHEEN_AT = 0.1,
	SHEEN = 0.6,
	RING_GROW = 62,
	-- Lit in its colour, then cooling to a card at rest.
	LIT = 0.55,
	LIT_FOR = 0.9,
	COOL_AT = 1.1,
	COOL = 0.5,
	-- UNLOCKED! until then, what it pays after.
	WORD = 1.1,
	-- What the next one asks lands once its name has made room, its second line LINE_STEP after the first.
	LINE_AT = 0.16,
	LINE_STEP = 0.09,
})
-- Square chips thrown off the card as its padlock goes (px, px a second).
local Chip = table.freeze({
	COUNT = 14,
	SIZE_MIN = 6,
	SIZE_MAX = 12,
	SPEED = 620,
	DRAG = 4.2,
	FALL = 260,
	SPIN = 280,
	LIFE = 0.85,
})

local Picks = {}

-- One choice on a plaque, its face (`Face`, over the slab gliding between the choices) a piece of its own that grows
-- and punches with it; and the hand's scale on it, which the glider takes while it lies on this choice. A locked
-- choice (`IsLocked`) answers the hand as a button that cannot be used; it is still pressed, to be refused, and shakes
-- off `Shake` (px).
local function choice(
	props: {
		Name: string,
		Center: Vector2,
		Size: Vector2,
		Face: { any },
		IsPicked: () -> boolean,
		IsLocked: (() -> boolean)?,
		Shake: (() -> number)?,
		Pick: () -> (),
		Dealt: () -> number,
		-- It has just been unlocked: its face punches as a picked one's does.
		HasPopped: (() -> boolean)?,
	}
): ({ Instance }, () -> number)
	local isLocked = props.IsLocked or function(): boolean
		return false
	end
	local shake = props.Shake or function(): number
		return 0
	end
	local hand = Hand.React("Take", function(): boolean
		return not props.IsPicked() and not isLocked()
	end)
	local punch, strikePunch = Hand.Kick(Gesture.PUNCH_PERIOD, Gesture.PUNCH_DAMPING)
	Parts.OnChange(props.IsPicked, function(isPicked: boolean)
		if isPicked then strikePunch(Gesture.PUNCH) end
	end)
	if props.HasPopped then
		Parts.OnChange(props.HasPopped, function(hasPopped: boolean)
			if hasPopped then strikePunch(Gesture.PUNCH) end
		end)
	end
	local position = function(): UDim2
		return UDim2.fromOffset(props.Center.X + shake(), props.Center.Y)
	end
	local size = UDim2.fromOffset(props.Size.X, props.Size.Y)

	local face = create("Frame")({
		Name = `{props.Name}Face`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				return props.Dealt() * hand.Scale() * (1 + punch())
			end,
		}),
		props.Face,
	})

	local button = Components.Button({
		Name = props.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			if props.IsPicked() then return end
			hand.Commit()
			props.Pick()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return props.Dealt() * hand.Scale()
			end,
		}),
		Parts.Plaque({
			Name = "Plaque",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Components.Brackets(hand.Rise, function()
				return 0.6 - 0.3 * hand.Light()
			end, 14, props.IsPicked),
			Hand.WashLayer(hand, 5, 2),
		}),
	})

	return { button, face }, hand.Scale
end

-- The glossy slab under the picked choice of a row, gliding from one to the next. `Picked` is the picked choice's
-- place in the row; `Centers` and `Scales` are each choice's middle (px across the panel) and its hand's scale, which
-- the slab grows and presses with; `KindAt` is its slab's kind for where it is now.
local function glider(props: {
	Name: string,
	KindAt: (x: number) -> string,
	Picked: () -> number,
	Centers: { number },
	Scales: { () -> number },
	Y: number,
	Size: Vector2,
	Dealt: () -> number,
})
	local x = spring(function(): number
		return props.Centers[props.Picked()]
	end, Gesture.GLIDE_PERIOD, Gesture.GLIDE_DAMPING)
	local kind = derive(function(): string
		return props.KindAt(x())
	end)
	-- No brackets of its own: the picked tile's, under it, are the ones that answer the hand.
	return Components.Slab({
		Kind = kind,
	}, {
		Name = props.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(math.round(x()), props.Y)
		end,
		Size = UDim2.fromOffset(props.Size.X, props.Size.Y),
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				return props.Dealt() * props.Scales[props.Picked()]()
			end,
		}),
	})
end

-- The middle of choice `index` of `count`, `gap` px apart, across `width` px from `left`.
local function rowX(left: number, width: number, index: number, count: number, gap: number): number
	local each = (width - gap * (count - 1)) / count
	return left + (each + gap) * (index - 1) + each / 2
end

-- A word lettered centred across its face (`Width` px) at `Y` (a number, or a source of one), shrinking to fit WORD_PAD
-- off its edges.
local function faceWord(props: { [any]: any }): Frame
	return Lettered.Words({
		Name = props.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.new(0.5, 0, 0, if type(props.Y) == "function" then props.Y() else props.Y)
		end,
		Size = props.TextSize,
		MaxWidth = props.Width - 2 * Layout.WORD_PAD,
		Color = props.Color,
		Visible = props.Visible,
		IsVerbatim = props.IsVerbatim,
		Clock = props.Clock,
		SlamAt = props.SlamAt,
		ZIndex = 7,
		Text = props.Text,
	})
end

-- One chip thrown off a card's middle (`size` the card's), `since` seconds ago.
local function chip(since: () -> number, color: Color3, size: Vector2, index: number): Frame
	local side = math.round(Chip.SIZE_MIN + (Chip.SIZE_MAX - Chip.SIZE_MIN) * (((index * 37) % 10) / 10))
	local speed = Chip.SPEED * (0.5 + 0.5 * (((index * 59) % 10) / 10))
	local angle = (index + 0.3 * (index % 3)) / Chip.COUNT * math.pi * 2
	local way = Vector2.new(math.cos(angle), math.sin(angle))
	-- Off the card's edge, whichever side it leaves by.
	local edge = 0.4 * math.min(size.X / math.max(math.abs(way.X), 0.01), size.Y / math.max(math.abs(way.Y), 0.01))

	return create("Frame")({
		Name = "Chip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(side, side),
		BackgroundColor3 = color:Lerp(Palette.White, if index % 3 == 0 then 0.75 else 0.25),
		BorderSizePixel = 0,
		Position = function()
			local t = math.max(since(), 0)
			local out = edge + speed / Chip.DRAG * (1 - math.exp(-Chip.DRAG * t))
			return UDim2.fromOffset(math.round(way.X * out), math.round(way.Y * out + Chip.FALL * t * t))
		end,
		Rotation = function()
			return since() * Chip.SPIN * (if index % 2 == 0 then 1 else -1)
		end,
		BackgroundTransparency = function()
			return math.clamp((since() / Chip.LIFE - 0.45) / 0.55, 0, 1)
		end,
	})
end

-- The card of difficulty `Order` (MapsCore.DIFFICULTIES): its pieces, and its hand's scale. `NudgedAt`, one for the
-- row, is when a card past the next to unlock was last pressed.
local function difficultyCard(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	elapsed: () -> number,
	props: { Order: number, Center: Vector2, Size: Vector2, NudgedAt: (number?) -> number }
): ({ any }, () -> number)
	local order, center, size, nudgedAt = props.Order, props.Center, props.Size, props.NudgedAt
	local difficulty = MapsCore.DIFFICULTIES[order]
	local width = size.X
	local lock = Parts.DifficultyLock(state, order)
	local isLocked, told, since = lock.IsLocked, lock.Told, lock.Since
	local isPicked = function(): boolean
		return state.PickDifficulty() == difficulty
	end
	-- The next to unlock: what it asks for is told.
	local isNext = derive(function(): boolean
		return isLocked() and told() > 0
	end)
	local pickedAt = source(-math.huge)
	local refusedAt = source(-math.huge)
	local turnedAt = source(-math.huge)
	local ringed = Parts.Since(state, pickedAt, Gesture.RING)
	local flash = Parts.Since(state, pickedAt, Gesture.FLASH)
	local refused = Parts.Since(state, refusedAt, Gesture.REFUSED)
	local turned = Parts.Since(state, turnedAt, Gesture.TURN)
	local nudged = Parts.Since(state, nudgedAt, Gesture.NUDGE)
	local shake = function(): number
		return math.round(Gesture.REFUSED_SHAKE * Motion.Shake(refused(), refusedAt()))
	end
	local color = Parts.DIFFICULTY_COLORS[difficulty] or Palette.Green
	local pickedColor = Components.SlabColor(Parts.DIFFICULTY_SLABS[difficulty] or "Go")

	Parts.OnChange(lock.HasPopped, function(hasPopped: boolean)
		if not hasPopped then return end
		pickedAt(UiClock.Now())
		uiSounds.Unlock(order - state.UnlockFrom() - 1)
		actions.DifficultyShown(order)
	end)
	Parts.OnChange(lock.IsTelling, function(isTelling: boolean)
		if isTelling then uiSounds.Play("Deal") end
	end)
	Parts.OnChange(function(): number
		return if not isLocked() then 2 elseif isNext() then 1 else 0
	end, function()
		if UiClock.Now() - state.MissionAt() < Gesture.TURN then turnedAt(UiClock.Now()) end
	end)

	-- 0 locked to 1 open, as its padlock goes.
	local opened = derive(function(): number
		return if isLocked() then 0 else Motion.Decelerate(Motion.Progress(since(), 0, Opened.SETTLE))
	end)
	-- A Y (or a size) that is one thing sealed, another as the next to unlock and another open.
	local function between(sealed: number, asking: number, open: number): () -> number
		return derive(function(): number
			return math.round(Motion.Lerp(Motion.Lerp(sealed, asking, told()), open, opened()))
		end)
	end
	local emblemY = between(Layout.SEALED_EMBLEM_Y, Layout.LOCKED_EMBLEM_Y, Layout.EMBLEM_Y)
	local emblem = between(Layout.LOCKED_EMBLEM, Layout.LOCKED_EMBLEM, Layout.EMBLEM)
	local nameY = between(Layout.SEALED_NAME_Y, Layout.LOCKED_NAME_Y, Layout.CARD_NAME_Y)

	-- Dim past the next to unlock; lavender, the colour of the slab under it once picked, or its own as it opens.
	local wordColor = derive(function(): Color3
		if isLocked() then return Parts.LOCKED:Lerp(Palette.Lavender, 0.5 * told()) end
		if isPicked() then return pickedColor end
		return pickedColor:Lerp(Palette.Lavender, Motion.Progress(since(), Opened.COOL_AT, Opened.COOL))
	end)
	local hasWord = derive(function(): boolean
		return not isLocked() and since() < Opened.WORD
	end)
	-- When line `index` of what it asks for lands, its clock, and whether it has.
	local function lineOf(index: number): (() -> number, () -> number, () -> boolean)
		local at = derive(function(): number
			return lock.ToldAt() + Opened.LINE_AT + Opened.LINE_STEP * (index - 1)
		end)
		local clock = Parts.LandingClock(state, at)
		return at, clock, derive(function(): boolean
			return isNext() and clock() >= at()
		end)
	end
	local bossAt, _, isBossUp = lineOf(1)
	local whereAt, whereClock, isWhereUp = lineOf(2)
	-- When the line under the name last landed: told, unlocked, or what it pays after UNLOCKED!.
	local statusAt = derive(function(): number
		if isLocked() then return bossAt() end
		return lock.PoppedAt() + (if hasWord() then 0 else Opened.WORD)
	end)
	local statusClock = Parts.LandingClock(state, statusAt)
	local isBursting = derive(function(): boolean
		return lock.HasPopped() and since() < Chip.LIFE
	end)

	local landed = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.DIFFICULTY_ROW, order))
	local dealt = derive(function(): number
		local turn = Motion.Lerp(Gesture.TURN_FROM, 1, Motion.Decelerate(turned()))
		local wind = if isLocked()
			then Opened.WIND * Motion.Out(
				Motion.Progress(lock.Unlocking(), padlock.CLICK_SECONDS, padlock.OPEN_SECONDS - padlock.CLICK_SECONDS)
			)
			else 0
		local nudge = if isNext() then Gesture.NUDGE_GROW * Motion.Bump(nudged()) else 0
		return landed() * turn * (1 - wind + nudge)
	end)

	local face = {
		create("Frame")({
			Name = "Lit",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Visible = derive(function(): boolean
				return not isLocked() and since() < Opened.LIT_FOR
			end),
			BackgroundTransparency = function()
				return 1 - Opened.LIT * (1 - Motion.Out(Motion.Progress(since(), 0, Opened.LIT_FOR)))
			end,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
		Components.Picture(Parts.DIFFICULTY_PICTURES[difficulty] or EIcons.Skull, {
			Name = `Emblem{difficulty}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0, emblemY())
			end,
			Size = function()
				return Components.PictureBox(emblem())
			end,
			ImageColor3 = function()
				return if isLocked() then Parts.LOCKED else Palette.White
			end,
			ImageTransparency = function()
				return if isLocked() then 0.55 - 0.2 * told() else 0
			end,
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					return if isLocked() then 1 else 1 + Opened.BURST * (1 - opened())
				end,
			}),
		}),
		-- Dim on one past the next to unlock, coming up to the padlock that opens as it is told.
		Components.Picture(EIcons.Lock, {
			Name = "Sealed",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0, emblemY() + 2)
			end,
			Size = Components.PictureBox(Layout.PADLOCK),
			Rotation = function()
				return Gesture.STRAIN_DEGREES * Motion.Swing(refused())
			end,
			ImageColor3 = function()
				return Parts.LOCKED:Lerp(Palette.White, told())
			end,
			Visible = derive(function(): boolean
				return isLocked() and told() < 1
			end),
			ZIndex = 7,
		}),
		create("Frame")({
			Name = "Padlock",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = derive(function(): boolean
				return told() >= 1 and lock.Unlocking() < padlock.SECONDS
			end),
			ZIndex = 9,
			padlock.Build({
				Unlocking = lock.Unlocking,
				Turn = function(): number
					return Gesture.STRAIN_DEGREES * (Motion.Swing(refused()) + Motion.Swing(nudged()))
				end,
				At = Vector2.new(width / 2, Layout.LOCKED_EMBLEM_Y + 2),
				Longest = Layout.PADLOCK,
				ZIndex = 9,
			}),
		}),
		faceWord({
			Name = "Name",
			Y = nameY,
			TextSize = Layout.CARD_NAME_TEXT,
			Width = width,
			Color = wordColor,
			Text = string.upper(difficulty),
		}),
		-- Its share of the prizes, or the boss that opens it.
		faceWord({
			Name = "Status",
			Y = function()
				return if isLocked() then Layout.LOCKED_STATUS_Y else Layout.STATUS_Y
			end,
			TextSize = Layout.STATUS_TEXT,
			Width = width,
			Color = wordColor,
			IsVerbatim = true,
			Clock = statusClock,
			SlamAt = statusAt,
			Visible = derive(function(): boolean
				return not isLocked() or isBossUp()
			end),
			Text = function()
				if isLocked() then return Translate.T((MapsCore.DifficultyCardText(order))) end
				if hasWord() then return Translate.T("UNLOCKED!") end
				return Translate.F("PRIZES x{scale}", { scale = MissionsCore.PRIZE_SCALES[order] or 1 })
			end,
		}),
		-- The difficulty that boss is on.
		faceWord({
			Name = "Where",
			Y = Layout.LOCKED_WHERE_Y,
			TextSize = Layout.STATUS_TEXT,
			Width = width,
			Color = wordColor,
			IsVerbatim = true,
			Clock = whereClock,
			SlamAt = whereAt,
			Visible = isWhereUp,
			Text = function()
				local _, place = MapsCore.DifficultyCardText(order)
				return Translate.T(place)
			end,
		}),
		Components.Sheen(function(): number
			return if isLocked() then 0 else Motion.Progress(since(), Opened.SHEEN_AT, Opened.SHEEN)
		end, 8, size.X / size.Y),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			Visible = function()
				return flash() < 1
			end,
			BackgroundTransparency = function()
				return 1 - Gesture.FLASH_PEAK * (1 - Motion.Out(flash()))
			end,
			ZIndex = 8,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
	}

	local card, scale = choice({
		Name = difficulty,
		Center = center,
		Size = size,
		Face = face,
		IsPicked = isPicked,
		IsLocked = isLocked,
		Shake = shake,
		HasPopped = lock.HasPopped,
		Pick = function()
			if Parts.IsDifficultyOpen(state, Parts.PickedMission(state), order) then
				pickedAt(UiClock.Now())
				actions.Stir(Gesture.RING)
			else
				refusedAt(UiClock.Now())
				if not isNext() then nudgedAt(UiClock.Now()) end
				actions.Stir(Gesture.REFUSED)
			end
			actions.PickDifficulty(difficulty)
		end,
		Dealt = dealt,
	})

	return {
		card,
		-- One ring off the card as it is picked, in its colour, and a wider one as it unlocks.
		create("Frame")({
			Name = `{difficulty}Ring`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(center.X, center.Y),
			Size = function()
				local reach = if isBursting() then Opened.RING_GROW else Gesture.RING_GROW
				local grow = math.round(reach * Motion.Decelerate(ringed()))
				return UDim2.fromOffset(size.X + 2 * grow, size.Y + 2 * grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ringed() < 1
			end,
			ZIndex = 3,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = color,
				Thickness = 3,
				Transparency = ringed,
			}),
		}),
		create("Frame")({
			Name = `{difficulty}Chips`,
			Position = UDim2.fromOffset(center.X, center.Y),
			BackgroundTransparency = 1,
			ZIndex = 10,
			vide.show(isBursting, function()
				local chips = table.create(Chip.COUNT)
				for index = 1, Chip.COUNT do
					chips[index] = chip(since, color, size, index)
				end
				return chips
			end),
		}),
	},
		scale
end

local function difficultyRow(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	local count = #MapsCore.DIFFICULTIES
	local gap = Layout.CARD_GAP
	local width = (Layout.WIDTH - gap * (count - 1)) / count
	local size = Vector2.new(width, Layout.CARD_HEIGHT)
	local y = Layout.CARD_Y + Layout.CARD_HEIGHT / 2
	local pieces = {}
	local centers = table.create(count)
	local scales = table.create(count)
	local nudgedAt = source(-math.huge)
	for order = 1, count do
		centers[order] = rowX(Layout.LEFT, Layout.WIDTH, order, count, gap)
		pieces[order], scales[order] = difficultyCard(state, actions, elapsed, {
			Order = order,
			Center = Vector2.new(centers[order], y),
			Size = size,
			NudgedAt = nudgedAt,
		})
	end

	-- The slab wears the colour of the card it is passing, so a jump to a harder one heats up on the way there.
	pieces[#pieces + 1] = glider({
		Name = "DifficultyGlider",
		KindAt = function(x: number): string
			local slot = math.clamp(math.round((x - Layout.LEFT - width / 2) / (width + gap)) + 1, 1, count)
			return Parts.DIFFICULTY_SLABS[MapsCore.DIFFICULTIES[slot]] or "Go"
		end,
		Picked = function(): number
			return table.find(MapsCore.DIFFICULTIES, state.PickDifficulty()) or 1
		end,
		Centers = centers,
		Scales = scales,
		Y = y,
		Size = size,
		Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.DIFFICULTY_ROW, 1)),
	})
	return pieces
end

local function sizeRow(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	local count = PadsCore.MAX_PLAYERS
	local width = (Layout.SIZE_WIDTH - Layout.SIZE_GAP * (count - 1)) / count
	local tile = Vector2.new(width, Layout.ROW_HEIGHT)
	local y = Layout.ROW_Y + Layout.ROW_HEIGHT / 2
	local sizeKind = "Pink"
	local sizeColor = Components.SlabColor(sizeKind)
	local pieces = {}
	local centers = table.create(count)
	local scales = table.create(count)
	for slot = 1, count do
		local isPicked = function(): boolean
			return state.PickPlayers() == slot
		end
		-- Never smaller than who is already in it.
		local isLocked = derive(function(): boolean
			return slot < #state.Members()
		end)
		local color = function(): Color3
			if isLocked() then return Parts.LOCKED end
			return if isPicked() then sizeColor else Palette.Lavender
		end
		centers[slot] = rowX(Layout.LEFT, Layout.SIZE_WIDTH, slot, count, Layout.SIZE_GAP)
		pieces[#pieces + 1], scales[slot] = choice({
			Name = `Size{slot}`,
			Center = Vector2.new(centers[slot], y),
			Size = tile,
			Face = {
				faceWord({
					Y = Layout.SIZE_TEXT_Y,
					TextSize = Layout.SIZE_TEXT,
					Width = width,
					Color = color,
					IsVerbatim = true,
					Text = tostring(slot),
				}),
				faceWord({
					Y = Layout.SIZE_NAME_Y,
					TextSize = Layout.SIZE_NAME_TEXT,
					Width = width,
					Color = color,
					Text = Parts.PARTY_NAMES[slot] or tostring(slot),
				}),
			},
			IsPicked = isPicked,
			IsLocked = isLocked,
			Pick = function()
				actions.PickPlayers(slot)
			end,
			Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.SIZE_ROW, slot)),
		})
	end

	local firstDealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.SIZE_ROW, 1))
	pieces[#pieces + 1] = glider({
		Name = "SizeGlider",
		KindAt = function()
			return sizeKind
		end,
		Picked = state.PickPlayers,
		Centers = centers,
		Scales = scales,
		Y = y,
		Size = tile,
		Dealt = firstDealt,
	})
	return pieces
end

local function accessRow(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	local left = Layout.LEFT + Layout.SIZE_WIDTH + Layout.ROW_GAP
	local span = Layout.LEFT + Layout.WIDTH - left
	local width = (span - Layout.ACCESS_GAP) / 2
	local y = Layout.ROW_Y + Layout.ROW_HEIGHT / 2
	local size = Vector2.new(width, Layout.ROW_HEIGHT)
	local accessKind = "Violet"
	local accessColor = Components.SlabColor(accessKind)
	-- The size row's tiles are its first columns of the wave; access comes on after them.
	local firstColumn = PadsCore.MAX_PLAYERS + 1
	local pieces = {}
	local centers = table.create(2)
	local scales = table.create(2)
	for order, isFriendsOnly in { false, true } do
		local isPicked = function(): boolean
			return state.PickFriendsOnly() == isFriendsOnly
		end
		centers[order] = rowX(left, span, order, 2, Layout.ACCESS_GAP)
		pieces[#pieces + 1], scales[order] = choice({
			Name = if isFriendsOnly then "Friends" else "Public",
			Center = Vector2.new(centers[order], y),
			Size = size,
			Face = {
				Components.Picture(if isFriendsOnly then EIcons.Friends else EIcons.Squad, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0, Layout.ACCESS_GLYPH_Y),
					Size = Components.PictureBox(Layout.ACCESS_GLYPH),
					ZIndex = 7,
				}),
				faceWord({
					Y = Layout.ACCESS_TEXT_Y,
					TextSize = Layout.ACCESS_TEXT,
					Width = width,
					Color = function()
						return if isPicked() then accessColor else Palette.Lavender
					end,
					Text = if isFriendsOnly then "FRIENDS" else "PUBLIC",
				}),
			},
			IsPicked = isPicked,
			Pick = function()
				actions.PickFriendsOnly(isFriendsOnly)
			end,
			Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.SIZE_ROW, firstColumn + order - 1)),
		})
	end

	pieces[#pieces + 1] = glider({
		Name = "AccessGlider",
		KindAt = function()
			return accessKind
		end,
		Picked = function(): number
			return if state.PickFriendsOnly() then 2 else 1
		end,
		Centers = centers,
		Scales = scales,
		Y = y,
		Size = size,
		Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.SIZE_ROW, firstColumn)),
	})
	return pieces
end

function Picks.Build(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	return {
		difficultyRow(state, actions, elapsed),
		sizeRow(state, actions, elapsed),
		accessRow(state, actions, elapsed),
	}
end

return Picks
