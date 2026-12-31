-- The particle budget the card's copies of a class's effects draw through (LichCard, GargoyleCard, BogCard, WitchCard: cloned
-- beside them as their fxBudget): a viewport draws no particles, so nothing is emitted (the copies' emitters stand far
-- off in the Workspace, where the game's own budget would have spent on them).
local fxBudget = {}

function fxBudget.Alive(): number
	return 0
end

function fxBudget.Emit(_: ParticleEmitter, _: number, _: Vector3?) end
function fxBudget.Throw(_: ParticleEmitter, _: number) end

-- An emitter's Rate thinned by it: to nothing.
function fxBudget.Scale(): number
	return 0
end

-- The share of solid pieces a move stands (lichFx.SpikeShare): all of them, parts the viewport draws.
function fxBudget.Share(): number
	return 1
end

return fxBudget
