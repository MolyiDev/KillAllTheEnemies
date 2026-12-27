--!nonstrict
-- An offer's badge on the right of the lobby: what it gives bursting out of its picture's spikes, its name lettered under
-- it, its saving slapped on the corner and the time it has left, or its price where it does not run out. No plate behind
-- it. What differs from offer to offer is its look (Looks).
--
-- The picture is drawn in pieces (cut from the offer's own picture), so each flies out of the burst and lands on its own,
-- does what it is (the prize wheel spins under its pointer, a gun kicks), and the hand spreads them. Every gesture reads state.Now, which the
-- owner writes only while one runs; at rest only the light behind it moves (state.Idle).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Timer = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Timer)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Twinkle = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Twinkle)
local Looks = require(script.Parent.Looks)
local Pieces = require(script.Parent.Pieces)
local Types = require(script.Parent.Types)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

local MIDDLE = Vector2.new(0.5, 0.5)
-- The shop's saving sticker's red.
local RED = Color3.fromRGB(240, 52, 72)

local Badge = {}

-- Px at 1080. The badge's foot stands where the player list's does, clear of CHARACTER and a phone's jump button.
local Layout = table.freeze({
	SIZE = Vector2.new(312, 276),
	-- Its middle stands under the player list's, whose width this is.
	COLUMN = 360,
	RIGHT = 12,
	BOTTOM = 760,
	-- The picture's middle from the badge's top left, and its square.
	PICTURE = Vector2.new(156, 108),
	PICTURE_SIZE = 216,
	RAYS = 330,
	RAYS_BACK = 262,
	GLOW = 300,
	TITLE_Y = 214,
	TITLE_TEXT = 40,
	TITLE_WIDTH = 304,
	TIME_Y = 254,
	TIME_TEXT = 28,
	STICKER = Vector2.new(250, 40),
	STICKER_HEIGHT = 42,
	STICKER_TEXT = 28,
	STICKER_TURN = 7,
	-- On a pad, the button that presses it, at the picture's lower right.
	PAD_KEY = 34,
	PAD_AT = Vector2.new(272, 158),
	-- Off the screen's edge, its light included.
	TRAVEL = 420,
})

-- Seconds from the burst in, unless said otherwise.
local Timing = table.freeze({
	-- Light is pulled into a point, and the spikes burst out of it.
	GATHER = 0.3,
	BURST_AT = 0.26,
	BURST = 0.36,
	ECHO = 0.5,
	-- Each piece's flight from the point to its place, and the white it lands in.
	FLY = 0.34,
	FLASH = 0.22,
	RING_DOWN = 0.6,
	-- The wheel's spin as it lands and on a call or a flick.
	SPIN_IN = 1.7,
	FLICK = 1.25,
	TITLE_AT = 1.12,
	-- The name slows into its place: it has all but landed this soon, which is when it is heard.
	TITLE_HIT = 0.04,
	SLAM = 0.2,
	STICKER_AT = 1.4,
	STICKER = 0.15,
	TIME_AT = 1.62,
	ROLL = 0.55,
	GLINT_AT = 2.05,
	GLINT = 0.65,
	-- A call: the pieces hop in a wave, the sticker is nudged, then the light crosses the name and catches the pieces.
	HOP = 0.36,
	HOP_STAGGER = 0.045,
	CALL_STICKER = 0.3,
	CALL_GLINT = 0.35,
	CALL_TWINKLE = 0.5,
	-- A press: everything thrown out and back.
	THROW = 0.55,
	-- Out of time: the words drop, the pieces are pulled back into the point.
	WORDS_OUT = 0.22,
	PULL_AT = 0.16,
	PULL = 0.3,
	PULL_STAGGER = 0.035,
	SHUT_AT = 0.62,
	SHUT = 0.24,
})

local Tune = table.freeze({
	-- Shares of the picture: the hand's spread, a press's pull in, a throw's reach, a call's hop, a landing's knock.
	SPREAD = 0.045,
	SQUEEZE = -0.05,
	THROW = 0.085,
	HOP = 0.045,
	KNOCK = 0.022,
	SPREAD_PERIOD = 0.3,
	SPREAD_DAMPING = 0.55,
	-- The wheel's whole turns, and how far its pointer is carried by each wedge (degrees).
	SPIN_TURNS = 4,
	FLICK_TURNS = 2,
	WEDGE = 45,
	POINTER = 17,
	ECHO_REACH = 0.42,
	RAYS_TURN = 6,
	RAYS_BACK_TURN = -4,
	RAYS_ALPHA = 0.5,
	RAYS_BACK_ALPHA = 0.32,
	GLOW_ALPHA = 0.55,
	SPARKS = 22,
	SPARK_SECONDS = 0.75,
	GATHERED = 14,
	-- The saving is the heaviest thing the shared stamp stamps: dB over it.
	STICKER_DB = 2,
	-- Under this many seconds left the time is pink.
	LAST_DAY = 86400,
	-- The last seconds' sound: its takes, semitones a second, the first one's dB and what each second adds.
	LAST_TAKES = 4,
	LAST_RISE = 0.35,
	LAST_DB = -4.5,
	LAST_DB_STEP = 0.5,
	-- A thing's act (Types.TAct): how long it lasts, and how far a gun's muzzle climbs as it kicks, degrees.
	ACT = 0.9,
	CLIMB = 9,
})

local STARTER = Looks.StarterPack

-- The pad's button for it: the toasts', which stand in its place, so one of the two holds it at a time.
Badge.PAD_KEY = ToastParts.PAD_KEY
Badge.FLICK_SECONDS = Timing.FLICK
Badge.ARRIVE_SECONDS = Timing.GLINT_AT + Timing.GLINT + 0.1
Badge.CALL_SECONDS = Timing.FLICK + 0.1
Badge.PRESS_SECONDS = Tune.SPARK_SECONDS + 0.1
Badge.END_SECONDS = Timing.SHUT_AT + Tune.SPARK_SECONDS
Badge.OPEN_DELAY = 0.16
-- The least saving worth a sticker, percents: the shop's card's.
Badge.LEAST_SAVING = 5
-- The highest it reaches on the 1080 page, for what stands over it on the right.
Badge.TOP = Layout.BOTTOM - Layout.SIZE.Y - 14

-- One of the badge's own sounds, which every offer shares. The ones that voice a motion are baked on it, so they are
-- changed together: Burst, WheelIn, Time and End on Timing.BURST_AT, `spin`, Timing.ROLL and PULL_AT to SHUT
-- (Assets/sounds/Review/StarterPack); a bundle's landings, its Act and the price on Timing.FLY, `acted` and the price's
-- pop (Assets/sounds/Review/Bundles).
local function play(cue: string)
	SoundsCore.PlayUINamed(STARTER.Sounds, cue)
end

-- Adds the way in's sounds to `score`, for a badge of `look` that bursts in at `at`: with its saving slapped on or not,
-- and its price or its time under it.
function Badge.AddArrival(
	score: uiSounds.TScore,
	at: number,
	look: Types.TBadgeLook,
	hasSticker: boolean,
	hasPrice: boolean
)
	local function add(after: number, group: string, cue: string)
		score.Add(at + after, function()
			SoundsCore.PlayUINamed(group, cue)
		end)
	end

	add(0, STARTER.Sounds, "Burst")
	add(Timing.TITLE_AT + Timing.TITLE_HIT, STARTER.Sounds, "Name")
	if look == STARTER then add(look.Things.Wheel.Leaves, look.Sounds, "WheelIn") end
	if hasPrice then
		add(Timing.TIME_AT, "UI.Bundles", "Price")
	else
		add(Timing.TIME_AT, STARTER.Sounds, "Time")
	end

	-- A bundle's landings have their thing's flight in them.
	local landsAfter = if look == STARTER then Timing.FLY else 0
	for _, thing in look.Things do
		if thing.Lands then add(thing.Leaves + landsAfter, look.Sounds, thing.Lands) end
	end

	-- GemA, GemB and on, each a step up from the last.
	local index = 0
	local gem = look.Things.GemA
	while gem do
		local step = index
		score.Add(at + gem.Leaves + Timing.FLY, function()
			uiSounds.Land("GemLand", step)
		end)
		index += 1
		gem = look.Things[`Gem{string.char(65 + index)}`]
	end

	if hasSticker then
		score.Add(at + Timing.STICKER_AT + Timing.STICKER, function()
			uiSounds.Play("Stamp", Tune.STICKER_DB)
		end)
	end
end

-- The Starter Pack's wheel turned by the hand or a press, or a bundle's things acting: each cutting off the last one's.
function Badge.PlayFlick(look: Types.TBadgeLook)
	SoundsCore.PlayUICut(look.Sounds, if look == STARTER then "WheelFlick" else "Act", 1)
end

function Badge.PlayPress(look: Types.TBadgeLook)
	play("Press")
	Badge.PlayFlick(look)
end

-- One of the last seconds counted, `left` of them to go: its takes in turn, each a little higher and louder.
function Badge.PlayLast(left: number)
	local counted = Timer.LAST_SECONDS - left
	SoundsCore.PlayUINamed(
		"UI.StarterPack.Last",
		`Last_{counted % Tune.LAST_TAKES + 1}`,
		2 ^ (Tune.LAST_RISE * counted / 12),
		10 ^ ((Tune.LAST_DB + Tune.LAST_DB_STEP * counted) / 20)
	)
end

-- Its time run out, in sight.
function Badge.PlayEnd()
	play("End")
end

-- 0 to 1, the same for the same index and salt.
local function scatter(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- A knock ringing down: 0 before it, out at once, then dying over about RING_DOWN.
local function knock(since: number): number
	if since <= 0 or since >= Timing.RING_DOWN then return 0 end
	return math.exp(-8 * since) * math.sin(22 * since) * 1.6 * (1 - since / Timing.RING_DOWN)
end

-- 1 at the start, falling to 0 over `seconds`; 0 before it.
local function fade(since: number, seconds: number): number
	return if since < 0 then 0 else 1 - math.min(since / seconds, 1)
end

local function turned(v: Vector2, degrees: number): Vector2
	if degrees == 0 then return v end
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	return Vector2.new(v.X * c - v.Y * s, v.X * s + v.Y * c)
end

-- "4D 23:59:12", then "23:59:12" in the last day.
local function clockOf(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	local clock = string.format("%02d:%02d:%02d", whole // 3600 % 24, whole // 60 % 60, whole % 60)
	local days = whole // Tune.LAST_DAY
	return if days > 0 then `{days}D {clock}` else clock
end

type TBeats = {
	-- Seconds since each gesture's stamp.
	Shown: () -> number,
	Called: () -> number,
	Pressed: () -> number,
	Ended: () -> number,
	-- How far its words have gone as its time runs out, 0 to 1 (dipping under 0 as they lift off).
	WordsGone: () -> number,
	-- How far the pieces stand from the point past their places, a share of the picture (times each one's Depth).
	Spread: () -> number,
	Light: () -> number,
	-- The wheel's turn, degrees.
	Wheel: () -> number,
	-- Seconds since the last call, hand or press the things act on.
	Acted: () -> number,
}

-- A spin of the wheel `since` seconds in, slowing onto the wedge it left from: degrees, 0 at rest.
local function spin(since: number, seconds: number, turns: number): number
	if since <= 0 or since >= seconds then return 0 end
	return 360 * turns * (1 - (1 - since / seconds) ^ 2.6)
end

-- Seconds since whichever of `starts` (each seconds since a beat of its own, under 0 before it) began last.
local function sinceLast(...: () -> number): () -> number
	local starts = { ... }
	return derive(function(): number
		local last = math.huge
		for _, start in starts do
			local since = start()
			if since >= 0 then last = math.min(last, since) end
		end
		return last
	end)
end

local function beatsOf(state: Types.TBadgeState, hand: Hand.TReaction): TBeats
	local function since(at: () -> number): () -> number
		return derive(function(): number
			return state.Now() - at()
		end)
	end
	local shown, pressed, ended = since(state.ShownAt), since(state.PressedAt), since(state.EndedAt)
	local called, flicked = since(state.CallAt), since(state.FlickAt)

	local held = Hand.Spring(function(): number
		if hand.IsPressed() then return Tune.SQUEEZE end
		return if hand.IsHovered() then Tune.SPREAD else 0
	end, Tune.SPREAD_PERIOD, Tune.SPREAD_DAMPING)

	return {
		Shown = shown,
		Called = called,
		Pressed = pressed,
		Ended = ended,
		WordsGone = derive(function(): number
			return Motion.InBack(Progress(ended(), 0, Timing.WORDS_OUT))
		end),
		Spread = derive(function(): number
			return held() + Tune.THROW * Motion.Bump(Motion.Out(Progress(pressed(), 0, Timing.THROW)))
		end),
		Light = hand.Light,
		Wheel = derive(function(): number
			return spin(shown() - STARTER.Things.Wheel.Leaves, Timing.SPIN_IN, Tune.SPIN_TURNS)
				+ spin(called(), Timing.FLICK, Tune.FLICK_TURNS)
				+ spin(flicked(), Timing.FLICK, Tune.FLICK_TURNS)
				+ spin(pressed(), Timing.FLICK, Tune.FLICK_TURNS)
		end),
		Acted = sinceLast(called, flicked, pressed),
	}
end

-- Whether a word is on show: from `at` in the way in until it has gone.
local function wordShown(beats: TBeats, at: number): () -> boolean
	return derive(function(): boolean
		return beats.Shown() >= at and beats.Ended() < Timing.WORDS_OUT
	end)
end

-- A piece as it stands now: its middle from the picture's (shares of it), its size as a share of its own, its turn in
-- degrees and how white it is.
type TPose = { At: Vector2, Scale: number, Turn: number, White: number }

-- The spikes' middle: the point every piece comes out of.
local function heartOf(look: Types.TBadgeLook): Vector2
	return look.Pieces[1].Face.Middle
end

-- The spikes: they burst out turning, swell at each landing, call and press, and shut last.
local function burstPose(look: Types.TBadgeLook, beats: TBeats): () -> TPose
	local heart = heartOf(look)
	return derive(function(): TPose
		local shown, pressed = beats.Shown(), beats.Pressed()
		local since = shown - Timing.BURST_AT
		local swell = 1.3 * beats.Spread()
			+ 0.09 * Motion.Bump(Progress(beats.Called(), 0, 0.4))
			+ 0.2 * Motion.Bump(Motion.Out(Progress(pressed, 0, 0.4)))
		if shown < Badge.ARRIVE_SECONDS then
			for _, thing in look.Things do
				swell += 0.035 * Motion.Bump(Progress(shown, thing.Leaves + Timing.FLY, 0.2))
			end
		end

		local grown = Motion.OutBack(Progress(since, 0, Timing.BURST))
		local shut = Motion.InBack(Progress(beats.Ended(), Timing.SHUT_AT, Timing.SHUT))
		return {
			At = heart,
			Scale = math.max(0, grown * (1 + swell) * (1 - shut)),
			Turn = -80 * (1 - Motion.Decelerate(Progress(since, 0, Timing.BURST * 1.4))) + 140 * shut,
			White = math.max(fade(since, 0.26), 0.8 * fade(pressed, 0.16)),
		}
	end)
end

-- One thing the pack gives, as it lies in the picture: where from the point and how far, the way out from it, and the
-- way its path bows aside at the most.
type TThing = {
	Name: string,
	Leaves: number,
	Rest: Vector2,
	Trip: Vector2,
	Out: Vector2,
	Bow: Vector2,
	Turn: number,
	Depth: number,
	Heart: Vector2,
	-- From its middle to its top: what it swings from.
	Top: Vector2,
	-- When everything lands.
	Landings: { number },
}

local function thingOf(look: Types.TBadgeLook, piece: Pieces.TPiece): TThing
	local flight = look.Things[piece.Name]
	local heart = heartOf(look)
	local rest = piece.Face.Middle
	local trip = rest - heart
	local landings = {}
	for _, thing in look.Things do
		table.insert(landings, thing.Leaves + Timing.FLY)
	end
	local far = trip.Magnitude
	-- The wheel stands over the point and is pushed straight up by it.
	local out = if far > 0.12 then trip.Unit else Vector2.new(0, -1)
	return {
		Name = piece.Name,
		Leaves = flight.Leaves,
		Rest = rest,
		Trip = trip,
		Out = out,
		Bow = Vector2.new(-out.Y, out.X) * (flight.Bow * far),
		Turn = flight.Turn,
		Depth = flight.Depth,
		Heart = heart,
		Top = Vector2.new(0, -piece.Face.Share.Y / 2),
		Landings = landings,
	}
end

-- The way in, `shown` seconds after it began: thrown out of the point on a bowed path, landing white and past its size,
-- then knocked by whatever lands after it, the name and the sticker. Its middle, scale, turn and white.
local function arrive(thing: TThing, shown: number): (Vector2, number, number, number)
	if shown >= Badge.ARRIVE_SECONDS then return thing.Rest, 1, 0, 0 end
	local t = Progress(shown, thing.Leaves, Timing.FLY)
	if t <= 0 then return thing.Heart, 0, 0, 0 end

	local at = thing.Heart + thing.Trip * Motion.OutBack(t) + thing.Bow * math.sin(math.pi * t)
	local since = shown - thing.Leaves - Timing.FLY
	local shove = 0
	for _, lands in thing.Landings do
		if lands > thing.Leaves + Timing.FLY then
			shove += knock(shown - lands)
		end
	end
	at += thing.Out * (Tune.KNOCK * thing.Depth * shove)
	at += Vector2.new(0, -0.05) * knock(shown - Timing.TITLE_AT - Timing.SLAM * 0.5)

	local scale = 0.25 + 0.75 * Motion.Out(t) + 0.16 * knock(since)
	local turn = thing.Turn * (1 - Motion.Decelerate(t))
		+ 5 * thing.Depth * knock(shown - Timing.STICKER_AT - Timing.STICKER)
	-- What grows straight out, big over the spikes, is white only as it lands.
	local white = if since >= 0 then fade(since, Timing.FLASH) elseif thing.Turn == 0 then 0 else 0.55 * (1 - t)
	return at, scale, turn, white
end

-- What `act` does to its thing `since` seconds after the badge called or was touched: how far it is moved (shares of the
-- picture), turned (degrees) and swollen. Every kind starts and ends at rest.
local function acted(act: Types.TAct, top: Vector2, since: number): (Vector2, number, number)
	local t = Progress(since, act.Delay or 0, Tune.ACT)
	if t <= 0 or t >= 1 then return Vector2.zero, 0, 0 end
	local reach = act.Reach
	local kind = act.Kind
	-- Rocked one way and the other, less each time.
	local rocked = math.sin(3 * math.pi * t) * (1 - t)

	if kind == "Spin" then
		return Vector2.zero, reach * (1 - (1 - t) ^ 2.6), 0
	elseif kind == "Toss" then
		return Vector2.zero, reach * rocked, 0
	elseif kind == "Swing" then
		local turn = reach * rocked
		return top - turned(top, turn), turn, 0
	elseif kind == "Hop" then
		local isFirst = t < 0.6
		local up = if isFirst then Motion.Bump(t / 0.6) else 0.35 * Motion.Bump((t - 0.6) / 0.4)
		return Vector2.new(0, -reach * up), 0, 0
	elseif kind == "Recoil" then
		-- Back in a blink, and home on a slowing push.
		local kick = if t < 0.1 then t / 0.1 else (1 - (t - 0.1) / 0.9) ^ 2.5
		return turned(Vector2.new(-reach * kick, 0), act.Aim or 0), -Tune.CLIMB * kick, 0
	elseif kind == "Loop" then
		local round = 360 * t * t * (3 - 2 * t)
		local way = math.rad(round)
		return Vector2.new(math.sin(way), math.cos(way) - 1) * reach, -round, 0
	end
	-- Roar
	local shake = math.sin(70 * t) * 0.006 * (1 - t)
	return Vector2.new(shake, 0), 0, reach * Motion.Bump(t)
end

-- A thing's whole pose: its way in, then what a call, the hand and a press do to it, then pulled back into the point.
local function thingPose(look: Types.TBadgeLook, piece: Pieces.TPiece, index: number, beats: TBeats): () -> TPose
	local thing = thingOf(look, piece)
	local lean = look.Things[piece.Name].Lean or 0
	local act = look.Things[piece.Name].Act
	local isPointer = thing.Name == "Pointer"
	local hopAt = Timing.HOP_STAGGER * (index - 2)
	-- The last out is the first back in.
	local pullAt = Timing.PULL_AT + Timing.PULL_STAGGER * (#look.Pieces - index)

	return derive(function(): TPose
		local at, scale, turn, white = arrive(thing, beats.Shown())

		local hop = Motion.Bump(Progress(beats.Called(), hopAt, Timing.HOP))
		local spread = beats.Spread()
		at += thing.Out * (thing.Depth * (Tune.HOP * hop + spread))
		turn += lean * (hop + spread / Tune.SPREAD)
		if act then
			local moved, tilt, swell = acted(act, thing.Top, beats.Acted())
			at += moved
			turn += tilt
			scale *= 1 + swell
		end
		-- Each wedge carries the pointer and lets it snap back.
		if isPointer then
			turn += Tune.POINTER * (beats.Wheel() % Tune.WEDGE / Tune.WEDGE) ^ 2
		end

		local pulled = Progress(beats.Ended(), pullAt, Timing.PULL)
		if pulled > 0 then
			at = at:Lerp(thing.Heart, Motion.InBack(pulled)) + thing.Bow * math.sin(math.pi * pulled)
			scale *= 1 - Motion.Accelerate(pulled)
			turn += thing.Turn * Motion.Accelerate(pulled)
		end

		return { At = at, Scale = math.max(scale, 0), Turn = turn, White = white }
	end)
end

local function cellImage(image: string, name: string, cell: Pieces.TCell, props: { [any]: any }): ImageLabel
	return create("ImageLabel")({
		Name = name,
		BackgroundTransparency = 1,
		Image = image,
		ImageRectOffset = cell.Offset,
		ImageRectSize = cell.Size,
		AnchorPoint = MIDDLE,
		props,
	})
end

-- A piece's three images: its outline and block under every piece's face, its face, and the white it lands in.
local function pieceImages(look: Types.TBadgeLook, piece: Pieces.TPiece, index: number, beats: TBeats): { Instance }
	local pose = if index == 1 then burstPose(look, beats) else thingPose(look, piece, index, beats)
	local isOut = derive(function(): boolean
		return pose().Scale > 0.01
	end)

	local function placed(cell: Pieces.TCell, turning: (() -> number)?): { [any]: any }
		local off = cell.Middle - piece.Face.Middle
		return {
			Position = function(): UDim2
				local now = pose()
				local at = now.At + turned(off * now.Scale, now.Turn) + MIDDLE
				return UDim2.fromScale(at.X, at.Y)
			end,
			Size = function(): UDim2
				local scale = pose().Scale
				return UDim2.fromScale(cell.Share.X * scale, cell.Share.Y * scale)
			end,
			Rotation = function(): number
				return pose().Turn + (if turning then turning() else 0)
			end,
		}
	end

	return {
		cellImage(look.Image, `{piece.Name}Under`, piece.Under, { placed(piece.Under), Visible = isOut, ZIndex = 3 }),
		cellImage(look.Image, piece.Name, piece.Face, {
			placed(piece.Face, if piece.Name == "Wheel" then beats.Wheel else nil),
			Visible = isOut,
			ZIndex = 4 + index * 2,
		}),
		cellImage(look.Image, `{piece.Name}Flash`, piece.Flash, {
			placed(piece.Flash),
			ImageTransparency = function(): number
				return 1 - pose().White
			end,
			Visible = derive(function(): boolean
				return isOut() and pose().White > 0.01
			end),
			ZIndex = 5 + index * 2,
		}),
	}
end

-- The spikes' own shape thrown off them once.
local function echo(look: Types.TBadgeLook, since: () -> number): ImageLabel
	local cell = look.Pieces[1].Flash
	local heart = heartOf(look)
	local travel = derive(function(): number
		return Progress(since(), 0, Timing.ECHO)
	end)
	return cellImage(look.Image, "Echo", cell, {
		Position = UDim2.fromScale(0.5 + heart.X, 0.5 + heart.Y),
		Size = function(): UDim2
			local scale = 1 + Tune.ECHO_REACH * Motion.Decelerate(travel())
			return UDim2.fromScale(cell.Share.X * scale, cell.Share.Y * scale)
		end,
		ImageColor3 = function(): Color3
			return Palette.White:Lerp(look.Glow, math.min(travel() * 2, 1))
		end,
		ImageTransparency = function(): number
			return 0.35 + 0.65 * Motion.Out(travel())
		end,
		Visible = derive(function(): boolean
			return travel() > 0 and travel() < 1
		end),
		ZIndex = 2,
	})
end

-- The light behind it: two fans turning against each other over a soft glow, brighter under the hand and on every beat.
local function light(look: Types.TBadgeLook, state: Types.TBadgeState, beats: TBeats): { Instance }
	local heart = heartOf(look)
	local strength = derive(function(): number
		local up = Progress(beats.Shown(), Timing.BURST_AT, 0.3)
			* (1 - Progress(beats.Ended(), Timing.SHUT_AT, Timing.SHUT))
		local beat = fade(beats.Shown() - Timing.BURST_AT, 0.5)
			+ 0.7 * Motion.Bump(Progress(beats.Called(), 0, 0.7))
			+ fade(beats.Pressed(), 0.5)
		return up * (1 + 0.6 * math.min(beat, 1) + 0.45 * beats.Light())
	end)

	local function sprite(
		name: string,
		cell: string,
		size: number,
		color: Color3,
		alpha: number,
		turn: number
	): ImageLabel
		local at = Icons.ShowcaseCells[cell]
		return create("ImageLabel")({
			Name = name,
			AnchorPoint = MIDDLE,
			Position = UDim2.fromScale(0.5 + heart.X, 0.5 + heart.Y),
			Size = function(): UDim2
				local side = size * (0.6 + 0.4 * math.min(strength(), 1.6))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundTransparency = 1,
			Image = Icons.SHOWCASE,
			ImageRectOffset = at.Offset,
			ImageRectSize = at.Size,
			ImageColor3 = color,
			ImageTransparency = function(): number
				return 1 - math.min(alpha * strength(), 0.95)
			end,
			Rotation = if turn == 0
				then 0
				else function(): number
					return state.Idle() * turn % 360
				end,
			ZIndex = 1,
		})
	end

	return {
		sprite("Glow", "Glow", Layout.GLOW, look.Glow, Tune.GLOW_ALPHA, 0),
		sprite("RaysBack", "Rays", Layout.RAYS_BACK, Palette.White, Tune.RAYS_BACK_ALPHA, Tune.RAYS_BACK_TURN),
		sprite("Rays", "Rays", Layout.RAYS, look.Glow:Lerp(Palette.White, 0.45), Tune.RAYS_ALPHA, Tune.RAYS_TURN),
	}
end

local function sparkColorsOf(look: Types.TBadgeLook): { Color3 }
	return { Palette.Gold, Palette.White, look.Glow, Color3.fromRGB(96, 235, 255), Color3.fromRGB(171, 136, 255) }
end

-- Square pixels thrown out of the spikes, born past their points, slowing as they go and shrinking away.
local function sparks(look: Types.TBadgeLook, since: () -> number): { Instance }
	local heart = heartOf(look)
	local colors = sparkColorsOf(look)
	local travel = derive(function(): number
		return Progress(since(), 0, Tune.SPARK_SECONDS)
	end)
	local isOut = derive(function(): boolean
		return travel() > 0 and travel() < 1
	end)

	local pieces = table.create(Tune.SPARKS)
	for index = 1, Tune.SPARKS do
		local angle = 2 * math.pi * (index + 0.7 * scatter(index, 1)) / Tune.SPARKS
		local way = Vector2.new(math.cos(angle), math.sin(angle))
		local reach = 0.16 + 0.3 * scatter(index, 2)
		local side = 6 + 9 * scatter(index, 3)
		local fades = 0.65 + 0.35 * scatter(index, 4)
		pieces[index] = create("Frame")({
			Name = "Spark",
			AnchorPoint = MIDDLE,
			Position = function(): UDim2
				local t = travel()
				local at = heart + way * (0.4 + reach * (1 - math.exp(-5 * t))) + Vector2.new(0.5, 0.5 + 0.12 * t * t)
				return UDim2.fromScale(at.X, at.Y)
			end,
			Size = function(): UDim2
				local left = math.clamp(1 - travel() / fades, 0, 1)
				local shown = math.round(side * math.min(1, left * 1.8))
				return UDim2.fromOffset(shown, shown)
			end,
			BackgroundColor3 = colors[index % #colors + 1],
			BorderSizePixel = 0,
			Visible = isOut,
			ZIndex = 40,
		})
	end
	return pieces
end

-- The light pulled into the point before the burst: pixels rushing in, and the point swelling white.
local function gather(look: Types.TBadgeLook, beats: TBeats): { Instance }
	local heart = heartOf(look)
	local colors = sparkColorsOf(look)
	local pieces = table.create(Tune.GATHERED + 1)
	local isOut = derive(function(): boolean
		local shown = beats.Shown()
		return shown > 0 and shown < Timing.GATHER
	end)
	for index = 1, Tune.GATHERED do
		local angle = 2 * math.pi * (index + 0.6 * scatter(index, 5)) / Tune.GATHERED
		local way = Vector2.new(math.cos(angle), math.sin(angle))
		local from = 0.42 + 0.2 * scatter(index, 6)
		local delay = 0.1 * scatter(index, 7)
		pieces[index] = create("Frame")({
			Name = "Gathered",
			AnchorPoint = MIDDLE,
			Position = function(): UDim2
				local t = Progress(beats.Shown(), delay, Timing.GATHER - 0.1)
				local at = heart + turned(way, 50 * t * t) * (from * (1 - t * t)) + MIDDLE
				return UDim2.fromScale(at.X, at.Y)
			end,
			Size = function(): UDim2
				local t = Progress(beats.Shown(), delay, Timing.GATHER - 0.1)
				local side = math.round(11 * math.min(1, 4 * t) * (1 - 0.5 * t))
				return UDim2.fromOffset(side, side)
			end,
			BackgroundColor3 = colors[index % 3 + 1],
			BorderSizePixel = 0,
			Visible = isOut,
			ZIndex = 40,
		})
	end
	local at = Icons.ShowcaseCells.Glow
	pieces[Tune.GATHERED + 1] = create("ImageLabel")({
		Name = "Point",
		AnchorPoint = MIDDLE,
		Position = UDim2.fromScale(0.5 + heart.X, 0.5 + heart.Y),
		Size = function(): UDim2
			local side = 30 + 170 * Motion.Accelerate(Progress(beats.Shown(), 0, Timing.BURST_AT))
			return UDim2.fromOffset(side, side)
		end,
		BackgroundTransparency = 1,
		Image = Icons.SHOWCASE,
		ImageRectOffset = at.Offset,
		ImageRectSize = at.Size,
		ImageTransparency = function(): number
			return 1 - Progress(beats.Shown(), 0, Timing.BURST_AT)
		end,
		Visible = isOut,
		ZIndex = 39,
	})
	return pieces
end

-- The light catching the things, one after the other, the first the brightest.
local TWINKLES = table.freeze({
	{ Arm = 46, Wide = 5, Delay = 0 },
	{ Arm = 38, Wide = 4, Delay = 0.16 },
	{ Arm = 34, Wide = 4, Delay = 0.3 },
})

local function twinkles(look: Types.TBadgeLook, beats: TBeats): { Instance }
	local pieces = table.create(#look.Twinkles)
	for index, at in look.Twinkles do
		local spot = TWINKLES[index]
		pieces[index] = Twinkle.Build(
			derive(function(): number
				return math.max(
					Motion.Bump(Progress(beats.Shown(), Timing.GLINT_AT + spot.Delay, 0.4)),
					Motion.Bump(Progress(beats.Called(), Timing.CALL_TWINKLE + spot.Delay, 0.4))
				)
			end),
			spot.Arm,
			spot.Wide,
			{ Position = UDim2.fromScale(0.5 + at.X, 0.5 + at.Y), ZIndex = 38 }
		)
	end
	return pieces
end

-- Its name, slammed under the picture; a white light crosses its letters and their outline at the end of the way in
-- and on a call.
local function title(look: Types.TBadgeLook, state: Types.TBadgeState, beats: TBeats): Frame
	local travel = derive(function(): number
		local shown = Progress(beats.Shown(), Timing.GLINT_AT, Timing.GLINT)
		if shown > 0 and shown < 1 then return shown end
		return Progress(beats.Called(), Timing.CALL_GLINT, Timing.GLINT)
	end)
	local function band(): UIGradient
		return create("UIGradient")({
			Rotation = 20,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.6, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = function(): Vector2
				return Vector2.new(-1 + 2 * travel(), 0)
			end,
		})
	end

	return create("Frame")({
		Name = "Title",
		AnchorPoint = MIDDLE,
		Position = UDim2.fromOffset(Layout.PICTURE.X, Layout.TITLE_Y),
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.TITLE_TEXT),
		BackgroundTransparency = 1,
		Visible = wordShown(beats, Timing.TITLE_AT),
		ZIndex = 50,
		create("UIScale")({
			Scale = function(): number
				local struck = 0.1 * Motion.Bump(Motion.Out(Progress(beats.Pressed(), 0, 0.3)))
				return math.max(1 + 0.04 * beats.Light() + struck - beats.WordsGone(), 0.01)
			end,
		}),
		Lettered.Words({
			Text = look.Title,
			Size = Layout.TITLE_TEXT,
			Color = look.Color,
			Clock = state.Now,
			SlamAt = function(): number
				return state.ShownAt() + Timing.TITLE_AT
			end,
			MaxWidth = Layout.TITLE_WIDTH,
			AnchorPoint = MIDDLE,
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 50,
			create("TextLabel")({
				Name = "Light",
				Size = UDim2.new(1, 0, 0, Layout.TITLE_TEXT),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.Display,
				TextSize = Layout.TITLE_TEXT,
				TextColor3 = Palette.White,
				AutoLocalize = false,
				Text = function(): string
					return Translate.T(look.Title)
				end,
				Visible = derive(function(): boolean
					return travel() > 0 and travel() < 1
				end),
				ZIndex = 53,
				band(),
				create("UIStroke")({ Color = Palette.White, Thickness = 3, band() }),
			}),
		}),
	})
end

-- The saving, the shop's red sticker, slapped on the picture's corner from big.
local function sticker(look: Types.TBadgeLook, state: Types.TBadgeState, beats: TBeats): Frame
	local rest = look.Sticker or Layout.STICKER
	-- 1 on the picture's right, -1 on its left: it leans and is thrown its own way.
	local side = math.sign(rest.X - Layout.PICTURE.X)
	local lands = Timing.STICKER_AT + Timing.STICKER
	return create("Frame")({
		Name = "Saving",
		AnchorPoint = MIDDLE,
		Position = function(): UDim2
			local spread = beats.Spread() * Layout.PICTURE_SIZE * 1.1
			return UDim2.fromOffset(rest.X + side * spread, rest.Y - spread)
		end,
		Size = UDim2.fromOffset(0, Layout.STICKER_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		Rotation = function(): number
			return side * Layout.STICKER_TURN
				+ 9 * knock(beats.Shown() - lands)
				+ 6 * knock(beats.Called() - Timing.CALL_STICKER)
				+ 14 * Progress(beats.Ended(), 0, Timing.WORDS_OUT)
		end,
		BackgroundTransparency = 1,
		Visible = wordShown(beats, Timing.STICKER_AT),
		ZIndex = 60,
		create("UIScale")({
			Scale = function(): number
				local down = Motion.Accelerate(Progress(beats.Shown(), Timing.STICKER_AT, Timing.STICKER))
				local call = 0.14 * Motion.Bump(Progress(beats.Called(), Timing.CALL_STICKER, 0.3))
				return math.max(2.1 - 1.1 * down - 0.14 * knock(beats.Shown() - lands) + call - beats.WordsGone(), 0.01)
			end,
		}),
		Components.Tag({
			Accent = RED,
			Text = `-{state.Percent}%`,
			Height = Layout.STICKER_HEIGHT,
			TextSize = Layout.STICKER_TEXT,
			AutoLocalize = false,
			Flash = derive(function(): number
				return fade(beats.Shown() - lands, 0.3)
			end),
		}, {
			AnchorPoint = MIDDLE,
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 60,
		}),
	})
end

-- The size of what pops in under the name, until the words go.
local function underScale(beats: TBeats): number
	return 0.5 + 0.5 * Motion.OutBack(Progress(beats.Shown(), Timing.TIME_AT, 0.25)) - beats.WordsGone()
end

-- The time left, wound up from nothing as it comes in: pink in the last day, struck on each of the last seconds.
local function timer(state: Types.TBadgeState, beats: TBeats): Frame
	local isShown = wordShown(beats, Timing.TIME_AT)

	return Timer.Build({
		Seconds = state.Left,
		Text = derive(function(): string
			local rolled = Motion.Decelerate(Progress(beats.Shown(), Timing.TIME_AT, Timing.ROLL))
			return clockOf(state.Left() * rolled)
		end),
		-- Laid out for what it will read, so winding up never moves the row.
		Room = function(): string
			return clockOf(state.Left())
		end,
		Size = Layout.TIME_TEXT,
		PinkUnder = Tune.LAST_DAY,
		Turn = function(): number
			return -360 * (1 - Motion.Decelerate(Progress(beats.Shown(), Timing.TIME_AT, Timing.ROLL)))
		end,
		Shown = function(): number
			return if isShown() then 1 else 0
		end,
	}, {
		Name = "Time",
		AnchorPoint = MIDDLE,
		Position = UDim2.fromOffset(Layout.PICTURE.X, Layout.TIME_Y),
		ZIndex = 50,
		create("UIScale")({
			Scale = function(): number
				return math.max(underScale(beats), 0.01)
			end,
		}),
	})
end

-- What it costs, Robux's own glyph lettered as the number is, popped in where the time would stand.
local function price(robux: () -> number, beats: TBeats): Frame
	return create("Frame")({
		Name = "Price",
		AnchorPoint = MIDDLE,
		Position = UDim2.fromOffset(Layout.PICTURE.X, Layout.TIME_Y),
		Size = UDim2.fromOffset(0, Layout.TIME_TEXT),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Visible = wordShown(beats, Timing.TIME_AT),
		ZIndex = 50,
		create("UIScale")({
			Scale = function(): number
				local call = 0.12 * Motion.Bump(Progress(beats.Called(), Timing.CALL_STICKER, 0.3))
				return math.max(underScale(beats) + call, 0.01)
			end,
		}),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 7),
		}),
		Lettered.Picture({
			Picture = "Robux",
			Longest = Layout.TIME_TEXT,
			LetterSize = Layout.TIME_TEXT,
			Color = Palette.White,
			LayoutOrder = 1,
			ZIndex = 50,
		}),
		Lettered.Words({
			Text = function(): string
				return tostring(robux())
			end,
			IsVerbatim = true,
			Size = Layout.TIME_TEXT,
			Color = Palette.White,
			LayoutOrder = 2,
			ZIndex = 50,
		}),
	})
end

-- The badge, placed on the 1080 page's right edge, in an offer's `look` (Looks).
function Badge.Build(state: Types.TBadgeState, actions: Types.TBadgeActions, look: Types.TBadgeLook): Frame
	local hand = Hand.React("Take")
	local beats = beatsOf(state, hand)
	vide.effect(function()
		if hand.IsHovered() then vide.untrack(actions.Hover) end
	end)

	local function sinceBurst(): number
		return beats.Shown() - Timing.BURST_AT
	end
	-- The spikes all but gone.
	local function sinceShut(): number
		return beats.Ended() - Timing.SHUT_AT - Timing.SHUT * 0.8
	end

	local pictures = table.create(#look.Pieces)
	for index, piece in look.Pieces do
		pictures[index] = pieceImages(look, piece, index, beats)
	end

	local size = Layout.SIZE
	return create("Frame")({
		Name = "Offer",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(1920, 1080),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = state.Scale }),
		Components.Button({
			Name = "Badge",
			AnchorPoint = MIDDLE,
			Position = function(): UDim2
				return UDim2.fromOffset(
					1920
						- (state.RightMargin() or Layout.RIGHT)
						- Layout.COLUMN / 2
						+ math.round(Layout.TRAVEL * state.Away()),
					Layout.BOTTOM - size.Y / 2
				)
			end,
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			-- A pad presses it by its own button: the selection never lands on what the player did not open.
			Selectable = false,
			Visible = derive(function(): boolean
				return beats.Shown() >= 0 and state.Away() < 1 and beats.Ended() < Badge.END_SECONDS
			end),
			Activated = function()
				hand.Commit()
				actions.Press()
			end,
			hand.Events,
			create("UIScale")({ Scale = hand.Scale }),
			create("Frame")({
				Name = "Picture",
				AnchorPoint = MIDDLE,
				Position = UDim2.fromOffset(Layout.PICTURE.X, Layout.PICTURE.Y),
				Size = UDim2.fromOffset(Layout.PICTURE_SIZE, Layout.PICTURE_SIZE),
				BackgroundTransparency = 1,
				light(look, state, beats),
				echo(look, sinceLast(sinceBurst, beats.Pressed)),
				pictures,
				gather(look, beats),
				sparks(look, sinceLast(sinceBurst, beats.Pressed, sinceShut)),
				twinkles(look, beats),
			}),
			Components.PadGlyph(Badge.PAD_KEY, Layout.PAD_KEY, {
				AnchorPoint = MIDDLE,
				Position = UDim2.fromOffset(Layout.PAD_AT.X, Layout.PAD_AT.Y),
				ZIndex = 61,
			}),
			title(look, state, beats),
			if state.Percent >= Badge.LEAST_SAVING then sticker(look, state, beats) else nil,
			if state.Robux then price(state.Robux, beats) else timer(state, beats),
		}),
	})
end

return table.freeze(Badge)
