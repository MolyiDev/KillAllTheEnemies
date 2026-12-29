-- The two hands of the Shattered Giant and The Core as this client draws them: a rig of its own each, no enemy's (the server's
-- GiantHand is only what a shot hits), posed by the clip the server says it is in (EBossMoves.HandClip) on the clip's own root.
-- From one clip to the next a hand is carried over in the world: its root jumps from place to place, so the palm goes from
-- where it was seen, at the speed it had, to where the new clip has it, over the ground or down through it, and its fingers and
-- cuff change on the way. BossController's GiantShattered tells it what to do; it poses itself after the Animator each frame.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)
local inertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local Sight = require(script.Parent.Parent.Parent.Utils.coreLava.Engine.Sight)
local shatteredBeats = require(script.Parent.Parent.Parent.Utils.shatteredBeats)
local GiantBoxes = require(script.Parent.GiantBoxes)

local GiantHands = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local AWAY = CFrame.new(20000, 0, 0)

local Tune = table.freeze({
	-- A clip comes in over this long, or as SOFT says, and longer when the hand has further to go: no faster than this on the whole.
	BLEND = 0.22,
	SPEED = 46,
	LONGEST = 1.1,
	-- To a torn strip and home from it (FAR): this fast, however long it takes.
	FAR_SPEED = GiantCore.Shattered.Rip.Speed,
	-- The way there goes up over the ground by this much of its length, at most.
	ARC = 0.3,
	ARC_MOST = 14,
	-- The speed it leaves with is carried on up to this.
	LEAVES = 60,
	-- A new clip that has the palm this far under the floor, more than NEAR from where it hangs over it: it goes down there, so long
	-- and so deep, and comes up here. The new clip waits for it, and has caught up by CATCHES times as long.
	UNDER = 4,
	NEAR = 4,
	DIVE = 0.2,
	CATCHES = 2.5,
	DEEP = 16,
	-- A clip that ends is held this long before its end.
	HOLD = 0.02,
	FLASH = 0.12,
	FLASH_FROM = 0.55,
})

-- Seconds of a clip's way in where it is not Tune.BLEND: some start on the last one's own last frame.
local SOFT: { [string]: number } = table.freeze({
	Wake = 0.18,
	HuntFist = 0.06,
	RipHold = 0.55,
	RipDrop = 0.12,
	CageBreak = 0.12,
	HandBreak = 0.12,
	HandHurt = 0.06,
	HandMend = 0.1,
})
local FAR: { [string]: boolean } = table.freeze({ Rip = true, RipHold = true, HandIdle = true })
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
	EndHands = "Root",
}) :: any
local LOOPED: { [string]: boolean } = table.freeze({ HandIdle = true, Wake = true, RipHold = true })
-- These end as it hangs beside him.
local HANGS_ON: { [string]: boolean } =
	table.freeze({ HandUp = true, HandHurt = true, LockHands = true, RiseHands = true, CoreRiseHands = true })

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
	Arc: number,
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
	Carry: TCarry?,
	Way: TWay?,
	-- Seconds the clip waits for its dive.
	Waits: number,
	-- Seen through while it stands before the player's eye.
	Limb: Sight.TLimb?,
	-- The palm as last drawn, and how fast it went.
	Shown: CFrame?,
	Speed: Vector3,
	-- The cuff as last drawn off the palm, what was written on it, and what the clip had there.
	CuffShown: CFrame,
	CuffWritten: CFrame?,
	CuffFresh: CFrame,
	IsShown: boolean,
}
type TSet = { L: THand, R: THand }

-- Built once for each of the two giants, and kept.
local sets: { [boolean]: TSet } = {}
local building: { [boolean]: { [string]: THand } } = { [true] = {}, [false] = {} }
local hands: TSet? = nil
local groundOf: (() -> CFrame)? = nil
local floorY = 0
local onDive: ((side: TSide) -> ())? = nil
-- Seconds of the clips' own time since the last pose.
local owed = 0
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
		Carry = nil,
		Way = nil,
		Waits = 0,
		Limb = nil,
		Shown = nil,
		Speed = Vector3.zero,
		CuffShown = CFrame.identity,
		CuffWritten = nil,
		CuffFresh = CFrame.identity,
		IsShown = false,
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
	local ground = if groundOf then groundOf() else CFrame.identity
	if on == "Root" then return ground end
	if on == "Home" then
		local home = GiantCore.Shattered.Hand.Home
		return ground * CFrame.new(if hand.Side == "L" then home.X else -home.X, home.Y, home.Z)
	end
	local carry = hand.Carry
	if not carry then return hand.Place end
	local u = math.clamp(carry.Age / carry.Seconds, 0, 1)
	return carry.From:Lerp(carry.To, u * u * (3 - 2 * u))
end

local function begin(hand: THand, name: string, since: number, isCut: boolean)
	local track = trackOf(hand, name)
	-- What it was carried by ends where it stands now.
	hand.Place = placeOf(hand)
	hand.Carry = nil
	hand.Waits = 0
	hand.Clip = name
	-- One that holds somebody is what the squad shoots at: it never goes nearly out of sight.
	if hand.Limb then hand.Limb.Most = if name == "Cage" then Sight.COVER else Sight.CLEAR end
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

	local shown = hand.Shown
	if isCut or not shown or not hand.IsShown then
		hand.Way = nil
		hand.Fingers:Cancel()
		hand.CuffWritten = nil
		return
	end
	local soft = SOFT[name] or Tune.BLEND
	hand.Fingers:Start(soft)
	hand.Way = {
		From = shown,
		Speed = if hand.Speed.Magnitude > Tune.LEAVES then hand.Speed.Unit * Tune.LEAVES else hand.Speed,
		Cuff = hand.CuffShown,
		Age = 0,
		Seconds = soft,
		IsDive = false,
		HasDived = false,
		Off = nil,
		Arc = 0,
	}
end

-- Hand `side` begins clip `name` (its plain name), `since` seconds into it, on `place` (its root; nil: on him, or where it is).
function GiantHands.Play(side: TSide, name: string, since: number?, place: CFrame?)
	local set = hands
	if not set then return end
	local hand = set[side]
	begin(hand, name, since or 0, false)
	if place then hand.Place = place end
end

-- A Wake's place, every frame of it.
function GiantHands.Put(side: TSide, place: CFrame)
	if hands then hands[side].Place = place end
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

-- Where the palm is drawn while it is still on its way to `fresh`; nil once there.
local function alongWay(hand: THand, way: TWay, fresh: CFrame): CFrame?
	local off = way.Off
	if not off then
		off = way.From.Position - fresh.Position
		way.Off = off
		local flat = (off * FLAT).Magnitude
		local isOver = way.From.Position.Y > floorY - Tune.UNDER
		local isUnder = fresh.Position.Y < floorY - Tune.UNDER
		if not isOver and isUnder then return nil end
		way.IsDive = isOver and isUnder and flat > Tune.NEAR
		if way.IsDive then hand.Waits = Tune.DIVE end
		way.Seconds = if way.IsDive
			then Tune.DIVE
			else math.clamp(
				off.Magnitude / Tune.SPEED,
				way.Seconds,
				math.max(
					Tune.LONGEST,
					way.Seconds,
					if FAR[hand.Clip :: string] then off.Magnitude / Tune.FAR_SPEED else 0
				)
			)
		way.Arc = if isOver and not isUnder then math.min(flat * Tune.ARC, Tune.ARC_MOST) else 0
	end
	local u = way.Age / way.Seconds
	if u >= 1 then return nil end
	if way.IsDive then
		local from = way.From.Position
		local at = from + way.Speed * FLAT * way.Seconds * u * (1 - u / 2) * 0.5
		at -= UP * (from.Y - floorY + Tune.DEEP) * u * u
		if not way.HasDived and at.Y < floorY + 2 then
			way.HasDived = true
			if onDive then onDive(hand.Side) end
		end
		return way.From.Rotation + at
	end
	local share, carried = wayShares(u)
	local at = fresh.Position + off * share + way.Speed * way.Seconds * carried + UP * way.Arc * 4 * u * (1 - u)
	return way.From.Rotation:Lerp(fresh.Rotation, 1 - share) + at
end

local function pose(hand: THand, dt: number)
	if not hand.Clip then return end
	hand.IsShown = true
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
	local way = hand.Way
	if way then
		way.Age += dt
		local on = alongWay(hand, way, fresh)
		if on then
			shown = on
			local u = way.Age / way.Seconds
			offPalm = way.Cuff:Lerp(offPalm, if way.IsDive then 0 else u * u * (3 - 2 * u))
			local put = cuff.CFrame:Inverse() * held * offPalm
			cuff.Transform = put
			hand.CuffWritten, hand.CuffFresh = put, freshCuff
		else
			hand.Way = nil
			if written then cuff.Transform = freshCuff end
			-- Under the floor it changed place unseen.
			if way.IsDive then hand.Shown = nil end
		end
	end
	hand.CuffShown = offPalm
	local last = hand.Shown
	if dt > 0 then hand.Speed = if last then (shown.Position - last.Position) / dt else Vector3.zero end
	hand.Shown = shown
	hand.Root.Transform = hand.Inverse * shown * held:Inverse()
end

local function poseBoth()
	local set = hands
	if not set then return end
	local dt = owed
	owed = 0
	pose(set.L, dt)
	pose(set.R, dt)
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
	if HANGS_ON[name] and hand.Age >= hand.Length then begin(hand, "HandIdle", hand.Age - hand.Length, true) end
	local track = hand.Track
	if not track then return end
	local at, waits = hand.Age, hand.Waits
	if at < waits * Tune.CATCHES then at = math.max(at - waits, 0) * Tune.CATCHES / (Tune.CATCHES - 1) end
	track.TimePosition = if LOOPED[hand.Clip :: string]
		then at % hand.Length
		else math.clamp(at, 0, hand.Length - Tune.HOLD)
end

-- Seen through from now on where it stands before the player's eye (coreLava's Sight, which Giant steps).
local function see(hand: THand, side: TSide)
	if hand.Limb then return end
	local parts, boxes = {}, {}
	for _, part in hand.Model:GetChildren() do
		if part:IsA("BasePart") then table.insert(parts, part) end
	end
	for name, box in GiantBoxes[`Hand{side}`].All do
		local bone = hand.Bones[name]
		if bone then table.insert(boxes, { Bone = bone, Middle = box[1], Half = box[2] }) end
	end
	hand.Limb = Sight.Limb(parts, boxes)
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
-- until Play.
function GiantHands.Own(isCore: boolean, ground: () -> CFrame, dives: (side: TSide) -> ())
	GiantHands.Clear()
	-- A boss brought at once (the console, somebody in late) has all of it built now.
	repeat
		local isWhole = GiantHands.Warm(isCore)
	until isWhole
	hands = sets[isCore]
	if not hands then return end
	groundOf, onDive = ground, dives
	floorY = ground().Position.Y
	owed = 0
	see(hands.L, "L")
	see(hands.R, "R")
	GiantHands.SetLook("Body", true)
	GiantHands.SetLook("Crystal", true)
	if not poser then poser = RunService.PreSimulation:Connect(frameLabel("GiantHands", poseBoth)) end
end

-- Whether his hands are in the place at all.
function GiantHands.HasRigs(): boolean
	return hands ~= nil
end

function GiantHands.Clear()
	if poser then
		poser:Disconnect()
		poser = nil
	end
	local set = hands
	hands = nil
	if not set then return end
	for _, hand in { set.L, set.R } do
		if hand.Track then hand.Track:Stop(0) end
		hand.Track, hand.Clip, hand.Way, hand.Carry, hand.Shown = nil, nil, nil, nil, nil
		hand.Fingers:Cancel()
		hand.CuffWritten = nil
		if hand.Limb then Sight.Drop(hand.Limb) end
		hand.Limb = nil
		hand.IsShown = false
		hand.FlashEndsAt = 0
		hand.Flash.FillTransparency = 1
		hand.Root.Transform = hand.Inverse * AWAY
	end
end

return GiantHands
