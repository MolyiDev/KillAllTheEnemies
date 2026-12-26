-- What a benchmark's cases are made of (GlobalClient/Bench).

-- One stretch of a case, measured on its own: `Run` as it begins, then `Each` every frame for `Seconds`, or until
-- `Until` says it is over, whichever comes first (over before it began: it is left out of the results).
export type TPhase = {
	Name: string,
	Seconds: number,
	Run: (() -> ())?,
	Each: ((elapsed: number) -> ())?,
	Until: ((elapsed: number) -> boolean)?,
}

export type TCase = {
	-- "group/what", the words `bench <filter>` looks in.
	Name: string,
	-- Sets the case up and tidies after it, unmeasured; both may yield. `Before` returning a string: the case cannot
	-- run now, and why.
	Before: (() -> string?)?,
	After: (() -> ())?,
	Phases: { TPhase },
	-- What the case found out beside its frames, asked for once its phases are over: kept in its result.
	Note: (() -> { [string]: any })?,
	-- Run this many times, 1 unless said: what a first time costs (assets, objects made) shows against the next.
	Times: number?,
	-- Whether what the case is of is up: asked as each phase ends, and never so, its result says WasOpen = false (a screen
	-- that did not come up would read as one that costs nothing).
	IsUp: (() -> boolean)?,
	-- The place with nothing going on: run again every BASE_EVERY cases of a long bench, so a phone slowing down as it
	-- heats up is told from a case that is dear (Runner). One a place.
	IsBase: boolean?,
	-- Whether it differs from map to map: the word `ofmap` asks for these alone (a second map's run).
	IsOfMap: boolean?,
}

-- One phase's numbers, in ms a frame where they are times.
export type TReading = {
	Phase: string,
	Frames: number,
	Seconds: number,
	Mean: number,
	P50: number,
	P95: number,
	P99: number,
	Max: number,
	-- Frames over a 60 fps frame and over a 30 fps one.
	Over16: number,
	Over33: number,
	-- What the engine says of itself (Stats), the means over the phase.
	Engine: { [string]: number },
	-- The heaviest labelled hooks (frameLabel).
	Labels: { [string]: number },
	-- The same in the phase's longest frame alone, its ms: what a freeze was, or that none of our hooks were.
	MaxLabels: { [string]: number },
	-- What was made and not let go of: instances and Luau MB at the end less at the start.
	InstancesAdded: number,
	LuauMbAdded: number,
	-- The whole game's memory as the phase ended, in MB: what a phone closes it over.
	MemoryMb: number,
	-- What it is made of (Enum.DeveloperMemoryTag), the kinds that count.
	MemoryTags: { [string]: number },
	-- The MicroProfiler's, when tools/bench is there to read it (Runner): filled in at the case's end.
	Profile: any?,
}

return nil
