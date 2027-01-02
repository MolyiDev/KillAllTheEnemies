-- The Dragon Claw, one on each hand: a rake of either cuts the air in three edges bent round its holder, and that claw leaves
-- the hand and flies on ahead in one piece, a little wider as it goes, through everybody to its reach. Each body takes it once, as
-- its edge gets there: the middle of the bow first, its ends last; a boss takes the three edges one after another. The hands by
-- turns: to the left, to the right, down (narrow, standing up, further), to the right, to the left; and on the sixth both cut an X
-- that flies out the same way, and out of the tear it leaves the giant's claw comes: down on the far left, ahead of its holder,
-- and rakes across everybody in front to the right, throwing them. Which way each flies is settled as it leaves the hand.
-- Where the claw is (`ArcAt`, `Tune.CLAWS`) is said here once: the effects draw that (Client/Utils/meleeFx/DragonClaw).
local MeleeField = require(script.Parent.MeleeField)
local PassivesCore = require(script.Parent.Parent.PassivesCore)

local dragonClaw = {}

-- One claw: when it leaves the hand (seconds after the press). It lies on a round about its holder's chest, HIGH over their
-- feet, from FROM to TO degrees off the way it flies (- where the hand comes from), leaning TILT from level (radians); how big
-- that round is as it leaves and at its reach, how far its edges stand apart then (studs); how far its front flies, and its
-- share of gun.Damage.
export type TClaw = {
	Hit: number,
	Tilt: number,
	From: number,
	To: number,
	High: number,
	Round: number,
	RoundFar: number,
	Gap: number,
	GapFar: number,
	Reach: number,
	Share: number,
}

local SWIPE: TClaw = table.freeze({
	Hit = 0.15,
	Tilt = 0.26,
	From = -72,
	To = 72,
	High = 4,
	Round = 6.9,
	RoundFar = 9.4,
	Gap = 1.1,
	GapFar = 2.2,
	Reach = 34,
	Share = 1,
})
local Tune = table.freeze({
	-- The holder's shots look for a body this near.
	LOOK = 27,
	CLAWS = table.freeze({
		Left = SWIPE,
		Right = SWIPE,
		Down = table.freeze({
			Hit = 0.16,
			Tilt = 1.45,
			From = -70,
			To = 27,
			High = 3.8,
			Round = 6.9,
			RoundFar = 9,
			Gap = 1.5,
			GapFar = 3.6,
			Reach = 42,
			Share = 1,
		}),
		-- The X: two of these, one leaning each way.
		Cross = table.freeze({
			Hit = 0.2,
			Tilt = 0.8,
			From = -64,
			To = 42,
			High = 6.6,
			Round = 8.4,
			RoundFar = 14,
			Gap = 1.2,
			GapFar = 2.3,
			Reach = 36,
			Share = 0.7,
		}),
	}) :: { [string]: TClaw },
	EDGES = 3,
	-- How fast a claw flies (studs a second), and where it starts to cut: a hair behind the holder's middle, so nobody stands
	-- inside it.
	FLIGHT = 100,
	FROM = -1,
	-- It cuts this far past where it is drawn.
	GRACE = 1,
	-- How far a body is knocked, the way the hand went and on ahead (studs).
	ALONG = 2.4,
	AHEAD = 1.2,
	-- A boss takes the three edges one after another, this far apart, each this share of a cut.
	BOSS_APART = 0.045,
	BOSS_SHARE = 0.505,

	-- The giant's claw comes out of the tear the X leaves (CLAWS.Cross) from OUT on: it hauls itself out, is down at HIT, and
	-- across by HIT + SECONDS, from SIDE studs to the left of the way the X was cut to as far to the right, on everybody from NEAR
	-- to FAR ahead. Its holder is free long before: the next rake may land first.
	GIANT = table.freeze({
		Out = 0.225,
		Hit = 0.76,
		Seconds = 0.3,
		Side = 21,
		Near = 3,
		Far = 30.5,
		Share = 2.4,
		BossShare = 2.4,
		Along = 7,
		Lift = 34,
	}),
	-- The order they come in: right hand, left, right, left, right, both. Each rake turns the body so that the other hand is drawn
	-- back for the next.
	KINDS = table.freeze({ "Left", "Right", "Down", "Right", "Left", "Giant" }),
})
dragonClaw.Tune = Tune

type TFlight = {
	Kind: string,
	At: number,
	Feet: Vector3,
	Way: Vector3,
	-- Whom it has cut.
	Cut: { [any]: true },
	-- What a boss has still to take: its id, when, and its share.
	Owed: { { Id: any, At: number, Share: number } },
	Area: number,
}
type TSelf = { Pressed: { { At: number, Kind: string } }, Flights: { TFlight } }

function dragonClaw.Pick(_gun: any, count: number, _isAsked: boolean): string
	return Tune.KINDS[(count - 1) % #Tune.KINDS + 1]
end

function dragonClaw.Reach(gun: any): number
	return Tune.LOOK * PassivesCore.Area(gun)
end

-- When the hands' own blow lands (the 6th's is the X; its giant is down at GIANT.Hit).
function dragonClaw.HitAfter(kind: string): number
	return if kind == "Giant" then Tune.CLAWS.Cross.Hit else Tune.CLAWS[kind].Hit
end

-- Which way the hand goes: 1 to the left, -1 to the right, 0 down and for the X.
function dragonClaw.Side(kind: string): number
	return if kind == "Left" then 1 elseif kind == "Right" or kind == "Giant" then -1 else 0
end

-- A claw of `kind` whose front has flown `flown` studs: how big its round is, how far ahead of its holder that round's middle
-- is, and how far its edges stand apart. `area` its holder's.
function dragonClaw.ArcAt(kind: string, flown: number, area: number): (number, number, number)
	local claw = Tune.CLAWS[kind]
	local whole = (claw.Reach - claw.Round) * area
	local share = math.clamp(flown / whole, 0, 1)
	local round = (claw.Round + (claw.RoundFar - claw.Round) * share) * area
	-- Its front goes at the pace whatever its round does.
	return round,
		math.clamp(flown, 0, whole) + claw.Round * area - round,
		(claw.Gap + (claw.GapFar - claw.Gap) * share) * area
end

-- How long a claw of `kind` flies (seconds).
function dragonClaw.FlightOf(kind: string, area: number): number
	local claw = Tune.CLAWS[kind]
	return (claw.Reach - claw.Round) * area / Tune.FLIGHT
end

-- How far across (studs, + to the left) the giant's talons are `since` seconds after they came down: through everybody with
-- all the speed they fell with, and slower as they dig. `area` its holder's.
function dragonClaw.GiantAt(since: number, area: number): number
	local u = math.clamp(since / Tune.GIANT.Seconds, 0, 1)
	return Tune.GIANT.Side * area * (1 - 2 * (1 - (1 - u) ^ 1.9))
end

function dragonClaw.New(_gun: any): TSelf
	return { Pressed = {}, Flights = {} }
end

function dragonClaw.Cast(self: TSelf, field: MeleeField.TField, _gun: any, cast: MeleeField.TCast)
	table.insert(self.Pressed, {
		At = field.Now + dragonClaw.HitAfter(cast.Kind),
		Kind = if cast.Kind == "Giant" then "Cross" else cast.Kind,
	})
end

local ids: { any } = {}
local one: { any } = {}

local function deal(field: MeleeField.TField, gun: any, flight: TFlight, share: number)
	if #ids == 0 then return end
	field.Deal(ids, gun.Damage * share)
	local shove = PassivesCore.Shove(gun)
	local left = Vector3.new(flight.Way.Z, 0, -flight.Way.X)
	local side = dragonClaw.Side(flight.Kind)
	for _, id in ids do
		if flight.Kind == "Giant" then
			field.Push(id, -left, Tune.GIANT.Along * shove)
			field.Hop(id, Tune.GIANT.Lift)
			continue
		end
		local push = left * side * Tune.ALONG + flight.Way * Tune.AHEAD
		field.Push(id, push.Unit, push.Magnitude * shove)
	end
end

local function payBosses(field: MeleeField.TField, gun: any, flight: TFlight)
	for index = #flight.Owed, 1, -1 do
		local owed = flight.Owed[index]
		if field.Now < owed.At then continue end
		table.remove(flight.Owed, index)
		one[1] = owed.Id
		field.Deal(one, gun.Damage * Tune.BOSS_SHARE * owed.Share)
	end
end

-- True once it is at its reach and nothing is owed.
local function fly(field: MeleeField.TField, gun: any, flight: TFlight): boolean
	local claw = Tune.CLAWS[flight.Kind]
	local flown = (field.Now - flight.At) * Tune.FLIGHT
	local round, out, gap = dragonClaw.ArcAt(flight.Kind, flown, flight.Area)
	-- How far to its side an edge reaches: along the round as it leans, and the edges beside each other as it stands up.
	local lean, stand = math.cos(claw.Tilt), math.sin(claw.Tilt)
	local low, high = math.sin(math.rad(claw.From)), math.sin(math.rad(claw.To))
	local along = round * lean * math.max(high, -low)
	-- Standing up, what is over everybody's heads cuts nobody.
	if flight.Kind == "Down" then along = 0 end
	local half = along + gap * stand + Tune.GRACE
	table.clear(ids)
	for _, body in field.Near(flight.Feet, out + round + half) do
		if flight.Cut[body.Id] then continue end
		local ahead, across = MeleeField.Split(flight.Feet, flight.Way, body.Feet)
		if ahead < Tune.FROM - body.Radius or math.abs(across) > half + body.Radius then continue end
		-- The bow is at its middle first, its ends lie back.
		local off = if along > 0
			then math.min(math.max(math.abs(across) - body.Radius, 0), along) / (round * lean)
			else 0
		if ahead - body.Radius > out + round * math.sqrt(1 - off * off) + Tune.GRACE then continue end
		flight.Cut[body.Id] = true
		if body.IsBoss then
			for edge = 1, Tune.EDGES do
				table.insert(
					flight.Owed,
					{ Id = body.Id, At = field.Now + (edge - 1) * Tune.BOSS_APART, Share = claw.Share }
				)
			end
			continue
		end
		ids[#ids + 1] = body.Id
	end
	deal(field, gun, flight, claw.Share)
	payBosses(field, gun, flight)
	return flown >= (claw.Reach - claw.Round) * flight.Area and #flight.Owed == 0
end

local function rakeAcross(field: MeleeField.TField, gun: any, flight: TFlight): boolean
	local giant = Tune.GIANT
	local since = field.Now - flight.At
	-- Still on its way down.
	if since < 0 then return false end
	local at = dragonClaw.GiantAt(since, flight.Area) - Tune.GRACE
	local side, far = giant.Side * flight.Area, giant.Far * flight.Area
	table.clear(ids)
	for _, body in field.Near(flight.Feet, far + side) do
		if flight.Cut[body.Id] then continue end
		local ahead, across = MeleeField.Split(flight.Feet, flight.Way, body.Feet)
		if ahead < giant.Near - body.Radius or ahead > far + body.Radius then continue end
		if math.abs(across) > side + Tune.GRACE + body.Radius or across + body.Radius < at then continue end
		flight.Cut[body.Id] = true
		if body.IsBoss then
			one[1] = body.Id
			field.Deal(one, gun.Damage * giant.BossShare)
			continue
		end
		ids[#ids + 1] = body.Id
	end
	deal(field, gun, flight, giant.Share)
	return since >= giant.Seconds
end

function dragonClaw.Step(self: TSelf, field: MeleeField.TField, gun: any)
	for index = #self.Flights, 1, -1 do
		local flight = self.Flights[index]
		local isOver = if flight.Kind == "Giant" then rakeAcross(field, gun, flight) else fly(field, gun, flight)
		if isOver then table.remove(self.Flights, index) end
	end
	local pressed = self.Pressed[1]
	if not pressed or field.Now < pressed.At then return end
	table.remove(self.Pressed, 1)
	local function send(kind: string, at: number)
		table.insert(self.Flights, {
			Kind = kind,
			At = at,
			Feet = field.Feet,
			Way = field.Way,
			Cut = {},
			Owed = {},
			Area = PassivesCore.Area(gun),
		})
	end
	send(pressed.Kind, field.Now)
	-- What the X opened is settled with it: the giant comes down where that was cut, wherever its holder has gone since.
	if pressed.Kind == "Cross" then send("Giant", field.Now + Tune.GIANT.Hit - Tune.CLAWS.Cross.Hit) end
end

return table.freeze(dragonClaw)
