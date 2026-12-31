-- Everywhere a player can get to on foot in the lobby or the AFK world, and whether any of it is outside (Maps.md 16).
-- Run through tools/lobby/escape.py, in Edit. A flood from the spawns: from every spot, a jump straight up, then flat
-- on for as far as a running jump carries, then down onto whatever is under it. That is more than a real jump does, so
-- what this cannot reach a player cannot either; what it can is worth a look. The walls that only bodies meet
-- (Blockers) have their CanQuery turned on while it runs, and back after.
local Workspace = game:GetService("Workspace")

local STEP = 2
-- StarterPlayer.CharacterJumpHeight 7.2, and the last of a ledge a Humanoid steps up. escape.py --climb sets it to 150: a
-- player hops up a bare wall (2026-12-29, the LEADERBOARDS' corner), so only that proves a place shut.
local JUMP = 8
local RUNGS = 6 -- how far apart the heights are that it sets off sideways from
local REACH = 18 -- 33 studs a second for the 0.54 s a jump lasts
local BODY = Vector3.new(1, 3.6, 1)
local DEEP = 400
local CAP = 120000 -- more spots than this is an error, never a shorter answer
local WAYS = {}
for way = 1, 16 do
	local angle = way / 16 * 2 * math.pi
	WAYS[way] = Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local lobby = (Workspace :: any).Lobby
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { Workspace }
params.RespectCanCollide = true

local turned = {}
for _, part in lobby:GetDescendants() do
	if part:IsA("BasePart") and part.CanCollide and not part.CanQuery then
		part.CanQuery = true
		table.insert(turned, part)
	end
end

-- What has been stood on, and which drops have been made, by place; the spots in the order found; the drops with no floor.
local stood, dropped, order, falls = {}, {}, {}, {}
local function add(x: number, y: number, z: number, from: number, on: string)
	local key = `{x},{z},{math.round(y)}`
	if stood[key] then return end
	if #order >= CAP then error(`more than {CAP} spots: raise CAP`) end
	stood[key] = true
	table.insert(order, { x, y, z, from, on })
end

local lift = Vector3.new(0, BODY.Y / 2 + 0.2, 0)
local function drop(x: number, y: number, z: number, from: number)
	local hit = Workspace:Blockcast(CFrame.new(Vector3.new(x, y, z) + lift), BODY, Vector3.new(0, -DEEP, 0), params)
	if hit then
		local feet = y + 0.2 - hit.Distance
		add(x, feet, z, from, `{(hit.Instance.Parent :: any).Name}/{hit.Instance.Name}`)
	else
		table.insert(falls, { x, y, z, from })
	end
end

-- Nothing overhead: under the sky, where a lid or a ceiling should be.
local function isOpen(spot: { any }): boolean
	return Workspace:Raycast(Vector3.new(spot[1], spot[2] + 1, spot[3]), Vector3.new(0, 1000, 0), params) == nil
end

local lines = {}
local ok, why = pcall(function()
	for _, spawn in Workspace:GetDescendants() do
		if spawn:IsA("SpawnLocation") then
			local at = spawn.Position
			drop(math.round(at.X / STEP) * STEP, at.Y + 4, math.round(at.Z / STEP) * STEP, 0)
		end
	end
	if #order == 0 then error("no SpawnLocation with a floor under it: nothing was checked") end
	local at, clock = 1, os.clock()
	while at <= #order do
		local x, y, z = order[at][1], order[at][2], order[at][3]
		local roof = Workspace:Blockcast(CFrame.new(Vector3.new(x, y, z) + lift), BODY, Vector3.new(0, JUMP, 0), params)
		local up = y + (if roof then roof.Distance else JUMP)
		-- Low (walking off, under a lintel), at the top of the jump, and between when it climbs.
		local heights = { y + 0.6, up }
		if JUMP > RUNGS * 2 then
			for height = y + RUNGS, up - 2, RUNGS do
				table.insert(heights, height)
			end
		end
		for _, height in heights do
			local body = CFrame.new(Vector3.new(x, height, z) + lift)
			local reach = if height > y + 1 then REACH else STEP * 2
			for _, flat in WAYS do
				local wall = Workspace:Blockcast(body, BODY, flat * (REACH + 1), params)
				local lastX, lastZ
				for away = STEP, if wall then math.min(wall.Distance, reach) else reach, STEP do
					local toX = math.round((x + flat.X * away) / STEP) * STEP
					local toZ = math.round((z + flat.Z * away) / STEP) * STEP
					if toX == lastX and toZ == lastZ then continue end
					lastX, lastZ = toX, toZ
					local key = `{toX},{toZ},{math.round(height)}`
					if dropped[key] then continue end
					-- Snapped to the grid it may stand past the wall it stopped at.
					local over = Vector3.new(toX - x, 0, toZ - z)
					if Workspace:Blockcast(body, BODY, over, params) then continue end
					dropped[key] = true
					drop(toX, height, toZ, at)
				end
			end
		end
		at += 1
		if os.clock() - clock > 0.2 then
			task.wait()
			clock = os.clock()
		end
	end
	for _, spot in order do
		local on = spot[5]:gsub(" ", "_")
		local sky = if isOpen(spot) then 1 else 0
		table.insert(lines, string.format("%d %.1f %d %d %s %d", spot[1], spot[2], spot[3], spot[4], on, sky))
	end
end)
for _, part in turned do
	part.CanQuery = false
end
if not ok then error(why) end
_G.escape = table.concat(lines, "\n")
local gone = {}
for _, fall in falls do
	table.insert(gone, string.format("%d %.1f %d %d", fall[1], fall[2], fall[3], fall[4]))
end
_G.escapeFalls = table.concat(gone, "\n")
return { #order, #falls, #_G.escape, #_G.escapeFalls }
