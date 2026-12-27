-- Solid pieces thrown off what a blow lands on (a wall's stud bricks, a gun's casing, an enemy's own bricks): pooled
-- GlobalClient/Utils/motorParts that fall, bounce twice and sink through the floor. The engine simulates none of it: Step
-- works out where each piece is and writes its joint. An owner makes its own pool, which is its cap at the norm, and
-- steps it once a frame; the graphics scale (fxBudget.Scale) moves the cap and the range for every pool at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local floorGaps = require(script.Parent.floorGaps)
local fxBudget = require(script.Parent.fxBudget)
local motorParts = require(script.Parent.motorParts)
local nearView = require(script.Parent.nearView)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local thrownPieces = {}

-- Rooms a piece thrown inside cannot leave (the lobby theatre's glass case): its sides bounce it back in, as a wall
-- would; above and below are left to the floor. Flat boxes (X and Z), set by the place that has them; none in a match.
-- A room IsHushed lands its bricks silently (the theatre with its sound off).
export type TRoom = { Min: Vector2, Max: Vector2, IsHushed: boolean? }
thrownPieces.Rooms = {} :: { TRoom }

local Tune = table.freeze({
	-- Nothing is thrown further than this from the camera, at a graphics scale of 1.
	RANGE = 120,
	-- The top of GraphicsQualityController's scale: a pool's parts are made up to its cap at it, only as they are
	-- needed.
	MOST_SCALE = 1.6,
	-- A toy's floaty fall, two bounces, then the piece sinks through the floor by its whole size.
	GRAVITY = 85,
	BOUNCE = 0.42,
	-- The fastest a piece leaves the floor (a 1.5-stud hop): above every throw from chest height, so it only holds
	-- down a piece dropped from high up, which would otherwise hop a sixth of its fall.
	REBOUND_MAX = 16,
	FRICTION = 0.55,
	BOUNCES = 2,
	-- Past this the next bounce is the last. Still in the air, a piece falls on: it only ever sinks from a floor.
	LIFE = 1.1,
	-- A piece with no floor under it after this has fallen off the map, hundreds of studs under the view.
	FALL_LIFE = 3,
	SINK_SPEED = 4,
	SINK_MARGIN = 0.3,
	SPIN_MIN = 7,
	SPIN_MAX = 16,
	STEP_MAX = 1 / 20,
	-- How far over a landing point the floor is looked for again, and how far down.
	FLOOR_LOOK_UP = 2,
	FLOOR_SEARCH = 40,
	-- A stud brick plays Sounds.Debris.Land where it first comes down. Each take is a whole drop with its own rattle,
	-- so the second bounce is silent.
	BRICK_SOUND_GROUP = "Debris",
	BRICK_SOUND = "Land",
})

-- Its floor is minus infinity over a drop.
type TPiece = {
	Mover: motorParts.TMover,
	Position: Vector3,
	Velocity: Vector3,
	-- It turns about Axis from the pose a turn of Angle about it gives: a random axis and angle are a random pose.
	Axis: Vector3,
	Angle: number,
	Spin: number,
	Floor: number,
	-- How far down the floor has been looked for: a piece with no floor under it looks again as it falls past this.
	SearchedTo: number,
	Half: number,
	Extent: number,
	Born: number,
	Bounces: number,
	SinkUntil: number,
	-- A hero's own bounce (ThrowHero; nil: Tune's), and until when it lies still before it sinks.
	Hero: THero?,
	-- The room it was thrown in, which it stays inside (thrownPieces.Rooms).
	Room: TRoom?,
	RestUntil: number,
	-- How near the eye it starts to fade, and how see-through it was last written (nearView).
	Reach: number,
	Faded: number,
}

-- A piece thrown to be followed by the eye (an overkill's big brick): bouncing as it says with no LIFE cut, lying Rest
-- seconds after its last bounce before it sinks.
export type THero = {
	Bounce: number,
	Bounces: number,
	ReboundMax: number,
	Rest: number,
	-- The share of the bricks' fall it falls at (nil: all of it).
	Gravity: number?,
	-- Told where it struck its floor, each time.
	Struck: ((position: Vector3) -> ())?,
	-- Thrown upright and turned end over end about this level world axis (so a brick lands square to the studs), Spin
	-- radians a second, it comes to rest the right way up as it lands for the last time; nil tumbles as a brick does.
	Axis: Vector3?,
	Spin: number?,
}

export type TPool = {
	Parts: motorParts.TPool,
	Pieces: { TPiece },
	Limit: number,
	LastStep: number,
	-- The pool's own clock: real seconds, run at the scale each Step is given.
	Clock: number,
	-- What a piece coming down looks for its floor in; nil is Workspace.Arena. A bench sets its own while it stands.
	FloorParams: RaycastParams?,
	-- A flat floor at this height instead, looked for nowhere (a pool in another world: brokenFloor.TPlace).
	FlatFloor: number?,
	-- Called where a piece bounces on its floor, with how many times it has (1 the first time).
	Landed: ((position: Vector3, bounces: number) -> ())?,
}

local random = Random.new()
-- Every pool made in Workspace (none in another world), for ClearAll; weakly, so a pool its owner drops goes.
local pools: { [TPool]: true } = setmetatable({}, { __mode = "k" }) :: any
local isHushed = false

-- A pool of at most `limit` pieces at a graphics scale of 1, their parts under a Folder `name` in Workspace, or in
-- `place` (another world, on its flat floor: brokenFloor.TPlace's).
function thrownPieces.NewPool(name: string, limit: number, place: { Parent: Instance, Floor: number }?): TPool
	local pool = {
		Parts = motorParts.NewPool(name, math.ceil(limit * Tune.MOST_SCALE), if place then place.Parent else nil),
		Pieces = {},
		Limit = limit,
		LastStep = os.clock(),
		Clock = 0,
		FloorParams = nil,
		FlatFloor = if place then place.Floor else nil,
		Landed = nil,
	}
	if not place then pools[pool] = true end
	return pool
end

-- A piece back to its pool, solid for whoever takes it next.
local function release(pool: TPool, piece: TPiece)
	if piece.Faded > 0 then nearView.Write(piece.Mover.Part, 0) end
	motorParts.Release(pool.Parts, piece.Mover)
end

-- Every piece of every pool in Workspace gone at once (a run starting over: TimeController).
function thrownPieces.ClearAll()
	for pool in pools do
		for _, piece in pool.Pieces do
			release(pool, piece)
		end
		table.clear(pool.Pieces)
	end
end

-- The room `position` is inside (thrownPieces.Rooms), or nil.
local function roomAt(position: Vector3): TRoom?
	for _, room in thrownPieces.Rooms do
		local isInside = position.X >= room.Min.X
			and position.X <= room.Max.X
			and position.Z >= room.Min.Y
			and position.Z <= room.Max.Y
		if isInside then return room end
	end
	return nil
end

-- While `isOn` no brick is heard to land (a story scene that has its own sounds for what it breaks).
function thrownPieces.Hush(isOn: boolean)
	isHushed = isOn
end

-- A pool of stud bricks sets this as its Landed. One bag for every pool, so SoundsCore's merge caps a wave dying
-- together, wherever its bricks came from.
function thrownPieces.BrickLanded(position: Vector3, bounces: number)
	if bounces ~= 1 or isHushed then return end
	local room = roomAt(position)
	if room and room.IsHushed then return end
	SoundsCore.PlayWorldRandom(Tune.BRICK_SOUND_GROUP, Tune.BRICK_SOUND, position)
end

-- How high the floor is under `position`, or minus infinity over a drop.
function thrownPieces.FloorUnder(position: Vector3, params: RaycastParams?): number
	local result = sightCast(position, Vector3.new(0, -Tune.FLOOR_SEARCH, 0), params)
	return if result then result.Position.Y else -math.huge
end

-- The pool's cap at graphics scale `scale`.
local function capAt(pool: TPool, scale: number): number
	return math.max(math.round(pool.Limit * scale), 1)
end

-- Parked pieces built ahead of a fight, one a call and as many of each of `templates`: true once the pool holds what may be
-- thrown at once (at this graphics scale, never past its limit); false while there are no templates.
function thrownPieces.Warm(pool: TPool, templates: { BasePart }): boolean
	if #templates == 0 then return false end
	local parts = pool.Parts
	local most = math.min(capAt(pool, fxBudget.Scale()), pool.Limit)
	return motorParts.Warm(parts, templates[parts.Count % #templates + 1], most, 1)
end

-- How many of `wanted` pieces may be thrown `distance` studs from the camera: none far off, fewer as the pool fills,
-- so a storm keeps the pieces it has instead of churning them. The range and the cap follow the graphics scale.
function thrownPieces.Allowed(pool: TPool, wanted: number, distance: number): number
	local scale = fxBudget.Scale()
	if wanted == 0 or distance > Tune.RANGE * scale then return 0 end
	local limit = capAt(pool, scale)
	-- Clamped at 0: a lowered scale can leave more in the air than its cap.
	return math.clamp(math.ceil(wanted * (limit - #pool.Pieces) / limit), 0, wanted)
end

local function throw(
	pool: TPool,
	template: BasePart,
	color: Color3?,
	position: Vector3,
	velocity: Vector3,
	floor: number
): TPiece?
	-- The cap at this graphics scale, for an owner that throws without asking Allowed too.
	if #pool.Pieces >= capAt(pool, fxBudget.Scale()) then return nil end
	local mover = motorParts.Take(pool.Parts, template)
	if not mover then return nil end
	if color then mover.Part.Color = color end

	local axis = random:NextUnitVector()
	local angle = random:NextNumber(0, math.pi * 2)
	mover.Joint.Transform = CFrame.fromAxisAngle(axis, angle) + position
	local room = roomAt(position)
	local size = mover.Size
	local pieces = pool.Pieces
	if #pieces == 0 then pool.LastStep = os.clock() end
	pieces[#pieces + 1] = {
		Mover = mover,
		Position = position,
		Velocity = velocity,
		Axis = axis,
		Angle = angle,
		Spin = random:NextNumber(Tune.SPIN_MIN, Tune.SPIN_MAX),
		Floor = floor,
		SearchedTo = position.Y - Tune.FLOOR_SEARCH,
		Half = size.Y / 2,
		Extent = size.Magnitude,
		Reach = nearView.Reach(size.Magnitude),
		Faded = 0,
		Born = pool.Clock,
		Bounces = 0,
		SinkUntil = 0,
		Hero = nil,
		RestUntil = 0,
		Room = room,
	}
	return pieces[#pieces]
end

-- Throws a copy of `template` (in `color`, or its own) from `position` over a floor at height `floor`; nothing when
-- the pool is out.
function thrownPieces.Throw(
	pool: TPool,
	template: BasePart,
	color: Color3?,
	position: Vector3,
	velocity: Vector3,
	floor: number
)
	throw(pool, template, color, position, velocity, floor)
end

-- Throws a piece as Throw does, bouncing and lying as `hero` says.
function thrownPieces.ThrowHero(
	pool: TPool,
	template: BasePart,
	color: Color3?,
	position: Vector3,
	velocity: Vector3,
	floor: number,
	hero: THero
)
	local piece = throw(pool, template, color, position, velocity, floor)
	if not piece then return end
	piece.Hero = hero
	local axis = hero.Axis
	if not axis then return end
	piece.Axis = axis
	piece.Angle = 0
	piece.Spin = hero.Spin or piece.Spin
end

local function remove(pool: TPool, index: number)
	local pieces = pool.Pieces
	release(pool, pieces[index])
	pieces[index] = pieces[#pieces]
	pieces[#pieces] = nil
end

-- The floor right under a piece, looked for again from just over it.
local function lookDown(pool: TPool, piece: TPiece, position: Vector3): number
	local lookFrom = position + Vector3.new(0, Tune.FLOOR_LOOK_UP, 0)
	piece.SearchedTo = lookFrom.Y - Tune.FLOOR_SEARCH
	if pool.FlatFloor then return pool.FlatFloor end
	-- Down an open hole: the floor over it is only out of sight.
	if floorGaps.IsOver(position) then return -math.huge end
	return thrownPieces.FloorUnder(lookFrom, pool.FloorParams)
end

-- A piece has come down to its floor: look again right under it (the floor it was thrown over may be a slope's other
-- height), and bounce only when that is where it is. True when it bounced.
local function touchDown(pool: TPool, piece: TPiece, position: Vector3, velocity: Vector3): (Vector3, Vector3, boolean)
	local floor = lookDown(pool, piece, position)
	local isLower = floor < piece.Floor - 0.05
	piece.Floor = floor
	if isLower then return position, velocity, false end

	piece.Bounces += 1
	local hero = piece.Hero
	local rebound = if hero
		then math.min(-velocity.Y * hero.Bounce, hero.ReboundMax)
		else math.min(-velocity.Y * Tune.BOUNCE, Tune.REBOUND_MAX)
	if not hero or not hero.Axis then
		piece.Spin *= 0.5
	elseif piece.Bounces >= hero.Bounces then
		piece.Angle = 0
		piece.Spin = 0
	elseif piece.Bounces == hero.Bounces - 1 then
		-- What is left of its turn is done over its last hop, so it lands upright.
		local hopSeconds = math.max(2 * rebound / (Tune.GRAVITY * (hero.Gravity or 1)), 0.05)
		local wholeTurn = math.pi * 2
		piece.Spin = (math.ceil((piece.Angle + 1) / wholeTurn) * wholeTurn - piece.Angle) / hopSeconds
	end
	return Vector3.new(position.X, floor + piece.Half, position.Z),
		Vector3.new(velocity.X * Tune.FRICTION, rebound, velocity.Z * Tune.FRICTION),
		true
end

-- `timeScale` runs the pieces slower (a match's clock: 0 holds them where they are); nil is real time.
function thrownPieces.Step(pool: TPool, timeScale: number?)
	-- Some fifty pools are stepped a frame, nearly all of them empty: an empty one's clock stands (throw starts it).
	local pieces = pool.Pieces
	if #pieces == 0 then return end
	local realNow = os.clock()
	local dt = math.min(realNow - pool.LastStep, Tune.STEP_MAX) * (timeScale or 1)
	pool.LastStep = realNow
	pool.Clock += dt
	local now = pool.Clock

	local landed = pool.Landed
	-- A pool in another world is not what the player's camera looks at.
	local eye = if pool.FlatFloor then nearView.NOWHERE else nearView.Eye()
	local fall = Vector3.new(0, Tune.GRAVITY * dt, 0)
	local sink = Vector3.new(0, Tune.SINK_SPEED * dt, 0)
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local position = piece.Position
		local toEye = position - eye
		local reach = piece.Reach
		local away = toEye:Dot(toEye)
		if away < reach * reach or piece.Faded > 0 then
			piece.Faded = nearView.Fade(piece.Mover.Part, piece.Faded, math.sqrt(away), reach)
		end
		if piece.RestUntil > 0 then
			if now < piece.RestUntil then continue end
			piece.RestUntil = 0
			piece.SinkUntil = now + (piece.Extent + Tune.SINK_MARGIN) / Tune.SINK_SPEED
		end
		if piece.SinkUntil > 0 then
			if now >= piece.SinkUntil then
				remove(pool, index)
				continue
			end
			position -= sink
		else
			local hero = piece.Hero
			local velocity = piece.Velocity - (if hero and hero.Gravity then fall * hero.Gravity else fall)
			position += velocity * dt
			local room = piece.Room
			if room then
				-- Off a side of its room: back on it, bounced back in.
				local x, z = position.X, position.Z
				local minX, maxX = room.Min.X + piece.Half, room.Max.X - piece.Half
				local minZ, maxZ = room.Min.Y + piece.Half, room.Max.Y - piece.Half
				if x < minX or x > maxX then
					position = Vector3.new(math.clamp(x, minX, maxX), position.Y, z)
					velocity = Vector3.new(-velocity.X * Tune.BOUNCE, velocity.Y, velocity.Z)
				end
				if z < minZ or z > maxZ then
					position = Vector3.new(position.X, position.Y, math.clamp(z, minZ, maxZ))
					velocity = Vector3.new(velocity.X, velocity.Y, -velocity.Z * Tune.BOUNCE)
				end
			end
			-- Thrown off something tall, its floor may be further down than the last look reached.
			if piece.Floor == -math.huge then
				if now - piece.Born >= Tune.FALL_LIFE then
					remove(pool, index)
					continue
				end
				if position.Y < piece.SearchedTo + Tune.FLOOR_LOOK_UP then
					piece.Floor = lookDown(pool, piece, position)
				end
			end

			if velocity.Y < 0 and position.Y - piece.Half <= piece.Floor then
				local isBounce
				position, velocity, isBounce = touchDown(pool, piece, position, velocity)
				local isLast = if hero
					then piece.Bounces >= hero.Bounces
					else piece.Bounces >= Tune.BOUNCES or now - piece.Born >= Tune.LIFE
				-- Only ever on a bounce, so it sinks from the floor and never from the air.
				if isBounce and isLast then
					if hero and hero.Rest > 0 then
						-- Lies where it came down, then sinks.
						piece.RestUntil = now + hero.Rest
						velocity = Vector3.zero
						piece.Spin = 0
					else
						-- Down by its whole size, so even tumbled on a slope it is under before it goes.
						piece.SinkUntil = now + (piece.Extent + Tune.SINK_MARGIN) / Tune.SINK_SPEED
						piece.Spin *= 0.3
					end
				end
				if isBounce and landed then landed(position, piece.Bounces) end
				if isBounce and hero and hero.Struck then hero.Struck(position) end
			end
			piece.Velocity = velocity
		end

		piece.Position = position
		local angle = piece.Angle + piece.Spin * dt
		piece.Angle = angle
		piece.Mover.Joint.Transform = CFrame.fromAxisAngle(piece.Axis, angle) + position
	end
end

return thrownPieces
