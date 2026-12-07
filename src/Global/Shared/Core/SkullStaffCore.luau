-- The Skull Staff as every side keeps it (PlanWeapons.md, the Lich bundle's tier 4 Mythic): every cast its jaw snaps
-- open and SKULLS flaming skulls burst out in a fan, then each hunts: it turns onto a body near the aim, bites it, and
-- turns on the nearest body it has not bitten, BITES bites a skull, each on a different body (a skull with only a boss
-- left in reach bites it once and burns out). Every HEAD_EVERY-th cast is the Death's Head: a giant skull let out of
-- the staff's jaws flies slowly down the aim at chest height, chomping every body it closes on, and where it stops (a
-- wall, the end of its reach) it bursts into SWARM small skulls that hunt as a cast's do.
--
-- A hunt is planned when it starts, from the bodies where the server has them (Plan): which body each skull bites and
-- when. The server deals each bite then if its body still stands, and every client draws each skull steered onto the
-- body it is after so it arrives on that beat (SkullStaffController, skullFx). The Death's Head's line is worked out
-- the same way on every side (HeadLine, HeadAt); its chomps are the server's, as it passes. The server deals on these
-- numbers (WeaponService/Spells/Skulls, RangeService), the clients draw them and the balance tools score them
-- (tools/lune/crowd.luau), so a change here moves all three. Reaches grow by the holder's Area and the Death's Head
-- comes sooner by their Charge (PassivesCore), so each function taking `gun` takes the record as its holder has it
-- shaped. No engine object at load: the headless tools read it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local SkullStaffCore = {}

SkullStaffCore.Tune = table.freeze({
	-- A cast: SKULLS skulls, each biting up to BITES bodies. They leave the jaws RELEASE after the press (the jaw's snap
	-- in skullStaffMotion) and fan out for FAN_SECONDS before they turn onto their first body; each turn onto the next
	-- costs TURN_SECONDS, and between bites a skull flies at SPEED studs a second along the straight line (a client
	-- curves it, arriving on the same beat).
	SKULLS = 3,
	BITES = 3,
	RELEASE = 0.14,
	FAN_SECONDS = 0.16,
	TURN_SECONDS = 0.06,
	SPEED = 80,
	-- A skull's first body is the nearest to the aim within FIRST_REACH of it (each skull of a cast another, while
	-- there are enough); its next, the nearest within NEXT_REACH of the body it just bit that it has not bitten, a
	-- body another skull of the same hunt is already after counting CLAIM_STUDS further off, so a hunt spreads. Long
	-- reaches are what find a few bodies spread wide (at 16 and 18 it killed 1.9 a second into the tools' 6).
	FIRST_REACH = 28,
	NEXT_REACH = 26,
	CLAIM_STUDS = 9,
	-- A body the bites already on their way will kill counts this much further off: a skull goes for one that still
	-- stands a chance first, and only with nothing else in reach finishes one that is doomed.
	DOOMED_STUDS = 60,
	-- A hunt never takes a skull further than this from where it left.
	MOST_STUDS = 170,
	-- A bite on a boss is this share of one. At 1 (Balance.md section 3, 2026-12-06): a skull bites a body once, so a
	-- boss takes one bite a skull and 604 a second, the Double Axe's figure; lower it if the bites grow.
	BOSS_SCALE = 1,
	-- The Death's Head: every HEAD_EVERY-th cast (sooner by Charge). The staff is raised and the skull grows in its jaws
	-- for HEAD_RELEASE, then it flies from HEAD_OUT studs ahead of the eye, HEAD_DROP under it, level down the aim's flat
	-- way at HEAD_SPEED studs a second, to HEAD_REACH or a wall (stopping HEAD_WALL short of it). It chomps every body
	-- whose feet come within HEAD_RADIUS across the floor of its middle and HEAD_HEIGHT up or down, once each, for
	-- HEAD_SHARE of the cast (a boss BOSS_SCALE of that), and bursts where it stops into SWARM skulls.
	HEAD_EVERY = 6,
	HEAD_RELEASE = 0.55,
	HEAD_OUT = 2.5,
	HEAD_DROP = 1.6,
	HEAD_SPEED = 16,
	HEAD_REACH = 56,
	HEAD_WALL = 2,
	HEAD_RADIUS = 5,
	HEAD_HEIGHT = 6,
	HEAD_SHARE = 2,
	SWARM = 8,
	-- How big the Death's Head is, studs: what skullFx stands it off the staff's jaws by as it grows (drawn, the model is
	-- 3.4 across and 5.3 from chin to crown). The chomp's reach is HEAD_RADIUS.
	HEAD_SIZE = 4.2,
})
local Tune = SkullStaffCore.Tune

-- A body as a hunt sees it: who it is (the caller's id: an index, an instance id), where (its chest), whether a boss,
-- and the health it has left once the bites already on their way to it have landed (Plan takes its own off too).
export type TPrey = { Id: number, At: Vector3, IsBoss: boolean, Left: number }

-- One skull's hunt: the ids it bites in order and when (seconds after the hunt began, the cast's press or the Death's
-- Head's burst). Empty: there was nothing to hunt, and it flies at the aim and burns out.
export type THunt = { Ids: { number }, Beats: { number } }

-- Every how many casts of `gun` the Death's Head comes (sooner by its holder's Charge).
function SkullStaffCore.HeadEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.HEAD_EVERY, gun)
end

-- Whether cast number `count` (1 the first since the staff was handed over, as WeaponService counts) is the Death's
-- Head.
function SkullStaffCore.IsHead(count: number, gun: TData.TGun?): boolean
	return count > 0 and count % SkullStaffCore.HeadEvery(gun) == 0
end

-- The Death's Head's charge after cast `count`: the share of the way to it (0 to 1), and whether the next is it.
function SkullStaffCore.Charge(count: number, gun: TData.TGun?): (number, boolean)
	local every = SkullStaffCore.HeadEvery(gun)
	return (count % every) / math.max(every - 1, 1), (count + 1) % every == 0
end

-- The reaches as `gun`'s holder has them (Area).
function SkullStaffCore.FirstReach(gun: TData.TGun?): number
	return Tune.FIRST_REACH * PassivesCore.Area(gun)
end

function SkullStaffCore.NextReach(gun: TData.TGun?): number
	return Tune.NEXT_REACH * PassivesCore.Area(gun)
end

function SkullStaffCore.HeadRadius(gun: TData.TGun?): number
	return Tune.HEAD_RADIUS * PassivesCore.Area(gun)
end

-- How far round a hunt's start the bodies it could ever reach stand: what a caller gathers.
function SkullStaffCore.HuntReach(gun: TData.TGun?): number
	return SkullStaffCore.FirstReach(gun) + (Tune.BITES - 1) * SkullStaffCore.NextReach(gun)
end

-- Seconds a skull takes to fly `studs` onto its next body, turning onto it first.
function SkullStaffCore.HopSeconds(studs: number): number
	return Tune.TURN_SECONDS + studs / Tune.SPEED
end

-- Scratch for Plan, kept between calls.
local claims: { [number]: number } = {}
local bittenBy: { { [number]: true } } = {}
local places: { Vector3 } = {}
local times: { number } = {}
local isDone: { boolean } = {}
local isTooFar: { boolean } = {}

-- `skulls` hunts from `from`, the first bodies picked round `aim`, the first bite no sooner than `lead` seconds (the
-- release and fan), each bite `bite` damage, written into `out` (one THunt a skull, reused when there). `prey` is every
-- body that could be reached (HuntReach round `aim`); the hunts go round by round, each skull's first bite, then each
-- one's second, so a crowd is shared out, no two skulls of one hunt start on the same body while there is another, and
-- a body already doomed is left to the bites coming for it.
function SkullStaffCore.Plan(
	prey: { TPrey },
	from: Vector3,
	aim: Vector3,
	skulls: number,
	lead: number,
	bite: number,
	gun: TData.TGun?,
	out: { THunt }
): { THunt }
	local firstReach, nextReach = SkullStaffCore.FirstReach(gun), SkullStaffCore.NextReach(gun)
	table.clear(claims)
	for skull = 1, skulls do
		local hunt = out[skull]
		if hunt then
			table.clear(hunt.Ids)
			table.clear(hunt.Beats)
		else
			out[skull] = { Ids = {}, Beats = {} }
		end
		local bitten = bittenBy[skull]
		if bitten then
			table.clear(bitten)
		else
			bittenBy[skull] = {}
		end
		places[skull] = from
		times[skull] = lead
		isDone[skull] = false
	end
	for skull = #out, skulls + 1, -1 do
		out[skull] = nil
	end

	-- Measured once a plan, not once a round: the caster does not move while it is worked out.
	table.clear(isTooFar)
	for index, body in prey do
		isTooFar[index] = (body.At - from).Magnitude > Tune.MOST_STUDS
	end

	for round = 1, Tune.BITES do
		for skull = 1, skulls do
			if isDone[skull] then continue end
			local bitten = bittenBy[skull]
			local at = places[skull]
			-- The first body is picked round the aim, the next round the last body bitten.
			local centre = if round == 1 then aim else at
			local reach = if round == 1 then firstReach else nextReach
			local best, bestScore = 0, math.huge
			for index, body in prey do
				if bitten[index] or isTooFar[index] then continue end
				local studs = (body.At - centre).Magnitude
				if studs > reach then continue end
				local score = studs
					+ (claims[index] or 0) * Tune.CLAIM_STUDS
					+ (if body.Left <= 0 then Tune.DOOMED_STUDS else 0)
				if score < bestScore then
					best, bestScore = index, score
				end
			end
			if best == 0 then
				isDone[skull] = true
				continue
			end

			local body = prey[best]
			times[skull] += SkullStaffCore.HopSeconds((body.At - at).Magnitude)
			places[skull] = body.At
			bitten[best] = true
			claims[best] = (claims[best] or 0) + 1
			body.Left -= bite * (if body.IsBoss then Tune.BOSS_SCALE else 1)
			local hunt = out[skull]
			hunt.Ids[round] = body.Id
			hunt.Beats[round] = times[skull]
		end
	end

	return out
end

-- The Death's Head's line for a cast from the eye at `eye` toward `aimPoint`: where it sets off, its flat unit way, and
-- how far it flies. `wallCast(origin, direction)` returns how far along `direction` a wall stands (its length when
-- none), the caller's cast at the arena; nil on a flat floor (the tools). `fallback` is the way when the aim is
-- straight up or down.
function SkullStaffCore.HeadLine(
	eye: Vector3,
	aimPoint: Vector3,
	fallback: Vector3,
	wallCast: ((origin: Vector3, direction: Vector3) -> number)?
): (Vector3, Vector3, number)
	local flat = Vector3.new(aimPoint.X - eye.X, 0, aimPoint.Z - eye.Z)
	if flat.Magnitude < 1e-3 then flat = Vector3.new(fallback.X, 0, fallback.Z) end
	local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local start = eye - Vector3.yAxis * Tune.HEAD_DROP + way * Tune.HEAD_OUT
	local reach = Tune.HEAD_REACH
	if wallCast then
		local wall = wallCast(eye - Vector3.yAxis * Tune.HEAD_DROP, way * (Tune.HEAD_OUT + reach + Tune.HEAD_WALL))
		reach = math.clamp(wall - Tune.HEAD_OUT - Tune.HEAD_WALL, 0, reach)
	end
	return start, way, reach
end

-- Where the Death's Head is `age` seconds after its cast (in the jaws until HEAD_RELEASE), and how far down its line.
function SkullStaffCore.HeadAt(start: Vector3, way: Vector3, reach: number, age: number): (Vector3, number)
	local along = math.clamp((age - Tune.HEAD_RELEASE) * Tune.HEAD_SPEED, 0, reach)
	return start + way * along, along
end

-- Whether a body whose feet are at `feet` is in the Death's Head's jaws at `at` (its middle), for `gun`'s holder.
function SkullStaffCore.InJaws(at: Vector3, feet: Vector3, bodyRadius: number, gun: TData.TGun?): boolean
	local reach = SkullStaffCore.HeadRadius(gun) + bodyRadius
	local dx, dz = feet.X - at.X, feet.Z - at.Z
	if dx * dx + dz * dz > reach * reach then return false end
	return math.abs(feet.Y - (at.Y - Tune.HEAD_DROP)) <= Tune.HEAD_HEIGHT
end

return SkullStaffCore
