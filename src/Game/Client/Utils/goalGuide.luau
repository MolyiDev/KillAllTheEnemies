-- Where the run wants this player to go now, shown as the tutorial shows its crystal (the user's, 2026-12-26: a tester
-- stood at wave 6 with none of the six broken): arrows on the floor from their feet to it (podGuide), round what is in
-- the way (navRoute), and a beat on it, gold rings out of its foot. A mission's thing and an event's each keep a goal
-- here (New), told of every one that is coming (Expect), stands (Stand) and is over (Drop); of several the nearest is
-- shown, and it changing hands is seen, the arrows whipping round. One at a time
-- (EPriority).
--
-- It asks only while it helps. A thing to be shot (Until "Struck") is let be once this player has hit it, and asked for
-- again after AGAIN seconds without a hit; a place to be (Until "Near") is let be once they are in it, and again once
-- they are BACK studs out. As it starts to ask it calls: three quick beats, heard, the arrows dealt from their feet;
-- and calls again, each time later than the last, while they come no nearer. It is quiet under a boss, through a rest,
-- in a scene and for a body that is down (Context).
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
	-- The nearest is looked for this often; another takes its place only this many studs nearer, or this share.
	PICK_EVERY = 0.25,
	GAP = 8,
	GAP_SHARE = 0.2,
	-- The way's corners are kept up this often. A frame gives a way still being worked out FLOOD seconds, and the
	-- arrows wait for it up to WAIT, then lie straight.
	FOLLOW_EVERY = 0.1,
	FLOOD = 0.001,
	WAIT = 3,
	-- Struck, it is let be this long after the last hit; with another left, one that is over hands on after NEXT.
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
-- the arrows pour in, whether it stands, and since when.
type TSpot = {
	Name: any,
	At: Vector3,
	Stop: number,
	Ring: number,
	Middle: Vector3,
	IsOpen: boolean,
	OpenAt: number,
	Route: navRoute.TRoute,
	Corners: { Vector3 },
}

-- Of two goals with something standing, the higher is shown: what goes soonest.
goalGuide.EPriority = table.freeze({
	Mission = 1,
	Event = 2,
	Pod = 3,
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
}

export type TGoal = {
	Spec: TSpec,
	Spots: { [any]: TSpot },
	QuietUntil: number,
	IsNear: boolean,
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
local trail: podGuide.TGuide? = nil
-- What is asked for now (nil: nothing), and whether it was last frame.
local shown: TSpot? = nil
local shownGoal: TGoal? = nil
local isAsking = false
local pickAt, followAt, beatAt, callAt = 0, 0, 0, 0
local loudLeft, calls = 0, 0
-- How far it was as it last called.
local calledFrom = math.huge

local function feetOf(): Vector3?
	local root = Context.RootOf()
	return if root then root.Position - Vector3.yAxis * Tune.BODY else nil
end

-- The trail, made with the first thing asked for and kept for the rest.
local function trailTo(spot: TSpot): podGuide.TGuide
	local made = trail
	if made then
		made.Corners = spot.Corners
		podGuide.Aim(made, spot.At, spot.Stop, spot.Middle)
		return made
	end
	local new = podGuide.NewRound(spot.At, spot.Stop, spot.Middle, Tune.GOLD, Tune.PALE, feetOf)
	new.Corners = spot.Corners
	new.FloorAt = navRoute.FloorAt
	trail = new
	return new
end

local function hideTrail()
	local made = trail
	if made then podGuide.SetShown(made, false) end
end

-- Whether any of `goal`'s things stands.
local function hasOpen(goal: TGoal): boolean
	for _, spot in goal.Spots do
		if spot.IsOpen then return true end
	end
	return false
end

-- The goal that has the player: the highest with something standing, whether it asks or lets be.
local function ownerOf(): TGoal?
	local best: TGoal? = nil
	for _, goal in goals do
		if best and best.Spec.Priority >= goal.Spec.Priority then continue end
		if hasOpen(goal) then best = goal end
	end
	return best
end

-- How far `spot` is to walk from `feet`, or straight until its way is known.
local function farOf(spot: TSpot, feet: Vector3): number
	return navRoute.Far(spot.Route, feet) or ((spot.At - feet) * FLAT).Magnitude
end

-- The nearest of `goal`'s that stand, `current` kept while it is as good as any.
local function nearestOf(goal: TGoal, feet: Vector3, current: TSpot?): TSpot?
	local best: TSpot?, least = nil, math.huge
	for _, spot in goal.Spots do
		if not spot.IsOpen then continue end
		local far = farOf(spot, feet)
		if far < least then
			best, least = spot, far
		end
	end
	if not current or best == current or goal.Spots[current.Name] ~= current then return best end
	local mine = farOf(current, feet)
	return if least < mine - math.max(Tune.GAP, mine * Tune.GAP_SHARE) then best else current
end

-- Whether `goal` asks for `spot` of a player whose feet are at `feet`; a place is told whether they are in it.
local function isWanting(goal: TGoal, spot: TSpot, feet: Vector3, now: number): boolean
	local isWanted = goal.Spec.IsWanted
	if isWanted and not isWanted() then return false end
	if goal.Spec.Until == "Struck" then return now >= goal.QuietUntil end
	local away = ((spot.At - feet) * FLAT).Magnitude
	goal.IsNear = away < spot.Stop + (if goal.IsNear then goal.Spec.Back or Tune.BACK else 0)
	return not goal.IsNear
end

local function call(spot: TSpot, feet: Vector3, now: number)
	calls += 1
	callAt = now + math.min(Tune.CALL * calls, Tune.CALL_MOST)
	calledFrom = farOf(spot, feet)
	loudLeft, beatAt = Tune.LOUD, now
	local made = trail
	if made and made.IsShown then podGuide.Deal(made) end
end

local function beat(goal: TGoal, spot: TSpot, now: number)
	local isLoud = loudLeft > 0
	loudLeft = math.max(loudLeft - 1, 0)
	beatAt = now + (if loudLeft > 0 then Tune.LOUD_EVERY else Tune.BEAT)
	local ring = spot.Ring * (if isLoud then Tune.LOUD_RING else 1)
	siegeFx.Wave(spot.At, ring, Tune.RING_SECONDS, Tune.GOLD, math.min(ring * Tune.RING_THICK, Tune.THICK_MOST))
	siegeFx.Glints(spot.Middle, Tune.GLINTS, Tune.GOLD)
	if isLoud then SoundsCore.PlayFlatNamed("Station.Field", "Beckon") end
	local own = goal.Spec.Beat
	if own then own(spot.Name, isLoud) end
end

-- One way still being worked out, carried on a slice.
local function floodOne()
	local untilAt = os.clock() + Tune.FLOOD
	for _, goal in goals do
		for _, spot in goal.Spots do
			if spot.Route.IsReady then continue end
			navRoute.Step(spot.Route, untilAt)
			return
		end
	end
end

local function letBe()
	isAsking = false
	hideTrail()
end

local function step()
	local now = os.clock()
	floodOne()
	local goal = ownerOf()
	if not goal then
		shown, shownGoal = nil, nil
		letBe()
		for _, each in goals do
			if next(each.Spots) ~= nil then return end
		end
		-- Nothing is coming either.
		if connection then
			connection:Disconnect()
			connection = nil
		end
		return
	end

	local feet = feetOf()
	if not feet or Context.IsResting() or not Context.IsFree() then
		letBe()
		return
	end
	if goal ~= shownGoal or not shown or now >= pickAt then
		pickAt = now + Tune.PICK_EVERY
		local spot = nearestOf(goal, feet, if goal == shownGoal then shown else nil)
		if spot and spot ~= shown then
			shown, shownGoal = spot, goal
			navRoute.Follow(spot.Route, feet, spot.Corners)
			trailTo(spot)
			-- Another is asked for: called at once.
			isAsking = false
		end
	end
	local spot = shown
	if not spot then return end
	if not isWanting(goal, spot, feet, now) then
		letBe()
		return
	end

	if not isAsking then
		isAsking, calls = true, 0
		call(spot, feet, now)
	elseif now >= callAt then
		-- On their way there, they are not called again.
		if farOf(spot, feet) < calledFrom - Tune.NEARER then
			calledFrom, callAt = farOf(spot, feet), now + Tune.CALL
		else
			call(spot, feet, now)
		end
	end
	if now >= followAt then
		followAt = now + Tune.FOLLOW_EVERY
		navRoute.Follow(spot.Route, feet, spot.Corners)
	end
	if spot.Route.IsReady or now - spot.OpenAt >= Tune.WAIT then podGuide.SetShown(trail :: podGuide.TGuide, true) end
	if now >= beatAt then beat(goal, spot, now) end
end

local function wake()
	if connection then return end
	connection = RunService.PreRender:Connect(frameLabel("goalGuide", step))
end

-- ===== API

-- A goal of the run's, kept for the session: nothing is shown until one of its things stands.
function goalGuide.New(spec: TSpec): TGoal
	local goal: TGoal = { Spec = spec, Spots = {}, QuietUntil = 0, IsNear = false }
	table.insert(goals, goal)
	return goal
end

-- Where the run wants this player now, on the floor; nil with nothing standing.
function goalGuide.Place(): Vector3?
	local spot = shown
	return if spot then spot.At else nil
end

-- `name` of `goal` is on its way to `at` (its foot on the floor): the way there is worked out meanwhile.
function goalGuide.Expect(goal: TGoal, name: any, at: Vector3)
	local had = goal.Spots[name]
	if had and had.At == at then return end
	goal.Spots[name] = {
		Name = name,
		At = at,
		Stop = 0,
		Ring = 0,
		Middle = at,
		IsOpen = false,
		OpenAt = 0,
		Route = navRoute.New(at),
		Corners = {},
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
		goal.QuietUntil, goal.IsNear = 0, false
	end
	spot.Stop, spot.Ring, spot.Middle = stop, ring, middle
	spot.IsOpen, spot.OpenAt = true, os.clock()
end

-- A blow of `attackerId`'s on `name`: this player's lets it be, the arrows poured into it.
function goalGuide.Struck(goal: TGoal, name: any, attackerId: number)
	if not Context.IsSelf(attackerId) then return end
	local now = os.clock()
	local wasAsking = isAsking and shownGoal == goal and now >= goal.QuietUntil
	goal.QuietUntil = now + Tune.AGAIN
	local spot, made = goal.Spots[name], trail
	if not wasAsking or not spot or not made or not made.IsShown then return end
	isAsking = false
	made.Door = spot.Middle
	podGuide.Pour(made)
end

-- `name` is over: done with (`isDone`: the arrows still out pour into it, and what is left of the goal is asked for
-- next), or taken away.
function goalGuide.Drop(goal: TGoal, name: any, isDone: boolean)
	local spot = goal.Spots[name]
	if not spot then return end
	goal.Spots[name] = nil
	if isDone then goal.QuietUntil = os.clock() + Tune.NEXT end
	if shown ~= spot then return end
	shown, isAsking = nil, false
	local made = trail
	if not made or not made.IsShown then return end
	if isDone then
		podGuide.Pour(made)
	else
		podGuide.SetShown(made, false)
	end
end

return goalGuide
