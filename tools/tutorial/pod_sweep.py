"""The tutorial's one pod tried from all over the dig: where it would land for a commander at every walkable floor
(TutorialService/PodSpot) and every camera of the scene there (StationController/Boarding's shots through Eyes), on the
real map in Studio's Edit (a copy in a WorldModel under CoreGui, taken away after: nothing of the place is touched).
What a lens sees is asked of the map's own shapes, its scenery (CanQuery off in the game) made queryable beside the copy,
never of Eyes.

    python3 tools/tutorial/pod_sweep.py [scenes, 400 by default] [--src=<folder>]

`--src`: Eyes, Curve, Boarding and Escape read from there in place of src (a copy kept from before a change).

Prints: floors tried, places found by pass (PodSpot.Find), how far off they stand, those with ground or rock through
their foot; for each shot how many eyes had something seen between them and the pod (`blocked`), how many frames had 3 or
more of 10 lines through their middle stopped right before the lens (`filled`) and how many scenes had either (`scenes`,
`spoiled` of them all); for scene 13 how many falls of the T-Rex have his eyes hidden from its lens (`before`: the shot
as it was laid out; `buried`: his skull in the rock; `unseen`: neither eye seen for part of it), some of his skull's
outline (`outline`), or its frame `filled`. Run it after changing PodSpot, Eyes, Boarding's shots, the map or the field.
The field's crystals are read from a tutorial playtest's client when one runs, and kept in pod_sweep_crystals.json for
when none does."""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from studio_mcp import Studio  # noqa: E402

GAME = 113327793187086
KEPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pod_sweep_crystals.json")
STATION = os.path.join(ROOT, "src/Game/Client/Controllers/StationController/Boarding.luau")
READ = """
local arena = workspace:FindFirstChild("Arena")
local field = arena and arena:FindFirstChild("TutorialField")
local out, count = {}, 0
local function short(...)
	local list = { ... }
	for i, number in list do list[i] = math.round(number * 1e4) / 1e4 end
	return list
end
for _, model in (if field then field:GetChildren() else {}) do
	if not model:IsA("Model") or not string.find(model.Name, "MeteorCrystal") then continue end
	count += 1
	if count <= @FROM@ or count > @FROM@ + @SLICE@ then continue end
	local at, size = model:GetBoundingBox()
	-- Its prisms and rock as they stand: a prism leans out far past its cluster's middle.
	local pieces = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("MeshPart") or not part.CanQuery or part.Transparency >= 1 then continue end
		table.insert(pieces, { part.MeshId, short(part.CFrame:GetComponents()), short(part.Size.X, part.Size.Y, part.Size.Z) })
	end
	table.insert(out, { at.X, at.Y - size.Y / 2, at.Z, math.max(size.X, size.Y, size.Z) / 9.8, size.X, size.Y, size.Z, pieces })
end
return out
"""
PRELUDE = """
local SSS, RS = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
local HttpService, Lighting = game:GetService("HttpService"), game:GetService("Lighting")
local CRYSTALS = HttpService:JSONDecode([=[@CRYSTALS@]=])
local SCENES = @SCENES@
local UP = Vector3.yAxis
local world = Instance.new("WorldModel")
local arena = game:GetService("ServerStorage").Maps.FossilDig:Clone()
-- As arenaMap places it.
for _, name in { "Backdrop", "Stall" } do
	local out = arena:FindFirstChild(name)
	if out then out:Destroy() end
end
arena.Parent = world
-- The scenery no ray of the game's meets, for the sweep's own rays.
local truth = Instance.new("Folder")
truth.Name = "Scenery"
for _, part in arena:GetDescendants() do
	if not part:IsA("BasePart") or part.CanQuery or part.Transparency >= 1 or part:IsA("MeshPart") then continue end
	local copy = part:Clone()
	copy.CanQuery, copy.Name = true, part.Parent.Name
	copy.Parent = truth
end
truth.Parent = world
local meshes = {}
for _, part in RS.Models.Events:GetDescendants() do
	if part:IsA("MeshPart") then meshes[part.MeshId] = part end
end
local PodCore = require(RS.Shared.Core.PodCore)
local TutorialCore = require(RS.Shared.Core.TutorialCore)
local rocks = {}
local field = Instance.new("Folder")
field.Name = "TutorialField"
for i, c in CRYSTALS do
	rocks[i] = { At = vector.create(c[1], c[2], c[3]), Reach = TutorialCore.CRYSTAL_FOOT * c[4] }
	for _, piece in c[8] or {} do
		local part = (meshes[piece[1]] or error("no mesh " .. piece[1])):Clone()
		part:ClearAllChildren()
		part.Anchored, part.CanCollide, part.CanQuery = true, false, true
		part.Size, part.CFrame = Vector3.new(unpack(piece[3])), CFrame.new(unpack(piece[2]))
		part.Parent = field
	end
	if c[8] then continue end
	local post = Instance.new("Part")
	post.Anchored, post.CanCollide = true, false
	post.Size = Vector3.new(c[5] * 0.7, c[6], c[7] * 0.7)
	post.CFrame = CFrame.new(c[1], c[2] + c[6] / 2, c[3])
	post.Parent = field
end
field.Parent = arena
world.Parent = game:GetService("CoreGui")
-- Copies: a module required before keeps its old source.
local PodSpot = require(SSS.Server.Services.TutorialService.PodSpot:Clone())
local function fromSource(source)
	local module = Instance.new("ModuleScript")
	module.Source = HttpService:JSONDecode(source)
	return require(module)
end
local Eyes = fromSource([==[@EYES@]==])
local Curve = fromSource([==[@CURVE@]==])
local dropPodShow = { Tune = { @LIFT@ } }
local podClips = require(RS.GlobalShared.Utils.podClips)
local ease, span = Curve.Ease, Curve.Span
local Boarding, Escape, Remains = {}, {}, {}
local BossesCore = require(RS.Shared.Core.BossesCore)
"""
SWEEP = """
local ok, result = pcall(function()
local G = PodSpot.Ground(world, arena, rocks, nil)
local STEP = 6
local floors, queue, seen = {}, { { 0, 0, arena.SpawnLocation.Position.Y } }, { ["0,0"] = true }
local spawn = arena.SpawnLocation.Position
local function inRock(x, z)
	for _, r in rocks do if (r.At.x - x) ^ 2 + (r.At.z - z) ^ 2 < (r.Reach + 1) ^ 2 then return true end end
	return false
end
while #queue > 0 do
	local q = table.remove(queue)
	local x, z = spawn.X + q[1] * STEP, spawn.Z + q[2] * STEP
	if not inRock(x, z) then table.insert(floors, Vector3.new(x, q[3], z)) end
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local key = (q[1] + d[1]) .. "," .. (q[2] + d[2])
		if seen[key] or world:Raycast(Vector3.new(x, q[3] + 2.2, z), Vector3.new(d[1] * STEP, 0, d[2] * STEP), G.Solid) then continue end
		local was, good = q[3], true
		for i = 1, 3 do
			local f = PodSpot.FloorAt(G, x + d[1] * STEP * i / 3, was + 3, z + d[2] * STEP * i / 3)
			if not f or f - was > 1.8 or was - f > 7 then good = false break end
			was = f
		end
		if good then seen[key] = true table.insert(queue, { q[1] + d[1], q[2] + d[2], was }) end
	end
end
local out = { floors = #floors, places = 0, none = 0, sunk = 0, worst = 0, pass = {}, off = {}, eyes = {}, spoiled = 0, what = {} }
for i, feet in floors do
	for k = 0, 3 do
		local a = k * math.pi / 2 + i
		local frame, pass = PodSpot.Find(G, feet, Vector3.new(math.cos(a), 0, math.sin(a)), nil)
		if not frame then out.none += 1 continue end
		out.places += 1
		out.pass[tostring(pass)] = (out.pass[tostring(pass)] or 0) + 1
		local away = tostring(math.floor(((frame.Position - feet) * Vector3.new(1, 0, 1)).Magnitude / 10) * 10)
		out.off[away] = (out.off[away] or 0) + 1
		local top = -99
		for x = -5, 5, 2.5 do for z = -7.5, 5, 2.5 do
			-- Past the hull, the ramp's own strip alone.
			if z < -5 and math.abs(x) > 2.5 then continue end
			local at = frame * Vector3.new(x, 0, z)
			local f = PodSpot.FloorAt(G, at.X, frame.Y + 8, at.Z)
			if f then top = math.max(top, f - frame.Y) end
		end end
		if top > 0.3 then out.sunk += 1 end
		out.worst = math.max(out.worst, top)
	end
	if i % 40 == 0 then task.wait() end
end
local on = Eyes.On(world, arena)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { arena, truth }
-- Whether the middle of a lens' frame is filled from right before it.
local function isFilled(eye, look)
	local lens, near, count = CFrame.lookAt(eye, look), math.min((look - eye).Magnitude * 0.4, 9), 0
	for _, y in { 0.28, -0.05 } do for x = -0.5, 0.5, 0.25 do
		local from, way = eye, lens:VectorToWorldSpace(Vector3.new(x, y, -1)) * near
		for _ = 1, 10 do
			local hit = world:Raycast(from, way, params)
			if not hit then break end
			if hit.Instance.Transparency < 1 then count += 1 break end
			way -= way.Unit * math.min(hit.Distance + 0.02, way.Magnitude - 0.001)
			from = hit.Position + way.Unit * 0.02
		end
	end end
	return count >= 3
end
local function isBlocked(eye, look, short)
	local way = eye - look
	short = short or 2.5
	if way.Magnitude < short + 0.5 then return false end
	local from, left, unit = look + way.Unit * short, way.Magnitude - short, way.Unit
	for _ = 1, 10 do
		local hit = world:Raycast(from, unit * left, params)
		if not hit then return false end
		if hit.Instance.Transparency < 1 then return true, hit end
		left -= hit.Distance + 0.02
		from = hit.Position + unit * 0.02
	end
	return false
end
-- Both ways: a ray that starts in a part does not meet it.
local function isHidden(lens, point)
	if isBlocked(lens, point, 0) then return true end
	return (isBlocked(point, lens, 0))
end
local random = Random.new(5)
for n = 1, SCENES do
	local feet = floors[random:NextInteger(1, #floors)]
	local a = random:NextNumber(0, 2 * math.pi)
	-- His remains where he fell before them, as in the story: 27 studs off, facing them.
	local fell = feet + Vector3.new(math.sin(a), 0, math.cos(a)) * 27
	local fellY = PodSpot.FloorAt(G, fell.X, feet.Y + 6, fell.Z) or feet.Y
	fell = Vector3.new(fell.X, fellY, fell.Z)
	local stage = CFrame.lookAt(fell, fell - (feet - fell) * Vector3.new(1, 0, 1))
	local ground = PodSpot.Ground(world, arena, rocks, stage)
	-- Their look: at him as the Cannon's scene hands back, or anywhere.
	local look = if n % 2 == 0 then fell - feet else Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
	local pod = PodSpot.Find(ground, feet, look, nil)
	if not pod then continue end
	local on = Eyes.On(world, arena, nil, { Boarding.HeapBox(stage * BossesCore.HEAP_ROOT:Inverse()) })
	local walls = Eyes.On(world, arena)
	local started = os.clock()
	local shots = Boarding.Shots(on, pod, nil)
	local bad = false
	local faults = {}
	local function fault(row, kind)
		bad = true
		if not faults[kind] then faults[kind] = true row.scenes += 1 end
	end
	local function count(kind, eye, look, isRun, at)
		local row = out.eyes[kind] or { of = 0, blocked = 0, filled = 0, scenes = 0 }
		out.eyes[kind] = row
		row.of += 1
		local blocked, hit = isBlocked(eye, look)
		local heaped = not blocked and not isRun and Eyes.IsBlocked(on, look, eye)
		if isFilled(eye, at or look) then row.filled += 1 fault(row, kind) end
		if not blocked and not heaped then return end
		row.blocked += 1
		fault(row, kind)
		-- What it was, and how far before the lens.
		if #out.what < 30 then
			table.insert(out.what, string.format("%d %s: %s %.1f off", n, kind, if heaped then "HEAP" else hit.Instance.Parent.Name, if heaped then 0 else (hit.Position - eye).Magnitude))
		end
	end
	local goal = pod * Vector3.new(0, 3, PodCore.FOOT.Z - 7.4)
	local view = if Boarding.RunView then Boarding.RunView(on, walls, pod, shots.Door.Side, feet + UP * 3, { goal }) else { Side = 1, Rise = 0 }
	out.planned = math.max(out.planned or 0, os.clock() - started)
	local seat = view.Side .. " " .. view.Rise
	out.views = out.views or {}
	out.views[seat] = (out.views[seat] or 0) + 1
	for i = 0, 10 do
		local pivot = (feet + UP * 3):Lerp(goal, i / 10) + UP * 0.5
		local to = (pod.Position - pivot) * Vector3.new(1, 0, 1)
		local eye = pivot + CFrame.Angles(0, math.atan2(-to.X, -to.Z), 0) * Vector3.new(-shots.Door.Side * view.Side * 3.6, 2.2 + 0.12 * i, 10.5)
		if Eyes.IsIn(on, eye) or (Eyes.Clear(on, eye, pivot + UP, 1.6) - pivot).Magnitude < 8 then eye += UP * 5.5 else eye += UP * 5.5 * view.Rise end
		local clear = Eyes.Clear(walls, eye, pivot + UP, 1.6)
		if (clear - pivot).Magnitude < 5 then out.near = (out.near or 0) + 1 end
		if Eyes.IsIn(on, clear) then out.runInHeap = (out.runInHeap or 0) + 1 end
		if (clear - eye).Magnitude > 0.5 then out.broughtIn = (out.broughtIn or 0) + 1 end
		count("run", clear, pivot + UP, true, pod.Position + UP * 4.2)
	end
	local T = Boarding.T
	for i = 0, 60 do
		local t = i / 60 * (T.BLAST + 3)
		local eye, look = Boarding.View(shots, t)
		local kind = if t < T.DOME then "door" elseif t < T.LIFT then "dome" else "lift"
		count(kind, eye, look)
	end
	if bad then out.spoiled += 1 end
	if n % 20 == 0 then task.wait() end
end
-- Scene 13: his skull wherever he can fall (27 studs off the commander on floor open 7 round, facing them), and beside a
-- pod for a jump: the lens as it stood before it was planned, and as it is.
out.skull = { unseen = 0, moved = 0, falls = 0, before = 0, after = 0, buried = 0, afterBuried = 0, jumps = 0, jumpBefore = 0, jumpAfter = 0, outline = 0, filled = 0, seconds = 0, worstSeconds = 0 }
local function look(stage)
	local skull, eyes = Escape.SkullOf(stage)
	local wasSkull, wasHead = skull, (eyes[1] + eyes[2]) / 2
	local head = (eyes[1] + eyes[2]) / 2
	local buried = #world:GetPartBoundsInRadius(head, 1.2) > 0
	local started = os.clock()
	local planned = Escape.SkullPlan(on, stage, false)
	local wasEyes = eyes
	if not planned then
		out.skull.moved += 1
		local lies, open = Escape.LieOpen(on, stage)
		if lies then
			skull, eyes = Escape.SkullOf(lies)
			planned = open
		else
			planned = Escape.SkullPlan(on, stage, true)
		end
	end
	local shot, plan = planned.Shot, planned.Plan
	local took = os.clock() - started
	out.skull.seconds += took
	out.skull.worstSeconds = math.max(out.skull.worstSeconds, took)
	local isOutline, isFull = false, false
	local was, now, clear = false, false, 0
	for i = 0, 6 do
		local u = i / 6
		local face = (wasSkull.ZVector * Vector3.new(1, 0, 1)).Unit
		local old = head + face * (9 - u * 2.5) + face:Cross(UP) * (6 - u * 2) + UP * (2.4 - u * 0.8)
		local new = Eyes.At(plan, shot, u)
		for _, eye in wasEyes do
			if isBlocked(old, eye) or isBlocked(old, head) then was = true end
		end
		local seen = false
		for _, eye in eyes do
			if isHidden(new, eye) then now = true else seen = true end
		end
		for _, point in SKULL_POINTS do
			if isHidden(new, skull * point) then isOutline = true end
		end
		if isFilled(new, (eyes[1] + eyes[2]) / 2 + UP * 0.3) then isFull = true end
		if seen then clear += 1 end
	end
	if clear < 7 then out.skull.unseen += 1 end
	if isOutline then out.skull.outline += 1 end
	if isFull then out.skull.filled += 1 end
	return was, now, buried
end
for n = 1, SCENES do
	local feet = floors[random:NextInteger(1, #floors)]
	for _ = 1, 24 do
		local a = random:NextNumber(0, 2 * math.pi)
		local at = feet + Vector3.new(math.sin(a), 0, math.cos(a)) * 27
		local floor = PodSpot.FloorAt(G, at.X, feet.Y + 6, at.Z)
		if not floor or math.abs(floor - feet.Y) > 3 then continue end
		local isOpen = true
		for _, r in rocks do if (r.At.x - at.X) ^ 2 + (r.At.z - at.Z) ^ 2 < (r.Reach + 7) ^ 2 then isOpen = false end end
		if not isOpen then continue end
		at = Vector3.new(at.X, floor, at.Z)
		local to = (feet - at) * Vector3.new(1, 0, 1)
		local was, now, buried = look(CFrame.lookAt(at, at - to))
		out.skull.falls += 1
		if was then out.skull.before += 1 end
		if now then out.skull.after += 1 end
		if buried then out.skull.buried += 1 end
		if buried and now then out.skull.afterBuried += 1 end
		break
	end
	if n % 8 == 0 then
		local pod = PodSpot.Find(G, feet, Vector3.zAxis, nil)
		if pod then
			out.skull.jumps += 1
			local spot = pod * Vector3.new(0, 0, -TutorialCore.REMAINS_CLEAR - 4)
			if (look(CFrame.lookAt(spot, Vector3.new(pod.X, spot.Y, pod.Z)))) then out.skull.jumpBefore += 1 end
			local _, now = look(Remains.Beside(pod))
			if now then out.skull.jumpAfter += 1 end
		end
		task.wait()
	end
end
return out
end)
world:Destroy()
if not ok then error(result) end
return result
"""


def read_crystals(studio):
    """The field's crystals off the client, a few at a time (an answer has a longest length)."""
    crystals, more = [], True
    while more:
        more = studio.luau(READ.replace("@FROM@", str(len(crystals))).replace("@SLICE@", "6"), "Client")
        crystals += more or []
    return crystals


def main():
    studio = Studio(GAME)
    numbers = [int(word) for word in sys.argv[1:] if word.isdigit()]
    scenes = numbers[0] if numbers else 400
    folder = next((word[6:] for word in sys.argv[1:] if word.startswith("--src=")), os.path.dirname(STATION))
    crystals = read_crystals(studio) if studio.mode() == "Play" else None
    if crystals:
        json.dump(crystals, open(KEPT, "w"))
        print(len(crystals), "crystals read from the playtest")
    crystals = json.load(open(KEPT))
    text = open(os.path.join(folder, "Boarding.luau")).read()
    heap = text[text.index("function Boarding.HeapBox"):text.index("-- The ground the scene is seen on")]
    beats = text[text.index("local IN_FROM"):text.index("local Tune = table.freeze")]
    shots = text[text.index("local function doorShot"):text.index("-- ============================== The copy\n")]
    eyes, curve = (json.dumps(open(os.path.join(folder, name)).read()) for name in ("Eyes.luau", "Curve.luau"))
    # The pod's own climb, which the lift-off's lens follows.
    show = open(os.path.join(ROOT, "src/Game/Client/Utils/dropPodShow.luau")).read()
    lift = " ".join(re.findall(r"^\tLIFT_(?:DELAY|ACCEL) = [\d.]+,", show, re.M))
    code = PRELUDE.replace("@CRYSTALS@", json.dumps(crystals)).replace("@SCENES@", str(scenes))
    code = code.replace("@EYES@", eyes).replace("@CURVE@", curve).replace("@LIFT@", lift) + heap + beats
    # Scene 13's lens before his skull, and where a jump lays his remains.
    if "function Boarding.RunView" in text:
        # The run's own numbers, for where its lens rides.
        tune = text[text.index("local Tune = table.freeze"):text.index("local UP = Vector3.yAxis")]
        shots = "local FLAT = Vector3.new(1, 0, 1)\n" + tune + text[text.index("local function yawOf"):text.index("-- ============================== The shots")] + shots
    text = open(os.path.join(folder, "Escape.luau")).read()
    shots += text[text.index("local BEFORE_SKULL"):text.index("-- Scene 13: THE DIG, AFTER's camera")]
    dig = open(os.path.join(os.path.dirname(STATION), "Dig.luau")).read()
    shots = dig[dig.index("local HEAD_IN_HEAP"):dig.index("local SKULL_MIDDLE")] + "local Dig = { SKULL = { Head = HEAD_IN_HEAP, Eye = EYE } }\n" + shots
    # Where his eyes' embers stand, which scene 13's lens goes in on.
    fire = open(os.path.join(os.path.dirname(STATION), "EyeFire.luau")).read()
    deep, narrows = (re.search(rf"^\t{name} = ([\d.]+),", fire, re.M).group(1) for name in ("DEEP", "NARROWS"))
    socket = f"local EyeFire = {{}}\ndo\nlocal Tune = {{ DEEP = {deep}, NARROWS = {narrows} }}\n"
    socket += fire[fire.index("local MIDDLE"):fire.index("-- The ember, a cell a pixel")]
    socket += re.search(r"^local HEART = .*\n", fire, re.M).group(0)
    socket += fire[fire.index("local function inSocket"):fire.index("local function newPart")] + "end\n"
    shots = socket + shots
    remains = open(os.path.join(ROOT, "src/Game/Client/Controllers/TutorialController/Remains.luau")).read()
    tune = remains[remains.index("\tOUTS ="):remains.index("LEVEL = 1.2,")] + "LEVEL = 1.2 }\n"
    shots += "local Tune = {" + tune
    shots += remains[remains.index("function Remains.Beside"):remains.index("-- The story is over: the heap")]
    code += shots + SWEEP
    print(json.dumps(studio.luau(code, "Edit"), indent=1))


if __name__ == "__main__":
    main()
