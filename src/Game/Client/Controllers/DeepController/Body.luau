-- This player's own body while the ground after wave 20 comes (DeepController): carried up with ground that is heaved under
-- it, and thrown clear of ground about to break, to where the server says it is dry. A body's place is its client's word, so
-- nobody else can move it.
local coreField = require(game:GetService("ReplicatedStorage").Shared.Utils.coreField)

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- An R6 root over the floor under it, at an avatar's own size of 1.
	ROOT_HEIGHT = 3,
	-- Ground further over the feet than this is not under them: a ledge overhead.
	UNDER = 14,
	-- Feet this far under ground that lies still are in it, not on it.
	BURIED = 1.2,
	-- Lifted no faster than this counts as its own speed, so it is not thrown off the top.
	RISE = 26,
	-- A throw's top over the higher of its two ends, and how much more for each stud it goes.
	ARC = 6,
	ARC_FAR = 0.12,
	-- Down with this much speed on, into its run.
	LANDS = 0.35,
})

export type TThrow = { From: Vector3, To: Vector3, Age: number, Seconds: number }

local Body = {}

-- A throw of the body at `from` to the floor at `to`, `seconds` long.
function Body.NewThrow(from: Vector3, to: Vector3, seconds: number, scale: number): TThrow
	return {
		From = from,
		To = to + UP * (Tune.ROOT_HEIGHT * scale),
		Age = 0,
		Seconds = math.max(seconds, 0.2),
	}
end

-- `dt` on: false once it is down.
function Body.StepThrow(throw: TThrow, root: BasePart, dt: number): boolean
	throw.Age = math.min(throw.Age + dt, throw.Seconds)
	local u = throw.Age / throw.Seconds
	local way = throw.To - throw.From
	local high = Tune.ARC + (way * FLAT).Magnitude * Tune.ARC_FAR
	local at = throw.From + way * u + UP * (4 * high * u * (1 - u))
	local speed = way / throw.Seconds + UP * (4 * high * (1 - 2 * u) / throw.Seconds)
	root.CFrame = root.CFrame.Rotation + at
	root.AssemblyLinearVelocity = if u < 1 then speed else speed * FLAT * Tune.LANDS
	return u < 1
end

-- Whether the body stands inside ground that has come up: over its foot, and well under its top.
function Body.IsBuried(field: coreField.TField, root: BasePart, scale: number): boolean
	local at = root.Position
	local shelf = coreField.ShelfAt(field, at.X, at.Z)
	if not shelf then return false end
	local under = shelf.Y - (at.Y - Tune.ROOT_HEIGHT * scale)
	return under > Tune.BURIED and under < shelf.High
end

-- The body up on ground at height `ground` that has come up round its feet, at most `most` over them.
function Body.Raise(root: BasePart, ground: number, dt: number, scale: number, most: number)
	local up = ground - (root.Position.Y - Tune.ROOT_HEIGHT * scale)
	if up <= 0.02 or up > most then return end
	root.CFrame += UP * up
	local velocity = root.AssemblyLinearVelocity
	local rise = if dt > 0 then math.min(up / dt, Tune.RISE) else 0
	if velocity.Y < rise then root.AssemblyLinearVelocity = Vector3.new(velocity.X, rise, velocity.Z) end
end

-- The body up with the ground under it at `clock` (nothing where the ground does not move). `scale`: the avatar's size.
function Body.Lift(field: coreField.TField, root: BasePart, clock: number, dt: number, scale: number)
	local at = root.Position
	local ground = coreField.GroundAt(field, at.X, at.Z, clock)
	if ground then Body.Raise(root, ground, dt, scale, Tune.UNDER) end
end

return table.freeze(Body)
