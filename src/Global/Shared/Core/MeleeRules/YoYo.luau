-- The Yo-Yo: thrown down the aim right through the crowd, cutting everybody it goes through, to the nearest place where it bites
-- about as many as it can, or to the end of its string; there it spins, biting everything round it and drawing it in, going along
-- with where its holder looks; then it is yanked home to a hand that has moved, through everybody again, harder. One out at a time.
-- The throw's times and places are the functions here, on numbers alone: yoyoMotion draws the disc by the same ones, so all
-- a client must be told is how far it goes (Tell STOPPED, its studs down the lane, as it leaves the hand).
local MeleeField = require(script.Parent.MeleeField)

local rule = {}

local Tune = table.freeze({
	-- Seconds after the press it leaves the hand; how fast it goes out (studs a second).
	LEAVES = 0.08,
	SPEED = 90,
	-- It goes this far when nobody is worth stopping for, and never stops nearer.
	LANE = 16,
	NEAREST = 9,
	-- Nobody worth stopping at: it goes this far.
	EMPTY = 10,
	-- A boss alone does not let it through: it grinds on his front, this near its holder at the least.
	NEAREST_BOSS = 5,
	HALF = 1.3,
	-- It stops INTO studs past a body's near side: the nearest one in the lane that has at least ENOUGH of the most bodies any
	-- stop would bite.
	INTO = 2,
	ENOUGH = 0.7,
	-- It spins this long, and from FIRST_BITE on (clear of the cut it came in with) every BITE_EVERY bites whoever is within
	-- GRIND of it: four times.
	SPINS = 0.3,
	FIRST_BITE = 0.04,
	BITE_EVERY = 0.085,
	GRIND = 2.7,
	-- The way home: HOME_LEAST seconds and HOME_STUD more a stud, faster and faster (HOME_PULL).
	HOME_LEAST = 0.1,
	HOME_STUD = 0.0062,
	HOME_PULL = 1.6,
	-- While it spins it is drawn this fast toward where its holder looks, never nearer them than CLOSE nor further than FAR.
	FOLLOW = 18,
	CLOSE = 6,
	FAR = 20,
	-- Shares of gun.Damage: the disc going through on the way out and on the way home, and a bite; how far a bite draws a body in.
	OUT = 0.7,
	BACK = 0.8,
	BITE = 0.3,
	DRAW = 0.45,
	-- Whom it goes through on the way to that body is knocked aside until their middle is this far off its line: it is open behind it,
	-- so the disc is seen down the crosshair.
	OPEN = 1.5,
	-- The least between two throws: the longest one, out, spun and home.
	WAIT = 0.82,
})
rule.Tune = Tune
rule.STOPPED = 1

type TOut = {
	PressedAt: number,
	Kind: string,
	-- "Held" until it leaves, then "Out", "Spin" and "Home".
	Phase: string,
	From: Vector3,
	Way: Vector3,
	-- How far down the lane it stops.
	Stop: number,
	At: Vector3,
	SpunAt: number,
	NextBite: number,
	HomeFrom: Vector3,
	HomeAt: number,
	Hit: { [any]: boolean },
}
type TSelf = { Out: TOut? }

-- How much wider than its record its holder's passives make it (PassivesCore.Area).
local function areaOf(gun: any): number
	return gun.AreaScale or 1
end

function rule.Pick(_gun: any, count: number, _isAsked: boolean): string
	return if count % 2 == 1 then "Over" else "Side"
end

function rule.Reach(gun: any): number
	return Tune.LANE * areaOf(gun)
end

function rule.Wait(_gun: any): number
	return Tune.WAIT
end

-- ================================================================ Where it is (the drawing asks these too)

-- Seconds a flight of `studs` out takes (a wider reach flies faster, never longer), and one home.
function rule.OutSeconds(studs: number, area: number): number
	return studs / (Tune.SPEED * area)
end
function rule.HomeSeconds(studs: number, area: number): number
	return Tune.HOME_LEAST + Tune.HOME_STUD * studs / area
end
-- The share of the way home gone, `share` of its seconds in.
function rule.HomeShare(share: number): number
	return math.clamp(share, 0, 1) ^ Tune.HOME_PULL
end
-- Where a spinning disc at `at` is `dt` later: drawn round toward where the holder at `feet` looks, on its string.
function rule.Follow(at: Vector3, feet: Vector3, way: Vector3, studs: number, dt: number): Vector3
	local wanted = feet + way * studs
	local dx, dz = wanted.X - at.X, wanted.Z - at.Z
	local far = math.sqrt(dx * dx + dz * dz)
	local step = if far > 1e-3 then math.min(Tune.FOLLOW * dt / far, 1) else 0
	local x, z = at.X + dx * step - feet.X, at.Z + dz * step - feet.Z
	local long = math.sqrt(x * x + z * z)
	if long < 1e-3 then return feet + way * Tune.CLOSE end
	local held = math.clamp(long, Tune.CLOSE, math.max(Tune.FAR, studs)) / long
	return Vector3.new(feet.X + x * held, at.Y, feet.Z + z * held)
end

-- How far down the lane it stops for a body whose near side is `near` studs ahead.
function rule.StopFor(near: number, area: number, isBoss: boolean): number
	return math.clamp(near + Tune.INTO, if isBoss then Tune.NEAREST_BOSS else Tune.NEAREST, Tune.LANE * area)
end

type TLined = { Id: any, Feet: Vector3, Radius: number, Near: number, IsBoss: boolean }
local lined: { TLined } = {}

-- Whom it goes on to from `feet` along `way`: the nearest boss in the lane, else the nearest body worth stopping at; nil: nobody
-- that far.
local function goal(field: MeleeField.TField, area: number, feet: Vector3, way: Vector3): TLined?
	local half, lane = Tune.HALF * area, Tune.LANE * area
	local grind = Tune.GRIND * area
	table.clear(lined)
	for _, body in field.Near(feet + way * (lane / 2), lane / 2 + half + grind) do
		if not MeleeField.InLane(feet, way, body.Feet, body.Radius, 0, lane, half + grind) then continue end
		local ahead = MeleeField.Split(feet, way, body.Feet)
		if ahead <= 0 then continue end
		lined[#lined + 1] = {
			Id = body.Id,
			Feet = body.Feet,
			Radius = body.Radius,
			Near = ahead - body.Radius,
			IsBoss = body.IsBoss,
		}
	end
	local boss: TLined? = nil
	for _, body in lined do
		if not body.IsBoss or (boss and boss.Near <= body.Near) then continue end
		if MeleeField.InLane(feet, way, body.Feet, body.Radius, 0, lane, half) then boss = body end
	end
	if boss then return boss end
	local most, best, bestStop = 0, nil, math.huge
	for pass = 1, 2 do
		for _, body in lined do
			-- One it goes through itself, far enough out that it is what the stop is for. The nearest: its work is done where it is seen.
			if not MeleeField.InLane(feet, way, body.Feet, body.Radius, 0, lane, half) then continue end
			local stop = rule.StopFor(body.Near, area, false)
			local at = feet + way * stop
			local dx, dz = body.Feet.X - at.X, body.Feet.Z - at.Z
			if math.sqrt(dx * dx + dz * dz) > grind + body.Radius then continue end
			local bites = 0
			for _, other in lined do
				local ox, oz = other.Feet.X - at.X, other.Feet.Z - at.Z
				local reach = grind + other.Radius
				if ox * ox + oz * oz <= reach * reach then
					bites += 1
				end
			end
			if pass == 1 then
				most = math.max(most, bites)
			elseif bites >= most * Tune.ENOUGH and stop < bestStop then
				best, bestStop = body, stop
			end
		end
	end
	return best
end

-- Whom a throw now would go on to (the holder's motion draws it stopping there before the server has said so).
function rule.Aim(field: MeleeField.TField, gun: any): MeleeField.TSeen?
	local found = goal(field, areaOf(gun), field.Feet, field.Way)
	return if found then field.Find(found.Id) else nil
end

-- ================================================================ The throw

function rule.New(_gun: any): TSelf
	return { Out = nil }
end

function rule.Cast(self: TSelf, field: MeleeField.TField, gun: any, cast: MeleeField.TCast)
	self.Out = {
		PressedAt = field.Now,
		Kind = cast.Kind,
		Phase = "Held",
		From = field.Feet,
		Way = field.Way,
		Stop = Tune.EMPTY * areaOf(gun),
		At = field.Feet,
		SpunAt = 0,
		NextBite = 0,
		HomeFrom = field.Feet,
		HomeAt = 0,
		Hit = {},
	}
end

local ids: { any } = {}

-- Whoever stands in the disc's way from `from` to `to` and has not been gone through on this flight.
local function goThrough(
	field: MeleeField.TField,
	gun: any,
	out: TOut,
	from: Vector3,
	to: Vector3,
	half: number,
	share: number
)
	local way = MeleeField.Toward(from, to, out.Way)
	local long = (Vector3.new(to.X, 0, to.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
	table.clear(ids)
	for _, body in field.Near((from + to) / 2, long / 2 + half) do
		if out.Hit[body.Id] then continue end
		if not MeleeField.InLane(from, way, body.Feet, body.Radius, 0, long, half) then continue end
		out.Hit[body.Id] = true
		ids[#ids + 1] = body.Id
	end
	if #ids == 0 then return end
	field.Deal(ids, gun.Damage * share)
	for _, id in ids do
		local body = field.Find(id)
		if not body then continue end
		local ahead, across = MeleeField.Split(field.Feet, out.Way, body.Feet)
		-- Not the one it stops in.
		if ahead > out.Stop - Tune.INTO + 0.5 or math.abs(across) >= Tune.OPEN then continue end
		-- One dead ahead goes the way the rim turns.
		local sign = if math.abs(across) > 0.25 then math.sign(across) elseif out.Kind == "Side" then 1 else -1
		field.Push(id, Vector3.new(out.Way.Z, 0, -out.Way.X) * sign, Tune.OPEN - across * sign)
	end
end

local function bite(field: MeleeField.TField, gun: any, out: TOut, area: number)
	table.clear(ids)
	local pulls: { Vector3 } = {}
	for _, body in field.Near(out.At, Tune.GRIND * area) do
		ids[#ids + 1] = body.Id
		pulls[#pulls + 1] = Vector3.new(out.At.X - body.Feet.X, 0, out.At.Z - body.Feet.Z)
	end
	if #ids == 0 then return end
	field.Deal(ids, gun.Damage * Tune.BITE)
	for index, pull in pulls do
		local far = pull.Magnitude
		if far > 0.8 then field.Push(ids[index], pull / far, Tune.DRAW) end
	end
end

function rule.Step(self: TSelf, field: MeleeField.TField, gun: any)
	local out = self.Out
	if not out then return end
	local area = areaOf(gun)
	local half = Tune.HALF * area
	local age = field.Now - out.PressedAt

	if out.Phase == "Held" then
		if age < Tune.LEAVES then return end
		-- From where they stand and face as it leaves them.
		out.Phase, out.From, out.Way, out.At = "Out", field.Feet, field.Way, field.Feet
		local found = goal(field, area, out.From, out.Way)
		if found then out.Stop = rule.StopFor(found.Near, area, found.IsBoss) end
		field.Tell(rule.STOPPED, math.round(out.Stop * 100), out.From + out.Way * out.Stop)
	end

	if out.Phase == "Out" then
		local gone = math.min((age - Tune.LEAVES) * Tune.SPEED * area, out.Stop)
		local to = out.From + out.Way * gone
		goThrough(field, gun, out, out.At, to, half, Tune.OUT)
		out.At = to
		if gone < out.Stop then return end
		out.Phase, out.SpunAt = "Spin", out.PressedAt + Tune.LEAVES + rule.OutSeconds(out.Stop, area)
		out.NextBite = out.SpunAt + Tune.FIRST_BITE
	end

	if out.Phase == "Spin" then
		out.At = rule.Follow(out.At, field.Feet, field.Way, out.Stop, field.Dt)
		if field.Now >= out.NextBite and out.NextBite < out.SpunAt + Tune.SPINS then
			out.NextBite += Tune.BITE_EVERY
			bite(field, gun, out, area)
		end
		if field.Now < out.SpunAt + Tune.SPINS then return end
		out.Phase, out.HomeFrom, out.HomeAt = "Home", out.At, out.SpunAt + Tune.SPINS
		table.clear(out.Hit)
	end

	local far = (out.HomeFrom - field.Feet) * Vector3.new(1, 0, 1)
	local share = (field.Now - out.HomeAt) / rule.HomeSeconds(far.Magnitude, area)
	local to = out.HomeFrom:Lerp(field.Feet, rule.HomeShare(share))
	goThrough(field, gun, out, out.At, to, half, Tune.BACK)
	out.At = to
	if share >= 1 then self.Out = nil end
end

return table.freeze(rule)
