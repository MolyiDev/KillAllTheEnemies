-- A set of particle emitters run at the match's clock (TimeCore's scale): each runs at its TimeScale as authored times
-- the scale, so 0 holds every particle already thrown where it is. An ease changes the scale every frame, so the set
-- follows it in steps (one write an emitter a step), landing on 0 and 1 exactly. An emitter runs no faster than 1.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local scaledEmitters = {}

-- Each emitter's TimeScale as authored, the scale laid over them, and the set's clock (Tick) with the os.clock it was
-- last ticked at (-1: never).
export type TSet = {
	Authored: { [ParticleEmitter]: number },
	Scale: number,
	Clock: number,
	TickedAt: number,
}

local STEP = 0.05

-- Every set made, for ClearAll; weakly, as a kit's copy that makes its own (drillFx) lets it go with the copy.
local sets: { [TSet]: true } = setmetatable({}, { __mode = "k" }) :: any

function scaledEmitters.New(): TSet
	local set = { Authored = {}, Scale = 1, Clock = 0, TickedAt = -1 }
	sets[set] = true
	return set
end

-- Every set's particles gone at once (a run starting over: TimeController).
function scaledEmitters.ClearAll()
	for set in sets do
		for emitter in set.Authored do
			emitter:Clear()
		end
	end
end

-- For a kit that times its beats on the match's clock: the set's clock on by the real seconds since the last call
-- times the match's scale, and its emitters at that scale. Ticked every frame, beats or none, so a beat timed after a
-- quiet spell starts from now; ticked again in a frame, it adds nothing.
function scaledEmitters.Tick(set: TSet): number
	local real = os.clock()
	local scale = TimeCore.TimeScale
	if set.TickedAt >= 0 then
		set.Clock += (real - set.TickedAt) * scale
	end
	set.TickedAt = real
	scaledEmitters.Set(set, scale)
	return set.Clock
end

-- `emitter` into `set`, at the set's scale from now on.
function scaledEmitters.Add(set: TSet, emitter: ParticleEmitter)
	local authored = emitter.TimeScale
	set.Authored[emitter] = authored
	emitter.TimeScale = authored * set.Scale
end

-- A copy of `emitter`, one of `set`'s, at the TimeScale it was authored with: cloned as it runs, it would take the scale of
-- the moment for its own, and one first asked for while the match stands still (0) held its particles in the air for good.
function scaledEmitters.Copy(set: TSet, emitter: ParticleEmitter): ParticleEmitter
	local copy = emitter:Clone()
	copy.TimeScale = set.Authored[emitter] or emitter.TimeScale
	return copy
end

-- `emitter` out of `set`, as its owner destroys it.
function scaledEmitters.Remove(set: TSet, emitter: ParticleEmitter)
	set.Authored[emitter] = nil
end

-- Every emitter under `instance` (a copy of a kit's template) into `set`.
function scaledEmitters.AddAll(set: TSet, instance: Instance)
	for _, child in instance:GetDescendants() do
		if child:IsA("ParticleEmitter") then scaledEmitters.Add(set, child) end
	end
end

-- Every emitter under `instance` out of `set`, and `instance` destroyed.
function scaledEmitters.Destroy(set: TSet, instance: Instance)
	for _, child in instance:GetDescendants() do
		if child:IsA("ParticleEmitter") then set.Authored[child] = nil end
	end
	instance:Destroy()
end

-- Every emitter of `set` at `scale`. True when it was written (the step was taken).
function scaledEmitters.Set(set: TSet, scale: number): boolean
	local clamped = math.clamp(scale, 0, 1)
	local current = set.Scale
	if clamped == current then return false end
	if clamped ~= 0 and clamped ~= 1 and math.abs(clamped - current) < STEP then return false end
	set.Scale = clamped
	for emitter, authored in set.Authored do
		-- Destroyed with what it rode (a body that left): its copy's Destroy never got to say so.
		if not emitter.Parent then
			set.Authored[emitter] = nil
			continue
		end
		emitter.TimeScale = authored * clamped
	end
	return true
end

return scaledEmitters
