--!nonstrict
-- The board over each pad once its party is made, in the lobby screens' look: the party's mission (its picture, name and
-- difficulty) with how many are on it, and under it how long until it leaves, what it is doing, and a bar draining
-- with the time. Sized in studs, so it is a sign in the world that shrinks with distance; laid out in px (BOX) and
-- fitted to however big the billboard is drawn, as the head tags are. Every motion on it is a spring, so a board
-- costs the lobby's clock nothing.
-- Over an empty pad, in its place, the words that ask players in: STEP IN TO PLAY in the world's letters over an arrow
-- down to the pad, with no plate. They keep the beat of the light on the floor's arrows (PadArt): the letters hop along
-- the words, then the arrow jabs down as the light reaches the pad (Step, on the lobby's clock).
-- Both are carried on a panel that faces the camera (facingPanel), no billboard: their words cost too much fitted again in
-- every frame it moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local facingPanel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.facingPanel)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local PadArt = require(script.Parent.Parent.PadArt)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local EPhase = PadsCore.EPhase

-- Px of the board as it is laid out.
local Layout = table.freeze({
	BOX = Vector2.new(440, 340),
	CARD_HEIGHT = 250,
	EDGE = 3,
	INSET = 16,
	NAME_TEXT = 34,
	-- Under the count, off its corner.
	PICTURE = 204,
	PICTURE_X = -100,
	PICTURE_Y = 148,
	TAG = Vector2.new(118, 28),
	TAG_TEXT = 20,
	COUNT = Vector2.new(100, 36),
	COUNT_TEXT = 20,
	COUNT_GLYPH = 20,
	PLATE_TOP = 262,
	PLATE_HEIGHT = 78,
	SECONDS_X = 74,
	SECONDS_TEXT = 40,
	STATUS_RIGHT = 20,
	STATUS_TEXT = 20,
	BAR = Vector2.new(400, 5),
	BAR_BOTTOM = 10,
})

local Tune = table.freeze({
	-- The board in studs, at BOX's ratio, how far over the pad's top its middle floats, and how far away it is drawn.
	WIDTH_STUDS = 8,
	RISE_STUDS = 8.5,
	MAX_DISTANCE_STUDS = 160,
	-- It grows in from its middle as the party is made and shrinks away as it leaves.
	SHOW_PERIOD = 0.35,
	-- A change of count or a second punches its readout, harder in the last few seconds.
	PUNCH_PERIOD = 0.3,
	PUNCH_DAMPING = 0.5,
	COUNT_PUNCH = 0.3,
	TICK = 0.14,
	TICK_LATE = 0.3,
	LATE_SECONDS = 3,
})

-- The words over an empty pad.
local Invite = table.freeze({
	-- Px: two lines, each one's middle and the arrow's from the top, far enough apart for the second line's hop to clear
	-- the first.
	BOX = Vector2.new(320, 242),
	TEXT = 64,
	LINES_Y = { 36, 118 },
	ARROW = 58,
	ARROW_Y = 200,
	-- Studs, as Tune's: read from the hall's mouth, and over the roofs of the pods behind the pad, whose white walls the
	-- letters are lost on.
	WIDTH_STUDS = 12,
	RISE_STUDS = 12.2,
	-- The beat, in seconds into each pass of the floor's light (PadArt.WAVE): when each line's letters start to hop, then
	-- the arrow draws up RISE px from RISE_AT, falls to DIP px under its place by HIT_AT, as the light gets to the pad,
	-- and is back by REST_AT.
	LINES_AT = { 0, 0.16 },
	RISE_AT = 0.4,
	FALL_AT = 0.62,
	HIT_AT = 0.76,
	REST_AT = 1.2,
	RISE = 12,
	DIP = 34,
	-- They keep it within PadArt.NEAR of the camera and in front of it (the cosine of the way to them). Between beats the
	-- letters bob on the nearest pad alone, within BOB_NEAR studs: every letter of every pad was written at each step.
	AHEAD = 0.3,
	BOB_NEAR = 80,
})

-- The words over one pad: its two lines, then its arrow; `Drop` is the px the arrow was last drawn under its place.
type TInvite = {
	Words: { WorldWords.TWords },
	IsDrawn: (boolean?) -> boolean,
	At: Vector3,
	Drop: number,
}

local Board = {}

local invites: { TInvite } = {}
-- The time of Step's last call: a line hops in the step that passes its moment.
local lastStep = 0

-- A punch on every change of `value`, by `strength(value)`.
local function punchOn(value: () -> any, strength: (any) -> number): () -> number
	local punch, strike = Hand.Kick(Tune.PUNCH_PERIOD, Tune.PUNCH_DAMPING)
	Parts.OnChange(value, function(current)
		strike(strength(current))
	end)
	return punch
end

-- Row `row` of the mission's name, lettered in its colour: the rows stand up from the card's foot, so a name of one
-- row sits where the last of two would.
local function nameRow(mission: () -> TData.TMission, row: number): Frame
	return Lettered.Words({
		Name = `Name{row}`,
		AnchorPoint = Vector2.new(0, 1),
		Position = function()
			local below = #mission().Title - row
			return UDim2.new(0, Layout.INSET, 1, -Layout.INSET + 4 - below * Layout.NAME_TEXT)
		end,
		Text = function()
			return mission().Title[row] or ""
		end,
		Size = Layout.NAME_TEXT,
		Color = function()
			return mission().Accent
		end,
		MaxWidth = Layout.BOX.X - 2 * Layout.INSET,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 8,
	})
end

local function card(pad: Types.TPadView, mission: () -> TData.TMission, difficulty: () -> string): Frame
	local count = derive(function(): string
		return `{pad.Count()}/{pad.MaxPlayers()}`
	end)
	local countPunch = punchOn(count, function()
		return Tune.COUNT_PUNCH
	end)

	return Components.Card({
		Accent = function()
			return mission().Accent
		end,
		Tint = 0.4,
		GlowTransparency = 0.7,
		Tall = true,
	}, {
		Name = "Mission",
		Size = UDim2.fromOffset(Layout.BOX.X, Layout.CARD_HEIGHT),
		ZIndex = 2,
		create("Frame")({
			Name = "Window",
			Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
			Size = UDim2.new(1, -2 * Layout.EDGE, 1, -2 * Layout.EDGE),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 4,
			Parts.MissionPicture(mission, Layout.PICTURE_X, function(): number
				return Layout.PICTURE_Y
			end, Layout.PICTURE),
			Parts.DifficultyTag(difficulty, Layout.TAG_TEXT, Layout.TAG, {
				Position = UDim2.fromOffset(Layout.INSET - 4, Layout.INSET - 4),
			}),
			Parts.Plaque({
				Name = "Count",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Layout.INSET + 4, 0, Layout.INSET - 4),
				Size = UDim2.fromOffset(Layout.COUNT.X, Layout.COUNT.Y),
				ZIndex = 6,
				Lettered.Picture({
					Picture = EIcons.Player,
					Longest = Layout.COUNT_GLYPH,
					LetterSize = Layout.COUNT_TEXT,
					Color = Palette.Lavender,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(24, Layout.COUNT.Y / 2),
					ZIndex = 7,
				}),
				Lettered.Words({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 14, 0.5, 1),
					Text = count,
					Size = Layout.COUNT_TEXT,
					Color = Palette.Lavender,
					ZIndex = 7,
					create("UIScale")({
						Scale = function()
							return 1 + countPunch()
						end,
					}),
				}),
			}),
			nameRow(mission, 1),
			nameRow(mission, 2),
		}),
	})
end

local function plate(pad: Types.TPadView): Frame
	local isFull = derive(function(): boolean
		return pad.Count() >= pad.MaxPlayers()
	end)
	local isGoing = derive(function(): boolean
		return pad.Phase() == EPhase.Teleporting
	end)
	local seconds = derive(function(): number
		return math.max(pad.Seconds(), 0)
	end)
	local tick = punchOn(seconds, function(current: number): number
		return if current <= Tune.LATE_SECONDS then Tune.TICK_LATE else Tune.TICK
	end)
	local hot = function(): Color3
		return if isFull() or isGoing() then Palette.Gold else Palette.Pink
	end
	local share = Parts.CountdownShare(seconds, pad.Total, isGoing)

	return Components.Panel({}, {
		Name = "Plate",
		Position = UDim2.fromOffset(0, Layout.PLATE_TOP),
		Size = UDim2.fromOffset(Layout.BOX.X, Layout.PLATE_HEIGHT),
		ZIndex = 2,
		Lettered.Words({
			Name = "Seconds",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, Layout.SECONDS_X, 0.5, -4),
			Text = function()
				return if isGoing() then Translate.T("GO") else `{seconds()}s`
			end,
			IsVerbatim = true,
			Size = Layout.SECONDS_TEXT,
			-- The bar's colour: pink counting, gold once the pad is full or going.
			Color = hot,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return 1 + tick()
				end,
			}),
		}),
		Lettered.Words({
			Name = "Status",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -Layout.STATUS_RIGHT, 0.5, -4),
			Text = function()
				if isGoing() then return "TELEPORTING" end
				return if isFull() then "PARTY FULL" else "WAITING FOR PLAYERS"
			end,
			Size = Layout.STATUS_TEXT,
			Color = Palette.Gold,
			TextXAlignment = Enum.TextXAlignment.Right,
			-- Clear of the seconds on its left.
			MaxWidth = Layout.BOX.X - Layout.STATUS_RIGHT - Layout.SECONDS_X - Layout.SECONDS_TEXT,
			ZIndex = 4,
		}),
		Parts.CountdownBar(share, Layout.BAR, hot, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -Layout.BAR_BOTTOM),
		}),
	})
end

type THung = {
	Name: string,
	-- Px it is laid out in, the studs that is drawn wide, and the studs its middle stands over the pad's top.
	Box: Vector2,
	Width: number,
	Rise: number,
	IsDrawn: () -> boolean,
	-- The share of its size it is drawn at (nil: whole).
	Grown: (() -> number)?,
}

-- What hangs over `pad`.
local function hung(pad: Types.TPadView, spec: THung, content: { Instance }): SurfaceGui
	local box, grown = spec.Box, spec.Grown
	local scale = source(1)

	local tall = spec.Width * box.Y / box.X
	local gui = create("SurfaceGui")({
		Name = `{spec.Name}{pad.Index}`,
		MaxDistance = Tune.MAX_DISTANCE_STUDS,
		LightInfluence = 0,
		ResetOnSpawn = false,
		-- The card's glow and the plate's shade reach past the box, which the board is laid flush in.
		ClipsDescendants = false,
		Enabled = spec.IsDrawn,
		-- The board is laid out in px; this fits it to however big its gui is drawn.
		create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			vide.changed("AbsoluteSize", function(size: Vector2)
				scale(size.X / box.X)
			end),
			create("Frame")({
				Name = "Board",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(box.X, box.Y),
				BackgroundTransparency = 1,
				create("UIScale")({
					Scale = function()
						return if grown then scale() * grown() else scale()
					end,
				}),
				content,
			}),
		}),
	})
	-- On the pad's top, then raised along the camera's up: raised in world space it drifts sideways off its pad off the
	-- screen's middle.
	local foot = pad.Part.Position + Vector3.yAxis * pad.Part.Size.Y / 2
	facingPanel.Carry(gui, foot, Vector2.new(spec.Width, tall), spec.Rise)

	return gui
end

-- `text` cut in two at the space nearest its middle, so a language's own words fall on both lines; all on the first with
-- no space in it.
local function halves(text: string): { string }
	local middle = #text / 2
	local cut: number? = nil
	for at in string.gmatch(text, "() ") do
		local place = at :: any
		if not cut or math.abs(place - middle) < math.abs(cut - middle) then cut = place end
	end
	if not cut then return { text, "" } end
	return { string.sub(text, 1, cut - 1), string.sub(text, cut + 1) }
end

local function invite(state: Types.TLobbyState, pad: Types.TPadView): SurfaceGui
	local function lettered(options: WorldWords.TOptions, y: number): WorldWords.TWords
		local made = WorldWords.new(options)
		made.Accent(Theme.Color.Action)
		made.Root.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Root.Position = UDim2.new(0.5, 0, 0, y)
		return made
	end

	local words: { WorldWords.TWords } = {}
	for index, y in Invite.LINES_Y do
		words[index] = lettered({ Name = `Line{index}`, Size = Invite.TEXT, Lean = 0, IsVerbatim = true }, y)
	end
	-- Translated whole, then cut: each line alone is no sentence.
	vide.effect(function()
		for index, text in halves(Translate.T("STEP IN TO PLAY")) do
			words[index].Set(text)
		end
	end)
	-- The lettering's arrow points right: turned down, at the pad.
	words[#words + 1] = lettered(
		{ Name = "Arrow", Size = Invite.ARROW, Lean = 0, Lead = "ArrowBold", LeadRotation = 90 },
		Invite.ARROW_Y
	)

	-- Only to who can take it: whoever is on a pad already has theirs. Step puts them away once the letters are down.
	local isAsking = derive(function(): boolean
		return state.CurrentPad() == 0 and pad.Phase() == EPhase.Empty
	end)
	local isDrawn = source(false)
	vide.effect(function()
		local isOn = isAsking()
		if isOn then isDrawn(true) end
		for _, word in words do
			if isOn then
				word.Show()
			else
				word.Hide()
			end
		end
	end)
	invites[pad.Index] = { Words = words, IsDrawn = isDrawn, At = pad.Part.Position, Drop = 0 }

	local roots = table.create(#words)
	for index, word in words do
		roots[index] = word.Root
	end

	return hung(pad, {
		Name = "PadInvite",
		Box = Invite.BOX,
		Width = Invite.WIDTH_STUDS,
		Rise = Invite.RISE_STUDS,
		IsDrawn = isDrawn,
	}, roots)
end

-- How far (px) the arrow is under its place, `at` seconds into a pass.
local function dropAt(at: number): number
	if at < Invite.RISE_AT or at >= Invite.REST_AT then return 0 end
	if at < Invite.FALL_AT then
		return -Invite.RISE * math.sin(math.pi / 2 * (at - Invite.RISE_AT) / (Invite.FALL_AT - Invite.RISE_AT))
	end
	if at < Invite.HIT_AT then
		local u = (at - Invite.FALL_AT) / (Invite.HIT_AT - Invite.FALL_AT)
		return -Invite.RISE + (Invite.RISE + Invite.DIP) * u * u
	end
	local u = (at - Invite.HIT_AT) / (Invite.REST_AT - Invite.HIT_AT)
	return Invite.DIP * (0.5 + 0.5 * math.cos(math.pi * u))
end

-- How far the words of `asked` are from the camera; nil where they rest: put away, too far, or not in front of it.
local function distanceTo(asked: TInvite, eye: Vector3, ahead: Vector3): number?
	if not asked.IsDrawn() then return nil end
	local way = asked.At - eye
	local distance = way.Magnitude
	return if distance < PadArt.NEAR and way:Dot(ahead) > Invite.AHEAD * distance then distance else nil
end

local function isAnyDrawn(words: { WorldWords.TWords }): boolean
	for _, word in words do
		if word.IsDrawn() then return true end
	end
	return false
end

-- The beat of the words over the empty pads, at `now` (UiClock, the time PadArt.Step is given).
function Board.Step(now: number)
	local view = Workspace.CurrentCamera.CFrame
	local eye, ahead = view.Position, view.LookVector
	local nearest: TInvite? = nil
	local nearestDistance = Invite.BOB_NEAR
	for _, asked in invites do
		local distance = distanceTo(asked, eye, ahead)
		if distance and distance < nearestDistance then
			nearest, nearestDistance = asked, distance
		end
	end

	local passAt = now - now % PadArt.WAVE
	local drop = math.round(dropAt(now - passAt))
	for _, asked in invites do
		if not asked.IsDrawn() then continue end
		local words = asked.Words
		if not isAnyDrawn(words) then
			asked.IsDrawn(false)
			continue
		end
		for _, word in words do
			word.SetSeen(asked == nearest)
		end
		local isSeen = distanceTo(asked, eye, ahead) ~= nil
		for index, at in Invite.LINES_AT do
			if isSeen and lastStep < passAt + at and now >= passAt + at then words[index].Hop() end
		end
		local down = if isSeen then drop else 0
		if down == asked.Drop then continue end
		asked.Drop = down
		words[#words].Root.Position = UDim2.new(0.5, 0, 0, Invite.ARROW_Y + down)
	end
	lastStep = now
end

local function board(state: Types.TLobbyState, pad: Types.TPadView): SurfaceGui
	local mission = derive(function(): TData.TMission
		return Parts.MissionOf(pad)
	end)
	local difficulty = derive(function(): string
		return MapsCore.DIFFICULTIES[pad.Difficulty()] or MapsCore.DIFFICULTIES[1]
	end)
	-- Not over the pad this player stands on: his queue screen already says all of it, and the board would hang in
	-- front of his camera.
	local isMade = derive(function(): boolean
		if state.CurrentPad() == pad.Index then return false end
		local phase = pad.Phase()
		return phase == EPhase.Open or phase == EPhase.Teleporting
	end)

	local shown = Hand.Spring(function(): number
		return if isMade() then 1 else 0
	end, Tune.SHOW_PERIOD)

	return hung(pad, {
		Name = "PadBoard",
		Box = Layout.BOX,
		Width = Tune.WIDTH_STUDS,
		Rise = Tune.RISE_STUDS,
		IsDrawn = derive(function(): boolean
			return shown() > 0.01
		end),
		Grown = function(): number
			return math.clamp(shown(), 0, 1)
		end,
	}, {
		card(pad, mission, difficulty),
		plate(pad),
	})
end

-- Each pad's board, in the pads' order, then each one's words asking players in.
function Board.Build(state: Types.TLobbyState): { SurfaceGui }
	local count = #state.Pads
	local boards = table.create(2 * count)
	for index, pad in state.Pads do
		boards[index] = board(state, pad)
		boards[count + index] = invite(state, pad)
	end

	return boards
end

return Board
