--!strict
-- A shut screen's piece built a few milliseconds a frame: its build stops at a Breath.Point (Components has them) once its
-- share of the frame is gone, and goes on from there on a later one. Whole, the lobby's 40 pieces were each a 40 to 170 ms
-- frame on a phone, all through a player's first half minute (LOOP.md, 2026-12-29). Only Kept starts one.
--
-- vide knows nothing of it, so what it keeps for the build under way (the scopes it is inside, its place in the update
-- queue) is put aside while it waits. It never waits where another source could run one of those scopes again meanwhile,
-- and whoever could (its screen opened, built for another version, or destroyed) calls Finish first. In Studio vide is
-- strict, with a thread for every scope: nothing ever waits there, and a piece is built whole.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- vide's own insides, of the version in wally.toml: a new one is read again before this is trusted with it.
local inside = ReplicatedStorage.Packages._Index["centau_vide@0.4.1"].vide
local flags = require(inside.flags) :: any
local graph = require(inside.graph) :: any

type TScope = { parents: { any } }

local scopes = graph.scopes :: { n: number, [number]: TScope }
local queue = graph.q :: { n: number, [number]: any }

local Breath = {}

-- How much of a frame a build may take before it waits for the next.
Breath.SLICE_SECONDS = 0.005

-- The build under way, running or waiting; nil between two.
local building: thread? = nil
local isRunning = false
local pauseAt = 0
-- How many scopes were open under it as it was last run, and its own ones, put aside while it waits.
local base = 0
local aside: { TScope } = {}
-- Where the update queue ended as it began to wait.
local queueEnd = 0

-- Whether no source but the one that started the build (a piece's turn, set once and for good) can run a scope it is
-- inside again: such a scope would be cleaned up under it. That is one scope at the most, with one source.
local function canWait(): boolean
	local isFound = false
	for index = base + 1, scopes.n do
		local count = #scopes[index].parents
		if count == 0 then continue end
		if isFound or count > 1 then return false end
		isFound = true
	end
	return true
end

-- A place a build may wait at. Anywhere else it is a check of one boolean.
function Breath.Point()
	if not isRunning or os.clock() < pauseAt then return end
	if coroutine.running() ~= building or not coroutine.isyieldable() or flags.batch then return end
	if canWait() then coroutine.yield() end
end

-- Runs the build for `seconds`: whether it is done.
local function run(seconds: number): boolean
	local thread = building :: thread
	base = scopes.n
	for index, scope in aside do
		scopes[base + index] = scope
	end
	scopes.n = base + #aside
	table.clear(aside)

	pauseAt = os.clock() + seconds
	isRunning = true
	local isFine, problem = coroutine.resume(thread)
	isRunning = false

	if coroutine.status(thread) ~= "dead" then
		for index = base + 1, scopes.n do
			aside[index - base] = scopes[index]
			scopes[index] = nil :: any
		end
		scopes.n = base
		queueEnd = queue.n
		return false
	end
	building = nil
	if not isFine then error(problem, 0) end
	return true
end

-- Whether a build waits to go on.
function Breath.IsWaiting(): boolean
	return building ~= nil and not isRunning
end

-- Starts `build`: whether it was done within its slice.
function Breath.Start(build: () -> ()): boolean
	Breath.Finish()
	-- Built from inside another build: whole, as part of it.
	if building then
		build()
		return true
	end
	-- What a build finished in the middle of an update left of its place in the queue.
	if scopes.n == 0 then queue.n = 0 end
	building = coroutine.create(build)
	return run(Breath.SLICE_SECONDS)
end

-- Goes on with the one that waits: whether none is left.
function Breath.GoOn(): boolean
	if not Breath.IsWaiting() then return true end
	return run(Breath.SLICE_SECONDS)
end

-- Builds the rest of the one that waits now. Called in the middle of an update, that update's nodes are kept out of the
-- build's reach: it would run them as the end of its own.
function Breath.Finish()
	if not Breath.IsWaiting() then return end
	local from, to = math.min(queueEnd, queue.n), queue.n
	local others = if to > from then table.move(queue, from + 1, to, 1, {}) else nil
	for index = from + 1, to do
		queue[index] = nil
	end
	queue.n = from
	local isBatching = flags.batch
	flags.batch = false
	local isFine, problem = pcall(run, math.huge)
	flags.batch = isBatching
	if others then
		table.move(others, 1, to - from, from + 1, queue)
		queue.n = to
	end
	if not isFine then error(problem, 0) end
end

return Breath
