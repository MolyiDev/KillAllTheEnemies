-- The Jackhammer (MeleeRules, by MeleeField's interface): it runs while the trigger is held and every shot is a pound that
-- hurts whatever stands on the broken patch of floor round its chisel. The patch stays where the pounding began and grows
-- with every pound for as long as its holder stands by it; walking off begins a new one. Every BREAK_EVERY-th pound
-- breaks through: the patch jumps a step wider and all on it are thrown up.
-- The patch is worked out by Pound, a pure function, so a client draws the very patch the server deals on
-- (Client/Utils/meleeFx/Jackhammer); what it is told besides (Tell) only mends one that began elsewhere.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MeleeField = require(script.Parent.MeleeField)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)

local jackhammerRule = {}

jackhammerRule.Tune = table.freeze({
	-- How far ahead of its holder a patch begins, and how far they may stray from where they stood before another does.
	AHEAD = 4,
	STRAY = 4,
	-- Its radius: at first, at most (times the holder's area), and what each pound and each break through adds. Eight pounds
	-- are 3.75 studs, so 0.15 s apart it is whole after 3.3 s (the third break).
	START = 7,
	MOST = 16,
	CREEP = 0.25,
	STEP = 2,
	BREAK_EVERY = 8,
	-- Left alone this long (seconds), a patch is over.
	FORGOTTEN = 0.9,
	SHARE = 1,
	BREAK_SHARE = 2,
	-- Thrown up at this many studs a second.
	HOP = 7,
	BREAK_HOP = 28,
	-- What a break threw is in the air this long: a pound's own hop, given again and again up there, would hold it there.
	FLIGHT = 0.58,
	-- How much past the first patch's edge a body may be for a pound to be worth it.
	GRACE = 2,
	-- The numbers told: a patch begun, and one broken through. The value is its radius in tenths of a stud, the spot its middle.
	TOLD_BEGUN = 1,
	TOLD_BROKEN = 2,
})
local Tune = jackhammerRule.Tune

export type TPatch = {
	Center: Vector3,
	-- Where its holder stood as it began.
	Feet: Vector3,
	Radius: number,
	At: number,
}
type TSelf = { Patch: TPatch?, LandAt: number }

function jackhammerRule.Pick(_gun: any, count: number, _isAsked: boolean): string
	return if count % Tune.BREAK_EVERY == 0 then "Break" else "Pound"
end

function jackhammerRule.Reach(gun: any): number
	return Tune.AHEAD + Tune.START * PassivesCore.Area(gun) + Tune.GRACE
end

function jackhammerRule.New(_gun: any): TSelf
	return { Patch = nil, LandAt = -math.huge }
end

-- The patch after a pound of `kind` at `now` by a holder at `feet` facing `way`: `patch` grown, or a new one where they
-- strayed from it or left it alone; and whether it is new.
function jackhammerRule.Pound(
	patch: TPatch?,
	feet: Vector3,
	way: Vector3,
	now: number,
	kind: string,
	area: number
): (TPatch, boolean)
	if patch and now - patch.At <= Tune.FORGOTTEN then
		local dx, dz = feet.X - patch.Feet.X, feet.Z - patch.Feet.Z
		if dx * dx + dz * dz <= Tune.STRAY * Tune.STRAY then
			patch.At = now
			local grown = if kind == "Break" then Tune.STEP else Tune.CREEP
			patch.Radius = math.min(patch.Radius + grown * area, Tune.MOST * area)
			return patch, false
		end
	end
	return { Center = feet + way * Tune.AHEAD, Feet = feet, Radius = Tune.START * area, At = now }, true
end

local ids: { any } = {}

function jackhammerRule.Cast(self: TSelf, field: MeleeField.TField, gun: any, cast: MeleeField.TCast)
	local isBreak = cast.Kind == "Break"
	local patch, isNew =
		jackhammerRule.Pound(self.Patch, field.Feet, field.Way, field.Now, cast.Kind, PassivesCore.Area(gun))
	self.Patch = patch
	if isNew then
		field.Tell(Tune.TOLD_BEGUN, math.round(patch.Radius * 10), patch.Center)
	elseif isBreak then
		field.Tell(Tune.TOLD_BROKEN, math.round(patch.Radius * 10), patch.Center)
	end
	table.clear(ids)
	for _, body in field.Near(patch.Center, patch.Radius) do
		ids[#ids + 1] = body.Id
	end
	if #ids == 0 then return end
	field.Deal(ids, gun.Damage * (if isBreak then Tune.BREAK_SHARE else Tune.SHARE))
	if not isBreak and field.Now < self.LandAt then return end
	if isBreak then self.LandAt = field.Now + Tune.FLIGHT end
	local speed = if isBreak then Tune.BREAK_HOP else Tune.HOP
	for _, id in ids do
		field.Hop(id, speed)
	end
end

function jackhammerRule.Step(_self: TSelf, _field: MeleeField.TField, _gun: any) end

return table.freeze(jackhammerRule)
