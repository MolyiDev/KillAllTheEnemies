-- Calls a kit owes a beat after a blow (a burst's later stages, its bricks after its flash), each run from the kit's
-- own frame step once the clock it keeps reaches the call's time. Never task.delay: that runs outside the step, so a
-- burst it threw would miss the frame's copies (kitLayers.EndFrame) and ignore a kit clock that is slowed or held.
local fxLater = {}

export type TCall = { At: number, Run: () -> () }
export type TCalls = { TCall }

-- `run` once the owner's clock reaches `at`.
function fxLater.Add(calls: TCalls, at: number, run: () -> ())
	calls[#calls + 1] = { At = at, Run = run }
end

-- Every call due by `now`, run. One that adds another adds it past the ones looked at, so it waits a frame.
function fxLater.Step(calls: TCalls, now: number)
	for index = #calls, 1, -1 do
		local due = calls[index]
		if due.At > now then continue end
		calls[index] = calls[#calls]
		calls[#calls] = nil
		due.Run()
	end
end

return fxLater
