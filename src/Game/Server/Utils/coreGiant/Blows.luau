-- The shapes a giant's blows are warned and dealt in (EnemyAttacksService: the warning is the hitbox), and where his circles go:
-- pick.py's `circles`, `on_line` and `band` (Assets/models/Bosses/CoreGiant/moves), number for number.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemyAttacksService = require(ServerScriptService.Server.Services.EnemyAttacksService)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

local Blows = {}

local Tune = table.freeze({
	-- Studs of clear floor between two circles, or a circle and his ring, and circles at once: the way out of one is never the next.
	GAP = 5,
	MOST = 5,
	-- Whoever no blow has landed at for LATE seconds gets the wide circle, and the one who waited longest a second, where they
	-- will be if they turn back. Whoever has gone OWED gets one whatever was asked for.
	LATE = 9,
	OWED = 14,
	RADIUS = GiantCore.Crystal.Spear.Radius,
	WIDE = GiantCore.Crystal.Spear.WideRadius,
	-- How far a circle is moved off whoever it is for to find room, narrow and wide: they stay well inside it.
	SLACK = 4,
	WIDE_SLACK = 6,
	-- One already in somebody's circle by this much has theirs.
	INSIDE = 1,
	-- Two too near each other for one each share a wide one when they stand this much nearer than its width.
	SHARE = 4,
})

export type TWatched = Types.TWatched
export type TCircle = { At: vector, Radius: number }

-- What a blow is past its shape. Share: what it takes of a player's whole health (ShareOf when nil). Shared: whom the
-- blow it is part of has struck already, once between all its shapes. KnockUp: thrown up at that many studs a second. Speed: a
-- line's that runs down it, its first Head studs at once.
export type TBlow = {
	Share: number?,
	Shared: { [any]: boolean }?,
	KnockUp: number?,
	Speed: number?,
	Head: number?,
}

local NOTHING: TBlow = table.freeze({})
-- Each shape's attack, made once.
local shapes: { [string]: TData.TEnemyAttack } = {}

-- What a blow of his takes of a player's whole health, when it says nothing else: his kind's own Blow, or GiantCore's.
function Blows.ShareOf(body: Types.TBody): number
	local giant = body.Giant
	return giant and giant.Kind.Blow or GiantCore.BLOW
end

local function shapeOf(body: Types.TBody, name: "Circle" | "Line", size: number, blow: TBlow): TData.TEnemyAttack
	local share, knockUp = blow.Share or Blows.ShareOf(body), blow.KnockUp
	local key = `{name} {size} {share} {knockUp or 0}`
	local kept = shapes[key]
	if kept then return kept end
	local attack: TData.TEnemyAttack = table.freeze({
		Kind = "Own",
		Shape = name,
		-- A line's length is given with each.
		Radius = if name == "Circle" then size else 40,
		Width = if name == "Line" then size else nil,
		Range = 0,
		Delay = 0,
		Cooldown = 0,
		DamageScale = 1,
		HealthShare = share,
		KnockUp = knockUp,
	}) :: any
	shapes[key] = attack
	return attack
end

-- A circle of `radius` round `at`, landing in `seconds`. Its warning's id.
function Blows.Circle(body: Types.TBody, at: vector, radius: number, seconds: number, how: TBlow?): number
	local blow = how or NOTHING
	local attack = shapeOf(body, "Circle", radius, blow)
	return EnemyAttacksService.Telegraph(body.Entity, attack, at, 0, seconds, nil, blow.Shared)
end

-- A line `width` wide from `from` along `degrees`, `length` long, landing in `seconds`: all at once but for a blow with a Speed.
function Blows.Line(
	body: Types.TBody,
	from: vector,
	degrees: number,
	length: number,
	width: number,
	seconds: number,
	how: TBlow?
): number
	local blow = how or NOTHING
	local attack = shapeOf(body, "Line", width, blow)
	local yaw = math.rad(degrees)
	return EnemyAttacksService.Telegraph(
		body.Entity,
		attack,
		from,
		yaw,
		seconds,
		length,
		blow.Shared,
		blow.Speed,
		blow.Head
	)
end

-- Whether a point round him is on a Slam's line along `degrees`, `half` either side of it.
function Blows.IsOnLine(root: vector, point: vector, degrees: number, half: number, far: number): boolean
	local turn, out = Watch.Round(root, point)
	local off = Watch.Off(turn, degrees)
	return out < far and math.abs(off) < 90 and math.abs(math.sin(math.rad(off)) * out) < half
end

-- Whether a point is in a band between `inner` and `outer`, from `fromTurn` to `toTurn` off `facing`.
function Blows.IsInBand(
	root: vector,
	point: vector,
	facing: number,
	inner: number,
	outer: number,
	fromTurn: number,
	toTurn: number
): boolean
	local turn, out = Watch.Round(root, point)
	local off = Watch.Off(turn, facing)
	return out > inner and out < outer and off <= fromTurn and off >= toTurn
end

function Blows.IsInCircles(feet: vector, list: { TCircle }): boolean
	for _, circle in list do
		local offset = (feet - circle.At) * vector.create(1, 0, 1)
		if vector.magnitude(offset) < circle.Radius then return true end
	end

	return false
end

-- `list` with whoever has waited longest first.
function Blows.Longest(list: { TWatched }): { TWatched }
	table.sort(list, function(a, b)
		return a.LandedAt < b.LandedAt
	end)
	return list
end

local function flat(offset: vector): number
	return vector.magnitude(offset * vector.create(1, 0, 1))
end

export type TAsk = {
	Root: vector,
	-- Where each will be as they land, in turn; and how many are wanted.
	Order: { TWatched },
	Many: number,
	Now: number,
	Seconds: number,
	-- Clear of this far out from Root (his ring); nil: anywhere.
	Ring: number?,
	-- Whom his crystal goes at, and how near it is thrown at least.
	Crystal: TWatched?,
	Nearest: number?,
	Ahead: { [any]: vector },
	-- How long each has waited, when that is not until now.
	Later: number?,
	-- Whether lava may lie or a circle land there; nil: anywhere with a floor.
	IsOpen: ((at: vector) -> boolean)?,
}

-- The circles laid for some players (TAsk), and whom each is laid at.
function Blows.Circles(tools: Types.TTools, ask: TAsk): ({ TCircle }, { [any]: boolean })
	local spots: { TCircle } = {}
	local laid: { TWatched } = {}
	local laidFor: { [any]: boolean } = {}
	local root, ring, isOpen = ask.Root, ask.Ring, ask.IsOpen
	local later = ask.Later or 0

	local function hasRoom(at: vector, radius: number): boolean
		if ring and flat(at - root) - radius < ring + Tune.GAP then return false end
		if isOpen and not isOpen(at) then return false end
		for _, spot in spots do
			if flat(at - spot.At) < radius + spot.Radius + Tune.GAP then return false end
		end
		return true
	end
	local function lay(at: vector, radius: number, slack: number): boolean
		if #spots >= Tune.MOST then return false end
		for step = 0, if slack > 0 then 2 else 0 do
			local away = slack * step / 2
			for turn = 0, if step == 0 then 0 else 315, 45 do
				local yaw = math.rad(turn)
				local to = at + vector.create(math.sin(yaw), 0, math.cos(yaw)) * away
				if not hasRoom(to, radius) then continue end
				table.insert(spots, { At = to, Radius = radius })
				return true
			end
		end
		return false
	end
	local function take(watched: TWatched)
		table.insert(laid, watched)
		laidFor[watched.Entity] = true
	end

	local done = 0
	for _, watched in ask.Order do
		local where = ask.Ahead[watched.Entity]
		local isInside = false
		for _, spot in spots do
			isInside = isInside or flat(where - spot.At) < spot.Radius - Tune.INSIDE
		end
		if isInside then
			take(watched)
			continue
		end
		local wait = Watch.Wait(watched, ask.Now) + later
		if done >= ask.Many and wait <= Tune.OWED then continue end

		local aim, isMoved = where, false
		if watched == ask.Crystal and ask.Nearest then
			local _, out = Watch.Round(root, where)
			if out < ask.Nearest then
				local away = (where - root) * vector.create(1, 0, 1) * (ask.Nearest / math.max(out, 1))
				aim, isMoved = vector.create(root.x + away.x, where.y, root.z + away.z), true
			end
		end
		local isWide = wait >= Tune.LATE and lay(aim, Tune.WIDE, if isMoved then 0 else Tune.WIDE_SLACK)
		if isWide or lay(aim, Tune.RADIUS, if isMoved then 0 else Tune.SLACK) then
			done += 1
			take(watched)
			continue
		end

		-- Too near another's for one of their own: the two share a wide one.
		for index, spot in spots do
			local with: TWatched? = nil
			local count = 0
			for _, other in laid do
				if flat(ask.Ahead[other.Entity] - spot.At) >= spot.Radius - Tune.INSIDE then continue end
				with = other
				count += 1
			end
			if count ~= 1 or not with then continue end
			local theirs = ask.Ahead[with.Entity]
			if flat(where - theirs) >= 2 * Tune.WIDE - Tune.SHARE then continue end
			table.remove(spots, index)
			if lay((where + theirs) / 2, Tune.WIDE, 0) then
				take(watched)
			else
				table.insert(spots, index, spot)
			end
			break
		end
	end

	local first: TWatched? = nil
	for _, watched in laid do
		if not first or watched.LandedAt < first.LandedAt then first = watched end
	end
	if first and Watch.Wait(first, ask.Now) + later >= Tune.LATE then
		lay(Watch.Ahead(tools, first, ask.Now, ask.Seconds, true), Tune.WIDE, 0)
	end

	return spots, laidFor
end

return Blows
