--!nonstrict
-- The party screen's choices, its right column: the difficulties as four cards (each its picture, name and best wave
-- on the picked map, or its padlock and how far the player is toward opening it), then party size and access side by
-- side. Each row is his dark plaques with one glossy slab gliding under the picked one; the picked face punches as the
-- slab arrives. A difficulty picked throws one ring off its card and heats the screen (Parts.Heat).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local spring = vide.spring
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label
local Columns = Parts.Columns

-- Px at 1080 from the panel's top left.
local Layout = table.freeze({
	DIFFICULTY_TILES = Columns.HEADER_Y + Columns.UNDER_HEADER,
	CARD_HEIGHT = 212,
	-- 25 between two cards: a card's brackets reach 17 px out under a press.
	CARD_GAP = 25,
	EMBLEM = 104,
	EMBLEM_Y = 66,
	CARD_NAME_Y = 132,
	CARD_NAME_TEXT = 28,
	STATUS_Y = 168,
	STATUS_TEXT = 20,
	STATUS_STAR = 22,
	METER = Vector2.new(140, 10),
	METER_Y = 194,
	PADLOCK = 60,
	-- A word keeps this far off its face's edge, shrinking to fit.
	WORD_PAD = 10,
	-- The second row: party size on the left, access on the right, ROW_GAP between them.
	ROW_HEADER = 414,
	ROW_TILES = 414 + Columns.UNDER_HEADER,
	ROW_TILE_HEIGHT = 106,
	SIZE_WIDTH = 440,
	SIZE_GAP = 21,
	SIZE_TEXT = 52,
	SIZE_TEXT_Y = 42,
	SIZE_NAME_Y = 84,
	SIZE_NAME_TEXT = 20,
	-- The heads after PARTY SIZE's word, lit for every player the party holds.
	HEADS_X = 214,
	HEAD_STEP = 32,
	HEAD_GLYPH = 26,
	ROW_GAP = 32,
	ACCESS_GAP = 24,
	ACCESS_GLYPH = 46,
	ACCESS_GLYPH_Y = 40,
	ACCESS_TEXT = 22,
	ACCESS_TEXT_Y = 84,
})

local Gesture = table.freeze({
	-- The slab gliding under the picked tile.
	GLIDE_PERIOD = 0.28,
	GLIDE_DAMPING = 0.85,
	-- The tiles are dealt as one wave from the column's top left (ScreenMotion.Deal): each choice is a row of it.
	DIFFICULTY_ROW = 1,
	SIZE_ROW = 2,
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
	-- The heads light one after another, outward from the last one already lit, and go out the other way.
	HEAD = 0.22,
	HEAD_STAGGER = 0.05,
	HEAD_DIM = 0.6,
})

local Picks = {}

-- One choice on a plaque, its face (`Face`, over the slab gliding between the choices) a piece of its own that grows
-- and punches with it; and the hand's scale on it, which the glider takes while it lies on this choice. A locked
-- choice (`IsLocked`) answers the hand as a button that cannot be used; it is still pressed, to be refused, and shakes
-- off `Shake` (px).
local function choice(props: {
	Name: string,
	Center: Vector2,
	Size: Vector2,
	Face: { any },
	IsPicked: () -> boolean,
	IsLocked: (() -> boolean)?,
	Shake: (() -> number)?,
	Pick: () -> (),
	Dealt: () -> number,
}): ({ Instance }, () -> number)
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
		Marks = true,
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

-- A word centred across its face at `y`, shrinking to fit WORD_PAD off its edges.
local function faceWord(props: { [any]: any }): TextLabel
	return Label({
		Name = props.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, props.Y),
		Size = UDim2.new(1, -2 * Layout.WORD_PAD, 0, props.TextSize),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextScaled = true,
		FontFace = props.FontFace,
		TextColor3 = props.Color,
		Visible = props.Visible,
		ZIndex = 7,
		Text = props.Text,
		create("UITextSizeConstraint")({ MaxTextSize = props.TextSize }),
	})
end

-- What a difficulty's card says under its name: the best wave on the picked map, or, locked, how far the wave on the
-- difficulty before it has come toward DIFFICULTY_UNLOCK_WAVE, as words and a bar.
local function status(
	state: Types.TLobbyState,
	order: number,
	isLocked: () -> boolean,
	isPicked: () -> boolean
): { any }
	local bests = derive(function(): { number }
		return state.DifficultyBests()[Parts.PickedMap(state).Name] or {}
	end)
	local need = MapsCore.DIFFICULTY_UNLOCK_WAVE
	local toward = derive(function(): number
		return math.min(bests()[order - 1] or 0, need)
	end)
	local isOpen = function(): boolean
		return not isLocked()
	end

	return {
		create("Frame")({
			Name = "Best",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, Layout.STATUS_Y),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.STATUS_TEXT),
			BackgroundTransparency = 1,
			Visible = isOpen,
			ZIndex = 7,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
			Components.Picture(EIcons.Star, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Layout.STATUS_STAR),
				Visible = function()
					return (bests()[order] or 0) > 0
				end,
				ZIndex = 7,
			}),
			Label({
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STATUS_TEXT),
				TextYAlignment = Enum.TextYAlignment.Center,
				FontFace = Font.DisplayBold,
				TextSize = Layout.STATUS_TEXT,
				TextColor3 = function()
					return if isPicked() then Palette.White else Palette.Lavender
				end,
				ZIndex = 7,
				Text = function()
					local best = bests()[order] or 0
					return if best > 0 then `BEST {best}` else "NOT PLAYED"
				end,
			}),
		}),
		faceWord({
			Name = "Toward",
			Y = Layout.STATUS_Y,
			TextSize = Layout.STATUS_TEXT,
			FontFace = Font.DisplayBold,
			Color = Palette.Lavender,
			Visible = isLocked,
			Text = function()
				return `WAVE {toward()} / {need}`
			end,
		}),
		Parts.CountdownBar(
			function(): number
				return toward() / need
			end,
			Layout.METER,
			Palette.Lavender,
			{
				Name = "TowardBar",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Layout.METER_Y),
				Visible = isLocked,
				ZIndex = 7,
			}
		),
	}
end

local function difficultyRow(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	local count = #MapsCore.DIFFICULTIES
	local gap = Layout.CARD_GAP
	local width = (Columns.RIGHT_WIDTH - gap * (count - 1)) / count
	local size = Vector2.new(width, Layout.CARD_HEIGHT)
	local y = Layout.DIFFICULTY_TILES + Layout.CARD_HEIGHT / 2
	local pieces = {}
	local centers = table.create(count)
	local scales = table.create(count)
	for order, difficulty in MapsCore.DIFFICULTIES do
		local isLocked = derive(function(): boolean
			return not Parts.IsDifficultyOpen(state, Parts.PickedMap(state), order)
		end)
		local isPicked = function(): boolean
			return state.PickDifficulty() == difficulty
		end
		local pickedAt = source(-math.huge)
		local refusedAt = source(-math.huge)
		local ringed = Parts.Since(state, pickedAt, Gesture.RING)
		local flash = Parts.Since(state, pickedAt, Gesture.FLASH)
		local refused = Parts.Since(state, refusedAt, Gesture.REFUSED)
		local shake = function(): number
			return math.round(Gesture.REFUSED_SHAKE * Motion.Shake(refused(), refusedAt()))
		end
		local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Gesture.DIFFICULTY_ROW, order))
		local color = Parts.DIFFICULTY_COLORS[difficulty] or Palette.Green
		centers[order] = rowX(Columns.RIGHT, Columns.RIGHT_WIDTH, order, count, gap)
		local center = Vector2.new(centers[order], y)

		local face = {
			Components.Picture(Parts.DIFFICULTY_PICTURES[difficulty] or EIcons.Skull, {
				Name = `Emblem{difficulty}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Layout.EMBLEM_Y),
				Size = Components.PictureBox(Layout.EMBLEM),
				ImageColor3 = function()
					return if isLocked() then Parts.LOCKED else Palette.White
				end,
				ImageTransparency = function()
					return if isLocked() then 0.35 else 0
				end,
				ZIndex = 6,
			}),
			Components.Picture(EIcons.Lock, {
				Name = "Padlock",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Layout.EMBLEM_Y + 6),
				Size = Components.PictureBox(Layout.PADLOCK),
				Rotation = function()
					local t = refused()
					return if t < 1 then Gesture.STRAIN_DEGREES * math.sin(t * math.pi * 3) * (1 - t) else 0
				end,
				Visible = isLocked,
				ZIndex = 7,
			}),
			faceWord({
				Name = "Name",
				Y = Layout.CARD_NAME_Y,
				TextSize = Layout.CARD_NAME_TEXT,
				Color = function()
					if isLocked() then return Parts.LOCKED end
					return if isPicked() then Palette.White else Palette.Lavender
				end,
				Text = string.upper(difficulty),
			}),
			status(state, order, isLocked, isPicked),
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

		pieces[#pieces + 1], scales[order] = choice({
			Name = difficulty,
			Center = center,
			Size = size,
			Face = face,
			IsPicked = isPicked,
			IsLocked = isLocked,
			Shake = shake,
			Pick = function()
				if isLocked() then
					refusedAt(UiClock.Now())
					actions.Stir(Gesture.REFUSED)
				else
					pickedAt(UiClock.Now())
					actions.Stir(Gesture.RING)
				end
				actions.PickDifficulty(difficulty)
			end,
			Dealt = dealt,
		})
		-- One ring off the card as it is picked, in its colour.
		pieces[#pieces + 1] = create("Frame")({
			Name = `{difficulty}Ring`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(center.X, center.Y),
			Size = function()
				local grow = math.round(Gesture.RING_GROW * Motion.Decelerate(ringed()))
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
		})
	end

	-- The slab wears the colour of the card it is passing, so a jump to a harder one heats up on the way there.
	pieces[#pieces + 1] = glider({
		Name = "DifficultyGlider",
		KindAt = function(x: number): string
			local slot = math.clamp(math.round((x - Columns.RIGHT - width / 2) / (width + gap)) + 1, 1, count)
			return Parts.DIFFICULTY_SLABS[MapsCore.DIFFICULTIES[slot]] or "Go"
		end,
		Picked = function(): number
			return table.find(MapsCore.DIFFICULTIES, state.PickDifficulty()) or 1
		end,
		Centers = centers,
		Scales = scales,
		Y = y,
		Size = size,
		Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Gesture.DIFFICULTY_ROW, 1)),
	})
	pieces[#pieces + 1] = Parts.Header({
		State = state,
		Elapsed = elapsed,
		Start = ScreenMotion.Deal(0, Gesture.DIFFICULTY_ROW, 1),
		At = Vector2.new(Columns.RIGHT, Columns.HEADER_Y),
		Width = Columns.RIGHT_WIDTH,
		Picture = EIcons.Skull,
		Word = "DIFFICULTY",
	})

	return pieces
end

-- A head after PARTY SIZE's word: lit while the party holds that many, lighting outward from the last one already lit
-- and going out the other way. Dealt with its header, so it grows in rather than being there from the first frame.
local function head(state: Types.TLobbyState, slot: number, dealt: () -> number): ImageLabel
	-- How lit it is, and whether it is lighting rather than going out.
	local lit = derive(function(): Vector2
		local from, to = state.PlayersFrom(), state.PickPlayers()
		local wasLit, isLit = slot <= from, slot <= to
		if wasLit == isLit then return Vector2.new(if isLit then 1 else 0, 0) end
		local order = if isLit then slot - from else from - slot + 1
		local t = Motion.Progress(state.Now(), state.PlayersAt(), Gesture.HEAD, Gesture.HEAD_STAGGER * (order - 1))
		return Vector2.new(if isLit then t else 1 - t, if isLit then 1 else 0)
	end)

	return Components.Picture(EIcons.Player, {
		Name = `Head{slot}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Columns.RIGHT + Layout.HEADS_X + (slot - 1) * Layout.HEAD_STEP,
			Layout.ROW_HEADER + Columns.HEADER / 2
		),
		Size = Components.PictureBox(Layout.HEAD_GLYPH),
		ImageColor3 = function()
			return Parts.PLAQUE_EDGE:Lerp(Palette.White, lit().X)
		end,
		ImageTransparency = function()
			return Gesture.HEAD_DIM * (1 - lit().X)
		end,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				local reading = lit()
				-- Lighting, it pops past its size and settles; going out, it only shrinks back.
				local grow = if reading.Y > 0 then Motion.OutBack(reading.X) else reading.X
				return dealt() * (0.8 + 0.2 * grow)
			end,
		}),
	})
end

local function sizeRow(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	local count = PadsCore.MAX_PLAYERS
	local width = (Layout.SIZE_WIDTH - Layout.SIZE_GAP * (count - 1)) / count
	local tile = Vector2.new(width, Layout.ROW_TILE_HEIGHT)
	local y = Layout.ROW_TILES + Layout.ROW_TILE_HEIGHT / 2
	local pieces = {}
	local centers = table.create(count)
	local scales = table.create(count)
	for slot = 1, count do
		local isPicked = function(): boolean
			return state.PickPlayers() == slot
		end
		local color = function(): Color3
			return if isPicked() then Palette.White else Palette.Lavender
		end
		centers[slot] = rowX(Columns.RIGHT, Layout.SIZE_WIDTH, slot, count, Layout.SIZE_GAP)
		pieces[#pieces + 1], scales[slot] = choice({
			Name = `Size{slot}`,
			Center = Vector2.new(centers[slot], y),
			Size = tile,
			Face = {
				faceWord({ Y = Layout.SIZE_TEXT_Y, TextSize = Layout.SIZE_TEXT, Color = color, Text = tostring(slot) }),
				faceWord({
					Y = Layout.SIZE_NAME_Y,
					TextSize = Layout.SIZE_NAME_TEXT,
					FontFace = Font.DisplayBold,
					Color = color,
					Text = Parts.PARTY_NAMES[slot] or tostring(slot),
				}),
			},
			IsPicked = isPicked,
			Pick = function()
				actions.PickPlayers(slot)
			end,
			Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Gesture.SIZE_ROW, slot)),
		})
	end

	local headerDealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Gesture.SIZE_ROW, 1))
	for slot = 1, count do
		pieces[#pieces + 1] = head(state, slot, headerDealt)
	end
	pieces[#pieces + 1] = glider({
		Name = "SizeGlider",
		KindAt = function()
			return "Pink"
		end,
		Picked = state.PickPlayers,
		Centers = centers,
		Scales = scales,
		Y = y,
		Size = tile,
		Dealt = headerDealt,
	})
	pieces[#pieces + 1] = Parts.Header({
		State = state,
		Elapsed = elapsed,
		Start = ScreenMotion.Deal(0, Gesture.SIZE_ROW, 1),
		At = Vector2.new(Columns.RIGHT, Layout.ROW_HEADER),
		Width = Layout.SIZE_WIDTH,
		Picture = EIcons.Player,
		Word = "PARTY SIZE",
	})

	return pieces
end

local function accessRow(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	local left = Columns.RIGHT + Layout.SIZE_WIDTH + Layout.ROW_GAP
	local span = Columns.RIGHT + Columns.RIGHT_WIDTH - left
	local width = (span - Layout.ACCESS_GAP) / 2
	local y = Layout.ROW_TILES + Layout.ROW_TILE_HEIGHT / 2
	local size = Vector2.new(width, Layout.ROW_TILE_HEIGHT)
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
					Color = function()
						return if isPicked() then Palette.White else Palette.Lavender
					end,
					Text = if isFriendsOnly then "FRIENDS" else "PUBLIC",
				}),
			},
			IsPicked = isPicked,
			Pick = function()
				actions.PickFriendsOnly(isFriendsOnly)
			end,
			Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Gesture.SIZE_ROW, firstColumn + order - 1)),
		})
	end

	pieces[#pieces + 1] = glider({
		Name = "AccessGlider",
		KindAt = function()
			return "Violet"
		end,
		Picked = function(): number
			return if state.PickFriendsOnly() then 2 else 1
		end,
		Centers = centers,
		Scales = scales,
		Y = y,
		Size = size,
		Dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Gesture.SIZE_ROW, firstColumn)),
	})
	pieces[#pieces + 1] = Parts.Header({
		State = state,
		Elapsed = elapsed,
		Start = ScreenMotion.Deal(0, Gesture.SIZE_ROW, firstColumn),
		At = Vector2.new(left, Layout.ROW_HEADER),
		Width = span,
		Picture = EIcons.Friends,
		Word = "ACCESS",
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
