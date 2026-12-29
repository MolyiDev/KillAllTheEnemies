-- Lava on the crystal giant's stone as he comes out of it: it lies on him where it would run (coreGiantRuns, walked down his own mesh), rides his
-- bones, drains from its top down, thins to strings, hangs from his edges and lets go in drops with a heavy head; and it cools as it goes, from
-- yellow through ember to dark. A run is Beams laid flat on the stone between Attachments that never move in the carriers of his bones, so a frame
-- places a carrier a bone and writes the few widths that changed; only what hangs and falls is placed by hand.
local Workspace = game:GetService("Workspace")
local coreGiantRuns = require(script.Parent.coreGiantRuns)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local coreGiantLava = {}

local UP = Vector3.yAxis
local numbers = creatureFx.Numbers

-- Assets/effects/core/giantfx/textures: lava lying on stone (repeats along it), and one drop on its string.
coreGiantLava.RUN = "rbxassetid://135105857242574"
coreGiantLava.DROP = "rbxassetid://108424722189546"
-- The same drop in the middle of a square, for a particle.
coreGiantLava.DRIP = "rbxassetid://106066888040556"

local Tune = table.freeze({
	-- How many runs at once on High, and how many of the drops are seen to hang: the rest are let go as particles.
	RUNS = 13,
	DROPS = 6,
	-- Its picture is this many studs long and carried down this fast.
	LONG = 7,
	SPEED = 1.1,
	-- It is all there in GROW seconds; its top is gone after TOP of its life, each point thinning over THIN seconds, nothing under LEAST wide.
	GROW = 0.1,
	TOP = 0.35,
	THIN = 0.5,
	LEAST = 0.09,
	-- Widths are written in steps of this.
	STEP = 0.05,
	-- A drop: hung on its edge for so long, let go this much longer than wide, its string drawn in at this rate, falling at this.
	HANGS = NumberRange.new(0.2, 0.42),
	HANG_LONG = NumberRange.new(1.1, 2.6),
	HEAD = NumberRange.new(0.55, 1.25),
	DRAWN_IN = 5,
	FALL = 72,
	-- Fallen for this long it is dark.
	COLD = 0.75,
})

-- What it is tinted by as it cools: as painted, deep ember, a dark skin. Never a plain red: a red drop reads as blood.
local COOL = table.freeze({
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(252, 222, 205),
	Color3.fromRGB(238, 184, 160),
	Color3.fromRGB(208, 148, 130),
	Color3.fromRGB(164, 112, 104),
	Color3.fromRGB(118, 80, 84),
	Color3.fromRGB(82, 60, 70),
	Color3.fromRGB(56, 45, 58),
})
local STAGES = #COOL
local PLAIN: { ColorSequence } = table.create(STAGES)
for stage, color in COOL do
	PLAIN[stage] = ColorSequence.new(color)
end

-- The same over a falling particle's life.
coreGiantLava.COOLING = ColorSequence.new({
	ColorSequenceKeypoint.new(0, COOL[1]),
	ColorSequenceKeypoint.new(0.45, COOL[3]),
	ColorSequenceKeypoint.new(0.8, COOL[5]),
	ColorSequenceKeypoint.new(1, COOL[7]),
})

type TPoint = { Bone: string, Offset: Vector3, Out: Vector3, Along: Vector3 }
type TRow = { Width: number, IsEdge: boolean, Points: { TPoint } }
type TRun = {
	Row: TRow,
	Beams: { Beam },
	-- Each point's width at its fullest, what was last written of it, and the run's colour.
	Full: { number },
	Written: { number },
	Stage: number,
	From: number,
	Seconds: number,
	IsOn: boolean,
	HangsAt: number,
}
type TDrop = {
	Beam: Beam,
	Top: Attachment,
	Foot: Attachment,
	IsOn: boolean,
	-- The run it hangs from until it lets go.
	Run: TRun?,
	From: number,
	Hangs: number,
	Long: number,
	Wide: number,
	Warm: number,
	At: Vector3,
	Speed: number,
	Drift: Vector3,
	Stage: number,
}

local boneOf: ((name: string) -> CFrame?)? = nil
local surfaceY = 0
local clock = 0
local random = Random.new()
local carriers: { [string]: Part } = {}
local carried: { string } = {}
local runs: { [TRow]: TRun } = {}
local drops: { TDrop } = {}
local onSplash: ((at: Vector3) -> ())? = nil
local onDrop: ((at: Vector3) -> ())? = nil
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}
local AWAY = CFrame.new(0, -400, 0)

-- The colour of lava `share` of the way cold.
function coreGiantLava.Cooled(share: number): ColorSequence
	return PLAIN[math.clamp(math.floor(share * STAGES) + 1, 1, STAGES)]
end

-- The way from a drop's head at `at` back along its string: `tail`, or as long as keeps its head round for an `eye` it comes at, which sees it
-- end on.
function coreGiantLava.Tail(at: Vector3, tail: Vector3, wide: number, eye: Vector3): Vector3
	local view = (at - eye).Unit
	local across = tail - view * tail:Dot(view)
	if across.Magnitude >= wide * 1.5 then return tail end
	return (if across.Magnitude > 0.05 then across.Unit else UP) * wide * 1.5
end

-- A Beam of it with `texture`.
function coreGiantLava.NewBeam(name: string, from: Attachment, to: Attachment, texture: string): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Texture = texture
	beam.LightEmission = 0.15
	beam.LightInfluence = 0
	beam.Brightness = 1.15
	beam.Transparency = numbers({ 0, 0, 1, 0 })
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return beam
end

local function carrierOf(bone: string): Part
	local carrier = carriers[bone]
	if carrier then return carrier end
	carrier = dinoFx.HiddenPart("CoreGiantLava", Vector3.one * 0.2)
	carrier.CFrame = AWAY
	carrier.Parent = Workspace.Terrain
	carriers[bone] = carrier
	table.insert(carried, bone)
	return carrier
end

local function buildRun(row: TRow): TRun
	local count = #row.Points
	local ends, full = table.create(count), table.create(count)
	for index, point in row.Points do
		local at = Instance.new("Attachment")
		-- A Beam that does not face the eye is as wide as its Attachment's Y.
		at.CFrame = CFrame.fromMatrix(point.Offset, point.Along, point.Out:Cross(point.Along))
		at.Parent = carrierOf(point.Bone)
		ends[index] = at
		-- Never one width: it bulges and necks, and gathers toward its end.
		full[index] = row.Width * random:NextNumber(0.5, 1.05) * (0.65 + 0.45 * (index - 1) / (count - 1))
	end
	local beams = table.create(count - 1)
	for index = 1, count - 1 do
		local beam = coreGiantLava.NewBeam("CoreGiantRun", ends[index], ends[index + 1], coreGiantLava.RUN)
		beam.FaceCamera = false
		beam.Segments = 4
		local long = 2
		if row.Points[index].Bone == row.Points[index + 1].Bone then
			long = (row.Points[index].Offset - row.Points[index + 1].Offset).Magnitude
		end
		beam.CurveSize0, beam.CurveSize1 = long / 3, long / 3
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength = Tune.LONG
		beam.TextureSpeed = Tune.SPEED
		beams[index] = beam
	end
	return {
		Row = row,
		Beams = beams,
		Full = full,
		Written = table.create(count, 0),
		Stage = 0,
		From = 0,
		Seconds = 0,
		IsOn = false,
		HangsAt = 0,
	}
end

local function buildDrop(): TDrop
	local top, foot = creatureFx.NewHost("CoreGiantDropTop"), creatureFx.NewHost("CoreGiantDrop")
	local beam = coreGiantLava.NewBeam("CoreGiantDrop", top, foot, coreGiantLava.DROP)
	beam.FaceCamera = true
	beam.Segments = 1
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	return {
		Beam = beam,
		Top = top,
		Foot = foot,
		IsOn = false,
		Run = nil,
		From = 0,
		Hangs = 0,
		Long = 0,
		Wide = 0,
		Warm = 0,
		At = Vector3.zero,
		Speed = 0,
		Drift = Vector3.zero,
		Stage = 0,
	}
end

-- Whose stone it runs down, how high the lava he stands in is, who is told where a drop goes into it, and who lets a drop go as a particle.
function coreGiantLava.SetBody(
	bones: (name: string) -> CFrame?,
	height: number,
	splash: (at: Vector3) -> (),
	drop: (at: Vector3) -> ()
)
	boneOf, surfaceY, onSplash, onDrop = bones, height, splash, drop
end

-- Lava runs off him for about `seconds`: `set` of coreGiantRuns ("Body", "Arm"), those of `bone` alone if one is given.
function coreGiantLava.Pour(set: string, seconds: number, bone: string?)
	local rows = (coreGiantRuns :: { [string]: { TRow } })[set]
	local left = math.ceil(Tune.RUNS * math.max(fxBudget.Share(), 0.35))
	for _, row in rows do
		if left <= 0 then return end
		if bone and row.Points[1].Bone ~= bone then continue end
		left -= 1
		local run = runs[row] or buildRun(row)
		runs[row] = run
		if run.IsOn then continue end
		run.IsOn = true
		run.From = clock + random:NextNumber(0, 0.16)
		-- The wide ones last: there is more of them.
		run.Seconds = seconds * random:NextNumber(0.75, 1.05) * (0.7 + 0.35 * math.min(row.Width, 1))
		run.HangsAt = run.From + random:NextNumber(0.05, 0.3)
	end
end

local function letHang(run: TRun)
	for slot = 1, math.ceil(Tune.DROPS * math.max(fxBudget.Share(), 0.35)) do
		local drop = drops[slot] or buildDrop()
		drops[slot] = drop
		if drop.IsOn then continue end
		drop.IsOn = true
		drop.Run = run
		drop.From = clock
		drop.Hangs = random:NextNumber(Tune.HANGS.Min, Tune.HANGS.Max)
		drop.Wide = random:NextNumber(Tune.HEAD.Min, 0.8) + math.min(run.Row.Width, 1.4) * 0.3
		drop.Long = drop.Wide * random:NextNumber(Tune.HANG_LONG.Min, Tune.HANG_LONG.Max)
		drop.Warm = (clock - run.From) / run.Seconds * 0.3
		drop.Stage = 0
		drop.Beam.Width0, drop.Beam.Width1 = drop.Wide, drop.Wide
		return
	end
	local point = run.Row.Points[#run.Row.Points]
	local bone = if boneOf then boneOf(point.Bone) else nil
	if bone and onDrop then onDrop(bone * point.Offset) end
end

local function endRun(run: TRun)
	run.IsOn = false
	for index, beam in run.Beams do
		beam.Enabled = false
		run.Written[index] = 0
	end
	run.Written[#run.Beams + 1] = 0
	run.Stage = 0
end

local function stepRun(run: TRun)
	local age = clock - run.From
	if age <= 0 then return end
	if age >= run.Seconds + Tune.THIN then
		endRun(run)
		return
	end
	local count = #run.Full
	local grown = math.min(age / Tune.GROW, 1)
	local hasChanged = false
	for index, full in run.Full do
		local share = (index - 1) / (count - 1)
		local over = run.Seconds * (Tune.TOP + (1 - Tune.TOP) * share)
		local left = math.clamp((over + Tune.THIN - age) / Tune.THIN, 0, 1)
		local wide = math.round(full * grown * left / Tune.STEP) * Tune.STEP
		if wide < Tune.LEAST then wide = 0 end
		if wide == run.Written[index] then continue end
		run.Written[index] = wide
		hasChanged = true
	end
	if hasChanged then
		for index, beam in run.Beams do
			local from, to = run.Written[index], run.Written[index + 1]
			beam.Width0, beam.Width1 = from, to
			beam.Enabled = from > 0 or to > 0
		end
	end
	local stage = math.clamp(math.floor(age / run.Seconds * 5) + 1, 1, 6)
	if stage ~= run.Stage then
		run.Stage = stage
		-- Coldest where it is thinnest, at its top.
		for index, beam in run.Beams do
			local above = 2 * (1 - (index - 1) / #run.Beams)
			local below = 2 * (1 - index / #run.Beams)
			beam.Color = ColorSequence.new(
				COOL[math.min(math.floor(stage + above + 0.5), STAGES)],
				COOL[math.min(math.floor(stage + below + 0.5), STAGES)]
			)
		end
	end
	if run.Row.IsEdge and clock >= run.HangsAt and age < run.Seconds then
		run.HangsAt = clock + random:NextNumber(0.22, 0.5)
		letHang(run)
	end
end

local function stepDrop(drop: TDrop, dt: number)
	local age = clock - drop.From
	local run = drop.Run
	local cold
	if run then
		local point = run.Row.Points[#run.Row.Points]
		local bone = if boneOf then boneOf(point.Bone) else nil
		local u = age / drop.Hangs
		if not bone then
			drop.IsOn = false
			drop.Beam.Enabled = false
			return
		end
		local at = bone * point.Offset
		-- Slow to gather, and then its own weight has it.
		local long = drop.Long * (0.3 + 0.7 * u * u)
		drop.Speed = if dt > 0 then (at.Y - drop.At.Y) / dt else 0
		drop.Drift = Vector3.new(at.X - drop.At.X, 0, at.Z - drop.At.Z) / math.max(dt, 1e-3)
		drop.At = at
		drop.Top.WorldPosition, drop.Foot.WorldPosition = at, at - UP * long
		cold = drop.Warm
		if u >= 1 then
			drop.Run = nil
			drop.From = clock
			-- It goes on as his rock was going, a little.
			drop.Speed = math.clamp(drop.Speed, -10, 14) * 0.5 - 1.4 * drop.Long / drop.Hangs
			drop.Drift = if drop.Drift.Magnitude > 9 then drop.Drift.Unit * 9 else drop.Drift
		end
		if u <= dt / drop.Hangs * 1.5 then
			drop.Speed, drop.Drift = 0, Vector3.zero
		end
	else
		drop.Speed -= Tune.FALL * dt
		drop.At += (drop.Drift + UP * drop.Speed) * dt
		-- Its string is drawn into its head, and the air draws it out again as it falls faster.
		local long = drop.Wide * 1.5
			+ (drop.Long - drop.Wide * 0.8) * math.exp(-Tune.DRAWN_IN * age)
			+ math.min(-drop.Speed * 0.012, 0.6)
		local foot = drop.At - UP * long
		if drop.At.Y - long * 0.5 <= surfaceY then
			drop.IsOn = false
			drop.Beam.Enabled = false
			if onSplash then onSplash(Vector3.new(foot.X, surfaceY + 0.2, foot.Z)) end
			return
		end
		drop.Top.WorldPosition, drop.Foot.WorldPosition = drop.At, foot
		cold = drop.Warm + age / Tune.COLD * 0.8
	end
	drop.Beam.Enabled = true
	local stage = math.clamp(math.floor(cold * STAGES) + 1, 1, STAGES)
	if stage ~= drop.Stage then
		drop.Stage = stage
		drop.Beam.Color = PLAIN[stage]
	end
end

-- What still runs is let drain; what hangs falls.
function coreGiantLava.LetGo()
	for _, run in runs do
		if run.IsOn then run.Seconds = math.min(run.Seconds, math.max(clock - run.From, 0.01)) end
	end
end

-- Built a piece a call ahead of the fight: true once it is.
function coreGiantLava.Warm(): boolean
	for _, rows in coreGiantRuns :: { [string]: { TRow } } do
		for _, row in rows do
			if runs[row] then continue end
			runs[row] = buildRun(row)
			return false
		end
	end
	if #drops < Tune.DROPS then
		table.insert(drops, buildDrop())
		return false
	end
	return true
end

local wasOn = false

-- Once a frame, `dt` of the enemies' time, after his bones are posed.
function coreGiantLava.Step(dt: number)
	clock += dt
	local isOn = false
	for _, run in runs do
		if not run.IsOn then continue end
		isOn = true
		stepRun(run)
	end
	for _, drop in drops do
		if drop.IsOn then stepDrop(drop, dt) end
	end
	if not isOn and not wasOn then return end
	wasOn = isOn
	table.clear(reusableParts)
	table.clear(reusableFrames)
	for index, bone in carried do
		reusableParts[index] = carriers[bone]
		reusableFrames[index] = (if isOn and boneOf then boneOf(bone) else nil) or AWAY
	end
	Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

return coreGiantLava
