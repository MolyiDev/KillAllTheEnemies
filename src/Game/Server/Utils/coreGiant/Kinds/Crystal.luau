-- The Crystal Giant (wave 40): whose turn is it, and what floor is still dry? Assets/models/Bosses/CoreGiant/moves/FIGHT.md is his
-- fight and pick.py its rule, which `Choose` is number for number: every blow open to him, from where he faces and from each side
-- one turn away, is worth the waits (cubed) of whom it would reach over the seconds it takes. His beats and reaches are
-- GiantCore.Crystal's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local Blows = require(script.Parent.Parent.Blows)
local Escape = require(script.Parent.Parent.Escape)
local Geysers = require(script.Parent.Parent.Geysers)
local Lava = require(script.Parent.Parent.Lava)
local Pick = require(script.Parent.Parent.Pick)
local Types = require(script.Parent.Parent.Types)
local Watch = require(script.Parent.Parent.Watch)

local SLAM, SWEEP, SPEAR = GiantCore.Crystal.Slam, GiantCore.Crystal.Sweep, GiantCore.Crystal.Spear
local DIVE, DRINK, STAGGER = GiantCore.Crystal.Dive, GiantCore.Crystal.Drink, GiantCore.Crystal.Stagger

local Crystal = {}

-- pick.py's TUNE, by the squad's size (1 to 4) where there are four.
local Tune = table.freeze({
	REST = table.freeze({ 1.2, 1, 0.8, 0.6 }),
	-- On platforms, where nobody runs far, his lava cools in this share of its own.
	PLATFORM_REST = table.freeze({ 1.2, 1, 0.9, 0.8 }),
	PLATFORM_LAVA = 0.45,
	-- And how much of a crystal's is as wide.
	PLATFORM_WIDE = 0.7,
	-- Lava wells beside a thrown crystal.
	WELLS = table.freeze({ 0, 1, 2, 2 }),
	-- On platforms, his lava up under so many others beside a Slam or a Sweep (Geysers).
	GEYSERS = table.freeze({ 0, 1, 2, 3 }),
	-- And once his hand has struck, while it still rests: under so many of them, so many times.
	AFTERS = table.freeze({ 1, 2, 3, 3 }),
	AFTER_TIMES = 2,
	-- Seconds from a move's start to its blow, as it is weighed; and all of it.
	LANDS = table.freeze({ Slam = 1.85, Sweep = 1.5, Spear = 2.2 }),
	LONG = table.freeze({ Slam = 4.4, Sweep = 3.9, Spear = 4, Dive = 5.7 }),
	-- In a squad of four the heavy blows count for more, to be a third of what he does.
	HEAVY_SLAM = 6,
	HEAVY_SWEEP = 3,
	-- How long after a move its next blow may land: whom it leaves is counted till then.
	SPARE = 5.5,
	LEFT_SHARE = 0.001,
	-- The Dive: its worth's share, at least every DIVE_EVERY-th blow with anybody in its ring, and at once when the one who has
	-- waited longest is in it and has gone SURE.
	DIVE_SHARE = 0.35,
	DIVE_EVERY = 4,
	SURE = 10,
	SURE_SCALE = 1000,
	-- The sides he may come up facing, this many degrees apart.
	FACES = 10,
	-- A crystal is thrown at somebody nearer than this only once they have waited NEAR_WAIT.
	SPEAR_NEAR = 32,
	SPEAR_LEAST = 27.5,
	NEAR_WAIT = table.freeze({ 12, 12, 6, 12 }),
	-- Seen by him: this high over their feet, a stud short of it.
	SEEN_AT = 3,
	-- His health under which his rests are shorter, a Slam comes sooner after a Sweep, and Slams come in pairs.
	QUICK_AFTER = 1,
	SHORT_AFTER = 2,
	SHORT_REST = 2 / 3,
	PAIRS_AFTER = 3,
	-- What stands higher than this over his hands does not reach what he swings; and how far out it matters.
	ROCK_HIGH = 8,
	ROCK_OUT = 34,
	-- After a Drink nobody broke, each more his next move finds is worth this many times as much.
	WIDE_SCALE = 1e6,
	-- What he drinks is health of his again, this share of it all a second, and nobody shoots it off him while he drinks.
	DRINK_HEALS = 0.008,
	-- The last of his hands holds the edge so long at least: his lava has come up at them by then.
	DRINK_HOLDS = 4.5,
	-- After a Drink nobody broke he dives, this long after his hands let go.
	GIVES_UP = 0.4,
	-- On platforms (Escape): his marks show this long into a move; with no blow that leaves them all a way he looks again after WAIT.
	SHOWN = 0.4,
	WAIT = 0.3,
	-- How far out his pool may rise there, the most first: past it so much of the floor stays, for everybody.
	DRINKS = table.freeze({ 40, 37, 34, 31, 28, 25 }),
	DRINK_LEAVES = 0.45,
	-- Clear floor between two circles.
	APART = 5,
	-- A crystal that would shut somebody in is thrown into the lava beside them: looked for so far off, by so much.
	ASIDE = table.freeze({ 12, 16, 20, 24, 28 }),
})

-- Facings no clip may be begun from, in degrees past the way something stands in his swing's way (FIGHT.md, "The stair post").
local SHUT = table.freeze({
	Slam = table.freeze({ -9, 37 }),
	SlamL = table.freeze({ -25, 13 }),
	SlamR = table.freeze({ 7, 51 }),
	Spear = table.freeze({ -29, -7 }),
	SpearL = table.freeze({ -57, -37 }),
	SpearR = table.freeze({ -43, 3 }),
	Sweep = table.freeze({ -83, 51 }),
})

local TURNS = table.freeze({ 0, 45, -45, 90, -90 })
local SLAMS = table.freeze({ "Slam", "SlamL", "SlamR" })
local SPEARS = table.freeze({ "Spear", "SpearL", "SpearR" })

type TWatched = Types.TWatched

type TOption = {
	-- "Slam", "Sweep" or "Spear".
	Name: string,
	Clip: string,
	Hit: { [any]: boolean },
	-- A Spear's: whom the crystal goes at.
	At: TWatched?,
	Circles: { Blows.TCircle }?,
	-- A Slam's line, in degrees on the map.
	Line: number,
}

type TDrink = {
	StartedAt: number,
	-- Each hand still on the edge, by its body.
	Hands: { [any]: number },
	-- When he last swallowed.
	DrankAt: number,
	-- What each player took off them, his once he has fallen.
	Owed: { { By: any, Taken: number } },
}

type TState = {
	-- What he has done, latest last.
	Line: { string },
	SinceDive: number,
	Sweep: { StartedAt: number, Facing: number, Inner: number, Outer: number, Turn: number, Struck: { [any]: boolean } }?,
	Drink: TDrink?,
	UnderUntil: number?,
	-- The side he will come up facing.
	UnderFacing: number,
	-- When the rest a Slam may cut short is over, and the last such rest looked at.
	EarlyUntil: number?,
	-- A Drink ended with nobody breaking it: the next move that is no dive finds the most of them it can.
	IsWide: boolean,
	EarlyTried: number,
}

local tools: Types.TTools = nil :: any
local core: Types.TCore = nil :: any

function Crystal.Bind(lent: Types.TTools, giants: Types.TCore)
	tools, core = lent, giants
end

-- Each of his lines is answered by a Drink.
Crystal.Lines = table.freeze({ 0.75, 0.5, 0.25 })
Crystal.Between = 3
Crystal.Patches = 3
-- The first of the giants: three of his blows down somebody, two of most others'.
Crystal.Blow = 0.38
Crystal.Heads = table.freeze({ 1, 1.15, 1.2, 1.25 })

function Crystal.New(): TState
	return {
		Line = {},
		SinceDive = 0,
		Sweep = nil,
		Drink = nil,
		UnderUntil = nil,
		UnderFacing = 0,
		EarlyUntil = nil,
		IsWide = false,
		EarlyTried = 0,
	}
end

-- ============================== Weighing ==============================

local function restOf(giant: Types.TGiant): number
	local rest = (if Escape.IsOn() then Tune.PLATFORM_REST else Tune.REST)[Pick.Squad(giant)]
	return if giant.Lines >= Tune.SHORT_AFTER then rest * Tune.SHORT_REST else rest
end

-- Whether `clip` may not be begun facing `facing`: it would pass through something that stands.
local function isShut(giant: Types.TGiant, clip: string, facing: number): boolean
	local shut = SHUT[clip]
	if not shut then return false end
	for _, rock in giant.Rocks do
		if rock.Over > Tune.ROCK_HIGH or rock.Out > Tune.ROCK_OUT then continue end
		local off = Watch.Off(facing, rock.Turn)
		if off >= shut[1] and off <= shut[2] then return true end
	end

	return false
end

local function lineOf(facing: number, clip: string): number
	return facing + SLAM.Turn[clip]
end

local function freshOf(giant: Types.TGiant, state: TState, name: string): number
	local scale = Pick.Fresh(state.Line, name)
	if Pick.Squad(giant) < 4 then return scale end
	if name == "Slam" then return scale * Tune.HEAVY_SLAM end
	return if name == "Sweep" then scale * Tune.HEAVY_SWEEP else scale
end

local function isOnFloor(at: vector): boolean
	return math.abs(tools.FloorAt(at.x, at.z, at.y) - at.y) < 0.5
end

-- Whether his hand, thrown from by `clip`, has `watched` in sight.
local function canSee(giant: Types.TGiant, facing: number, clip: string, watched: TWatched): boolean
	local from = GiantCore.Spot(giant.Root, math.rad(facing), SPEAR.Leaves[clip])
	local way = watched.Feet + vector.create(0, Tune.SEEN_AT, 0) - from
	local _, seen = sightCast(from :: any, way :: any)
	return seen >= vector.magnitude(way) - 1
end

-- The Spear's clip at `at` from a facing: the open one whose bearing is nearest; nil with none in reach.
local function spearClip(giant: Types.TGiant, facing: number, at: vector): string?
	local turn = Watch.Round(giant.Root, at)
	local best, bestOff = nil, SPEAR.Arc
	for _, clip in SPEARS do
		local off = math.abs(Watch.Off(turn, facing + SPEAR.Turn[clip]))
		if off < bestOff and not isShut(giant, clip, facing) then
			best, bestOff = clip, off
		end
	end

	return best
end

-- Whom a circle may be laid under beside his crystal: anybody out of the pool.
local function spearOrder(giant: Types.TGiant, at: TWatched): { TWatched }
	local order = {}
	for _, watched in giant.Watch.List do
		local _, out = Watch.Round(giant.Root, watched.Feet)
		if watched == at or out > GiantCore.POOL_RADIUS + 1 then table.insert(order, watched) end
	end

	return Blows.Longest(order)
end

local function spearAsk(
	giant: Types.TGiant,
	at: TWatched,
	ahead: { [any]: vector },
	now: number,
	seconds: number,
	later: number
): Blows.TAsk
	return {
		Root = giant.Root,
		Order = spearOrder(giant, at),
		Many = 1 + Tune.WELLS[Pick.Squad(giant)],
		Now = now,
		Seconds = seconds,
		Crystal = at,
		Nearest = SPEAR.Nearest,
		Ahead = ahead,
		Later = later,
		IsOpen = isOnFloor,
	}
end

-- Every blow open to him facing `facing`, begun `lead` seconds from now. `ahead`: where each will be as each lands, by its name.
local function options(
	giant: Types.TGiant,
	facing: number,
	now: number,
	lead: number,
	ahead: { [string]: { [any]: vector } },
	sight: { [any]: { [string]: boolean } }
): { TOption }
	local out: { TOption } = {}
	local root, list = giant.Root, giant.Watch.List
	for _, clip in SLAMS do
		if isShut(giant, clip, facing) then continue end
		local line = lineOf(facing, clip)
		local hit = {}
		for _, watched in list do
			local at = ahead.Slam[watched.Entity]
			if Watch.IsLevel(root, at) and Blows.IsOnLine(root, at, line, 4, SLAM.Far) then
				hit[watched.Entity] = true
			end
		end
		table.insert(out, { Name = "Slam", Clip = clip, Hit = hit, Line = line })
	end

	local isIn = isShut(giant, "Sweep", facing)
	local band = if isIn then SWEEP.In else SWEEP.Out
	local swept = {}
	for _, watched in list do
		local at = ahead.Sweep[watched.Entity]
		if not Watch.IsLevel(root, at) then continue end
		if Blows.IsInBand(root, at, facing, band.Inner, band.Outer, SWEEP.FromTurn, SWEEP.ToTurn) then
			swept[watched.Entity] = true
		end
	end
	table.insert(out, { Name = "Sweep", Clip = if isIn then "SweepIn" else "Sweep", Hit = swept, Line = 0 })

	local squad = Pick.Squad(giant)
	for _, watched in list do
		local _, far = Watch.Round(root, watched.Feet)
		local least = if Watch.Wait(watched, now) + lead < Tune.NEAR_WAIT[squad]
			then Tune.SPEAR_NEAR
			else Tune.SPEAR_LEAST
		if far <= least then continue end
		local clip = spearClip(giant, facing, ahead.Spear[watched.Entity])
		if not clip then continue end
		-- A look a player and a clip a choice: it hardly moves with where he would turn to.
		local seen = sight[watched.Entity] or {}
		sight[watched.Entity] = seen
		if seen[clip] == nil then seen[clip] = canSee(giant, facing, clip, watched) end
		if not seen[clip] then continue end
		local circles, laid =
			Blows.Circles(tools, spearAsk(giant, watched, ahead.Spear, now, lead + Tune.LANDS.Spear, lead))
		if laid[watched.Entity] then
			table.insert(out, { Name = "Spear", Clip = clip, Hit = laid, At = watched, Circles = circles, Line = 0 })
		end
	end

	return out
end

-- ============================== On platforms ==============================

-- When the hand of a Sweep passes `degrees` off where he faces, in seconds from its mark.
local function sweepAt(degrees: number): number
	if degrees > SWEEP.MidTurn then
		local share = (SWEEP.FromTurn - degrees) / (SWEEP.FromTurn - SWEEP.MidTurn)
		return SWEEP.From + (SWEEP.Mid - SWEEP.From) * share
	end
	return SWEEP.Mid + (SWEEP.To - SWEEP.Mid) * (SWEEP.MidTurn - degrees) / (SWEEP.MidTurn - SWEEP.ToTurn)
end

-- How wide the lava is that `crystal` leaves.
local function lavaWide(crystal: Blows.TCircle): number
	local wide = if crystal.Radius >= SPEAR.WideRadius then SPEAR.WideLavaRadius else SPEAR.LavaRadius
	return wide * if Escape.IsOn() then Tune.PLATFORM_WIDE else 1
end

local function areFair(
	giant: Types.TGiant,
	now: number,
	circles: { Blows.TCircle },
	seconds: number,
	ahead: { [any]: vector }?
): boolean
	local function isStruck(at: vector): boolean
		return Blows.IsInCircles(at, circles)
	end
	if not Escape.IsFair(giant, now, isStruck, seconds, ahead) then return false end
	-- And off what its lava takes a moment later.
	local crystal = circles[1]
	local wide = lavaWide(crystal)
	return Escape.IsFair(giant, now, function(at)
		return isStruck(at) or Blows.IsInCircles(at, { { At = crystal.At, Radius = wide } })
	end, seconds + SPEAR.LavaAfter, ahead)
end

-- Whether everybody gets out of `option`, begun facing `facing` `lead` seconds from now.
local function isFair(
	giant: Types.TGiant,
	option: TOption,
	facing: number,
	now: number,
	ahead: { [any]: vector }
): boolean
	local root = giant.Root
	if option.Name == "Slam" then
		return Escape.IsFair(giant, now, function(at)
			return Blows.IsOnLine(root, at, option.Line, SLAM.Width / 2, SLAM.Far)
		end, function(at)
			local _, out = Watch.Round(root, at)
			return SLAM.Hit - SLAM.Shown + math.max(out - SLAM.AtOnce, 0) / SLAM.Speed
		end, ahead)
	elseif option.Name == "Sweep" then
		local band = if option.Clip == "SweepIn" then SWEEP.In else SWEEP.Out
		return Escape.IsFair(giant, now, function(at)
			return Blows.IsInBand(root, at, facing, band.Inner, band.Outer, SWEEP.FromTurn, SWEEP.ToTurn)
		end, function(at)
			return sweepAt(Watch.Off(Watch.Round(root, at), facing))
		end, ahead)
	end
	return areFair(giant, now, option.Circles :: { Blows.TCircle }, Tune.LANDS.Spear - SPEAR.Shown, ahead)
end

-- Those of `list` that leave everybody a way out; all of them on the map's own floor.
local function fairOf(giant: Types.TGiant, list: { TOption }, facing: number, now: number, lead: number): { TOption }
	if not Escape.IsOn() then return list end
	local ahead = Pick.Ahead(tools, giant, now, lead + Tune.SHOWN)
	local fair = {}
	for _, option in list do
		if isFair(giant, option, facing, now, ahead) then table.insert(fair, option) end
	end

	return fair
end

-- Whether everybody gets out of his ring in `seconds`.
local function isRingFair(giant: Types.TGiant, now: number, seconds: number, ahead: { [any]: vector }?): boolean
	return Escape.IsFair(giant, now, function(at)
		local _, out = Watch.Round(giant.Root, at)
		return out < DIVE.Radius
	end, seconds, ahead)
end

local function isDiveFair(giant: Types.TGiant, now: number): boolean
	return isRingFair(giant, now, DIVE.Under + DIVE.Set, Pick.Ahead(tools, giant, now, DIVE.Gone))
end

-- The circles of a throw (`circles`, his crystal's first) or beside his ring that leave everybody a way out, each laid only if
-- those before it still do. `isCrystal`: the first comes whatever happens, into the lava when it may not lie where it was aimed.
local function fairCircles(
	giant: Types.TGiant,
	now: number,
	circles: { Blows.TCircle },
	seconds: number,
	isCrystal: boolean
): { Blows.TCircle }
	if #circles == 0 or not Escape.IsOn() then return circles end
	local laid: { Blows.TCircle } = {}
	for index, circle in circles do
		-- (His crystal may have gone aside since the wells were laid out.)
		local first = laid[1]
		if first and vector.magnitude(first.At - circle.At) < first.Radius + circle.Radius + Tune.APART then
			continue
		end
		table.insert(laid, circle)
		local isOut = if isCrystal
			then areFair(giant, now, laid, seconds)
			else Escape.IsFair(giant, now, function(at)
				local _, out = Watch.Round(giant.Root, at)
				return out < DIVE.Radius or Blows.IsInCircles(at, laid)
			end, seconds)
		if isOut then continue end
		table.remove(laid)
		if index > 1 or not isCrystal then continue end
		local aside = circle.At
		for _, away in Tune.ASIDE do
			for turn = 0, 315, 45 do
				local yaw = math.rad(turn)
				local at = circle.At + vector.create(math.sin(yaw), 0, math.cos(yaw)) * away
				local _, out = Watch.Round(giant.Root, at)
				if out < SPEAR.Nearest or Escape.IsDry(at, 0.01) then continue end
				if not areFair(giant, now, { { At = at, Radius = circle.Radius } }, seconds) then continue end
				aside = at
				break
			end
			if aside ~= circle.At then break end
		end
		-- (Nowhere: the small one, where it was aimed.)
		table.insert(laid, { At = aside, Radius = if aside == circle.At then SPEAR.Radius else circle.Radius })
	end

	return laid
end

local function aheadsOf(giant: Types.TGiant, now: number, lead: number): { [string]: { [any]: vector } }
	local out: { [string]: { [any]: vector } } = {}
	for name, lands in Tune.LANDS :: { [string]: number } do
		out[name] = Pick.Ahead(tools, giant, now, lead + lands)
	end

	return out
end

-- ============================== Moves ==============================

local function done(giant: Types.TGiant, name: string)
	local state: TState = giant.State
	Pick.Done(giant, name)
	state.SinceDive = if name == "Dive" then 0 else state.SinceDive + 1
end

local function rest(giant: Types.TGiant, now: number, length: number)
	giant.BusyUntil = now + length + restOf(giant)
end

local function after(body: Types.TBody, giant: Types.TGiant, now: number, times: number?)
	Geysers.After(tools, body, giant, now, Tune.AFTERS[Pick.Squad(giant)], times or Tune.AFTER_TIMES)
end

-- His lava comes up at them through `seconds` in which he lays no blow of his own.
local function boil(body: Types.TBody, giant: Types.TGiant, now: number, seconds: number)
	Geysers.Through(tools, body, giant, now, Tune.AFTERS[Pick.Squad(giant)], seconds)
end

-- Round by `degrees`, his lava up at them the while, then `run`, told when he is round.
local function turnTo(body: Types.TBody, giant: Types.TGiant, now: number, degrees: number, run: (at: number) -> ())
	local seconds = GiantCore.TurnLength(degrees) * GiantCore.TURN_TEMPO
	boil(body, giant, now, seconds)
	core.Turn(body, giant, now, degrees, function()
		run(now + seconds)
	end)
end

local function slam(body: Types.TBody, giant: Types.TGiant, now: number, clip: string)
	local state: TState = giant.State
	local line = lineOf(giant.Facing, clip)
	local yaw = math.rad(line)
	local way = vector.create(math.sin(yaw), 0, math.cos(yaw))
	local from = Watch.Edge(giant.Root, line)
	core.Play(body, giant, clip, giant.Root + way * SLAM.Far)
	done(giant, "Slam")
	rest(giant, now, SLAM.Length)
	local length = SLAM.Far - GiantCore.POOL_RADIUS
	local head = SLAM.AtOnce - GiantCore.POOL_RADIUS
	tools.Schedule(body, now + SLAM.Shown, function()
		local laidAt = {}
		local ahead = Pick.Ahead(tools, giant, now + SLAM.Shown, SLAM.Hit - SLAM.Shown)
		for _, watched in giant.Watch.List do
			if Blows.IsOnLine(giant.Root, ahead[watched.Entity], line, SLAM.Width / 2, SLAM.Far) then
				laidAt[watched.Entity] = true
			end
		end
		Blows.Line(body, from, line, length, SLAM.Width, SLAM.Hit - SLAM.Shown, {
			Speed = SLAM.Speed,
			Head = head,
		})
		local shownAt, many = now + SLAM.Shown, Tune.GEYSERS[Pick.Squad(giant)]
		Geysers.Lay(tools, body, giant, shownAt, many, SLAM.Hit - SLAM.Shown, laidAt, function(at)
			return Blows.IsOnLine(giant.Root, at, line, SLAM.Width / 2, SLAM.Far)
		end)
		tools.Schedule(body, now + SLAM.Hit, function()
			Watch.Lands(giant.Watch, now + SLAM.Hit, function(watched)
				return Blows.IsOnLine(giant.Root, watched.Feet, line, SLAM.Width / 2, SLAM.Far)
			end, laidAt)
		end)
	end)
	-- The crack is open all along once it has run out; it ends where the floor does.
	local opensAt = now + SLAM.Hit + (length - head) / SLAM.Speed
	tools.Schedule(body, opensAt, function()
		local start = giant.Root + way * (GiantCore.POOL_RADIUS + 1)
		start = vector.create(start.x, tools.FloorAt(start.x, start.z, giant.Root.y), start.z)
		local open = tools.TraceLine(start, way, length - 1)
		if open >= head / 2 then
			local lasts = SLAM.LavaSeconds * if Escape.IsOn() then Tune.PLATFORM_LAVA else 1
			Lava.Lie(tools, body, giant.Lava, start, start + way * open, SLAM.LavaWidth, lasts)
		end
		after(body, giant, opensAt)
	end)
end

local function sweep(body: Types.TBody, giant: Types.TGiant, now: number, clip: string)
	local state: TState = giant.State
	local band = if clip == "SweepIn" then SWEEP.In else SWEEP.Out
	core.Play(body, giant, clip)
	done(giant, "Sweep")
	rest(giant, now, SWEEP.Length)
	state.Sweep = {
		StartedAt = now,
		Facing = giant.Facing,
		Inner = band.Inner,
		Outer = band.Outer,
		Turn = SWEEP.FromTurn,
		Struck = {},
	}
	local facing = giant.Facing
	local ahead = Pick.Ahead(tools, giant, now, SWEEP.Mid)
	local laidAt = {}
	for _, watched in giant.Watch.List do
		local at = ahead[watched.Entity]
		if Blows.IsInBand(giant.Root, at, facing, band.Inner, band.Outer, SWEEP.FromTurn, SWEEP.ToTurn) then
			laidAt[watched.Entity] = true
		end
	end
	Geysers.Lay(tools, body, giant, now, Tune.GEYSERS[Pick.Squad(giant)], SWEEP.Mid, laidAt, function(at)
		return Blows.IsInBand(giant.Root, at, facing, band.Inner, band.Outer, SWEEP.FromTurn, SWEEP.ToTurn)
	end)
	tools.Schedule(body, now + SWEEP.To, function()
		local struck = if state.Sweep then state.Sweep.Struck else {}
		Watch.Lands(giant.Watch, now + SWEEP.To, function(watched)
			return struck[watched.Entity] == true
		end, laidAt)
		after(body, giant, now + SWEEP.To)
	end)
end

-- The hand goes over the band: whoever stands where it has just been is struck, once.
local function stepSweep(body: Types.TBody, giant: Types.TGiant, state: TState, now: number)
	local running = state.Sweep
	if not running then return end
	local seconds = now - running.StartedAt
	if seconds < SWEEP.From then return end
	local turn = if seconds >= SWEEP.To then SWEEP.ToTurn else GiantCore.SweepTurn(seconds)
	for _, watched in giant.Watch.List do
		if running.Struck[watched.Entity] or not Watch.IsLevel(giant.Root, watched.Feet) then continue end
		local inner, outer = running.Inner, running.Outer
		if not Blows.IsInBand(giant.Root, watched.Feet, running.Facing, inner, outer, running.Turn, turn) then
			continue
		end
		running.Struck[watched.Entity] = true
		local health = World:get(watched.Entity, Components.MaxHealth) or 100
		CharacterService.Damage(watched.Entity, health * Blows.ShareOf(body), body.Entity)
	end
	running.Turn = turn
	if seconds >= SWEEP.To + 0.1 then state.Sweep = nil end
end

local function spear(body: Types.TBody, giant: Types.TGiant, now: number, clip: string, at: TWatched)
	local state: TState = giant.State
	local first = Watch.Ahead(tools, at, now, Tune.LANDS.Spear)
	core.Play(body, giant, clip, first)
	done(giant, "Spear")
	rest(giant, now, SPEAR.Length)
	local leaves = GiantCore.Spot(giant.Root, math.rad(giant.Facing), SPEAR.Leaves[clip])
	tools.Schedule(body, now + SPEAR.Shown, function()
		local shownAt = now + SPEAR.Shown
		-- Whoever it was for has fallen or left: whoever is nearest where it was aimed.
		local target = at
		if giant.Watch.By[at.Entity] ~= at then
			local best = math.huge
			for _, watched in giant.Watch.List do
				local far = vector.magnitude(watched.Feet - first)
				if far < best then
					target, best = watched, far
				end
			end
			if best == math.huge then return end
		end
		local lands = Tune.LANDS.Spear - SPEAR.Shown
		local ahead = Pick.Ahead(tools, giant, shownAt, lands)
		local circles, laidAt = Blows.Circles(tools, spearAsk(giant, target, ahead, shownAt, lands, 0))
		if #circles == 0 then return end
		-- His crystal's is the one it is thrown at.
		local own, nearest = 1, math.huge
		for index, circle in circles do
			local far = vector.magnitude((circle.At - ahead[target.Entity]) * vector.create(1, 0, 1))
			if far < nearest then
				own, nearest = index, far
			end
		end
		circles[1], circles[own] = circles[own], circles[1]
		circles, own = fairCircles(giant, shownAt, circles, lands, true), 1
		local crystal = circles[own]
		local flight = vector.magnitude(crystal.At - leaves) / SPEAR.Speed
		local seconds = SPEAR.Throw - SPEAR.Shown + flight
		tools.FireMove(body, EBossMoves.GiantThrow, 0, leaves, crystal.At, seconds, crystal.Radius)
		-- Whoever is shut in where it was aimed all the same, with nowhere else for it to go: it leaves them alone.
		local how: Blows.TBlow? = if Escape.IsOn()
			then {
				Shared = Escape.Stuck(giant, shownAt, function(point)
					return Blows.IsInCircles(point, circles)
				end, seconds),
			}
			else nil
		for index, circle in circles do
			Blows.Circle(body, circle.At, circle.Radius, seconds, how)
			if index ~= own then
				tools.FireMove(body, EBossMoves.GiantWell, 0, giant.Root, circle.At, seconds, circle.Radius)
			end
		end
		tools.Schedule(body, shownAt + seconds, function()
			Watch.Lands(giant.Watch, shownAt + seconds, function(watched)
				return Blows.IsInCircles(watched.Feet, circles)
			end, laidAt)
		end)
		tools.Schedule(body, shownAt + seconds + SPEAR.LavaAfter, function()
			local isWide = crystal.Radius >= SPEAR.WideRadius
			Lava.Lie(
				tools,
				body,
				giant.Lava,
				crystal.At,
				nil,
				lavaWide(crystal),
				(if isWide then SPEAR.WideLavaSeconds else SPEAR.LavaSeconds)
					* (if Escape.IsOn() then Tune.PLATFORM_LAVA else 1)
			)
			-- (It lands late: with his rests short a second would still be coming as his next is told.)
			after(body, giant, shownAt + seconds + SPEAR.LavaAfter, if giant.Lines >= Tune.SHORT_AFTER then 1 else nil)
		end)
	end)
end

-- The side from which his next blow is worth most, begun `lead` seconds from now, with `reached` just struck.
local function bestFacing(giant: Types.TGiant, now: number, lead: number, reached: { [any]: boolean }): number
	local aheads = aheadsOf(giant, now, lead)
	local kept: { [any]: { number } } = {}
	-- As if the ring had landed already on whom it will reach.
	for _, watched in giant.Watch.List do
		if not reached[watched.Entity] then continue end
		kept[watched.Entity] = { watched.LandedAt, watched.LaidAt }
		watched.LandedAt, watched.LaidAt = now, now
	end
	local best, bestWorth = giant.Facing, 0
	local sight = {}
	for facing = -180, 180 - Tune.FACES, Tune.FACES do
		for _, option in options(giant, facing, now, lead, aheads, sight) do
			local worth = Pick.Worth(giant, option.Hit, now + lead + Tune.LANDS[option.Name], Tune.LONG[option.Name])
			if worth > bestWorth then
				best, bestWorth = facing, worth
			end
		end
	end
	for _, watched in giant.Watch.List do
		local was = kept[watched.Entity]
		if was then
			watched.LandedAt, watched.LaidAt = was[1], was[2]
		end
	end

	return best
end

local function isInRing(giant: Types.TGiant, at: vector): boolean
	local _, out = Watch.Round(giant.Root, at)
	return out < DIVE.Radius
end

-- Those outside his ring, longest waiting first: whom the wells of an Up are for.
local function outsideOf(giant: Types.TGiant): { TWatched }
	local outside = {}
	for _, watched in giant.Watch.List do
		if not isInRing(giant, watched.Feet) then table.insert(outside, watched) end
	end

	return Blows.Longest(outside)
end

local function diveWells(
	giant: Types.TGiant,
	now: number,
	seconds: number,
	later: number
): ({ Blows.TCircle }, { [any]: boolean })
	return Blows.Circles(tools, {
		Root = giant.Root,
		Order = outsideOf(giant),
		Many = math.max(1, Tune.WELLS[Pick.Squad(giant)]),
		Now = now,
		Seconds = seconds,
		Ring = DIVE.Radius,
		Ahead = Pick.Ahead(tools, giant, now, seconds),
		Later = later,
		IsOpen = isOnFloor,
	})
end

local function dive(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	core.Play(body, giant, "Under")
	done(giant, "Dive")
	local goneAt = now + DIVE.Gone
	giant.BusyUntil = math.huge
	boil(body, giant, now, DIVE.Gone)
	tools.Schedule(body, goneAt, function()
		-- Somebody has run in under it since: he goes round a little longer.
		local under = DIVE.Under
		while under < DIVE.UnderMost and not isRingFair(giant, goneAt, under + DIVE.Set) do
			under += 0.2
		end
		local upAt = goneAt + under
		core.Sink(body, giant, true)
		core.SetPhase(body, GiantCore.Phase.Under)
		local ringed = {}
		for _, watched in giant.Watch.List do
			if isInRing(giant, watched.Feet) then ringed[watched.Entity] = true end
		end
		local facing = bestFacing(giant, goneAt, under + DIVE.UpLength + restOf(giant), ringed)
		state.UnderUntil, state.UnderFacing = upAt, facing
		local yaw = math.rad(facing)
		local ahead = giant.Root + vector.create(math.sin(yaw), 0, math.cos(yaw))
		local side = if math.random() < 0.5 then 1 else -1
		tools.FireMove(body, EBossMoves.GiantUnder, 0, giant.Root, ahead, under, side)
		-- Whoever is shut in all the same (his own lava round them) it leaves alone.
		local stuck = Escape.Stuck(giant, goneAt, function(at)
			return isInRing(giant, at)
		end, under + DIVE.Set)
		Blows.Circle(body, giant.Root, DIVE.Radius, under + DIVE.Set, { Shared = stuck })

		tools.Schedule(body, upAt - DIVE.WellsEarly, function()
			local shownAt = upAt - DIVE.WellsEarly
			local seconds = DIVE.WellsEarly + DIVE.Set
			local wells, laidAt = diveWells(giant, shownAt, seconds, 0)
			wells = fairCircles(giant, shownAt, wells, seconds, false)
			for _, well in wells do
				Blows.Circle(body, well.At, well.Radius, seconds)
				tools.FireMove(body, EBossMoves.GiantWell, 0, giant.Root, well.At, seconds, well.Radius)
			end
			for _, watched in giant.Watch.List do
				if isInRing(giant, watched.Feet) then laidAt[watched.Entity] = true end
			end
			tools.Schedule(body, upAt + DIVE.Set, function()
				Watch.Lands(giant.Watch, upAt + DIVE.Set, function(watched)
					return isInRing(giant, watched.Feet) or Blows.IsInCircles(watched.Feet, wells)
				end, laidAt)
				boil(body, giant, upAt + DIVE.Set, DIVE.UpLength - DIVE.Set)
			end)
		end)
		tools.Schedule(body, upAt, function()
			state.UnderUntil = nil
			core.Face(body, giant, facing)
			core.SetPhase(body, GiantCore.Phase.Up)
			core.Play(body, giant, "Up")
			rest(giant, upAt, DIVE.UpLength)
		end)
		tools.Schedule(body, upAt + DIVE.Out, function()
			core.Sink(body, giant, false)
		end)
		tools.Schedule(body, upAt + DIVE.BareFrom, function()
			core.Bare(body, giant, upAt + DIVE.BareFrom, DIVE.Set - DIVE.BareFrom)
		end)
	end)
end

local function begin(body: Types.TBody, giant: Types.TGiant, now: number, option: TOption)
	giant.State.EarlyUntil = nil
	if option.Name == "Slam" then
		slam(body, giant, now, option.Clip)
	elseif option.Name == "Sweep" then
		sweep(body, giant, now, option.Clip)
	else
		spear(body, giant, now, option.Clip, option.At :: TWatched)
	end
end

-- ============================== The Drink ==============================

local function letGo(body: Types.TBody, giant: Types.TGiant, state: TState): TDrink?
	local drink = state.Drink
	state.Drink = nil
	giant.Lines += 1
	setAimPieces(body.Entity, nil)
	if not drink then return nil end
	for hand in drink.Hands do
		core.TakePart(hand)
	end
	return drink
end

-- What was shot off his hands comes off him too, now that his line lets it.
local function payHands(body: Types.TBody, drink: TDrink)
	EnemyWorld:remove(body.Entity, Components.HealthStop)
	for _, owed in drink.Owed do
		EnemiesService.Wound(owed.By, body.Entity, owed.Taken)
	end
end

local function fall(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	local drink = letGo(body, giant, state)
	core.BreakOff(body, giant)
	core.SetPhase(body, GiantCore.Phase.Open)
	core.Play(body, giant, "Stagger")
	Lava.Fall(tools, body, giant.Lava, giant.Root, DRINK.Falls)
	-- His next comes as he is up, and his lava has not stopped for him.
	giant.BusyUntil = now + STAGGER.Length
	state.EarlyTried = giant.BusyUntil
	boil(body, giant, now, STAGGER.Length)
	tools.Schedule(body, now + STAGGER.Open, function()
		core.Bare(body, giant, now + STAGGER.Open, STAGGER.Shut - STAGGER.Open)
	end)
	tools.Schedule(body, now + STAGGER.Length, function()
		core.SetPhase(body, GiantCore.Phase.Up)
	end)
	if drink then payHands(body, drink) end
end

function Crystal.Answer(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	giant.BusyUntil = math.huge
	state.EarlyUntil = nil
	core.Play(body, giant, "DrinkIn")
	core.SetPhase(body, GiantCore.Phase.Drink)
	local drink: TDrink = { StartedAt = now, Hands = {}, DrankAt = now + DRINK.InLength, Owed = {} }
	state.Drink = drink
	boil(body, giant, now, DRINK.InLength + DRINK.Seconds)
	tools.Schedule(body, now + DRINK.Grip, function()
		local health = (EnemyWorld:get(body.Entity, Components.MaxHealth) or 0) * DRINK.HandHealth
		local yaw = math.rad(giant.Facing)
		for number, spot in { DRINK.HandLeft, DRINK.HandRight } do
			local hand = core.StandPart(body, EEnemiesIds.GiantGrip, GiantCore.Spot(giant.Root, yaw, spot), health)
			if hand then drink.Hands[hand] = number end
		end
	end)
	tools.Schedule(body, now + DRINK.InLength, function()
		core.Play(body, giant, "Drink")
		setAimPieces(body.Entity, DRINK.Pieces)
		local to = DRINK.To
		if Escape.IsOn() then
			for _, out in Tune.DRINKS do
				to = out
				if Escape.ShareBeyond(giant, now + DRINK.InLength, out + 1) >= Tune.DRINK_LEAVES then break end
			end
		end
		Lava.Rise(tools, body, giant.Lava, giant.Root, DRINK.From, to, DRINK.Seconds)
	end)
	-- Nobody broke him off: he lets go himself, and dives with his lava left lying.
	tools.Schedule(body, now + DRINK.InLength + DRINK.Seconds, function()
		local left = letGo(body, giant, state)
		core.SetPhase(body, GiantCore.Phase.Up)
		if left then payHands(body, left) end
		state.IsWide = true
		local ring = giant.Lava.Ring
		if ring then ring.Until = now + DRINK.InLength + DRINK.Seconds + DRINK.Stays end
		tools.FireMove(body, EBossMoves.BreakOff, 0, giant.Root, giant.Root, math.rad(giant.Facing))
		giant.BusyUntil = math.huge
		tools.Schedule(body, now + DRINK.InLength + DRINK.Seconds + Tune.GIVES_UP, function()
			dive(body, giant, now + DRINK.InLength + DRINK.Seconds + Tune.GIVES_UP)
		end)
	end)
end

-- He swallows, and the last hand of his that holds the edge is broken off it only once it may be.
local function stepDrink(body: Types.TBody, drink: TDrink, now: number)
	local seconds = now - drink.DrankAt
	if seconds > 0 then
		drink.DrankAt = now
		EnemiesService.Heal(
			body.Entity,
			(EnemyWorld:get(body.Entity, Components.MaxHealth) or 0) * Tune.DRINK_HEALS * seconds
		)
		EnemyWorld:set(body.Entity, Components.HealthStop, EnemyWorld:get(body.Entity, Components.CurrentHealth) or 0)
	end
	local last = next(drink.Hands)
	if not last or not EnemyWorld:contains(last) then return end
	local isHeld = now < drink.StartedAt + Tune.DRINK_HOLDS and next(drink.Hands, last) == nil
	if isHeld == EnemyWorld:has(last, Components.HealthStop) then return end
	if isHeld then
		EnemyWorld:set(last, Components.HealthStop, 1)
	else
		EnemyWorld:remove(last, Components.HealthStop)
	end
end

function Crystal.Hurt(
	body: Types.TBody,
	giant: Types.TGiant,
	struck: any,
	inflictor: any,
	taken: number,
	isKilled: boolean
)
	local state: TState? = giant.State
	local drink = if state then state.Drink else nil
	local number = if drink then drink.Hands[struck] else nil
	if not drink or not number then return end
	table.insert(drink.Owed, { By = inflictor, Taken = taken })
	if not isKilled then return end
	drink.Hands[struck] = nil
	tools.FireMove(body, EBossMoves.HandOff, number, giant.Root, giant.Root, 0)
end

-- ============================== Choosing ==============================

-- Nobody he can hit from here, whichever way he turns, and he has been under twice: the club beside whoever has waited longest.
local function fallBack(body: Types.TBody, giant: Types.TGiant, now: number)
	local longest = Blows.Longest(table.clone(giant.Watch.List))[1]
	local to = Watch.Round(giant.Root, longest.Feet)
	local best, bestClip, bestTurn = math.huge, nil, 0
	for _, turn in TURNS do
		local seconds = if turn == 0 then 0 else GiantCore.TurnLength(turn) * GiantCore.TURN_TEMPO
		for _, clip in SLAMS do
			if isShut(giant, clip, giant.Facing + turn) then continue end
			local line = lineOf(giant.Facing + turn, clip)
			local off = math.abs(Watch.Off(line, to)) + seconds
			local option: TOption = { Name = "Slam", Clip = clip, Hit = {}, Line = line }
			if Escape.IsOn() and Pick.IsThird(giant.State.Line, "Slam") then continue end
			if off < best and #fairOf(giant, { option }, giant.Facing + turn, now, seconds) > 0 then
				best, bestClip, bestTurn = off, clip, turn
			end
		end
	end
	if not bestClip then
		if isDiveFair(giant, now) then
			dive(body, giant, now)
		else
			giant.BusyUntil = now + Tune.WAIT
		end
		return
	end
	if bestTurn == 0 then
		slam(body, giant, now, bestClip)
		return
	end
	turnTo(body, giant, now, bestTurn, function(at)
		slam(body, giant, at, bestClip)
	end)
end

type TChoice = { Option: TOption, Hit: { [any]: boolean }, Worth: number, Turn: number, IsLate: boolean }

local function choiceHit(choice: TChoice): { [any]: boolean }
	return choice.Hit
end

function Crystal.Choose(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	local list = giant.Watch.List
	local squad = Pick.Squad(giant)
	local pause = restOf(giant)
	local early = state.EarlyUntil
	local isEarly = early ~= nil and now < early
	local line = state.Line
	-- After two blows that reach few comes one that reaches many.
	local isMany = squad > 2
		and #line >= 2
		and line[#line] ~= "Spear"
		and line[#line] ~= "Dive"
		and line[#line - 1] ~= "Spear"
		and line[#line - 1] ~= "Dive"

	local isWide = state.IsWide
	local choices: { TChoice } = {}
	local sight = {}
	for _, turn in TURNS do
		local seconds = if turn == 0 then 0 else GiantCore.TurnLength(turn) * GiantCore.TURN_TEMPO
		local aheads = aheadsOf(giant, now, seconds)
		local facing = giant.Facing + turn
		for _, option in fairOf(giant, options(giant, facing, now, seconds, aheads, sight), facing, now, seconds) do
			local name = option.Name
			if Pick.IsThird(state.Line, name) then continue end
			if isEarly and option.Name ~= "Slam" then continue end
			local long = seconds + Tune.LONG[name] + pause
			local worth = Pick.Worth(giant, option.Hit, now + seconds + Tune.LANDS[name], long)
				* freshOf(giant, state, name)
			if Pick.IsLeaving(giant, option.Hit, now, long + Tune.SPARE) then
				worth *= Tune.LEFT_SHARE
			end
			local isLate = isMany and name ~= "Spear"
			table.insert(choices, { Option = option, Hit = option.Hit, Worth = worth, Turn = turn, IsLate = isLate })
		end
	end
	-- After a Drink nobody broke, and the dive that ends it: whichever finds the most of them.
	if state.IsWide and #choices > 0 then
		state.IsWide = false
		for _, choice in choices do
			local found = 0
			for _ in choice.Hit do
				found += 1
			end
			choice.Worth *= Tune.WIDE_SCALE ^ found
			choice.IsLate = false
		end
	end
	local due: { TChoice } = if isWide then choices else Pick.Due(giant, choices, now, choiceHit)
	local isDue = due ~= choices
	local best: TOption? = nil
	local bestWorth, bestTurn = 0, 0
	for _, choice in due do
		if choice.Worth <= bestWorth or choice.IsLate and not isDue then continue end
		best, bestWorth, bestTurn = choice.Option, choice.Worth, choice.Turn
	end
	-- Too soon for anything but a Slam that reaches somebody: the rest of his rest.
	if isEarly and not best then
		giant.BusyUntil = early :: number
		state.EarlyUntil = nil
		return
	end

	local isDiving = false
	if not isEarly and not isWide and (line[#line] ~= "Dive" or not best and not Pick.IsThird(state.Line, "Dive")) then
		local _, who = diveWells(giant, now, 4.3, 3.1)
		local isAnyIn = false
		local longest: TWatched? = nil
		for _, watched in list do
			if not longest or Watch.Owed(watched, now) > Watch.Owed(longest, now) then longest = watched end
			if not isInRing(giant, watched.Feet) then continue end
			who[watched.Entity] = true
			isAnyIn = true
		end
		local worth = Pick.Worth(giant, who, now + 4.3, Tune.LONG.Dive + pause)
			* freshOf(giant, state, "Dive")
			* Tune.DIVE_SHARE
		if longest and isInRing(giant, longest.Feet) and Watch.Owed(longest, now) > Tune.SURE then
			worth *= Tune.SURE_SCALE
		end
		local isLeft = Pick.IsLeaving(giant, who, now, Tune.LONG.Dive + pause + Tune.SPARE)
		if isLeft then
			worth *= Tune.LEFT_SHARE
		end
		isDiving = not best or worth > bestWorth or isAnyIn and state.SinceDive >= Tune.DIVE_EVERY - 1 and not isLeft
		-- Whoever is due and nothing of the rest finds is his to dive at; one it does not find goes before it.
		if longest and Pick.IsDue(longest, now) then
			if who[longest.Entity] then
				isDiving = isDiving or not isDue
			else
				isDiving = isDiving and not isDue
			end
		end
		isDiving = isDiving and isDiveFair(giant, now)
	end
	if isDiving then
		dive(body, giant, now)
		return
	end
	if not best then
		fallBack(body, giant, now)
		return
	end
	if bestTurn == 0 then
		begin(body, giant, now, best)
		return
	end

	local chosen = best
	turnTo(body, giant, now, bestTurn, function(at)
		-- Looked at again as the turn ends: they may have turned back.
		local again, worthiest = nil, 0
		local found = options(giant, giant.Facing, at, 0, aheadsOf(giant, at, 0), {})
		for _, option in fairOf(giant, found, giant.Facing, at, 0) do
			local name = option.Name
			if Pick.IsThird(state.Line, name) or isMany and name ~= "Spear" then continue end
			local worth = Pick.Worth(giant, option.Hit, at + Tune.LANDS[name], Tune.LONG[name])
				* freshOf(giant, state, name)
			if worth > worthiest then
				again, worthiest = option, worth
			end
		end
		if not again and #fairOf(giant, { chosen }, giant.Facing, at, 0) == 0 then
			giant.BusyUntil = at + Tune.WAIT
			return
		end
		begin(body, giant, at, again or chosen)
	end)
end

-- The console's: `slam`, `sweep`, `spear` or one of their clips at whoever is nearest, `under` (a Dive) and `drink`.
function Crystal.Force(body: Types.TBody, giant: Types.TGiant, now: number, name: string): boolean
	if name == "under" or name == "up" then
		dive(body, giant, now)
		return true
	end
	if name == "drink" or name == "drinkin" then
		-- One more than his lines: his next is still his own.
		giant.Lines -= 1
		Crystal.Answer(body, giant, now)
		return true
	end
	if name == "stagger" then
		giant.Lines -= 1
		fall(body, giant, now)
		return true
	end
	local target: TWatched? = nil
	local nearest = math.huge
	for _, watched in giant.Watch.List do
		local _, out = Watch.Round(giant.Root, watched.Feet)
		if out < nearest then
			target, nearest = watched, out
		end
	end
	if not target then return false end
	for _, clip in { "Slam", "SlamL", "SlamR" } do
		if string.lower(clip) ~= name then continue end
		slam(body, giant, now, clip)
		return true
	end
	if name == "sweep" or name == "sweepin" then
		sweep(body, giant, now, if name == "sweep" then "Sweep" else "SweepIn")
		return true
	end
	for _, clip in SPEARS do
		if string.lower(clip) ~= name then continue end
		spear(body, giant, now, clip, target)
		return true
	end

	return false
end

-- ============================== His frame ==============================

function Crystal.Step(body: Types.TBody, giant: Types.TGiant, now: number)
	local state: TState = giant.State
	stepSweep(body, giant, state, now)
	local drink = state.Drink
	if drink then
		if now >= drink.StartedAt + DRINK.Grip + 0.05 and next(drink.Hands) == nil then
			fall(body, giant, now)
		else
			stepDrink(body, drink, now)
		end
	end
	local ring = giant.Lava.Ring
	if ring and now >= ring.Until then Lava.Fall(tools, body, giant.Lava, giant.Root, DRINK.Falls) end

	-- Sooner after some of his moves than his rest is over, for a Slam alone: after a Sweep once he has drunk, and after a Slam
	-- in his last quarter, one after the other.
	if giant.Turning or giant.BusyUntil == math.huge or giant.BusyUntil == state.EarlyTried then return end
	local line = state.Line
	local last = line[#line]
	local isPair = giant.Lines >= Tune.PAIRS_AFTER and last == "Slam" and line[#line - 1] ~= "Slam"
	if not isPair and not (giant.Lines >= Tune.QUICK_AFTER and last == "Sweep") then return end
	local half = restOf(giant) / 2
	if now < giant.BusyUntil - half or now >= giant.BusyUntil then return end
	state.EarlyUntil, state.EarlyTried = giant.BusyUntil, giant.BusyUntil
	giant.BusyUntil = now
end

function Crystal.Tell(body: Types.TBody, giant: Types.TGiant, now: number, player: Player)
	local state: TState = giant.State
	local upAt = state.UnderUntil
	if not upAt or upAt <= now then return end
	local yaw = math.rad(state.UnderFacing)
	local ahead = giant.Root + vector.create(math.sin(yaw), 0, math.cos(yaw))
	tools.TellMove(player, body, EBossMoves.GiantUnder, 0, giant.Root, ahead, upAt - now, 1)
end

function Crystal.Clear(_: Types.TBody, giant: Types.TGiant)
	local state: TState = giant.State
	state.Sweep = nil
	local drink = state.Drink
	state.Drink = nil
	if not drink then return end
	for hand in drink.Hands do
		core.TakePart(hand)
	end
end

return Crystal
