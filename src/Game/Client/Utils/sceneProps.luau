-- What this client stands in the world outside Workspace.Arena that a scene camera fades out of its way
-- (Utils/clearView): a chest for sale and its stream of light. Each is an upright column, its holder's parts, decals,
-- beams and emitters faded together.
local sceneProps = {}

export type TProp = {
	-- Its column: the foot on the floor, how far round it reaches and how tall it stands.
	Feet: Vector3,
	Radius: number,
	Tall: number,
}

local props: { [Instance]: TProp } = {}

-- `holder` stands at `feet`, `radius` round and `tall` high, until it is removed (its owner does so as it destroys it).
function sceneProps.Add(holder: Instance, feet: Vector3, radius: number, tall: number)
	props[holder] = { Feet = feet, Radius = radius, Tall = tall }
end

function sceneProps.Remove(holder: Instance)
	props[holder] = nil
end

-- Every prop standing, by holder: read, never written.
function sceneProps.All(): { [Instance]: TProp }
	return props
end

return sceneProps
