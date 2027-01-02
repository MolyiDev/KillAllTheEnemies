-- Bodies flung high by an ability (a Bounce Pad), as every client draws them from one word of the server: where each comes
-- down and in how long. Up BouncePadCore's arc, tumbling head over heels the way it flies, flat on its face or its back
-- as it lands, rocking there, then up on its feet and given back to its packets. A body flung again as it lands goes on
-- from the turn it is in. And the ones on the floor by it (Nudge): pressed down by a slap and springing back, hopping as
-- the floor is slapped beside them, bowled over by one that lands on them. Timed on the enemy clock, as the server's fall
-- is. AbilityController's Bodies are who it moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local blasts = require(script.Parent.blasts)
local BouncePadCore = require(ReplicatedStorage.GlobalShared.Core.BouncePadCore)

local flungBodies = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local QUARTER = math.pi / 2
local FULL = math.pi * 2

local Tune = table.freeze({
	-- Whole turns in the air by which bounce it is, and a quarter more (on its face) or less (on its back).
	TURNS = table.freeze({ 1, 2, 2 }),
	-- It leaves the pose it stood in over this share of the flight, and straightens out to lie flat over the last of it.
	LOOSEN = 0.16,
	FLATTEN = 0.2,
	-- It rolls about its own length as it goes, up to this much either way.
	ROLL = math.rad(38),
	-- Its middle over the floor as it lies there, as a share of its half width.
	THIN = 0.55,
	-- Down: pressed SINK studs into the splat, thrown back up HOP and rocking ROCK about its middle, dying out.
	SINK = 0.45,
	HOP = 0.8,
	RING = 21,
	RING_DAMP = 6.5,
	ROCK = math.rad(17),
	-- It lies there this long, then is on its feet again over RISE, a little past upright before it settles.
	LIE = 0.42,
	RISE = 0.34,
	OVER = 1.9,
	-- Come down on the pad it waits this long, pressed into it, for the server to say it goes up again.
	WAIT = 0.2,
	-- One killed this near its landing was killed by it.
	NEAR = 0.25,
	-- What its landing kills is slammed flat, not thrown: a blast this wide with its up turned down (blasts).
	SLAM = 2,
	SLAM_LIFT = -0.7,
	SLAM_AHEAD = 0.12,
	CHEST = 2.5,
	HALF = 1,
	-- Nudges: seconds each lasts. A dip goes DIP studs into the floor at once, leaning DIP_LEAN off the blow, and rings back.
	-- A hop is HOPS studs up. One bowled over is on its back in BOWL_FALLS of its time, and up from BOWL_RISES.
	DIP_SECONDS = 0.36,
	DIP = 1.25,
	DIP_LEAN = 0.3,
	HOP_SECONDS = 0.34,
	HOPS = 2.1,
	HOP_LEAN = 0.22,
	BOWL_SECONDS = 0.8,
	BOWL_FALLS = 0.22,
	BOWL_RISES = 0.62,
	BOWL_UP = 0.9,
})

type TToken = { Kind: TNudge, At: number, Seconds: number }
export type TNudge = "Dip" | "Hop" | "Bowl"

export type TFlight = {
	Id: number,
	To: Vector3,
	Seconds: number,
	Bounce: number,
	-- It comes down on the pad, to be thrown again.
	IsCaught: boolean,
	-- Told as it is down, on the frame it is drawn there, dead or alive: answers whether the pad really has it (one
	-- gone meanwhile leaves it lying).
	OnDown: (at: Vector3, isCaught: boolean) -> boolean,
}

type TBody = {
	Flight: TFlight,
	From: Vector3,
	Height: number,
	LeftAt: number,
	-- How it stood on the floor, the turn it left in (another as it is thrown again), the way it flies (flat) and the axis it goes head over heels about, how far round it goes in
	-- all, and its roll.
	Stand: CFrame,
	Start: CFrame,
	Way: Vector3,
	Axis: Vector3,
	Turn: number,
	Roll: number,
	Chest: number,
	Half: number,
	Drawn: CFrame,
	IsDown: boolean,
	IsSlammed: boolean,
}

export type TBodies = {
	GetCFrame: (id: number) -> CFrame?,
	Shape: (id: number) -> (vector?, boolean),
	Fly: (id: number, driver: (() -> (CFrame?, CFrame?))?) -> (),
	IdsNear: (at: Vector3, radius: number) -> { number },
}

local bodies: { [number]: TBody } = {}
-- Who is nudged, by a token of the nudge: a newer one, or a flight, takes its place.
local nudged: { [number]: TToken } = {}
local waiting: { { At: number, Id: number, Token: TToken, Start: () -> () } } = {}
-- Who is somebody else's to draw (Hold).
local held: { [number]: true } = {}
local clock = 0
local random = Random.new()

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Its turn when it has gone `angle` round (0: on its feet, facing the way it flies).
local function turnOf(body: TBody, angle: number, roll: number): CFrame
	local upright = CFrame.fromMatrix(Vector3.zero, UP:Cross(body.Way), UP, body.Way)
	return CFrame.fromAxisAngle(body.Axis, angle) * upright * CFrame.Angles(0, roll, 0)
end

-- `turned` with its middle at `middle`, as its feet's frame.
local function framed(body: TBody, middle: Vector3, turned: CFrame): CFrame
	return CFrame.new(middle) * turned * CFrame.new(0, -body.Chest, 0)
end

local function flyFrame(body: TBody, share: number): (CFrame, CFrame)
	local feet = body.From:Lerp(body.Flight.To, share) + UP * BouncePadCore.Lift(body.Height, share)
	local flat = smooth((share - 1 + Tune.FLATTEN) / Tune.FLATTEN)
	local over = body.Chest + (body.Half * Tune.THIN - body.Chest) * flat
	local turned = turnOf(body, body.Turn * share, body.Roll * math.sin(math.pi * share))
	if share < Tune.LOOSEN then turned = body.Start:Lerp(turned, smooth(share / Tune.LOOSEN)) end
	return CFrame.new(feet) * body.Stand, framed(body, feet + UP * over, turned)
end

-- Lying where it came down, then getting up; nil once it is on its feet.
local function lieFrame(body: TBody, since: number): (CFrame?, CFrame?)
	local at = body.Flight.To
	if body.Flight.IsCaught then
		if since > Tune.WAIT then return nil, nil end
		local press = Tune.SINK * math.sin(math.min(since / Tune.WAIT, 1) * QUARTER) * 2
		return CFrame.new(at) * body.Stand,
			framed(body, at + UP * (body.Half * Tune.THIN - press), turnOf(body, body.Turn, 0))
	end

	local ring = math.exp(-since * Tune.RING_DAMP)
	local bob = if since < 0.05
		then -Tune.SINK
		else math.abs(math.sin((since - 0.05) * Tune.RING * 0.5)) * Tune.HOP * ring - Tune.SINK * ring
	local rock = math.sin(since * Tune.RING) * Tune.ROCK * ring
	local low = body.Half * Tune.THIN + bob
	local rise = (since - Tune.LIE) / Tune.RISE
	if rise >= 1 then return nil, nil end
	local angle = body.Turn + rock
	if rise > 0 then
		-- The short way back up: a face down pushes itself off the floor, a back rolls up onto its feet.
		local left = 1 - rise
		local up = 1 - left * left * ((Tune.OVER + 1) * left - Tune.OVER)
		local upright = math.round(body.Turn / FULL) * FULL
		angle += (upright - body.Turn) * up
		low += (body.Chest - low) * math.min(up, 1.06)
	end
	return CFrame.new(at) * body.Stand, framed(body, at + UP * low, turnOf(body, angle, 0))
end

local function down(body: TBody)
	if body.IsDown then return end
	body.IsDown = true
	body.Flight.IsCaught = body.Flight.OnDown(body.Flight.To, body.Flight.IsCaught)
end

local function drive(body: TBody): (CFrame?, CFrame?)
	if bodies[body.Flight.Id] ~= body then return nil, nil end
	local since = clock - body.LeftAt
	local flight = body.Flight
	local ground: CFrame?, drawn: CFrame?
	if since < flight.Seconds then
		ground, drawn = flyFrame(body, math.max(since, 0) / flight.Seconds)
	else
		ground, drawn = lieFrame(body, since - flight.Seconds)
	end
	if drawn then body.Drawn = drawn end
	if not ground then bodies[flight.Id] = nil end
	return ground, drawn
end

-- Body `id` is somebody else's to draw from now on (a Giant Slime's meal), and no flight or nudge takes it; or with false
-- anybody's again. One this client has not seen come down yet is down: the server had it so.
function flungBodies.Hold(id: number, isHeld: boolean)
	held[id] = if isHeld then true else nil
	if not isHeld then return end
	nudged[id] = nil
	local body = bodies[id]
	if not body then return end
	bodies[id] = nil
	down(body)
end

-- Flings the body `flight` names from where this client draws it, now; one it does not draw, or held, is left alone.
function flungBodies.Fling(on: TBodies, flight: TFlight)
	if held[flight.Id] then return end
	local frame = on.GetCFrame(flight.Id)
	local before = bodies[flight.Id]
	if not frame then
		bodies[flight.Id] = nil
		return
	end
	-- Thrown again before this client saw it come down.
	if before then down(before) end

	local shape = on.Shape(flight.Id)
	local across = (flight.To - frame.Position) * FLAT
	local angle = random:NextNumber(0, 2 * math.pi)
	local way = if across.Magnitude > 0.5 then across.Unit else Vector3.new(math.cos(angle), 0, math.sin(angle))
	local turn = Tune.TURNS[math.min(flight.Bounce, #Tune.TURNS)] * FULL
		+ QUARTER * (if random:NextNumber() < 0.5 then 1 else -1)
	local body: TBody = {
		Flight = flight,
		From = frame.Position,
		Height = BouncePadCore.Height(flight.Seconds),
		LeftAt = clock,
		Stand = if before then before.Stand else frame.Rotation,
		Start = if before then before.Drawn.Rotation else frame.Rotation,
		Way = way,
		Axis = UP:Cross(way),
		Turn = turn,
		Roll = random:NextNumber(-Tune.ROLL, Tune.ROLL),
		Chest = if shape then shape.y * 0.5 else Tune.CHEST,
		Half = if shape then shape.z else Tune.HALF,
		Drawn = frame,
		IsDown = false,
		IsSlammed = false,
	}
	bodies[flight.Id] = body
	nudged[flight.Id] = nil
	on.Fly(flight.Id, function()
		return drive(body)
	end)
end

-- How it stands `share` of the way through a nudge: how high, and how far it leans the way it was struck.
local function nudgeAt(kind: TNudge, share: number, half: number): (number, number)
	if kind == "Dip" then
		local ring = math.cos(share * math.pi * 3) * (1 - share) * (1 - share)
		return -Tune.DIP * math.max(ring, -0.3),
			Tune.DIP_LEAN * math.sin(math.pi * math.min(share * 1.6, 1)) * (1 - share)
	elseif kind == "Hop" then
		return Tune.HOPS * 4 * share * (1 - share), Tune.HOP_LEAN * math.sin(math.pi * share)
	end
	local over = if share < Tune.BOWL_FALLS
		then math.sin(share / Tune.BOWL_FALLS * QUARTER)
		else 1 - smooth((share - Tune.BOWL_RISES) / (1 - Tune.BOWL_RISES))
	local up = if share < Tune.BOWL_FALLS then math.sin(share / Tune.BOWL_FALLS * math.pi) * Tune.BOWL_UP else 0
	-- On its back it lies its own half depth over the floor.
	return up + half * Tune.THIN * over, QUARTER * over
end

-- Body `id`, on its feet, is struck by something at `from`: `kind` says how it takes it. One in the air or held, a boss,
-- or one bowled over already is left alone.
function flungBodies.Nudge(on: TBodies, id: number, kind: TNudge, from: Vector3, delay: number?)
	local before = nudged[id]
	if held[id] or bodies[id] or (before and before.Kind == "Bowl") then return end
	local frame = on.GetCFrame(id)
	local shape, isBoss = on.Shape(id)
	if not frame or isBoss or (shape and shape.y > 9) then return end
	local across = (frame.Position - from) * FLAT
	local way = if across.Magnitude > 0.2 then across.Unit else -frame.ZVector
	local axis = UP:Cross(way)
	local half = if shape then shape.z else Tune.HALF
	local seconds = if kind == "Dip"
		then Tune.DIP_SECONDS
		elseif kind == "Hop" then Tune.HOP_SECONDS
		else Tune.BOWL_SECONDS
	local token: TToken = { Kind = kind, At = clock + (delay or 0), Seconds = seconds }
	nudged[id] = token
	-- Its walk goes on until the blow is at it.
	local function start()
		local ground = on.GetCFrame(id)
		if not ground then
			nudged[id] = nil
			return
		end
		on.Fly(id, function(): (CFrame?, CFrame?)
			if nudged[id] ~= token then return nil, nil end
			local share = (clock - token.At) / seconds
			if share >= 1 then
				nudged[id] = nil
				return nil, nil
			end
			local high, lean = nudgeAt(kind, math.max(share, 0), half)
			local turned = CFrame.fromAxisAngle(axis, lean) * ground.Rotation
			return ground, CFrame.new(ground.Position + UP * high) * turned
		end)
	end
	if not delay or delay <= 0 then
		start()
	else
		table.insert(waiting, { At = token.At, Id = id, Token = token, Start = start })
	end
end

-- How deep body `id` is pressed into the floor by a dip now (studs), for what sits on it.
function flungBodies.DipOf(id: number): number
	local token = nudged[id]
	if not token or token.Kind ~= "Dip" then return 0 end
	return (nudgeAt("Dip", math.clamp((clock - token.At) / token.Seconds, 0, 1), 1))
end

-- Whether `id` is in the air, or lying from it.
function flungBodies.IsUp(id: number): boolean
	return bodies[id] ~= nil
end

-- Body `id` went down (Bodies.Killed): killed by its landing it still lands, shot out of the air it does not.
function flungBodies.Killed(id: number)
	held[id] = nil
	nudged[id] = nil
	local body = bodies[id]
	if not body then return end
	bodies[id] = nil
	if math.abs(clock - body.LeftAt - body.Flight.Seconds) <= Tune.NEAR then down(body) end
end

-- One frame on, to the enemy clock's `now`.
function flungBodies.Step(now: number)
	clock = now
	for index = #waiting, 1, -1 do
		local each = waiting[index]
		if now < each.At then continue end
		table.remove(waiting, index)
		if nudged[each.Id] == each.Token then each.Start() end
	end
	for id, token in nudged do
		-- Its driver was taken off it by another.
		if now > token.At + token.Seconds + 0.5 then nudged[id] = nil end
	end
	for id, body in bodies do
		local left = body.LeftAt + body.Flight.Seconds - now
		if not body.IsSlammed and left <= Tune.SLAM_AHEAD and not body.Flight.IsCaught then
			body.IsSlammed = true
			blasts.Add(body.Flight.To + UP * body.Chest, Tune.SLAM, nil, Tune.SLAM_LIFT)
		end
		if left <= 0 then down(body) end
		-- Its driver was taken off it by another (a scene): it would stay here for good.
		if left < -2 then bodies[id] = nil end
	end
end

return flungBodies
