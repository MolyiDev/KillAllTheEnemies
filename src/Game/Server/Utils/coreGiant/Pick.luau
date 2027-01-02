-- How every giant weighs what he may do next (FIGHT.md, "Whom he strikes, and with what"): a move is worth the waits of whom it
-- would reach, cubed, over the seconds it takes; less each time he has just done it; never the same three times running.
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

local Pick = {}

local Tune = table.freeze({
	-- Waited longer than MUST, somebody weighs MUCH times as much.
	MUST = 14,
	MUCH = 10,
	-- What is left of a move's worth for each time it is among his last KEPT.
	AGAIN = 0.55,
	KEPT = 5,
	-- A move that would leave somebody waiting past PROMISE is made only if there is no other.
	PROMISE = 19,
	-- Whoever has waited this long is next, whatever else is worth more: with a turn and a blow's own time they have it by 20 s.
	DUE = 14,
})

-- The squad standing, 1 to 4: what his tables by its size go by.
function Pick.Squad(giant: Types.TGiant): number
	return math.clamp(#giant.Watch.List, 1, 4)
end

-- What reaching `hit` at `now` is worth, by the second of the `seconds` it takes.
function Pick.Worth(giant: Types.TGiant, hit: { [any]: boolean }, now: number, seconds: number): number
	local sum = 0
	for _, watched in giant.Watch.List do
		if not hit[watched.Entity] then continue end
		local wait = math.max(Watch.Owed(watched, now), 0.1)
		sum += wait ^ 3 * if wait > Tune.MUST then Tune.MUCH else 1
	end

	return sum / seconds
end

-- The share of its worth `name` keeps, after what he has just done (`line`, latest last).
function Pick.Fresh(line: { string }, name: string): number
	local count = 0
	for i = math.max(#line - Tune.KEPT + 1, 1), #line do
		if line[i] == name then
			count += 1
		end
	end

	return Tune.AGAIN ^ count
end

function Pick.IsThird(line: { string }, name: string): boolean
	return #line >= 2 and line[#line] == name and line[#line - 1] == name
end

function Pick.Done(giant: Types.TGiant, name: string)
	giant.Moves += 1
	local line: { string } = giant.State.Line
	table.insert(line, name)
	if #line > Tune.KEPT then table.remove(line, 1) end
end

-- Whether a move over `seconds` from `now` that reaches only `hit` would leave somebody waiting too long.
function Pick.IsLeaving(giant: Types.TGiant, hit: { [any]: boolean }, now: number, seconds: number): boolean
	for _, watched in giant.Watch.List do
		if not hit[watched.Entity] and Watch.Owed(watched, now) + seconds > Tune.PROMISE then return true end
	end

	return false
end

function Pick.IsDue(watched: Types.TWatched, now: number): boolean
	return Watch.Owed(watched, now) >= Tune.DUE
end

-- Of the moves `reaches` answers for (whom each would find, false for one he may not make now), only those at whoever has waited
-- longest past DUE, if any of them finds them; else all.
function Pick.Due<T>(giant: Types.TGiant, options: { T }, now: number, reaches: (option: T) -> { [any]: boolean }): { T }
	local waited = table.clone(giant.Watch.List)
	table.sort(waited, function(a, b)
		return Watch.Owed(a, now) > Watch.Owed(b, now)
	end)
	for _, watched in waited do
		if not Pick.IsDue(watched, now) then break end
		local theirs = {}
		for _, option in options do
			if reaches(option)[watched.Entity] then table.insert(theirs, option) end
		end
		if #theirs > 0 then return theirs end
	end

	return options
end

-- Where each will be in `seconds`, by their body.
function Pick.Ahead(tools: Types.TTools, giant: Types.TGiant, now: number, seconds: number): { [any]: vector }
	local ahead = {}
	for _, watched in giant.Watch.List do
		ahead[watched.Entity] = Watch.Ahead(tools, watched, now, seconds)
	end

	return ahead
end

return Pick
