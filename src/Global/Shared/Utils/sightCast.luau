-- The raycast for anything that stands for sight: aim, shots, line of sight, and where an effect lands. It passes
-- through every part nobody can see (Transparency 1: the Blockers and Caps players collide with, trunk boxes, emitter
-- holders, invisible water, spawn pads), so nothing is aimed at, hit or landed on in thin air. Every such ray goes
-- through here; a raw Workspace:Raycast at the arena finds the invisible walls. A ray from inside a dome stops on its
-- wall (domes).
local Workspace = game:GetService("Workspace")
local domes = require(script.Parent.domes)

-- A ray that starts inside a part does not hit it, so an invisible part is passed by casting again from just inside.
local STEP_IN = 0.01
-- A ray across the map can cross a cap over every roof and tree it passes.
local MAX_PASSES = 16

local arenaParams = RaycastParams.new()
arenaParams.FilterType = Enum.RaycastFilterType.Include
local paramsArena: Instance? = nil

local function getArenaParams(): RaycastParams?
	local arena = Workspace:FindFirstChild("Arena")
	if arena ~= paramsArena then
		paramsArena = arena
		arenaParams.FilterDescendantsInstances = if arena then { arena } else {}
	end

	return if arena then arenaParams else nil
end

-- The first visible part along `direction` (its full length) and how far from `origin` it is, or nil and the full
-- length. `params` defaults to Workspace.Arena; with no arena only a dome is in the way.
local function sightCast(origin: Vector3, direction: Vector3, params: RaycastParams?): (RaycastResult?, number)
	local length = direction.Magnitude
	if length == 0 then return nil, length end
	local unit = direction / length
	local domeDistance, dome = domes.Exit(origin, unit, length)
	local reach = domeDistance or length
	local castParams = params or getArenaParams()

	local travelled = 0
	if castParams then
		for _ = 1, MAX_PASSES do
			local result = Workspace:Raycast(origin + unit * travelled, unit * (reach - travelled), castParams)
			if not result then break end
			if result.Instance.Transparency < 1 then return result, travelled + result.Distance end
			travelled += result.Distance + STEP_IN
			if travelled >= reach then break end
		end
	end

	if dome and domeDistance then return domes.HitOf(dome, origin + unit * domeDistance, domeDistance), domeDistance end
	return nil, length
end

return sightCast
