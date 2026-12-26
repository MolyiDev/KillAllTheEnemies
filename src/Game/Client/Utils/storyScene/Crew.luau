-- Who else is in the Spider Queen's scenes: the first wave climbing out of the cave's floor, on the match's own rigs and
-- clips, and her young running over her shell. The scene's alone: the match's own are held, and out of sight. So all of
-- them are drawn on every device: fifteen bodies, where the crowd that is put away was hundreds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Crew = {}

local PARK = Piece.PARK
-- A rig's front is its +Z, a scene's way looks along -Z.
local TURN = CFrame.Angles(0, math.pi, 0)
local YOUNG = "Spiderling"

local Tune = table.freeze({
	FADE = 0.2,
	-- How many of the wave are heard to climb, how far apart at least, and how loud: every one of them buried the Queen.
	HEARD = 4,
	HEARD_APART = 0.11,
	HEARD_VOLUME = 0.45,
	-- Moved this little (studs, all three together) it is not placed again.
	STILL = 1e-3,
})
-- The clips that go round.
local LOOPS = table.freeze({ Idle = true, Walk = true })

type TBody = {
	At: number,
	Till: number?,
	Way: Track.TTrack,
	Model: Model,
	-- From the model's pivot to its feet, turned to look along -Z.
	Foot: CFrame,
	Tracks: { [string]: AnimationTrack? },
	Clips: { { At: number, Name: string, Speed: number?, Fade: number? } },
	Next: number,
	Now: AnimationTrack?,
	-- Her young's: which second of the clip is shown.
	Time: Track.TTrack?,
	-- One of the wave's: the bank its climb is heard in, if it is one of the few.
	Set: string?,
	IsHeard: boolean,
	IsShown: boolean,
	Placed: CFrame?,
}
export type TCrew = { Bodies: { TBody }, Stage: CFrame, IsOn: boolean }

local function load(model: Model, set: string, name: string): AnimationTrack?
	local animations = ReplicatedStorage:FindFirstChild("Animations")
	local enemies = if animations then animations:FindFirstChild("Enemies") else nil
	local folder = if enemies then enemies:FindFirstChild(set) else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if not animator or not found or not found:IsA("Animation") then return nil end
	local track = animator:LoadAnimation(found)
	track.Looped = LOOPS[name] == true
	track.Priority = Enum.AnimationPriority.Action
	return track
end

local function newBody(
	kind: string,
	set: string,
	data: Types.TCrew | Types.TYoung,
	clips: { { At: number, Name: string, Speed: number?, Fade: number? } },
	holder: Folder
): TBody?
	local template = EnemiesCore.GetModelNamed(kind)
	if not template then
		warn(`[storyScene] no rig ReplicatedStorage.Models.Enemies.{kind}`)
		return nil
	end
	local model = template:Clone() :: any
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then Piece.Loosen(part) end
	end
	local root = model:FindFirstChild("Root", true)
	local foot = if root and root:IsA("Bone") then root.WorldPosition else model:GetPivot().Position
	local offset = TURN * CFrame.new(foot):ToObjectSpace(model:GetPivot())
	model:PivotTo(PARK)
	model.Parent = holder
	local tracks: { [string]: AnimationTrack? } = {}
	for _, clip in clips do
		tracks[clip.Name] = tracks[clip.Name] or load(model, set, clip.Name)
	end
	local body: TBody = {
		At = data.At,
		Till = data.Till,
		Way = Track.Read(data.Way),
		Model = model,
		Foot = offset,
		Tracks = tracks,
		Clips = clips,
		Next = 1,
		Now = nil,
		Time = nil,
		Set = nil,
		IsHeard = false,
		IsShown = false,
		Placed = nil,
	}
	return body
end

-- Which of the wave are heard as they climb: the kinds there is one of, then the first of the many, each a beat after
-- the last.
local function chooseHeard(bodies: { TBody })
	local counts: { [string]: number } = {}
	local wave: { TBody } = {}
	for _, body in bodies do
		local set = body.Set
		if not set then continue end
		counts[set] = (counts[set] or 0) + 1
		table.insert(wave, body)
	end
	table.sort(wave, function(a: TBody, b: TBody)
		return a.At < b.At
	end)

	local left = Tune.HEARD
	for _, body in wave do
		if left <= 0 or counts[body.Set :: string] > 1 then continue end
		body.IsHeard = true
		left -= 1
	end
	local last = -math.huge
	for _, body in wave do
		if left <= 0 then return end
		if body.IsHeard or body.At - last < Tune.HEARD_APART then continue end
		body.IsHeard = true
		last = body.At
		left -= 1
	end
end

function Crew.New(data: Types.TScene, holder: Folder, pace: () -> ()): TCrew
	local crew: TCrew = { Bodies = {}, Stage = CFrame.identity, IsOn = false }
	for _, one in data.Crew or {} do
		local body = newBody(one.Kind, one.Set, one, one.Clips, holder)
		if not body then continue end
		body.Set = one.Set
		-- Nothing of it before it climbs.
		body.At = math.max(one.At, one.Clips[1].At)
		table.insert(crew.Bodies, body)
		pace()
	end
	chooseHeard(crew.Bodies)
	for _, one in data.Young or {} do
		local body = newBody(YOUNG, YOUNG, one, one.Clips, holder)
		if not body then continue end
		body.Time = Track.Read(one.Time)
		table.insert(crew.Bodies, body)
		pace()
	end
	return crew
end

function Crew.Begin(crew: TCrew, stage: CFrame, _: number)
	crew.Stage = stage
	crew.IsOn = true
end

local function stepClip(body: TBody, t: number)
	local clip = body.Clips[body.Next]
	if clip and t >= clip.At then
		body.Next += 1
		local now, found = body.Now, body.Tracks[clip.Name]
		local fade = if now then clip.Fade or Tune.FADE else 0
		if now and now ~= found then now:Stop(fade) end
		body.Now = found
		-- Her young's clips are shown at the scene's own seconds.
		if found then found:Play(fade, 1, if body.Time then 0 else clip.Speed or 1) end
	end
	local now, time = body.Now, body.Time
	if not now or not time then return end
	local long = now.Length
	if long <= 0 then return end
	local at = Track.At(time, t)
	now.TimePosition = if now.Looped then at % long else math.min(at, long)
end

local function stepBody(crew: TCrew, body: TBody, t: number)
	if t < body.At then return end
	if body.Till and t >= body.Till then
		if body.IsShown then body.Model:PivotTo(PARK) end
		body.IsShown = false
		return
	end
	local frame = crew.Stage * Track.FrameAt(body.Way, t)
	local isFirst = not body.IsShown
	if isFirst then
		body.IsShown = true
		if body.Set and body.IsHeard then
			SoundsCore.PlayWorldNamed("Horde.Rise", body.Set, frame.Position, Tune.HEARD_VOLUME)
		end
	end
	stepClip(body, t)
	if isFirst then
		body.Placed = nil
		body.Model:PivotTo((frame - Piece.UNDER) * body.Foot)
		return
	end
	local placed = body.Placed
	if
		placed
		and (placed.Position - frame.Position).Magnitude < Tune.STILL
		and (placed.LookVector - frame.LookVector).Magnitude < Tune.STILL
		and (placed.UpVector - frame.UpVector).Magnitude < Tune.STILL
	then
		return
	end
	body.Placed = frame
	body.Model:PivotTo(frame * body.Foot)
end

function Crew.Step(crew: TCrew, t: number, _: number)
	if not crew.IsOn then return end
	for _, body in crew.Bodies do
		stepBody(crew, body, t)
	end
end

function Crew.End(crew: TCrew)
	if not crew.IsOn then return end
	crew.IsOn = false
	for _, body in crew.Bodies do
		for _, track in body.Tracks do
			if track then track:Stop(0) end
		end
	end
end

return Crew
