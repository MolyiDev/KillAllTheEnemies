-- A cage of the shattered giant's hand: five fingers up through the floor round somebody, light strung between them from tip to tip but for the one
-- gap by the thumb. Whoever is caught in it sees the ground they are safe on, out past that gap; nobody else does, and nor do they once they are out.
-- As they close it is strung across the gap too; shut, all of it goes in at once.
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredFloor = require(script.Parent.shatteredFloor)

local shatteredCage = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The safe ground: from this far past the rim to that far (the server lays no other mark nearer to this one, its GAP), and as wide as the
	-- circle.
	WAY_FROM = 0.4,
	WAY_TO = 5,
	WAY_WIDE = 14,
	-- Back in by this much, they are told again.
	BACK_IN = 0.5,
	-- Pixels run in from the rim while it closes: this often.
	RUNS_EVERY = 0.07,
})
-- The fingers in their order round it, the thumb last: the gap is between the thumb and the last of the others.
local FINGERS = table.freeze({ "FingerA", "FingerB", "FingerC", "FingerD" })

type TCage = {
	Frame: CFrame,
	Radius: number,
	-- The way out of its gap, a yaw in the world.
	GapYaw: number,
	ShutsAt: number,
	IsWayShown: boolean,
	Bone: (name: string) -> CFrame?,
	IsClosing: boolean,
	RunsAt: number,
	Tips: { string },
}

local cages: { [string]: TCage } = {}
local clock = 0
local random = Random.new()
-- Where this client's own player stands, nil with none or down.
local playerAt: (() -> Vector3?)? = nil

function shatteredCage.SetHost(player: () -> Vector3?)
	playerAt = player
end

-- The rim shows from now: `frame` its middle on the floor, `gapYaw` the gap's way in the world; it shuts in `seconds`. `bone`: the hand's.
function shatteredCage.Mark(
	id: string,
	frame: CFrame,
	radius: number,
	gapYaw: number,
	seconds: number,
	bone: (name: string) -> CFrame?
)
	shatteredCage.LetGo(id)
	cages[id] = {
		Frame = frame,
		Radius = radius,
		GapYaw = gapYaw,
		ShutsAt = clock + seconds,
		IsWayShown = false,
		Bone = bone,
		IsClosing = false,
		RunsAt = 0,
		Tips = {},
	}
end

-- The safe ground is there as long as this client's player is in its circle, and it has not shut.
local function stepWay(id: string, cage: TCage)
	local player = if playerAt and clock < cage.ShutsAt then playerAt() else nil
	local far = if player then ((player - cage.Frame.Position) * FLAT).Magnitude else math.huge
	local isIn = far < cage.Radius - (if cage.IsWayShown then 0 else Tune.BACK_IN)
	if isIn == cage.IsWayShown then return end
	cage.IsWayShown = isIn
	if not isIn then
		coreSafe.Hide(`{id}Way`)
		return
	end
	coreSafe.Show(
		`{id}Way`,
		{ Kind = "Strip", Long = Tune.WAY_TO - Tune.WAY_FROM, Wide = Tune.WAY_WIDE, Flow = 1 },
		CFrame.new(cage.Frame.Position)
			* CFrame.Angles(0, cage.GapYaw, 0)
			* CFrame.new(0, 0, cage.Radius + Tune.WAY_FROM),
		cage.ShutsAt - clock
	)
end

local function tipOf(cage: TCage, finger: string): Vector3?
	local bone = cage.Bone(if finger == "Thumb" then "TipThumb" else string.gsub(finger, "Finger", "Tip"))
	return if bone then bone.Position else nil
end

-- The fingers come through the floor, one a breath after the other.
function shatteredCage.Through(id: string)
	local cage = cages[id]
	if not cage then return end
	local order = { "Thumb", "FingerD", "FingerC", "FingerB", "FingerA" }
	for index, finger in order do
		creatureFx.Later((index - 1) * 0.03, function()
			local tip = tipOf(cage, finger)
			if tip and cages[id] == cage then
				shatteredFloor.Through(Vector3.new(tip.X, cage.Frame.Y, tip.Z), 0.34, true)
			end
		end)
	end
	creatureFx.Shake(cage.Frame.Position, 1.5, 70)
end

-- Grown: the light is strung from finger to finger, and none across the gap.
function shatteredCage.String(id: string)
	local cage = cages[id]
	if not cage then return end
	local list: { shatteredBinds.TPair } = {}
	local function between(a: string, b: string, high: number)
		local nameA = if high > 0.5 then string.gsub(a, "Finger", "Tip") else a
		local nameB = if high > 0.5 then string.gsub(b, "Finger", "Tip") else b
		nameA = if nameA == "Thumb" and high > 0.5 then "TipThumb" else nameA
		nameB = if nameB == "Thumb" and high > 0.5 then "TipThumb" else nameB
		local from, to = cage.Bone(nameA), cage.Bone(nameB)
		if not from or not to then return end
		table.insert(list, {
			A = { Bone = nameA, Offset = Vector3.new(0, 0, 0) },
			B = { Bone = nameB, Offset = Vector3.new(0, 0, 0) },
			Rest = (from.Position - to.Position).Magnitude * 0.9,
		})
	end
	for index = 1, #FINGERS - 1 do
		between(FINGERS[index], FINGERS[index + 1], 1)
	end
	between(FINGERS[1], "Thumb", 1)
	shatteredBinds.Set(id, cage.Bone, list, 4)
	shatteredBinds.Join(id, nil, 0.16)
end

-- It begins to close.
function shatteredCage.Close(id: string)
	local cage = cages[id]
	if not cage then return end
	cage.IsClosing = true
	shatteredBinds.Strain(id, 0.8)
	creatureFx.Shake(cage.Frame.Position, 0.9, 60)
end

-- Shut, everything in it caught.
function shatteredCage.Shut(id: string)
	local cage = cages[id]
	if not cage then return end
	cage.IsClosing = false
	shatteredBinds.Snap(id)
	coreSafe.Hide(`{id}Way`)
	local at = cage.Frame * Vector3.new(0, 3.6, 0)
	local throw = shatteredBurst.Throw
	throw(at, UP, {
		{ "VioletCore", 1 },
		{ "VioletBars", 16 },
		{ "VioletGlow", 1 },
		{ "Splinters", 12 },
		{ "Glints", 9 },
		{ "Dust", 6 },
	})
	creatureFx.Later(0.05, function()
		-- Squeezed up out of the top of it.
		throw(at + UP * 3, UP, { { "VioletStreaks", 9 }, { "Violet", 10 }, { "VioletHit", 1 } })
	end)
	creatureFx.Later(0.04, function()
		-- Pressed out between the fingers.
		for index = 1, 5 do
			local turn = index / 5 * 2 * math.pi + 0.3
			local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
			throw(cage.Frame.Position + way * cage.Radius * 0.6 + UP, (way + UP * 0.35).Unit, {
				{ if index % 2 == 0 then "Violet" else "VioletShade", 6 },
				{ "Grit", 5 },
				{ "Press", 3 },
			})
		end
	end)
	shatteredFloor.Ripple(cage.Frame.Position, cage.Radius - 1, cage.Radius + 5, 40, 1.8)
	coreGiantFx.Flash(at, 0.58, 40, 0.34, true)
	creatureFx.Shake(cage.Frame.Position, 2.8, 100)
end

-- A finger of it broken at `at`: the light goes first, then the hand lets go in pain.
function shatteredCage.Break(id: string, at: Vector3)
	local cage = cages[id]
	if not cage then return end
	shatteredBinds.Snap(id)
	coreGiantFx.Shatter(at, UP, 0.8)
	shatteredBurst.Throw(at, UP, { { "RockChips", 14 }, { "VioletBars", 9 }, { "Chunks", 5 }, { "Dust", 4 } })
	creatureFx.Shake(at, 1.8, 80)
	shatteredCage.LetGo(id, true)
end

-- The hand goes back under.
function shatteredCage.Gone(id: string)
	local cage = cages[id]
	if not cage then return end
	shatteredFloor.Through(cage.Frame.Position, 0.75, false)
	shatteredCage.LetGo(id)
end

-- `isLate`: what snapped still flies.
function shatteredCage.LetGo(id: string, isLate: boolean?)
	if not cages[id] then return end
	cages[id] = nil
	coreSafe.Hide(`{id}Way`)
	if isLate then
		creatureFx.Later(0.4, function()
			if not cages[id] then shatteredBinds.Remove(id) end
		end)
	else
		shatteredBinds.Remove(id)
	end
end

function shatteredCage.Clear()
	for id in cages do
		shatteredCage.LetGo(id)
	end
end

-- Once a frame, `dt` of the enemies' time.
function shatteredCage.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	for id, cage in cages do
		stepWay(id, cage)
		if not cage.IsClosing or clock < cage.RunsAt then continue end
		cage.RunsAt = clock + Tune.RUNS_EVERY
		-- Dust and light raked in along the floor as they close.
		local turn = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		shatteredBurst.Throw(cage.Frame.Position + way * (cage.Radius + 1) + UP * 0.8, (-way + UP * 0.25).Unit, {
			{ "Violet", 3 },
			{ "Grit", 3 },
			{ "Dust", 1 },
		})
	end
end

return shatteredCage
