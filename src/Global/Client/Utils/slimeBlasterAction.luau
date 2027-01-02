-- The Slime Blaster's own pieces (Assets/models/GunSources/SlimeBlaster/HANDOFF.md): the slime sitting in the gun's cup,
-- alive in the hands and working hard at each shot. It breathes in, spits a blob with its whole face, goes slack with its
-- eyes shut, and comes home over a wobble; its curl settles last. Between shots it breathes and blinks; left alone it turns
-- round in its cup to look at its holder, and it is delighted by a big chain (Delight). The three little ones in it are the
-- next shots: one is drawn to the mouth and goes, and a new one grows in its place.
-- A picture only, written on this client for every blaster it sees held (BodyPoseController's Hold, every frame) or fire
-- (SlimeBlasterController); first person's copy places its own pieces from Shift and Stretch.
-- The slime is one body: every piece of it takes the same stretch and turn about its seat, and what a piece does more is
-- laid on inside that. Welds, Size and Transparency are written only when they change.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local springStep = require(script.Parent.springStep)
local SlimeBlasterCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBlasterCore)

local slimeBlasterAction = {}

local TAU = 2 * math.pi
local RELEASE = SlimeBlasterCore.Tune.RELEASE

-- A pose of the whole slime: its stretch along the gun, up and across, its nod up (degrees), its mouth (how wide, how far
-- out of the face in studs), its curl's tip up (degrees), its trigger's pull (degrees).
type TPose = {
	Along: number,
	Up: number,
	Across: number,
	Nod: number,
	Wide: number,
	Out: number,
	Curl: number,
	Pull: number,
}
local FIELDS = table.freeze({ "Along", "Up", "Across", "Nod", "Wide", "Out", "Curl", "Pull" })
local function pose(
	along: number,
	up: number,
	across: number,
	nod: number,
	wide: number,
	out: number,
	curl: number,
	pull: number
): TPose
	return table.freeze({
		Along = along,
		Up = up,
		Across = across,
		Nod = nod,
		Wide = wide,
		Out = out,
		Curl = curl,
		Pull = pull,
	})
end

local REST = pose(1, 1, 1, 0, 1, 0, 0, 0)
local SWELL = pose(1.1, 1.14, 1.16, 5, 0.78, 0.02, 7, 9)
local SPIT = pose(1.17, 0.88, 0.91, -4, 1.34, 0.17, -11, 17)
local SLACK = pose(0.96, 0.84, 1.08, 0, 0.9, 0, 9, 6)
-- A shot, seconds from the press.
local KEYS = table.freeze({
	table.freeze({ At = RELEASE, Pose = SWELL }),
	table.freeze({ At = RELEASE + 0.034, Pose = SPIT }),
	table.freeze({ At = RELEASE + 0.115, Pose = SLACK }),
	table.freeze({ At = RELEASE + 0.165, Pose = pose(0.97, 0.86, 1.07, 0, 0.92, 0, 6, 0) }),
	table.freeze({ At = RELEASE + 0.27, Pose = pose(1, 1.06, 0.965, 2, 1.04, 0, -4, 0) }),
	table.freeze({ At = RELEASE + 0.36, Pose = pose(1, 0.985, 1.01, 0, 1, 0, 0, 0) }),
	table.freeze({ At = RELEASE + 0.44, Pose = REST }),
})
local SHOT_SECONDS = KEYS[#KEYS].At

local Tune = table.freeze({
	-- Its eyes are shut from the spit's end until it is getting up again.
	SHUT_FROM = RELEASE + 0.075,
	SHUT_TO = RELEASE + 0.21,
	-- Its curl is thrown about by the rest of it, on a spring of its own: it settles last.
	CURL_OMEGA = 24,
	CURL_DAMP = 0.3,
	-- The next little one is drawn behind the mouth, growing, and is gone as it is spat; a new one grows at its place.
	SWALLOW_GROWS = 1.25,
	REGROWS = 0.13,
	REGROWN = 0.42,
	REGROW_OVER = 1.22,
	-- The others sink as it goes slack, and float at rest: this far, once in so many seconds.
	SINK = 0.075,
	FLOAT = 0.022,
	FLOAT_SECONDS = 2.3,
	-- At rest it breathes this deep; it blinks for BLINK every so often.
	BREATH = 0.02,
	BREATH_SECONDS = 2,
	BLINK = 0.1,
	BLINK_EVERY = NumberRange.new(1.7, 4.2),
	-- With no shot for PEEK_AFTER it turns round to look at whoever holds it: over TURN, for LOOKS, and back; next in
	-- PEEK_EVERY. It hops a little as it goes round and shuts its eyes at them once.
	PEEK_AFTER = 3.5,
	PEEK_EVERY = NumberRange.new(8, 13),
	PEEK_DEG = 165,
	TURN = 0.34,
	LOOKS = 1.35,
	PEEK_BLINK = 0.75,
	PEEK_BLINK_SECONDS = 0.32,
	TURN_LIFT = 0.09,
	-- Startled out of it by a shot: round again in this.
	STARTLE = 0.05,
	-- A big chain went off: this many hops on the spot, eyes shut in delight.
	JOY_HOPS = 3,
	JOY_HOP_SECONDS = 0.2,
	JOY_UP = 0.13,
	-- It is jelly in a moving hand: it leans away from how the hand speeds up, this far a stud a second gained, at most.
	SWAY = 0.55,
	SWAY_MOST = 9,
	SWAY_OMEGA = 19,
	SWAY_DAMP = 0.28,
	-- Past this from the camera (times the graphics scale) one at rest is still.
	IDLE_STUDS = 60,
	-- Not held for this long, it is let go of at rest.
	HELD_SECONDS = 0.25,
	-- What is written, and in what steps of its own size.
	SIZE_STEP = 0.012,
})
slimeBlasterAction.Tune = Tune

-- Which of the slime's pieces moves by what more than the slime itself.
local PIECES = table.freeze({
	"Jelly",
	"Inside",
	"Curl",
	"Eyes",
	"EyesShut",
	"Mouth",
	"Blob1",
	"Blob2",
	"Blob3",
	"Trigger",
})
local BLOBS = table.freeze({ "Blob1", "Blob2", "Blob3" })
local IS_PIECE: { [string]: boolean } = {}
for _, name in PIECES do
	IS_PIECE[name] = true
end

-- Told as it turns to look at whoever holds it, and as it is delighted (SlimeBlasterController's sounds).
slimeBlasterAction.OnPeek = nil :: ((tool: Tool, at: Vector3) -> ())?
slimeBlasterAction.OnJoy = nil :: ((tool: Tool, at: Vector3) -> ())?

type TPiece = {
	Name: string,
	Weld: Weld,
	Body: BasePart,
	-- Its Weld's C0 and Size at rest, and where its own Pivot is then, in the Handle's space.
	Rest: CFrame,
	Unrest: CFrame,
	Size: Vector3,
	Pivot: Vector3,
	-- Its rest's own transparency (the skin's is see-through), as last written, and its stretch and place as last written.
	Clear: number,
	Fade: number,
	Stretch: Vector3,
	Shift: CFrame,
}

type TRig = {
	Tool: Tool,
	Handle: BasePart,
	HandleSize: Vector3,
	Pieces: { TPiece },
	ByName: { [string]: TPiece },
	-- The seat it turns and stretches about, and a stud of the model's in the Handle's space.
	Seat: Vector3,
	Unit: number,
	-- Behind the mouth, where the next little one goes.
	Throat: Vector3,
	ShotAt: number,
	Count: number,
	-- The pose the last shot came in.
	From: { [string]: number },
	Now: { [string]: number },
	Curl: number,
	CurlSpeed: number,
	Look: number,
	LookFrom: number,
	BlinkAt: number,
	PeekAt: number,
	IsPeeking: boolean,
	JoyAt: number,
	Sway: Vector2,
	SwaySpeed: Vector2,
	WasAt: Vector3?,
	Speed: Vector3,
	HeldAt: number,
	Phase: number,
	IsAwake: boolean,
	IsStill: boolean,
}

local rigs: { [Tool]: TRig } = {}
local awake: { TRig } = {}
local random = Random.new()

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function roll(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function pieceOf(handle: BasePart, name: string): TPiece?
	local weld = handle:FindFirstChild(name)
	local body = if weld and weld:IsA("Weld") then weld.Part1 else nil
	if not body then return nil end
	local rest = (weld :: Weld).C0
	local pivot = body:FindFirstChild("Pivot")
	return {
		Name = name,
		Weld = weld :: Weld,
		Body = body,
		Rest = rest,
		Unrest = rest:Inverse(),
		Size = body.Size,
		Pivot = if pivot and pivot:IsA("Attachment") then rest * pivot.Position else rest.Position,
		Clear = if name == "EyesShut" then 0 else body.Transparency,
		Fade = body.Transparency,
		Stretch = Vector3.one,
		Shift = CFrame.identity,
	}
end

local function rigOf(tool: Tool): TRig?
	local found = rigs[tool]
	if found then return found end
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil end
	local pieces: { TPiece } = {}
	local byName: { [string]: TPiece } = {}
	for index, name in PIECES do
		local piece = pieceOf(handle, name)
		-- Its model is still on its way.
		if not piece then return nil end
		pieces[index] = piece
		byName[name] = piece
	end

	-- The seat is the skin's Pivot, a stud of the model's what its mouth is over it by (HANDOFF.md: 0.455 up of it).
	local seat = byName.Jelly.Pivot
	local mouth = byName.Mouth.Pivot
	local unit = math.max((mouth.Y - seat.Y) / 0.455, 0.05)
	local rig: TRig = {
		Tool = tool,
		Handle = handle,
		HandleSize = handle.Size,
		Pieces = pieces,
		ByName = byName,
		Seat = seat,
		Unit = unit,
		Throat = mouth + Vector3.new(0, 0.145, 0.55) * unit,
		ShotAt = -math.huge,
		Count = 0,
		From = table.clone(REST) :: any,
		Now = table.clone(REST) :: any,
		Curl = 0,
		CurlSpeed = 0,
		Look = 0,
		LookFrom = 0,
		BlinkAt = os.clock() + roll(Tune.BLINK_EVERY),
		PeekAt = os.clock() + Tune.PEEK_AFTER,
		IsPeeking = false,
		JoyAt = -math.huge,
		Sway = Vector2.zero,
		SwaySpeed = Vector2.zero,
		WasAt = nil,
		Speed = Vector3.zero,
		HeldAt = 0,
		Phase = random:NextNumber(0, TAU),
		IsAwake = false,
		IsStill = false,
	}
	rigs[tool] = rig
	tool.Destroying:Once(function()
		rigs[tool] = nil
	end)
	return rig
end

-- `piece` stretched by `stretch` (across, up, along the gun) about its own middle, its place moved by `shift` from its rest.
local function write(piece: TPiece, stretch: Vector3, shift: CFrame)
	local step = Tune.SIZE_STEP
	local across = math.max(math.round(stretch.X / step), 1) * step
	local up = math.max(math.round(stretch.Y / step), 1) * step
	local along = math.max(math.round(stretch.Z / step), 1) * step
	local stepped = Vector3.new(across, up, along)
	if stepped ~= piece.Stretch then
		piece.Stretch = stepped
		-- A part's own axes are the model's: along the gun, up, across.
		piece.Body.Size = piece.Size * Vector3.new(along, up, across)
	end
	if shift == piece.Shift then return end
	piece.Shift = shift
	piece.Weld.C0 = shift * piece.Rest
end

local function fade(piece: TPiece, clear: number)
	if clear == piece.Fade then return end
	piece.Fade = clear
	-- Transparency, not LocalTransparencyModifier: first person and the scene cameras own that one.
	piece.Body.Transparency = clear
end

local function rest(rig: TRig)
	for _, piece in rig.Pieces do
		write(piece, Vector3.one, CFrame.identity)
		fade(piece, if piece.Name == "EyesShut" then 1 else piece.Clear)
	end
	rig.Look, rig.IsPeeking = 0, false
end

-- The blaster was grown (a body scaled with its tools in it): its rests grown as much.
local function regrow(rig: TRig, size: Vector3)
	local grow = size.X / rig.HandleSize.X
	rig.HandleSize = size
	rig.Seat *= grow
	rig.Throat *= grow
	rig.Unit *= grow
	for _, piece in rig.Pieces do
		piece.Rest = CFrame.new(piece.Rest.Position * grow) * piece.Rest.Rotation
		piece.Unrest = piece.Rest:Inverse()
		piece.Size *= grow
		piece.Pivot *= grow
		piece.Stretch, piece.Shift = Vector3.zero, CFrame.new(0, -1, 0)
	end
end

local function wake(rig: TRig)
	if rig.IsAwake then return end
	rig.IsAwake = true
	awake[#awake + 1] = rig
end

-- The pose `age` seconds into a shot that came in `from`, into `into`.
local function poseAt(age: number, from: { [string]: number }, into: { [string]: number })
	if age >= SHOT_SECONDS then
		for _, field in FIELDS do
			into[field] = (REST :: any)[field]
		end
		return
	end
	local before, beforeAt = from, 0
	for _, key in KEYS do
		if age < key.At then
			local share = (age - beforeAt) / (key.At - beforeAt)
			-- The spit itself is a slap: all of it in its first frame.
			share = if key.Pose == SPIT then 1 - (1 - share) ^ 3 else smooth(share)
			for _, field in FIELDS do
				local a, b = before[field], (key.Pose :: any)[field]
				into[field] = a + (b - a) * share
			end
			return
		end
		before, beforeAt = key.Pose :: any, key.At
	end
end

-- How far round it is turned (degrees), how high it hops and whether its eyes are shut, `age` seconds into a peek; nil once
-- it is over.
local function peekAt(age: number): (number?, number, boolean)
	local back = Tune.TURN + Tune.LOOKS
	if age >= back + Tune.TURN then return nil, 0, false end
	local isShut = age > Tune.PEEK_BLINK and age < Tune.PEEK_BLINK + Tune.PEEK_BLINK_SECONDS
	if age < Tune.TURN or age >= back then
		local share = if age < Tune.TURN then age / Tune.TURN else 1 - (age - back) / Tune.TURN
		-- A little past, and settled.
		local eased = smooth(share) + 0.07 * math.sin(share * math.pi) * share
		return Tune.PEEK_DEG * eased, Tune.TURN_LIFT * math.sin(share * math.pi), false
	end
	return Tune.PEEK_DEG, 0, isShut
end

-- The slime leans off how its hand speeds up: read off the Handle, in its own space.
local function stepSway(rig: TRig, dt: number)
	local frame = rig.Handle.CFrame
	local was = rig.WasAt
	rig.WasAt = frame.Position
	if not was or dt <= 0 then return end
	local speed = (frame.Position - was) / dt
	-- Put somewhere else (a spawn, a teleport), not moved there.
	if speed.Magnitude > 200 then speed = rig.Speed end
	local gained = frame:VectorToObjectSpace(speed - rig.Speed)
	rig.Speed = speed
	rig.SwaySpeed += Vector2.new(math.clamp(gained.X, -12, 12), math.clamp(gained.Z, -12, 12)) * Tune.SWAY * Tune.SWAY_OMEGA * 0.35
	rig.Sway, rig.SwaySpeed = springStep(rig.Sway, rig.SwaySpeed, Vector2.zero, Tune.SWAY_OMEGA, Tune.SWAY_DAMP, dt)
	local size = rig.Sway.Magnitude
	if size > Tune.SWAY_MOST then
		rig.Sway *= Tune.SWAY_MOST / size
	end
end

local function stepRig(rig: TRig, now: number, dt: number)
	local age = now - rig.ShotAt
	local at = rig.Now
	poseAt(age, rig.From, at)

	-- Its own life, as far as the shot lets it.
	local calm = smooth((age - SHOT_SECONDS) / 0.4)
	local up, across, along, nod = at.Up, at.Across, at.Along, at.Nod
	local breath = math.sin(TAU * now / Tune.BREATH_SECONDS + rig.Phase) * 0.5 + 0.5
	up += Tune.BREATH * breath * calm
	across += Tune.BREATH * 0.4 * (1 - breath) * calm
	local isShut = age > Tune.SHUT_FROM and age < Tune.SHUT_TO
	if now >= rig.BlinkAt then
		if now < rig.BlinkAt + Tune.BLINK then
			isShut = true
		else
			rig.BlinkAt = now + roll(Tune.BLINK_EVERY)
		end
	end

	-- Delight: hops on the spot.
	local joy = now - rig.JoyAt
	if joy >= 0 and joy < Tune.JOY_HOPS * Tune.JOY_HOP_SECONDS and calm > 0 then
		local hop = joy / Tune.JOY_HOP_SECONDS
		local high = math.abs(math.sin(hop * math.pi)) * (1 - hop / Tune.JOY_HOPS * 0.5)
		up += Tune.JOY_UP * (high - 0.35) * calm
		across -= Tune.JOY_UP * 0.45 * (high - 0.35) * calm
		along -= Tune.JOY_UP * 0.45 * (high - 0.35) * calm
		nod += 7 * high * calm
		isShut = true
	end

	-- A look round at its holder.
	local look = 0
	if rig.IsPeeking then
		local turned, lift, shut = peekAt(now - rig.PeekAt)
		if turned then
			look = turned
			up += lift
			isShut = isShut or shut
		else
			rig.IsPeeking = false
			rig.PeekAt = now + roll(Tune.PEEK_EVERY)
		end
	elseif now >= rig.PeekAt then
		if age >= Tune.PEEK_AFTER then
			rig.IsPeeking = true
			rig.PeekAt = now
			local onPeek = slimeBlasterAction.OnPeek
			if onPeek then onPeek(rig.Tool, rig.ByName.Jelly.Body.Position) end
		else
			rig.PeekAt = rig.ShotAt + Tune.PEEK_AFTER + random:NextNumber(0, 1)
		end
	end
	if age < Tune.STARTLE then look = rig.LookFrom * (1 - smooth(age / Tune.STARTLE)) end
	rig.Look = look

	rig.Curl, rig.CurlSpeed = springStep(rig.Curl, rig.CurlSpeed, at.Curl, Tune.CURL_OMEGA, Tune.CURL_DAMP, dt)
	stepSway(rig, dt)

	-- The whole slime about its seat: Handle space has the gun's barrel along -Z, its holder's right along +X.
	local seat = rig.Seat
	local stretch = Vector3.new(across, up, along)
	local turn = CFrame.Angles(math.rad(-rig.Sway.Y), 0, math.rad(rig.Sway.X))
		* CFrame.Angles(0, math.rad(look), 0)
		* CFrame.Angles(math.rad(nod), 0, 0)
	local spent = (rig.Count - 1) % #BLOBS + 1
	for _, piece in rig.Pieces do
		local name = piece.Name
		if name == "Trigger" then
			-- About its own pin, its tip back to the hand.
			local pin = CFrame.new(piece.Pivot)
			write(piece, Vector3.one, pin * CFrame.Angles(math.rad(-at.Pull), 0, 0) * pin:Inverse())
			continue
		end

		local center, own, grown = piece.Rest.Position, CFrame.identity, Vector3.one
		local clear = piece.Clear
		if name == "Mouth" then
			grown = Vector3.new(at.Wide, at.Wide, 1)
			center = piece.Pivot + (center - piece.Pivot) * grown - Vector3.zAxis * at.Out * rig.Unit
		elseif name == "Curl" then
			own = CFrame.Angles(math.rad(-rig.Curl), 0, 0)
			center = piece.Pivot + own * (center - piece.Pivot)
		elseif name == "Eyes" then
			clear = if isShut then 1 else 0
		elseif name == "EyesShut" then
			clear = if isShut then 0 else 1
		elseif name ~= "Jelly" and name ~= "Inside" then
			local index = table.find(BLOBS, name) or 1
			local drift = math.sin(TAU * now / Tune.FLOAT_SECONDS + index * 2.1) * Tune.FLOAT
			local sink = -Tune.SINK * math.clamp((1 - at.Up) / 0.16, 0, 1)
			local size = 1
			if index == spent and age < Tune.REGROWN then
				if age < RELEASE then
					local share = smooth(age / RELEASE)
					center = center:Lerp(rig.Throat, share)
					size = 1 + (Tune.SWALLOW_GROWS - 1) * share
				elseif age < Tune.REGROWS then
					clear = 1
				else
					local share = (age - Tune.REGROWS) / (Tune.REGROWN - Tune.REGROWS)
					size = smooth(math.min(share * 1.5, 1)) * (1 + (Tune.REGROW_OVER - 1) * math.sin(share * math.pi))
				end
			end
			grown = Vector3.one * math.max(size, 0.06)
			center += Vector3.yAxis * (drift + sink) * rig.Unit
		end

		local placed = CFrame.new(seat + turn * ((center - seat) * stretch)) * turn * own * piece.Rest.Rotation
		write(piece, stretch * grown, placed * piece.Unrest)
		fade(piece, clear)
	end
end

-- A shot of `tool`, number `count` since it was handed over.
function slimeBlasterAction.Fire(tool: Tool, count: number)
	local rig = rigOf(tool)
	if not rig then return end
	local now = os.clock()
	for _, field in FIELDS do
		rig.From[field] = rig.Now[field]
	end
	rig.LookFrom = rig.Look
	rig.IsPeeking = false
	rig.JoyAt = -math.huge
	rig.PeekAt = now + Tune.PEEK_AFTER
	rig.ShotAt = now
	rig.HeldAt = now
	rig.Count = count
	wake(rig)
end

-- Its chain was a big one: it is delighted.
function slimeBlasterAction.Delight(tool: Tool)
	local rig = rigs[tool]
	if not rig then return end
	rig.JoyAt = math.max(os.clock(), rig.ShotAt + SHOT_SECONDS)
	-- And it looks round, once its holder rests.
	rig.PeekAt = math.min(rig.PeekAt, rig.ShotAt + Tune.PEEK_AFTER * 0.6)
	local onJoy = slimeBlasterAction.OnJoy
	if onJoy then onJoy(tool, rig.ByName.Jelly.Body.Position) end
end

-- `tool` (a Slime Blaster: BodyPoseController asks) is in a hand this frame: alive at rest.
function slimeBlasterAction.Hold(tool: Tool)
	local rig = rigOf(tool)
	if not rig then return end
	rig.HeldAt = os.clock()
	local size = rig.Handle.Size
	if size ~= rig.HandleSize then regrow(rig, size) end
	wake(rig)
end

function slimeBlasterAction.Step(now: number, dt: number)
	if #awake == 0 then return end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local idleStuds = Tune.IDLE_STUDS * GraphicsQualityController.Scale()
	for index = #awake, 1, -1 do
		local rig = awake[index]
		local isWorking = now - rig.ShotAt < SHOT_SECONDS
		if not isWorking and now - rig.HeldAt >= Tune.HELD_SECONDS then
			rest(rig)
			rig.IsAwake, rig.IsStill = false, false
			awake[index] = awake[#awake]
			awake[#awake] = nil
			continue
		end
		if not isWorking and (rig.Handle.Position - eye).Magnitude > idleStuds then
			if not rig.IsStill then
				rig.IsStill = true
				rest(rig)
			end
			continue
		end
		rig.IsStill = false
		stepRig(rig, now, dt)
	end
end

function slimeBlasterAction.IsPiece(name: string): boolean
	return IS_PIECE[name] == true
end

-- Where the piece `name` of `tool` has gone from its rest, in the Handle's space at the held tool's size, its Transparency,
-- and its stretch on its part's own axes (what first person's copy of it is grown by).
function slimeBlasterAction.Shift(tool: Tool, name: string): (CFrame, number, Vector3)
	local rig = rigs[tool]
	local piece = if rig then rig.ByName[name] else nil
	if not piece then
		return CFrame.identity, if name == "EyesShut" then 1 elseif name == "Jelly" then 0.42 else 0, Vector3.one
	end
	local stretch = piece.Stretch
	return piece.Shift, piece.Fade, Vector3.new(stretch.Z, stretch.Y, stretch.X)
end

-- The piece `name` of `tool` at rest, in the Handle's space, and its Size then: a copy made while the slime is about its
-- business starts from these. nil while its model is on its way.
function slimeBlasterAction.Rest(tool: Tool, name: string): (CFrame?, Vector3?)
	local rig = rigOf(tool)
	local piece = if rig then rig.ByName[name] else nil
	if not piece then return nil, nil end
	return piece.Rest, piece.Size
end

return slimeBlasterAction
