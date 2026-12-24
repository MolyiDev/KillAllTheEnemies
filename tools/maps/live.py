"""What only a playtest shows of a map, on the one running in the Game place's Studio (it starts and stops none; check
get_studio_state first, and that no copy of the map stands in Workspace: its SpawnLocation takes the player):

    python3 tools/maps/live.py walk "-52,86 -52,146 -52,86"     on foot between points (x,z), every one reached or not
    python3 tools/maps/live.py jump [seconds]                    jumps at walls all over the map: any spot stood on that
                                                                 no enemy's floor is near
`walk` is for the first seconds of a run: once the horde is there it says "fought on the way" and proves nothing.
A stair or a way up is WALKED, never teleported to: a wall across it shut both decks for a round, with every test passed."""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from studio_mcp import PLACES, Studio

# The work runs in a thread of its own and is asked for after: a Client answer that waits long is lost.
BODY = """
shared.__live = { Lines = {}, IsDone = false }
local say = function(text) table.insert(shared.__live.Lines, text) end
local player = game:GetService("Players").LocalPlayer
local function body()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and not root.Anchored then return root, humanoid end
	return nil, nil
end
task.spawn(function()
	local ok, problem = pcall(function()
%s
	end)
	if not ok then say("ERROR " .. tostring(problem)) end
	shared.__live.IsDone = true
end)
return true"""

WALK = """
		for _, goal in { %s } do
			local from, isThere = os.clock(), false
			local at
			-- Killed or held by a crowd on the way is the fight's doing, not the map's.
			local who, isFought = player.Character, false
			while os.clock() - from < 25 and not isThere do
				local root, humanoid = body()
				if not root or player.Character ~= who or humanoid.Health < humanoid.MaxHealth then isFought = true end
				if root then
					at = root.Position
					humanoid:MoveTo(Vector3.new(goal[1], at.Y, goal[2]))
					isThere = (at - Vector3.new(goal[1], at.Y, goal[2])).Magnitude < 4
				end
				task.wait(0.1)
			end
			say(("%%s %%d,%%d: at %%s after %%.0f s"):format(if isThere then "reached" elseif isFought then "fought on the way to" else "NOT REACHED", goal[1], goal[2], tostring(at and at // 1), os.clock() - from))
		end"""

JUMP = """
		local ArenaCore = require(game:GetService("ReplicatedStorage").Shared.Core.ArenaCore)
		if not ArenaCore.Nav then ArenaCore.Bake(ArenaCore.RestAfter(function() return 0.02 end), false) end
		local nav = ArenaCore.Nav
		local random = Random.new(5)
		local edges = {}
		for cell = 0, nav.Width * nav.Depth - 1 do
			local layers = buffer.readu8(nav.CellLayerCount, cell)
			if layers == 0 then continue end
			-- The lowest: a cave's wall has a top under the roof, which nobody gets to.
			local node = buffer.readu32(nav.CellFirstNode, cell * 4) + layers - 1
			local wayX, wayZ = 0, 0
			for d = 1, 4 do
				if ArenaCore.Link(nav, node, d) >= 0 then continue end
				wayX += ArenaCore.DX[d]
				wayZ += ArenaCore.DZ[d]
			end
			if wayX == 0 and wayZ == 0 then continue end
			local x, z = ArenaCore.NodeXZ(nav, node)
			table.insert(edges, { x, ArenaCore.NodeHeight(nav, node), z, wayX, wayZ })
		end
		local function isNearFloor(at: Vector3): boolean
			local cx = math.round((at.X - nav.OriginX) / 2)
			local cz = math.round((at.Z - nav.OriginZ) / 2)
			for x = math.max(cx - 2, 0), math.min(cx + 2, nav.Width - 1) do
				for z = math.max(cz - 2, 0), math.min(cz + 2, nav.Depth - 1) do
					local cell = z * nav.Width + x
					local first = buffer.readu32(nav.CellFirstNode, cell * 4)
					for i = 0, buffer.readu8(nav.CellLayerCount, cell) - 1 do
						local over = at.Y - 3 - buffer.readf32(nav.NodeHeight, (first + i) * 4)
						if over > -1.6 and over < 5.5 then return true end
					end
				end
			end
			return false
		end
		local from, tries, odd = os.clock(), 0, {}
		while os.clock() - from < %d do
			local root = body()
			if not root then
				task.wait(0.3)
				continue
			end
			local edge = edges[random:NextInteger(1, #edges)]
			root.CFrame = CFrame.new(edge[1] - edge[4] * 2, edge[2] + 3.2, edge[3] - edge[5] * 2)
			tries += 1
			local start = os.clock()
			while os.clock() - start < 2.2 do
				local here, humanoid = body()
				if not here then break end
				humanoid:Move(Vector3.new(edge[4] + random:NextNumber(-0.7, 0.7), 0, edge[5] + random:NextNumber(-0.7, 0.7)))
				humanoid.Jump = true
				task.wait(0.05)
				local isStood = humanoid.FloorMaterial ~= Enum.Material.Air and math.abs(here.AssemblyLinearVelocity.Y) < 1
				if isStood and not isNearFloor(here.Position) then odd[tostring(here.Position // 1)] = true end
			end
		end
		say(`{tries} jumps at {#edges} edges`)
		for at in odd do
			say("OUT OF REACH, stood at " .. at)
		end"""


def main(argv):
    if argv[:1] == ["walk"] and len(argv) == 2:
        work = WALK % ", ".join("{ %s }" % point for point in argv[1].split())
    elif argv[:1] == ["jump"]:
        work = JUMP % int(argv[1] if len(argv) > 1 else 120)
    else:
        raise SystemExit(__doc__)
    studio = Studio(PLACES["game"])
    if studio.mode() == "Edit":
        raise SystemExit("no playtest is running in the Game place's Studio")
    if studio.luau('return workspace:FindFirstChild("Arena") == nil', "Server"):
        raise SystemExit("no Workspace.Arena yet: the match has not placed its map")
    stray = studio.luau("""for _, model in workspace:GetChildren() do
	if model.Name ~= "Arena" and model:IsA("Model") and model:FindFirstChildWhichIsA("SpawnLocation", true) then return model.Name end
end""", "Server")
    if stray:
        raise SystemExit(f"Workspace.{stray} has a SpawnLocation of its own: players land there, not on the map")
    studio.luau(BODY % work, "Client")
    while True:
        if studio.mode() == "Edit":
            raise SystemExit("the playtest was stopped before it was done")
        if studio.luau("return shared.__live.IsDone", "Client"):
            break
        time.sleep(2)
    lines = studio.luau("return shared.__live.Lines", "Client") or []
    studio.close()
    print("\n".join(lines))
    sys.exit(1 if any(line.startswith(("NOT", "OUT", "ERROR")) for line in lines) else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
