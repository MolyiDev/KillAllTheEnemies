-- The tide of a giant's fight on this client (Shared/Utils/coreTide, DeepService's Tide): its phase and seconds as the server said
-- them, run on here, for what draws it (Show); this player's own body carried up on a platform that comes up under it; and this
-- client's grid with the platforms' tops in it, which the warnings and the floor arrows are drawn on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local Body = require(script.Parent.Body)

local EPhases = coreTide.EPhases
local Shared = coreTide.Tune

local Tune = table.freeze({
	-- A platform at its rest still carries this long: the server's solid part is a trip away.
	CARRIES_AFTER = 0.5,
})

local Tide = {}

local phase: number = EPhases.Gone
local since = 0
local boss = 0
local course: { coreTide.TSlab } = {}
-- By a platform's number since when it sinks, and by a level of The Core's flood how long until it goes under.
local sinking: { [number]: number } = {}
local levels: { [number]: number } = {}
-- What a level of its own took stays down as the flood runs back.
local drowned: { [coreTide.TSlab]: true } = {}
local lifted: coreTide.TLifted = {}
local liftedOn: ArenaCore.TNavGrid? = nil
local standing: { coreTide.TSlab } = {}
-- The nodes under what came up as the last one fell.
local liftedAfter: coreTide.TLifted = {}
local liftedAfterOn: ArenaCore.TNavGrid? = nil
local haveStones = false
-- This grid was baked with the platforms standing: it is baked again once they are gone.
local isStale = false

function Tide.Phase(): (number, number, number)
	return phase, since, boss
end

-- The platforms that stand, nil with no tide on.
function Tide.Platforms(): { coreTide.TSlab }?
	return if phase == EPhases.Gone or phase == EPhases.Fall then nil else standing
end

local function isUp(slab: coreTide.TSlab): boolean
	if slab.IsAfter or phase == EPhases.Gone or (phase == EPhases.Told and since < Shared.STANDS) then return false end
	if phase == EPhases.Fall and since >= coreTide.GoesAt(slab, boss) then return false end
	local sunk = sinking[slab.Number]
	if sunk and sunk >= Shared.SINKS_WARNS then return false end
	local own = if slab.Level then levels[slab.Level] else nil
	if own and own <= 0 then drowned[slab] = true end
	local all = levels[DeepCore.FLOODS + 1]
	return not (drowned[slab] or (all and all <= 0))
end

-- This client's grid stands on those that are up.
local function restand()
	local nav = ArenaCore.Nav
	-- Every frame: a list is made only when another set stands.
	local count = 0
	local hasChanged = nav ~= liftedOn
	for _, slab in course do
		if not isUp(slab) then continue end
		count += 1
		if standing[count] ~= slab then hasChanged = true end
	end
	if not hasChanged and count == #standing then return end
	local now: { coreTide.TSlab } = {}
	for _, slab in course do
		if isUp(slab) then table.insert(now, slab) end
	end
	local was = standing
	standing = now
	if nav ~= liftedOn then
		-- A new grid while they stand has them in it.
		if liftedOn and phase ~= EPhases.Gone then isStale = true end
		table.clear(lifted)
		liftedOn = nav
		was = {}
	end
	if nav then coreTide.Restand(nav, was, now, lifted) end
end

-- The stones between two tides, up as his lava has fallen back past them.
local function liftStones()
	local nav = ArenaCore.Nav
	if haveStones or not nav then return end
	haveStones, liftedAfterOn = true, nav
	for _, slab in course do
		if slab.IsAfter then coreTide.Lift(nav, slab, liftedAfter) end
	end
end

-- ...and let through as he comes.
local function lowerStones()
	local nav = ArenaCore.Nav
	if nav and nav == liftedAfterOn then coreTide.Lower(nav, liftedAfter) end
	table.clear(liftedAfter)
	haveStones, liftedAfterOn = false, nil
end

-- Where this grid was baked with them standing it has never known the floor under them: looked for once they are let through here.
local function findFloors()
	local nav = ArenaCore.Nav
	local arena = Workspace:FindFirstChild("Arena")
	if not nav or not arena then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { arena }
	params.RespectCanCollide = true
	for _, slab in course do
		if not slab.IsAfter then continue end
		for _, node in coreTide.NodesAt(nav, slab) do
			local x, z = ArenaCore.NodeXZ(nav, node)
			local top = ArenaCore.NodeHeight(nav, node)
			local hit =
				Workspace:Raycast(Vector3.new(x, top + 0.5, z), Vector3.new(0, -ArenaCore.MAX_STEP - 1, 0), params)
			if hit and hit.Position.Y < top - 0.05 then buffer.writef32(nav.NodeHeight, node * 4, hit.Position.Y) end
		end
	end
end

-- The server's word. Whether this client's grid has to be baked again: they are gone, and it was baked with them. And whether
-- it is over because it ran back to its end.
function Tide.Set(mapName: string, stage: number, number: number, to: number, seconds: number): (boolean, boolean)
	local was = phase
	-- One stopped as it fell is told gone with no seconds.
	local isFallen = was == EPhases.Fall and to == EPhases.Gone and seconds > 0
	if was == EPhases.Gone then
		-- Come in with them standing already: this grid may have been baked on them.
		isStale = to ~= EPhases.Told and to ~= EPhases.Rise or seconds > 1
		liftedOn = ArenaCore.Nav
	end
	phase, since, boss = to, seconds, number
	if to ~= EPhases.Gone then
		course = coreTide.Course(mapName, stage)
		if to == EPhases.Rise or to == EPhases.Up then lowerStones() end
		-- By then they have long been let through on this client too.
		if to == EPhases.Up then findFloors() end
		restand()
		return false, false
	end
	table.clear(sinking)
	table.clear(levels)
	table.clear(drowned)
	restand()
	if isFallen then liftStones() end
	standing = {}
	course = {}
	local shouldBake = isStale
	isStale = false
	return shouldBake, isFallen
end

function Tide.Sink(number: number, seconds: number)
	sinking[number] = seconds
end

function Tide.Flood(level: number, seconds: number)
	levels[level] = seconds
end

-- The flood runs back: what only its last took stands again, as on the server.
function Tide.Ebb()
	-- What went under since the last look is known as drowned first.
	restand()
	table.clear(levels)
end

-- Another ground, or the map as it was: nothing of a tide on the one before is left.
function Tide.Reset()
	if phase ~= EPhases.Gone then Tide.Set("", 0, 0, EPhases.Gone, 0) end
	table.clear(sinking)
	table.clear(levels)
	table.clear(drowned)
	lowerStones()
	isStale = false
end

-- `dt` of real time on. His entrance holds the match's clocks and not this: the server's word ends it. Nor does the scene of his death
-- while it plays here (`isScene`).
function Tide.Step(dt: number, isScene: boolean?)
	local passed = if isScene then dt else TimeCore.GetDeltaTime(dt)
	for level, left in levels do
		levels[level] = left - passed
	end
	if phase == EPhases.Gone then return end
	since += if phase == EPhases.Rise then dt else passed
	if phase == EPhases.Told then since = math.min(since, Shared.TOLD) end
	for number, sunk in sinking do
		local now = sunk + passed
		sinking[number] = if now < Shared.SINKS_WARNS + Shared.SINKS_UNDER + Tune.CARRIES_AFTER then now else nil
	end
	restand()
	if phase == EPhases.Fall and not haveStones and since >= coreTide.StonesAt(course, boss) then liftStones() end
end

-- The body up with the platform that comes up under it.
function Tide.Carry(root: BasePart, dt: number, scale: number)
	if phase == EPhases.Gone then return end
	local isComing = phase == EPhases.Told and since < Shared.STANDS + Tune.CARRIES_AFTER
	if not isComing and next(sinking) == nil then return end
	local at = root.Position
	for _, slab in course do
		if slab.IsAfter then continue end
		local under: number? = nil
		if isComing then
			under = coreTide.Under(slab, since)
		else
			local sunk = sinking[slab.Number]
			-- Only on its way back up: going down, nothing holds the body.
			if sunk and sunk > Shared.SINKS_WARNS + Shared.SINKS_UNDER / 2 then under = coreTide.SinkUnder(sunk) end
		end
		local top = if under then coreTide.TopAt(slab, at.X, at.Z) else nil
		if top and under then Body.Raise(root, top - under, dt, scale, Shared.DEPTH) end
	end
end

return Tide
