-- The Mandrake's Big Bite as every client sees it (PlanAbilities.md, Mandrake, Q), on its own clock from the
-- moment it hears, as the server times its blows (BogCore.Bite): the floor cracks in a ring, a root screws up out of the
-- floor beside every body hooked and curls over its back, and drags it into the knot (each body drawn by its root
-- through Bodies.Drive, the floor torn up along its furrow); claws stand up round the knot as the giant pod's jaws come
-- up out of the floor round it, nose up (the Giant Pod's head, Models.Bog.BiteHead, drawn BogCore.Bite.SCALE times
-- its size, pooled, its Root bone raised), and SNAP on it from four sides (jaws and pincers); two chews, the jaws thrown open to spit what lives, a swamp left on the floor, the
-- mouth sunk back. What the snap kills is pulled under the floor (sinks). Effects are bogFx's; sounds and shakes are
-- whoever sets the hooks. No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local bogFx = require(script.Parent.bogFx)
local sinks = require(script.Parent.sinks)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local biteFx = {}

-- The place's bodies (AbilityController's Bodies: where one is drawn, and drawing it where a driver says).
biteFx.GetCFrame = nil :: ((id: number) -> CFrame?)?
biteFx.Drive = nil :: ((id: number, driver: (() -> CFrame?)?) -> ())?
biteFx.BodyChest = nil :: ((id: number) -> Vector3?)?
biteFx.OnCue = nil :: ((name: string, at: Vector3) -> ())?
biteFx.OnShake = nil :: ((at: Vector3, strength: number, seconds: number) -> ())?
-- The HeadBite clip when a preview holds it (a registered sequence); nil for the uploaded one.
biteFx.Clip = nil :: Animation?

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BITE = BogCore.Bite
local PARKED = CFrame.new(0, -4200, 0)

local Tune = table.freeze({
	-- A Crook root under each hooked body, at most ROOTS of them (the nearest bodies first); it stands ROOT_BACK studs
	-- on the knot's side of its body (the model's own hold), screws up out of the floor over ROOT_RISE seconds from
	-- ROOT_AT turning ROOT_TURN, still growing as the drag takes hold, and goes back down over ROOT_SINK from the
	-- drag's end, gone only once under the floor. A rise of 0.2 s eased out read as roots appearing in one frame (the
	-- user's, 2026-12-08): it eases in and out, slow out of the floor.
	ROOTS = 18,
	ROOT_BACK = 1.5,
	ROOT_AT = 0,
	ROOT_RISE = 0.45,
	ROOT_TURN = math.rad(150),
	ROOT_UNDER = 6.8,
	ROOT_SINK = 0.3,
	-- Claws standing round the knot with the jaws: how many, how far out, how far under they come from.
	CLAWS = 8,
	CLAW_RING = 9.5,
	CLAW_UNDER = 4.6,
	-- Slabs torn up along each drag's furrow, one every FURROW studs; a ring of them cracks round the reach.
	FURROW = 2.6,
	FURROW_HOLD = 1.4,
	CRACK_SLABS = 12,
	-- A held body sinks this far into the shut jaws from the snap, over SINK_IN seconds.
	SWALLOW = 3.2,
	SWALLOW_IN = 0.12,
	-- Giant mouths kept (the same scaled copy reused: ScaleTo is done once a copy).
	MOUTHS = 3,
	-- The swamp's bubbling (BiteSwamp, a 4 s clip dying away over its last 40%) is played again every SWAMP_EVERY
	-- seconds while at least SWAMP_LEFT of the swamp is left: a levelled swamp outlasts one clip.
	SWAMP_EVERY = 3,
	SWAMP_LEFT = 2.5,
	-- What its bursts throw.
	CRACK = { Dust = NumberRange.new(1, 2), Grit = NumberRange.new(2, 4), Sap = NumberRange.new(1, 2) },
	ROOT_BURST = { Clods = NumberRange.new(5, 8), Dust = NumberRange.new(1, 2), Splinters = NumberRange.new(3, 5) },
	SNAP = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(3, 4),
		DarkSlit = NumberRange.new(2, 3),
		Afterglow = NumberRange.new(1, 1),
		Spray = NumberRange.new(12, 16),
		Drops = NumberRange.new(10, 14),
		Leaves = NumberRange.new(10, 14),
		Shell = NumberRange.new(12, 16),
		ShellShade = NumberRange.new(5, 7),
		Mist = NumberRange.new(6, 9),
	},
	CHEW = { Spray = NumberRange.new(5, 8), Drops = NumberRange.new(5, 8), Mist = NumberRange.new(2, 3) },
	SPIT_OUT = {
		Core = NumberRange.new(1, 1),
		Spray = NumberRange.new(10, 14),
		Drops = NumberRange.new(10, 14),
		Leaves = NumberRange.new(8, 12),
		Mist = NumberRange.new(4, 6),
	},
	POOL = {
		Swamp = NumberRange.new(1, 1),
		Rim = NumberRange.new(1, 1),
		Bubbles = NumberRange.new(5, 8),
		Mist = NumberRange.new(1, 2),
	},
	POOL_EVERY = 1.0,
	BOSS_BITE = { Core = NumberRange.new(1, 1), Spray = NumberRange.new(8, 12), Drops = NumberRange.new(6, 9) },
})

type THooked = {
	Id: number,
	From: CFrame,
	Spot: Vector3,
	Out: Vector3,
	Root: BasePart?,
}

type TMouth = { Model: Model, Root: Bone, RootRest: CFrame, Animator: Animator?, Track: AnimationTrack? }

type TBite = {
	CasterId: number,
	Center: Vector3,
	Radius: number,
	PoolSeconds: number,
	Yaw: number,
	Hooked: { THooked },
	Bosses: { number },
	Claws: { BasePart },
	ClawFrames: { CFrame },
	Mouth: TMouth?,
	At: number,
	Beat: number,
	PoolAt: number,
	-- When (in the bite's own time) the swamp's bubbling is next played.
	SwampAt: number,
	IsReleased: boolean,
	-- How far up the mouth and claws were last written, and the time scale its clip was last given.
	Rise: number,
	Scale: number,
}

local bites: { TBite } = {}
local spareMouths: { TMouth } = {}
local spareCrooks: { BasePart } = {}
local spareClaws: { BasePart } = {}
local pivots: { [string]: CFrame } = {}
local biteClip: Animation? = nil
local random = Random.new()

local function cue(name: string, at: Vector3)
	local hook = biteFx.OnCue
	if hook then hook(name, at) end
end

local function shake(at: Vector3, strength: number, seconds: number)
	local hook = biteFx.OnShake
	if hook then hook(at, strength, seconds) end
end

local function bog(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	return if models then models:FindFirstChild("Bog") else nil
end

-- A root of look `name` (RootCrook, RootClaw) from its pool or a new copy, and its pivot in its part.
local function takeRoot(name: string, spares: { BasePart }): (BasePart?, CFrame)
	local spare = table.remove(spares)
	if spare then return spare, pivots[name] or CFrame.identity end
	local folder = bog()
	local model = if folder then folder:FindFirstChild(name) else nil
	local part = if model then model:FindFirstChildWhichIsA("MeshPart") else nil
	if not part then return nil, CFrame.identity end
	local made = part:Clone()
	local pivot = made:FindFirstChild("Pivot")
	pivots[name] = if pivot and pivot:IsA("Attachment") then pivot.CFrame else CFrame.identity
	made.CFrame = PARKED
	made.Parent = bogFx.Folder()
	return made, pivots[name]
end

local function putBack(part: BasePart?, spares: { BasePart })
	if not part then return end
	part.CFrame = PARKED
	spares[#spares + 1] = part
end

local function takeMouth(): TMouth?
	local spare = table.remove(spareMouths)
	if spare then return spare end
	local folder = bog()
	local template = if folder then folder:FindFirstChild("BiteHead") else nil
	if not template or not template:IsA("Model") then return nil end
	local model = template:Clone()
	-- grown once as it is made, never again (its bones grow with it: checked in Studio, 2026-12-08)
	model:ScaleTo(BITE.SCALE)
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
	local root = if mesh then mesh:FindFirstChild("Root") else nil
	if not root or not root:IsA("Bone") then
		model:Destroy()
		return nil
	end
	model:PivotTo(PARKED)
	model.Parent = bogFx.Folder()
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	local mouth: TMouth = { Model = model, Root = root, RootRest = root.CFrame, Animator = animator, Track = nil }
	local clip = biteFx.Clip or biteClip
	if not clip then
		local made = Instance.new("Animation")
		made.AnimationId = `rbxassetid://{BogCore.CLIPS.HeadBite}`
		biteClip = made
		clip = made
	end
	if animator and clip then
		local track = animator:LoadAnimation(clip)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		mouth.Track = track
	end
	return mouth
end

local function putMouth(mouth: TMouth?)
	if not mouth then return end
	if mouth.Track and mouth.Track.IsPlaying then mouth.Track:Stop(0) end
	mouth.Root.CFrame = mouth.RootRest
	mouth.Model:PivotTo(PARKED)
	if #spareMouths >= Tune.MOUTHS then
		mouth.Model:Destroy()
		return
	end
	spareMouths[#spareMouths + 1] = mouth
end

-- Where hooked body `hooked` is drawn `t` seconds into its bite: dragged along its way into its knot place, then sunk
-- into the jaws as they shut.
local function heldFrame(hooked: THooked, t: number): CFrame
	local share = BogCore.DragShare(t)
	local at = hooked.From.Position:Lerp(hooked.Spot, share)
	local swallow = math.clamp((t - BITE.SNAP) / Tune.SWALLOW_IN, 0, 1)
	return CFrame.new(at - UP * Tune.SWALLOW * swallow) * hooked.From.Rotation
end

-- A bite heard: `casterId`'s, its knot at `center` (on the floor), reaching `radius`, its swamp lasting `poolSeconds`,
-- the bodies `ids` hooked in the order of their knot places and the bosses `bossIds` it bites.
function biteFx.Cast(
	casterId: number,
	center: Vector3,
	radius: number,
	poolSeconds: number,
	ids: { number },
	bossIds: { number },
	casterAt: Vector3?
)
	local getFrame = biteFx.GetCFrame
	local camera = bogFx.Eye()
	-- the jaws close from the caster's left and right as they look at it
	local toward = ((center - (casterAt or camera)) * FLAT)
	local yaw = if toward.Magnitude > 0.5
		then math.atan2(toward.X, toward.Z) + math.pi / 2
		else random:NextNumber(0, 2 * math.pi)
	local bite: TBite = {
		CasterId = casterId,
		Center = center,
		Radius = radius,
		PoolSeconds = poolSeconds,
		Yaw = yaw,
		Hooked = {},
		Bosses = bossIds,
		Claws = {},
		ClawFrames = {},
		Mouth = nil,
		At = os.clock(),
		Beat = 0,
		PoolAt = math.huge,
		SwampAt = math.huge,
		IsReleased = false,
		Rise = -1,
		Scale = 1,
	}

	for index, id in ids do
		local frame = if getFrame then getFrame(id) else nil
		if not frame then continue end
		local flat = (frame.Position - center) * FLAT
		local out = if flat.Magnitude > 0.2 then flat.Unit else Vector3.new(math.cos(index), 0, math.sin(index))
		local spot = BogCore.KnotSpot(center, index)
		local hooked: THooked =
			{ Id = id, From = frame, Spot = Vector3.new(spot.X, frame.Position.Y, spot.Z), Out = out, Root = nil }
		if #bite.Hooked < Tune.ROOTS then
			hooked.Root = (takeRoot("RootCrook", spareCrooks))
			bogFx.Later("RootBurst", Tune.ROOT_BURST, frame.Position - out * Tune.ROOT_BACK, UP, 1, Tune.ROOT_AT)
		end
		bite.Hooked[#bite.Hooked + 1] = hooked
		local drive = biteFx.Drive
		if drive then
			drive(id, function()
				return heldFrame(hooked, (os.clock() - bite.At) * TimeCore.TimeScale)
			end)
		end
		-- the furrow: slabs torn up along its way as the drag passes them
		local length = (hooked.Spot - frame.Position).Magnitude
		local steps = math.floor(length / Tune.FURROW)
		for step = 1, steps do
			local share = step / (steps + 1)
			local delay = BITE.HOOK + (BITE.DRAG_END - BITE.HOOK) * math.sqrt(share)
			bogFx.Slab(frame.Position:Lerp(hooked.Spot, share), out, delay, Tune.FURROW_HOLD)
		end
	end

	-- the crack round its reach
	local floor = bogFx.Floor(center)
	for index = 1, Tune.CRACK_SLABS do
		local turn = (index + random:NextNumber(-0.3, 0.3)) / Tune.CRACK_SLABS * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local at = floor + out * radius * random:NextNumber(0.85, 1)
		bogFx.Slab(at, out, index * 0.012, 1.6)
		bogFx.Later("Crack", Tune.CRACK, at + UP * 0.3, UP, 1, index * 0.012)
	end
	bogFx.Burst("Crack", Tune.CRACK, floor + UP * 0.3, UP, 1.5)
	bogFx.Flash(floor, 0.5)
	cue("BiteCrack", floor)
	shake(floor, 0.25, 0.25)
	bites[#bites + 1] = bite
end

-- Its beats, each once: 1 the claws and jaws come up, 2 the snap, 3 and 4 the chews, 5 the spit.
local BEATS = { BITE.RISE_FROM, BITE.SNAP, BITE.CHEW1, BITE.CHEW2, BITE.SPIT }

local function beat(bite: TBite, index: number)
	local center = bite.Center
	if index == 1 then
		bite.Mouth = takeMouth()
		local mouth = bite.Mouth
		if mouth then
			local turned = CFrame.Angles(0, bite.Yaw, 0)
			local hinge = turned * (BITE.HINGE * BITE.SCALE)
			mouth.Model:PivotTo(CFrame.new(center + UP * BITE.HINGE_HIGH - hinge) * turned)
			mouth.Root.CFrame = mouth.RootRest * CFrame.new(0, -BITE.SUNK, 0)
			if mouth.Track then
				mouth.Track:Play(0, 1, TimeCore.TimeScale)
				mouth.Track.TimePosition = BITE.RISE_FROM
			end
		end
		for claw = 1, Tune.CLAWS do
			local part, pivot = takeRoot("RootClaw", spareClaws)
			if not part then break end
			local turn = (claw + random:NextNumber(-0.25, 0.25)) / Tune.CLAWS * 2 * math.pi
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local at = center + out * Tune.CLAW_RING * random:NextNumber(0.9, 1.1)
			-- its talon curls in over the knot: its +Z toward the middle
			local frame = CFrame.new(at) * CFrame.Angles(0, math.atan2(-out.X, -out.Z), 0) * pivot:Inverse()
			bite.Claws[#bite.Claws + 1] = part
			bite.ClawFrames[#bite.ClawFrames + 1] = frame
			part.CFrame = frame - UP * Tune.CLAW_UNDER
			bogFx.Later("RootBurst", Tune.ROOT_BURST, at, UP, 1, 0)
		end
		cue("BiteRise", center)
		shake(center, 0.3, 0.35)
	elseif index == 2 then
		local knot = center + UP * BITE.KNOT_HIGH
		bogFx.Burst("Snap", Tune.SNAP, knot, UP, 1.25)
		bogFx.Shock(center, 9)
		bogFx.Crater(center, 6, 1.6)
		bogFx.Bricks(center, 8)
		bogFx.Flash(knot, 1.6, bogFx.HOT, 0.55)
		sinks.Add(center, 6.5, BITE.SPIT - BITE.SNAP)
		cue("BiteSnap", knot)
		shake(center, 0.75, 0.35)
		local chestOf = biteFx.BodyChest
		for _, id in bite.Bosses do
			local chest = if chestOf then chestOf(id) else nil
			if chest then bogFx.Burst("Snap", Tune.BOSS_BITE, chest, UP, 0.75) end
		end
	elseif index == 3 or index == 4 then
		local top = center + UP * (BITE.TOP * 0.8)
		bogFx.Burst("Chew", Tune.CHEW, top, UP, 1)
		cue("BiteChew", top)
		shake(center, 0.3, 0.15)
	elseif index == 5 then
		local mid = center + UP * (BITE.TOP * 0.55)
		bogFx.Burst("SpitOut", Tune.SPIT_OUT, mid, UP, 1.25)
		bogFx.Shock(center, 7)
		cue("BiteSpit", mid)
		cue("BiteSwamp", center)
		bite.SwampAt = BITE.SPIT + Tune.SWAMP_EVERY
		shake(center, 0.45, 0.25)
		bite.IsReleased = true
		local drive = biteFx.Drive
		for _, hooked in bite.Hooked do
			if drive then drive(hooked.Id, nil) end
		end
		bite.PoolAt = os.clock()
	end
end

-- The roots this frame: each screwed up out of the floor beside its body, carried with it along the drag, sunk as the
-- jaws come and put back once under.
local function stepRoots(bite: TBite, t: number)
	local unpivot = (pivots.RootCrook or CFrame.identity):Inverse()
	local getFrame = biteFx.GetCFrame
	for _, hooked in bite.Hooked do
		local root = hooked.Root
		if not root then continue end
		local rise = math.clamp((t - Tune.ROOT_AT) / Tune.ROOT_RISE, 0, 1)
		if rise <= 0 then continue end
		local sink = math.clamp((t - BITE.DRAG_END) / Tune.ROOT_SINK, 0, 1)
		if sink >= 1 then
			hooked.Root = nil
			putBack(root, spareCrooks)
			continue
		end
		local eased = rise * rise * (3 - 2 * rise)
		-- where the body is drawn (dragged in a match; the range's dummies are never carried, and their root stays on
		-- them)
		local drawn = if getFrame then getFrame(hooked.Id) else nil
		local body = if drawn then drawn.Position else heldFrame(hooked, t).Position
		local foot = Vector3.new(body.X, hooked.From.Position.Y, body.Z) - hooked.Out * Tune.ROOT_BACK
		local under = Tune.ROOT_UNDER * ((1 - eased) + sink * sink)
		local frame = CFrame.new(foot - UP * under)
			* CFrame.Angles(0, math.atan2(hooked.Out.X, hooked.Out.Z) - Tune.ROOT_TURN * (1 - eased), 0)
		root.CFrame = frame * unpivot
	end
end

-- The claws and the mouth out of the floor by its rise, written only while it moves.
local function stepRise(bite: TBite, t: number)
	local rise = math.min(BogCore.MouthRise(t), 1.1)
	if rise == bite.Rise then return end
	bite.Rise = rise
	local claw = Tune.CLAW_UNDER * (1 - math.min(rise, 1))
	for index, part in bite.Claws do
		part.CFrame = bite.ClawFrames[index] - UP * claw
	end
	local mouth = bite.Mouth
	if mouth then mouth.Root.CFrame = mouth.RootRest * CFrame.new(0, -BITE.SUNK * (1 - rise), 0) end
end

local function finish(index: number)
	local bite = bites[index]
	table.remove(bites, index)
	putMouth(bite.Mouth)
	bite.Mouth = nil
	for _, claw in bite.Claws do
		putBack(claw, spareClaws)
	end
	for _, hooked in bite.Hooked do
		putBack(hooked.Root, spareCrooks)
		hooked.Root = nil
	end
	if not bite.IsReleased then
		local drive = biteFx.Drive
		for _, hooked in bite.Hooked do
			if drive then drive(hooked.Id, nil) end
		end
	end
end

-- Once a frame, after bogFx's step (its kinds call this).
function biteFx.Step()
	local now = os.clock()
	local scale = TimeCore.TimeScale
	for index = #bites, 1, -1 do
		local bite = bites[index]
		local t = (now - bite.At) * scale
		while bite.Beat < #BEATS and t >= BEATS[bite.Beat + 1] do
			bite.Beat += 1
			beat(bite, bite.Beat)
		end
		stepRoots(bite, t)
		stepRise(bite, t)
		local mouth = bite.Mouth
		if mouth then
			local track = mouth.Track
			if track and track.IsPlaying and scale ~= bite.Scale then track:AdjustSpeed(scale) end
			if t >= BITE.OVER then
				putMouth(mouth)
				bite.Mouth = nil
				for _, claw in bite.Claws do
					putBack(claw, spareClaws)
				end
				table.clear(bite.Claws)
			end
		end
		bite.Scale = scale
		if now >= bite.PoolAt then
			bite.PoolAt = now + Tune.POOL_EVERY
			bogFx.Burst("Pool", Tune.POOL, bite.Center + UP * 0.05, UP, bogFx.Sized(BITE.POOL_RADIUS / 8))
		end
		if t >= bite.SwampAt then
			bite.SwampAt += Tune.SWAMP_EVERY
			if BITE.SPIT + bite.PoolSeconds - t >= Tune.SWAMP_LEFT then cue("BiteSwamp", bite.Center) end
		end
		if t >= BITE.OVER and t >= BITE.SPIT + bite.PoolSeconds then finish(index) end
	end
end

-- Every bite gone at once (its bodies given back).
function biteFx.Clear()
	for index = #bites, 1, -1 do
		finish(index)
	end
end

return biteFx
