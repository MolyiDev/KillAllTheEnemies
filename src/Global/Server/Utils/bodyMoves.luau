-- Standing players by another one (the console's `bring` and `goto`): each on a clear spot of floor round them, and
-- where there is none, exactly where they stand, which a body is known to fit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)

local bodyMoves = {}

-- How far off they are stood, in studs, and the room kept past them to the nearest wall.
local SPREAD = 5
local WALL_ROOM = 1.5
local PLACES_ROUND = 8
-- Down from a root to the floor under it and a little past; a spot's floor may be this much over or under theirs.
local FLOOR_CAST = Vector3.new(0, -7, 0)
local MAX_STEP = 1

local function rootOf(player: Player): BasePart?
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity then return nil end
	local health = World:get(characterEntity, Components.CurrentHealth)
	if health and health <= 0 then return nil end

	return World:get(characterEntity, Components.HumanoidRootPart)
end

-- Everything but the players' bodies.
local function castParams(): RaycastParams
	local bodies = {}
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(bodies, player.Character) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = bodies

	return params
end

-- Place `index` round `at`, whose floor is at `floorY`; `at` itself with something in the way or no floor level with it.
local function spotRound(at: Vector3, floorY: number, index: number, params: RaycastParams): Vector3
	local angle = math.pi * 2 * (index - 1) / PLACES_ROUND
	local heading = Vector3.new(math.sin(angle), 0, math.cos(angle))
	if Workspace:Raycast(at, heading * (SPREAD + WALL_ROOM), params) then return at end

	local spot = at + heading * SPREAD
	local floor = Workspace:Raycast(spot, FLOOR_CAST, params)
	if not floor or math.abs(floor.Position.Y - floorY) > MAX_STEP then return at end

	return spot + Vector3.new(0, floor.Position.Y - floorY, 0)
end

-- Stands each of `movers` round `host`, facing as the host does. Returns who was moved, and why when that is nobody.
function bodyMoves.Gather(movers: { Player }, host: Player): ({ Player }, string?)
	local hostRoot = rootOf(host)
	if not hostRoot then return {}, `{host.DisplayName} is not standing anywhere right now.` end

	local at = hostRoot.CFrame
	local params = castParams()
	local floor = Workspace:Raycast(at.Position, FLOOR_CAST, params)
	local moved = {}
	for _, player in movers do
		local root = rootOf(player)
		-- Held where it is: a pad's seat, a pod, a scene. Whoever holds it would fight the move.
		if not root or root.Anchored then continue end
		-- With no floor under the host (a jump), where they are is all that is known to fit.
		local spot = if floor then spotRound(at.Position, floor.Position.Y, #moved + 1, params) else at.Position
		root.CFrame = CFrame.new(spot) * at.Rotation
		root.AssemblyLinearVelocity = Vector3.zero
		table.insert(moved, player)
	end
	if #moved == 0 then return moved, "They can't be moved right now: down, or held in place." end

	return moved, nil
end

return bodyMoves
