-- A set of particle emitters run at the match's clock (TimeCore's scale): each runs at its TimeScale as authored times
-- the scale, so 0 holds every particle already thrown where it is. An ease changes the scale every frame, so the set
-- follows it in steps (one write an emitter a step), landing on 0 and 1 exactly. An emitter runs no faster than 1.
local scaledEmitters = {}

-- Each emitter's TimeScale as authored, and the scale laid over them.
export type TSet = { Authored: { [ParticleEmitter]: number }, Scale: number }

local STEP = 0.05

function scaledEmitters.New(): TSet
	return { Authored = {}, Scale = 1 }
end

-- `emitter` into `set`, at the set's scale from now on.
function scaledEmitters.Add(set: TSet, emitter: ParticleEmitter)
	local authored = emitter.TimeScale
	set.Authored[emitter] = authored
	emitter.TimeScale = authored * set.Scale
end

-- `emitter` out of `set`, as its owner destroys it.
function scaledEmitters.Remove(set: TSet, emitter: ParticleEmitter)
	set.Authored[emitter] = nil
end

-- Every emitter of `set` at `scale`. True when it was written (the step was taken).
function scaledEmitters.Set(set: TSet, scale: number): boolean
	local clamped = math.clamp(scale, 0, 1)
	local current = set.Scale
	if clamped == current then return false end
	if clamped ~= 0 and clamped ~= 1 and math.abs(clamped - current) < STEP then return false end
	set.Scale = clamped
	for emitter, authored in set.Authored do
		emitter.TimeScale = authored * clamped
	end
	return true
end

return scaledEmitters
