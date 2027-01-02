-- A boss kit's effect templates as they are thrown (trexFx, spiderFx): each template (one Attachment of named
-- ParticleEmitters under the kit's folder) cloned under Workspace.Terrain, moved to a burst and emitted there.
-- Two engine facts are kept here so no kit has to remember them:
--   An emitter moved and fired twice in one frame draws only one of the bursts (VFX.md 6), and ror and ree do not
--   show it. So a template is as many copies as one frame asks of it: every Place hands out the next copy that frame
--   has not thrown from, and EndFrame gives them all back. Never keep what Place returned past the frame.
--   A boss's intro holds the match at time scale 0 and its effects play through it, so a kit's copies run on the
--   scale its owner gives each frame (SetTimeScale), not the match's (burstLayers.Clone's do).
-- A kit can be painted (SetPaint: a worn piece's trick in its glow's painted colour, fxPaint): its painted copies are
-- their own, apart from the plain ones the boss throws, so a paint never reaches the boss.
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
-- (Siblings alone: the shop's cards run copies of this beside a stand-in of fxBudget, and nothing else.)
local fxBudget = require(script.Parent.fxBudget)
local fxPaint = require(script.Parent.fxPaint)

local kitLayers = {}

export type TLayers = burstLayers.TLayers
type TLife = { Seconds: number, FreeAt: number }
export type TKit = {
	-- The kit's folder in the place; nil until its owner has found it whole.
	Templates: Instance?,
	-- The layers lying on the floor, grown by a copy's size itself; the rest are thrown that much faster.
	FloorSized: { [string]: boolean },
	-- Each template's copies, and how many this frame has taken: by template name, and name with size for a grown one.
	Copies: { [string]: { TLayers } },
	Turns: { [string]: number },
	-- Every emitter of the kit and its authored TimeScale, which the owner's scale is laid over.
	AuthoredScales: { [ParticleEmitter]: number },
	TimeScale: number,
	-- For a kit thrown all round the player at once (KeepApart): how long each copy's particles live, and when the last
	-- of them are gone, on the kit's own clock (clockOf). Nil: a copy is free again the next frame.
	Lives: { [TLayers]: TLife }?,
	-- That clock as TimeScale was last changed, and the os.clock it was changed at.
	Clock: number,
	ClockAt: number,
	-- What the copies handed out now are painted (nil: their own colours). Set round a call and put back after it.
	Paint: fxPaint.TPaint?,
}

-- The most copies of one template thrown from different places in one frame; past it two bursts share a copy and one
-- of them is lost.
local COPIES = 24
-- A sized copy is made in steps of a twenty-fifth of its size, so a burst of another size a hair off takes the copy that is
-- there: sizes are picked at random or worked out of a radius, and with a copy for each exact one no copy was ever used
-- again (the guitar's jets cloned two templates a jet, a whole match long: 7 ms of the A13's in a fight, 2026-12-30).
local SIZE_STEP = math.log(1.04)
-- Below high graphics in steps three times as far apart, so at most 6% off: what grows as it goes (the Giant Slime, a shark's
-- dive) asked for another copy at every size, a millisecond each on the A13 (116 of them in 3 s of the Shark Launcher, 2027-01-01).
local COARSE = 3
local UP = Vector3.yAxis

-- Every kit made, for ClearAll.
local kits: { TKit } = {}

function kitLayers.New(floorSized: { [string]: boolean }): TKit
	local kit = {
		Templates = nil,
		FloorSized = floorSized,
		Copies = {},
		Turns = {},
		AuthoredScales = {},
		TimeScale = 1,
		Lives = nil,
		Clock = 0,
		ClockAt = os.clock(),
		Paint = nil,
	}
	table.insert(kits, kit)
	return kit
end

-- No copy of `kit` is thrown again while anything it threw is alive: an emitter out of the camera's view stops ageing
-- its particles, so one moved from a burst in view to one behind the player leaves the first hanging in the air.
function kitLayers.KeepApart(kit: TKit)
	kit.Lives = {}
end

-- Every kit's particles gone (a run starting over: TimeController).
function kitLayers.ClearAll()
	for _, kit in kits do
		for emitter in kit.AuthoredScales do
			emitter:Clear()
		end
	end
end

-- Paints the copies the kit hands out from now on (nil: their own colours); returns the paint it had, to put back.
function kitLayers.SetPaint(kit: TKit, paint: fxPaint.TPaint?): fxPaint.TPaint?
	local was = kit.Paint
	kit.Paint = paint
	return was
end

-- Runs `run` with the copies the kit hands out painted `paint` (nil: their own colours), the kit's own paint put back
-- after it, even when it throws.
function kitLayers.Painted(kit: TKit, paint: fxPaint.TPaint?, run: () -> ())
	local was = kitLayers.SetPaint(kit, paint)
	local ok, problem = pcall(run)
	kit.Paint = was
	if not ok then error(problem, 0) end
end

-- `run` as a beat for later (fxLater) that keeps the paint the kit has now.
function kitLayers.Carried(kit: TKit, run: () -> ()): () -> ()
	local paint = kit.Paint
	if not paint then return run end
	return function()
		local was = kitLayers.SetPaint(kit, paint)
		run()
		kit.Paint = was
	end
end

-- `at` with +Y along `up` (any turn round it).
function kitLayers.Aimed(at: Vector3, up: Vector3): CFrame
	local y = if up.Magnitude > 1e-4 then up.Unit else UP
	local side = if math.abs(y.Y) < 0.95 then UP else Vector3.xAxis
	local x = y:Cross(side).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

-- A copy of `template` that is its caller's own, never handed out by Place: for light held on one spot over many
-- frames (an eye socket). `size` grows or shrinks it: the layers lying on the floor by `size`, the rest thrown `size`
-- times as fast (the square root of it as big), so a stamp twice the size reaches twice as far.
function kitLayers.CopyOf(kit: TKit, template: Instance, size: number?): TLayers
	local attachment = template:Clone() :: Attachment
	local emitters = {}
	local floorSized = kit.FloorSized
	for _, child in attachment:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		emitters[child.Name] = child
		kit.AuthoredScales[child] = child.TimeScale
		child.TimeScale = child.TimeScale * kit.TimeScale
		if not size or size == 1 then continue end
		local isOnFloor = floorSized[child.Name]
		local grow = if isOnFloor then size else math.sqrt(size)
		local keys = {}
		for i, key in child.Size.Keypoints do
			keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * grow, key.Envelope * grow)
		end
		child.Size = NumberSequence.new(keys)
		if not isOnFloor then child.Speed = NumberRange.new(child.Speed.Min * size, child.Speed.Max * size) end
	end
	if kit.Paint then fxPaint.Apply(attachment, kit.Paint) end
	attachment.Parent = Workspace.Terrain
	return { Attachment = attachment, Emitters = emitters }
end

-- The seconds `kit`'s particles in view have aged since it was made, a pause or a slow motion counted as they feel it.
local function clockOf(kit: TKit): number
	return kit.Clock + (os.clock() - kit.ClockAt) * kit.TimeScale
end

-- KeepApart's copy: one whose particles have had their time, else a new one, else (COPIES of them out) the first that
-- will be free. Any it threw out of view have not aged, so they are cleared before it moves away from them.
local function takeFree(kit: TKit, lives: { [TLayers]: TLife }, list: { TLayers }, name: string, size: number?): TLayers
	local now = clockOf(kit)
	local soonest: TLayers? = nil
	for _, copy in list do
		if not soonest or lives[copy].FreeAt < lives[soonest].FreeAt then soonest = copy end
	end
	local found = soonest
	if not found or (lives[found].FreeAt > now and #list < COPIES) then
		found = kitLayers.CopyOf(kit, (kit.Templates :: Instance):FindFirstChild(name) :: Instance, size)
		local seconds = 0
		for _, emitter in found.Emitters do
			seconds = math.max(seconds, emitter.Lifetime.Max)
		end
		lives[found] = { Seconds = seconds, FreeAt = 0 }
		list[#list + 1] = found
	else
		for _, emitter in found.Emitters do
			emitter:Clear()
		end
	end
	lives[found].FreeAt = now + lives[found].Seconds
	return found
end

-- The next copy of template `name` (grown to `size`) this frame has not thrown from, made the first time a frame
-- needs that many.
local function take(kit: TKit, key: string, name: string, size: number?): TLayers
	local list = kit.Copies[key]
	if not list then
		list = {}
		kit.Copies[key] = list
	end
	if kit.Lives then return takeFree(kit, kit.Lives, list, name, size) end
	local index = (kit.Turns[key] or 0) + 1
	kit.Turns[key] = index
	local found = list[index]
	if found then return found end
	if index > COPIES then return list[(index - 1) % COPIES + 1] end

	found = kitLayers.CopyOf(kit, (kit.Templates :: Instance):FindFirstChild(name) :: Instance, size)
	list[index] = found
	return found
end

-- A copy of template `name` put at `at` (its +Y along `up`), to emit from now: this frame's own, so a second Place of
-- the same template this frame draws too.
function kitLayers.Place(kit: TKit, name: string, at: Vector3, up: Vector3?): TLayers
	local paint = kit.Paint
	local found = if paint then take(kit, `{name}@{paint.Key}`, name, nil) else take(kit, name, name, nil)
	found.Attachment.CFrame = if up then kitLayers.Aimed(at, up) else CFrame.new(at)
	return found
end

-- Place of a copy grown to `size`.
function kitLayers.PlaceSized(kit: TKit, name: string, size: number, at: Vector3, up: Vector3?): TLayers
	local paint = kit.Paint
	local step = math.round(math.log(math.max(size, 0.01)) / SIZE_STEP)
	if fxBudget.Share() < 1 then step = math.round(step / COARSE) * COARSE end
	local key = if step == 0 then name else `{name}{step}`
	local grown = if step == 0 then nil else math.exp(step * SIZE_STEP)
	local found = take(kit, if paint then `{key}@{paint.Key}` else key, name, grown)
	found.Attachment.CFrame = if up then kitLayers.Aimed(at, up) else CFrame.new(at)
	return found
end

-- Runs every copy's particles at `scale` (0 holds them where they are; an emitter runs no faster than 1). Written
-- only when it changes.
function kitLayers.SetTimeScale(kit: TKit, scale: number)
	local clamped = math.clamp(scale, 0, 1)
	if clamped == kit.TimeScale then return end
	kit.Clock, kit.ClockAt = clockOf(kit), os.clock()
	kit.TimeScale = clamped
	for emitter, authored in kit.AuthoredScales do
		emitter.TimeScale = authored * clamped
	end
end

-- The frame's last throw is behind it: every copy is free for the next. Called once a frame, after everything the
-- kit emits that frame.
function kitLayers.EndFrame(kit: TKit)
	table.clear(kit.Turns)
end

return kitLayers
