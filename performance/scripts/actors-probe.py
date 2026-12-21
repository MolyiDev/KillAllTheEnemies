"""How long a frame is held by a 60 ms job on the main thread, in Actors, and cut into 2 ms a frame (performance/19-actors.md).

    python3 performance/scripts/actors-probe.py [lobby|afk]      from the repo root, that place's Studio in Edit

Plays, builds its Actors on the client, prints a table and ends the playtest. Nothing is left in the place."""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "tools"))
from studio_mcp import PLACES, Studio, lua_string  # noqa: E402

WORK = """local function work(n)
	local x = 0
	for i = 1, n do x = (x * 31 + i) % 65521 end
	return x
end
"""
WORKER = WORK + """local actor = script:GetActor()
local RunService = game:GetService("RunService")
actor:BindToMessageParallel("Whole", function(n)
	work(n)
	task.synchronize()
	actor.Parent.Done.Value += 1
end)
actor:BindToMessage("Cut", function(n)
	while n > 0 do
		task.desynchronize()
		local from = os.clock()
		while n > 0 and os.clock() - from < 0.002 do
			work(math.min(n, 2000))
			n -= 2000
		end
		task.synchronize()
		if n > 0 then RunService.Heartbeat:Wait() end
	end
	actor.Parent.Done.Value += 1
end)
actor.Parent.Ready.Value += 1
"""
MAIN = WORK + """local RunService = game:GetService("RunService")
local folder = Instance.new("Folder")
for _, name in { "Done", "Ready" } do
	local value = Instance.new("NumberValue")
	value.Name = name
	value.Parent = folder
end
folder.Parent = game:GetService("Players").LocalPlayer.PlayerScripts
local actors = {}
for index = 1, 6 do
	local actor = Instance.new("Actor")
	local worker = Instance.new("LocalScript")
	worker.Source = WORKER_SOURCE
	worker.Parent = actor
	actor.Parent = folder
	actors[index] = actor
end
local limit = os.clock() + 5
while folder.Ready.Value < 6 and os.clock() < limit do task.wait() end
local from = os.clock()
work(1e6)
local n = math.floor(0.06 / ((os.clock() - from) / 1e6))
local out = {}
local function trial(name, wanted, go)
	local worst, late = {}, {}
	for round = 1, 8 do
		for _ = 1, 20 do RunService.RenderStepped:Wait() end
		folder.Done.Value = 0
		local began = os.clock()
		local last, longest, doneAt, frames = began, 0, nil, 0
		go()
		repeat
			RunService.RenderStepped:Wait()
			local now = os.clock()
			longest = math.max(longest, now - last)
			last = now
			frames += 1
			if not doneAt and folder.Done.Value >= wanted then doneAt = now - began end
		until frames >= 60 and (doneAt or now - began > 2)
		worst[round], late[round] = longest * 1000, (doneAt or -1) * 1000
	end
	table.sort(worst)
	table.sort(late)
	out[name] = { LongestMs = worst[4], DoneMs = late[4] }
end
trial("nothing", 0, function() end)
trial("main, whole", 1, function() work(n) folder.Done.Value += 1 end)
trial("one actor, whole", 1, function() actors[1]:SendMessage("Whole", n) end)
trial("six actors, whole", 6, function() for _, actor in actors do actor:SendMessage("Whole", n // 6) end end)
trial("main, cut", 1, function()
	task.spawn(function()
		local left = n
		while left > 0 do
			local began = os.clock()
			while left > 0 and os.clock() - began < 0.002 do work(math.min(left, 2000)) left -= 2000 end
			if left > 0 then RunService.Heartbeat:Wait() end
		end
		folder.Done.Value += 1
	end)
end)
trial("one actor, cut", 1, function() actors[1]:SendMessage("Cut", n) end)
trial("six actors, cut", 6, function() for _, actor in actors do actor:SendMessage("Cut", n // 6) end end)
folder:Destroy()
return out
"""


def main():
    studio = Studio(PLACES[sys.argv[1] if len(sys.argv) > 1 else "lobby"])
    if studio.mode() != "Edit":
        sys.exit("a playtest is running there already: it is somebody else's")
    # Not start_stop_play: it can jam (Architecture.md, "Studio, playtests and probes").
    studio.luau("""task.spawn(function() game:GetService("StudioTestService"):ExecutePlayModeAsync({}) end)
return 1""")
    try:
        for _ in range(60):
            time.sleep(2)
            try:
                if studio.luau("""local player = game:GetService("Players").LocalPlayer
return player ~= nil and player.Character ~= nil and player:FindFirstChild("PlayerScripts") ~= nil""", "Client"):
                    break
            except (SystemExit, Exception):
                continue
        time.sleep(12)
        found = studio.luau(MAIN.replace("WORKER_SOURCE", lua_string(WORKER)), "Client")
        for name, row in sorted(found.items(), key=lambda pair: pair[1]["DoneMs"]):
            print(f"{name:20} longest {row['LongestMs']:6.1f} ms   done after {row['DoneMs']:6.1f} ms")
        print(json.dumps(found))
    finally:
        studio.luau("""game:GetService("StudioTestService"):EndTest(1)
return 1""", "Server")


main()
