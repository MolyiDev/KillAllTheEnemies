--!nonstrict
-- The party's choices on the map's panel: the difficulties as four cards (each its picture, name and how much of a
-- mission's prizes it pays, or its padlock and the boss that opens it), then party size and access side by side. Each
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
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Parts)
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
	CARD_Y = 318,
	CARD_HEIGHT = 144,
	CARD_GAP = 22,
	EMBLEM = 84,
	EMBLEM_Y = 45,
	CARD_NAME_Y = 99,
	CARD_NAME_TEXT = 26,
	STATUS_Y = 125,
	STATUS_TEXT = 20,
	PADLOCK = 52,
	-- A locked card makes room for a second line: a smaller emblem, and everything up.
	LOCKED_EMBLEM = 66,
	LOCKED_EMBLEM_Y = 36,
	LOCKED_NAME_Y = 82,
	LOCKED_STATUS_Y = 106,
	LOCKED_WHERE_Y = 127,
	-- A word keeps this far off its face's edge, shrinking to fit.
	WORD_PAD = 8,
	-- The second row: party size on the left, access on the right, ROW_GAP between them.
	ROW_Y = 484,
	ROW_HEIGHT = 108,
	SIZE_WIDTH = 440,
	SIZE_GAP = 18,
	SIZE_TEXT = 52,
	SIZE_TEXT_Y = 42,
	SIZE_NAME_Y = 87,
	SIZE_NAME_TEXT = 20,
	ROW_GAP = 28,
	ACCESS_GAP = 18,
	ACCESS_GLYPH = 54,
	ACCESS_GLYPH_Y = 40,
	ACCESS_TEXT = 20,
	ACCESS_TEXT_Y = 87,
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
		ZIndex = 7,
		Text = props.Text,
	})
end

-- What a difficulty's card says under its name: its share of the prizes, or, locked, the boss that opens it.
local function status(order: number, width: number, isLocked: () -> boolean, color: () -> Color3): Frame
	return faceWord({
		Name = "Status",
		Y = function()
			return if isLocked() then Layout.LOCKED_STATUS_Y else Layout.STATUS_Y
		end,
		TextSize = Layout.STATUS_TEXT,
		Width = width,
		Color = color,
		IsVerbatim = true,
		Text = function()
			if not isLocked() then
				return Translate.F("PRIZES x{scale}", { scale = MissionsCore.PRIZE_SCALES[order] or 1 })
			end
			return Translate.T((MapsCore.DifficultyCardText(order)))
		end,
	})
end

-- A locked card's second line: the difficulty that boss is on.
local function where(order: number, width: number, isLocked: () -> boolean): Frame
	return faceWord({
		Name = "Where",
		Y = Layout.LOCKED_WHERE_Y,
		TextSize = Layout.STATUS_TEXT,
		Width = width,
		Color = Parts.LOCKED,
		IsVerbatim = true,
		Visible = isLocked,
		Text = function()
			local _, place = MapsCore.DifficultyCardText(order)
			return Translate.T(place)
		end,
	})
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
		local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.DIFFICULTY_ROW, order))
		local color = Parts.DIFFICULTY_COLORS[difficulty] or Palette.Green
		-- Lavender, or the colour of the slab under it once picked.
		local pickedColor = Components.SlabColor(Parts.DIFFICULTY_SLABS[difficulty] or "Go")
		local wordColor = function(): Color3
			if isLocked() then return Parts.LOCKED end
			return if isPicked() then pickedColor else Palette.Lavender
		end
		centers[order] = rowX(Layout.LEFT, Layout.WIDTH, order, count, gap)
		local center = Vector2.new(centers[order], y)

		local face = {
			Components.Picture(Parts.DIFFICULTY_PICTURES[difficulty] or EIcons.Skull, {
				Name = `Emblem{difficulty}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0, if isLocked() then Layout.LOCKED_EMBLEM_Y else Layout.EMBLEM_Y)
				end,
				Size = function()
					return Components.PictureBox(if isLocked() then Layout.LOCKED_EMBLEM else Layout.EMBLEM)
				end,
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
				Position = UDim2.new(0.5, 0, 0, Layout.LOCKED_EMBLEM_Y + 2),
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
				Y = function()
					return if isLocked() then Layout.LOCKED_NAME_Y else Layout.CARD_NAME_Y
				end,
				TextSize = Layout.CARD_NAME_TEXT,
				Width = width,
				Color = wordColor,
				Text = string.upper(difficulty),
			}),
			status(order, width, isLocked, wordColor),
			where(order, width, isLocked),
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
