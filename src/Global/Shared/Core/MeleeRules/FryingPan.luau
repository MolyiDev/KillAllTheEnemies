-- The Frying Pan: a flat smack at all that is close ahead, and from the place of each body it meets a spray of that body's own
-- bricks flies on into those behind, a shotgun made of monsters. Forehand, then backhand.
local PassivesCore = require(script.Parent.Parent.PassivesCore)
local MeleeField = require(script.Parent.MeleeField)

local fryingPan = {}

local Tune = table.freeze({
	HIT = 0.2,
	-- The smack: studs from the feet, degrees either side.
	REACH = 7,
	HALF = 50,
	SHOVE = 3,
	-- A spray, from the middle of the body struck, straight away from the holder: its cone and how fast it goes out in it.
	SPRAY_REACH = 15,
	SPRAY_HALF = 20,
	SPRAY_SPEED = 90,
	-- Of gun.Damage: off a body the smack broke, and off one it did not. Shoved this far, a broken one's twice as far.
	BROKEN = 0.35,
	STRUCK = 0.2,
	SPRAY_SHOVE = 1,
	-- The most sprays one body takes of a swing.
	SPRAYS = 2,
	-- The crosshair's assist and auto-fire look for a body this much past the smack.
	GRACE = 1,
	-- What the rule tells its holder's pan: how many bodies the smack met.
	RANG = 1,
})
fryingPan.Tune = Tune

type TSpray = { Id: any, From: Vector3, Way: Vector3, Share: number, Met: { [any]: boolean } }
type TSwing = {
	At: number,
	-- The smack has fallen: where its holder stood, and what it sent on.
	Feet: Vector3,
	Sprays: { TSpray },
	-- How many sprays each body has taken.
	Taken: { [any]: number },
	HasFallen: boolean,
}
export type TSelf = { Swings: { TSwing }, Ids: { any }, Broken: { any }, Struck: { any }, Died: { MeleeField.TSeen } }

function fryingPan.Pick(_gun: any, count: number, _isAsked: boolean): string
	return if count % 2 == 1 then "Fore" else "Back"
end

function fryingPan.Reach(gun: any): number
	return Tune.REACH * PassivesCore.Area(gun) + Tune.GRACE
end

function fryingPan.New(_gun: any): TSelf
	return { Swings = {}, Ids = {}, Broken = {}, Struck = {}, Died = {} }
end

function fryingPan.Cast(self: TSelf, field: MeleeField.TField, _gun: any, _cast: MeleeField.TCast)
	table.insert(
		self.Swings,
		{ At = field.Now + Tune.HIT, Feet = field.Feet, Sprays = {}, Taken = {}, HasFallen = false }
	)
end

local function smack(self: TSelf, field: MeleeField.TField, gun: any, swing: TSwing)
	swing.HasFallen = true
	swing.Feet = field.Feet
	local reach = Tune.REACH * PassivesCore.Area(gun)
	local ids, died = self.Ids, self.Died
	table.clear(ids)
	table.clear(died)
	for _, body in field.Near(field.Feet, reach) do
		if not MeleeField.InSector(field.Feet, field.Way, body.Feet, body.Radius, reach, Tune.HALF) then continue end
		ids[#ids + 1] = body.Id
		table.insert(swing.Sprays, {
			Id = body.Id,
			From = body.Feet,
			Way = MeleeField.Toward(field.Feet, body.Feet, field.Way),
			Share = Tune.STRUCK,
			Met = {},
		})
	end
	if #ids == 0 then return end
	field.Tell(Tune.RANG, #ids)
	field.Deal(ids, gun.Damage, died)
	for _, body in died do
		for _, spray in swing.Sprays do
			if spray.Id == body.Id then spray.Share = Tune.BROKEN end
		end
	end
	local shove = Tune.SHOVE * PassivesCore.Shove(gun)
	for _, spray in swing.Sprays do
		if spray.Share == Tune.STRUCK then field.Push(spray.Id, spray.Way, shove) end
	end
end

-- The sprays' fronts have come this far: each body they pass takes its share, the nearest sprays first.
local function sprayOn(self: TSelf, field: MeleeField.TField, gun: any, swing: TSwing)
	local area = PassivesCore.Area(gun)
	local reach = Tune.SPRAY_REACH * area
	local front = math.min((field.Now - swing.At) * Tune.SPRAY_SPEED, reach)
	local broken, struck = self.Broken, self.Struck
	table.clear(broken)
	table.clear(struck)
	local shove = Tune.SPRAY_SHOVE * PassivesCore.Shove(gun)
	for _, body in field.Near(swing.Feet, Tune.REACH * area + front) do
		for _, spray in swing.Sprays do
			local taken = swing.Taken[body.Id] or 0
			if taken >= Tune.SPRAYS then break end
			if spray.Id == body.Id or spray.Met[body.Id] then continue end
			if not MeleeField.InSector(spray.From, spray.Way, body.Feet, body.Radius, front, Tune.SPRAY_HALF) then
				continue
			end
			-- One standing on the body it comes off is beside the spray, not in it.
			if MeleeField.Split(spray.From, spray.Way, body.Feet) < 0.5 then continue end
			spray.Met[body.Id] = true
			swing.Taken[body.Id] = taken + 1
			local isBroken = spray.Share == Tune.BROKEN
			table.insert(if isBroken then broken else struck, body.Id)
			field.Push(body.Id, spray.Way, if isBroken then shove * 2 else shove)
		end
	end
	if #broken > 0 then field.Deal(broken, gun.Damage * Tune.BROKEN) end
	if #struck > 0 then field.Deal(struck, gun.Damage * Tune.STRUCK) end
end

function fryingPan.Step(self: TSelf, field: MeleeField.TField, gun: any)
	local swings = self.Swings
	for index = #swings, 1, -1 do
		local swing = swings[index]
		if field.Now < swing.At then continue end
		if not swing.HasFallen then
			smack(self, field, gun, swing)
			continue
		end
		sprayOn(self, field, gun, swing)
		if (field.Now - swing.At) * Tune.SPRAY_SPEED >= Tune.SPRAY_REACH * PassivesCore.Area(gun) then
			table.remove(swings, index)
		end
	end
end

return table.freeze(fryingPan)
