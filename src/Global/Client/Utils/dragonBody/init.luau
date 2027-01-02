-- The dragon a player becomes: its model and the whole of how it moves, from what the player asks for (or what was sent of it) to
-- every bone. The movement is the one the user passed (Animations.md 90), proven against its python by
-- Assets/models/Abilities/Dragon/game/prove.luau; who becomes one, the change itself, the camera and the wire are DragonForm's.
--
--	local body = dragonBody.New(parent)
--	local velocity, facing = body:Step(dt, input) -- moves and draws it; `input.IsHeldBack`: works out body.Row only
--	body:Pose(body.Row, options) -- draws a row (after something was laid over it)
--
-- A row is in the kit's own space and numbers: studs and degrees, +Y ahead, +Z up, its left -X (dragonBody.IX names them).
-- Pieces: Tune (every number), Mind (the controller), Feet (where each is planted and goes), Fire (the breath), Row (the pose's
-- numbers), Tidy (what is led round what), Tail (its springs), Pose (a row made bones), Skin (the model), Clip, Clips and Rest
-- (what the generator gave: never edited by hand).
-- Mount is the young one under a rider (Dragon Ride), on a movement of its own: YoungTune, YoungFeet, YoungRow, YoungRest.
local Workspace = game:GetService("Workspace")

local Clip = require(script.Clip)
local Feet = require(script.Feet)
local Fire = require(script.Fire)
local Maths = require(script.Maths)
local Mind = require(script.Mind)
local Pose = require(script.Pose)
local Rest = require(script.Rest)
local Skin = require(script.Skin)
local State = require(script.State)
local Tail = require(script.Tail)
local Tune = require(script.Tune)

local CHANNELS = #Rest.NAMES
-- A step of the controller is never longer; a frame longer than MOST is a stall, not a motion.
local STEP = 1 / 30
local MOST = 0.25
-- When its hind feet and its hands hit the floor.
local BLOWS = table.freeze({ Tune.LAND_HIND, Tune.LAND_FORE }) :: { number }
-- A stick pushed less is not pushed; under HALF it walks; from FULL on it runs its fastest.
local PUSHED, HALF, FULL = 0.1, 0.55, 0.9
-- The tail is let whip as it lands: how much stiffer and how much less held.
local WHIP_RATE, WHIP_DAMP, WHIP_ENDS, WHIP_EASE = 5, 0.3, 2.2, 0.4

export type TInput = {
	-- The local player: where its root really is (a wall stops it, and the feet follow that). IsRemote: the sent place it is
	-- drawn toward, and the sent facing.
	Place: Vector3?,
	Facing: number?,
	IsRemote: boolean?,
	-- The stick in the world, flat, 0 to 1; where the camera looks.
	Stick: Vector3,
	Look: Vector3,
	IsFiring: boolean,
	IsFlying: boolean,
	-- The floor at a place, looked for down from `fromY` (nil: none).
	FloorAt: ((x: number, z: number, fromY: number) -> number?)?,
	-- Work out the row and draw nothing.
	IsHeldBack: boolean?,
	-- In the air only, while not nil: studs a second, seconds into the beats, and how far it is the player's to turn.
	Pace: number?,
	Beat: number?,
	Hand: number?,
	-- How high its flight's own floor is over the real one.
	Height: number?,
}
export type TPoseOptions = {
	Dt: number?,
	TailRate: number?,
	TailDamp: number?,
	-- The tail meets no floor.
	IsTailFree: boolean?,
	-- Studs of climb the row does not show, for the tail to be left behind by.
	HeaveBy: number?,
	-- The chest is drawn here, wherever its place is.
	ChestAt: Vector3?,
}
export type TSizes = {
	All: number?,
	Wings: number?,
	Tail: number?,
	Neck: number?,
	Body: number?,
	Lengths: { Neck: number?, Tail: number?, Limbs: number? }?,
}
export type TWire = {
	State: string?,
	StateAt: number?,
	Place: Vector3?,
	Facing: number?,
	Pace: number?,
	Beat: number?,
	Thrust: number?,
	Look: Vector3?,
	Stick: Vector3?,
	IsFiring: boolean?,
	IsFlying: boolean?,
}

local dragonBody = {}
dragonBody.__index = dragonBody
dragonBody.IX = Pose.IX
dragonBody.Tune = Tune
-- What its coming down costs, asked ahead of time (dragonFormShow.ComesDown).
dragonBody.QuietIn, dragonBody.BeatIn, dragonBody.SlideLeft = Fire.QuietIn, Mind.BeatIn, Mind.SlideLeft
dragonBody.AirTurning = Mind.AirTurning

-- The kit's angle of a flat way in the world (Roblox's own yaw: 0 looks to -Z, left is +).
local function yawOf(way: Vector3, otherwise: number): number
	if way.X * way.X + way.Z * way.Z < 1e-8 then return otherwise end
	return math.atan2(-way.X, -way.Z)
end

local function newBody(parent: Instance)
	local self = {
		-- As worked out last: a row, 0 to 1 of the flame, the state and how long it has been in it.
		Row = {} :: { number },
		Fire = 0,
		State = "ground",
		StateAt = 0,
		Place = Vector3.zero,
		Facing = 0,
		Skins = {} :: { [string]: MeshPart },
		-- Called as they happen: where on the floor, how hard (0 to 1), and what did it.
		OnFootfall = nil :: ((place: Vector3, size: number, isHand: boolean) -> ())?,
		OnBeat = nil :: ((place: Vector3, size: number) -> ())?,
		OnLand = nil :: ((place: Vector3, size: number, which: "Hind" | "Fore") -> ())?,

		Skin = Skin.New(parent),
		Mind = nil :: any,
		Tail = Tail.New(),
		Shown = table.create(CHANNELS, 0) :: { number },
		Bones = Pose.New(),
		All = 1,
		HasPlace = false,
		FloorY = 0,
		FloorAt = nil :: ((x: number, z: number, fromY: number) -> number?)?,
		Look = Vector3.new(0, 0, -1),
		Stick = Vector3.zero,
		IsFiring = false,
		IsFlying = false,
		Dt = 0,
		Owed = 0,
		Velocity = Vector3.zero,
		Way = Vector3.new(0, 0, -1),
	}
	self.Skins = self.Skin.Skins

	local mind: State.TState
	-- The floor's height under a foot (or under the middle, flying), found from a step over where it stands; where there is
	-- none to stand on it goes on as the floor it is on goes.
	local function floorAt(foot: Feet.TFoot?, x: number, y: number): number
		local find = self.FloorAt
		if not foot then
			local over = mind.Ground + mind.Height + 8
			return find and find(x, -y, over) or (if find then mind.Ground else self.FloorY)
		end
		if not find then return self.FloorY end
		local along = -math.sin(mind.Face) * (x - mind.X) + math.cos(mind.Face) * (y - mind.Y)
		local flat = mind.Ground + math.tan(mind.Slope) * along
		local found = find(x, -y, flat + Tune.STEP_MOST)
		return if found and math.abs(found - flat) <= Tune.STEP_MOST then found else flat
	end
	local function landed(foot: Feet.TFoot)
		local call = self.OnFootfall
		if not call then return end
		call(
			Vector3.new(foot.X, foot.Floor, -foot.Y),
			math.clamp(foot.High * (0.6 + 0.4 * mind.Run), 0, 1),
			foot.IsHand
		)
	end
	mind = State.New(floorAt, landed)
	self.Mind = mind
	self.Row = mind.Row
	return setmetatable(self, dragonBody)
end

export type TBody = typeof(newBody(nil :: any))

function dragonBody.New(parent: Instance): TBody
	return newBody(parent)
end

-- Stood at a place, all four feet under it.
local function putDown(self: TBody, place: Vector3)
	local mind = self.Mind
	mind.X, mind.Y = place.X, -place.Z
	self.FloorY = place.Y
	mind.Ground, mind.Slope, mind.TailSlope = place.Y, 0, 0
	if self.FloorAt then mind.Ground = self.FloorAt(place.X, place.Z, place.Y + Tune.STEP_MOST) or place.Y end
	Feet.Settle(mind)
	mind.HasAsked, mind.Real = false, 0
	self.HasPlace = true
end

-- It goes on from where its root really got to.
local function takePlace(self: TBody, place: Vector3, dt: number, isRemote: boolean, facing: number?)
	local mind = self.Mind
	self.FloorY = place.Y
	local dx, dy = place.X - mind.X, -place.Z - mind.Y
	if not self.HasPlace or dx * dx + dy * dy > Tune.SNAP * Tune.SNAP then
		if facing then mind.Face = facing end
		putDown(self, place)
		return
	end
	if isRemote then
		local share = 1 - math.exp(-Tune.PULL * dt)
		mind.X += dx * share
		mind.Y += dy * share
		if facing then
			mind.Face += Maths.Wrap(facing - mind.Face) * share
		end
		return
	end
	mind.X, mind.Y = place.X, -place.Z
	if not mind.HasAsked then return end
	-- Held by a wall, its pace is what it really makes: the feet are planned by it.
	local short = (-math.sin(mind.Face) * dx + math.cos(mind.Face) * dy) / dt
	local share = 1 - math.exp(-Tune.WALL_RATE * dt)
	mind.Real += (short - mind.Real) * share
	local real = math.max(0, mind.Pace + mind.Real)
	if mind.Pace > 1 and real < mind.Pace * 0.7 then
		mind.Pace += (real - mind.Pace) * share
	end
end

local function crossed(from: number, to: number, at: number): boolean
	return from < at and to >= at
end

-- What a step did that somebody may answer: a stroke at its foot, the two blows of a landing.
local function tell(self: TBody, was: string, from: number, beatFrom: number)
	local mind = self.Mind
	local state, at = mind.State, mind.At
	if state ~= was then
		if state == "ground" then return end
		from = -1
		beatFrom = mind.Beat
	end
	local onBeat, onLand = self.OnBeat, self.OnLand
	if onBeat then
		local size = 0
		if state == "air" then
			local share = Tune.STROKE
			if math.floor(beatFrom / Tune.BEAT - share) < math.floor(mind.Beat / Tune.BEAT - share) then size = 1 end
		elseif state ~= "ground" then
			local strokes = (if state == "off" then Tune.STROKES_OFF else Tune.STROKES_LAND) :: { number }
			for _, stroke in strokes do
				if crossed(from, at, stroke) then size = if state == "off" then 1 else 0.7 end
			end
		end
		if size > 0 then onBeat(Vector3.new(mind.X, mind.Ground, -mind.Y), size) end
	end
	if not onLand or state ~= "land" then return end
	local sin, cos = math.sin(mind.Face), math.cos(mind.Face)
	for index, blow in BLOWS do
		if not crossed(from, at, blow) then continue end
		local on = if index == 1 then -2.9 else 2.9
		local x, y = mind.X - sin * on, mind.Y + cos * on
		onLand(
			Vector3.new(x, mind.FloorAt(nil, x, y), -y),
			if index == 1 then 0.8 else 1,
			if index == 1 then "Hind" else "Fore"
		)
	end
end

-- How long another player's dragon may go between two steps: the same motion, seen from afar or not at all.
local function restOf(self: TBody): number
	local camera = Workspace.CurrentCamera
	if not camera then return 0 end
	local to = self.Place - camera.CFrame.Position
	local far = to.Magnitude
	if far > Tune.NEAR and to:Dot(camera.CFrame.LookVector) < far * 0.3 then return 1 / 15 end
	if far < Tune.FULL then return 0 end
	return if far < Tune.HALF then 1 / 30 else 1 / 20
end

-- One frame. What it wants its root to do: studs a second in the world, and the way it faces.
function dragonBody.Step(self: TBody, dt: number, input: TInput): (Vector3, Vector3)
	-- A frame can report no time at all: nothing is divided by it.
	if dt <= 0 then return self.Velocity, self.Way end
	local isRemote = input.IsRemote == true
	if isRemote and not input.IsHeldBack then
		self.Owed += dt
		if self.Owed + dt * 0.5 < restOf(self) then return self.Velocity, self.Way end
		dt = self.Owed
		self.Owed = 0
	end
	dt = math.min(dt, MOST)
	local mind = self.Mind
	self.FloorAt = input.FloorAt
	self.Look, self.Stick, self.IsFiring, self.IsFlying = input.Look, input.Stick, input.IsFiring, input.IsFlying
	mind.Height = input.Height or 0
	if input.Place then
		takePlace(self, input.Place, dt, isRemote, input.Facing)
	elseif not self.HasPlace then
		putDown(self, Vector3.zero)
	end

	local far = math.sqrt(input.Stick.X ^ 2 + input.Stick.Z ^ 2)
	local stick = if far > PUSHED then yawOf(input.Stick, mind.Face) else nil
	local isHalf = far < HALF
	local push = if isHalf then far else math.clamp((far - HALF) / (FULL - HALF), 0, 1)
	local look = yawOf(input.Look, mind.Face)
	local steps = math.max(1, math.ceil(dt / STEP - 0.01))
	local h = dt / steps
	for _ = 1, steps do
		local was, from, beat = mind.State, mind.At, mind.Beat
		Mind.Step(
			mind,
			h,
			stick,
			push,
			isHalf,
			look,
			input.IsFiring,
			input.IsFlying,
			input.Pace,
			input.Beat,
			input.Hand
		)
		tell(self, was, from, beat)
	end
	mind.HasAsked = true

	self.Dt = dt
	self.Fire = Fire.Burning(mind.Fire)
	self.State, self.StateAt, self.Facing = mind.State, mind.At, mind.Face
	self.Place = Vector3.new(mind.X, mind.Ground, -mind.Y)
	self.Way = Vector3.new(-math.sin(mind.Face), 0, -math.cos(mind.Face))
	local asked = input.Place
	if asked and not isRemote then
		self.Velocity = Vector3.new((mind.X - asked.X) / dt, 0, (-mind.Y - asked.Z) / dt)
	else
		self.Velocity = self.Way * mind.Pace
	end
	if not input.IsHeldBack then self:Pose(self.Row) end
	return self.Velocity, self.Way
end

-- Draws a row. The tail's springs run on a copy of it, so `row` stays as it was given.
function dragonBody.Pose(self: TBody, row: { number }, options: TPoseOptions?)
	local mind, shown = self.Mind, self.Shown
	table.move(row, 1, CHANNELS, 1, shown)
	local rate, damp = 12, 0.92
	if mind.State == "land" then
		local whip = math.clamp((WHIP_ENDS + WHIP_EASE / 2 - mind.At) / WHIP_EASE, 0, 1)
			* math.clamp((mind.At + WHIP_EASE / 2) / WHIP_EASE, 0, 1)
		rate += WHIP_RATE * whip
		damp -= WHIP_DAMP * whip
	end
	if options then
		rate, damp = options.TailRate or rate, options.TailDamp or damp
		Tail.Run(
			self.Tail,
			shown,
			math.min(options.Dt or self.Dt, MOST),
			rate,
			damp,
			options.IsTailFree == true,
			mind.Slope,
			mind.TailSlope,
			options.HeaveBy or 0
		)
	else
		Tail.Run(self.Tail, shown, self.Dt, rate, damp, mind.Height > 1, mind.Slope, mind.TailSlope, 0)
	end
	Pose.Solve(self.Bones, shown)

	local camera = Workspace.CurrentCamera
	local isNear = not camera or (camera.CFrame.Position - self.Place).Magnitude < Tune.FULL
	Skin.Resize(self.Skin, self.All, if isNear then Tune.SIZE_STEP else Tune.FAR_STEP)
	local root = CFrame.new(mind.X, mind.Ground + mind.Height, -mind.Y) * CFrame.Angles(0, mind.Face, 0)
	Skin.Draw(self.Skin, self.Bones, root, options and options.ChestAt)
end

-- Where the chest is in the body's own space for a row (the kit's axes, from its place). Draws nothing.
function dragonBody.ChestOf(self: TBody, row: { number }): Vector3
	local pose = self.Mind.Pose
	Pose.Trunk(pose, row)
	local o = (Pose.BONE.Chest - 1) * 3
	return Vector3.new(pose.Place[o + 1], pose.Place[o + 2], pose.Place[o + 3])
end

-- How large it all is (about the chest), each piece on top of that, and the share of the neck's, the tail's and the limbs'
-- lengths; 0: that piece is not drawn. What is left out stays.
function dragonBody.SetSizes(self: TBody, sizes: TSizes)
	local skin = self.Skin
	if sizes.All then self.All = sizes.All end
	for _, piece in skin.Pieces do
		local size = (sizes :: any)[piece.Name]
		if size then piece.Size = size end
	end
	local lengths = sizes.Lengths
	if not lengths then return end
	skin.NeckLength = lengths.Neck or skin.NeckLength
	skin.TailLength = lengths.Tail or skin.TailLength
	skin.LimbLength = lengths.Limbs or skin.LimbLength
end

-- As last drawn, sizes and lengths in: where the flame leaves its mouth, looking the way it blows; its chest; any bone.
function dragonBody.Mouth(self: TBody): CFrame
	local skin, head = self.Skin, Pose.BONE.Head
	local at, way = Tune.MOUTH, Tune.MOUTH_WAY
	local from = Skin.At(skin, head, at[1], at[2], at[3])
	return CFrame.lookAt(from, Skin.At(skin, head, at[1] + way[1] * 4, at[2] + way[2] * 4, at[3] + way[3] * 4))
end

function dragonBody.Chest(self: TBody): CFrame
	return Skin.BoneAt(self.Skin, Pose.BONE.Chest)
end

function dragonBody.BoneAt(self: TBody, name: string): CFrame
	return Skin.BoneAt(self.Skin, Pose.BONE[name])
end

function dragonBody.Read(self: TBody, into: TWire?): TWire
	local wire: TWire = into or {}
	local mind = self.Mind
	wire.State, wire.StateAt = mind.State, mind.At
	wire.Place, wire.Facing = self.Place, mind.Face
	wire.Pace, wire.Beat, wire.Thrust = mind.Pace, mind.Beat, mind.Thrust
	wire.Look, wire.Stick = self.Look, self.Stick
	wire.IsFiring, wire.IsFlying = self.IsFiring, self.IsFlying
	return wire
end

-- Starts it as told, nothing eased in: for a change that ends in it and for who joins late. What is left out is as it stands.
function dragonBody.Write(self: TBody, wire: TWire)
	local mind = self.Mind
	local state = wire.State or "ground"
	State.Reset(mind)
	mind.State = state
	mind.At = if state == "off" or state == "land"
		then math.min(wire.StateAt or 0, Clip.Get(if state == "off" then "TakeOff" else "Crash").Seconds)
		else wire.StateAt or 0
	mind.Face = wire.Facing or 0
	mind.Pace, mind.PaceFrom = wire.Pace or 0, wire.Pace or 0
	mind.Beat = wire.Beat or 0
	mind.Thrust = wire.Thrust or if state == "off" or state == "air" then 1 else 0
	for index in mind.TailWay do
		mind.TailWay[index] = mind.Face
	end
	putDown(self, wire.Place or self.Place)
	if state == "off" and mind.At > 0.1 then
		-- Its feet have long left the floor.
		for _, foot in mind.Feet do
			foot.Gone = mind.At - 1
		end
	end
	self.Tail.HasBegun = false
	self.Look, self.Stick = wire.Look or self.Look, wire.Stick or Vector3.zero
	self.IsFiring, self.IsFlying = wire.IsFiring == true, wire.IsFlying == true
	self.State, self.StateAt, self.Facing, self.Fire = state, mind.At, mind.Face, 0
	self.Owed = 0
end

function dragonBody.Destroy(self: TBody)
	Skin.Destroy(self.Skin)
	self.OnFootfall, self.OnBeat, self.OnLand = nil, nil, nil
end

return dragonBody
