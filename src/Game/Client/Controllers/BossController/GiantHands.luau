-- The two hands of the Shattered Giant and The Core as this client draws them: a rig of its own each, no enemy's (the server's
-- GiantHand is only what a shot hits), posed by the clip the server says it is in (EBossMoves.HandClip) on the clip's own root.
-- From one clip to the next a hand is carried over in the world: its root jumps from place to place, so the palm goes from
-- where it was seen, at the speed it had, to where the new clip has it, over the ground or down through it, and its fingers and
-- cuff change on the way. A way is a move of its own: drawn back first, on a bend, past its place and back, the wrist ahead and
-- the fingers and the cuff after it, each at its own pace (the hand's Drag). BossController's GiantShattered tells it what to do; it poses itself after the Animator each frame.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local inertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local giantEnding = require(script.Parent.Parent.Parent.Utils.giantEnding)
local shatteredBeats = require(script.Parent.Parent.Parent.Utils.shatteredBeats)
local springStep = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.springStep)

local GiantHands = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local AWAY = CFrame.new(20000, 0, 0)

local Tune = table.freeze({
	-- A clip comes in over this long, or as SOFT says, and longer when the hand has further to go: no faster than this on the whole.
	BLEND = 0.22,
	SPEED = 46,
	LONGEST = 1.1,
	-- Nor does it turn faster than this on the whole, degrees a second.
	TURN = 400,
	-- A Wake faces where it goes, turning no faster than this, degrees a second.
	STEERS = 420,
	-- To a torn strip and home from it (FAR): this fast, however long it takes.
	FAR_SPEED = GiantCore.Shattered.Rip.Speed,
	-- The way there goes up over the ground by this much of its length, at most.
	ARC = 0.3,
	ARC_MOST = 14,
	-- The speed it leaves with is carried on up to this.
	LEAVES = 60,
	-- A palm this far under the floor is out of sight, fingers and all. Out of it to where they show, it rises over this long.
	HIDDEN = 8,
	RISE = 0.42,
	SURFACES = 6,
	-- It is carried on to another place (HandCarry) over the ground by so much, and past it by this share.
	HOPS = 3.2,
	CARRIES = 0.06,
	-- A new clip that has the palm this far under the floor, more than NEAR from where it hangs over it: it goes down there, so long
	-- and so deep, and comes up here. The new clip waits for it, and has caught up by CATCHES times as long.
	UNDER = 4,
	NEAR = 4,
	DIVE = 0.5,
	-- From higher up than HIGH it takes longer, a second for so many studs, up to so long: its blow is timed by the server.
	DIVE_HIGH = 16,
	DIVE_SPEED = 170,
	DIVE_MOST = 0.58,
	CATCHES = 2,
	DEEP = 16,
	-- Into it the hand is lifted so high and drawn back so far first, for this share of the dive, and its claws reared by so much.
	LIFTS = 0.33,
	LIFT = 4.5,
	BACK = 2.6,
	REARS = math.rad(24),
	-- Then over, toward where it comes up by this share of the way there, at most so far, and out to its side on the bend.
	REACH = 0.4,
	REACH_MOST = 9,
	BENDS = 2.6,
	-- It gathers speed by this power of the time, and rolls round its own fingers by so much as it goes in.
	FALLS = 1.55,
	ROLLS = math.rad(75),
	-- The second of two hands sent in one breath goes this much later.
	LATE = 0.07,
	-- A long way over the ground: back by so many studs first, never more than this share of the way, and
	-- on a bend out from him by this share of it.
	WINDS = 3,
	-- It slows by this power, comes to its place with this share of its mean speed left (at most so many studs a second), and goes past it,
	-- back and to rest as a thing on a spring does (OMEGA a second, DAMPING).
	SLOWS = 1.5,
	ARRIVES = 0.55,
	PAST_MOST = 34,
	PAST_OMEGA = 7.5,
	PAST_DAMPING = 0.36,
	OF_WAY = 0.1,
	BOWS = 0.17,
	BOWS_MOST = 9.5,
	LONG = 9,
	-- Broken, it lies this far from his middle at least, knocked there in so long.
	LIES_OFF = 31.5,
	KNOCKED = 0.8,
	-- LIFTED: how much later it goes over than up, and the share of the way before it turns.
	OVER = 1.5,
	TURNS = 0.25,
	-- A clip that ends is held this long before its end.
	HOLD = 0.02,
	FLASH = 0.12,
	FLASH_FROM = 0.55,
})

-- Seconds of a clip's way in where it is not Tune.BLEND: some start on the last one's own last frame.
local SOFT: { [string]: number } = table.freeze({
	Wake = 0.18,
	HuntFist = 0.06,
	RipHold = 0.85,
	RipDrop = 0.12,
	CageBreak = 0.12,
	HandBreak = 0.12,
	HandHurt = 0.06,
	HandMend = 0.1,
})
-- The longest way in where it is not Tune.LONGEST. (The Lock's: he has them thrown back by then, and what is left of the way would slow the grab.)
local LONG: { [string]: number } = table.freeze({ LockHands = 0.72 })
-- As its fingers stand in the floor for the server by then: a dive into it is a short one.
local DIVES: { [string]: number } = table.freeze({ Cage = 0.38 })
-- Up out of the floor where nothing of it is due so soon.
local RISES: { [string]: number } = table.freeze({ Rip = 0.68, HandUp = 0.58, HuntIn = 0.7 })
-- What it leaves with is carried on up to this where it is not Tune.LEAVES: a throw's follow through.
local LEAVES: { [string]: number } = table.freeze({ RipHold = 110 })
local LIES: { [string]: boolean } = table.freeze({ HandBreak = true, HandMend = true })
-- What it goes on with at the end of a clip that does not end at rest.
local GOES_ON: { [string]: string } = table.freeze({ RipDrop = "RipHold" })
-- Sent both at once these go one after the other.
local PAIRED: { [string]: boolean } = table.freeze({ Clap = true, HandUp = true, HandMend = true })
-- From wherever it lay it is heavy: up first, then over, and turned last.
local LIFTED: { [string]: boolean } = table.freeze({ LockHands = true })
local FAR: { [string]: boolean } = table.freeze({ Rip = true, RipHold = true, HandIdle = true })
-- Clips with an arc of their own: one more on the way in would take the hand through his shoulder.
local FLAT_WAY: { [string]: boolean } = table.freeze({ CollapseHands = true, LockHands = true })
-- Clips that trail by themselves, or are worked out as things fall: nothing is dragged over them, and no way into them winds up.
local OWN_WEIGHT: { [string]: boolean } = table.freeze({
	EndHands = true,
	DeathHands = true,
	RiseHands = true,
	CoreRiseHands = true,
	CollapseHands = true,
	LockHands = true,
})
-- What its clip's root is: his Root, or its place beside him, both going round with him; else the place the server says.
local ON_HIM: { [string]: "Root" | "Home" } = table.freeze({
	HandIdle = "Home",
	HandUp = "Home",
	HandHurt = "Home",
	RipHold = "Root",
	RipDrop = "Root",
	LockHands = "Root",
	RiseHands = "Root",
	CoreRiseHands = "Root",
	DeathHands = "Root",
	CollapseHands = "Root",
	EndHands = "Root",
}) :: any
-- The Core's end begins on a cut, his hands in the middle of a blow of their own: nothing of where they were.
local CUT: { [string]: boolean } = table.freeze({ EndHands = true })
local LOOPED: { [string]: boolean } = table.freeze({ HandIdle = true, Wake = true, RipHold = true })
-- These end as it hangs beside him.
local HANGS_ON: { [string]: boolean } = table.freeze({
	HandUp = true,
	HandHurt = true,
	LockHands = true,
	CollapseHands = true,
	RiseHands = true,
	CoreRiseHands = true,
})

-- What trails behind a palm on its way. The palm's own change of speed drags its cuff, its fingers and which way they point: each on
-- a spring of its own, the last finger the slowest.
local Drag = table.freeze({
	-- How fast the hand's idea of its own speed follows, a second; studs of drag for a stud a second it is behind; the most of it.
	FOLLOWS = 9,
	PULLS = 0.022,
	MOST = 2.4,
	OMEGA = 24,
	DAMPING = 0.42,
	-- The whole hand points after it, radians a stud; a finger's knuckle and its tip, radians a stud.
	TOWS = 0.13,
	KNUCKLE = 0.17,
	TIP = 0.13,
	-- It comes on over so long as a hand sets out, and is let go of over so long once it is there.
	COMES = 0.06,
	FADES = 0.45,
	-- Faster than this is no move but another place.
	JUMP = 420,
})
local FINGERS = table.freeze({
	table.freeze({ Knuckle = "FingerA", Tip = "TipA", Omega = 27 }),
	table.freeze({ Knuckle = "FingerB", Tip = "TipB", Omega = 23 }),
	table.freeze({ Knuckle = "FingerC", Tip = "TipC", Omega = 19.5 }),
	table.freeze({ Knuckle = "FingerD", Tip = "TipD", Omega = 16.5 }),
	table.freeze({ Knuckle = "Thumb", Tip = "TipThumb", Omega = 21 }),
})
-- As they go in: held together and straight but for this much of a bend (radians), so much of it.
local SPEAR, SPEAR_BENT = 0.9, math.rad(7)

export type TSide = "L" | "R"
type TCarry = { From: CFrame, To: CFrame, Age: number, Seconds: number }
type TWay = {
	From: CFrame,
	Speed: Vector3,
	Cuff: CFrame,
	Age: number,
	Seconds: number,
	-- Down through the floor first.
	IsDive: boolean,
	HasDived: boolean,
	-- Off the new clip's palm as it began; nil until the Animator has posed it once.
	Off: Vector3?,
	-- How it was turned off the new clip's palm then.
	Turned: CFrame,
	Arc: number,
	-- A dive's: the level way toward where it comes up, how far that way it goes, which way it bends; how it goes in.
	Toward: Vector3,
	Reach: number,
	Bend: Vector3,
	Enters: Vector3,
	EntersBy: number,
	-- A long way's: shares of it drawn back and gone past; its bend, in studs.
	Winds: number,
	Arrives: number,
}
type TFinger = {
	-- Its knuckle and its tip.
	Bones: { Bone },
	Omega: number,
	Bent: number,
	Speed: number,
	Written: { CFrame },
	Fresh: { CFrame },
}
type THand = {
	Side: TSide,
	Model: Model,
	Root: Bone,
	Palm: Bone,
	Cuff: Bone,
	Bones: { [string]: Bone },
	-- Off the world to his Root bone's own space: the rig itself never moves.
	Inverse: CFrame,
	Tracks: { [string]: AnimationTrack },
	Fingers: inertialBlend.TInertialBlend,
	Flash: Highlight,
	FlashEndsAt: number,
	Looks: { [string]: boolean },
	Clip: string?,
	Track: AnimationTrack?,
	Age: number,
	Length: number,
	-- The clip's root where the server says one, and its way to another (HandCarry).
	Place: CFrame,
	-- What a Wake turns to.
	Faces: CFrame?,
	Carry: TCarry?,
	Way: TWay?,
	-- Seconds the clip waits for its dive.
	Waits: number,
	-- The palm as last drawn, and how fast it went.
	Shown: CFrame?,
	Speed: Vector3,
	-- The cuff as last drawn off the palm, what was written on it, and what the clip had there.
	CuffShown: CFrame,
	CuffWritten: CFrame?,
	CuffFresh: CFrame,
	IsShown: boolean,
	-- What trails (Drag): how much of it there is, the speed it is still at, how far behind it hangs and how fast that changes.
	Loose: number,
	Slow: Vector3,
	Behind: Vector3,
	BehindSpeed: Vector3,
	Trailing: { TFinger },
	-- How far past its place a long way has taken it, and how fast that changes.
	Past: Vector3,
	PastSpeed: Vector3,
	-- 0 to 1: its fingers held together for a dive.
	Spear: number,
	-- When it was last sent off, by the hands' own clock.
	SentAt: number,
}
type TSet = { L: THand, R: THand }

-- Built once for each of the two giants, and kept.
local sets: { [boolean]: TSet } = {}
local building: { [boolean]: { [string]: THand } } = { [true] = {}, [false] = {} }
local hands: TSet? = nil
local groundOf: (() -> CFrame)? = nil
local floorY = 0
local onDive: ((side: TSide) -> ())? = nil
local onPosed: (() -> ())? = nil
-- Where his last scene stands him, from its first frame on.
local stage: CFrame? = nil
-- Seconds of the clips' own time since the last pose.
local owed = 0
local clock = 0
local poser: RBXScriptConnection? = nil

-- ============================== Built ahead ==============================

local function animationOf(side: TSide, name: string): Animation?
	local all = ReplicatedStorage:FindFirstChild("Animations")
	local enemies = if all then all:FindFirstChild("Enemies") else nil
	local set = if enemies then enemies:FindFirstChild("ShatteredHand" .. side) else nil
	local found = if set then set:FindFirstChild(`{name}_{side}`) else nil
	return if found and found:IsA("Animation") then found else nil
end

local function build(isCore: boolean, side: TSide): THand?
	local folder = ReplicatedStorage.Models:FindFirstChild("CoreGiant")
	local source = if folder
		then folder:FindFirstChild((if isCore then "CoreHand" else "ShatteredHand") .. side)
		else nil
	if not source or not source:IsA("Model") or not source.PrimaryPart then return nil end
	local model = source:Clone()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.CastShadow = false end
	end
	local main = model.PrimaryPart :: BasePart
	local bones: { [string]: Bone } = {}
	for _, bone in main:GetDescendants() do
		if bone:IsA("Bone") then bones[bone.Name] = bone end
	end
	local root = bones.Root
	local fingers = {}
	for _, joint in inertialBlend.JointsOf(model) do
		if joint ~= bones.Palm and joint ~= bones.Cuff then table.insert(fingers, joint) end
	end
	local trailing: { TFinger } = {}
	for _, row in FINGERS do
		local knuckle, tip = bones[row.Knuckle], bones[row.Tip]
		if not knuckle or not tip then continue end
		table.insert(
			trailing,
			{ Bones = { knuckle, tip }, Omega = row.Omega, Bent = 0, Speed = 0, Written = {}, Fresh = {} }
		)
	end
	local flash = Instance.new("Highlight")
	flash.Name = "Flash"
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Parent = model
	local inverse = (main.CFrame * root.CFrame):Inverse()
	root.Transform = inverse * AWAY
	model.Name = "GiantHand" .. side
	model.Parent = Workspace
	return {
		Side = side,
		Model = model,
		Root = root,
		Palm = bones.Palm,
		Cuff = bones.Cuff,
		Bones = bones,
		Inverse = inverse,
		Tracks = {},
		Fingers = inertialBlend.new(fingers, true),
		Flash = flash,
		FlashEndsAt = 0,
		Looks = {},
		Clip = nil,
		Track = nil,
		Age = 0,
		Length = 0,
		Place = CFrame.identity,
		Faces = nil,
		Carry = nil,
		Way = nil,
		Waits = 0,
		Shown = nil,
		Speed = Vector3.zero,
		CuffShown = CFrame.identity,
		CuffWritten = nil,
		CuffFresh = CFrame.identity,
		IsShown = false,
		Loose = 0,
		Slow = Vector3.zero,
		Behind = Vector3.zero,
		BehindSpeed = Vector3.zero,
		Trailing = trailing,
		Past = Vector3.zero,
		PastSpeed = Vector3.zero,
		Spear = 0,
		SentAt = -1,
	}
end

local function trackOf(hand: THand, name: string): AnimationTrack?
	local known = hand.Tracks[name]
	if known then return known end
	local animation = animationOf(hand.Side, name)
	local controller = hand.Model:FindFirstChildWhichIsA("AnimationController")
	local animator = if controller then controller:FindFirstChildWhichIsA("Animator") else nil
	if not animation or not animator then return nil end
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = LOOPED[name] == true
	hand.Tracks[name] = track
	return track
end

local CLIPS: { string } = table.freeze({
	"HandIdle",
	"HuntIn",
	"Wake",
	"HuntFist",
	"Clap",
	"Cage",
	"CageBreak",
	"Rip",
	"RipHold",
	"RipDrop",
	"HandUp",
	"HandHurt",
	"HandBreak",
	"HandMend",
	"LockHands",
	"RiseHands",
	"DeathHands",
	"CollapseHands",
	"RayHold",
	"CoreRiseHands",
	"EndHands",
})
local isFetched = false

-- One rig or one clip of theirs a call, true once all are there. Clips are fetched by the first call.
function GiantHands.Warm(isCore: boolean): boolean
	if sets[isCore] then return true end
	if not isFetched then
		isFetched = true
		local clips: { Instance } = {}
		for _, name in CLIPS do
			for _, side in { "L" :: TSide, "R" :: TSide } do
				local clip = animationOf(side, name)
				if clip then table.insert(clips, clip) end
			end
		end
		task.spawn(ContentProvider.PreloadAsync, ContentProvider, clips)
	end
	local made = building[isCore]
	for _, side in { "L" :: TSide, "R" :: TSide } do
		local hand = made[side]
		if not hand then
			made[side] = build(isCore, side) :: any
			-- No rig of theirs in the place: nothing more to wait for.
			return made[side] == nil
		end
		for _, name in CLIPS do
			if not hand.Tracks[name] and trackOf(hand, name) then return false end
		end
	end
	sets[isCore] = { L = made.L, R = made.R }
	return true
end

-- ============================== What they do ==============================

local function placeOf(hand: THand): CFrame
	local on = if hand.Clip then ON_HIM[hand.Clip] else nil
	local ground = stage or if groundOf then groundOf() else CFrame.identity
	if on == "Root" then return ground end
	if on == "Home" then
		local home = GiantCore.Shattered.Hand.Home
		return ground * CFrame.new(if hand.Side == "L" then home.X else -home.X, home.Y, home.Z)
	end
	local carry = hand.Carry
	if not carry then return hand.Place end
	local u = math.clamp(carry.Age / carry.Seconds, 0, 1)
	local swells = math.sin(math.pi * u) ^ 2
	return carry.From:Lerp(carry.To, u * u * (3 - 2 * u) + Tune.CARRIES * swells * (2 * u - 1))
		+ UP * (Tune.HOPS * swells)
end

local function begin(hand: THand, name: string, since: number, isCut: boolean)
	local track = trackOf(hand, name)
	-- What it was carried by ends where it stands now.
	hand.Place = placeOf(hand)
	hand.Carry, hand.Faces = nil, nil
	hand.Waits = 0
	hand.Clip = name
	hand.Age = since
	local beats = (shatteredBeats :: { [string]: any })[name]
	hand.Length = if beats then beats.Length elseif track and track.Length > 0 then track.Length else 1
	local was = hand.Track
	if was and was ~= track then was:Stop(0) end
	hand.Track = track
	if track then
		if not track.IsPlaying then track:Play(0, 1, 0) end
		track.TimePosition = math.clamp(since, 0, hand.Length - Tune.HOLD)
	end

	-- Never both in the same frame.
	local set = hands
	local other = if set then (if hand.Side == "L" then set.R else set.L) else nil
	hand.SentAt = clock
	if PAIRED[name] and since <= 0 and other and other.Clip == name and clock - other.SentAt < Tune.LATE / 2 then
		hand.Waits = Tune.LATE
		if track then track.TimePosition = 0 end
	end

	local shown = hand.Shown
	if isCut or not shown or not hand.IsShown then
		hand.Way = nil
		hand.Fingers:Cancel()
		hand.CuffWritten = nil
		hand.Past, hand.PastSpeed = Vector3.zero, Vector3.zero
		return
	end
	local soft = SOFT[name] or Tune.BLEND
	hand.Fingers:Start(soft)
	-- (Where it is and how fast it goes has that in it already.)
	hand.Past, hand.PastSpeed = Vector3.zero, Vector3.zero
	local leaves = LEAVES[name] or Tune.LEAVES
	hand.Way = {
		From = shown,
		Speed = if hand.Speed.Magnitude > leaves then hand.Speed.Unit * leaves else hand.Speed,
		Cuff = hand.CuffShown,
		Age = 0,
		Seconds = soft,
		IsDive = false,
		HasDived = false,
		Off = nil,
		Turned = CFrame.identity,
		Arc = 0,
		Toward = Vector3.zero,
		Reach = 0,
		Bend = Vector3.zero,
		Enters = Vector3.xAxis,
		EntersBy = 0,
		Winds = 0,
		Arrives = 0,
	}
end

-- Where one that is broken lies, told at `place`: on the floor however high it was held, and clear of his own arm, which falls beside him.
local function lyingAt(place: CFrame): CFrame
	local at = place.Position
	local ground = if groundOf then groundOf().Position else at
	local off = (at - ground) * FLAT
	local far = off.Magnitude
	local out = if far > 0.1 then off / far * math.max(Tune.LIES_OFF - far, 0) else Vector3.zero
	return place.Rotation + Vector3.new(at.X, math.min(at.Y, floorY), at.Z) + out
end

-- Hand `side` begins clip `name` (its plain name), `since` seconds into it, on `place` (its root; nil: on him, or where it is).
function GiantHands.Play(side: TSide, name: string, since: number?, place: CFrame?)
	local set = hands
	if not set then return end
	local hand = set[side]
	begin(hand, name, since or 0, CUT[name] == true)
	if not place then return end
	if not LIES[name] then
		hand.Place = place
		return
	end
	local lies = lyingAt(place)
	hand.Place = lies
	if name ~= "HandBreak" or (since or 0) > 0 then return end
	-- Knocked over there as it breaks, not there at once.
	local from = place.Rotation + Vector3.new(place.Position.X, lies.Position.Y, place.Position.Z)
	if (lies.Position - from.Position).Magnitude > 0.1 then
		hand.Carry = { From = from, To = lies, Age = 0, Seconds = Tune.KNOCKED }
	end
end

-- A Wake's place, every frame of it.
function GiantHands.Put(side: TSide, place: CFrame)
	if not hands then return end
	local hand = hands[side]
	-- It comes up facing the right way, and steers from there.
	hand.Place = if hand.Age <= Tune.DIVE / 6 then place else hand.Place.Rotation + place.Position
	hand.Faces = place.Rotation
end

-- It goes on with the clip it is in on `to`, over `seconds`.
function GiantHands.Carry(side: TSide, to: CFrame, seconds: number)
	local set = hands
	if not set then return end
	local hand = set[side]
	hand.Carry = { From = placeOf(hand), To = to, Age = 0, Seconds = math.max(seconds, 0.05) }
end

function GiantHands.ClipOf(side: TSide): string?
	return if hands then hands[side].Clip else nil
end

-- A bone of it in the world as it is drawn now, nil with none.
function GiantHands.Bone(side: TSide, name: string): CFrame?
	local hand = if hands then hands[side] else nil
	if not hand or not hand.IsShown then return nil end
	local bone = hand.Bones[name]
	return if bone then bone.TransformedWorldCFrame else nil
end

-- Shot: it flashes as a boss does.
function GiantHands.Hit(side: TSide)
	local hand = if hands then hands[side] else nil
	if not hand or not hand.IsShown then return end
	if hand.FlashEndsAt == 0 then hand.Flash.FillTransparency = Tune.FLASH_FROM end
	hand.FlashEndsAt = os.clock() + Tune.FLASH
end

-- Its "Body" or "Crystal" lit, or dark (The Core's end). Only a change is written: a write rebuilds the whole of it.
function GiantHands.SetLook(part: string, isLit: boolean)
	local set = hands
	if not set then return end
	for _, hand in { set.L, set.R } do
		if (hand.Looks[part] ~= false) == isLit then continue end
		local dark = hand.Model:FindFirstChild(part .. "Dark")
		local own = hand.Model:FindFirstChild(if part == "Body" then "Bone" else part)
		if not dark or not dark:IsA("BasePart") or not own or not own:IsA("BasePart") then continue end
		hand.Looks[part] = isLit
		own.Transparency = if isLit then 0 else 1
		dark.Transparency = if isLit then 1 else 0
	end
end

-- ============================== Posed ==============================

-- 1 to 0 over the way, at rest at both ends, and the share of the way's seconds the speed it left with still takes it on.
local function wayShares(u: number): (number, number)
	return 1 - u * u * (3 - 2 * u), u * (1 - u) * (1 - u)
end

local function eased(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v * (3 - 2 * v)
end

-- One swell of it between `from` and `to`, 0 outside.
local function swell(u: number, from: number, to: number): number
	if u <= from or u >= to then return 0 end
	local wave = math.sin(math.pi * (u - from) / (to - from))
	return wave * wave
end

-- What is left of a long way, 1 to 0: drawn back first, soon at its fastest and long slowing, and there with some speed left (hand.Past
-- takes it on from that).
local function longShare(way: TWay, u: number): number
	local rest = 1 - u
	return rest ^ (Tune.SLOWS + 1) * (1 + (Tune.SLOWS + 1) * u)
		+ way.Arrives * u * u * rest
		+ way.Winds * swell(u, 0, 0.42)
end

-- How far up its arc and out on its bend: slowly off, highest before the middle, and level again only as it is there. 1 at the most.
local BOW_MOST = 0.417 ^ 2 * 0.583 ^ 2.8
local function bowOf(u: number): number
	return u * u * (1 - u) ^ 2.8 / BOW_MOST
end

-- Its claws reared back, as it is lifted before it goes in.
local function reared(hand: THand, way: TWay): CFrame
	return way.From.Rotation * CFrame.Angles(-Tune.REARS, 0, if hand.Side == "L" then -0.4 else 0.4)
end

-- Which way a dive goes: over toward `to` and out to its side, its claws first.
local function aimDive(hand: THand, way: TWay, to: Vector3)
	local flat = (to - way.From.Position) * FLAT
	local far = flat.Magnitude
	-- Straight under it: the way its fingers point.
	local along = way.From.ZVector * FLAT
	local toward = if far > 1 then flat / far elseif along.Magnitude > 0.1 then along.Unit else Vector3.zAxis
	way.Toward = toward
	way.Reach = math.max(math.min(far * Tune.REACH, Tune.REACH_MOST), 3)
	local aside = UP:Cross(toward)
	-- The two of them bend apart.
	way.Bend = aside * (if aside:Dot(way.From.XVector) * (if hand.Side == "L" then 1 else -1) >= 0 then 1 else -1)
	local down = (toward * 0.42 - UP).Unit
	local enters = CFrame.fromMatrix(Vector3.zero, toward:Cross(down).Unit, down:Cross(toward:Cross(down)).Unit, down)
	-- One way round, settled now: a turn worked out again each frame may find the other way shorter half through.
	way.Enters, way.EntersBy = (reared(hand, way):Inverse() * enters):ToAxisAngle()
end

-- The palm `u` of the way through its dive.
local function diving(hand: THand, way: TWay, u: number): CFrame
	local from = way.From
	local lifts = Tune.LIFTS
	local side = if hand.Side == "L" then 1 else -1
	local high = from.Position.Y - floorY
	local up = Tune.LIFT * eased(u / lifts)
	if u > lifts then
		up -= (high + Tune.LIFT + Tune.DEEP) * ((u - lifts) / (1 - lifts)) ^ Tune.FALLS
	end
	local along = way.Reach * eased((u - lifts * 0.6) / 0.72) - Tune.BACK * swell(u, 0, lifts * 1.7)
	local at = from.Position
		+ way.Toward * along
		+ way.Bend * (Tune.BENDS * math.sin(math.pi * u))
		+ UP * up
		+ way.Speed * way.Seconds * u * (1 - u) * (1 - u)
	-- Reared, then over and in, rolling round its own fingers.
	local over = eased((u - lifts * 0.7) / 0.48)
	return from.Rotation:Lerp(reared(hand, way), eased(u / lifts))
			* CFrame.fromAxisAngle(way.Enters, way.EntersBy * over)
			* CFrame.Angles(0, 0, side * Tune.ROLLS * eased((u - lifts) / (1 - lifts)))
		+ at
end

-- Where the palm is drawn while it is still on its way to `fresh`; nil once there.
local function alongWay(hand: THand, way: TWay, fresh: CFrame): CFrame?
	local off = way.Off
	if not off then
		off = way.From.Position - fresh.Position
		local fromY, freshY = way.From.Position.Y - floorY, fresh.Position.Y - floorY
		local isOver, isUnder = fromY > -Tune.UNDER, freshY < -Tune.UNDER
		local isSeen, isHidden = fromY > -Tune.HIDDEN, freshY < -Tune.HIDDEN
		if not isSeen then
			if isHidden then return nil end
			-- It changed place unseen, and comes up where the new clip has it.
			off = Vector3.new(0, off.Y, 0)
			way.Speed = Vector3.zero
			way.Seconds = math.max(way.Seconds, RISES[hand.Clip :: string] or Tune.RISE)
			way.Arrives = Tune.ARRIVES
			-- Up on a bend, rolling out of the turn it swam in.
			local side = if hand.Side == "L" then 1 else -1
			local aside = fresh.XVector * FLAT
			if aside.Magnitude > 0.1 then way.Bend = aside.Unit * side * Tune.SURFACES end
			way.Turned = CFrame.Angles(math.rad(-20), 0, side * Tune.ROLLS * 0.7)
		else
			way.Turned = fresh.Rotation:Inverse() * way.From.Rotation
		end
		way.Off = off
		local flat = (off * FLAT).Magnitude
		-- Its knuckles only just out before and after is no dive: it ploughs there.
		way.IsDive = isSeen and isUnder and flat > Tune.NEAR and (isHidden or fromY > 0)
		way.HasDived = not isOver
		if way.IsDive then
			-- (Waiting already: the second of two.)
			local short = DIVES[hand.Clip :: string]
			hand.Waits += short or math.min(
				Tune.DIVE + math.max(fromY - Tune.DIVE_HIGH, 0) / Tune.DIVE_SPEED,
				Tune.DIVE_MOST
			)
			aimDive(hand, way, fresh.Position)
		end
		local clip = hand.Clip :: string
		way.Arc = if isOver and not isUnder and not FLAT_WAY[clip] then math.min(flat * Tune.ARC, Tune.ARC_MOST) else 0
		if isOver and not isUnder and flat > Tune.LONG and not OWN_WEIGHT[clip] then
			way.Winds = math.min(Tune.WINDS / flat, Tune.OF_WAY)
			way.Arrives = Tune.ARRIVES
			-- Out from him, never through him.
			local middle = if groundOf then groundOf().Position else way.From.Position
			local aside = UP:Cross((off * FLAT).Unit)
			local out = (way.From.Position + fresh.Position) / 2 - middle
			way.Bend = aside * (math.min(flat * Tune.BOWS, Tune.BOWS_MOST) * (if aside:Dot(out) < 0 then -1 else 1))
		end
		if
			way.Arrives == 0
			and fromY < 0
			and freshY > 0
			and not way.IsDive
			and not SOFT[clip]
			and not OWN_WEIGHT[clip]
		then
			-- Sent off again with its knuckles only just coming out: it comes up as any other.
			way.Arrives = Tune.ARRIVES
			way.Seconds = math.max(way.Seconds, RISES[clip] or Tune.RISE)
		end
		local _, angle = way.Turned:ToAxisAngle()
		way.Seconds = if way.IsDive
			then hand.Waits
			else math.clamp(
				(off.Magnitude + (if LONG[clip] then 2 * way.Arc else 0)) / Tune.SPEED,
				math.max(way.Seconds, math.deg(math.abs(angle)) / Tune.TURN),
				math.max(
					LONG[clip] or Tune.LONGEST,
					way.Seconds,
					if FAR[clip] then off.Magnitude / Tune.FAR_SPEED else 0
				)
			)
	end
	local u = way.Age / way.Seconds
	if u >= 1 then return nil end
	if way.IsDive then
		-- The second of two hangs on a moment longer, still going as it went.
		local at = diving(hand, way, u)
		if not way.HasDived and at.Y < floorY + 2 then
			way.HasDived = true
			if onDive then onDive(hand.Side) end
		end
		return at
	end
	local share, carried = wayShares(u)
	-- On him, a turn of his is not a whip of a hand still far from him: it goes from where it was, not from where that would be by now.
	if ON_HIM[hand.Clip :: string] then off = way.From.Position - fresh.Position end
	if LIFTED[hand.Clip :: string] then
		local over = wayShares(u ^ Tune.OVER)
		off = Vector3.new(off.X * over, off.Y * share, off.Z * over)
		local turned = wayShares(math.clamp((u - Tune.TURNS) / (1 - Tune.TURNS), 0, 1))
		return fresh.Rotation * CFrame.identity:Lerp(way.Turned, turned)
			+ (fresh.Position + off + way.Speed * way.Seconds * carried)
	end
	if way.Arrives > 0 then
		local left = longShare(way, u)
		local bow = bowOf(u)
		local at = fresh.Position + off * left + way.Speed * way.Seconds * carried + (UP * way.Arc + way.Bend) * bow
		-- It turns on the way, and has turned before it is there.
		return fresh.Rotation * CFrame.identity:Lerp(way.Turned, 1 - eased((u - 0.14) / 0.62)) + at
	end
	local at = fresh.Position + off * share + way.Speed * way.Seconds * carried + UP * way.Arc * 4 * u * (1 - u)
	return fresh.Rotation * CFrame.identity:Lerp(way.Turned, share) + at
end

-- What the palm's own way does to the rest of it, by how it went this frame.
local function drag(hand: THand, shown: CFrame, dt: number)
	if OWN_WEIGHT[hand.Clip :: string] then
		hand.Loose = 0
		return
	end
	hand.Loose = if hand.Way
		then math.min(hand.Loose + dt / Drag.COMES, 1)
		else math.max(hand.Loose - dt / Drag.FADES, 0)
	if hand.Loose <= 0 then
		-- (Nothing of this way is left for the next.)
		hand.Slow, hand.Behind, hand.BehindSpeed = hand.Speed, Vector3.zero, Vector3.zero
		return
	end
	if dt <= 0 then return end
	local last = hand.Shown
	local speed = if last then (shown.Position - last.Position) / dt else hand.Slow
	if speed.Magnitude > Drag.JUMP then speed = hand.Slow end
	hand.Slow += (speed - hand.Slow) * (1 - math.exp(-Drag.FOLLOWS * dt))
	local pull = (hand.Slow - speed) * Drag.PULLS
	local far = pull.Magnitude
	if far > 0.01 then
		pull *= Drag.MOST * math.tanh(far / Drag.MOST) / far
	end
	hand.Behind, hand.BehindSpeed = springStep(hand.Behind, hand.BehindSpeed, pull, Drag.OMEGA, Drag.DAMPING, dt)
end

-- The fingers' own share of it, over what their clip and its blend have just posed.
local function trail(hand: THand, shown: CFrame, dt: number)
	local isOn = hand.Loose > 0
	local pull = if isOn then -shown:VectorToObjectSpace(hand.Behind).Y * hand.Loose else 0
	for _, finger in hand.Trailing do
		if not isOn and #finger.Written == 0 then continue end
		if dt > 0 then
			finger.Bent, finger.Speed = springStep(finger.Bent, finger.Speed, pull, finger.Omega, 0.4, dt)
		end
		if not isOn then
			finger.Bent, finger.Speed = 0, 0
			table.clear(finger.Written)
			continue
		end
		local bent = math.clamp(finger.Bent, -3.2, 3.2)
		for index, bone in finger.Bones do
			local fresh = bone.Transform
			local base = if hand.Spear > 0
				then fresh:Lerp(CFrame.Angles(SPEAR_BENT, 0, 0), SPEAR * hand.Spear)
				else fresh
			local put = base * CFrame.Angles(bent * (if index == 1 then Drag.KNUCKLE else Drag.TIP), 0, 0)
			bone.Transform = put
			finger.Written[index], finger.Fresh[index] = put, fresh
		end
	end
end

-- What trail wrote is taken off again: no clip poses a bone while the game's clock stands.
local function untrail(hand: THand)
	for _, finger in hand.Trailing do
		for index, bone in finger.Bones do
			if finger.Written[index] and bone.Transform == finger.Written[index] then
				bone.Transform = finger.Fresh[index]
			end
		end
	end
end

local function pose(hand: THand, dt: number)
	if not hand.Clip then return end
	hand.IsShown = true
	untrail(hand)
	hand.Fingers:Step(dt, 1)
	local palm, cuff = hand.Palm, hand.Cuff
	-- Off the clip's root, as the Animator has just posed them.
	local held = palm.CFrame * palm.Transform
	local written = hand.CuffWritten
	local freshCuff = if written and cuff.Transform == written then hand.CuffFresh else cuff.Transform
	local offPalm = held:Inverse() * cuff.CFrame * freshCuff
	local fresh = placeOf(hand) * held
	local shown = fresh
	hand.CuffWritten = nil
	hand.Spear = 0
	local isGone = false
	local way = hand.Way
	if way then
		way.Age += dt
		local on = alongWay(hand, way, fresh)
		if on then
			shown = on
			local u = way.Age / way.Seconds
			offPalm = way.Cuff:Lerp(offPalm, if way.IsDive then 0 else u * u * (3 - 2 * u))
			if way.IsDive then hand.Spear = eased((u - 0.1) / 0.45) end
		else
			hand.Way = nil
			-- Under the floor it changed place unseen.
			isGone = way.IsDive
			local off = way.Off
			if way.Arrives > 0 and off then
				local speed = -off * (way.Arrives / way.Seconds)
				if speed.Magnitude > Tune.PAST_MOST then speed = speed.Unit * Tune.PAST_MOST end
				hand.PastSpeed = speed
			end
		end
	end
	if hand.PastSpeed ~= Vector3.zero then
		hand.Past, hand.PastSpeed =
			springStep(hand.Past, hand.PastSpeed, Vector3.zero, Tune.PAST_OMEGA, Tune.PAST_DAMPING, dt)
		shown += hand.Past
		if hand.Past.Magnitude < 0.01 and hand.PastSpeed.Magnitude < 0.05 then
			hand.Past, hand.PastSpeed = Vector3.zero, Vector3.zero
		end
	end
	hand.CuffShown = offPalm
	if isGone then
		hand.Shown, hand.Loose = nil, 0
		hand.Slow, hand.Behind, hand.BehindSpeed = Vector3.zero, Vector3.zero, Vector3.zero
	end
	drag(hand, shown, dt)
	local last = hand.Shown
	if dt > 0 then hand.Speed = if last then (shown.Position - last.Position) / dt else Vector3.zero end
	hand.Shown = shown
	local drawn = shown
	local loose = hand.Loose
	if loose > 0 then
		-- The wrist goes first, and the claws after it.
		local behind = hand.Behind * loose
		local turn = shown.ZVector:Cross(behind) * Drag.TOWS
		local angle = turn.Magnitude
		if angle > 1e-3 then
			drawn = CFrame.fromAxisAngle(turn / angle, math.min(angle, 0.5)) * shown.Rotation + shown.Position
		end
		offPalm += drawn:VectorToObjectSpace(behind) * 0.7
	end
	if hand.Way or loose > 0 then
		local put = cuff.CFrame:Inverse() * held * offPalm
		cuff.Transform = put
		hand.CuffWritten, hand.CuffFresh = put, freshCuff
	elseif written then
		cuff.Transform = freshCuff
	end
	trail(hand, drawn, dt)
	hand.Root.Transform = hand.Inverse * drawn * held:Inverse()
end

-- His last scene turns him in one frame, on a cut: his hands go round with him, wherever they were.
local function takeStage(set: TSet)
	local at = giantEnding.Stage()
	if stage or not at then return end
	local turned = at * (if groundOf then groundOf() else at):Inverse()
	stage = at
	for _, hand in { set.L, set.R } do
		hand.Place = turned * hand.Place
		hand.Speed = turned:VectorToWorldSpace(hand.Speed)
		if hand.Shown then hand.Shown = turned * hand.Shown end
		local way = hand.Way
		if way then
			way.From = turned * way.From
			way.Speed = turned:VectorToWorldSpace(way.Speed)
		end
	end
end

local function poseBoth()
	local set = hands
	if not set then return end
	takeStage(set)
	local dt = owed
	owed = 0
	clock += dt
	pose(set.L, dt)
	pose(set.R, dt)
	if onPosed then onPosed() end
end

local function stepClip(hand: THand, dt: number)
	local name = hand.Clip
	if not name then return end
	if hand.FlashEndsAt > 0 and os.clock() >= hand.FlashEndsAt then
		hand.FlashEndsAt = 0
		hand.Flash.FillTransparency = 1
	end
	if dt <= 0 then return end
	hand.Age += dt
	local carry = hand.Carry
	if carry then
		carry.Age += dt
	end
	local faces = hand.Faces
	if faces then
		local place = hand.Place
		local _, angle = place.Rotation:ToObjectSpace(faces):ToAxisAngle()
		local most = math.rad(Tune.STEERS) * dt
		hand.Place = place.Rotation:Lerp(faces, if math.abs(angle) > most then most / math.abs(angle) else 1)
			+ place.Position
	end
	if HANGS_ON[name] and hand.Age >= hand.Length then begin(hand, "HandIdle", hand.Age - hand.Length, true) end
	local next = GOES_ON[name]
	if next and hand.Age >= hand.Length then begin(hand, next, 0, false) end
	local track = hand.Track
	if not track then return end
	local at, waits = hand.Age, hand.Waits
	-- (The second of two that only began late takes its time to catch up.)
	local catches = if waits <= Tune.LATE then Tune.CATCHES * 2.5 else Tune.CATCHES
	if at < waits * catches then at = math.max(at - waits, 0) * catches / (catches - 1) end
	track.TimePosition = if LOOPED[hand.Clip :: string]
		then at % hand.Length
		else math.clamp(at, 0, hand.Length - Tune.HOLD)
end

-- Once a frame before the Animator, `dt` of the clips' own time.
function GiantHands.Step(dt: number)
	local set = hands
	if not set then return end
	owed += dt
	stepClip(set.L, dt)
	stepClip(set.R, dt)
end

-- ============================== His ==============================

-- They are his from now on: `ground` his Root's place, `dives` told as one goes down through the floor where it hung. Out of sight
-- until Play. `posed` runs each frame once both hands' bones stand as they will be drawn (what makes way for them, shatteredBody).
function GiantHands.Own(isCore: boolean, ground: () -> CFrame, dives: (side: TSide) -> (), posed: (() -> ())?)
	GiantHands.Clear()
	-- A boss brought at once (the console, somebody in late) has all of it built now.
	repeat
		local isWhole = GiantHands.Warm(isCore)
	until isWhole
	hands = sets[isCore]
	if not hands then return end
	groundOf, onDive, onPosed = ground, dives, posed
	floorY = ground().Position.Y
	owed = 0
	GiantHands.SetLook("Body", true)
	GiantHands.SetLook("Crystal", true)
	if not poser then poser = RunService.PreSimulation:Connect(frameLabel("GiantHands", poseBoth)) end
end

function GiantHands.Clear()
	if poser then
		poser:Disconnect()
		poser = nil
	end
	onPosed, stage = nil, nil
	local set = hands
	hands = nil
	if not set then return end
	for _, hand in { set.L, set.R } do
		if hand.Track then hand.Track:Stop(0) end
		hand.Track, hand.Clip, hand.Way, hand.Carry, hand.Shown = nil, nil, nil, nil, nil
		hand.Fingers:Cancel()
		hand.CuffWritten = nil
		untrail(hand)
		for _, finger in hand.Trailing do
			finger.Bent, finger.Speed = 0, 0
			table.clear(finger.Written)
		end
		hand.Loose, hand.Slow, hand.Behind, hand.BehindSpeed = 0, Vector3.zero, Vector3.zero, Vector3.zero
		hand.IsShown = false
		hand.FlashEndsAt = 0
		hand.Flash.FillTransparency = 1
		hand.Root.Transform = hand.Inverse * AWAY
	end
end

return GiantHands
