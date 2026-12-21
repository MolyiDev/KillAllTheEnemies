-- How long a party's way from the lobby's launch to its pods took, step by step, printed once as the pods bring it
-- down (the server's log in the F9 console): what to measure before changing anything about the arrival. Steps are
-- seconds of wall time (DistributedGameTime is the simulation's and falls behind under a loading hitch), from the
-- lobby's launch by its clock, or from this module's loading, about when the server's scripts began.
local arrivalTimes = {}

local loadedAt = os.clock()
local loadedAtMs = DateTime.now().UnixTimestampMillis

local marks: { { Name: string, At: number } } = {}
local marked: { [string]: boolean } = {}
-- The lobby's launch, in this server's seconds: nil when the token carried none (Studio, an invite, an old token).
local launchedAt: number? = nil
local isReported = false

-- Notes `name` now. Only the first of each name counts.
function arrivalTimes.Mark(name: string)
	if isReported or marked[name] then return end
	marked[name] = true
	table.insert(marks, { Name = name, At = os.clock() - loadedAt })
end

-- The lobby's launch as unix milliseconds (TJoinData.TMessage.SentAtMs), turned into this server's seconds.
function arrivalTimes.Launched(sentAtMs: number)
	if launchedAt then return end
	launchedAt = (sentAtMs - loadedAtMs) / 1000
end

-- Prints every step once: its time from the launch (or the server's start) and from the step before.
function arrivalTimes.Report()
	if isReported then return end
	isReported = true

	local origin = launchedAt or 0
	local lines = {
		if launchedAt
			then string.format("server up %.1fs after the launch", -launchedAt)
			else "no launch time (Studio or an invite): seconds from the server's scripts",
	}
	local before = origin
	for _, mark in marks do
		table.insert(lines, string.format("%s %.1fs (+%.1fs)", mark.Name, mark.At - origin, mark.At - before))
		before = mark.At
	end
	print("[Arrival] " .. table.concat(lines, " | "))
end

return arrivalTimes
