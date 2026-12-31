-- The Scythe's motion: meleeMotion plays its two tracks (keys on springs, the way home flowing), and what a scythe needs
-- besides is laid over it here: the Harvest turns the whole body once round under the sweep (Now.Spin) and in first
-- person the scythe, gone past the left edge, comes back round from behind on the right (AROUND); the fists lie under the
-- shaft where it runs along the arms, the Double Axe's way (axeMotion.FirstPersonArms); and the six cells of the blade,
-- each lit as its soul gets there. Pure: it owns no instance.
local meleeMotion = require(script.Parent.meleeMotion)

local scytheMotion = table.clone(meleeMotion :: any)

local Tune = table.freeze({
	FIST_DEEP = 0.2,
	CELLS = 6,
	-- A cell is told of as the sweep ends and lights this much later, as its souls get to it; a glow at the blade's rest,
	-- lit, and the flash as it lights (EmissiveStrength), which dies away in FLASH_SECONDS while the cell swells to
	-- SWELL of its thickness and settles.
	LIGHTS_AFTER = 0.27,
	LIT = 1.5,
	FLASH = 5,
	FLASH_SECONDS = 0.16,
	SWELL = 1.9,
	-- Full, all of them beat like a slow heart, this much brighter, this many times a second.
	BEAT = 1.3,
	BEAT_RATE = 1.6,
	-- A light is written in steps of this, never every frame.
	STEP = 0.1,
	-- The Harvest: the body turns once round from SPIN_FROM to SPIN_TO seconds after the press (the edge's own times), a
	-- little before and after them; in first person the scythe is let go behind the left edge at AROUND_AT and comes from
	-- behind the right one.
	SPIN_FROM = 0.3,
	SPIN_TO = 0.7,
	AROUND_AT = 0.56,
	-- In first person a sweep to the right goes by RightOver unless the scythe hangs on the left, pointing over OVER_YAW degrees that way.
	OVER_YAW = 30,
	-- First person: how much in line shaft and forearm are (their cosine) when the fist starts to go beside it and how much
	-- more until it lies there whole, FIST_BESIDE off (half an arm and half the shaft's collars, and a hair), leaning to its own side by
	-- OUTSIDE; from a sine of CROSSES up it goes square to both.
	IN_LINE_FROM = 0.2,
	IN_LINE_OVER = 0.24,
	FIST_BESIDE = 0.37,
	OUTSIDE = 0.35,
	CROSSES = 0.35,
})
scytheMotion.Tune = Tune

function scytheMotion.New(spec: any): any
	local state = meleeMotion.New(spec) :: any
	state.Now.Spin = 0
	state.Cells = 0
	state.ToldAt = {}
	state.SpinAt = -math.huge
	state.Pieces = {}
	for index = 1, Tune.CELLS do
		state.ToldAt[index] = math.huge
		state.Pieces[`Charge{index}`] = { IsShown = false, Glow = Tune.LIT, Stretch = Vector3.one }
	end
	return state
end

-- The rule's word: `cells` of the blade are lit from now on.
function scytheMotion.Told(state: any, _code: number, cells: number)
	for index = state.Cells + 1, cells do
		state.ToldAt[index] = state.Clock + Tune.LIGHTS_AFTER
	end
	for index = cells + 1, Tune.CELLS do
		state.ToldAt[index] = math.huge
	end
	state.Cells = cells
end

-- When cell `index` lights (or lit), on the motion's clock.
function scytheMotion.LightsAt(state: any, index: number): number
	return state.ToldAt[index]
end

function scytheMotion.Swing(state: any, kind: string, interval: number)
	if kind == "Harvest" then state.SpinAt = state.Clock end
	state.Interval = interval
	local seen = state.Drawn
	if kind == "Right" and seen and seen.Yaw < Tune.OVER_YAW then kind = "RightOver" end
	meleeMotion.Swing(state, kind, interval)
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

function scytheMotion.Step(state: any, dt: number, isClose: boolean, _speed: number?)
	-- First person's own half turn: out of the view on the left, back into it from the right.
	if state.Kind == "Harvest" and state.Clock + dt - state.SwingAt >= Tune.AROUND_AT then
		local behind = state.Spec.Behind
		meleeMotion.Swing(state, "Around", state.Interval)
		for _, pose in { state.View, state.ViewFrom, state.Drawn or {} } do
			for name, value in behind do
				pose[name] = value
			end
		end
		table.clear(state.ViewSpeedFrom)
		table.clear(state.DrawnSpeed)
	end
	meleeMotion.Step(state, dt, isClose)

	local since = state.Clock - state.SpinAt
	local turned = math.clamp((since - Tune.SPIN_FROM) / (Tune.SPIN_TO - Tune.SPIN_FROM), 0, 1)
	state.Now.Spin = if turned >= 1 then 0 else smooth(turned) * 2 * math.pi

	local clock = state.Clock
	local isFull = state.Cells >= Tune.CELLS and clock >= state.ToldAt[Tune.CELLS]
	local beat = if isFull then Tune.BEAT * (0.5 + 0.5 * math.sin(clock * Tune.BEAT_RATE * 2 * math.pi)) ^ 3 else 0
	for index = 1, Tune.CELLS do
		local piece = state.Pieces[`Charge{index}`]
		local age = clock - state.ToldAt[index]
		piece.IsShown = age >= 0
		if age < 0 then continue end
		local flash = math.exp(-age / Tune.FLASH_SECONDS)
		piece.Glow = math.round((Tune.LIT + beat + Tune.FLASH * flash) / Tune.STEP) * Tune.STEP
		piece.Stretch = if flash > 0.02 then Vector3.new(1, 1, 1 + (Tune.SWELL - 1) * flash) else Vector3.one
	end
end

-- Third person's two arms (torso space): each closes on the shaft FIST_DEEP further up itself than meleeMotion's, so the
-- shaft goes through the middle of the fist and out by its sides, never out through the hand's end.
function scytheMotion.ArmFrames(state: any): (CFrame, CFrame)
	local function frame(side: number, hand: Vector3): CFrame
		local way = hand - Vector3.new(side, 0.5, 0)
		return (meleeMotion.ArmFrame(side, hand + way.Unit * Tune.FIST_DEEP))
	end
	local apart = state.Spec.Apart
	return frame(1, state.Now.Hand), frame(-1, meleeMotion.Held(state) * Vector3.new(0, 0, apart + state.Now.Left))
end

-- One fist's place off the shaft (the held frame's space): through it where the arm comes square to it; where the two run
-- together the arm lies beside the shaft on the side away from the eye, square to them both, so neither is in the other.
local function beside(held: CFrame, at: Vector3, elbow: Vector3, outside: number): Vector3
	local arm = held:PointToObjectSpace(elbow) - at
	local way = arm.Unit
	local share = math.clamp((math.abs(way.Z) - Tune.IN_LINE_FROM) / Tune.IN_LINE_OVER, 0, 1)
	if share <= 0 then return at end
	local across = Vector3.new(way.X, way.Y, 0)
	local away = -held:PointToObjectSpace(Vector3.zero) * Vector3.new(1, 1, 0)
	away = if away.Magnitude > 1e-3 then away.Unit else -Vector3.yAxis
	local side = away + held:VectorToObjectSpace(Vector3.xAxis * outside) * Vector3.new(1, 1, 0) * Tune.OUTSIDE
	local crossing = across.Magnitude
	if crossing > 1e-3 then
		local along = across / crossing
		side -= along * side:Dot(along) * math.min(crossing / Tune.CROSSES, 1)
	end
	if side.Magnitude < 1e-3 then return at end
	return at + side.Unit * (Tune.FIST_BESIDE * share)
end

-- Every fist's place in first person (view space): on the shaft, slid down it as far as the scythe has gone out through them.
function scytheMotion.FirstPersonFists(state: any, apart: number): (Vector3, Vector3)
	local pose = meleeMotion.ViewNow(state)
	local held = meleeMotion.HeldFirstPerson(state)
	local hold = state.Spec.Hold
	local slid = pose.Choke
	return held * beside(held, Vector3.new(0, 0, slid), pose.Elbow or hold.Right, 1),
		held * beside(held, Vector3.new(0, 0, slid + apart + (pose.Left or 0)), pose.ElbowLeft or hold.Left, -1)
end

return scytheMotion
