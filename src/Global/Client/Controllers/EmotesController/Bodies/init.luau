-- The bodies that play an emote, every player's on every client, in both places. What an emote is stands in Moves, how a
-- body is acted in Acting, what is read off and written on its joints in Joints, the local player's own body in Own.
-- An emote is laid over whatever the body does by a share for each part, eased on its own time: a wave or a hand held out
-- has the left arm (and with empty hands a little of the chest) of a body that walks on; a dance all of one that stands;
-- a pair the whole of both. A pair is drawn on its marks: its other player's body comes a trip late, and the hands meet.
-- The joints are written after the Animator and after every tool's own arms, before a drink's: connections fire
-- last-connected-first, so this one is made as the module loads.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(script.Parent.Parent.BodyPoseController)
local Acting = require(script.Acting)
local Dances = require(script.Dances)
local Joints = require(script.Joints)
local Moves = require(script.Moves)
local Own = require(script.Own)
local Types = require(script.Parent.Types)
local bodyPoseTune = require(script.Parent.Parent.BodyPoseController.Tune)
local emoteLayers = require(script.Parent.Parent.Parent.Utils.emoteLayers)
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local fingerHands = require(script.Parent.Parent.Parent.Utils.fingerHands)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local decoyPose = require(ReplicatedStorage.GlobalShared.Utils.decoyPose)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local TData = require(ReplicatedStorage.Types.TData)
local bodyFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.bodyFit)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- Farther from the camera than this a body is not acted (the body pose's own range).
	RANGE = 300,
	MAX_DT = 0.1,
	-- How long each part takes to an emote (seconds), and back from one, the legs first and the arms last.
	IN = table.freeze({ Torso = 0.2, Head = 0.18, ArmR = 0.2, ArmL = 0.16, Legs = 0.2, Lean = 0.2 }),
	OUT = table.freeze({ Torso = 0.3, Head = 0.36, ArmR = 0.38, ArmL = 0.42, Legs = 0.24, Lean = 0.34 }),
	-- How stiffly an arm let go of goes back to hang, and how soon its hand is off what it was on.
	LET_GO_RATE = 13,
	PALM_OUT = 0.12,
	-- An arm goes back over to the body's own once it is this near to it (radians): blended from straight up, it went round
	-- behind the back and flipped.
	ARM_NEAR = 2,
	-- What the head takes back of the chest's lean under it.
	LEVEL = 0.8,
	-- A pair's run: seconds before the first step of who held the hand out (who answers goes at once), the share of the
	-- run spent getting up to speed, and the seconds at its end over which this much of the speed is left to the slap.
	REACT = 0.12,
	GATHER = 0.3,
	ARRIVE = 0.16,
	ARRIVE_SPEED = 0.35,
	-- A body is drawn this far off where its player really is (its trip's lag), and past it less and less, OFF_MORE at
	-- most: one that is stopped does not stop dead.
	OFF_FREE = 1.6,
	OFF_MORE = 1,
	-- Farther off its way than this it has been put or carried somewhere else, and is out of the pair.
	LOST = 7,
	-- Less way than this to go, or a way back: it steps there on its own feet, not at a run.
	RUN_LEAST = 1,
	-- Chest to chest at the slap the palms still meet up to this far apart (times the two's size); past it both miss. For
	-- what is over an arm's reach each steps in up to so much more, and its arm comes out of the shoulder so much more.
	MEET_MOST = 5.5,
	STEP_IN = 0.4,
	STRETCH = 0.25,
	-- Where they meet follows where the two really are from so long before the slap, this fast; it is settled at the end of
	-- the wind up.
	WATCH_FROM = 0.5,
	WATCH_RATE = 14,
	SETTLES = 0.2,
	TURN_SECONDS = 0.28,
	-- After the last throw of a game: the bodies are their players' again.
	RPS_FREE = 0.9,
	-- Given back, whoever walks this fast (studs a second) is let out of what is left of the show.
	WALKS = 3,
	-- The playing hand is a fist from the moment it is held out (or answers) but for each throw as it is shown, and
	-- comes off as the arm falls: so long after the last throw, or with this little of an arm let go of still the
	-- emote's.
	HAND_OFF = 1.72,
	HAND_LEAVES = 0.4,
	-- A dance let go of: slowed to a stop in this long, and all of the body its own again in this long (seconds).
	DANCE_STOPS = 0.07,
	DANCE_OUT = 0.4,
	-- From one emote straight into another (seconds).
	BLEND = 0.25,
	-- Dances this near (studs) to each other are on one beat.
	TOGETHER = 60,
	-- What a dance throws as a round ends goes off as the next begins: played once, it goes on for this much of it.
	ROUND_ENDS = 0.1,
	-- And no longer than this: one that has no end is held till its player walks off.
	ONCE_MOST = 12,
	-- First person comes back this long after the last emote (an answered hand goes from one straight into the other).
	WATCH_ON = 0.3,
})
local NONE: Moves.TShares = table.freeze({ Torso = 0, Head = 0, ArmR = 0, ArmL = 0, Legs = 0 })
local WHOLE: Moves.TShares = table.freeze({ Torso = 1, Head = 1, ArmR = 1, ArmL = 1, Legs = 1 })
-- Sat on a mount or gliding, a dance is of the arms and the head alone.
local RIDING: Moves.TShares = table.freeze({ Torso = 0, Head = 1, ArmR = 1, ArmL = 1, Legs = 0 })
-- The arms of a body whose hand has fingers: R6's own both, however round its avatar's are.
local ARMS = table.freeze({ ["Left Arm"] = true, ["Right Arm"] = true })
-- To the middle of the left arm from its pivot, and back.
local ROLL_AT, ROLL_BACK = CFrame.new(-Acting.OWN[4]), CFrame.new(Acting.OWN[4])
local ONE_ARM: Moves.TShares = table.freeze({ Torso = 0, Head = 0, ArmR = 0, ArmL = 1, Legs = 0 })

-- Where a pair's hands meet, on the floor, worked out from where the two can really be: both parts read the one.
type TMeeting = {
	Middle: Vector3,
	-- From chest to chest as the hands meet (studs), and whether that is too far for them. Settled at the wind up's end.
	Gap: number,
	IsMiss: boolean,
	IsSettled: boolean,
}

-- A body's part in a pair.
type TPart = {
	Meeting: TMeeting,
	-- Its clock, and what the hands meet at on it.
	Now: number,
	MeetsAt: number,
	IsFirst: boolean,
	IsDap: boolean,
	Goes: number,
	IsWinner: boolean,
	Shape: { string },
	-- Its root as it was found, its mark, and where it steps back to after a dap.
	From: Vector3,
	FromYaw: number,
	Mark: Vector3,
	Back: Vector3,
	IsRunning: boolean,
	-- The way to the other, and to this body's left; how much bigger than two avatars' own size the two are.
	Way: Vector3,
	Aside: Vector3,
	High: number,
	Other: BasePart?,
}

type TActor = {
	Model: Model,
	Joints: Joints.TJoints,
	-- Nil for the first frame, whose pose (Before) says how fast the second is going.
	Acting: Acting.TActing?,
	Before: { number }?,
	Move: Moves.TMove,
	Kicked: number,
	-- Seconds on its move's clock, as told and as acted.
	Now: number,
	Clock: number,
	-- What it is to have of the body and what it has: Lean, the little a layer adds to the chest and the head.
	Want: Moves.TShares,
	Share: { [string]: number },
	-- Laid over a body that goes on doing what it does (a wave), or the body itself.
	IsLayer: boolean,
	Part: TPart?,
	-- The Decoy's dance it does, how far into it its own clock began, and the rows it is worked out in.
	Dance: decoyPose.TPose?,
	DanceFrom: number,
	-- How much of a held pose is left once it is let go of.
	Left: number,
	-- How far it has been slowed to a stop since (0 to 1).
	Slowed: number,
	-- How its parts were as it left another emote for this one, eased out of over BLEND.
	Leaving: { CFrame }?,
	Rows: decoyPose.TRows?,
	-- Which way a dance that turns round was facing as it was let go of (radians).
	LetGoFacing: number?,
	-- The hand that plays rock, paper, scissors, and the beat of Moves it is on.
	Hand: fingerHands.THand?,
	Shown: fingerHands.TBeat?,
	-- From then on it is only on its way back, off the root as it was then.
	IsLetGo: boolean,
	Off: CFrame,
	-- This took the body's movement look off it (BodyPoseController.Hold).
	IsHolding: boolean,
}

local Bodies = {}

local actors: { [Model]: TActor } = {}
local byPlayer: { [Player]: TActor } = {}
-- When the local player last had an emote to see (os.clock).
local watchedAt = -math.huge

-- ============================== What a body is on ==============================

-- `model`'s actor put on `move` from its start, whatever it was on; nil for no R6 body.
local function begin(model: Model, move: Moves.TMove, want: Moves.TShares, isLayer: boolean): TActor?
	local actor = actors[model]
	if not actor then
		local joints = Joints.Of(model)
		if not joints then return nil end
		local made: TActor = {
			Model = model,
			Joints = joints,
			Acting = nil,
			Before = nil,
			Move = move,
			Kicked = 0,
			Now = 0,
			Clock = 0,
			Want = want,
			Share = { Torso = 0, Head = 0, ArmR = 0, ArmL = 0, Legs = 0, Lean = 0 },
			IsLayer = isLayer,
			Part = nil,
			Dance = nil,
			DanceFrom = 0,
			Left = 1,
			Slowed = 0,
			Leaving = nil,
			Rows = nil,
			LetGoFacing = nil,
			Hand = nil,
			Shown = nil,
			IsLetGo = false,
			Off = CFrame.identity,
			IsHolding = false,
		}
		actors[model] = made
		return made
	end
	local acting = actor.Acting
	actor.Leaving = if acting then table.clone(acting.Turns) else nil
	-- A dance leaves the springs where they were before it.
	if acting and actor.Dance then
		acting.Blend = { From = table.clone(acting.Turns), Offsets = nil, Age = 0, For = Tune.BLEND }
	end
	actor.Move, actor.Kicked = move, 0
	actor.Now, actor.Clock = 0, 0
	actor.Want, actor.IsLayer = want, isLayer
	actor.Part, actor.IsLetGo = nil, false
	actor.Dance = nil

	return actor
end

local function removeHand(actor: TActor)
	local hand = actor.Hand
	if not hand then return end
	actor.Hand, actor.Shown = nil, nil
	fingerHands.Remove(hand)
	equipmentPieces.HoldPlain(actor.Model, nil)
end

local function release(actor: TActor)
	if not actor.IsHolding then return end
	actor.IsHolding = false
	BodyPoseController.Hold(actor.Model, false)
end

-- The root in an avatar's own size: Acting's space.
local function unitOf(joints: Joints.TJoints): CFrame
	local root = joints.Root.CFrame
	return CFrame.new(root.Position / joints.Scale) * root.Rotation
end

-- On its way back to what the body does, from how it moves now.
local function letGo(actor: TActor)
	if actor.IsLetGo then return end
	actor.IsLetGo = true
	actor.Want = NONE
	release(actor)
	local acting = actor.Acting
	if not acting then return end
	actor.Off = unitOf(actor.Joints):ToObjectSpace(acting.Frame)
	Acting.LetGo(acting, Moves.REST, Tune.LET_GO_RATE)
end

local function drop(actor: TActor)
	if actors[actor.Model] == actor then actors[actor.Model] = nil end
	removeHand(actor)
	release(actor)
	if actor.Model.Parent then Joints.Restore(actor.Joints) end
end

-- ============================== A pair's way ==============================

-- How much of its run a body has done `t` seconds into one that is over at `ends`: up to speed, on, and part of the speed
-- still there as the slap takes it.
local function runShare(t: number, from: number, ends: number): number
	local long = ends - from
	local x = math.clamp(t - from, 0, long)
	local gather, arrive = Tune.GATHER * long, Tune.ARRIVE
	local lost = 1 - Tune.ARRIVE_SPEED
	local whole = long - gather / 2 - arrive * lost / 2
	local w = math.min(x / gather, 1)
	local gone = gather * (w ^ 3 - w ^ 4 / 2) + math.max(math.min(x, long - arrive) - gather, 0)
	local v = math.max(x - (long - arrive), 0) / arrive
	return (gone + arrive * (v - lost * (v ^ 3 - v ^ 4 / 2))) / whole
end

-- Its own seconds from the hands meeting: both stand still on a slap for Moves.STOP.
local function ownTime(part: TPart, clock: number): number
	local t = clock - part.MeetsAt
	return if t < 0 or not part.IsDap or part.Meeting.IsMiss then t else math.max(t - Moves.STOP, 0)
end

-- Where its root is to be at `clock`, across the floor.
local function placeAt(part: TPart, clock: number): Vector3
	local t = ownTime(part, clock)
	if t < 0 then
		local from = if part.IsFirst then Tune.REACT else 0
		return part.From:Lerp(part.Mark, runShare(clock, from, part.MeetsAt))
	end
	if not part.IsDap or part.Meeting.IsMiss then return part.Mark end
	return part.Mark:Lerp(part.Back, Acting.Ease((t - Moves.FREE) / Moves.APART.Seconds))
end

local function yawAt(part: TPart, clock: number): number
	local toward = Acting.YawOf(part.Way)
	return part.FromYaw + Acting.Wrap(toward - part.FromYaw) * Acting.Ease(clock / Tune.TURN_SECONDS)
end

-- The clock at which its player has the body back.
local function freeAt(part: TPart): number
	if part.Meeting.IsMiss then return part.MeetsAt + Moves.MISS_FREE end
	if part.IsDap then return part.MeetsAt + Moves.STOP + Moves.FREE + Moves.APART.Seconds end
	return part.MeetsAt + part.Goes * EmotesCore.THROW_SECONDS + Tune.RPS_FREE
end

-- ============================== One frame of a body ==============================

-- The fingers of the hand that plays rock, paper, scissors, on Moves' beats: a fist that clenches on every blow, thrown open
-- into its shape, and what the winner does with it and the loser's comes to. With no `part` it is held out, or on its way back.
local function stepHand(actor: TActor, part: TPart?, t: number, dt: number)
	local beat = Moves.HAND_OUT
	if part then
		local each = EmotesCore.THROW_SECONDS
		local over = part.Goes * each
		if t >= over + Tune.HAND_OFF then
			removeHand(actor)
			return
		end
		if t >= over then
			local sign = part.Shape[part.Goes]
			beat = Acting.Due(Moves.HAND_AFTER[if part.IsWinner then sign else "Lost"], t - over)
				or Moves.HAND_SIGNS[sign]
		elseif t >= 0 then
			local go = t // each + 1
			local since = t - (go - 1) * each
			local isShown = since >= Moves.OPENS_AT and (go == part.Goes or since < each - 0.1)
			beat = if isShown then Moves.HAND_SIGNS[part.Shape[go]] else Acting.Due(Moves.HAND_COUNT, since) or beat
		end
	else
		beat = Acting.Due(Moves.HAND_OFFER, t) or beat
	end
	local hand = actor.Hand
	if not hand then
		local arm = actor.Model:FindFirstChild("Left Arm")
		if not arm or not arm:IsA("BasePart") then return end
		local worn = fingerHands.Wear(actor.Model, "Left", { Skin = arm.Color })
		fingerHands.Act(worn, Moves.HAND_OUT, true)
		equipmentPieces.HoldPlain(actor.Model, ARMS)
		actor.Hand, actor.Shown, hand = worn, Moves.HAND_OUT, worn
	end
	local worn = hand :: fingerHands.THand
	if beat ~= actor.Shown then
		actor.Shown = beat
		fingerHands.Act(worn, beat)
	end
	fingerHands.Step(worn, dt)
end

-- From where a body really is to where it is drawn, asked at `wanted`.
local function drawnOff(wanted: Vector3, real: Vector3): Vector3
	local off = (wanted - real) * FLAT
	local over = off.Magnitude - Tune.OFF_FREE
	if over <= 0 then return off end
	return off.Unit * (Tune.OFF_FREE + Tune.OFF_MORE * (1 - math.exp(-over / Tune.OFF_MORE)))
end

-- The body of a pair where it is to be, and what it does there. Returns its own seconds.
local function leadPair(actor: TActor, part: TPart, acting: Acting.TActing): number
	local clock = part.Now
	local t = ownTime(part, clock)
	local joints = actor.Joints
	local scale = joints.Scale
	local real = joints.Root.Position
	local meeting = part.Meeting
	-- Drawn on its way, as far as that is not off its player; and a step further in when the other is out of an arm's
	-- reach.
	local off = drawnOff(placeAt(part, clock), real)
	local short = math.clamp((meeting.Gap - Moves.DAP_APART * part.High) / 2, 0, Tune.STEP_IN)
	if part.IsDap then
		off += part.Way * short * Acting.At(Moves.STEP_IN, t)
	end
	local frame = CFrame.new((real + off) / scale) * CFrame.Angles(0, yawAt(part, clock), 0)
	acting.Frame = frame

	local isUnderWay = part.IsRunning and t < -0.07 and clock >= (if part.IsFirst then Tune.REACT else 0)
	Acting.SetMode(acting, if isUnderWay then "Jog" else "Stand", if isUnderWay then 0.12 else 0.1)
	acting.Keep = 0.6 + 0.4 * Acting.Ease((t + 0.7) / 0.15)

	local other = part.Other
	if meeting.IsMiss and t > Moves.MISS_LOOK[1] and t < Moves.MISS_LOOK[2] then
		acting.LookPoint = nil
	else
		acting.LookPoint = if other and other.Parent
			then other.Position / scale
			else (part.Mark + part.Way * 4 + UP * 1.5) / scale
	end
	if part.IsDap then
		if meeting.IsMiss then
			acting.Palm, acting.PalmShare = Moves.PalmMissed(t, frame)
		else
			local high = part.High / scale
			acting.Palm, acting.PalmShare = Moves.Palm(t, frame, meeting.Middle / scale, part.Aside, high)
		end
		acting.Stretch = Acting.SLIDE_OUT + math.min(short, Tune.STRETCH)
	end

	return t
end

local function isFar(actor: TActor, index: number): boolean
	local acting = actor.Acting
	if not acting then return false end
	local _, angle = acting.Turns[index]:ToObjectSpace(actor.Joints.Under[index]):ToAxisAngle()
	return math.abs(Acting.Wrap(angle)) > Tune.ARM_NEAR
end

-- Every share a step toward what is wanted.
local function stepShares(actor: TActor, dt: number)
	local share, want = actor.Share, actor.Want :: any
	-- A dance goes from all of the body at once: an arm is held where its chest has it, and swung round on one that had gone
	-- back before it. First the pose is on its way down, then the body's own comes in under it.
	if actor.Dance and actor.IsLetGo then
		local most = math.min(actor.Left * 1.3, 1)
		for name, now in share :: any do
			share[name] = math.min(now, if name == "Lean" then 0 else most)
		end
		return
	end
	for name, seconds in Tune.IN :: any do
		local goal = want[name]
		if name == "Lean" then goal = if actor.IsLayer and not actor.IsLetGo then 1 else 0 end
		local now = share[name]
		local arm = if name == "ArmR" then 3 elseif name == "ArmL" then 4 else nil
		if arm and actor.IsLetGo and now == 1 and isFar(actor, arm) then continue end
		share[name] = if goal > now
			then math.min(now + dt / seconds, goal)
			else math.max(now - dt / (Tune.OUT :: any)[name], goal)
	end
end

-- `actor`'s parts over what its body does, written on its joints.
local function lay(actor: TActor, acting: Acting.TActing)
	local joints, share = actor.Joints, actor.Share
	local under, turns = joints.Under, acting.Turns
	local whole = Acting.Ease(share.Torso)
	local tool = actor.Model:FindFirstChildOfClass("Tool")

	-- The little a layer adds: the chest turned about the hips, over legs that go on under it, unless the hands hold
	-- something that is aimed off it or the body sits on something; and the head, held level over it.
	local lean = Acting.Ease(share.Lean)
	local chestShare = if tool or BodyPoseController.IsRiding(actor.Model) then 0 else lean
	local added = CFrame.new(0, -1, 0) * CFrame.identity:Lerp(turns[1], chestShare) * CFrame.new(0, 1, 0)
	local back = added:Inverse()
	local torso = under[1] * added
	local head = CFrame.identity:Lerp(back.Rotation, Tune.LEVEL) * under[2] * CFrame.identity:Lerp(acting.Head, lean)

	-- A gun's hold turns the chest off the way the body faces: the arm of a layer goes where the body faces.
	local yaw = CFrame.Angles(0, -Acting.YawOf(under[1].LookVector) * (1 - whole), 0)
	local acted = unitOf(joints):ToObjectSpace(acting.Frame) * turns[1]
	Joints.Write(joints, 1, torso:Lerp(acted, whole))
	Joints.Write(joints, 2, head:Lerp(acting.Head, Acting.Ease(share.Head)))
	Joints.Write(joints, 3, under[3]:Lerp(yaw * turns[3], Acting.Ease(share.ArmR)))
	local armL = under[4]:Lerp(yaw * turns[4], Acting.Ease(share.ArmL))
	-- The hand has no wrist: its twist is the whole arm rolled about its own middle.
	local hand = actor.Hand
	if hand then
		armL *= ROLL_AT * CFrame.Angles(0, fingerHands.RollOf(hand) * Acting.Ease(share.ArmL), 0) * ROLL_BACK
	end
	Joints.Write(joints, 4, armL)
	local legs = Acting.Ease(share.Legs)
	for index = 5, 6 do
		local pivot = Acting.PIVOTS[index]
		local found = CFrame.new(-pivot) * back * CFrame.new(pivot) * under[index]
		Joints.Write(joints, index, found:Lerp(turns[index], legs))
	end

	if tool and share.ArmR > 0 then
		local gun = GunsCore.FromToolName(tool.Name)
		local isGun = gun ~= nil and (bodyPoseTune.HOLDS :: any)[gun.Hold] ~= nil
		local value = acting.Value
		local pitch = value[Acting.CHANNELS.ARM_R] + value[Acting.CHANNELS.TORSO + 3]
		if actor.Dance then
			local up = acting.Turns[3].UpVector
			pitch = math.atan2(up.Z, up.Y)
		end
		Joints.Carry(joints, Acting.Ease(share.ArmR), isGun, if actor.Part or actor.Dance then pitch else nil)
	end
end

-- The channels of what the body does now, seen the way it faces.
local function read(joints: Joints.TJoints): { number }
	local yaw = CFrame.Angles(0, Acting.YawOf(joints.Under[1].LookVector), 0)
	local values, under = Acting.Empty(), joints.Under
	Acting.Read({ under[1], under[2], yaw * under[3], yaw * under[4] }, values)

	return values
end

-- Wholly the emote's, its movement look is taken off it, unseen.
local function hold(actor: TActor)
	if actor.IsLetGo or actor.IsHolding or actor.Share.Torso < 1 or actor.Share.Legs < 1 then return end
	if BodyPoseController.IsHeld(actor.Model) then return end
	actor.IsHolding = true
	BodyPoseController.Hold(actor.Model, true)
end

local function stepActor(actor: TActor, dt: number)
	local joints = actor.Joints
	Joints.Read(joints)
	local acting = actor.Acting
	if not acting then
		-- Two frames of what it does say how fast: it is taken over at that speed.
		local now, before = read(joints), actor.Before
		actor.Before = now
		if not before or dt <= 0 then return end
		local speeds = Acting.Empty()
		for i, value in now do
			speeds[i] = math.clamp(Acting.Wrap(value - before[i]) / dt, -12, 12)
		end
		acting = Acting.New(now, speeds, unitOf(joints))
		actor.Acting = acting
	end
	local body = acting :: Acting.TActing

	local part = actor.Part
	stepShares(actor, dt)
	local step = dt
	if actor.Hand then
		local plays = actor.Part ~= nil or actor.Move == Moves.RpsOffer
		if not plays or (actor.IsLetGo and actor.Share.ArmL < Tune.HAND_LEAVES) then
			removeHand(actor)
		elseif actor.IsLetGo then
			stepHand(actor, nil, 0, dt)
		end
	end
	local dance, rows = actor.Dance, actor.Rows
	if dance and rows then
		-- Let go of, it slows to a stop (cut there, a kick froze in the air; gone on with, the next punch was thrown out of a
		-- body half way home) and comes down out of what it was in, all of it together.
		if actor.IsLetGo then
			actor.Slowed = math.min(actor.Slowed + dt / Tune.DANCE_STOPS, 1)
			actor.Clock += dt * (1 - actor.Slowed)
			actor.Left = math.max(actor.Left - dt / Tune.DANCE_OUT, 0)
			-- Half way round, it comes back the short way.
			actor.LetGoFacing = actor.LetGoFacing or (if rows[7] then Acting.Wrap(rows[7][5]) else 0)
		else
			actor.Slowed, actor.Left, actor.Clock = 0, 1, actor.Now
			actor.LetGoFacing = nil
		end
		Moves.Danced(dance, actor.DanceFrom + actor.Clock, Acting.Ease(actor.Left), rows, body.Turns, actor.LetGoFacing)
		local leaving, into = actor.Leaving, actor.Clock / Tune.BLEND
		if leaving and into < 1 then
			for index, turn in body.Turns do
				body.Turns[index] = leaving[index]:Lerp(turn, Acting.Ease(into))
			end
		end
		body.Head, body.Frame = body.Turns[2], unitOf(joints)
		lay(actor, body)
		hold(actor)
		return
	end
	if actor.IsLetGo then
		local left = Acting.Ease(actor.Share.Torso)
		body.Frame = unitOf(joints) * CFrame.identity:Lerp(actor.Off, left)
		body.PalmShare = math.max(body.PalmShare - dt / Tune.PALM_OUT, 0)
	else
		local t = actor.Now
		if part then
			t = leadPair(actor, part, body)
		else
			body.Frame = unitOf(joints)
			if actor.Want == WHOLE then Acting.SetMode(body, "Stand", 0.15) end
		end
		step = math.max(t - actor.Clock, 0)
		actor.Clock = t
		local spring = Acting.Due(actor.Move.Springs, t)
		if spring then
			body.Frequency, body.Damping = spring[2], spring[3]
		end
		local kick = actor.Move.Kicks[actor.Kicked + 1]
		while kick and kick[1] <= t do
			actor.Kicked += 1
			Acting.Kick(body, kick[2], kick[3])
			kick = actor.Move.Kicks[actor.Kicked + 1]
		end
		Acting.Follow(body, actor.Move.Keys, t)
		if part and not part.IsDap or actor.Move == Moves.RpsOffer then stepHand(actor, part, t, dt) end
	end
	Acting.Step(body, math.min(step, Tune.MAX_DT))
	lay(actor, body)
	if part then hold(actor) end
end

local function isOut(actor: TActor): boolean
	if not actor.IsLetGo then return false end
	for _, share in actor.Share do
		if share > 0 then return false end
	end

	return true
end

local function pose(frameDt: number)
	local now = os.clock()
	local mine = byPlayer[LocalPlayer]
	if mine and not mine.IsLetGo then watchedAt = now end
	Own.Watch(now - watchedAt < Tune.WATCH_ON)
	if next(actors) == nil then return end

	local dt = if TimeCore.IsPaused then 0 else math.min(frameDt, Tune.MAX_DT)
	local camera = Workspace.CurrentCamera.CFrame.Position
	for model, actor in actors do
		if not model:IsDescendantOf(game) or actor.Joints.Humanoid.Health <= 0 or isOut(actor) then
			drop(actor)
			continue
		end
		local offset = actor.Joints.Root.Position - camera
		if offset:Dot(offset) > Tune.RANGE * Tune.RANGE then
			if actor.IsLetGo then drop(actor) end
			continue
		end
		stepActor(actor, dt)
	end
end

-- ============================== The contract ==============================

local SOLO: { [number]: Moves.TMove } = {
	[EEmotesIds.Wave] = Moves.Wave,
	[EEmotesIds.Dap] = Moves.DapOffer,
	[EEmotesIds.RockPaperScissors] = Moves.RpsOffer,
}

-- How far the nearest other body whose beat `dance` goes on (Dances.Together) is into it, 0 with none near `model`.
local function danceAt(dance: decoyPose.TPose, model: Model): number
	local root, name = model.PrimaryPart, Dances.Together(dance.Name)
	if not name then return 0 end
	local best, at = Tune.TOGETHER, 0
	for other, actor in actors do
		local theirs = actor.Dance
		if other == model or not theirs or theirs.Name ~= name or actor.IsLetGo or not root then continue end
		local far = (actor.Joints.Root.Position - root.Position).Magnitude
		if far < best then
			best, at = far, actor.DanceFrom + actor.Now
		end
	end

	return at
end

-- `model` on emote `id` alone (a pair's: the hand held out).
local function beginSolo(model: Model, id: number): TActor?
	local emote = DataCore.Emotes.ById[id]
	local dance = if emote and emote.Dance then Dances.Named(emote.Dance) or decoyPose.Named(emote.Dance) else nil
	if id == EEmotesIds.RockPaperScissors then fingerHands.Warm() end
	local want = if not dance then ONE_ARM elseif BodyPoseController.IsRiding(model) then RIDING else WHOLE
	-- Beside somebody at the same dance it comes in where they are, so a whole squad is on one beat.
	local from = if dance and dance.Move then danceAt(dance, model) else 0
	local actor = begin(model, SOLO[id] or Moves.Wave, want, dance == nil)
	if not actor or not dance then return actor end
	local rows = table.create(#dance.Rows)
	for part, row in dance.Rows do
		rows[part] = table.clone(row)
	end
	actor.Dance, actor.DanceFrom, actor.Rows = dance, from, rows

	return actor
end

-- A solo emote or a hand held out begins, is stepped every frame, and ends (before its time or not).
function Bodies.Start(held: Types.TPlaying)
	local model = held.Player.Character
	byPlayer[held.Player] = if model then beginSolo(model, held.Emote.Id) :: any else nil
end

function Bodies.Step(held: Types.TPlaying, _dt: number)
	local actor = byPlayer[held.Player]
	if actor then actor.Now = held.Clock end
end

function Bodies.End(held: Types.TPlaying)
	local actor = byPlayer[held.Player]
	byPlayer[held.Player] = nil
	if held.Player == LocalPlayer then Own.Release() end
	if actor then letGo(actor) end
end

local function newPart(
	root: BasePart,
	isFirst: boolean,
	isDap: boolean,
	meetsAt: number,
	way: Vector3,
	meeting: TMeeting
): TPart
	return {
		Meeting = meeting,
		Now = 0,
		MeetsAt = meetsAt,
		IsFirst = isFirst,
		IsDap = isDap,
		Goes = 0,
		IsWinner = false,
		Shape = {},
		From = root.Position,
		FromYaw = Acting.YawOf(root.CFrame.LookVector),
		Mark = root.Position,
		Back = root.Position,
		IsRunning = false,
		Way = way,
		Aside = UP:Cross(way),
		High = 1,
		Other = nil,
	}
end

-- The other of a pair may be a stand in (EmotesController's joinCopy): a table that is read, never an Instance.
local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function reach(root: BasePart, to: Vector3, scale: number, bodies: { Instance }): Vector3
	return Own.Reach(root.Position, Vector3.new(to.X, root.Position.Y, to.Z), scale, bodies)
end

-- A hand is answered: both bodies are the pair's from here (Start is not called for it; End is, once for each).
function Bodies.Meet(pair: Types.TPair)
	local rootOne, rootTwo = rootOf(pair.One), rootOf(pair.Two)
	if not rootOne or not rootTwo then return end
	local isDap = pair.Emote.Id == EEmotesIds.Dap
	if not isDap then fingerHands.Warm() end
	local scaleOne, scaleTwo = bodyFit.Of(rootOne), bodyFit.Of(rootTwo)
	local floor = (rootOne.Position.Y - 3 * scaleOne + rootTwo.Position.Y - 3 * scaleTwo) / 2
	local middle = Vector3.new(pair.Middle.X, floor, pair.Middle.Z)
	local high = (scaleOne + scaleTwo) / 2
	local bodies = { rootOne.Parent :: Instance, rootTwo.Parent :: Instance }
	-- Each to its own side of the middle; one that is stopped short of it (a wall, a ledge) is gone up to by the other.
	local apart = if isDap then Moves.DAP_APART else Moves.RPS_APART
	local markOne = reach(rootOne, middle - pair.Way * apart / 2 * scaleOne, scaleOne, bodies)
	local markTwo = reach(rootTwo, middle + pair.Way * apart / 2 * scaleTwo, scaleTwo, bodies)
	local gap = (markTwo - markOne):Dot(pair.Way) - apart * high
	if gap > 0.1 then
		local shortOne = (middle - pair.Way * apart / 2 * scaleOne - markOne):Dot(pair.Way)
		if shortOne > 0.1 then
			markTwo = reach(rootTwo, markTwo - pair.Way * gap, scaleTwo, bodies)
		else
			markOne = reach(rootOne, markOne + pair.Way * gap, scaleOne, bodies)
		end
	end
	local between = (markOne + markTwo) / 2
	local meeting: TMeeting = {
		Middle = Vector3.new(between.X, floor, between.Z),
		Gap = (markTwo - markOne):Dot(pair.Way),
		IsMiss = false,
		IsSettled = not isDap,
	}
	local goes = #pair.Throws // 2
	local winner = if goes > 0 then EmotesCore.WinnerOf(pair.Throws[goes * 2 - 1], pair.Throws[goes * 2]) else 0
	for index, player in { pair.One, pair.Two } do
		local isFirst = index == 1
		local root = if isFirst then rootOne else rootTwo
		local scale = if isFirst then scaleOne else scaleTwo
		local way = if isFirst then pair.Way else -pair.Way
		local part = newPart(root, isFirst, isDap, pair.MeetsAt, way, meeting)
		part.Mark = if isFirst then markOne else markTwo
		part.Back = Own.Reach(part.Mark, part.Mark - way * Moves.APART.Studs, scale, bodies)
		part.IsRunning = (part.Mark - part.From):Dot(way) > Tune.RUN_LEAST
		part.High = high
		part.Other = ((if isFirst then rootTwo else rootOne).Parent :: Instance):FindFirstChild("Head") :: BasePart?
		part.Goes, part.IsWinner = goes, winner == index
		for go = 1, goes do
			part.Shape[go] = Moves.SHAPES[pair.Throws[go * 2 - 2 + index]]
		end
		local move = if isDap then Moves.DapOf(isFirst) else Moves.Rps(goes, part.IsWinner, isFirst)
		local actor = begin(root.Parent :: Model, move, WHOLE, false)
		if not actor then continue end
		actor.Part = part
		actor.Clock = -part.MeetsAt
		byPlayer[player] = actor
		if player == LocalPlayer then Own.Take(actor.Joints.Humanoid, root) end
	end
end

-- Where a dap's hands meet, from where its two really are as they wind up: one held back on the way (somebody stood in it)
-- is met where it is.
local function settle(pair: Types.TPair, dt: number)
	local one, two = byPlayer[pair.One], byPlayer[pair.Two]
	local first, second = if one then one.Part else nil, if two then two.Part else nil
	if not one or not two or not first or not second then return end
	local meeting = first.Meeting
	local t = pair.Clock - pair.MeetsAt
	if meeting.IsSettled or t < -Tune.WATCH_FROM then return end

	local places = table.create(2)
	for index, actor in { one, two } do
		local part = actor.Part :: TPart
		-- Where it will have got to by then, going as it goes, and is drawn: a body that comes a trip late is on its mark.
		local root = actor.Joints.Root
		local left = math.max(-t, 0)
		local gone = root.AssemblyLinearVelocity * FLAT * left
		local short = (part.Mark - root.Position) * FLAT
		local arrives = root.Position + (if gone.Magnitude > short.Magnitude then short else gone)
		places[index] = arrives + drawnOff(part.Mark, arrives)
	end
	local share = 1 - math.exp(-Tune.WATCH_RATE * dt)
	local between = (places[1] + places[2]) / 2
	meeting.Middle = meeting.Middle:Lerp(Vector3.new(between.X, meeting.Middle.Y, between.Z), share)
	meeting.Gap += ((places[2] - places[1]):Dot(pair.Way) - meeting.Gap) * share
	if t < -Tune.SETTLES then return end

	meeting.IsSettled = true
	meeting.IsMiss = meeting.Gap > Tune.MEET_MOST * first.High
	if not meeting.IsMiss then return end
	-- The keys of both moves are the same up to here.
	one.Move, two.Move = Moves.MissOf(true), Moves.MissOf(false)
	one.Kicked, two.Kicked = 0, 0
end

function Bodies.StepPair(pair: Types.TPair, dt: number)
	settle(pair, dt)
	for _, player in { pair.One, pair.Two } do
		local actor = byPlayer[player]
		local part = if actor then actor.Part else nil
		if not actor or not part then continue end
		part.Now = pair.Clock
		local free = freeAt(part)
		if player == LocalPlayer then
			if pair.Clock >= free then
				Own.Release()
			else
				local at = placeAt(part, pair.Clock)
				local velocity = if dt > 0 then (placeAt(part, pair.Clock + dt) - at) / dt else Vector3.zero
				Own.Lead(at + velocity * dt, velocity, part.Way)
			end
		end
		-- Theirs again, and off somewhere: the rest of the show is not for them.
		local speed = (actor.Joints.Root.AssemblyLinearVelocity * FLAT).Magnitude
		local isOff = pair.Clock > free + 0.15 and speed > Tune.WALKS
		local isLost = ((placeAt(part, pair.Clock) - actor.Joints.Root.Position) * FLAT).Magnitude > Tune.LOST
		if not isOff and not isLost then continue end
		if player == LocalPlayer then Own.Release() end
		letGo(actor)
	end
end

-- Where `player`'s left palm is this frame, worked out without waiting for the engine: what a dap's hands leave in the air
-- starts here. Nil for a body that plays nothing.
function Bodies.PalmOf(player: Player): Vector3?
	local actor = byPlayer[player]
	if not actor or not actor.Acting then return nil end
	return Joints.PartNow(actor.Joints, 4) * Vector3.new(0, -actor.Joints.Scale, 0)
end

-- The floor under `player`'s feet, as their body stands this frame. Nil for a body that plays nothing.
function Bodies.FeetOf(player: Player): Vector3?
	local actor = byPlayer[player]
	if not actor or not actor.Acting then return nil end
	return actor.Joints.Root.Position - UP * 3 * actor.Joints.Scale
end

-- Where a dap's palms meet: the middle of the slap's flash.
function Bodies.MeetOf(pair: Types.TPair): Vector3
	local actor = byPlayer[pair.One] or byPlayer[pair.Two]
	local part = if actor then actor.Part else nil
	if not part then return pair.Middle + UP * (Moves.PALM_AT_SLAP - 3) end
	return part.Meeting.Middle + UP * Moves.PALM_AT_SLAP * part.High
end

-- The dance `player` does, as what it throws needs it, worked out this frame. Nil for one that does none.
function Bodies.DanceOf(player: Player): emoteLayers.TDancer?
	local actor = byPlayer[player]
	local dance = if actor then actor.Dance else nil
	if not actor or not dance or actor.IsLetGo or not actor.Acting then return nil end
	local joints = actor.Joints
	local scale = joints.Scale
	local round = Moves.ROUNDS[dance.Name]
	local tip = Vector3.new(0, -scale, 0)
	return {
		Name = dance.Name,
		At = (actor.DanceFrom + actor.Now) % round,
		Round = round,
		Scale = scale,
		Feet = joints.Root.Position - UP * 3 * scale,
		Torso = Joints.PartNow(joints, 1),
		Head = Joints.PartNow(joints, 2),
		Look = (joints.Root.CFrame.LookVector * FLAT).Unit,
		Palms = { Joints.PartNow(joints, 3) * tip, Joints.PartNow(joints, 4) * tip },
		Soles = { Joints.PartNow(joints, 5) * tip, Joints.PartNow(joints, 6) * tip },
	}
end

-- Whether the two are kept too far apart for their hands to touch: known from the end of the wind up, 0.2 s before they
-- would have met.
function Bodies.IsMiss(pair: Types.TPair): boolean
	local actor = byPlayer[pair.One] or byPlayer[pair.Two]
	local part = if actor then actor.Part else nil
	return part ~= nil and part.Meeting.IsMiss
end

-- How long `emote` is played on a stage: one that goes round and round, once, to the hit that ends the round.
function Bodies.OnceSeconds(emote: TData.TEmote): number
	local round = if emote.Dance then Moves.ROUNDS[emote.Dance] + Tune.ROUND_ENDS else math.huge
	return math.min(emote.Seconds, round, Tune.ONCE_MOST)
end

-- A pair with nobody opposite (a stage's copy of an avatar): One's half of it alone, where that body stands.
function Bodies.MeetAlone(pair: Types.TPair)
	local root = rootOf(pair.One)
	if not root then return end
	local isDap = pair.Emote.Id == EEmotesIds.Dap
	if not isDap then fingerHands.Warm() end
	local scale = bodyFit.Of(root)
	local meeting: TMeeting = {
		Middle = root.Position + pair.Way * Moves.DAP_APART / 2 * scale - UP * 3 * scale,
		Gap = 0,
		IsMiss = false,
		IsSettled = true,
	}
	local part = newPart(root, true, isDap, pair.MeetsAt, pair.Way, meeting)
	part.High, part.Goes, part.IsWinner = scale, #pair.Throws // 2, true
	for go = 1, part.Goes do
		part.Shape[go] = Moves.SHAPES[pair.Throws[go * 2 - 1]]
	end
	local move = if isDap then Moves.DapOf(true) else Moves.Rps(part.Goes, true, true)
	local actor = begin(root.Parent :: Model, move, WHOLE, false)
	if not actor then return end
	actor.Part, actor.Clock = part, -part.MeetsAt
	byPlayer[pair.One] = actor
end

-- ============================== Wiring ==============================

BodyPoseController.ActedOf = function(model: Model): number?
	local actor = actors[model]
	return if actor then Acting.Ease(actor.Share.Torso) else nil
end

RunService.PreSimulation:Connect(frameLabel("EmoteBodies", pose))

return Bodies
