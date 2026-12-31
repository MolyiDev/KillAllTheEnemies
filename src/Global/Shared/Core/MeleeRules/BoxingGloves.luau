-- The Boxing Gloves: right, left, right, each a glove shot out on its coil that lands on ONE body, the nearest one the punch
-- is thrown at, for all of the weapon's damage. Never two: it is the melee for big bodies and bosses.
local PassivesCore = require(script.Parent.Parent.PassivesCore)
local MeleeField = require(script.Parent.MeleeField)

local boxingGloves = {}

local Tune = table.freeze({
	HIT = 0.1,
	-- The lane it is thrown down: how far the glove gets, and how far either side of the aim it still finds a body.
	REACH = 8.5,
	HALF = 2.2,
	-- A body this far off the line counts as this many times that much further away.
	ASIDE = 1.5,
	SHOVE = 6,
})
boxingGloves.Tune = Tune

-- A boxer's combination, six punches long and then round again, the arms in turn.
local COMBINATION =
	table.freeze({ "RightStraight", "LeftStraight", "RightHook", "LeftUnder", "RightUnder", "LeftHook" })
boxingGloves.COMBINATION = COMBINATION

export type TSelf = { Punches: { number }, Ids: { any } }

function boxingGloves.Pick(_gun: any, count: number, _isAsked: boolean): string
	return COMBINATION[(count - 1) % #COMBINATION + 1]
end

function boxingGloves.Reach(gun: any): number
	return Tune.REACH * PassivesCore.Area(gun)
end

function boxingGloves.New(_gun: any): TSelf
	return { Punches = {}, Ids = {} }
end

-- Who a punch would land on now, or nil.
function boxingGloves.Aim(field: MeleeField.TField, gun: any): MeleeField.TSeen?
	local reach = boxingGloves.Reach(gun)
	local best, least = nil, math.huge
	for _, body in field.Near(field.Feet, reach) do
		local ahead, across = MeleeField.Split(field.Feet, field.Way, body.Feet)
		local aside = math.max(math.abs(across) - body.Radius * 0.5, 0)
		if ahead < 0 or aside > Tune.HALF then continue end
		local score = ahead - body.Radius + aside * Tune.ASIDE
		if score >= least then continue end
		best, least = body, score
	end
	return best
end

function boxingGloves.Cast(self: TSelf, field: MeleeField.TField, _gun: any, _cast: MeleeField.TCast)
	table.insert(self.Punches, field.Now + Tune.HIT)
end

function boxingGloves.Step(self: TSelf, field: MeleeField.TField, gun: any)
	local due = self.Punches[1]
	if not due or field.Now < due then return end
	table.remove(self.Punches, 1)
	local body = boxingGloves.Aim(field, gun)
	if not body then return end
	local id = body.Id
	-- Straight back, a little out from the holder, never across them.
	local way = (field.Way + MeleeField.Toward(field.Feet, body.Feet, field.Way)).Unit
	self.Ids[1] = id
	field.Deal(self.Ids, gun.Damage)
	field.Push(id, way, Tune.SHOVE * PassivesCore.Shove(gun))
end

return table.freeze(boxingGloves)
