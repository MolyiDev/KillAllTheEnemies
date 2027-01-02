-- Dragon Form: the caster leaps and is a dragon before they come down. Their own client flies the body along
-- DragonFormCore's arc and steers the pass; this side follows the root and deals what is drawn: the leap's strip, the air of
-- its one great wing stroke and what runs ahead of it, the flame and the road of fire it leaves (Fires.Lay), and the landing,
-- told by the client as its hands come down (or dealt where the root is, once it is overdue). Then for the ability's
-- Duration it is a dragon on its feet: more health, every blow cut, a breath of fire as long as it is asked for
-- (Fires.Breathe), Fire Tornado free (Empower), and what its feet land on hurt a little. It ends with its time, the way back
-- played, or at once with its caster, a scene that holds their body, or a new run. One a caster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Fires = require(script.Parent.Parent.Fires)
local Form = require(script.Parent.Parent.Form)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)
local DragonFormCore = require(ReplicatedStorage.GlobalShared.Core.DragonFormCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkForm = NetworkClasses.Server.DragonForm
local ClientNetworkForm = NetworkClasses.Client.DragonForm

local FormTune = DragonFormCore.Tune
local Beats = DragonFormCore.Beats
local Flags = DragonFormCore.Flags
local FLAT = Vector3.new(1, 0, 1)
local EMPOWERED_KINDS: { [TData.TAbilityKind]: true } = table.freeze({ FireTornado = true })

local Tune = table.freeze({
	-- The widest body's half width: the spatial hash keeps a body by its middle.
	MAX_BODY_RADIUS = 4,
	-- The floor is looked for from this far over the root down.
	FLOOR_LOOK_UP = 1,
	-- The root as this side has it is this far behind the one its client draws (seconds).
	LEAD_SECONDS = 0.08,
	-- A landing told of is taken this far from the root at most, and no sooner than this before the pass could end by itself
	-- (a wall or the map's edge ends one early, never before the flame).
	LANDED_NEAR = 30,
	LANDED_FROM = Beats.FLAME,
	-- What is told of a dragon counts this long; unheard of for longer, it stands and holds its breath.
	HEARD_SECONDS = 1,
	-- The flame is this fast from its jaws to the floor.
	FLAME_SPEED = 175,
	-- Its neck in the air brings the flame no further aside than this.
	NECK_AIR = math.rad(42),
	-- Flown, its jaws are this far over its chest, as they are drawn (measured off a filmed pass).
	JAWS_UP = 3.5,
})

type TStage = "Leap" | "Dragon" | "Back"
type TForm = {
	Caster: Types.TCaster,
	Ability: TData.TAbility,
	Stage: TStage,
	-- The flat unit way it leapt, and the field's clock it was pressed, comes down at the latest, and its stage ends.
	Way: Vector3,
	StartedAt: number,
	LandsBy: number,
	EndsAt: number,
	-- The max health it added, taken back as it ends.
	Health: number,
	-- Where the root was at the last step (flat), and how high the floor under it is.
	Last: Vector3,
	FloorY: number,
	-- Whom the leap, the stroke's air and the flame have struck: each once.
	Struck: { [Types.TBody]: true },
	Blown: { [Types.TBody]: true },
	Burnt: { [Types.TBody]: true },
	-- Where the stroke came down, once it has, and where the road's last fire was laid.
	StrokeAt: Vector3?,
	RoadAt: Vector3?,
	-- As its client last said (radians, flags): the way it faces and looks, the stick, and when that was heard.
	Facing: number,
	Look: number,
	Pitch: number,
	Stick: number,
	Flags: number,
	HeardAt: number,
	-- Since when it has been asked for fire on its feet (nil: not), when its last breath ended, and the next blow of it.
	FireSince: number?,
	FireEndedAt: number,
	NextBlowAt: number,
	-- How far it has walked since its last step was dealt.
	Walked: number,
}

local DragonForm = {}

local forms: { [Player]: TForm } = {}
local syncAccumulator = 0

-- Scratch, reused.
local candidates: { Types.TBody } = {}
local struck: { Types.TBody } = {}
local one: { Types.TBody } = table.create(1)

local function yawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

local function wayOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- The way its fire goes: where its player looks, no further round than its neck goes.
local function aimOf(form: TForm, most: number): Vector3
	local aside = DragonFormCore.Wrap(form.Look - form.Facing)
	return wayOf(form.Facing + math.clamp(aside, -most, most))
end

-- Where its jaws are, for a root at `position`, and the flat way its fire goes: before the body and its feet on the floor, and in
-- the air out ahead of its chest, coming out of the leaping body as its neck does.
local function jawsOf(form: TForm, position: Vector3): (Vector3, Vector3)
	local body = wayOf(form.Facing)
	if form.Stage == "Dragon" then
		local way = aimOf(form, math.rad(FormTune.NECK_DEG))
		local feet = Vector3.new(position.X, form.FloorY, position.Z)
		return feet + Vector3.yAxis * FormTune.MOUTH_UP + (body + way).Unit * FormTune.MOUTH_AHEAD, way
	end
	local age = Field.Get().Clock() - form.StartedAt
	local out = math.clamp((age - Beats.BODY) / (Beats.HAND - Beats.BODY), 0, 1)
	local way = aimOf(form, Tune.NECK_AIR * out)
	return position + (Vector3.yAxis * Tune.JAWS_UP + (body + way).Unit * FormTune.MOUTH_AHEAD) * out, way
end

-- Everything it was given is taken back; its caster is in their own body for this side.
local function strip(form: TForm)
	local player = form.Caster.Player
	Empower.Set(player, nil)
	Fires.SetSource(player, nil)
	if form.Health <= 0 then return end
	if World:contains(form.Caster.CharacterEntity) then
		Field.Get().AddMaxHealth(form.Caster.CharacterEntity, -form.Health)
	end
	form.Health = 0
end

-- Gone at once, wherever it was.
local function finish(form: TForm)
	local player = form.Caster.Player
	if forms[player] ~= form then return end
	forms[player] = nil
	strip(form)
	Form.Clear(player)
	-- One whose way back has played has been told of already.
	if form.Stage ~= "Back" then ServerNetworkForm.Ended.FireAll(form.Caster.InstanceId, true) end
end

-- Its time is up: the way back, shielded to its end and a moment past it (its client hears of it late). They are in their own
-- body for this side, and can shoot, as soon as it is theirs to steer.
local function goBack(form: TForm, now: number)
	local back = DragonFormCore.Back
	form.Stage = "Back"
	form.EndsAt = now + back.FREE
	strip(form)
	Field.Get().Shield(form.Caster.CharacterEntity, back.END + back.SHIELD)
	ServerNetworkForm.Ended.FireAll(form.Caster.InstanceId, false)
end

-- One blow of `share` of its Damage on everybody in `struck`, thrown up at `toss` and `shove` studs away from `from` (a
-- point); with a `way`, off it to whichever side each stands and on along it, so nobody is left in front of the dragon.
local function blow(form: TForm, share: number, toss: number, shove: number, from: Vector3?, way: Vector3?)
	if #struck == 0 then return end
	local field = Field.Get()
	field.Damage(form.Caster.CharacterEntity, struck, (form.Ability.Damage or 0) * share)
	if toss > 0 then field.Toss(struck, toss) end
	if shove <= 0 then return end
	for _, body in struck do
		local feet = field.Feet(body)
		if not feet or not field.IsLiving(body) then continue end
		local away = if from then Vector3.new(feet.x - from.X, 0, feet.z - from.Z) else Vector3.zero
		if way then
			local aside = away - way * away:Dot(way)
			if aside.Magnitude < 0.1 then aside = way:Cross(Vector3.yAxis) end
			away = aside.Unit * FormTune.ASIDE + way
		end
		one[1] = body
		field.Push(one, if away.Magnitude > 0.1 then away.Unit else form.Way, shove)
	end
end

-- Fills `struck` with whoever stands within `half` studs to either side of the way from `from` going `length` along `way`,
-- on the floor `floorY` (within `up` of it), that is not in `done` yet; and puts them there.
local function sweep(
	from: Vector3,
	way: Vector3,
	length: number,
	half: number,
	floorY: number,
	up: number,
	done: { [Types.TBody]: true }
)
	local field = Field.Get()
	local reach = math.sqrt(length * length / 4 + half * half) + Tune.MAX_BODY_RADIUS
	table.clear(struck)
	for _, body in field.Bodies(from + way * (length / 2), reach, candidates, true) do
		if done[body] then continue end
		local feet = field.Feet(body)
		local shape = field.Shape(body)
		if not feet or not shape or not field.IsLiving(body) then continue end
		if feet.y - floorY > up or feet.y + shape.y < floorY - 3 then continue end
		local dx, dz = feet.x - from.X, feet.z - from.Z
		local along = dx * way.X + dz * way.Z
		if along < -shape.z or along > length + shape.z then continue end
		if math.abs(dz * way.X - dx * way.Z) > half + shape.z then continue end
		done[body] = true
		struck[#struck + 1] = body
	end
end

-- Fills `struck` with whoever stands within `reach` of `at`, on its floor, and is not in `done` (nil: anybody).
local function gather(at: Vector3, reach: number, up: number, done: { [Types.TBody]: true }?)
	local field = Field.Get()
	table.clear(struck)
	for _, body in field.Bodies(at, reach + Tune.MAX_BODY_RADIUS, candidates, true) do
		if done and done[body] then continue end
		local feet = field.Feet(body)
		local shape = field.Shape(body)
		if not feet or not shape or not field.IsLiving(body) then continue end
		if math.abs(feet.y - at.Y) > up then continue end
		local dx, dz = feet.x - at.X, feet.z - at.Z
		local near = reach + shape.z
		if dx * dx + dz * dz > near * near then continue end
		if done then done[body] = true end
		struck[#struck + 1] = body
	end
end

-- The flame's foot on the floor: whom it comes down on is burnt and thrown once, and the road is laid behind it.
local function burnRoad(form: TForm, chest: Vector3, age: number)
	local ability = form.Ability
	local way = aimOf(form, Tune.NECK_AIR)
	local lift = math.clamp((chest.Y - form.FloorY) / FormTune.HIGH, 0, 1)
	local reach = DragonFormCore.FootAt(age - Beats.FLAME, lift)
	local field = Field.Get()
	-- A wall between it and there takes the flame.
	local from = chest + Vector3.yAxis
	local wall, wallAt = field.Sight(from, way * reach)
	if wall then reach = math.max(wallAt - 2, 4) end
	local spot = chest + way * reach
	local floorY = field.FloorY(spot.X, spot.Z, chest.Y + Tune.FLOOR_LOOK_UP)
	if not floorY then return end
	local foot = Vector3.new(spot.X, floorY, spot.Z)

	gather(foot, ability.Radius, FormTune.STRIP_UP, form.Burnt)
	local damage = ability.Damage or 0
	local perSecond = damage * FormTune.ROAD_SHARE
	if #struck > 0 then
		-- Alight before the blow: what it kills died in the fire (Wildfire).
		Fires.Burn(form.Caster, struck, 2.5, perSecond)
		blow(form, FormTune.FLAME_SHARE, FormTune.FLAME_TOSS, FormTune.FLAME_SHOVE, foot, way)
	end
	local last = form.RoadAt
	if last and ((foot - last) * FLAT).Magnitude < FormTune.ROAD_STEP then return end
	form.RoadAt = foot
	Fires.Lay(form.Caster, foot, ability.Radius, FormTune.ROAD_SECONDS, perSecond)
end

-- Its hands are down at `at` (on the floor): the blow, and from here it is a dragon on its feet.
local function land(form: TForm, at: Vector3, now: number)
	local caster, ability = form.Caster, form.Ability
	local player = caster.Player
	local field = Field.Get()
	form.Stage = "Dragon"
	form.EndsAt = now + ability.Duration
	form.Walked = 0
	Form.Set(player, false)
	field.Shield(caster.CharacterEntity, FormTune.LANDING_SHIELD)
	local max = World:get(caster.CharacterEntity, Components.MaxHealth) or 0
	form.Health = math.floor(max * (ability.BonusHealth or 0))
	if form.Health > 0 then field.AddMaxHealth(caster.CharacterEntity, form.Health) end
	Empower.Set(player, {
		Since = now,
		Until = form.EndsAt,
		Size = 1,
		Cooldown = FormTune.TORNADO_SECONDS,
		Passives = nil,
		Kinds = EMPOWERED_KINDS,
	})

	local reach = ability.BlastRadius or 0
	ServerNetworkForm.Landed.FireAll(caster.InstanceId, at, reach)
	gather(at, reach, FormTune.LAND_UP, nil)
	blow(form, 1, FormTune.LAND_TOSS, FormTune.LAND_SHOVE, at, nil)
end

local function stepLeap(form: TForm, root: BasePart, now: number)
	local field = Field.Get()
	local age = now - form.StartedAt
	local position = root.Position
	local floorY = field.FloorY(position.X, position.Z, position.Y + Tune.FLOOR_LOOK_UP)
	if floorY then form.FloorY = floorY end
	local flat = position * FLAT
	local last = form.Last
	form.Last = flat
	if now >= form.LandsBy then
		land(form, Vector3.new(position.X, form.FloorY, position.Z), now)
		return
	end
	if age < Beats.LEAP then return end

	-- The leap's front, from where it was to where its client has it by now.
	if age <= FormTune.STRIP_UNTIL then
		local half, ahead = DragonFormCore.Strip(age)
		local gone = (flat - last):Dot(form.Way)
		local lead = DragonFormCore.Pace(age) * Tune.LEAD_SECONDS
		sweep(last, form.Way, math.max(gone, 0) + lead + ahead, half, form.FloorY, FormTune.STRIP_UP, form.Struck)
		blow(form, 1, FormTune.STRIP_TOSS, FormTune.STRIP_SHOVE, last, form.Way)
	end

	-- The stroke's air, under it and then on ahead: whom the leap struck is thrown on, unhurt again.
	if age >= Beats.STROKE and age <= FormTune.GUST_UNTIL then
		local at = form.StrokeAt
		if not at then
			at = Vector3.new(position.X, form.FloorY, position.Z)
			form.StrokeAt = at
			gather(at, FormTune.STROKE_REACH, FormTune.STRIP_UP, form.Blown)
		else
			local run = (age - Beats.STROKE) * FormTune.GUST_SPEED
			local from = at + form.Way * math.max(run - 8, 0)
			sweep(from, form.Way, math.min(run, 8), FormTune.GUST_HALF, form.FloorY, FormTune.STRIP_UP, form.Blown)
		end
		blow(form, FormTune.STROKE_SHARE, FormTune.STROKE_TOSS, FormTune.STROKE_SHOVE, at, form.Way)
	end

	-- The flame, once it is on the floor, for as long as the pass lasts and the dragon flies.
	local isFlying = bit32.band(form.Flags, Flags.FLYING) ~= 0
	local burnsFrom = Beats.FLAME + FormTune.FOOT_FROM / Tune.FLAME_SPEED
	if age < burnsFrom or age > DragonFormCore.PassEnd(form.Ability.Range) or not isFlying then return end
	burnRoad(form, position, age)
end

local function stepBreath(form: TForm, position: Vector3, now: number)
	local isHeard = now - form.HeardAt < Tune.HEARD_SECONDS
	local isAsked = isHeard and bit32.band(form.Flags, Flags.FIRE) ~= 0
	local since = form.FireSince
	if not isAsked then
		if since then
			form.FireSince = nil
			form.FireEndedAt = now
		end
		return
	end
	if not since then
		-- The next breath waits for the last one to be over.
		if now - form.FireEndedAt < (form.Ability.EmpoweredCooldown or 0) then return end
		form.FireSince = now
		form.NextBlowAt = now + FormTune.DRAW
		return
	end
	if now < form.NextBlowAt then return end
	form.NextBlowAt = math.max(form.NextBlowAt + DragonFireCore.Breath.TICK, now)

	local mouth, way = jawsOf(form, position)
	Fires.Breathe(
		form.Caster,
		mouth,
		way,
		FormTune.BREATH_REACH,
		FormTune.BREATH_WIDTH,
		(form.Ability.Damage or 0) * FormTune.BREATH_SHARE,
		FormTune.BREATH_FLOOR
	)
end

local function stepDragon(form: TForm, root: BasePart, now: number)
	if now >= form.EndsAt then
		goBack(form, now)
		return
	end
	local field = Field.Get()
	local position = root.Position
	local floorY = field.FloorY(position.X, position.Z, position.Y + Tune.FLOOR_LOOK_UP)
	if floorY then form.FloorY = floorY end
	local feet = Vector3.new(position.X, form.FloorY, position.Z)
	local flat = position * FLAT
	form.Walked += (flat - form.Last).Magnitude
	form.Last = flat
	stepBreath(form, position, now)
	if form.Walked < FormTune.STEP_STUDS then return end
	form.Walked = 0
	gather(feet, FormTune.STEP_REACH, FormTune.STRIP_UP, nil)
	blow(form, FormTune.STEP_SHARE, 0, 0, nil, nil)
end

function DragonForm.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local player = caster.Player
	local old = forms[player]
	if old then finish(old) end

	local field = Field.Get()
	local now = field.Clock()
	local position = caster.Root.Position
	local toward = (aimPoint - position) * FLAT
	local look = caster.Root.CFrame.LookVector * FLAT
	local way = if toward.Magnitude > 1 then toward.Unit elseif look.Magnitude > 1e-3 then look.Unit else -Vector3.zAxis
	way = DragonFormCore.WayFrom(field.Sight, position, way)
	local yaw = yawOf(way)
	local landsBy = DragonFormCore.LandsBy(ability.Range)
	local form: TForm = {
		Caster = caster,
		Ability = ability,
		Stage = "Leap",
		Way = way,
		StartedAt = now,
		LandsBy = now + landsBy,
		EndsAt = now + landsBy + ability.Duration,
		Health = 0,
		Last = position * FLAT,
		FloorY = field.FloorY(position.X, position.Z, position.Y + Tune.FLOOR_LOOK_UP) or position.Y - 3,
		Struck = {},
		Blown = {},
		Burnt = {},
		StrokeAt = nil,
		RoadAt = nil,
		Facing = yaw,
		Look = yaw,
		Pitch = 0,
		Stick = 0,
		Flags = Flags.FLYING,
		HeardAt = now,
		FireSince = nil,
		FireEndedAt = -math.huge,
		NextBlowAt = 0,
		Walked = 0,
	}
	forms[player] = form
	-- A Fire Breath still going as they leap goes on from the jaws it is drawn from.
	Fires.SetSource(player, {
		From = function(): (Vector3, Vector3)
			return jawsOf(form, caster.Root.Position)
		end,
		Reach = FormTune.BREATH_REACH,
		Width = FormTune.BREATH_WIDTH,
	})
	Form.Set(player, true)
	field.Shield(caster.CharacterEntity, landsBy + FormTune.LANDING_SHIELD)
	ServerNetworkForm.Leapt.FireAll(caster.InstanceId, way, landsBy + ability.Duration)
end

function DragonForm.Step(now: number, _: number, realDt: number)
	if next(forms) == nil then return end
	for _, form in forms do
		local root = Field.Get().Root(form.Caster.CharacterEntity)
		-- Down, gone, or held by a scene or a pod.
		if not root or root.Anchored then
			finish(form)
			continue
		end
		if form.Stage == "Leap" then
			stepLeap(form, root, now)
		elseif form.Stage == "Dragon" then
			stepDragon(form, root, now)
		elseif now >= form.EndsAt then
			finish(form)
		end
	end

	syncAccumulator += realDt
	if syncAccumulator < 1 / FormTune.SYNCS_PER_SECOND then return end
	syncAccumulator = 0
	for player, form in forms do
		if form.Stage == "Back" then continue end
		ServerNetworkForm.Moved.FireExcept(
			player,
			form.Caster.InstanceId,
			DragonFormCore.PackYaw(form.Facing),
			DragonFormCore.PackYaw(form.Look),
			DragonFormCore.PackPitch(form.Pitch),
			DragonFormCore.PackStick(form.Stick),
			form.Flags
		)
	end
end

function DragonForm.IsOut(player: Player): boolean
	return forms[player] ~= nil
end

function DragonForm.Clear()
	for _, form in forms do
		finish(form)
	end
end

function DragonForm.PlayerLeft(player: Player)
	local form = forms[player]
	if form then finish(form) end
	Form.Clear(player)
end

-- Off the range's floor, or another class now.
function DragonForm.Withdraw(player: Player)
	local form = forms[player]
	if form then finish(form) end
end

function DragonForm.BodyRemoving(body: Types.TBody)
	for _, form in forms do
		form.Struck[body] = nil
		form.Blown[body] = nil
		form.Burnt[body] = nil
	end
end

-- Every blow on the dragon lands as BlowsTaken of itself.
function DragonForm.Guard(player: Player, amount: number): number
	local form = forms[player]
	if not form then return amount end
	return amount * (form.Ability.BlowsTaken or 1)
end

-- How its client says it stands and what it is asked. Whole numbers by the wire's own types, so nothing in them can be out
-- of the world; what each may do is held where it is used (the neck's reach, the breath's own clock).
ClientNetworkForm.Moved.On(
	function(player: Player, facing: number, look: number, pitch: number, stick: number, flags: number)
		local form = forms[player]
		if not form then return end
		form.Facing = DragonFormCore.UnpackYaw(facing)
		form.Look = DragonFormCore.UnpackYaw(look)
		form.Pitch = DragonFormCore.UnpackPitch(pitch)
		form.Stick = DragonFormCore.UnpackStick(stick)
		form.Flags = flags
		form.HeardAt = Field.Get().Clock()
	end
)

ClientNetworkForm.Landed.On(function(player: Player, at: Vector3)
	local form = forms[player]
	if not form or form.Stage ~= "Leap" or not isRealPoint(at) then return end
	local field = Field.Get()
	local now = field.Clock()
	local root = field.Root(form.Caster.CharacterEntity)
	if not root or now - form.StartedAt < Tune.LANDED_FROM then return end
	local position = root.Position
	local near = if ((at - position) * FLAT).Magnitude <= Tune.LANDED_NEAR then at else position
	local floorY = field.FloorY(near.X, near.Z, position.Y + Tune.FLOOR_LOOK_UP) or form.FloorY
	land(form, Vector3.new(near.X, floorY, near.Z), now)
end)

-- A scene has their view: nobody is left a dragon under one.
ClientNetworkForm.Left.On(function(player: Player)
	local form = forms[player]
	if form then finish(form) end
end)

return DragonForm :: Types.TKind
