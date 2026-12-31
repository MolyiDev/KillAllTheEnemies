-- What each labelled per-frame hook of this client cost since the last look, for the benchmark (GlobalClient/Bench) on
-- a device the MicroProfiler is not read on. Here and not beside frameLabel: frameLabel is required by two paths, which
-- are two copies at run time, and the costs must land in one.
local frameCosts = {
	-- Nothing is timed until a benchmark turns it on.
	IsOn = false,
	-- Seconds by label.
	Seconds = {} :: { [string]: number },
	-- The labels a benchmark holds still, to read what each costs with all that follows from it (Bench/Parts).
	Held = {} :: { [string]: true },
}

-- The costs so far, and starts over.
function frameCosts.Take(): { [string]: number }
	local taken = frameCosts.Seconds
	frameCosts.Seconds = {}
	return taken
end

return frameCosts
