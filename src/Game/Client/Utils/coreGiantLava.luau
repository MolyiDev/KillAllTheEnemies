-- Lava on the crystal giant's stone as he comes out of it: studded cubes of it ooze down him where it would run (coreGiantRuns, walked down his own
-- mesh), riding his bones, and pour off his edges in strings of cubes that fall back into the pool, thick at first and then single drops; a soft
-- warmth lies behind them. No Beam and no drawn drop: lava that leaves the lava is cubes (VFX.md 144). Each emitter rests on a carrier of its bone,
-- so a frame places a carrier a bone and nothing else; a run's rates are written in a few steps.
local Workspace = game:GetService("Workspace")
local coreGiantRuns = require(script.Parent.coreGiantRuns)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)

local coreGiantLava = {}

local Flame = houseFire.Flame
local numbers = creatureFx.Numbers

local Tune = table.freeze({
	-- How many runs at once on High.
	RUNS = 13,
	-- A second, at its fullest: the cubes that ooze at each point of a run, and those that fall off its edge.
	OOZES = 11,
	FALLS = 30,
	-- It thins over this last share of its time, in STEPS.
	THINS = 0.75,
	STEPS = 6,
	-- An edge goes on dripping this long after its run is over.
	DRIPS = 0.7,
	-- What oozed last is still on him after a run is over: his carriers go on with him for so long.
	LINGERS = 0.8,
	FALL = 66,
})

-- Lava that leaves the lava: past white already (a mass of it all white-hot is one pale ball), a dark skin on it before it is back. (Never an unlit red: that reads as blood.)
coreGiantLava.THROWN = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Yellow),
	ColorSequenceKeypoint.new(0.1, Flame.Amber),
	ColorSequenceKeypoint.new(0.27, Flame.Orange),
	ColorSequenceKeypoint.new(0.66, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.BurntDark),
})

type TPoint = { Bone: string, Offset: Vector3, Out: Vector3, Along: Vector3 }
type TRow = { Width: number, IsEdge: boolean, Points: { TPoint } }
type TRun = {
	Row: TRow,
	Oozes: { ParticleEmitter },
	Fall: ParticleEmitter,
	Heat: ParticleEmitter,
	Step: number,
	From: number,
	Seconds: number,
	IsOn: boolean,
}

local boneOf: ((name: string) -> CFrame?)? = nil
local clock = 0
local random = Random.new()
local runs: { [TRow]: TRun } = {}
local carriers: { [string]: Part } = {}
local carried: { string } = {}
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}
local AWAY = CFrame.new(0, -400, 0)
-- When the carriers may rest, and whether they do.
local restsAt = 0
local isAway = true

-- Cubes no two alike: `size` at their fullest, opening over their first frames (born whole, each is a flash).
function coreGiantLava.Sizes(size: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.3, size * 0.1),
		NumberSequenceKeypoint.new(0.1, size * 0.85, size * 0.35),
		NumberSequenceKeypoint.new(0.3, size, size * 0.42),
		NumberSequenceKeypoint.new(1, size * 0.55, size * 0.2),
	})
end

-- An emitter of thrown lava on `host`, going along its +Y within `spread` degrees and falling at `fall`.
function coreGiantLava.Cubes(name: string, host: Instance, size: number, spread: number, fall: number): ParticleEmitter
	local emitter = creatureFx.NewEmitter(name, creatureFx.SPRITES.BLOCK, host)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(spread, spread)
	emitter.Acceleration = Vector3.new(0, -fall, 0)
	emitter.Size = coreGiantLava.Sizes(size)
	emitter.Color = coreGiantLava.THROWN
	emitter.LightEmission = 0.4
	emitter.Brightness = 1.5
	return emitter
end

-- Their warmth: wide, without an edge, behind every cube. Hardly light added: added, orange on a bright sky is white.
function coreGiantLava.Warmth(name: string, host: Instance, size: number): ParticleEmitter
	local emitter = creatureFx.NewEmitter(name, creatureFx.SPRITES.SOFT, host)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Lifetime = NumberRange.new(0.35, 0.55)
	emitter.Speed = NumberRange.new(4, 12)
	emitter.Size = numbers({ 0, size * 0.6, 0.4, size, 1, size * 1.15 })
	emitter.Transparency = numbers({ 0, 1, 0.2, 0.72, 0.6, 0.8, 1, 1 })
	emitter.Color = creatureFx.Ramp(Flame.Amber, Flame.Orange, Flame.Red)
	emitter.LightEmission = 0.25
	emitter.ZOffset = -3
	return emitter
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
	local oozes = table.create(count)
	local cube = math.clamp(row.Width * 0.95, 0.7, 1.9)
	for index = 1, count - 1 do
		local point, after = row.Points[index], row.Points[index + 1]
		local at = Instance.new("Attachment")
		-- +Y the way it runs on the stone.
		at.CFrame = CFrame.fromMatrix(point.Offset, point.Along:Cross(point.Out), point.Along)
		at.Parent = carrierOf(point.Bone)
		local ooze = coreGiantLava.Cubes("Ooze", at, cube, 7, 0)
		ooze.LockedToPart = true
		local long = if point.Bone == after.Bone then (point.Offset - after.Offset).Magnitude else 2.5
		ooze.Lifetime = NumberRange.new(0.45, 0.7)
		ooze.Speed = NumberRange.new(long * 0.9, long * 1.7)
		ooze.ZOffset = 0.4
		oozes[index] = ooze
	end
	local last = row.Points[count]
	local edge = Instance.new("Attachment")
	edge.Position = last.Offset
	edge.Parent = carrierOf(last.Bone)
	local fall = coreGiantLava.Cubes("Fall", edge, cube * 0.9, 5, Tune.FALL)
	fall.EmissionDirection = Enum.NormalId.Bottom
	fall.Lifetime = NumberRange.new(0.75, 1)
	fall.Speed = NumberRange.new(0, 3)
	local heat = coreGiantLava.Warmth("Heat", edge, cube * 5)
	heat.LockedToPart = true
	heat.Speed = NumberRange.new(0)
	return { Row = row, Oozes = oozes, Fall = fall, Heat = heat, Step = 0, From = 0, Seconds = 0, IsOn = false }
end

local function setRate(emitter: ParticleEmitter, rate: number)
	emitter.Rate = rate * fxBudget.Share()
	emitter.Enabled = rate > 0
end

-- Whose stone it runs down.
function coreGiantLava.SetBody(bones: (name: string) -> CFrame?)
	boneOf = bones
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
		run.Step = 0
		run.From = clock + random:NextNumber(0, 0.16)
		-- The wide ones last: there is more of them.
		run.Seconds = seconds * random:NextNumber(0.75, 1.05) * (0.7 + 0.35 * math.min(row.Width, 1))
	end
end

local function stepRun(run: TRun)
	local age = clock - run.From
	if age <= 0 then return end
	local left = 1 - math.clamp((age / run.Seconds - 1 + Tune.THINS) / Tune.THINS, 0, 1)
	local isOver = age >= run.Seconds + Tune.DRIPS
	local step = if isOver then -1 else math.ceil(left * Tune.STEPS)
	if step == run.Step then return end
	run.Step = step
	local share = math.max(step, 0) / Tune.STEPS
	for index, ooze in run.Oozes do
		-- Its top is dry first.
		local from = 0.5 * (1 - index / #run.Oozes)
		setRate(ooze, Tune.OOZES * math.clamp((share - from) / (1 - from), 0, 1))
	end
	setRate(run.Heat, if share > 0.3 then 4 else 0)
	setRate(run.Fall, if isOver or not run.Row.IsEdge then 0 else math.max(Tune.FALLS * share * share, 3))
	if isOver then run.IsOn = false end
end

-- What still runs is let drain.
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
	return true
end

-- Once a frame, `dt` of the enemies' time, after his bones are posed.
function coreGiantLava.Step(dt: number)
	clock += dt
	for _, run in runs do
		if not run.IsOn then continue end
		restsAt = clock + Tune.LINGERS
		stepRun(run)
	end
	local isOn = clock < restsAt
	if not isOn and isAway then return end
	isAway = not isOn
	table.clear(reusableParts)
	table.clear(reusableFrames)
	for index, bone in carried do
		reusableParts[index] = carriers[bone]
		reusableFrames[index] = (if isOn and boneOf then boneOf(bone) else nil) or AWAY
	end
	Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

return coreGiantLava
