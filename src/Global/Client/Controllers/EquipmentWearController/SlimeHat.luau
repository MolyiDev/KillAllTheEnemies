-- The Slime Hat (make_slime_hat.py's groups: the Foot, whose drips lie still on the head; the Body with its face, scaled
-- and leaned about the head's top; the Peak, the curl, a beat behind it): a small live creature riding its wearer. It is
-- jelly on one soft spring: pressed by a landing, drawn up by a jump, leaned by a start, a stop and a turn, bobbing with
-- the steps. Its face keeps to where the head was looking and comes round a beat late, glances about when nothing
-- happens, blinks, shuts its eyes at a blow, and swallows with a round mouth on a run of kills or when told to
-- (Utils/slimeHat). Its faces are maps (the Body accessory's Moods), put on in place of its own for a moment; painted by
-- the STYLE PASS, the painted ones (EquipmentWearController paints Rig.Holders beside the hat).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local lookPaint = require(script.Parent.Parent.Parent.Utils.lookPaint)
local slimeHat = require(script.Parent.Parent.Parent.Utils.slimeHat)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)
local Living = require(script.Parent.Living)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local Tune = table.freeze({
	-- The jelly's height: its spring (radians a second, damping: it wobbles three times and is still) and the least and
	-- most it is drawn at (make_slime_hat.py POSES: past them its hem shows its foot's edge). As it goes down it goes out:
	-- WIDEN of what it lost.
	TALL_SPRING = 17,
	TALL_DAMPING = 0.24,
	TALL_LOW = 0.78,
	TALL_HIGH = 1.18,
	WIDEN = 0.42,
	WIDE_MOST = 1.09,
	-- Its lean (degrees, + forward and + to the right): thrown this fast (degrees a second) by each stud a second the body's
	-- speed changes, and at a run held back by the wind.
	LEAN_SPRING = 12,
	LEAN_DAMPING = 0.34,
	THROW = 7,
	WIND = -3.5,
	LEAN_MOST = 6,
	-- The curl on top: softer, thrown by the lean's own speed.
	CURL_SPRING = 9,
	CURL_DAMPING = 0.22,
	CURL = 2,
	CURL_MOST = 15,
	-- The face's way (degrees): it stays where the head was, and comes round on this. Up and down less.
	LOOK_SPRING = 7.5,
	LOOK_DAMPING = 0.75,
	LOOK_MOST = 16,
	NOD_SHARE = 0.4,
	-- The body's speed is eased this fast before its push is read.
	SMOOTH = 14,
	-- Breathing: one in BREATH_SECONDS, this much of its height.
	BREATH_SECONDS = 2.6,
	BREATH = 0.018,
	-- Running (all of it at RUN_SPEED): it sits a little lower and hops with each step.
	RUN_SPEED = 16,
	RUN_EASE = 6,
	STEP_HZ = 3.4,
	STEP = 0.045,
	SAT = 0.03,
	-- A body rising draws it up, one falling lifts it too (shares of its height a stud a second).
	RISE = 0.0026,
	FALL = 0.0018,
	-- A landing faster than this presses it: this much height a second a stud a second of the fall.
	LAND_SPEED = 12,
	LAND = 0.12,
	LAND_MOST = 6.5,
	-- Heard only past this: a real fall (a pad's bounce comes down at 62), never a jump on the spot (50).
	LAND_HEARD = 56,
	-- Told to (slimeHat.Mood), or pressed by a blow: height a second.
	SQUISH = 4.2,
	FLINCH = 2.6,
	HOP = 3.4,
	HOPS = { 0, 0.3 },
	-- A gulp: a stretch up as its mouth goes round, then the swallow pressing it down and out.
	GULP_SECONDS = 0.42,
	GULP_UP = 1.7,
	GULP_AT = 0.2,
	GULP_DOWN = 3.2,
	GULP_WIDE = 0.05,
	-- This many kills within STREAK_SECONDS of one another and it swallows; not again for GULP_EVERY.
	STREAK = 4,
	STREAK_SECONDS = 1.6,
	GULP_EVERY = 3.5,
	-- Its eyes: shut this long, every so often (seconds, from and to), sometimes twice.
	BLINK_SECONDS = 0.11,
	BLINK_EVERY = { 2.2, 5.2 },
	BLINK_AGAIN = 0.22,
	BLINK_TWICE = 0.2,
	SHUT_SECONDS = 0.24,
	-- Standing a while it looks aside (degrees), for so long, every so often.
	GLANCE = 13,
	GLANCE_SECONDS = { 0.7, 1.4 },
	GLANCE_EVERY = { 3, 7 },
	-- The curl is drawn this much bigger than the crown it grows from and sits this far down in it (studs), and ROOT (its
	-- root's half width) further as it tips: lifted off its edge on one side it showed a dark line there.
	LAP = 1.04,
	SUNK = 0.03,
	ROOT = 0.27,
	-- Its size is drawn in steps of this, its turns written once they are WRITE degrees off.
	STEP_SIZE = 0.005,
	WRITE = 0.05,
	MAX_DT = 0.1,
})

-- What it is heard with (Sounds.Cosmetics.SlimeHat), quiet, and only what nothing else voices: a gulp or a press an
-- ability asks for has the ability's own sound.
local SOUND_GROUP = "Cosmetics.SlimeHat"

local BLINK = "Blink"
local GULP = "Gulp"
-- A spare of its own face among the moods.
local OPEN = "Open"

export type TRig = {
	Body: equipmentPieces.TPiece,
	Peak: equipmentPieces.TPiece,
	-- Where each turns, in the spot's space.
	BodyAt: Vector3,
	PeakAt: Vector3,
	-- Its other faces' maps by name, and a part standing in for each painted (Holders), kept beside them.
	Moods: Folder?,
	Holders: { [string]: BasePart },
	-- The face on it now, its appearance, and what that was put on over; and until when.
	Mood: string?,
	MoodWorn: SurfaceAppearance?,
	MoodHome: Instance?,
	MoodUntil: number,
	AskSeen: slimeHat.TAsk?,
	-- Presses still to come: when, and how hard (height a second, + up).
	Kicks: { { At: number, By: number } },
	Tall: number,
	TallSpeed: number,
	Lean: Vector2,
	LeanSpeed: Vector2,
	Curl: Vector2,
	CurlSpeed: Vector2,
	-- How far the face is off the head's way: yaw, then nod (degrees).
	Look: Vector2,
	LookSpeed: Vector2,
	Heading: number?,
	Nod: number,
	Velocity: Vector3?,
	FallSpeed: number,
	Run: number,
	StepPhase: number,
	Breath: number,
	GulpAt: number,
	GulpedAt: number,
	Kills: number,
	KilledAt: number,
	BlinkAt: number,
	GlanceAt: number,
	GlanceUntil: number,
	Glance: number,
	Head: BasePart?,
	Waited: number,
	-- What is written: height, width, the curl's height, and the turns.
	Sizes: Vector3,
	Written: { number },
}

local SlimeHat = {}

local NO_LEAN = Vector2.zero

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

-- The appearance called `name` in `home` (the moods hold the painted ones' parts by the same names).
local function faceIn(home: Instance, name: string): SurfaceAppearance?
	for _, child in home:GetChildren() do
		if child:IsA("SurfaceAppearance") and child.Name == name then return child end
	end
	return nil
end

-- The hat among `parts` (one look's), or nil when they are not it.
function SlimeHat.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		byName[piece.Accessory.Name] = piece
	end
	local body, peak = byName.Body, byName.Peak
	local moods = if body then body.Accessory:FindFirstChild("Moods") else nil
	local bodyPivot = if body then body.Pivot else nil
	local peakPivot = if peak then peak.Pivot else nil
	if not moods or not bodyPivot or not peakPivot then return nil end
	local spot = body.BodyAttachment
	local head = if spot then spot.Parent else nil

	local holders = {}
	for _, mood in moods:GetChildren() do
		-- One the body was rigged with before is used again (a body grown is rigged anew).
		if mood:IsA("BasePart") then holders[mood.Name] = mood end
	end
	-- A copy of a body taken as it blinked: the shut eyes are all it has on.
	local worn = body.Handle:FindFirstChildOfClass("SurfaceAppearance")
	local open = faceIn(moods, OPEN)
	if worn and open and (worn.Name == BLINK or worn.Name == GULP) and not lookPaint.Behind[body.Handle] then
		worn.Parent = moods
		open:Clone().Parent = body.Handle
	end
	return {
		Body = body,
		Peak = peak,
		BodyAt = (body.Attachment.CFrame:Inverse() * bodyPivot.CFrame).Position,
		PeakAt = (peak.Attachment.CFrame:Inverse() * peakPivot.CFrame).Position,
		Moods = moods :: Folder,
		Holders = holders,
		Mood = nil,
		MoodWorn = nil,
		MoodHome = nil,
		MoodUntil = 0,
		AskSeen = nil,
		Kicks = {},
		Tall = 1,
		TallSpeed = 0,
		Lean = NO_LEAN,
		LeanSpeed = NO_LEAN,
		Curl = NO_LEAN,
		CurlSpeed = NO_LEAN,
		Look = NO_LEAN,
		LookSpeed = NO_LEAN,
		Heading = nil,
		Nod = 0,
		Velocity = nil,
		FallSpeed = 0,
		Run = 0,
		StepPhase = 0,
		Breath = math.random() * 2 * math.pi,
		GulpAt = -math.huge,
		GulpedAt = -math.huge,
		Kills = 0,
		KilledAt = -math.huge,
		BlinkAt = os.clock() + between(Tune.BLINK_EVERY),
		GlanceAt = os.clock() + between(Tune.GLANCE_EVERY),
		GlanceUntil = 0,
		Glance = 0,
		Head = if head and head:IsA("BasePart") then head else nil,
		Waited = 0,
		Sizes = Vector3.one,
		Written = { math.huge, math.huge, math.huge, math.huge, math.huge },
	}
end

-- Its own face back on. A painting that came in meanwhile (lookPaint) stays: what was under this one is let go of.
local function bare(rig: TRig)
	local worn, home = rig.MoodWorn, rig.MoodHome
	if not rig.Mood then return end
	rig.Mood, rig.MoodWorn, rig.MoodHome = nil, nil, nil
	local handle = rig.Body.Handle
	local behind = lookPaint.Behind[handle]
	lookPaint.Behind[handle] = nil
	if worn and home then
		local isPainted = home ~= rig.Moods
		if isPainted then worn.Name = lookPaint.PAINTED end
		-- Painted anew, or put back in its own colours, while it was on: this one is of the last paint.
		if isPainted and home:FindFirstChildOfClass("SurfaceAppearance") then
			worn:Destroy()
		else
			worn.Parent = home
		end
	end
	if behind and not handle:FindFirstChildOfClass("SurfaceAppearance") then behind.Parent = handle end
end

-- Face `name` on it until `untilAt`. None while the hat is painted and that face is not (yet).
local function wear(rig: TRig, name: string, untilAt: number)
	rig.MoodUntil = untilAt
	if rig.Mood == name then return end
	bare(rig)
	local handle = rig.Body.Handle
	local own = handle:FindFirstChildOfClass("SurfaceAppearance")
	local home: Instance? = rig.Moods
	if not own or not home then return end
	if own.Name == lookPaint.PAINTED then home = rig.Holders[name] end
	if not home then return end
	-- Among the moods by its name; on its holder, whatever that is painted with.
	local face = faceIn(home, if home == rig.Moods then name else lookPaint.PAINTED)
	if not face then return end
	rig.Mood, rig.MoodWorn, rig.MoodHome = name, face, home
	lookPaint.Behind[handle] = own
	own.Parent = nil
	-- Under a painting's own name lookPaint would take it off with the hat's.
	face.Name = name
	face.Parent = handle
end

-- The parts its painted faces are kept on, made as the first paint is asked for: {face's name: part}, for lookPaint.
function SlimeHat.HoldersOf(rig: TRig): { [string]: BasePart }
	local moods = rig.Moods
	if not moods or next(rig.Holders) then return rig.Holders end
	-- One on the hat as they are made goes home first.
	bare(rig)
	for _, face in moods:GetChildren() do
		if not face:IsA("SurfaceAppearance") or face.Name == OPEN then continue end
		local holder = Instance.new("Part")
		holder.Name = face.Name
		holder.Size = Vector3.one * 0.05
		holder.Transparency = 1
		holder.Anchored = true
		holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
		-- Far under any floor: only what it wears is ever seen, and on the hat.
		holder.CFrame = CFrame.new(0, -400, 0)
		face:Clone().Parent = holder
		rig.Holders[face.Name] = holder
	end
	for _, holder in rig.Holders do
		holder.Parent = moods
	end
	return rig.Holders
end

function SlimeHat.Drop(rig: TRig)
	bare(rig)
end

local function kick(rig: TRig, at: number, by: number)
	table.insert(rig.Kicks, { At = at, By = by })
end

local function say(rig: TRig, name: string)
	if rig.Head then SoundsCore.PlayNamedOnPart(SOUND_GROUP, name, rig.Head) end
end

local function gulp(rig: TRig, now: number)
	rig.GulpAt, rig.GulpedAt = now, now
	kick(rig, now, Tune.GULP_UP)
	kick(rig, now + Tune.GULP_AT, -Tune.GULP_DOWN)
	wear(rig, GULP, now + Tune.GULP_SECONDS)
end

-- Its wearer killed something: a run of them and it swallows.
function SlimeHat.Lash(rig: TRig, now: number)
	rig.Kills = if now - rig.KilledAt < Tune.STREAK_SECONDS then rig.Kills + 1 else 1
	rig.KilledAt = now
	if rig.Kills < Tune.STREAK or now - rig.GulpedAt < Tune.GULP_EVERY then return end
	rig.Kills = 0
	gulp(rig, now)
	say(rig, "Gulp")
end

-- Its wearer took a blow worth `share` of their health: pressed, eyes shut.
function SlimeHat.Flinch(rig: TRig, now: number, share: number)
	kick(rig, now, -Tune.FLINCH * (0.6 + math.min(share * 2, 0.4)))
	wear(rig, BLINK, now + Tune.SHUT_SECONDS)
end

function SlimeHat.Mood(rig: TRig, mood: slimeHat.TMood, now: number)
	if mood == GULP then
		gulp(rig, now)
	elseif mood == "Hop" then
		for _, after in Tune.HOPS do
			kick(rig, now + after, Tune.HOP)
		end
		wear(rig, BLINK, now + Tune.HOPS[#Tune.HOPS] + Tune.SHUT_SECONDS)
	elseif mood == "Squish" then
		kick(rig, now, -Tune.SQUISH)
		wear(rig, BLINK, now + Tune.SHUT_SECONDS)
	else
		wear(rig, BLINK, now + Tune.BLINK_SECONDS)
	end
end

local function wrap(degrees: number): number
	return (degrees + 180) % 360 - 180
end

-- Its eyes and its glances, by the clock.
local function live(rig: TRig, now: number)
	if rig.Mood and now >= rig.MoodUntil then bare(rig) end
	if now >= rig.BlinkAt then
		if not rig.Mood then wear(rig, BLINK, now + Tune.BLINK_SECONDS) end
		rig.BlinkAt = now + (if math.random() < Tune.BLINK_TWICE then Tune.BLINK_AGAIN else between(Tune.BLINK_EVERY))
	end
	if rig.Run > 0.2 then
		rig.Glance = 0
		rig.GlanceAt = math.max(rig.GlanceAt, now + 1)
	elseif now >= rig.GlanceAt then
		rig.Glance = (if math.random() < 0.5 then -1 else 1) * Tune.GLANCE * (0.6 + 0.4 * math.random())
		rig.GlanceUntil = now + between(Tune.GLANCE_SECONDS)
		rig.GlanceAt = rig.GlanceUntil + between(Tune.GLANCE_EVERY)
	elseif now >= rig.GlanceUntil then
		rig.Glance = 0
	end
end

local function held(value: Vector2, most: number): Vector2
	return Vector2.new(most * math.tanh(value.X / most), most * math.tanh(value.Y / most))
end

-- Writes the Body and the Peak: `tall` and `wide` the Body's size, its lean, the face's way and the curl's own turn.
local function write(rig: TRig, tall: number, wide: number, lean: Vector2, look: Vector2, curl: Vector2)
	local step = Tune.STEP_SIZE
	local sizes = Vector3.new(
		math.round(wide / step) * step,
		math.round(tall / step) * step,
		math.round((1 + (tall - 1) * 0.55) / step) * step
	)
	local isResized = sizes ~= rig.Sizes
	local turns = { lean.X + look.Y, lean.Y, look.X, curl.X, curl.Y }
	local isMoved = isResized
	for index, turn in turns do
		if math.abs(turn - rig.Written[index]) >= Tune.WRITE then isMoved = true end
	end
	if not isMoved then return end
	rig.Sizes, rig.Written = sizes, turns

	-- make_slime_hat.py `posed`: + forward is a turn down about X, + right down about Z.
	local turn = CFrame.Angles(0, math.rad(turns[3]), 0) * CFrame.Angles(-math.rad(turns[1]), 0, -math.rad(turns[2]))
	local bodySize = Vector3.new(sizes.X, sizes.Y, sizes.X)
	local bodyAt = CFrame.new(rig.BodyAt)
	local body, peak = rig.Body, rig.Peak
	local moved = bodyAt * turn * bodyAt:Inverse()
	local root = bodyAt * turn * CFrame.new((rig.PeakAt - rig.BodyAt) * bodySize)
	local tip = math.rad(math.sqrt(turns[4] * turns[4] + turns[5] * turns[5]))
	local sunk = -body.Scale * (Tune.SUNK + Tune.ROOT * math.sin(tip))
	local tipped = root
		* CFrame.Angles(-math.rad(turns[4]), 0, -math.rad(turns[5]))
		* CFrame.new(-rig.PeakAt + Vector3.yAxis * sunk)
	local peakSize = Vector3.new(sizes.X, sizes.Z, sizes.X) * Tune.LAP
	local bodyAbout, peakAbout = (body.Pivot :: Attachment).Position, (peak.Pivot :: Attachment).Position
	if isResized then
		equipmentPieces.MoveScaled(body, moved, bodyAbout, bodySize)
		equipmentPieces.MoveScaled(peak, tipped, peakAbout, peakSize)
	else
		equipmentPieces.MoveAt(body, moved, bodyAbout, bodySize)
		equipmentPieces.MoveAt(peak, tipped, peakAbout, peakSize)
	end
end

-- One frame on a body whose root is `root`.
function SlimeHat.Step(rig: TRig, dt: number, now: number, root: BasePart)
	dt, rig.Waited = Living.Due(rig.Waited, dt, root.Position)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local ask = slimeHat.MoodOf(root.Parent :: Model)
	if ask and ask ~= rig.AskSeen then
		rig.AskSeen = ask
		-- One asked before this hat was on is over.
		if now - ask.At < 0.5 then SlimeHat.Mood(rig, ask.Mood, now) end
	end
	live(rig, now)

	local measured = root.AssemblyLinearVelocity
	local was = rig.Velocity or measured
	local velocity = was + (measured - was) * (1 - math.exp(-Tune.SMOOTH * dt))
	rig.Velocity = velocity
	local push = root.CFrame:VectorToObjectSpace((velocity - was) / dt)
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local isAirborne = math.abs(measured.Y) > Tune.LAND_SPEED
	local run = if isAirborne then 0 else math.min(speed / Tune.RUN_SPEED, 1)
	rig.Run += (run - rig.Run) * (1 - math.exp(-Tune.RUN_EASE * dt))
	rig.StepPhase += 2 * math.pi * Tune.STEP_HZ * math.min(speed / Tune.RUN_SPEED, 1.5) * dt
	rig.Breath += 2 * math.pi / Tune.BREATH_SECONDS * dt

	-- Its height.
	if rig.FallSpeed > Tune.LAND_SPEED and measured.Y > -1 then
		kick(rig, now, -math.min(rig.FallSpeed * Tune.LAND, Tune.LAND_MOST))
		wear(rig, BLINK, now + Tune.BLINK_SECONDS)
		if rig.FallSpeed > Tune.LAND_HEARD then say(rig, "Squish") end
	end
	rig.FallSpeed = math.max(-measured.Y, 0)
	for index = #rig.Kicks, 1, -1 do
		local each = rig.Kicks[index]
		if now < each.At then continue end
		rig.TallSpeed += each.By
		table.remove(rig.Kicks, index)
	end
	local want = 1
		+ Tune.BREATH * math.sin(rig.Breath) * (1 - rig.Run)
		+ rig.Run * (Tune.STEP * math.sin(rig.StepPhase) - Tune.SAT)
		+ math.max(velocity.Y, 0) * Tune.RISE
		+ math.max(-velocity.Y, 0) * Tune.FALL
	rig.Tall, rig.TallSpeed = springStep(rig.Tall, rig.TallSpeed, want, Tune.TALL_SPRING, Tune.TALL_DAMPING, dt)
	local off = rig.Tall - 1
	local room = if off > 0 then Tune.TALL_HIGH - 1 else 1 - Tune.TALL_LOW
	local tall = 1 + room * math.tanh(off / room)
	local swallow = math.sin(math.pi * math.clamp((now - rig.GulpAt) / Tune.GULP_SECONDS, 0, 1))
	local wide = math.min(1 + (1 - tall) * Tune.WIDEN + Tune.GULP_WIDE * swallow, Tune.WIDE_MOST)

	-- Its lean, against the push: X forward, Y to the right.
	rig.LeanSpeed += Vector2.new(push.Z, -push.X) * dt * Tune.THROW
	local wind = Vector2.new(Tune.WIND * rig.Run, 0)
	rig.Lean, rig.LeanSpeed = springStep(rig.Lean, rig.LeanSpeed, wind, Tune.LEAN_SPRING, Tune.LEAN_DAMPING, dt)
	local lean = held(rig.Lean, Tune.LEAN_MOST)
	rig.Curl, rig.CurlSpeed =
		springStep(rig.Curl, rig.CurlSpeed, rig.Lean * Tune.CURL, Tune.CURL_SPRING, Tune.CURL_DAMPING, dt)

	-- Its face: left behind by the head's turn, then after it.
	local head = rig.Head
	if head then
		local way = head.CFrame.LookVector
		local heading = math.deg(math.atan2(-way.X, -way.Z))
		local nod = math.deg(math.asin(math.clamp(way.Y, -1, 1)))
		if rig.Heading then
			local turned = wrap(heading - rig.Heading)
			rig.Look -= Vector2.new(turned, (nod - rig.Nod) * -Tune.NOD_SHARE)
			-- And thrown aside by it: a quick look round swings the curl.
			rig.CurlSpeed += Vector2.new(0, turned * 0.8)
		end
		rig.Heading, rig.Nod = heading, nod
	end
	local most = Tune.LOOK_MOST
	rig.Look = Vector2.new(math.clamp(rig.Look.X, -most * 2, most * 2), math.clamp(rig.Look.Y, -most, most))
	rig.Look, rig.LookSpeed =
		springStep(rig.Look, rig.LookSpeed, Vector2.new(rig.Glance, 0), Tune.LOOK_SPRING, Tune.LOOK_DAMPING, dt)
	local look =
		Vector2.new(most * math.tanh(rig.Look.X / most), Tune.LEAN_MOST * math.tanh(rig.Look.Y / Tune.LEAN_MOST))

	write(rig, tall, wide, lean, look, held(rig.Curl, Tune.CURL_MOST))
end

-- What it is shown at: its height and width, its lean (forward, right), the face's way, the curl's turn (degrees), and its
-- face's name; for a film to read.
function SlimeHat.Shown(rig: TRig): (Vector3, { number }, string)
	return rig.Sizes, rig.Written, rig.Mood or ""
end

return SlimeHat
