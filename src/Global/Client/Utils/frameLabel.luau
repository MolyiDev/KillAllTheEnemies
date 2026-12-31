-- Wraps a per-frame callback in a MicroProfiler label of its own: a client's own scripts all show as Script_Client in
-- a dump (one entry script requires them all), so on a phone, where Studio's ScriptProfiler cannot reach, only these
-- labels say which system the frame went to (performance/phone). While a benchmark runs (GlobalClient/Bench) each
-- label is timed too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local frameCosts = require(ReplicatedStorage.GlobalShared.Utils.frameCosts)

return function<A...>(name: string, callback: (A...) -> ()): (A...) -> ()
	return function(...: A...)
		debug.profilebegin(name)
		if frameCosts.IsOn and frameCosts.Held[name] then
			debug.profileend()
			return
		end
		if frameCosts.IsOn then
			local from = os.clock()
			callback(...)
			local seconds = frameCosts.Seconds
			seconds[name] = (seconds[name] or 0) + os.clock() - from
		else
			callback(...)
		end
		debug.profileend()
	end
end
