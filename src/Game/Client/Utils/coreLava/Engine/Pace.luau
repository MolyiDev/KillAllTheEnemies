-- The eruption's pieces built a few a frame while the map is still quiet: a build run as a thread stops here once it has had its share of the frame
-- (init resumes it), and one run straight through (who comes in late, a later stage in place of the one that stands) never does.
local Pace = {}

-- Seconds of a frame it takes.
local SHARE = 0.003

local building: thread? = nil
local from = 0

-- `build` begun; Pace.Go carries it on, a share at a time.
function Pace.Start(build: () -> ())
	building = coroutine.create(build)
end

-- One more frame of it; false once it is done (or there is none).
function Pace.Go(): boolean
	local thread = building
	if not thread then return false end
	from = os.clock()
	local isFine, problem = coroutine.resume(thread)
	if not isFine then
		building = nil
		error(debug.traceback(thread, tostring(problem)))
	end
	if coroutine.status(thread) == "dead" then building = nil end
	return building ~= nil
end

-- Between two pieces of a build.
function Pace.Wait()
	if building and coroutine.running() == building and os.clock() - from > SHARE then coroutine.yield() end
end

function Pace.Clear()
	building = nil
end

return Pace
