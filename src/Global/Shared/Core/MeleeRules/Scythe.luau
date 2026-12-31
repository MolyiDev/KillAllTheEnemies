-- The Scythe: slow, wide, low sweeps, left then right, each body cut as the edge gets to it; and the crescent it cuts leaves
-- the blade and flies on out over the crowd, cutting what the blade did not reach. A body left under a fifth of its
-- health is reaped on the spot (never a boss). A sweep that killed, or cut a boss, lights one more of the blade's six
-- cells (told as code 1); full, the next press is the Harvest: all the way round its holder, further and harder. Its
-- first death lights the first cell again.
local MeleeField = require(script.Parent.MeleeField)
local PassivesCore = require(script.Parent.Parent.PassivesCore)

local rule = {}

-- One kind of sweep: when the edge sets off and for how long it goes (seconds after the press: the aim is crossed half
-- way), how far either side of the aim (degrees), how far out the blade itself cuts and how far its crescent flies on to
-- (studs), its share of gun.Damage, the share of its health
-- a body is reaped under, and how far one is shoved (along the edge's way, and outward).
export type TSweep = {
	From: number,
	Seconds: number,
	Half: number,
	Blade: number,
	Reach: number,
	Share: number,
	Reap: number,
	Along: number,
	Out: number,
}
local Tune = table.freeze({
	CELLS = 6,
	-- What Tell says: how many cells are lit.
	TOLD_CELLS = 1,
	-- The holder's shots look for a body this near.
	LOOK = 22,
	-- How fast the crescent flies on past the blade (studs a second).
	FLIGHT = 100,
	-- A hair over what is left of a body reaped, so no crumb of a number stands.
	OVER = 1.001,
	SWEEPS = table.freeze({
		Left = table.freeze({
			From = 0.19,
			Seconds = 0.16,
			Half = 105,
			Blade = 12,
			Reach = 24,
			Share = 1,
			Reap = 0.2,
			Along = 2,
			Out = 0.6,
		}),
		Right = table.freeze({
			From = 0.19,
			Seconds = 0.16,
			Half = 105,
			Blade = 12,
			Reach = 24,
			Share = 1,
			Reap = 0.2,
			Along = 2,
			Out = 0.6,
		}),
		-- From behind over the holder's right, across the aim, and on round to behind again.
		Harvest = table.freeze({
			From = 0.28,
			Seconds = 0.24,
			Half = 180,
			Blade = 20,
			Reach = 30,
			Share = 2.2,
			Reap = 0.35,
			Along = 1,
			Out = 4,
		}),
	}) :: { [string]: TSweep },
})
rule.Tune = Tune

type TOut = { At: number, Kind: string, Cut: { [any]: true }, HasFed: boolean, IsSpent: boolean, IsTold: boolean }

function rule.Pick(_gun: any, count: number, isAsked: boolean): string
	if isAsked then return "Harvest" end
	return if count % 2 == 1 then "Left" else "Right"
end

function rule.Asks(_gun: any, told: number): boolean
	return told >= Tune.CELLS
end

function rule.Reach(gun: any): number
	return Tune.LOOK * PassivesCore.Area(gun)
end

-- How far out a sweep of `kind` cuts: the blade itself, and its crescent at the end of its flight (studs from its
-- holder's feet).
function rule.ReachOf(gun: any, kind: string): (number, number)
	local area = PassivesCore.Area(gun)
	local sweep = Tune.SWEEPS[kind]
	return sweep.Blade * area, sweep.Reach * area
end

-- Which way round it goes: 1 to the left, -1 to the right.
function rule.Side(kind: string): number
	return if kind == "Right" then -1 else 1
end

-- When the edge of a sweep of `kind` is at `bearing` (degrees off the aim, + left), seconds after the press.
function rule.SweepAt(kind: string, bearing: number): number
	local sweep = Tune.SWEEPS[kind]
	return sweep.From + sweep.Seconds * (0.5 + 0.5 * bearing * rule.Side(kind) / sweep.Half)
end

function rule.New(_gun: any): any
	return { Out = {} :: { TOut }, Cells = 0 }
end

function rule.Cast(self: any, field: MeleeField.TField, _gun: any, cast: MeleeField.TCast)
	table.insert(
		self.Out,
		{ At = field.Now, Kind = cast.Kind, Cut = {}, HasFed = false, IsSpent = false, IsTold = false }
	)
end

local ids: { any } = {}
local died: { MeleeField.TSeen } = {}
local one: { any } = {}

-- Everything the edge, or its crescent, has got to and has not cut yet, from where its holder stands and faces now.
local function cutUpTo(field: MeleeField.TField, gun: any, out: TOut, sweep: TSweep, age: number)
	local area = PassivesCore.Area(gun)
	local blade, reach = sweep.Blade * area, sweep.Reach * area
	local side = rule.Side(out.Kind)
	local feet, way = field.Feet, field.Way
	table.clear(ids)
	for _, body in field.Near(feet, reach) do
		if out.Cut[body.Id] then continue end
		if not MeleeField.InSector(feet, way, body.Feet, body.Radius, reach, sweep.Half) then continue end
		local ahead, across = MeleeField.Split(feet, way, body.Feet)
		local distance = math.sqrt(ahead * ahead + across * across)
		-- The near side of it, as the edge comes: one the holder stands in is cut as the edge crosses the aim.
		local near = if distance > body.Radius
			then math.deg(math.atan2(across, ahead)) * side - math.deg(math.asin(body.Radius / distance))
			else 0
		local past = math.max(distance - body.Radius - blade, 0) / Tune.FLIGHT
		if age < rule.SweepAt(out.Kind, math.max(near, -sweep.Half) * side) + past then continue end
		out.Cut[body.Id] = true
		out.HasFed = out.HasFed or body.IsBoss
		ids[#ids + 1] = body.Id
	end
	if #ids == 0 then return end

	table.clear(died)
	field.Deal(ids, gun.Damage * sweep.Share, died)
	local shove = PassivesCore.Shove(gun)
	for _, id in ids do
		local body = field.Find(id)
		if not body then continue end
		if not body.IsBoss and body.Health <= body.MaxHealth * sweep.Reap then
			one[1] = id
			field.Deal(one, body.Health * Tune.OVER, died)
			continue
		end
		local outward = MeleeField.Toward(feet, body.Feet, way)
		local along = Vector3.new(outward.Z, 0, -outward.X) * side
		local push = along * sweep.Along + outward * sweep.Out
		field.Push(id, push.Unit, push.Magnitude * shove)
	end
	out.HasFed = out.HasFed or #died > 0
end

local function tell(self: any, field: MeleeField.TField, cells: number)
	if cells == self.Cells then return end
	self.Cells = cells
	field.Tell(Tune.TOLD_CELLS, cells, field.Feet)
end

function rule.Step(self: any, field: MeleeField.TField, gun: any)
	local list: { TOut } = self.Out
	local area = PassivesCore.Area(gun)
	for index = #list, 1, -1 do
		local out = list[index]
		local sweep = Tune.SWEEPS[out.Kind]
		local age = field.Now - out.At
		if age < sweep.From then continue end
		if out.Kind == "Harvest" and not out.IsSpent then
			out.IsSpent = true
			tell(self, field, 0)
		end
		cutUpTo(field, gun, out, sweep, age)
		if age < sweep.From + sweep.Seconds then continue end
		-- The cell as the blade is through, or as its crescent brings the first death.
		if out.HasFed and not out.IsTold then
			out.IsTold = true
			tell(self, field, math.min(self.Cells + 1, Tune.CELLS))
		end
		if age >= sweep.From + sweep.Seconds + (sweep.Reach - sweep.Blade) * area / Tune.FLIGHT then
			table.remove(list, index)
		end
	end
end

return table.freeze(rule)
