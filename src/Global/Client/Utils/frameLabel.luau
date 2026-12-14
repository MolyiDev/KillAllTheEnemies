-- Wraps a per-frame callback in a MicroProfiler label of its own: a client's own scripts all show as Script_Client in
-- a dump (one entry script requires them all), so on a phone, where Studio's ScriptProfiler cannot reach, only these
-- labels say which system the frame went to (performance/phone).
return function<A...>(name: string, callback: (A...) -> ()): (A...) -> ()
	return function(...: A...)
		debug.profilebegin(name)
		callback(...)
		debug.profileend()
	end
end
