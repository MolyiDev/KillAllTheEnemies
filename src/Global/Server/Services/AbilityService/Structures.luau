-- What a Witch mends (PlanAbilities.md, Witch, "Heals structures too"): the Gargoyle's standing statues and the
-- Mandrake's pods as one list. A leaf the healing kinds share; a statue is healed through
-- Statues and a pod through Pods, which keep the copy of its health its clients are drawn from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Pods = require(script.Parent.Pods)
local Statues = require(script.Parent.Statues)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)

-- A structure: its foot's middle on the floor, half its footprint each way (X, Z) and half its height (Y), its health,
-- and what it is (a statue or a pod).
export type TStructure = {
	At: Vector3,
	Half: Vector3,
	Health: number,
	MaxHealth: number,
	Statue: Statues.TStatue?,
	Pod: Pods.TPod?,
}

local Structures = {}

local Tune = table.freeze({
	-- A point this far outside a pod's box is still on it (an aim point rounded on the wire).
	ON_MARGIN = 0.3,
})

local STATUE_HALF = Vector3.new(GargoyleCore.HALF, GargoyleCore.HEIGHT / 2, GargoyleCore.HALF)
-- A pod's leaves and head reach past its plinth.
local POD_HALF = Vector3.new(BogCore.Pod.HALF + 0.6, BogCore.Pod.HEIGHT / 2, BogCore.Pod.HALF + 0.6)

local STUB: TStructure = table.freeze({
	At = Vector3.zero,
	Half = Vector3.zero,
	Health = 0,
	MaxHealth = 0,
	Statue = nil,
	Pod = nil,
})

-- Record `index` of `out`, made the first time.
local function recordOf(out: { TStructure }, index: number): TStructure
	local record = out[index]
	if record then return record end
	local made = table.clone(STUB)
	out[index] = made
	return made
end

-- Every structure standing into `out`, which is returned. Its records are written over on the next call with the
-- same `out` (copy one to keep it): the ride looks every frame.
function Structures.All(out: { TStructure }): { TStructure }
	local count = 0
	for _, statue in Statues.All() do
		if not statue.WardId then continue end
		count += 1
		local record = recordOf(out, count)
		record.At = statue.At
		record.Half = STATUE_HALF
		record.Health = statue.Health
		record.MaxHealth = statue.MaxHealth
		record.Statue = statue
		record.Pod = nil
	end
	for _, pod in Pods.All() do
		if not pod.WardId then continue end
		count += 1
		local record = recordOf(out, count)
		record.At = pod.At
		record.Half = POD_HALF
		record.Health = pod.Health
		record.MaxHealth = pod.MaxHealth
		record.Statue = nil
		record.Pod = pod
	end

	for index = #out, count + 1, -1 do
		out[index] = nil
	end
	return out
end

-- How far `point` is from `structure` across the floor: 0 on or over its footprint (a statue's plinth), more out from
-- its edge.
function Structures.Gap(structure: TStructure, point: Vector3): number
	local half = structure.Half
	local dx = math.max(math.abs(point.X - structure.At.X) - half.X, 0)
	local dz = math.max(math.abs(point.Z - structure.At.Z) - half.Z, 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- The middle of `structure`'s top: where a heal on it is drawn.
function Structures.Top(structure: TStructure): Vector3
	return structure.At + Vector3.yAxis * structure.Half.Y * 2
end

-- Whether `structure` has lost any health.
local function isHurt(structure: TStructure): boolean
	return structure.Health < structure.MaxHealth
end

-- The hurt structure `point` is on (a statue's whole outline, wings and all; a pod's box), if any: what a
-- crosshair on one aims at. A record of `out` (Structures.All's), written over on its next use.
function Structures.HurtAt(point: Vector3, out: { TStructure }): TStructure?
	local statue = Statues.At(point)
	for _, structure in Structures.All(out) do
		if not isHurt(structure) then continue end
		if structure.Statue then
			if structure.Statue == statue then return structure end
			continue
		end
		local offset = point - structure.At
		local half = structure.Half
		if math.abs(offset.X) > half.X + Tune.ON_MARGIN or math.abs(offset.Z) > half.Z + Tune.ON_MARGIN then
			continue
		end
		if offset.Y >= -Tune.ON_MARGIN and offset.Y <= half.Y * 2 + Tune.ON_MARGIN then return structure end
	end

	return nil
end

-- `amount` of `structure`'s health given back, never past its max. False when it was whole (or is gone).
function Structures.Heal(structure: TStructure, amount: number): boolean
	if amount <= 0 or not isHurt(structure) then return false end
	local statue = structure.Statue
	if statue then return Statues.Heal(statue, amount) end
	local pod = structure.Pod
	if pod then return Pods.Heal(pod, amount) end
	return false
end

return Structures
