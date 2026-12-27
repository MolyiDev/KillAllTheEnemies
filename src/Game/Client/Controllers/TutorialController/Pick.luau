-- Which crystal the commander is asked to shoot (Shoot), from what the player sees (the user's, 2026-12-21): the nearest
-- to them of those in front of the lens that a shot from the head can reach; with none on screen the one that takes the
-- least turning to, never one behind them because it is nearer. Kept while it is as good as any (KEEP, GAP, HOLD), so
-- it never flickers as they turn or walk; one they are shooting is theirs until they stop (Struck). Pure: it reads
-- nothing of the engine, and tools/lune/crystal_pick.luau runs it over the dig's own field.
local Pick = {}

-- A crystal as it is chosen by: its feet, its size's reach on the floor and its height.
export type TSpot = { At: Vector3, Foot: number, Height: number }

-- What the player sees: the lens (its place and axes, the tangents of half its angles) and their body's place.
export type TView = {
	Eye: Vector3,
	Look: Vector3,
	Right: Vector3,
	Up: Vector3,
	TanX: number,
	TanY: number,
	Feet: Vector3,
}

export type TPick = {
	Index: number?,
	-- When it was picked, since when it has been off the screen or behind something (nil: it is not), and until when it
	-- is held for being shot at.
	Since: number,
	LostSince: number?,
	HeldUntil: number,
}

local Tune = table.freeze({
	-- Bravo's four, the field's first, are never asked for.
	FIRST = 5,
	-- How much of the lens's half width and height a crystal is picked inside, and one picked is kept inside: well on
	-- the screen to be picked, at its very edge to be let go.
	ENTER = 0.8,
	KEEP = 0.97,
	-- The parts of its height looked for on the screen, and how far in front of the lens at the least.
	PARTS = table.freeze({ 0.1, 0.5, 0.9 }),
	-- It is on the screen with this much of its reach to a side there: up close its middle is off the edge while the rest
	-- of it fills a third of the view.
	WIDE = 0.6,
	NEAREST = 2,
	-- One further behind the body than this, and than it is beside it, is between it and the lens: seen, and never shot from
	-- the head. One beside it is as good as one ahead (the user's, 2026-12-26: a crystal filled the left of the screen, 2
	-- studs behind them, and the arrows led to one far off). One picked is let go of only this much further behind it.
	BEHIND = 1,
	BEHIND_KEEP = 4,
	-- One on another floor (the dig's decks) is this much further for each stud up or down past STEP.
	RISE = 2,
	STEP = 6,
	-- Another takes its place only this many studs nearer, or this share of its distance, and after HOLD seconds.
	GAP = 6,
	GAP_SHARE = 0.18,
	HOLD = 0.6,
	-- Off the screen or behind something this long, it is let go of.
	LOST = 0.3,
	-- The body's root over its feet.
	BODY = 3,
	-- With none on the screen, another takes its place only this many radians less turning away; a stud counts as
	-- STUD radians, which only parts two about as far round.
	TURN_GAP = math.rad(30),
	STUD = math.rad(0.06),
	-- How long one shot at is held for, and how many are looked at behind a wall before giving up on the rest.
	STRUCK = 4,
	LOOKS = 6,
})
Pick.Tune = Tune

local FLAT = Vector3.new(1, 0, 1)

function Pick.New(): TPick
	return { Index = nil, Since = -math.huge, LostSince = nil, HeldUntil = -math.huge }
end

-- Where the lens looks across the floor: a lens straight down or up looks the way its top or its foot points.
local function aheadOf(view: TView): Vector3
	local ahead = (view.Look - view.Up * view.Look.Y) * FLAT
	return if ahead.Magnitude > 1e-3 then ahead.Unit else Vector3.zAxis
end

local function awayFrom(view: TView, spot: TSpot): number
	local rise = math.max(math.abs(spot.At.Y + Tune.BODY - view.Feet.Y) - Tune.STEP, 0)
	return math.max(((spot.At - view.Feet) * FLAT).Magnitude - spot.Foot, 0) + rise * Tune.RISE
end

-- Whether some of `spot` is on the screen inside `share` of it, and in front of the body.
function Pick.IsSeen(view: TView, spot: TSpot, share: number): boolean
	local behind = if share > Tune.ENTER then Tune.BEHIND + Tune.BEHIND_KEEP else Tune.BEHIND
	local ahead, off = aheadOf(view), (spot.At - view.Feet) * FLAT
	local back = -off:Dot(ahead)
	if back > behind and back > (off + ahead * back).Magnitude + behind - Tune.BEHIND then return false end
	local reachX, reachY = view.TanX * share, view.TanY * share
	for _, part in Tune.PARTS do
		local to = spot.At + Vector3.new(0, spot.Height * part, 0) - view.Eye
		local depth = to:Dot(view.Look)
		if
			depth >= Tune.NEAREST
			and math.abs(to:Dot(view.Right)) <= depth * reachX + spot.Foot * Tune.WIDE
			and math.abs(to:Dot(view.Up)) <= depth * reachY
		then
			return true
		end
	end
	return false
end

-- How far round from where the lens looks `spot` is from the body (radians), a far one a little further.
local function turnTo(view: TView, spot: TSpot): number
	local to = (spot.At - view.Feet) * FLAT
	local distance = to.Magnitude
	if distance < 1e-3 then return 0 end
	return math.acos(math.clamp(to:Dot(aheadOf(view)) / distance, -1, 1)) + distance * Tune.STUD
end

-- The least of `spots` by `scoreOf` (nil: not one) that `canReach` answers for, looked for among the best LOOKS.
local function best(
	spots: { TSpot },
	scoreOf: (TSpot) -> number?,
	canReach: (index: number) -> boolean
): (number?, number)
	local tried: { [number]: boolean } = {}
	for _ = 1, Tune.LOOKS do
		local index, score = nil, math.huge
		for i = Tune.FIRST, #spots do
			local each = if tried[i] then nil else scoreOf(spots[i])
			if each and each < score then
				index, score = i, each
			end
		end
		if not index then break end
		if canReach(index) then return index, score end
		tried[index] = true
	end
	return nil, math.huge
end

local function take(pick: TPick, index: number, now: number): number
	pick.Index, pick.Since, pick.LostSince = index, now, nil
	return index
end

-- The crystal to shoot now, or nil with none but Bravo's. `canReach` says whether a shot from the head would land on
-- one (a ray: asked for a few each call, so call this a few times a second, not every frame).
function Pick.Step(
	pick: TPick,
	view: TView,
	spots: { TSpot },
	now: number,
	canReach: (index: number) -> boolean
): number?
	local current = pick.Index
	local spot = if current then spots[current] else nil
	if spot and now < pick.HeldUntil then return current end

	local isKept = spot ~= nil and Pick.IsSeen(view, spot, Tune.KEEP) and canReach(current :: number)
	if isKept then
		pick.LostSince = nil
		if now - pick.Since < Tune.HOLD then return current end
	end

	-- The nearest on the screen.
	local index, away = best(spots, function(each: TSpot): number?
		return if Pick.IsSeen(view, each, Tune.ENTER) then awayFrom(view, each) else nil
	end, canReach)
	if not spot then
		if index then return take(pick, index, now) end
	elseif isKept then
		if not index or index == current then return current end
		local mine = awayFrom(view, spot)
		if away < mine - math.max(Tune.GAP, mine * Tune.GAP_SHARE) then return take(pick, index, now) end
		return current
	else
		local lostSince = pick.LostSince or now
		pick.LostSince = lostSince
		if now - lostSince < Tune.LOST then return current end
		if index then return take(pick, index, now) end
	end

	-- None on the screen: the least turning, through whatever is in the way if there is no other.
	local function turnOf(each: TSpot): number?
		return turnTo(view, each)
	end
	local round, turn = best(spots, turnOf, canReach)
	if not round then
		round, turn = best(spots, turnOf, function(): boolean
			return true
		end)
	end
	if not round then return nil end
	if spot and round ~= current and turnTo(view, spot) - turn < Tune.TURN_GAP then return current end
	return if round == current then current else take(pick, round, now)
end

-- The player shot `index`: it is the one asked for while they keep at it (never one of Bravo's).
function Pick.Struck(pick: TPick, index: number, now: number)
	if index < Tune.FIRST then return end
	if pick.Index ~= index then take(pick, index, now) end
	pick.HeldUntil = now + Tune.STRUCK
end

return Pick
