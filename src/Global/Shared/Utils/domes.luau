-- The domes standing in the arena (the upgrade pod's): half a ball on the floor that no monster walks into and whose
-- inside is out of the fight both ways. A sight ray from inside stops on its wall (sightCast), so no shot or ability
-- aimed from inside reaches past it; a blow from inside lands on no body outside (EnemiesService); nothing hurts a
-- player inside (CharacterService); monsters go for nobody inside (enemiesUpdate). Each side keeps its own list from
-- what it already knows of the dome's owner; nothing here is sent.
local domes = {}

export type TDome = {
	-- Its middle, on the floor.
	Center: vector,
	Radius: number,
	-- What a sight ray stopped on it hits (a client's drawn shell); a plain stand-in where nothing is drawn.
	Part: BasePart?,
}

local standing: { [any]: TDome } = {}
local count = 0
local standIn: BasePart? = nil

-- Stands a dome (or moves one) under `key`, its owner's: `center` on the floor, `radius` studs.
function domes.Set(key: any, center: vector, radius: number, part: BasePart?)
	if not standing[key] then count += 1 end
	standing[key] = { Center = center, Radius = radius, Part = part }
end

function domes.Clear(key: any)
	if not standing[key] then return end
	standing[key] = nil
	count -= 1
end

function domes.IsAny(): boolean
	return count > 0
end

-- The dome `point` is inside, if any.
function domes.Around(point: vector): TDome?
	if count == 0 then return nil end
	for _, dome in standing do
		local offset = point - dome.Center
		if vector.dot(offset, offset) < dome.Radius * dome.Radius then return dome end
	end

	return nil
end

-- Whether `point` is inside `dome`.
function domes.Holds(dome: TDome, point: vector): boolean
	local offset = point - dome.Center
	return vector.dot(offset, offset) < dome.Radius * dome.Radius
end

-- Where a ray from `origin` along `unit` leaves the dome it starts in, if within `length`: its distance and the dome.
function domes.Exit(origin: vector, unit: vector, length: number): (number?, TDome?)
	local dome = domes.Around(origin)
	if not dome then return nil, nil end
	local offset = origin - dome.Center
	local along = vector.dot(offset, unit)
	-- Inside, so the far root is the one ahead.
	local distance = -along + math.sqrt(along * along - vector.dot(offset, offset) + dome.Radius * dome.Radius)
	if distance >= length then return nil, nil end

	return distance, dome
end

-- What a ray stopped by `dome` at `at` reports, shaped as the RaycastResult sightCast's callers read: its normal faces
-- back in at the one who cast it.
function domes.HitOf(dome: TDome, at: vector, distance: number): RaycastResult
	local part = dome.Part
	if not part then
		if not standIn then
			local made = Instance.new("Part")
			made.Name = "Dome"
			made.Material = Enum.Material.ForceField
			made.Color = Color3.fromRGB(90, 220, 255)
			standIn = made
		end
		part = standIn
	end
	local hit = {
		Instance = part,
		Position = at,
		Normal = vector.normalize(dome.Center - at),
		Material = Enum.Material.ForceField,
		Distance = distance,
	}

	return hit :: any
end

return domes
