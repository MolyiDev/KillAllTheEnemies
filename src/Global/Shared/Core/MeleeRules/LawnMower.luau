-- The Lawn Mower: what is under it and just ahead is mown each tick, the harder the faster its holder walks; and while it has
-- something to eat a jet of bricks out of its right side rakes the crowd ahead on that side, harder for a moment after a body broke.
local PassivesCore = require(script.Parent.Parent.PassivesCore)
local MeleeField = require(script.Parent.MeleeField)

local lawnMower = {}

local Tune = table.freeze({
	-- The lane it mows, studs ahead of the feet and either side: a little past the deck as it is drawn (its front 7.4 out).
	NEAR = 0.5,
	FAR = 7.2,
	HALF = 2.4,
	-- Of gun.Damage a tick: standing still, and at FULL_SPEED studs a second.
	STILL = 0.7,
	RUN = 1.3,
	FULL_SPEED = 20,
	-- What it has not broken yet is nudged ahead to the deck's front, a tick (never a hold: they walk in faster).
	NUDGE = 0.4,
	NUDGE_WITHIN = 6,
	-- The jet, from the chute's mouth, which throws it out sideways and bends it ahead: studs, degrees either side of so many to
	-- the right of the way. It carries the weapon: as hard as the blade, and three times as far.
	CHUTE_AHEAD = 5.2,
	CHUTE_RIGHT = 2.1,
	JET_REACH = 24,
	JET_HALF = 24,
	JET_RIGHT = 28,
	JET = 1,
	-- After a body has broken under it the jet is this much harder, for so long.
	RICH = 1.5,
	RICH_SECONDS = 0.35,
	JET_SHOVE = 0.5,
	GRACE = 1,
})
lawnMower.Tune = Tune

local JET_COS, JET_SIN = math.cos(math.rad(Tune.JET_RIGHT)), math.sin(math.rad(Tune.JET_RIGHT))

export type TSelf = { IsDue: boolean, RichUntil: number, Mown: { any }, Jet: { any }, Died: { MeleeField.TSeen } }

-- The jet's flat way for one who faces `way`.
function lawnMower.JetWay(way: Vector3): Vector3
	local right = Vector3.new(-way.Z, 0, way.X)
	return way * JET_COS + right * JET_SIN
end

function lawnMower.Pick(_gun: any, _count: number, _isAsked: boolean): string
	return "Mow"
end

function lawnMower.Reach(gun: any): number
	return Tune.FAR * PassivesCore.Area(gun) + Tune.GRACE
end

function lawnMower.New(_gun: any): TSelf
	return { IsDue = false, RichUntil = -math.huge, Mown = {}, Jet = {}, Died = {} }
end

function lawnMower.Cast(self: TSelf, _field: MeleeField.TField, _gun: any, _cast: MeleeField.TCast)
	self.IsDue = true
end

function lawnMower.Step(self: TSelf, field: MeleeField.TField, gun: any)
	if not self.IsDue then return end
	self.IsDue = false
	local area, shove = PassivesCore.Area(gun), PassivesCore.Shove(gun)
	local feet, way = field.Feet, field.Way
	local mown = self.Mown
	table.clear(mown)
	local far, half = Tune.FAR * area, Tune.HALF * area
	for _, body in field.Near(feet, far + half) do
		if MeleeField.InLane(feet, way, body.Feet, body.Radius, Tune.NEAR, far, half) then mown[#mown + 1] = body.Id end
	end
	-- Nothing in its teeth: nothing comes out.
	if #mown == 0 then return end

	local died = self.Died
	table.clear(died)
	local pace = math.clamp(field.Speed / Tune.FULL_SPEED, 0, 1)
	-- The jet's bodies are looked for before the blow is dealt, which may take some of them away.
	local jet = self.Jet
	table.clear(jet)
	local right = Vector3.new(-way.Z, 0, way.X)
	local mouth = feet + way * Tune.CHUTE_AHEAD + right * Tune.CHUTE_RIGHT
	local jetWay = lawnMower.JetWay(way)
	local reach = Tune.JET_REACH * area
	for _, body in field.Near(mouth, reach) do
		if table.find(mown, body.Id) then continue end
		if MeleeField.InSector(mouth, jetWay, body.Feet, body.Radius, reach, Tune.JET_HALF) then
			jet[#jet + 1] = body.Id
		end
	end

	field.Deal(mown, gun.Damage * (Tune.STILL + (Tune.RUN - Tune.STILL) * pace), died)
	if #died > 0 then self.RichUntil = field.Now + Tune.RICH_SECONDS end
	for _, id in mown do
		local body = field.Find(id)
		if not body then continue end
		if MeleeField.Split(feet, way, body.Feet) < Tune.NUDGE_WITHIN then field.Push(id, way, Tune.NUDGE * shove) end
	end
	if #jet == 0 then return end
	field.Deal(jet, gun.Damage * Tune.JET * (if field.Now < self.RichUntil then Tune.RICH else 1))
	for _, id in jet do
		field.Push(id, jetWay, Tune.JET_SHOVE * shove)
	end
end

return table.freeze(lawnMower)
