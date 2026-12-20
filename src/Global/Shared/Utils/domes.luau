-- The domes standing in the arena (the upgrade pod's): half a ball on the floor that no monster walks into and whose
-- inside is out of the fight both ways. A sight ray from inside stops on its wall (sightCast), so no shot or ability
-- aimed from inside reaches past it; a blow from inside lands on no body outside (EnemiesService); nothing hurts a
-- player inside (CharacterService); monsters still target players inside and punch its wall (enemiesUpdate). Each side
-- keeps its own list from what it already knows of the dome's owner; nothing here is sent.
-- An OPEN dome (a chest's ward, ChestsService.Ward) is only the last two: no monster walks in and nothing hurts a player
-- inside, but shots, abilities and blows cross it both ways. Around, Exit, Clip and NearOutside see sealed domes only;
-- Shelter sees both.
local domes = {}

export type TDome = {
	-- Its middle, on the floor.
	Center: vector,
	Radius: number,
	-- What a sight ray stopped on it hits (a client's drawn shell); a plain stand-in where nothing is drawn.
	Part: BasePart?,
	-- Whether shots and blows cross it (a ward), or it is sealed.
	IsOpen: boolean,
}

local standing: { [any]: TDome } = {}
local count = 0
local standIn: BasePart? = nil

-- Stands a dome (or moves one) under `key`, its owner's: `center` on the floor, `radius` studs, open to shots and
-- blows with `isOpen` (a ward).
function domes.Set(key: any, center: vector, radius: number, part: BasePart?, isOpen: boolean?)
	if not standing[key] then
		count += 1
	end
	standing[key] = { Center = center, Radius = radius, Part = part, IsOpen = isOpen == true }
end

function domes.Clear(key: any)
	if not standing[key] then return end
	standing[key] = nil
	count -= 1
end

function domes.IsAny(): boolean
	return count > 0
end

-- The sealed dome `point` is inside, if any: what stops a shot or a blow.
function domes.Around(point: vector): TDome?
	if count == 0 then return nil end
	for _, dome in standing do
		if dome.IsOpen then continue end
		local offset = point - dome.Center
		if vector.dot(offset, offset) < dome.Radius * dome.Radius then return dome end
	end

	return nil
end

-- The dome `point` is inside, sealed or open, if any: what keeps monsters off a player and every blow from them.
function domes.Shelter(point: vector): TDome?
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

-- The dome `point` stands just outside of (within `reach` flat studs past its wall, and `height` up or down of its
-- floor), if any. Used to ripple a dome when a melee blow strikes its outer wall.
function domes.NearOutside(point: vector, reach: number, height: number): TDome?
	if count == 0 then return nil end
	for _, dome in standing do
		if dome.IsOpen or math.abs(point.y - dome.Center.y) > height then continue end
		local dx, dz = point.x - dome.Center.x, point.z - dome.Center.z
		local distSq = dx * dx + dz * dz
		local inner = math.max(dome.Radius - 1, 0)
		local outer = dome.Radius + reach
		if distSq >= inner * inner and distSq <= outer * outer then return dome end
	end

	return nil
end

-- Where a ray from `origin` along `unit` leaves `dome`, if within `length`: its distance (0 if `origin` is already past
-- `dome`'s skin, e.g. a sheltered player's head near the curve).
function domes.ExitOf(dome: TDome, origin: vector, unit: vector, length: number): number?
	local offset = origin - dome.Center
	local distSq = vector.dot(offset, offset)
	local radiusSq = dome.Radius * dome.Radius
	if distSq >= radiusSq then return 0 end
	local along = vector.dot(offset, unit)
	-- Inside, so the far root is the one ahead.
	local distance = -along + math.sqrt(along * along - distSq + radiusSq)
	if distance >= length then return nil end

	return distance
end

-- Where a ray from `origin` along `unit` leaves the dome it starts in, if within `length`: its distance and the dome.
function domes.Exit(origin: vector, unit: vector, length: number): (number?, TDome?)
	local dome = domes.Around(origin)
	if not dome then return nil, nil end
	local distance = domes.ExitOf(dome, origin, unit, length)
	if not distance then return nil, nil end

	return distance, dome
end

-- Keeps `to` inside `dome` along the line from `from` (which stands inside `dome`, or near its wall), pulled `inset`
-- studs back from the skin. Returns the point and whether `to` was past the wall.
function domes.ClipTo(dome: TDome, from: vector, to: vector, inset: number?): (vector, boolean)
	if domes.Holds(dome, to) then return to, false end
	local offset = to - from
	local length = vector.magnitude(offset)
	local pull = inset or 0
	if length < 1e-4 then
		local out = from - dome.Center
		local r = vector.magnitude(out)
		local reach = math.max(dome.Radius - pull, 0)
		return if r > reach and r > 1e-4 then dome.Center + out * (reach / r) else from, true
	end
	local unit = offset / length
	local distance = domes.ExitOf(dome, from, unit, length)
	if not distance then return to, false end
	return from + unit * math.max(distance - pull, 0), true
end

-- Keeps `to` inside whichever dome holds `from` (if any), pulled `inset` studs back from the skin.
function domes.Clip(from: vector, to: vector, inset: number?): (vector, boolean, TDome?)
	local dome = domes.Around(from)
	if not dome then return to, false, nil end
	local clipped, wasClipped = domes.ClipTo(dome, from, to, inset)
	return clipped, wasClipped, if wasClipped then dome else nil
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
