-- The Katana: five quick cuts, each at an angle of its own, each a blade's sweep close by and a thin slash that flies on through
-- those behind; every body cut keeps a mark. The sixth press is the finish: a draw cut, and every mark there is is cut
-- again in the same frame.
local PassivesCore = require(script.Parent.Parent.PassivesCore)
local MeleeField = require(script.Parent.MeleeField)

local Katana = {}

Katana.Tune = table.freeze({
	-- Seconds after the press a cut and the finish land.
	HIT = 0.13,
	FLASH_HIT = 0.22,
	-- The blade: everything this near, this far either side (degrees). The finish's own cut is wider.
	BLADE_REACH = 8,
	BLADE_HALF = 65,
	FLASH_REACH = 9.5,
	FLASH_HALF = 85,
	-- The slash leaves the blade this far out and flies on to its reach (studs, studs a second, degrees either side).
	SLASH_FROM = 6,
	SLASH_REACH = 17,
	SLASH_SPEED = 110,
	SLASH_HALF = 38,
	FLASH_SLASH_HALF = 60,
	-- Marks: the most a body keeps, how long they stand after its last cut, how far off they are still cut again, and what
	-- each is worth (a share of the weapon's damage).
	MARKS = 5,
	MARK_SECONDS = 4,
	MARK_REACH = 40,
	MARK_SHARE = 0.7,
	SHOVE = 0.8,
	-- The cuts in turn, each from where the last one left the blade (the way it goes across the view): down to the left, back up
	-- to the right, flat to the left, down to the right, up to the left; then the finish.
	KINDS = table.freeze({ "Fall", "Rise", "Left", "Right", "Lift", "Flash" }),
})
local Tune = Katana.Tune

type TSlash = { Feet: Vector3, Way: Vector3, From: number, Half: number, Hit: { [any]: boolean }, Damage: number }
type TSelf = {
	-- Cuts pressed and not landed yet, oldest first.
	Pressed: { { At: number, Kind: string } },
	Slashes: { TSlash },
	-- Each marked body: how many, and until when.
	Marks: { [any]: { Count: number, Until: number } },
}

function Katana.Pick(_gun: any, count: number, _isAsked: boolean): string
	return Tune.KINDS[(count - 1) % #Tune.KINDS + 1]
end

-- A press is worth it a little inside where the slash still reaches: the first row is then in the blade by the time it lands.
function Katana.Reach(gun: any): number
	return 12 * PassivesCore.Area(gun)
end

function Katana.HitAfter(kind: string): number
	return if kind == "Flash" then Tune.FLASH_HIT else Tune.HIT
end

function Katana.New(_gun: any): TSelf
	return { Pressed = {}, Slashes = {}, Marks = {} }
end

function Katana.Cast(self: TSelf, field: MeleeField.TField, _gun: any, cast: MeleeField.TCast)
	self.Pressed[#self.Pressed + 1] = { At = field.Now + Katana.HitAfter(cast.Kind), Kind = cast.Kind }
end

local ids: { any } = {}
local groups: { { any } } = table.create(Tune.MARKS)
for count = 1, Tune.MARKS do
	groups[count] = {}
end

local function mark(self: TSelf, id: any, now: number)
	local own = self.Marks[id]
	if not own or own.Until < now then
		self.Marks[id] = { Count = 1, Until = now + Tune.MARK_SECONDS }
		return
	end
	own.Count = math.min(own.Count + 1, Tune.MARKS)
	own.Until = now + Tune.MARK_SECONDS
end

-- Every mark within reach, all in this one call: a body with five takes one blow of five.
local function cutMarks(self: TSelf, field: MeleeField.TField, gun: any)
	for id, own in self.Marks do
		if own.Until < field.Now then continue end
		local body = field.Find(id)
		if not body then continue end
		local away = (body.Feet - field.Feet) * Vector3.new(1, 0, 1)
		if away.Magnitude <= Tune.MARK_REACH then table.insert(groups[own.Count], id) end
	end
	table.clear(self.Marks)
	for count, group in groups do
		if #group > 0 then field.Deal(group, gun.Damage * Tune.MARK_SHARE * count) end
		table.clear(group)
	end
end

local function land(self: TSelf, field: MeleeField.TField, gun: any, kind: string)
	local area = PassivesCore.Area(gun)
	local isFlash = kind == "Flash"
	local reach = (if isFlash then Tune.FLASH_REACH else Tune.BLADE_REACH) * area
	local half = if isFlash then Tune.FLASH_HALF else Tune.BLADE_HALF
	local feet, way = field.Feet, field.Way
	-- The marks first: what the finish's own blade kills would take its marks with it unseen.
	if isFlash then cutMarks(self, field, gun) end

	local slash: TSlash = {
		Feet = feet,
		Way = way,
		From = Tune.SLASH_FROM * area,
		Half = if isFlash then Tune.FLASH_SLASH_HALF else Tune.SLASH_HALF,
		Hit = {},
		Damage = gun.Damage,
	}
	table.clear(ids)
	for _, body in field.Near(feet, reach) do
		if not MeleeField.InSector(feet, way, body.Feet, body.Radius, reach, half) then continue end
		ids[#ids + 1] = body.Id
		slash.Hit[body.Id] = true
	end
	self.Slashes[#self.Slashes + 1] = slash
	if #ids == 0 then return end
	if not isFlash then
		for _, id in ids do
			mark(self, id, field.Now)
		end
	end
	field.Deal(ids, slash.Damage)
	for _, id in ids do
		field.Push(id, way, Tune.SHOVE * PassivesCore.Shove(gun))
	end
end

-- The slash's front moved on by this frame: whoever it went over is cut once. True once it is spent.
local function fly(self: TSelf, field: MeleeField.TField, gun: any, slash: TSlash): boolean
	local reach = Tune.SLASH_REACH * PassivesCore.Area(gun)
	local to = math.min(slash.From + Tune.SLASH_SPEED * field.Dt, reach)
	table.clear(ids)
	for _, body in field.Near(slash.Feet, to) do
		if slash.Hit[body.Id] then continue end
		if not MeleeField.InSector(slash.Feet, slash.Way, body.Feet, body.Radius, to, slash.Half) then continue end
		slash.Hit[body.Id] = true
		ids[#ids + 1] = body.Id
	end
	slash.From = to
	if #ids > 0 then
		if slash.Half == Tune.SLASH_HALF then
			for _, id in ids do
				mark(self, id, field.Now)
			end
		end
		field.Deal(ids, slash.Damage)
	end
	return to >= reach
end

function Katana.Step(self: TSelf, field: MeleeField.TField, gun: any)
	for index = #self.Slashes, 1, -1 do
		if fly(self, field, gun, self.Slashes[index]) then table.remove(self.Slashes, index) end
	end
	local pressed = self.Pressed[1]
	if not pressed or field.Now < pressed.At then return end
	table.remove(self.Pressed, 1)
	land(self, field, gun, pressed.Kind)
end

return table.freeze(Katana)
