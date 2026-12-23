-- A stall model of rigid parts played by its uploaded clips (Clips; the trader robot and the Mythic Chest, Animations.md
-- sections 65 and 66): an anchored Heart at its place, its root part hung from it on a Motor6D, every other jointed
-- part on a Motor6D to its parent at its `Joint` attachment, the parts the game lights welded to their bone. The
-- clips' Poses are named by part, under `Heart`, so the Heart is the one part the game moves.
-- A clip runs on the caller's clock, not the engine's: its track is held at speed 0 and its TimePosition written every
-- frame, so a paused match holds it; its events and faces are the caller's to fire (Passed), on that clock, in order. A switch is
-- cut and blended (inertialBlend), never crossfaded. Plain functions over the rigs they build.
local Players = game:GetService("Players")
local inertialBlend = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.inertialBlend)
local Clips = require(script.Parent.Clips)

local Rig = {}

-- Blends between clips this long (seconds) unless asked otherwise.
local BLEND = 0.22

export type TRig = {
	Model: Model,
	Heart: BasePart,
	-- The root part's joint to the Heart: the whole body's move in a clip.
	Hung: Motor6D,
	Parts: { [string]: BasePart },
	Animator: Animator,
	Blend: inertialBlend.TInertialBlend,
	Clips: { [string]: Clips.TClip },
	Tracks: { [string]: AnimationTrack },
	-- The clip playing, and the clock it started at.
	Playing: string?,
	Track: AnimationTrack?,
	StartedAt: number,
	-- The heart's frame as last written.
	Written: CFrame?,
}

local function quiet(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- `model` (pivoted at its place, every part where its rest pose has it) made a rig: `root` hung from a new Heart at
-- `hang` over the pivot (the waist ring, the box's middle: what it turns about), each part of `joints` on a Motor6D to
-- the part it names at its Joint, each of `welds` welded to the part it names. Its clips are `clips`.
function Rig.New(
	model: Model,
	root: string,
	hang: Vector3,
	joints: { [string]: string },
	welds: { [string]: string },
	clips: { [string]: Clips.TClip }
): TRig?
	local rootPart = model:FindFirstChild(root)
	if not rootPart or not rootPart:IsA("BasePart") then return nil end
	local pivot = model:GetPivot()
	local parts: { [string]: BasePart } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			parts[child.Name] = child
			quiet(child)
		end
	end

	local heart = Instance.new("Part")
	heart.Name = "Heart"
	heart.Size = Vector3.one * 0.2
	heart.Transparency = 1
	heart.Anchored = true
	quiet(heart)
	heart.CFrame = pivot
	heart.Parent = model
	local waist = pivot * CFrame.new(hang)
	local hung = Instance.new("Motor6D")
	hung.Name = root
	hung.Part0, hung.Part1 = heart, rootPart
	hung.C0 = pivot:ToObjectSpace(waist)
	hung.C1 = rootPart.CFrame:ToObjectSpace(waist)
	hung.Parent = rootPart

	for name, parentName in joints do
		local part, parent = parts[name], parts[parentName]
		local joint = if part then part:FindFirstChild("Joint") else nil
		if not part or not parent or not joint or not joint:IsA("Attachment") then continue end
		local motor = Instance.new("Motor6D")
		motor.Name = name
		motor.Part0, motor.Part1 = parent, part
		motor.C0 = parent.CFrame:ToObjectSpace(joint.WorldCFrame)
		motor.C1 = joint.CFrame
		motor.Parent = part
	end
	for name, parentName in welds do
		local part, parent = parts[name], parts[parentName]
		if not part or not parent then continue end
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = parent, part
		weld.C0 = parent.CFrame:ToObjectSpace(part.CFrame)
		weld.Parent = part
	end
	for _, part in parts do
		part.Anchored = false
	end
	rootPart.Anchored = false

	local controller = Instance.new("AnimationController")
	controller.Parent = model
	local animator = Instance.new("Animator")
	animator.Parent = controller

	-- Its last poses kept every frame, so a clip cut mid move is left with the speed it had: from rest, every reaction
	-- stopped him dead for a frame.
	local blend = inertialBlend.new(inertialBlend.JointsOf(model), true)
	blend:Run()
	local rig: TRig = {
		Model = model,
		Heart = heart,
		Hung = hung,
		Parts = parts,
		Animator = animator,
		Blend = blend,
		Clips = clips,
		Tracks = {},
		Playing = nil,
		Track = nil,
		StartedAt = 0,
		Written = pivot,
	}
	return rig
end

local function trackOf(rig: TRig, name: string): AnimationTrack?
	local found = rig.Tracks[name]
	if found then return found end
	local clip = rig.Clips[name]
	if not clip or clip.Id == 0 then return nil end
	local animation = Instance.new("Animation")
	animation.AnimationId = `rbxassetid://{clip.Id}`
	local track = rig.Animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = clip.IsLooped
	rig.Tracks[name] = track
	return track
end

-- Loads every clip's track now, so none waits on its first play.
function Rig.Warm(rig: TRig)
	for name in rig.Clips do
		trackOf(rig, name)
	end
end

-- Clip `name` from its start at `clock`, cut in from whatever played and blended over `blend` seconds. A rig's first
-- clip is never blended: all there is to blend from is the model's rest pose at its place (GOOBER stood at its stall,
-- then slid up into the sky its Arrive falls from).
function Rig.Play(rig: TRig, name: string, clock: number, blend: number?)
	local track = trackOf(rig, name)
	if not track then return end
	local playing = rig.Track
	if playing then
		rig.Blend:Start(blend or BLEND)
		if playing ~= track then playing:Stop(0) end
	end
	track:Play(0, 1, 0)
	track.TimePosition = 0
	rig.Playing, rig.Track = name, track
	rig.StartedAt = clock
end

-- One frame at `clock`: the playing clip's time written.
function Rig.Step(rig: TRig, clock: number)
	local name, track = rig.Playing, rig.Track
	local clip = if name then rig.Clips[name] else nil
	if not clip or not track then return end
	local at = clock - rig.StartedAt
	local seconds = clip.Seconds
	local shown = if clip.IsLooped then at % seconds else math.min(at, seconds - 1 / 60)
	track.TimePosition = math.max(shown, 0)
end

-- `clip`'s events and faces passed between `last` and `at` seconds into it, handed to `onEvent` / `onFace` in time
-- order (a loop's again each time round).
function Rig.Passed(
	clip: Clips.TClip,
	last: number,
	at: number,
	onEvent: ((event: string) -> ())?,
	onFace: ((mood: string) -> ())?
)
	if at <= last then return end
	local seconds = clip.Seconds
	local turns = if clip.IsLooped then math.floor(at / seconds) - math.floor(math.max(last, 0) / seconds) else 0
	local from = if clip.IsLooped then last % seconds else last
	local to = if clip.IsLooped then at % seconds else at
	local function passed(when: number): boolean
		if turns == 0 then return when > from and when <= to end
		return when > from or when <= to or turns > 1
	end
	if onFace then
		for _, face in clip.Faces do
			if passed(face[1]) then onFace(face[2]) end
		end
	end
	if not onEvent then return end
	local due: { { At: number, Event: string } } = {}
	for event, when in clip.Events do
		if passed(when) then table.insert(due, { At = when, Event = event }) end
	end
	table.sort(due, function(a, b)
		return a.At < b.At
	end)
	for _, entry in due do
		onEvent(entry.Event)
	end
end

-- The Heart at `frame` (written only when it moved).
function Rig.Place(rig: TRig, frame: CFrame)
	if rig.Written == frame then return end
	rig.Written = frame
	rig.Heart.CFrame = frame
end

-- Whether a clip moves its body now: false until the Animator has posed its first one, a frame or more after its Play.
function Rig.IsPosed(rig: TRig): boolean
	return rig.Hung.Transform ~= CFrame.identity
end

-- A ball holding its body as it is posed now: its middle on the Heart's frame, and its radius.
function Rig.BallOf(rig: TRig): (Vector3, number)
	local least, most = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in rig.Parts do
		least, most = least:Min(part.Position), most:Max(part.Position)
	end
	local middle = (least + most) / 2
	local radius = 0
	for _, part in rig.Parts do
		radius = math.max(radius, (part.Position - middle).Magnitude + part.Size.Magnitude / 2)
	end

	return rig.Heart.CFrame:PointToObjectSpace(middle), radius
end

-- An attachment's place in the world now (a pinch, the flame), nil without it.
function Rig.Point(rig: TRig, part: string, attachment: string): CFrame?
	local holder = rig.Parts[part]
	local found = if holder then holder:FindFirstChild(attachment) else nil
	return if found and found:IsA("Attachment") then found.WorldCFrame else nil
end

function Rig.Destroy(rig: TRig)
	rig.Blend:Cancel()
	-- Keeping its poses, it would be stepped for good.
	rig.Blend.IsTrackingSpeed = false
	for _, track in rig.Tracks do
		track:Stop(0)
		track:Destroy()
	end
	table.clear(rig.Tracks)
	rig.Model:Destroy()
end

return Rig
