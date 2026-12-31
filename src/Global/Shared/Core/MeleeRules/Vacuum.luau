-- The Vacuum's rule (MeleeField): a trigger held draws in and hurts everything in a cone ahead, each tick, harder the
-- nearer; what dies in it is swallowed and fills the bag; full, the next shot is the Blast, which coughs it all out over
-- a wider and longer cone. It drags bodies nearer and never holds one: they walk on between two ticks.
local PassivesCore = require(script.Parent.Parent.PassivesCore)
local MeleeField = require(script.Parent.MeleeField)

local rule = {}

local Tune = table.freeze({
	-- The pull's cone: its point a little behind the feet, so it has some width at the mouth.
	REACH = 17,
	HALF = 26,
	BACK = 2,
	-- The mouth is this far ahead of the feet. Whole damage within NEAR of the mouth, falling all the way to FAR_SHARE at the
	-- end: the front goes in before those behind it, one gulp after another and never a whole crowd in one.
	MOUTH = 5,
	NEAR = 3,
	FAR_SHARE = 0.35,
	-- A body is hurt once in this many seconds, by each tick since: the same damage in half the blows and flashes.
	BITE = 0.24,
	-- Studs nearer a tick, until a body is STOP from the mouth: gathered before it, with room to be seen going in.
	PULL = 1.1,
	STOP = 5,
	-- Bodies that fill the bag, and what a boss's tick counts for.
	TANK = 20,
	BOSS_FILL = 0.25,
	BLAST_AT = 0.2,
	BLAST_REACH = 24,
	BLAST_HALF = 35,
	BLAST_SHARE = 14,
	BLAST_SHOVE = 8,
	-- The pull stands still this long after a Blast has landed.
	REST = 0.4,
	-- What is told: the bag's fill, whole bodies.
	FILL = 1,
})
rule.Tune = Tune

type TSelf = {
	Fill: number,
	Told: number,
	IsPulling: boolean,
	BlastAt: number?,
	RestUntil: number,
	-- When each body in the pull was last hurt, and when those long out of it were last let go of.
	Hurt: { [any]: number },
	SweptAt: number,
	Turn: number,
}

function rule.Pick(_gun: any, _count: number, isAsked: boolean): string
	return if isAsked then "Blast" else "Suck"
end

function rule.Reach(gun: any): number
	return Tune.REACH * PassivesCore.Area(gun)
end

function rule.Asks(_gun: any, told: number): boolean
	return told >= Tune.TANK
end

function rule.New(_gun: any): TSelf
	return {
		Fill = 0,
		Told = 0,
		IsPulling = false,
		BlastAt = nil,
		RestUntil = -math.huge,
		Hurt = {},
		SweptAt = 0,
		Turn = 0,
	}
end

local function tell(self: TSelf, field: MeleeField.TField)
	local whole = math.min(math.floor(self.Fill + 1e-6), Tune.TANK)
	if whole == self.Told then return end
	self.Told = whole
	field.Tell(Tune.FILL, whole)
end

function rule.Cast(self: TSelf, field: MeleeField.TField, _gun: any, _cast: MeleeField.TCast)
	if self.BlastAt or field.Now < self.RestUntil then return end
	-- Its own count decides, not what the shot asks for: a client behind on the news neither blasts twice nor not at all.
	if self.Fill >= Tune.TANK then
		self.BlastAt = field.Now + Tune.BLAST_AT
		self.Fill = 0
		tell(self, field)
		return
	end
	self.IsPulling = true
end

-- How hard a pull reaching `reach` studs hurts `distance` from the holder.
function rule.ShareAt(distance: number, reach: number): number
	local near = Tune.MOUTH + Tune.NEAR
	local far = math.clamp((distance - near) / (reach - near), 0, 1)
	return 1 - (1 - Tune.FAR_SHARE) * far
end

-- One body a call, so each has its own share.
local one: { any } = table.create(1)
local ids: { any } = {}
local shares: { number } = {}
local bosses: { boolean } = {}
local died: { MeleeField.TSeen } = {}

local function pull(self: TSelf, field: MeleeField.TField, gun: any)
	table.clear(ids)
	table.clear(shares)
	table.clear(bosses)
	local feet, way = field.Feet, field.Way
	local reach = rule.Reach(gun)
	local point = feet - way * Tune.BACK
	local now, hurt = field.Now, self.Hurt
	local ticks = math.max(math.round(Tune.BITE / gun.FireInterval), 1)
	if now - self.SweptAt > 5 then
		self.SweptAt = now
		for id, at in hurt do
			if now - at > 2 then hurt[id] = nil end
		end
	end
	for _, body in field.Near(feet, reach) do
		if not MeleeField.InSector(point, way, body.Feet, body.Radius, reach + Tune.BACK, Tune.HALF) then continue end
		local ahead, across = MeleeField.Split(feet, way, body.Feet)
		if ahead < -body.Radius then continue end
		local distance = math.sqrt(ahead * ahead + across * across)
		-- One met now waits a tick or not, by turns, so a crowd is never hurt all in one frame.
		local last = hurt[body.Id]
		if not last then
			self.Turn = (self.Turn + 1) % ticks
			last = now - Tune.BITE + self.Turn * gun.FireInterval
			hurt[body.Id] = last
		end
		local since = now - last
		if since >= Tune.BITE - 0.02 then
			hurt[body.Id] = now
			local index = #ids + 1
			ids[index], bosses[index] = body.Id, body.IsBoss
			shares[index] = rule.ShareAt(distance - body.Radius, reach) * ticks
		end
		local nearer = math.min(Tune.PULL, distance - Tune.MOUTH - Tune.STOP)
		if nearer > 0 then field.Push(body.Id, MeleeField.Toward(body.Feet, feet, -way), nearer) end
	end
	table.clear(died)
	for index, id in ids do
		one[1] = id
		field.Deal(one, gun.Damage * shares[index], died)
		if bosses[index] then
			self.Fill += Tune.BOSS_FILL * ticks
		end
	end
	self.Fill += #died
	tell(self, field)
end

local function blast(field: MeleeField.TField, gun: any)
	table.clear(ids)
	local feet, way = field.Feet, field.Way
	local reach, shove = Tune.BLAST_REACH * PassivesCore.Area(gun), Tune.BLAST_SHOVE * PassivesCore.Shove(gun)
	for _, body in field.Near(feet, reach) do
		if MeleeField.InSector(feet, way, body.Feet, body.Radius, reach, Tune.BLAST_HALF) then
			ids[#ids + 1] = body.Id
			field.Push(body.Id, MeleeField.Toward(feet, body.Feet, way), shove)
		end
	end
	field.Deal(ids, gun.Damage * Tune.BLAST_SHARE)
end

function rule.Step(self: TSelf, field: MeleeField.TField, gun: any)
	local at = self.BlastAt
	if at then
		if field.Now < at then return end
		self.BlastAt = nil
		self.RestUntil = field.Now + Tune.REST
		blast(field, gun)
		return
	end
	if not self.IsPulling then return end
	self.IsPulling = false
	pull(self, field, gun)
end

return table.freeze(rule)
