-- What is still to come in a lesson of GOOBER's, each at its moment in seconds since the lesson began. All of it waits, and
-- comes that much later, while the lesson is held (its skip asked about).
type TCue = { At: number, Run: () -> () }

export type TTimeline = {
	On: (at: number, run: () -> ()) -> (),
	-- Whatever would have run `run` is off.
	Drop: (run: () -> ()) -> (),
	Clear: () -> (),
	-- Runs what is due at `t`. False while it is held.
	Step: (t: number) -> boolean,
}

local Timeline = {}

function Timeline.New(isHeld: () -> boolean): TTimeline
	-- The soonest first.
	local cues: { TCue } = {}
	local heldSince: number? = nil

	local timeline = {}

	function timeline.On(at: number, run: () -> ())
		local index = #cues + 1
		while index > 1 and cues[index - 1].At > at do
			index -= 1
		end
		table.insert(cues, index, { At = at, Run = run })
	end

	function timeline.Drop(run: () -> ())
		for index = #cues, 1, -1 do
			if cues[index].Run == run then table.remove(cues, index) end
		end
	end

	function timeline.Clear()
		table.clear(cues)
	end

	function timeline.Step(t: number): boolean
		if isHeld() then
			heldSince = heldSince or t
			return false
		end
		local from = heldSince
		if from then
			heldSince = nil
			for _, cue in cues do
				cue.At += t - from
			end
		end
		-- Taken first: what it runs may add more, or clear the rest.
		while cues[1] and cues[1].At <= t do
			(table.remove(cues, 1) :: TCue).Run()
		end
		return true
	end

	return timeline
end

return Timeline
