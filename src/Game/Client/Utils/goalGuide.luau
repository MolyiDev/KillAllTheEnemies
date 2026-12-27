-- Where the run wants this player to go now, shown as the tutorial shows its crystal (the user's, 2026-12-26: a tester
-- stood at wave 6 with none of the six broken): arrows on the floor from their feet to it (podGuide), round what is in
-- the way (navRoute), and a beat on it, gold rings out of its foot. A mission's thing, an event's, a boss's chest each
-- keep a goal here (New), told of every one that is coming (Expect), stands (Stand) and is over (Drop).
--
-- **Everything that stands has its arrows until it is over** (the user's, 2026-12-26: they went out as another crystal
-- was hit): two crystals have two trails, an event's thing one beside them, and where two ways run together only one is
-- laid (podGuide's Row, in the order of EPriority, then the nearest to walk to). A place reached has no
-- arrows left to lay.
-- The beat is what lets be: a thing to be shot (Until "Struck") beats no more once this player has hit it, and again
-- after AGAIN seconds without a hit; a place to be (Until "Near") once they are in it, and again once they are BACK
-- studs out. As a goal starts to ask it calls: three quick beats, heard, white run out along its arrows; and calls
-- again, each time later than the last, while they come no nearer. All of it is gone under a boss, through a rest (but
-- for a goal of the rest's: InRest), in a scene and for a body that is down (Context).
-- On os.clock, as podGuide.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local navRoute = require(script.Parent.navRoute)
local podGuide = require(script.Parent.podGuide)
local siegeFx = require(script.Parent.siegeFx)
local frameLabel = require(script.Parent.Parent.Parent.GlobalClient.Utils.frameLabel)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local goalGuide = {}

local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The tutorial's gold (TutorialController/Shoot): here is where you go.
	GOLD = Color3.fromRGB(255, 193, 59),
	PALE = Color3.fromRGB(255, 240, 190),
	-- The most arrows a trail has, by how many trails are out.
	MOST = table.freeze({ 10, 8, 6 }),
	-- Of one goal's, the nearest's trail is the one that lies whole: looked for this often, another takes its place
	-- only this many studs nearer, and this share.
	RANK_EVERY = 0.25,
	GAP = 8,
	GAP_SHARE = 0.2,
	-- A trail reached is laid again this far out of its end.
	OUT = 4,
	-- The way's corners are kept up this often. A frame gives a way still being worked out FLOOD seconds, and the
	-- arrows wait for it up to WAIT, then lie straight.
	FOLLOW_EVERY = 0.1,
	FLOOD = 0.001,
	WAIT = 3,
	-- Struck, it beats no more for this long after the last hit; with another left, one that is over hands on after
	-- NEXT.
	AGAIN = 12,
	NEXT = 1.2,
	-- Left, a place is asked for again this far out of it, or its goal's own Back.
	BACK = 12,
	-- Its beat: a ring every BEAT seconds out to its Ring. A call is LOUD beats LOUD_EVERY apart (never quicker: a big
	-- thing going white three times is close to a strobe), their rings LOUD_RING times as far.
	BEAT = 1.8,
	RING_SECONDS = 0.7,
	RING_THICK = 0.13,
	THICK_MOST = 4,
	LOUD = 3,
	LOUD_EVERY = 0.5,
	LOUD_RING = 1.35,
	-- It calls again CALL seconds after it first did, each later than the last by as much, to CALL_MOST; never while
	-- the player has come NEARER studs since.
	CALL = 10,
	CALL_MOST = 30,
	NEARER = 8,
	GLINTS = 6,
	-- A body's root over its feet.
	BODY = 3,
})

-- One thing that may be asked for: its place on the floor, where the arrows end off it, how far its rings run, where
-- the arrows pour in, whether it stands, and since when; its trail (nil: none yet), whether they are at its end, and
-- when its corners are kept up next.
type TSpot = {
	Goal: any,
	Name: any,
	At: Vector3,
	Stop: number,
	Ring: number,
	Middle: Vector3,
	IsOpen: boolean,
	OpenAt: number,
	Route: navRoute.TRoute,
	Corners: { Vector3 },
	Trail: podGuide.TGuide?,
	IsIn: boolean,
	FollowAt: number,
}

-- Of two goals with something standing, the higher's trail lies whole and is Place's: what goes soonest.
goalGuide.EPriority = table.freeze({
	Mission = 1,
	Event = 2,
	Pod = 3,
	Chest = 4,
})

export type TSpec = {
	-- An EPriority.
	Priority: number,
	Until: "Struck" | "Near",
	-- What the thing itself does on each beat (nil: its ring alone).
	Beat: ((name: any, isLoud: boolean) -> ())?,
	-- Studs out of a place it is asked for again (nil: BACK).
	Back: number?,
	-- Whether this player needs it shown now (nil: always).
	IsWanted: (() -> boolean)?,
	-- Shown through a rest too.
	InRest: boolean?,
}

export type TGoal = {
	Spec: TSpec,
	Spots: { [any]: TSpot },
	QuietUntil: number,
	IsNear: boolean,
	-- Whether it asks now, when it beats and calls next, the loud beats left, how often it has called and how far its
	-- nearest was as it last did.
	IsAsking: boolean,
	BeatAt: number,
	CallAt: number,
	LoudLeft: number,
	Calls: number,
	CalledFrom: number,
}

-- Filled by its owner (MissionsController): the root of this player's living body, whether nothing else has them now,
-- and whether a blow is theirs. IsResting is RestController's.
goalGuide.Context = {
	RootOf = function(): BasePart?
		return nil
	end,
	IsFree = function(): boolean
		return true
	end,
	IsSelf = function(_attackerId: number): boolean
		return true
	end,
	IsResting = function(): boolean
		return false
	end,
}
local Context = goalGuide.Context

local goals: { TGoal } = {}
local connection: RBXScriptConnection? = nil
-- What stands, by its goal's priority, then the nearest first.
local standing: { TSpot } = {}
local rankAt = 0
-- The trails out, in that order.
local row = podGuide.Row

local function feetOf(): Vector3?
	local root = Context.RootOf()
	return if root then root.Position - Vector3.yAxis * Tune.BODY else nil
end

local function trailOf(spot: TSpot): podGuide.TGuide
	local made = spot.Trail
	if made then return made end
	local new = podGuide.NewRound(spot.At, spot.Stop, spot.Middle, Tune.GOLD, Tune.PALE, feetOf)
	new.Corners = spot.Corners
	new.FloorAt = navRoute.FloorAt
	new.Row = row
	spot.Trail = new
	return new
end

local function hideTrail(spot: TSpot)
	local made = spot.Trail
	if made then podGuide.SetShown(made, false) end
end

-- Whether any of `goal`'s things stands.
local function hasOpen(goal: TGoal): boolean
	for _, spot in goal.Spots do
		if spot.IsOpen then return true end
	end
	return false
end

-- How far `spot` is to walk from `feet`, or straight until its way is known.
local function farOf(spot: TSpot, feet: Vector3): number
	return navRoute.Far(spot.Route, feet) or ((spot.At - feet) * FLAT).Magnitude
end

-- The nearest of `goal`'s that stand.
local function nearestOf(goal: TGoal, feet: Vector3): TSpot?
	local best: TSpot?, least = nil, math.huge
	for _, spot in goal.Spots do
		if not spot.IsOpen then continue end
		local far = farOf(spot, feet)
		if far < least then
			best, least = spot, far
		end
	end
	return best
end

-- Whether `goal` may show its things to this player now.
local function isWanted(goal: TGoal, isResting: boolean): boolean
	if isResting and not goal.Spec.InRest then return false end
	local wants = goal.Spec.IsWanted
	return not wants or wants()
end

-- Whether `goal` beats for a player whose feet are at `feet`; a place is told whether they are in it.
local function isBeating(goal: TGoal, feet: Vector3, now: number): boolean
	if goal.Spec.Until == "Struck" then return now >= goal.QuietUntil end
	local out = if goal.IsNear then goal.Spec.Back or Tune.BACK else 0
	goal.IsNear = false
	for _, spot in goal.Spots do
		if spot.IsOpen and ((spot.At - feet) * FLAT).Magnitude < spot.Stop + out then goal.IsNear = true end
	end
	return not goal.IsNear
end

local function call(goal: TGoal, far: number, now: number)
	goal.Calls += 1
	goal.CallAt = now + math.min(Tune.CALL * goal.Calls, Tune.CALL_MOST)
	goal.CalledFrom = far
	goal.LoudLeft, goal.BeatAt = Tune.LOUD, now
	for _, spot in goal.Spots do
		local made = spot.Trail
		if made then podGuide.Call(made) end
	end
end

-- Every one of `goal`'s beats at once, heard once.
local function beat(goal: TGoal, now: number)
	local isLoud = goal.LoudLeft > 0
	goal.LoudLeft = math.max(goal.LoudLeft - 1, 0)
	goal.BeatAt = now + (if goal.LoudLeft > 0 then Tune.LOUD_EVERY else Tune.BEAT)
	local own = goal.Spec.Beat
	for _, spot in goal.Spots do
		if not spot.IsOpen then continue end
		local ring = spot.Ring * (if isLoud then Tune.LOUD_RING else 1)
		siegeFx.Wave(spot.At, ring, Tune.RING_SECONDS, Tune.GOLD, math.min(ring * Tune.RING_THICK, Tune.THICK_MOST))
		siegeFx.Glints(spot.Middle, Tune.GLINTS, Tune.GOLD)
		if own then own(spot.Name, isLoud) end
	end
	if isLoud then SoundsCore.PlayFlatNamed("Station.Field", "Beckon") end
end

-- One way still being worked out, carried on a slice.
local function floodOne()
	local untilAt = os.clock() + Tune.FLOOD
	for _, goal in goals do
		for _, spot in goal.Spots do
			if navRoute.IsFresh(spot.Route) then continue end
			navRoute.Step(spot.Route, untilAt)
			return
		end
	end
end

-- Its beat and its calls, while it asks.
local function stepBeat(goal: TGoal, feet: Vector3, now: number)
	if not isBeating(goal, feet, now) then
		goal.IsAsking = false
		return
	end
	if not goal.IsAsking then
		goal.IsAsking, goal.Calls = true, 0
		goal.CallAt = now
	end
	if now >= goal.CallAt then
		local nearest = nearestOf(goal, feet)
		local far = if nearest then farOf(nearest, feet) else 0
		-- On their way there, they are not called again.
		if goal.Calls > 0 and far < goal.CalledFrom - Tune.NEARER then
			goal.CalledFrom, goal.CallAt = far, now + Tune.CALL
		else
			call(goal, far, now)
		end
	end
	if now >= goal.BeatAt then beat(goal, now) end
end

-- One thing's trail, laid while there is some way to walk to it.
local function stepTrail(spot: TSpot, feet: Vector3, now: number)
	local away = ((spot.At - feet) * FLAT).Magnitude
	spot.IsIn = away < spot.Stop + (if spot.IsIn then Tune.OUT else 0)
	if spot.IsIn then
		hideTrail(spot)
		return
	end
	if now >= spot.FollowAt then
		spot.FollowAt = now + Tune.FOLLOW_EVERY
		navRoute.Follow(spot.Route, feet, spot.Corners)
	end
	if not spot.Trail and not spot.Route.IsReady and now - spot.OpenAt < Tune.WAIT then return end
	local made = trailOf(spot)
	table.insert(row, made)
	podGuide.SetShown(made, true)
end

-- Of one goal's, one plainly nearer goes before.
local function rank(feet: Vector3, now: number)
	if now < rankAt then return end
	rankAt = now + Tune.RANK_EVERY
	for index = 2, #standing do
		local before, spot = standing[index - 1], standing[index]
		if before.Goal ~= spot.Goal then continue end
		local far = farOf(before, feet)
		if farOf(spot, feet) >= far - math.max(Tune.GAP, far * Tune.GAP_SHARE) then continue end
		standing[index - 1], standing[index] = spot, before
	end
end

local function letBe()
	for _, spot in standing do
		hideTrail(spot)
	end
	for _, goal in goals do
		goal.IsAsking = false
	end
end

local function step()
	local now = os.clock()
	floodOne()
	table.clear(row)
	if #standing == 0 then
		for _, goal in goals do
			if next(goal.Spots) ~= nil then return end
		end
		-- Nothing is coming either.
		if connection then
			connection:Disconnect()
			connection = nil
		end
		return
	end

	local feet = feetOf()
	if not feet or not Context.IsFree() then
		letBe()
		return
	end
	rank(feet, now)
	local isResting = Context.IsResting()
	for _, goal in goals do
		if not hasOpen(goal) then continue end
		if isWanted(goal, isResting) then
			stepBeat(goal, feet, now)
			continue
		end
		goal.IsAsking = false
		for _, spot in goal.Spots do
			hideTrail(spot)
		end
	end
	for _, spot in standing do
		if isWanted(spot.Goal, isResting) then stepTrail(spot, feet, now) end
	end
	local most = Tune.MOST[math.min(#row, #Tune.MOST)]
	for _, made in row do
		made.Most = most
	end
end

local function wake()
	if connection then return end
	connection = RunService.PreRender:Connect(frameLabel("goalGuide", step))
end

-- `spot` off what stands, its trail let go: poured into the thing (`isPoured`), or faded where it lies.
local function forget(spot: TSpot, isPoured: boolean)
	local index = table.find(standing, spot)
	if index then table.remove(standing, index) end
	local made = spot.Trail
	if not made then return end
	spot.Trail = nil
	index = table.find(row, made)
	if index then table.remove(row, index) end
	if isPoured and made.IsShown then podGuide.Pour(made) end
	podGuide.Destroy(made)
end

-- ===== API

-- A goal of the run's, kept for the session: nothing is shown until one of its things stands.
function goalGuide.New(spec: TSpec): TGoal
	local goal: TGoal = {
		Spec = spec,
		Spots = {},
		QuietUntil = 0,
		IsNear = false,
		IsAsking = false,
		BeatAt = 0,
		CallAt = 0,
		LoudLeft = 0,
		Calls = 0,
		CalledFrom = math.huge,
	}
	table.insert(goals, goal)
	return goal
end

-- Where the run wants this player now, on the floor; nil with nothing standing.
function goalGuide.Place(): Vector3?
	local spot = standing[1]
	return if spot then spot.At else nil
end

-- `name` of `goal` is on its way to `at` (its foot on the floor): the way there is worked out meanwhile.
function goalGuide.Expect(goal: TGoal, name: any, at: Vector3)
	local had = goal.Spots[name]
	if had and had.At == at then return end
	if had then forget(had, false) end
	goal.Spots[name] = {
		Goal = goal,
		Name = name,
		At = at,
		Stop = 0,
		Ring = 0,
		Middle = at,
		IsOpen = false,
		OpenAt = 0,
		Route = navRoute.New(at),
		Corners = {},
		Trail = nil,
		IsIn = false,
		FollowAt = 0,
	}
	wake()
end

-- `name` stands at `at`: the arrows end `stop` studs off it and pour in at `middle`, its rings run `ring` out.
function goalGuide.Stand(goal: TGoal, name: any, at: Vector3, stop: number, ring: number, middle: Vector3)
	goalGuide.Expect(goal, name, at)
	local spot = goal.Spots[name]
	if spot.IsOpen then return end
	-- The first of a new lot is asked for whatever was struck before.
	if not hasOpen(goal) then
		goal.QuietUntil, goal.IsNear, goal.IsAsking = 0, false, false
	end
	spot.Stop, spot.Ring, spot.Middle = stop, ring, middle
	spot.IsOpen, spot.OpenAt = true, os.clock()
	local place = #standing + 1
	while place > 1 and standing[place - 1].Goal.Spec.Priority < goal.Spec.Priority do
		place -= 1
	end
	table.insert(standing, place, spot)
end

-- A blow of `attackerId`'s on one of `goal`'s: this player's quiets its beat, never its arrows.
function goalGuide.Struck(goal: TGoal, attackerId: number)
	if Context.IsSelf(attackerId) then goal.QuietUntil = os.clock() + Tune.AGAIN end
end

-- `name` is over: done with (`isDone`: the arrows still out pour into it, and what is left of the goal calls next), or
-- taken away.
function goalGuide.Drop(goal: TGoal, name: any, isDone: boolean)
	local spot = goal.Spots[name]
	if not spot then return end
	goal.Spots[name] = nil
	if isDone then
		goal.QuietUntil = os.clock() + Tune.NEXT
		goal.IsAsking = false
	end
	forget(spot, isDone)
end

return goalGuide
