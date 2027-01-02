-- The Slime Blaster as every side keeps it (PlanWeapons.md, tier 1's Mythic, the Slime's bundle's): each shot is a blob that
-- flies over the crowd onto the body it was sent at and sticks there. A body with FULL blobs on it swells, trembles and
-- pops: a round wet burst that hurts it and everybody round it and throws a blob onto each of them, who may swell and pop
-- in turn; one that dies with a blob on it pops where it fell. A boss holds BOSS_FULL and they go together.
-- The chain is held in: each pop is LINK_DECAY as hard as the one that set it off, throws no more blobs after LINKS of them
-- nor once its shot has set off CHAIN_MOST, and a shooter's pops go off one at a time, GAP apart.
-- The rule is written once (New, Shoot, Step) and dealt on whatever field it is given: the match's bodies
-- (WeaponService/Spells/Blob), the range's dummies (RangeService) and the balance tools' crowds (tools/lune/crowd.luau).
-- Reaches grow by the holder's Area and shoves by Shove (PassivesCore.Shape). No engine object at load: the tools read it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local SlimeBlasterCore = {}

SlimeBlasterCore.Tune = table.freeze({
	-- The slime swells as the trigger goes and spits RELEASE after it; a blob is never shorter in the air than FLIGHT_MIN
	-- (its speed is TGun.ProjectileSpeed), over the heads of what is in between: its arc is ARC of its way, within these.
	RELEASE = 0.05,
	FLIGHT_MIN = 0.12,
	ARC = 0.1,
	ARC_MIN = 0.7,
	ARC_MAX = 4.5,
	-- The body a shot is for: the nearest to where it was sent (flat, its own radius off), at most this far.
	AIM_REACH = 3.5,
	AIM_HEIGHT = 9,
	-- One whose body died on the way goes to the nearest within this of it.
	TURN_REACH = 5,
	-- Blobs a body holds before it pops, and a boss.
	FULL = 3,
	BOSS_FULL = 8,
	-- From the last blob to the pop: the swell is seen, then it goes. A boss's trembles longer.
	TREMBLE = 0.24,
	BOSS_TREMBLE = 0.55,
	-- One that died with blobs on it.
	DEAD_AFTER = 0.09,
	-- One set off by another's pop: the blob's way over to it, by how far it is.
	LINK_AFTER = 0.08,
	LINK_PER_STUD = 0.009,
	GAP = 0.09,
	LINK_DECAY = 0.72,
	LINKS = 5,
	CHAIN_MOST = 22,
	-- A pop throws a blob onto this many of those it reached, the nearest first.
	FEEDS = 6,
	-- What a pop is worth: POP times the shot's Damage to its body and AROUND of that to everybody whose edge is within
	-- SplashRadius (GRACE past what is drawn), by how many blobs were on it: how hard, how far.
	POP = 2.6,
	AROUND = 0.6,
	SHARES = table.freeze({ 0.6, 0.8, 1 }),
	REACHES = table.freeze({ 0.8, 0.9, 1 }),
	GRACE = 0.75,
	HEIGHT = 7,
	-- A boss's pop: this much of one pop for each blob on it, and this much wider.
	BOSS_BLOB = 0.5,
	BOSS_REACH = 1.35,
	-- The survivors round it are shoved Knockback at its middle, EDGE_SHOVE of that at its edge.
	EDGE_SHOVE = 0.45,
	-- A blob nobody adds to dries and drops off.
	STAYS = 9,
	-- Where the aim is taken (Pick): a body already fed this near the aim comes before the one under it, and one that needs
	-- no more is left for another this near.
	FED_REACH = 3,
	FULL_REACH = 8,
})
local Tune = SlimeBlasterCore.Tune

local FLAT = Vector3.new(1, 0, 1)

-- What the rule is dealt on. A body is whatever the field calls one.
export type TField = {
	-- Where its feet are; nil once it is dead or gone.
	Feet: (body: any) -> Vector3?,
	Radius: (body: any) -> number,
	IsBoss: (body: any) -> boolean,
	-- The living bodies whose edge is within `radius` of `at` (flat) and HEIGHT of its floor, into `into` (emptied first).
	Near: (at: Vector3, radius: number, into: { any }) -> (),
	-- `link`: 0 for the shot itself and the pop it set off, more down the chain.
	Deal: (shot: TShot, bodies: { any }, damage: number, link: number) -> (),
	Shove: (body: any, away: Vector3, studs: number) -> (),
	-- A blob is on `body`, its `load`th.
	OnFed: (body: any, load: number, at: Vector3) -> (),
	OnPopped: (pop: TPop) -> (),
	OnDried: (body: any) -> (),
}

export type TShot = { Caster: any, Gun: TData.TGun, IsCrit: boolean, CritScale: number }

export type TPop = {
	Body: any,
	-- Its feet.
	At: Vector3,
	Radius: number,
	Load: number,
	Link: number,
	IsBoss: boolean,
	Shot: TShot,
	-- Who got a blob of it, how many that makes, in how many seconds it is there.
	Fed: { { Body: any, Load: number, After: number } },
}

type TChain = { Left: number }

type TStuck = {
	Body: any,
	At: Vector3,
	Radius: number,
	IsBoss: boolean,
	Load: number,
	Shot: TShot,
	Link: number,
	Chain: TChain?,
	DueAt: number?,
	DriesAt: number,
}

type TBlob = { Shot: TShot, Body: any?, At: Vector3, LandAt: number }

export type TRule = {
	Field: TField,
	Blobs: { TBlob },
	Stuck: { [any]: TStuck },
	-- When each shooter's next pop may go.
	FreeAt: { [any]: number },
}

-- How many blobs fill a body.
function SlimeBlasterCore.Full(isBoss: boolean): number
	return if isBoss then Tune.BOSS_FULL else Tune.FULL
end

-- From a body's last blob to its pop.
function SlimeBlasterCore.Trembles(isBoss: boolean): number
	return if isBoss then Tune.BOSS_TREMBLE else Tune.TREMBLE
end

-- Seconds from the press to the blob sticking, `way` studs off.
function SlimeBlasterCore.LandsIn(gun: TData.TGun, way: number): number
	return Tune.RELEASE + math.max(way / (gun.ProjectileSpeed or 120), Tune.FLIGHT_MIN)
end

-- How high a blob goes over the straight way of `way` studs.
function SlimeBlasterCore.ArcHeight(way: number): number
	return math.clamp(way * Tune.ARC, Tune.ARC_MIN, Tune.ARC_MAX)
end

-- A pop of `load` blobs, `link` down its chain: how far it reaches, what its own body takes and what everybody round it
-- does (before a crit).
function SlimeBlasterCore.Pop(gun: TData.TGun, load: number, link: number, isBoss: boolean): (number, number, number)
	local splash = gun.SplashRadius or 5
	local one = gun.Damage * Tune.POP * Tune.LINK_DECAY ^ link
	if isBoss then return splash * Tune.BOSS_REACH, one * Tune.BOSS_BLOB * load, one * Tune.AROUND end
	local step = math.clamp(load, 1, Tune.FULL)
	local own = one * Tune.SHARES[step]
	return splash * Tune.REACHES[step], own, own * Tune.AROUND
end

-- What the aim is taken from: where a body stands (flat, its edge Radius out), the blobs on it and on their way to it.
export type TTarget = { At: Vector3, Radius: number, IsBoss: boolean, Load: number }

-- Which of `targets` a shot at `aim` goes for: the one there; before it one already fed close by, so a hold on the trigger
-- fills one body whatever walks across the aim; and past one that needs no more. nil: the aim itself.
function SlimeBlasterCore.Pick(targets: { TTarget }, aim: Vector3): number?
	local best, bestScore = nil, math.huge
	for index, target in targets do
		if target.Load >= SlimeBlasterCore.Full(target.IsBoss) then continue end
		local off = math.max(((target.At - aim) * FLAT).Magnitude - target.Radius, 0)
		if off > Tune.FULL_REACH then continue end
		-- Each blob on it brings it nearer: over FED_REACH it is as good as aimed at.
		local score = off - (if off <= Tune.FED_REACH and target.Load > 0 then Tune.FED_REACH + target.Load else 0)
		if score < bestScore then
			best, bestScore = index, score
		end
	end
	return best
end

-- ================================================================ The rule

function SlimeBlasterCore.New(field: TField): TRule
	return { Field = field, Blobs = {}, Stuck = {}, FreeAt = {} }
end

function SlimeBlasterCore.Clear(rule: TRule)
	table.clear(rule.Blobs)
	table.clear(rule.Stuck)
	table.clear(rule.FreeAt)
end

-- The blobs on `body`.
function SlimeBlasterCore.LoadOf(rule: TRule, body: any): number
	local stuck = rule.Stuck[body]
	return if stuck then stuck.Load else 0
end

-- A blob leaves for `body` (nil: the spot `at`), there at `landAt`.
function SlimeBlasterCore.Shoot(rule: TRule, shot: TShot, body: any?, at: Vector3, landAt: number)
	table.insert(rule.Blobs, { Shot = shot, Body = body, At = at, LandAt = landAt })
end

-- One more blob on `body`, whose feet are (or were) at `at`. Returns how many that makes.
local function feed(rule: TRule, body: any, at: Vector3, shot: TShot, link: number, chain: TChain?, now: number): number
	local field = rule.Field
	local stuck = rule.Stuck[body]
	if not stuck then
		stuck = {
			Body = body,
			At = at,
			Radius = field.Radius(body),
			IsBoss = field.IsBoss(body),
			Load = 0,
			Shot = shot,
			Link = link,
			Chain = chain,
			DueAt = nil,
			DriesAt = 0,
		}
		rule.Stuck[body] = stuck
	end
	-- One about to go takes no more.
	if stuck.DueAt then return stuck.Load end

	stuck.At = at
	stuck.Load += 1
	stuck.Shot, stuck.Link, stuck.Chain = shot, link, chain
	stuck.DriesAt = now + Tune.STAYS
	return stuck.Load
end

local near: { any } = {}
local one: { any } = table.create(1)
local round: { any } = {}
local reached: { { Body: any, At: Vector3, Way: number } } = {}

local function byWay(a, b): boolean
	return a.Way < b.Way
end

local function pop(rule: TRule, stuck: TStuck, now: number)
	local field, shot, body = rule.Field, stuck.Shot, stuck.Body
	rule.Stuck[body] = nil
	rule.FreeAt[shot.Caster] = now + Tune.GAP
	local link = stuck.Link
	local chain = stuck.Chain or { Left = Tune.CHAIN_MOST }
	chain.Left -= 1

	local radius, own, around = SlimeBlasterCore.Pop(shot.Gun, stuck.Load, link, stuck.IsBoss)
	local at = stuck.At
	field.Near(at, radius + Tune.GRACE, near)
	table.clear(round)
	table.clear(reached)
	for _, other in near do
		if other == body then continue end
		local feet = field.Feet(other)
		if not feet then continue end
		table.insert(round, other)
		table.insert(reached, { Body = other, At = feet, Way = ((feet - at) * FLAT).Magnitude })
	end

	if field.Feet(body) then
		one[1] = body
		field.Deal(shot, one, own * shot.CritScale, link)
	end
	if #round > 0 then field.Deal(shot, round, around * shot.CritScale, link) end

	-- A blob on each of the nearest, whom the blow killed too: they go off where they fell.
	local told = {}
	table.sort(reached, byWay)
	local feeds = if link < Tune.LINKS and chain.Left > 0 then math.min(#reached, Tune.FEEDS) else 0
	for index = 1, feeds do
		local each = reached[index]
		local after = Tune.LINK_AFTER + each.Way * Tune.LINK_PER_STUD
		local load = feed(rule, each.Body, each.At, shot, link + 1, chain, now)
		local fed = rule.Stuck[each.Body]
		local isDead = field.Feet(each.Body) == nil
		if not fed.DueAt and (isDead or load >= SlimeBlasterCore.Full(fed.IsBoss)) then
			fed.DueAt = now + after + (if fed.IsBoss and not isDead then Tune.BOSS_TREMBLE else 0)
		end
		table.insert(told, { Body = each.Body, Load = load, After = after })
	end
	field.OnPopped({
		Body = body,
		At = at,
		Radius = radius,
		Load = stuck.Load,
		Link = link,
		IsBoss = stuck.IsBoss,
		Shot = shot,
		Fed = told,
	})

	local knockback = shot.Gun.Knockback
	if not knockback then return end
	for _, each in reached do
		if not field.Feet(each.Body) then continue end
		local away = (each.At - at) * FLAT
		local share = 1 - (1 - Tune.EDGE_SHOVE) * math.clamp(each.Way / radius, 0, 1)
		field.Shove(each.Body, if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis, knockback * share)
	end
end

-- The living body nearest `at` that has room for another, within `reach`.
local function nearestOpen(rule: TRule, at: Vector3, reach: number): any?
	local field = rule.Field
	field.Near(at, reach, near)
	local best, bestWay = nil, math.huge
	for _, body in near do
		local stuck = rule.Stuck[body]
		if stuck and stuck.DueAt then continue end
		local feet = field.Feet(body)
		local way = if feet then ((feet - at) * FLAT).Magnitude else math.huge
		if way < bestWay then
			best, bestWay = body, way
		end
	end
	return best
end

local function land(rule: TRule, blob: TBlob, now: number)
	local field, shot = rule.Field, blob.Shot
	local body = blob.Body
	if not body then return end
	local feet = field.Feet(body)
	-- One dead with blobs on it is about to go: this one is lost in it. Any other's goes to the nearest.
	if not feet then
		if rule.Stuck[body] then return end
		body = nearestOpen(rule, blob.At, Tune.TURN_REACH)
		feet = if body then field.Feet(body) else nil
		if not body or not feet then return end
	end

	one[1] = body
	field.Deal(shot, one, shot.Gun.Damage * shot.CritScale, 0)
	local load = feed(rule, body, feet :: Vector3, shot, 0, nil, now)
	field.OnFed(body, load, feet :: Vector3)
	local stuck = rule.Stuck[body]
	if stuck.DueAt then return end
	if not field.Feet(body) then
		stuck.DueAt = now + Tune.DEAD_AFTER
	elseif load >= SlimeBlasterCore.Full(stuck.IsBoss) then
		stuck.DueAt = now + SlimeBlasterCore.Trembles(stuck.IsBoss)
	end
end

local due: { TStuck } = {}

local function byDue(a: TStuck, b: TStuck): boolean
	return (a.DueAt :: number) < (b.DueAt :: number)
end

function SlimeBlasterCore.Step(rule: TRule, now: number)
	local field, blobs = rule.Field, rule.Blobs
	for index = #blobs, 1, -1 do
		local blob = blobs[index]
		if now < blob.LandAt then continue end
		blobs[index] = blobs[#blobs]
		blobs[#blobs] = nil
		land(rule, blob, now)
	end
	if next(rule.Stuck) == nil then return end

	table.clear(due)
	for body, stuck in rule.Stuck do
		local feet = field.Feet(body)
		if feet then
			stuck.At = feet
		elseif not stuck.DueAt then
			-- Whoever killed it.
			stuck.DueAt = now + Tune.DEAD_AFTER
		end
		if stuck.DueAt then
			if now >= stuck.DueAt then table.insert(due, stuck) end
		elseif now >= stuck.DriesAt then
			rule.Stuck[body] = nil
			field.OnDried(body)
		end
	end
	if #due == 0 then return end

	table.sort(due, byDue)
	for _, stuck in due do
		if now >= (rule.FreeAt[stuck.Shot.Caster] or 0) then pop(rule, stuck, now) end
	end
end

return SlimeBlasterCore
