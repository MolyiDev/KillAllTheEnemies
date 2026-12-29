--!nonstrict
-- The invite list over the queue, opened by an open place's body on the pad (Ghosts) or an empty slot of the queue: the
-- party screen's panel and header (the add-friend glyph, INVITE PLAYERS), then two sections in one scroll. IN THIS
-- SERVER: every other player here as a card (their head, their names, what an invite to them stands at), invited
-- through the server. FRIENDS ONLINE: this player's Roblox friends online elsewhere (where each one is), invited through
-- Roblox's own prompt, and last the ALL FRIENDS card, Roblox's picker with every friend. A card pressed flashes, throws
-- one ring and stamps its new word; a sent invite flies off it as a paper plane into the title's glyph. It drops in as
-- the party screen does and lifts away; the pad's EXIT, over its dim, and a click on the dim shut it. Nothing is decided
-- here: a press asks, and the server (or Roblox) answers what came of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label
local EInvite = PadsCore.EInvite

-- Px at 1080, from the panel's top left unless said otherwise.
local Layout = table.freeze({
	-- The panel, from the screen's top left: it ends at 940, clear of EXIT, as every lobby panel does.
	PANEL = Vector2.new(470, 150),
	SIZE = Vector2.new(980, 790),
	-- The header, as every window's (Heading's Window title): the title row's left and middle, its glyph's middle (what
	-- a sent invite flies into), and the rule under it, 31 in from both sides.
	TITLE_ROW = Vector2.new(32, 48),
	TITLE_GLYPH = Vector2.new(50, 48),
	RULE = Vector2.new(31, 96),
	RULE_WIDTH = 918,
	-- The scroll both sections stand in, under the header's rule. Its clip reaches GLOW_ROOM past it at the sides, so
	-- the cards' glow (about 30 px) is not cut off flat along them.
	LIST = Vector2.new(15, 104),
	LIST_SIZE = Vector2.new(934, 668),
	GLOW_ROOM = 24,
	-- A section in the scroll: its title's middle and its rule from the section's top (Heading's Section), its cards
	-- WINDOW_PAD under the rule, and the room before the next section. The padding leaves a card's brackets their reach
	-- at the peak of a press (UI.md, "Brackets, picked and side by side": 14.6 down a 246 px Operate card), and so do
	-- the gaps (22.6).
	SECTION_X = 31,
	SECTION_TITLE_Y = 20,
	SECTION_RULE_Y = 45,
	SECTION_HEAD = 51,
	SECTION_GAP = 30,
	WINDOW_PAD = 15,
	CARD = Vector2.new(208, 246),
	CARD_GAP = 23,
	COLUMNS = 4,
	SCROLLBAR_X = 965,
	-- A section with no cards says why in one line (and a fainter second) this tall.
	NOTE_HEIGHT = 60,
	NOTE_TEXT = 22,
	NOTE_SUB = 20,
	-- Inside a card. The line under the name stands 10 px clear of the slab, which ends 12 px off the card's foot.
	HEAD = 120,
	HEAD_Y = 14,
	DOT = 24,
	NAME_Y = 142,
	NAME_TEXT = 22,
	USER_Y = 166,
	USER_TEXT = 20,
	SLAB = Vector2.new(178, 38),
	SLAB_Y = 196,
	SLAB_TEXT = 21,
	SLAB_GLYPH = 20,
	-- Room round the panel inside the group that fades it, for the glow and the brackets.
	MARGIN = 120,
})

local Shared = ScreenMotion.Timing
local Gesture = table.freeze({
	DIM = Shared.DIM,
	-- A card that turns up while the list is up (a player arriving, a friend coming online) grows in from nothing as a
	-- dealt card does, with its flash: never past its size (with a ring too, cards grew into each other and past the
	-- panel). One that turns up this soon after the open deals with the rest.
	ARRIVE_AFTER = 0.3,
	ARRIVE = 0.38,
	-- Cards glide to a new place along their row (one before them gone, a section above grown) on one spring. One that
	-- changes row shrinks away over MOVE_OUT and grows in at its new place over ARRIVE: slid there, it went diagonally
	-- across the grid under the cards between.
	GLIDE_PERIOD = 0.32,
	GLIDE_DAMPING = 0.75,
	MOVE_OUT = 0.14,
	-- A card whose state changes: one flash, one ring, a punch, its head hops (or shakes, turned down), its word
	-- stamps down from STAMP.
	FLASH = 0.2,
	FLASH_PEAK = 0.55,
	-- The ring stays under half the gap between two cards, so two never cross and one at the side stays in the clip.
	RING = 0.5,
	RING_GROW = 10,
	PUNCH = 0.06,
	PUNCH_PERIOD = 0.32,
	PUNCH_DAMPING = 0.45,
	-- The head's hop stays inside the card's edge: it stands HEAD_Y under the top, past the edge's few px.
	HOP = 0.4,
	HOP_PX = 6,
	SHAKE = 0.4,
	SHAKE_PX = 8,
	STAMP = 1.35,
	STAMP_SECONDS = 0.22,
	-- A card that cannot be used, pressed: the whole card shakes this far.
	REFUSE_PX = 6,
	-- The head grows a little with the card's rise.
	HEAD_RISE = 0.06,
})

-- A sent invite's paper plane: it pops off the slab (LAUNCH, rising LIFT px to OVERSHOOT of its size), then flies
-- into the title's glyph on a curve, faster and faster (FLY, eased by PULL), shrinking to LAND_SIZE; GHOSTS fainter
-- copies trail it GHOST_LAG of the flight apart. As it lands the title punches, a ring grows off the glyph and SPARKS
-- fly out against drag (SPARK_DRAG: half their reach in ln 2 / 7 = 0.1 s) and fade.
local Flight = table.freeze({
	SIZE = 72,
	LAUNCH = 0.16,
	LIFT = 26,
	OVERSHOOT = 1.25,
	FLY = 0.62,
	PULL = 1.7,
	LAND_SIZE = 0.5,
	-- The plane in its picture points up and to the right, this far above the horizontal.
	NOSE_DEG = 38,
	-- Its path's legs, each a random share of the trip within its range: the first carries it along the trip (CARRY)
	-- and up (THROW), the second comes back off the glyph (PULL_BACK) and out to one side (BEND).
	CARRY = Vector2.new(-0.05, 0.2),
	THROW = Vector2.new(0.35, 0.65),
	PULL_BACK = Vector2.new(0.1, 0.35),
	BEND = Vector2.new(0.15, 0.5),
	GHOSTS = 4,
	GHOST_LAG = 0.06,
	RING = 0.45,
	RING_FROM = 36,
	RING_GROW = 34,
	SPARKS = 8,
	-- Each spark's angle off its even share of the circle, in shares of that share.
	SPARK_JITTER = 0.4,
	SPARK_REACH = Vector2.new(38, 72),
	SPARK_DRAG = 7,
	SPARK = 0.45,
	SPARK_SIZE = 7,
	TITLE_PUNCH = 0.12,
	TITLE_PERIOD = 0.3,
	TITLE_DAMPING = 0.45,
})
-- The whole flight with its landing, for the clock.
local FLIGHT_SECONDS = Flight.LAUNCH + Flight.FLY + math.max(Flight.RING, Flight.SPARK)

-- What an invite stands at, and how its card says it: the slab's kind, its word and glyph, the card's accent, and
-- whether it can be pressed.
type TLook = { Kind: string, Word: string, Glyph: string?, Accent: Color3, IsLive: boolean }
local RED = Color3.fromRGB(230, 60, 72)
local LOOKS: { [string]: TLook } = table.freeze({
	Invite = { Kind = "Go", Word = "INVITE", Glyph = nil, Accent = Palette.Violet, IsLive = true },
	Sent = { Kind = "Steel", Word = "SENT", Glyph = EIcons.Check, Accent = Palette.Steel, IsLive = false },
	Joined = { Kind = "Gold", Word = "IN PARTY", Glyph = EIcons.Check, Accent = Palette.Gold, IsLive = false },
	Declined = { Kind = "Red", Word = "DECLINED", Glyph = nil, Accent = RED, IsLive = false },
	InParty = { Kind = "Off", Word = "IN A PARTY", Glyph = nil, Accent = Parts.LOCKED, IsLive = false },
	Full = { Kind = "Off", Word = "PARTY FULL", Glyph = nil, Accent = Parts.LOCKED, IsLive = false },
	Away = { Kind = "Off", Word = "NOT READY", Glyph = nil, Accent = Parts.LOCKED, IsLive = false },
	-- A friend online elsewhere: Roblox's prompt is up, it would not let one go, or they are in a run.
	Asking = { Kind = "Steel", Word = "INVITING", Glyph = nil, Accent = Palette.Steel, IsLive = false },
	Refused = { Kind = "Red", Word = "CAN'T INVITE", Glyph = nil, Accent = RED, IsLive = false },
	Busy = { Kind = "Off", Word = "BUSY", Glyph = nil, Accent = Parts.LOCKED, IsLive = false },
	-- ALL FRIENDS: Roblox's picker, always there.
	Picker = { Kind = "Go", Word = "INVITE", Glyph = nil, Accent = Palette.Green, IsLive = true },
})
-- The server's answers (Lobby.InviteAnswered) by the look they show.
local ANSWERS = table.freeze({
	[EInvite.Sent] = "Sent",
	[EInvite.Joined] = "Joined",
	[EInvite.Declined] = "Declined",
	[EInvite.InParty] = "InParty",
	[EInvite.Full] = "Full",
	[EInvite.Away] = "Away",
})
-- Where a friend is, as their card's second line says it, and its dot's colour.
local WHERE: { [Types.TFriendWhere]: { Word: string, Color: Color3 } } = table.freeze({
	Lobby = { Word = "IN THE LOBBY", Color = Palette.Green },
	Match = { Word = "IN A MATCH", Color = Palette.Gold },
	-- His sky blue: steel's grey read as offline.
	Online = { Word = "ONLINE", Color = Color3.fromRGB(89, 191, 255) },
})
local NO_FRIENDS: { Types.TOnlineFriend } = table.freeze({})

-- One card's makings, whoever it is for: its picture (a head by user id, else a rendered picture), its two lines, the
-- dot on its head (nil for none), what its slab says (a key of LOOKS), what a press does, its place in its grid (1 the
-- first), where it stands in the scroll (its middle, gliding there), and its row and column in the open's wave as it
-- was made.
type TCardSpec = {
	Name: string,
	UserId: number?,
	Picture: string?,
	Title: string,
	Line: string,
	LineColor: Color3,
	Dot: Color3?,
	Status: () -> string,
	Press: () -> (),
	Cell: () -> number,
	At: () -> Vector2,
	Wave: Vector2,
}

-- What every card of the list shares: the screen's clock (motionOf), a sent invite's flight, whether the list is up
-- (cards made later are arrivals), and whether a span of the scroll is in view as the screen opens.
type TList = {
	Elapsed: () -> number,
	Fly: (from: GuiObject) -> (),
	IsMounted: () -> boolean,
	IsSeen: (top: number, bottom: number) -> boolean,
}

-- One sent invite in the air, worked out as it is thrown: where it left and where it pops up to (the window's px), its
-- path's two legs, when, where each spark flies to off the glyph, and whether it has landed.
type TFlight = {
	From: Vector2,
	Launch: Vector2,
	First: Vector2,
	Second: Vector2,
	At: number,
	Sparks: { Vector2 },
	IsLanded: boolean,
}
type TPlaced = { At: Vector2, Size: number, Turn: number }

local Invite = {}

-- What an invite to `player` stands at now: where they stand first (this party, another), then the party's room, then
-- what the server last answered.
local function statusOf(state: Types.TLobbyState, player: Types.TInvitePlayer): string
	local here = state.CurrentPad()
	local onPad = state.InviteOnPad()[player.UserId] or 0
	if onPad ~= 0 then return if onPad == here then "Joined" else "InParty" end
	local pad = state.Pads[here]
	if pad and pad.Count() >= pad.MaxPlayers() then return "Full" end
	-- JOINED shows as soon as the server says so, before the body is seen on the pad.
	local answer = state.InviteResults()[player.UserId]
	return if answer then ANSWERS[answer.Result] or "Invite" else "Invite"
end

-- What a Roblox invite to `friend` stands at now: the invite asked first, then whether they are free.
local function friendStatusOf(state: Types.TLobbyState, friend: Types.TOnlineFriend): string
	local invite = state.FriendInvites()[friend.UserId]
	if invite then return invite.Phase end
	return if friend.Where == "Match" then "Busy" else "Invite"
end

-- How far in it is (0 to 1), how far off its place the panel is (above it coming in and going), and the seconds since it
-- opened or shut, held once every gesture is over.
local function motionOf(state: Types.TLobbyState): (() -> number, () -> number, () -> number)
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.InviteAt(), Shared.SETTLED)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsInviteOpen(), elapsed())
	end)
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsInviteOpen(), elapsed())
	end)

	return shown, drop, elapsed
end

-- Rows a grid of `count` cards takes, and the height of `rows` of them.
local function rowsOf(count: number): number
	return math.ceil(count / Layout.COLUMNS)
end

local function gridHeight(rows: number): number
	return rows * Layout.CARD.Y + math.max(rows - 1, 0) * Layout.CARD_GAP
end

-- The first section's cards' top in the scroll (its canvas px): the section stands at its top.
local HERE_TOP = Layout.SECTION_HEAD + Layout.WINDOW_PAD

-- Where the second section stands in the scroll, and the canvas's whole height: `here` cards in the first (none: its
-- one-line note), `friends` + 1 (ALL FRIENDS) in the second.
local function sectionsOf(here: number, friends: number): (number, number)
	local hereBody = if here > 0 then gridHeight(rowsOf(here)) else Layout.NOTE_HEIGHT
	local friendsTop = HERE_TOP + hereBody + Layout.SECTION_GAP
	local friendsCards = friendsTop + Layout.SECTION_HEAD + Layout.WINDOW_PAD
	local height = friendsCards + gridHeight(rowsOf(friends + 1)) + Layout.WINDOW_PAD

	return friendsTop, height
end

-- The middle of the card at `index` (1 the first) of a grid whose top is `top`, in the scroll's canvas px.
local function cellAt(index: number, top: number): Vector2
	local column = (index - 1) % Layout.COLUMNS
	local row = (index - 1) // Layout.COLUMNS
	local left = Layout.GLOW_ROOM + Layout.WINDOW_PAD
	return Vector2.new(
		left + column * (Layout.CARD.X + Layout.CARD_GAP) + Layout.CARD.X / 2,
		top + row * (Layout.CARD.Y + Layout.CARD_GAP) + Layout.CARD.Y / 2
	)
end

-- The first and last columns' middles, which Scrollbar.Spread moves the cards between, and how far the last column
-- moves out with no bar: its right edge to the end of the rules over it.
local FIRST_MIDDLE = cellAt(1, 0).X
local LAST_MIDDLE = cellAt(Layout.COLUMNS, 0).X
local BAR_REACH = Layout.RULE.X
	+ Layout.RULE_WIDTH
	- (Layout.LIST.X + Layout.WINDOW_PAD + Layout.COLUMNS * Layout.CARD.X + (Layout.COLUMNS - 1) * Layout.CARD_GAP)

-- The row and column (1 the first) of the card at `index` in a grid whose first row is `row` of the open's wave.
local function waveAt(index: number, row: number): Vector2
	return Vector2.new(row + (index - 1) // Layout.COLUMNS, (index - 1) % Layout.COLUMNS + 1)
end

-- The word on a card's slab and the glyph before it, stamped down as it changes.
local function slabWord(state: Types.TLobbyState, look: () -> TLook, changedAt: () -> number): Frame
	local stamped = Parts.Since(state, changedAt, Gesture.STAMP_SECONDS)
	local glyph = derive(function(): string?
		return look().Glyph
	end)
	local color = derive(function(): Color3
		return Components.SlabColor(look().Kind)
	end)

	return create("Frame")({
		Name = "Word",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Layout.SLAB_TEXT),
		BackgroundTransparency = 1,
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				return Gesture.STAMP + (1 - Gesture.STAMP) * Motion.Decelerate(stamped())
			end,
		}),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
		-- Lettered in the slab's colour; the white tick as a letter is.
		Lettered.Picture({
			Picture = function()
				return glyph() or EIcons.Check
			end,
			Longest = Layout.SLAB_GLYPH,
			LetterSize = Layout.SLAB_TEXT,
			Color = color,
			IsLetter = true,
			LayoutOrder = 1,
			Visible = function()
				return glyph() ~= nil
			end,
			ZIndex = 6,
		}),
		Lettered.Words({
			LayoutOrder = 2,
			Size = Layout.SLAB_TEXT,
			MaxWidth = Layout.SLAB.X - Layout.SLAB_GLYPH - 20,
			Color = color,
			ZIndex = 6,
			Text = function()
				return look().Word
			end,
		}),
	})
end

-- The square a card's picture stands in: a player's head (from Roblox's thumbnails) or a rendered picture, with the dot
-- saying where a friend is on its corner.
local function headOf(spec: TCardSpec, accent: () -> Color3, offset: () -> Vector2, rise: () -> number): Frame
	local size = Layout.CARD

	return create("Frame")({
		Name = "Head",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local moved = offset()
			return UDim2.fromOffset(size.X / 2 + moved.X, Layout.HEAD_Y + Layout.HEAD / 2 + moved.Y)
		end,
		Size = UDim2.fromOffset(Layout.HEAD, Layout.HEAD),
		BackgroundColor3 = Parts.PLAQUE_FACE,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				return 1 + Gesture.HEAD_RISE * rise()
			end,
		}),
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		create("UIStroke")({
			Color = accent,
			Transparency = 0.35,
			Thickness = 1.5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		if spec.UserId
			then create("ImageLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = `rbxthumb://type=AvatarHeadShot&id={spec.UserId}&w=150&h=150`,
				ZIndex = 6,
			})
			else Components.Picture(spec.Picture or EIcons.AddFriend, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.HEAD - 24),
				ZIndex = 6,
			}),
		-- On the corner, ringed in the plaque's ink so it reads on any head.
		if spec.Dot
			then create("Frame")({
				Name = "Where",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -6, 1, -6),
				Size = UDim2.fromOffset(Layout.DOT, Layout.DOT),
				BackgroundColor3 = spec.Dot,
				BorderSizePixel = 0,
				ZIndex = 7,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke")({
					Color = Parts.PLAQUE_FACE,
					Thickness = 4,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
			})
			else nil,
	})
end

-- One card: its picture, its two lines, and the slab saying what an invite stands at. Pressed while it says INVITE, it
-- asks; pressed when it cannot, it shakes. Its state changing flashes it, rings it, punches it and stamps the new word,
-- and SENT throws the paper plane.
local function card(state: Types.TLobbyState, actions: Types.TLobbyActions, spec: TCardSpec, list: TList): TextButton
	local status = derive(spec.Status)
	local look = derive(function(): TLook
		return LOOKS[status()]
	end)
	local isLive = derive(function(): boolean
		return look().IsLive
	end)
	local hand = Hand.React("Operate", isLive)

	-- Made once the list was up (not as it opened, nor with the screen): it grows in on its own rather than in the
	-- open's wave.
	local bornAt = UiClock.Now()
	local isLate = list.IsMounted()
		and vide.untrack(state.IsInviteOpen)
		and bornAt - vide.untrack(state.InviteAt) > Gesture.ARRIVE_AFTER
	local arrivedAt = source(if isLate then bornAt else -math.huge)
	local arrived = Parts.Since(state, arrivedAt, Gesture.ARRIVE)
	local wave = spec.Wave
	-- The cards in view as it opens grow onto their places as a diagonal wave from the grid's top left, as every
	-- screen's do (ScreenMotion.Deal); the rest are in place at once and read no clock.
	local builtY = vide.untrack(spec.At).Y
	local dealt = derive(function(): number
		if isLate then return Motion.Decelerate(arrived()) end
		if not state.IsInviteOpen() then return 1 end
		if not list.IsSeen(builtY - Layout.CARD.Y / 2, builtY + Layout.CARD.Y / 2) then return 1 end
		local delay = ScreenMotion.Deal(0, wave.X, wave.Y)
		return Motion.Decelerate(Progress(list.Elapsed(), delay, Shared.DEAL))
	end)
	local x = Hand.Spring(function(): number
		return spec.At().X
	end, Gesture.GLIDE_PERIOD, Gesture.GLIDE_DAMPING)
	local y = Hand.Spring(function(): number
		return spec.At().Y
	end, Gesture.GLIDE_PERIOD, Gesture.GLIDE_DAMPING)
	local placedAt = vide.untrack(spec.At)
	x(placedAt.X)
	y(placedAt.Y)

	local movedAt = source(-math.huge)
	local movedFrom = placedAt
	local row = derive(function(): number
		return (spec.Cell() - 1) // Layout.COLUMNS
	end)
	Parts.OnChange(row, function()
		local target = vide.untrack(spec.At)
		if vide.untrack(state.IsInviteOpen) then
			movedFrom = Vector2.new(vide.untrack(x), vide.untrack(y))
			movedAt(UiClock.Now())
			actions.Stir(Gesture.MOVE_OUT + Gesture.ARRIVE + 0.1)
		end
		x(target.X)
		y(target.Y)
	end)
	local movedOut = Parts.Since(state, movedAt, Gesture.MOVE_OUT)
	local movedIn = Parts.Since(state, movedAt, Gesture.ARRIVE, Gesture.MOVE_OUT)
	local isLeaving = derive(function(): boolean
		return movedOut() < 1
	end)
	-- 1 at rest; shrinking away at the old place, then growing in at the new.
	local move = derive(function(): number
		if isLeaving() then return 1 - Motion.Accelerate(movedOut()) end
		return Motion.Decelerate(movedIn())
	end)

	local changedAt = source(-math.huge)
	local refusedAt = source(-math.huge)
	local punch, strikePunch = Hand.Kick(Gesture.PUNCH_PERIOD, Gesture.PUNCH_DAMPING)
	local slab: Frame
	Parts.OnChange(status, function(current: string)
		changedAt(UiClock.Now())
		strikePunch(Gesture.PUNCH)
		actions.Stir(Gesture.RING + 0.1)
		if current == "Sent" then list.Fly(slab) end
	end)
	if isLate then actions.Stir(Gesture.ARRIVE + 0.1) end
	local flashed = Parts.Since(state, function(): number
		return math.max(changedAt(), arrivedAt())
	end, Gesture.FLASH)
	local ringed = Parts.Since(state, changedAt, Gesture.RING)
	local moved = Parts.Since(state, changedAt, math.max(Gesture.HOP, Gesture.SHAKE))
	local refused = Parts.Since(state, refusedAt, Gesture.SHAKE)
	-- Turned down, the head shakes; any other change, it hops.
	local headOffset = derive(function(): Vector2
		local t = moved()
		local current = status()
		if current == "Declined" or current == "Refused" then
			return Vector2.new(math.round(Gesture.SHAKE_PX * Motion.Shake(t, changedAt())), 0)
		end
		return Vector2.new(0, -math.round(Gesture.HOP_PX * Motion.Bump(t)))
	end)
	local accent = derive(function(): Color3
		return look().Accent
	end)
	local size = Layout.CARD

	slab = Components.Slab({
		Kind = function()
			return look().Kind
		end,
	}, {
		Name = "State",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(size.X / 2, Layout.SLAB_Y),
		Size = UDim2.fromOffset(Layout.SLAB.X, Layout.SLAB.Y),
		ZIndex = 5,
		Components.Sheen(hand.Glint, 5, Layout.SLAB.X / Layout.SLAB.Y),
		slabWord(state, look, changedAt),
	})

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local shake = math.round(Gesture.REFUSE_PX * Motion.Shake(refused(), refusedAt()))
			local at = if isLeaving() then movedFrom else Vector2.new(x(), y())
			return UDim2.fromOffset(math.round(at.X) + shake, math.round(at.Y))
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		-- Shrinking away, under the card gliding into its place.
		ZIndex = function()
			return if isLeaving() then 2 else 3
		end,
		Activated = function()
			if not isLive() then
				refusedAt(UiClock.Now())
				actions.Stir(Gesture.SHAKE + 0.1)
				return
			end
			hand.Commit()
			spec.Press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return dealt() * move() * hand.Scale() * (1 + punch())
			end,
		}),
		Components.Card({
			Accent = accent,
			Tint = 0.35,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.75 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
			Hand.WashLayer(hand, 4, 3),
			headOf(spec, accent, headOffset, hand.Rise),
			Lettered.Words({
				Name = "Title",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(size.X / 2, Layout.NAME_Y + Layout.NAME_TEXT / 2),
				Size = Layout.NAME_TEXT,
				MaxWidth = size.X - 24,
				Color = accent,
				ZIndex = 6,
				-- A player's card is titled with their display name, never translated; ALL FRIENDS (a picture's) is.
				IsVerbatim = spec.Picture == nil,
				Text = spec.Title,
			}),
			Label({
				Name = "Line",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(size.X / 2, Layout.USER_Y),
				Size = UDim2.fromOffset(size.X - 24, Layout.USER_TEXT),
				FontFace = Font.DisplayBold,
				TextSize = Layout.USER_TEXT,
				TextColor3 = spec.LineColor,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 6,
				Text = spec.Line,
			}),
			slab,
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = function()
					return flashed() < 1
				end,
				-- Squared and short: a longer flash reads as a pale, dead card.
				BackgroundTransparency = function()
					local t = flashed()
					return 1 - Gesture.FLASH_PEAK * (1 - t) * (1 - t)
				end,
				ZIndex = 8,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
		-- One ring, growing off the card by pixels at one weight, in its new colour.
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = math.round(Gesture.RING_GROW * Motion.Decelerate(ringed()))
				return UDim2.new(1, 2 * grow, 1, 2 * grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ringed() < 1
			end,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({ Color = accent, Thickness = 2, Transparency = ringed }),
		}),
	}) :: TextButton
end

-- A point on the cubic from `a` to `d` with legs `b` and `c`, and its heading there.
local function cubic(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: number): (Vector2, Vector2)
	local u = 1 - t
	local at = a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
	local heading = (b - a) * (3 * u * u) + (c - b) * (6 * u * t) + (d - c) * (3 * t * t)
	return at, heading
end

-- A sent invite from `from` (the window's px) thrown `at`. Its path's legs are shares of the trip (UI.md 5j): it is
-- thrown up off the slab (thrown along the trip, it went flat through the cards beside it) and comes round into the
-- glyph from either side, so planes thrown one after another do not share one path. Its sparks are thrown evenly
-- round the circle and jittered, so the star has no gap and no pattern.
local function within(range: Vector2): number
	return Motion.Lerp(range.X, range.Y, math.random())
end

local function flightFrom(from: Vector2, at: number): TFlight
	local launch = from - Vector2.new(0, Flight.LIFT)
	local to = Layout.TITLE_GLYPH
	local trip = to - launch
	local distance = trip.Magnitude
	local along = if distance > 0 then trip / distance else -Vector2.yAxis
	local side = Vector2.new(-along.Y, along.X) * (if math.random() < 0.5 then 1 else -1)

	local sparks = table.create(Flight.SPARKS)
	for spark = 1, Flight.SPARKS do
		local jitter = (2 * math.random() - 1) * Flight.SPARK_JITTER
		local angle = (spark - 1 + jitter) / Flight.SPARKS * 2 * math.pi
		sparks[spark] = Vector2.new(math.cos(angle), math.sin(angle)) * within(Flight.SPARK_REACH)
	end

	return {
		From = from,
		Launch = launch,
		First = launch + along * (distance * within(Flight.CARRY)) - Vector2.yAxis * (distance * within(Flight.THROW)),
		Second = to - along * (distance * within(Flight.PULL_BACK)) + side * (distance * within(Flight.BEND)),
		At = at,
		Sparks = sparks,
		IsLanded = false,
	}
end

-- Where a flight's plane is `age` seconds in (nil before it pops and once it has landed): its middle in the window's
-- px, its size as a share, and its turn in degrees, nose along its heading.
local function planeAt(flight: TFlight, age: number): TPlaced?
	if age < 0 or age > Flight.LAUNCH + Flight.FLY then return nil end

	local launch, first, second, to = flight.Launch, flight.First, flight.Second, Layout.TITLE_GLYPH
	if age < Flight.LAUNCH then
		local t = age / Flight.LAUNCH
		local _, heading = cubic(launch, first, second, to, 0)
		return {
			At = flight.From:Lerp(launch, Motion.Decelerate(t)),
			Size = Flight.OVERSHOOT * Motion.OutBack(t),
			Turn = math.deg(math.atan2(heading.Y, heading.X)) + Flight.NOSE_DEG,
		}
	end

	local s = (age - Flight.LAUNCH) / Flight.FLY
	local at, heading = cubic(launch, first, second, to, s ^ Flight.PULL)
	return {
		At = at,
		Size = Motion.Lerp(Flight.OVERSHOOT, Flight.LAND_SIZE, s ^ 1.5),
		Turn = math.deg(math.atan2(heading.Y, heading.X)) + Flight.NOSE_DEG,
	}
end

-- One sent invite in the air: the plane and its fading copies, then the ring and the sparks where it lands.
local function flightView(state: Types.TLobbyState, flight: TFlight, shown: () -> number): Frame
	local age = derive(function(): number
		return state.Now() - flight.At
	end)
	local landed = derive(function(): number
		return age() - Flight.LAUNCH - Flight.FLY
	end)

	local pieces: { Instance } = {}
	-- The copies first, so the plane is drawn over them.
	for ghost = Flight.GHOSTS, 0, -1 do
		local fade = if ghost == 0 then 0 else 0.45 + 0.12 * ghost
		local shrink = 1 - 0.1 * ghost
		local lag = ghost * Flight.GHOST_LAG * Flight.FLY
		local placed = derive(function(): TPlaced?
			-- A copy only once the plane is under way: in the pop it would sit on the plane.
			if ghost > 0 and age() < Flight.LAUNCH + lag then return nil end
			return planeAt(flight, age() - lag)
		end)
		table.insert(
			pieces,
			Components.Picture(EIcons.PaperPlane, {
				Name = if ghost == 0 then "Plane" else "Trail",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local at = placed()
					return if at then UDim2.fromOffset(math.round(at.At.X), math.round(at.At.Y)) else UDim2.new()
				end,
				Size = function()
					local at = placed()
					return Components.PictureBox(if at then Flight.SIZE * at.Size * shrink else 0)
				end,
				Rotation = function()
					local at = placed()
					return if at then at.Turn else 0
				end,
				ImageTransparency = function()
					return 1 - (1 - fade) * shown()
				end,
				Visible = function()
					return placed() ~= nil
				end,
				ZIndex = 20,
			})
		)
	end

	local ringed = derive(function(): number
		return math.clamp(landed() / Flight.RING, 0, 1)
	end)
	table.insert(
		pieces,
		create("Frame")({
			Name = "Landing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.TITLE_GLYPH.X, Layout.TITLE_GLYPH.Y),
			Size = function()
				local side = math.round(Flight.RING_FROM + 2 * Flight.RING_GROW * Motion.Decelerate(ringed()))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return landed() >= 0 and ringed() < 1
			end,
			ZIndex = 19,
			-- Square, as every echo of the UI (the cards' ring has the same corner).
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = Palette.Green,
				Thickness = 2,
				Transparency = function()
					return 1 - (1 - ringed()) * shown()
				end,
			}),
		})
	)

	for spark, out in flight.Sparks do
		local life = derive(function(): number
			return landed() / Flight.SPARK
		end)
		table.insert(
			pieces,
			create("Frame")({
				Name = "Spark",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local t = math.max(landed(), 0)
					local at = Layout.TITLE_GLYPH + out * (1 - math.exp(-Flight.SPARK_DRAG * t))
					return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
				end,
				Size = function()
					local side = math.max(math.round(Flight.SPARK_SIZE * (1 - life())), 1)
					return UDim2.fromOffset(side, side)
				end,
				Rotation = 45,
				BackgroundColor3 = if spark % 2 == 0 then Palette.Green else Palette.White,
				BackgroundTransparency = function()
					local t = math.clamp(life(), 0, 1)
					return 1 - (1 - t * t) * shown()
				end,
				BorderSizePixel = 0,
				Visible = function()
					local t = life()
					return t >= 0 and t < 1
				end,
				ZIndex = 19,
			})
		)
	end

	return create("Frame")({
		Name = "Flight",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 19,
		pieces,
	})
end

local function header(state: Types.TLobbyState, elapsed: () -> number, punch: () -> number): { Instance }
	-- The title slides in from the left fading up on its own clock, and the rule draws out under it; shutting, they leave
	-- with the panel.
	local slide = derive(function(): number
		return math.round(ScreenMotion.Title(state.IsInviteOpen(), elapsed(), Shared.TITLE_DELAY))
	end)
	local hidden = derive(function(): number
		if not state.IsInviteOpen() then return 0 end
		return 1 - ScreenMotion.Shown(true, elapsed(), Shared.TITLE_DELAY)
	end)
	local drawn = derive(function(): number
		return ScreenMotion.Rule(state.IsInviteOpen(), elapsed(), Shared.TITLE_DELAY)
	end)

	return {
		Heading.Title("Window", {
			Text = "INVITE PLAYERS",
			Glyph = EIcons.AddFriend,
			Slide = slide,
			Shown = function()
				return 1 - hidden()
			end,
		}, {
			Position = UDim2.fromOffset(Layout.TITLE_ROW.X, Layout.TITLE_ROW.Y),
			-- A sent invite landing in the glyph punches the title from its left, where the glyph is.
			create("UIScale")({
				Scale = function()
					return 1 + punch()
				end,
			}),
		}),
		Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = drawn }, {
			Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
			ZIndex = 4,
		}),
	}
end

-- A section's title and rule in the scroll, at `top` (gliding there), coming in on row `row` of the open's wave.
local function sectionHead(
	state: Types.TLobbyState,
	elapsed: () -> number,
	text: string,
	glyph: string,
	top: () -> number,
	row: () -> number
): { Instance }
	local at = derive(function(): number
		return ScreenMotion.Deal(0, row())
	end)
	local slide = derive(function(): number
		return ScreenMotion.Title(state.IsInviteOpen(), elapsed(), at())
	end)
	local shown = derive(function(): number
		if not state.IsInviteOpen() then return 1 end
		return ScreenMotion.Shown(true, elapsed(), at())
	end)
	local x = Layout.GLOW_ROOM + Layout.SECTION_X - Layout.LIST.X

	return {
		Heading.Title("Section", {
			Text = text,
			Glyph = glyph,
			Slide = slide,
			Shown = shown,
		}, {
			Position = function()
				return UDim2.fromOffset(x, math.round(top()) + Layout.SECTION_TITLE_Y)
			end,
		}),
		Heading.Rule({
			Width = Layout.RULE_WIDTH,
			Drawn = function()
				return ScreenMotion.Rule(state.IsInviteOpen(), elapsed(), at())
			end,
		}, {
			Position = function()
				return UDim2.fromOffset(x, math.round(top()) + Layout.SECTION_RULE_Y)
			end,
			ZIndex = 4,
		}),
	}
end

-- A section's words where its cards would be (and a second, fainter line), across `width` from `left`, on `middle`.
local function note(
	text: () -> string,
	sub: () -> string,
	left: number,
	width: () -> number,
	middle: () -> number,
	isShown: () -> boolean
): Frame
	return create("Frame")({
		Name = "Note",
		Position = function()
			return UDim2.fromOffset(left, math.round(middle()) - Layout.NOTE_HEIGHT / 2)
		end,
		Size = function()
			return UDim2.fromOffset(width(), Layout.NOTE_HEIGHT)
		end,
		BackgroundTransparency = 1,
		Visible = isShown,
		ZIndex = 4,
		Label({
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, if sub() == "" then Layout.NOTE_TEXT / 2 else 2)
			end,
			Size = UDim2.new(1, 0, 0, Layout.NOTE_TEXT),
			TextSize = Layout.NOTE_TEXT,
			TextColor3 = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Text = text,
		}),
		Label({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.5, 6),
			Size = UDim2.new(1, 0, 0, Layout.NOTE_SUB),
			FontFace = Font.DisplayBold,
			TextSize = Layout.NOTE_SUB,
			TextColor3 = Palette.Lavender,
			TextTransparency = 0.3,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = function()
				return sub() ~= ""
			end,
			ZIndex = 4,
			Text = sub,
		}),
	})
end

function Invite.Build(state: Types.TLobbyState, actions: Types.TLobbyActions): ScreenGui
	local shown, drop, elapsed = motionOf(state)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsInviteOpen(), elapsed())
	end)
	local isDrawn = derive(function(): boolean
		return shown() > 0
	end)
	local margin = Layout.MARGIN
	local list = Layout.LIST_SIZE
	-- The scroll's room for its bar (Scrollbar.Build): the cards spread into it while everybody fits.
	local room = source(1)
	local function spreadAt(at: Vector2): Vector2
		return Vector2.new(Scrollbar.Spread(at.X, FIRST_MIDDLE, LAST_MIDDLE, room(), BAR_REACH), at.Y)
	end
	local function noteWidth(width: number): () -> number
		return function(): number
			return width + Scrollbar.Widen(room(), BAR_REACH)
		end
	end

	local friends = derive(function(): { Types.TOnlineFriend }
		return state.OnlineFriends() or NO_FRIENDS
	end)
	local hereCount = derive(function(): number
		return #state.InvitePlayers()
	end)
	local friendCount = derive(function(): number
		return #friends()
	end)
	-- The second section's place, gliding as the first grows or shrinks.
	local friendsTopGoal = derive(function(): number
		return (sectionsOf(hereCount(), friendCount()))
	end)
	local friendsTop = Hand.Spring(friendsTopGoal, Gesture.GLIDE_PERIOD, Gesture.GLIDE_DAMPING)
	friendsTop(vide.untrack(friendsTopGoal))
	local friendsCards = derive(function(): number
		return friendsTop() + Layout.SECTION_HEAD + Layout.WINDOW_PAD
	end)
	-- Rows of the open's wave the first section takes (its note is one), so the second's come after.
	local hereRows = derive(function(): number
		return math.max(rowsOf(hereCount()), 1)
	end)

	-- The cards made with the screen (the players here before it was ever opened) are no arrivals.
	local hasMounted = false
	local function isMounted(): boolean
		return hasMounted
	end

	local scroll: ScrollingFrame
	-- Sent invites in the air, and the title's punch as each one lands.
	local window: Frame
	local flights = source({} :: { TFlight })
	local titlePunch, strikeTitle = Hand.Kick(Flight.TITLE_PERIOD, Flight.TITLE_DAMPING)
	local function fly(from: GuiObject)
		local scale = window.AbsoluteSize.X / Layout.SIZE.X
		if scale <= 0 then return end
		local middle = (from.AbsolutePosition + from.AbsoluteSize / 2 - window.AbsolutePosition) / scale

		local next = table.clone(vide.untrack(flights))
		table.insert(next, flightFrom(middle, UiClock.Now()))
		flights(next)
		actions.Stir(FLIGHT_SECONDS + 0.1)
	end
	-- Each plane punches the title the frame it lands, and goes once its sparks are out, so a flight over does no work.
	vide.effect(function()
		local now = state.Now()
		vide.untrack(function()
			local current = flights()
			if #current == 0 then return end
			local isOver = false
			for _, flight in current do
				local age = now - flight.At
				isOver = isOver or age >= FLIGHT_SECONDS
				if flight.IsLanded or age < Flight.LAUNCH + Flight.FLY then continue end
				flight.IsLanded = true
				strikeTitle(Flight.TITLE_PUNCH)
			end
			if not isOver then return end

			local kept = {}
			for _, flight in current do
				if now - flight.At < FLIGHT_SECONDS then table.insert(kept, flight) end
			end
			flights(kept)
		end)
	end)

	local shared: TList = {
		Elapsed = elapsed,
		Fly = fly,
		IsMounted = isMounted,
		IsSeen = Scrollbar.Seen(function()
			return scroll
		end, function(): number
			return list.Y
		end, state.InviteAt),
	}

	local function hereCard(player: Types.TInvitePlayer, index: () -> number): TextButton
		return card(state, actions, {
			Name = `Here{vide.untrack(index)}`,
			UserId = player.UserId,
			Title = player.DisplayName,
			-- Blank where a friend's card says where they are: they are here.
			Line = "",
			LineColor = Palette.Lavender,
			Status = function()
				return statusOf(state, player)
			end,
			Press = function()
				actions.InvitePlayer(player.UserId)
			end,
			Cell = index,
			At = function()
				return spreadAt(cellAt(index(), HERE_TOP))
			end,
			Wave = waveAt(vide.untrack(index), 1),
		}, shared)
	end

	local function friendCard(friend: Types.TOnlineFriend, index: () -> number): TextButton
		local where = WHERE[friend.Where]
		return card(state, actions, {
			Name = `Friend{vide.untrack(index)}`,
			UserId = friend.UserId,
			Title = friend.DisplayName,
			Line = where.Word,
			LineColor = where.Color,
			Dot = where.Color,
			Status = function()
				return friendStatusOf(state, friend)
			end,
			Press = function()
				actions.InviteFriend(friend.UserId)
			end,
			Cell = index,
			At = function()
				return spreadAt(cellAt(index(), friendsCards()))
			end,
			Wave = waveAt(vide.untrack(index), vide.untrack(hereRows) + 1),
		}, shared)
	end

	local allFriends = card(state, actions, {
		Name = "AllFriends",
		Picture = EIcons.AddFriend,
		Title = "ALL FRIENDS",
		Line = "ON ROBLOX",
		LineColor = Palette.Lavender,
		Status = function()
			return "Picker"
		end,
		Press = actions.InviteFriends,
		Cell = function(): number
			return friendCount() + 1
		end,
		At = function()
			return spreadAt(cellAt(friendCount() + 1, friendsCards()))
		end,
		Wave = waveAt(vide.untrack(friendCount) + 1, vide.untrack(hereRows) + 1),
	}, shared)

	-- Sized from the sections rather than automatically: the scrollbar reads the canvas in its own px.
	local cardsLeft = Layout.GLOW_ROOM + Layout.WINDOW_PAD
	scroll = create("ScrollingFrame")({
		Name = "Players",
		Position = UDim2.fromOffset(Layout.LIST.X - Layout.GLOW_ROOM, Layout.LIST.Y),
		Size = UDim2.fromOffset(list.X + 2 * Layout.GLOW_ROOM, list.Y),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = function()
			local _, height = sectionsOf(hereCount(), friendCount())
			return UDim2.fromOffset(0, height)
		end,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Scrollbar.EngineBarHidden,
		ZIndex = 3,
		sectionHead(state, elapsed, "IN THIS SERVER", EIcons.Squad, function()
			return 0
		end, function()
			return 1
		end),
		note(
			function()
				return "NOBODY ELSE IS IN THIS SERVER YET"
			end,
			function()
				return ""
			end,
			cardsLeft,
			noteWidth(list.X - 2 * Layout.WINDOW_PAD),
			function()
				return HERE_TOP + Layout.NOTE_HEIGHT / 2
			end,
			function()
				return hereCount() == 0
			end
		),
		vide.values(state.InvitePlayers, hereCard),
		sectionHead(state, elapsed, "FRIENDS ONLINE", EIcons.Friends, friendsTop, function()
			return hereRows() + 1
		end),
		vide.values(friends, friendCard),
		allFriends,
		-- Beside ALL FRIENDS while there is no friend card: still reading, or nobody online Roblox lets this game see.
		note(
			function()
				return if state.OnlineFriends() then "NO FRIENDS ONLINE RIGHT NOW" else "LOOKING FOR FRIENDS ONLINE..."
			end,
			function()
				return if state.OnlineFriends() then "Invite any friend from your Roblox list." else ""
			end,
			cardsLeft + Layout.CARD.X + Layout.CARD_GAP,
			noteWidth(3 * Layout.CARD.X + 2 * Layout.CARD_GAP),
			function()
				return friendsCards() + Layout.CARD.Y / 2
			end,
			function()
				return friendCount() == 0
			end
		),
	}) :: ScrollingFrame

	window = create("Frame")({
		Name = "Window",
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y + math.round(drop()))
		end,
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		Interactable = state.IsInviteOpen,
		ZIndex = 2,
		Components.FadeGroup("Chrome", shown, {
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
		}, {
			Components.Panel({ Brackets = true, Tall = true }, {
				Name = "Panel",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
				Components.Sheen(landed, 3, Layout.SIZE.X / Layout.SIZE.Y),
				header(state, elapsed, titlePunch),
				scroll,
				Scrollbar.Build(scroll, { Length = list.Y - 2 * Layout.WINDOW_PAD, Shown = shown, Room = room }, {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromOffset(Layout.SCROLLBAR_X, Layout.LIST.Y + Layout.WINDOW_PAD),
					ZIndex = 4,
				}),
			}),
		}),
		-- Over the panel and outside its fade, so a plane flies over the header's rule and past the scroll's clip.
		create("Frame")({
			Name = "Flights",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 20,
			vide.values(flights, function(flight: TFlight)
				return flightView(state, flight, shown)
			end),
		}),
	}) :: Frame

	hasMounted = true

	return create("ScreenGui")({
		Name = "Invite",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Over the queue (5), under the pad's EXIT (7), which stands over its dim and shuts it.
		DisplayOrder = 6,
		Enabled = isDrawn,
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.PageScale }),
			-- Past the screen's edges whatever its shape. Leaving, it is only a picture and takes no presses.
			create("TextButton")({
				Name = "Dim",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(4, 4),
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Modal = true,
				Text = "",
				Interactable = state.IsInviteOpen,
				BackgroundTransparency = function()
					return 1 - Gesture.DIM * shown()
				end,
				Activated = actions.CloseInvite,
			}),
			window,
		}),
	})
end

-- Seconds the panel takes to leave, and every gesture of its open: the controller keeps the clock ticking this long.
Invite.SETTLE_SECONDS = Parts.Timing.SETTLED
return Invite
